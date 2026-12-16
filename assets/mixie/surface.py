"""Model the face and props, bake ambient occlusion, and export a rest mesh."""

import json
import struct
from pathlib import Path

import numpy as np
import trimesh
from scipy.interpolate import CubicSpline
from scipy.ndimage import map_coordinates
from scipy.sparse import coo_matrix
from scipy.spatial.transform import Rotation
from trimesh.ray.ray_pyembree import RayMeshIntersector

base = Path(__file__).resolve().parents[2] / "out" / "mixie" / "model"
base.mkdir(parents=True, exist_ok=True)
mats = [
    ("Violet opal", "9021e6", 0.48, 0.20, 1),
    ("Key lime", "80e832", 0.33, 0.21, 0.85),
    ("Porcelain", "fffbf0", 0.06, 0.22, 0),
    ("Obsidian", "160f26", 0.29, 0.14, 0.1),
    ("Sunshine", "ffcf17", 0.38, 0.2, 0.6),
    ("Amber gold", "ff8a13", 0.69, 0.19, 0.35),
    ("Ultramarine", "5141fe", 0.4, 0.2, 1),
    ("Jade", "39ce57", 0.28, 0.24, 0.79),
    ("Mulberry", "530e87", 0.45, 0.19, 1),
    ("White enamel", "ffffff", 0.11, 0.22, 0),
    ("Deep aubergine", "251130", 0.08, 0.41, 0),
    ("Bubblegum", "ff3975", 0.065, 0.27, 0),
]
groups = [[] for m in mats]


def unit(x):
    return x / np.maximum(np.linalg.norm(x, axis=-1, keepdims=True), 1e-10)


def add(i, v, f, n=None):
    v = np.asarray(v, dtype=float).reshape((-1, 3))
    f = np.asarray(f, dtype=int).reshape((-1, 3))
    if n is None:
        a, b, c = v[f].transpose(1, 0, 2)
        if np.sum(a * np.cross(b, c)) < 0:
            f = f[:, ::-1]
        a, b, c = v[f].transpose(1, 0, 2)
        vec = unit(np.cross(b - a, c - a))
        n = np.zeros_like(v)
        for j in range(3):
            np.add.at(n, f[:, j], vec)
        n = unit(n)
    else:
        n = unit(np.array(n).reshape((-1, 3)))
        a, b, c = v[f].transpose(1, 0, 2)
        if np.sum(np.cross(b - a, c - a) * n[f[:, 0]]) < 0:
            f = f[:, ::-1]
    groups[i].append((v, f, n))


def grid(n, m, cyclic=True):
    a = np.arange((n - 1) * m).reshape(n - 1, m)
    if not cyclic:
        a = a[:, :-1]
    b = (a + 1) % m + a // m * m
    return np.stack([a, b, b + m, a, b + m, a + m], axis=-1).reshape(-1, 3)


body = []
for i, part in enumerate(["bramble", "lime"]):
    m = np.load(base / (part + ".npz"))
    add(i, m["v"], m["t"])
    body.append(m["z"])


def surf(i, x, y):
    x, y = np.broadcast_arrays(x, y)
    return map_coordinates(
        body[i], [(x.flatten() + 50) / 5, (y.flatten() + 50) / 5], order=1
    ).reshape(x.shape)


def ball(i, c, r, rot=(0, 0, 0), nu=23, nv=15, shape=1, warp=None):
    R = Rotation.from_euler("xyz", rot, degrees=True).as_matrix()
    u, v = np.meshgrid(
        np.arange(nu) * np.pi * 2 / nu, np.linspace(-np.pi / 2, np.pi / 2, nv)
    )
    p = np.stack([np.cos(u) * np.cos(v), np.sin(u) * np.cos(v), np.sin(v)], -1)

    def exp(q, d):
        return np.sign(q) * np.power(np.abs(q), d)

    p[np.abs(p) < 1e-9] = 0
    pos = exp(p, shape) * r @ R.T + c
    normal = exp(p, 2 - shape) / r @ R.T
    if warp is not None:
        pos = warp(pos)
        normal = None
    add(i, pos, grid(nv, nu), normal)


def tube(i, path, n=12, steps=5, close=False):
    q = np.array(path, float)
    if close:
        q = np.vstack((q, q[0]))
    pts = CubicSpline(np.arange(len(q)), q, bc_type="periodic" if close else "natural")(
        np.linspace(0, len(q) - 1, (len(q) - 1) * steps + 1)
    )
    centers = pts[:, :3]
    r = pts[:, 3]
    tangents = unit(np.gradient(centers, axis=0))
    side = np.array([0, 0, 1.0])
    sides = []
    for t in tangents:
        side = unit(side - t * np.dot(side, t))
        sides.append(side)
    u = np.arange(n) * 2 * np.pi / n
    normal = (
        np.array(sides)[:, None] * np.cos(u)[None, :, None]
        + np.cross(tangents, sides)[:, None] * np.sin(u)[None, :, None]
    )
    v = centers[:, None] + normal * r[:, None, None]
    f = grid(len(v), n)
    if not close:
        for j in (0, len(v) - 1):
            h = np.arange(1, n - 1)
            cap = np.stack([h * 0, h, h + 1], 1) + j * n
            f = np.concatenate([f, cap if j else cap[:, ::-1]])
    add(i, v, f, normal)


def pin(i, path, r, **kw):
    tube(i, [list(q) + [r] for q in path], **kw)
    for c in (path[0], path[-1]):
        ball(i, c, r, nu=12, nv=9)


# The crown consists of five offset, porcelain eyes.
def eye(x, y, z, r, dx, dy, crown=True):
    # Single eye surface with matching rings at the pupil and rim.
    # No sphere intersections or shaded vertices hidden inside the sclera.
    gaze = unit(np.array([dx, dy, 1.0]))
    right = unit(np.cross([0, 1, 0], gaze))
    down = np.cross(gaze, right)
    center = np.array([x, y, z + 3.0])
    for i, lo, hi, steps in [
        (3, 0, 0.419, 7),
        (2, 0.419, 1.72, 14),
        ((1 if crown else 8), 1.72, np.pi, 13),
    ]:
        n = 38 if r > 35 else 26
        u, a = np.meshgrid(np.arange(n) * np.pi * 2 / n, np.linspace(lo, hi, steps))
        normal = (
            (np.cos(u) * np.sin(a))[..., None] * right
            + (np.sin(u) * np.sin(a))[..., None] * down
            + np.cos(a)[..., None] * gaze
        )
        pos = center + r * normal
        if i == 3:
            pos += gaze * (0.067 * r * (1 - (a / 0.419) ** 2))[..., None]
            radial = np.cos(u)[..., None] * right + np.sin(u)[..., None] * down
            normal = unit(normal + 0.32 * (a / 0.419)[..., None] * radial)
        add(i, pos, grid(steps, n), normal)


for q in [
    (652, 205, 61, 54, 0.34, -0.19),
    (584, 243, 108, 52, 0.19, -0.22),
    (732, 239, 109, 50, 0.38, -0.27),
    (640, 271, 183, 55, 0.29, -0.17),
    (716, 268, 185, 37, 0.24, -0.24),
]:
    eye(*q)
for x, y, r, dx, dy in [
    (394, 682, 53, 0.38, -0.28),
    (307, 732, 20, -0.42, -0.08),
    (359, 797, 21, -0.28, 0.07),
    (528, 744, 31, -0.35, -0.15),
    (846, 682, 52, 0.35, -0.22),
    (946, 727, 23, 0.33, -0.1),
]:
    eye(x, y, float(surf(0, x, y)) + 0.15 * r, r, dx, dy, False)


# Enamel grin with the teeth following the curvature of the head.
def grin(u, h):
    x = 575 + 198 * u - 11 * h
    y = (
        328
        + 113 * u
        - 36 * u * u
        + h * (18 + 66 * np.maximum(0, np.sin(np.pi * (u * 0.9 + 0.035))) ** 0.68)
    )
    return x, y


def mouthwarp(p):
    u = p[..., 0]
    h = p[..., 1]
    x, y = grin(u, h)
    return np.stack([x, y, surf(1, x, y) + p[..., 2]], -1)


ball(10, (0.5, 0.5, 2), (0.508, 0.555, 7), shape=0.54, nu=56, nv=30, warp=mouthwarp)
for row in range(2):
    count = [7, 6][row]
    for j in range(count):
        u = (j + 0.5) / count * 0.961 + 0.019
        h = 0.254 + row * 0.467
        ball(
            2,
            (u, h, 9),
            (0.431 / count, 0.201, 6),
            shape=0.46,
            nu=14,
            nv=10,
            warp=mouthwarp,
        )
# A soft, rounded tongue with a central groove on the upper surface.
# The straight rest shape sits behind the teeth. Positive Z exits the face.
sides = 32
a, distance = np.meshgrid(np.arange(sides) * 2 * np.pi / sides, np.linspace(0, 1, 32))
round_tip = np.sqrt(np.maximum(0, 1 - np.maximum(0, (distance - 0.72) / 0.28) ** 2))
wide = (28 + 8 * distance + 3 * np.sin(distance * np.pi)) * round_tip
tx = np.cos(a) * wide
ridge = np.maximum(0, -np.sin(a)) ** 3 * np.exp(-((tx / 5.5) ** 2))
ty = (
    np.sin(a) * (10.3 + 4.8 * distance)
    + ridge * 5.2 * (0.5 + 0.5 * np.cos((distance - 0.67) * 7))
) * round_tip
tz = 101 + 128 * distance
tongue = np.stack((671 + tx, 410 + ty + 0.3 * tx, tz), -1)
tongue[-1, :, :] = [671, 410, 229]
faces = grid(len(tongue), sides)
cap = np.arange(1, sides - 1)
faces = np.vstack((faces, np.stack([cap * 0, cap + 1, cap], axis=1)))
faces[faces >= (len(tongue) - 1) * sides] = (len(tongue) - 1) * sides
faces = faces[
    (faces[:, 0] != faces[:, 1])
    & (faces[:, 1] != faces[:, 2])
    & (faces[:, 0] != faces[:, 2])
]
add(11, tongue, faces)
# Low scalloped relief in polished jade, worked into the left cheek.
for y, cols in [
    (379, [404, 473]),
    (427, [370, 440, 510]),
    (477, [336, 406, 476, 546]),
    (527, [303, 373, 443, 513]),
]:
    for x in cols:

        def facet(p):
            a, b = p[..., 0], p[..., 1]
            return np.stack([a, b, surf(1, a, b) + p[..., 2]], -1)

        ball(7, (x, y, -7), (39, 40, 9.4), rot=(0, 0, -22), nu=20, nv=15, warp=facet)
# A removable smiley medallion.
center = np.array([157, 362, 106])
turn = Rotation.from_euler("xyz", [-6, -13, -22], degrees=True)


def mask(x, y, z):
    return center + turn.apply([x, y, z])


def disc(i, radius, depth, h):
    u, v = np.meshgrid(
        np.arange(52) * np.pi * 2 / 52, np.linspace(-np.pi / 2, np.pi / 2, 20)
    )
    angle = np.abs(np.cos(v)) ** 0.54
    z = np.sin(v)
    xyz = np.stack(
        [
            radius * angle * np.cos(u),
            radius * angle * np.sin(u),
            h + depth * np.sign(z) * np.abs(z) ** 0.78,
        ],
        -1,
    )
    add(i, turn.apply(xyz.reshape(-1, 3)) + center, grid(20, 52))


disc(5, 112, 19, 0)
disc(4, 105, 18, 11)
for a in [-32, 32]:
    ball(3, mask(a, -27, 29), (12, 25, 6), rot=(-6, -13, -22), nu=26, nv=16)
pin(
    3,
    [
        mask(-60, 13, 28),
        mask(-45, 39, 28),
        mask(0, 56, 28),
        mask(45, 39, 28),
        mask(60, 13, 28),
    ],
    5.7,
)
for a in [-1, 1]:
    pin(3, [mask(a * 54, 10, 28), mask(a * 61, 11, 28), mask(a * 69, 15, 28)], 4.3)
for x, y, z in [(98, 445, 131), (122, 467, 139)]:
    ball(0, (x, y, z), (44, 23, 25), rot=(-10, -13, -32), nu=18, nv=12)
# Gold staff and the gripping tentacle.
pin(5, [(1110, 381, 131), (1150, 205, 110), (1193, 23, 89)], 16, n=20)
ball(5, (1193, 23, 89), 22)
for x, y, z in [(1151, 285, 143), (1142, 323, 139)]:
    ball(1, (x, y, z), (39, 19, 23), rot=(15, -7, -16), nu=20, nv=14)
ball(1, (1095, 273, 142), (39, 20, 24), rot=(12, -3, -41), nu=20, nv=14)


# Sculpted, wavy flag with a raised lambda.
def flag(u, v, d):
    x = 1201 + 298 * u - 42 * v * (1 - u)
    a = 56 - 45 * np.sin(u * 1.8 * np.pi) + 92 * u**1.55
    b = 226 - 15 * np.sin(u * 1.78 * np.pi) + 26 * np.sin(u * np.pi) - 48 * u**6
    y = (1 - v) * a + v * b
    z = 94 + 44 * np.sin(2.12 * np.pi * u - 0.75 * v) + 35 * u + 21 * v + d
    return np.stack(np.broadcast_arrays(x, y, z), -1)


u, v = np.meshgrid(np.linspace(0, 1, 39), np.linspace(0, 1, 14))
a, b = flag(u, v, 7), flag(u, v, -7)
p = np.vstack((a.reshape(-1, 3), b.reshape(-1, 3)))
n = len(p) // 2
f = grid(14, 39, False)
outline = np.r_[
    np.arange(39),
    np.arange(77, n, 39),
    np.arange(n - 2, n - 40, -1),
    np.arange(n - 78, 0, -39),
]
sides = []
for i, j in zip(outline, np.roll(outline, -1)):
    sides.extend([[i, i + n, j + n], [j + n, j, i]])
add(6, p, np.vstack((f, f[:, ::-1] + n, sides)))


# Raised white letter follows the local folds.
def mark(path):
    pin(9, [flag(a, b, 12) for a, b in path], 11, n=14, steps=4)


mark(
    [
        (0.225, 0.23),
        (0.266, 0.191),
        (0.312, 0.205),
        (0.35, 0.285),
        (0.426, 0.498),
        (0.502, 0.72),
        (0.555, 0.799),
        (0.602, 0.757),
    ]
)
mark([(0.382, 0.387), (0.327, 0.535), (0.257, 0.688), (0.185, 0.828)])
# Articulated upper lids rotate over the pupil, leaving the eyes spherical.
for x, y, z, r in [
    (652, 205, 64, 54),
    (584, 243, 111, 52),
    (732, 239, 112, 50),
    (640, 271, 186, 55),
    (716, 268, 188, 37),
]:
    u, a = np.meshgrid(
        np.arange(30) * np.pi * 2 / 30, np.linspace(0, np.pi * 0.516, 14)
    )
    ns = np.stack([np.cos(u) * np.sin(a), np.sin(u) * np.sin(a), -np.cos(a)], -1)
    pos = np.array([x, y, z]) + r * 1.086 * ns
    add(1, pos, grid(14, 30), ns)
ball(1, (640, 284, 93), (125, 54, 90), nu=28, nv=15)


# Merge material groups and transform from drawing space to right-handed Y-up.
def combine(parts):
    total = 0
    points = []
    faces = []
    ns = []
    for v, t, n in parts:
        points.append(v)
        ns.append(n)
        faces.append(t + total)
        total += len(v)
    v = (np.vstack(points) - [760, 520, 0]) * [0.001, -0.001, 0.001]
    t = np.vstack(faces)[:, ::-1].copy()
    ns = np.vstack(ns) * [1, -1, 1]
    keep = (
        np.linalg.norm(
            np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1
        )
        > 1e-11
    )
    t = t[keep]
    idx, rev = np.unique(t, return_inverse=True)
    return v[idx], rev.reshape(-1, 3), ns[idx]


parts = list(map(combine, groups))
ids = []
for g in groups:
    groupids = []
    for j, part in enumerate(g):
        groupids.extend([j] * len(combine([part])[0]))
    ids.extend(groupids)
np.save(base / "components.npy", np.asarray(ids))
positions = np.vstack([p[0] for p in parts])
normals = np.vstack([p[2] for p in parts])
faces = np.vstack(
    [p[1] + sum(len(x[0]) for x in parts[:i]) for i, p in enumerate(parts)]
)
print(
    "Geometry",
    positions.shape,
    faces.shape,
    "bounds",
    positions.min(0),
    positions.max(0),
    flush=True,
)


# Short-range ambient occlusion, sampled over a Fibonacci hemisphere.
def occlusion():
    mesh = trimesh.Trimesh(vertices=positions, faces=faces, process=False)
    query = RayMeshIntersector(mesh)
    ao = np.zeros(len(positions))
    norm = np.zeros_like(ao)
    for i in range(48):
        y = 1 - (i + 0.5) * 2 / 48
        a = i * 2.39996323
        direction = np.array(
            [np.sin(a) * np.sqrt(1 - y * y), y, np.cos(a) * np.sqrt(1 - y * y)]
        )
        w = (normals * direction).sum(1)
        ix = np.where(w > 0.05)[0]
        src = positions[ix] + 0.001 * normals[ix]
        ray = np.broadcast_to(direction, src.shape).copy()
        loc, hit, _ = query.intersects_location(src, ray, multiple_hits=False)
        dist = np.linalg.norm(loc - src[hit], axis=1)
        ao[ix[hit]] += np.exp(-dist / 0.094) * w[ix[hit]]
        norm[ix] += w[ix]
    return np.clip(1 - 0.9 * ao / np.maximum(norm, 1), 0.15, 1)


ao = occlusion()
# Avoid interpolating occlusion through a join between two hard surfaces.
# Smooth out the baked lighting over the base, excluding all inset details.

sidx = 0
for i, (v, t, n) in enumerate(parts):
    a = ao[sidx : sidx + len(v)]
    if i in (2, 3, 4, 5, 6, 7, 8, 9, 10, 11):
        a[:] = np.clip(0.93 + 0.07 * a, 0, 1)
    elif i in (0, 1):
        subset = np.asarray(ids[sidx : sidx + len(v)]) == 0
        edges = np.vstack((t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]))
        mat = coo_matrix((np.ones(len(edges)), edges.T), shape=(len(a), len(a))).tocsr()
        mat += mat.T
        weights = mat @ np.ones(len(a))
        for iteration in range(8):
            a[:] = 0.37 * a + 0.63 * (mat @ a) / np.maximum(1, weights)
        a[~subset] = 0.91 + 0.09 * a[~subset]
        a[subset] = 0.12 + 0.88 * a[subset]
    sidx += len(v)
print("AO", ao.mean(), flush=True)
# Write portable glTF, preserving iridescent and clearcoat materials.
buf = bytearray()
doc = {
    "asset": {"version": "2.0", "generator": "Scheme Specialization Lab | Mixie"},
    "scene": 0,
    "scenes": [{"nodes": [0]}],
    "nodes": [{"name": "Mixie", "mesh": 0}],
    "meshes": [{"name": "Lisp shoggoth", "primitives": []}],
    "accessors": [],
    "bufferViews": [],
    "materials": [],
    "extensionsUsed": ["KHR_materials_clearcoat", "KHR_materials_iridescence"],
}


def accessor(arr, dt, ty, kind, normalized=False):
    while len(buf) % 4:
        buf.append(0)
    raw = np.array(arr, dtype=dt).tobytes()
    idx = len(doc["accessors"])
    doc["bufferViews"].append(
        {
            "buffer": 0,
            "byteOffset": len(buf),
            "byteLength": len(raw),
            "target": 34963 if kind == "SCALAR" else 34962,
        }
    )
    buf.extend(raw)
    rec = {"bufferView": idx, "componentType": ty, "count": len(arr), "type": kind}
    if normalized:
        rec.update(normalized=True)
    if kind == "VEC3":
        rec.update(
            min=np.min(arr.astype(dt), axis=0).tolist(),
            max=np.max(arr.astype(dt), axis=0).tolist(),
        )
    doc["accessors"].append(rec)
    return idx


start = 0
for i, (v, t, n) in enumerate(parts):
    name, c, met, rough, iris = mats[i]
    material = {
        "name": name,
        "pbrMetallicRoughness": {
            "baseColorFactor": list((np.array(list(bytes.fromhex(c))) / 255) ** 2.2)
            + [1],
            "metallicFactor": met,
            "roughnessFactor": rough,
        },
        "extensions": {
            "KHR_materials_clearcoat": {
                "clearcoatFactor": 0.88,
                "clearcoatRoughnessFactor": 0.105,
            }
        },
    }
    if iris:
        material["extensions"]["KHR_materials_iridescence"] = {
            "iridescenceFactor": iris,
            "iridescenceIor": 1.38,
            "iridescenceThicknessMinimum": 140,
            "iridescenceThicknessMaximum": 440,
        }
    doc["materials"].append(material)
    col = np.tile((ao[start : start + len(v)] * 255).astype("u1")[:, None], (1, 4))
    col[:, 3] = 255
    attributes = {
        "POSITION": accessor(v, "<f4", 5126, "VEC3"),
        "NORMAL": accessor(n, "<f4", 5126, "VEC3"),
        "COLOR_0": accessor(col, "u1", 5121, "VEC4", True),
    }
    doc["meshes"][0]["primitives"].append(
        {
            "attributes": attributes,
            "indices": accessor(t.ravel(), "<u2", 5123, "SCALAR"),
            "material": i,
        }
    )
    start += len(v)
while len(buf) % 4:
    buf.append(0)
doc["buffers"] = [{"byteLength": len(buf)}]
j = json.dumps(doc, separators=(",", ":")).encode()
j += b" " * ((-len(j)) % 4)
glb = (
    struct.pack("<4sIIII", b"glTF", 2, len(buf) + len(j) + 28, len(j), 0x4E4F534A)
    + j
    + struct.pack("<II", len(buf), 0x004E4942)
    + buf
)
(base / "rest.glb").write_bytes(glb)

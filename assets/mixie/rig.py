"""Skin and animate Mixie, including the tongue, pennant and upper lids."""

import itertools
import json
import struct
from pathlib import Path

import numpy as np
from limbs import LIMBS
from scipy.spatial.transform import Rotation

base = Path(__file__).resolve().parents[2] / "out" / "mixie" / "model"
base.mkdir(parents=True, exist_ok=True)


def readglb(f):
    raw = Path(f).read_bytes()
    n = struct.unpack_from("<I", raw, 12)[0]
    return json.loads(raw[20 : 20 + n]), bytearray(raw[28 + n :])


def arrays(doc, buf):
    def read(i):
        a = doc["accessors"][i]
        view = doc["bufferViews"][a["bufferView"]]
        return (
            np.frombuffer(
                buf,
                dtype={5121: "u1", 5123: "<u2", 5126: "<f4"}[a["componentType"]],
                offset=view.get("byteOffset", 0),
                count=a["count"]
                * {"SCALAR": 1, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]],
            )
            .reshape(a["count"], -1)
            .copy()
        )

    return read


def make():
    doc, buf = readglb(base / "rest.glb")
    read = arrays(doc, buf)
    primitives = doc["meshes"][0]["primitives"]
    vs = [read(p["attributes"]["POSITION"]) for p in primitives]
    mat = np.repeat(np.arange(len(vs)), list(map(len, vs)))
    pos = np.vstack(vs)
    comp = np.load(base / "components.npy")
    assert len(comp) == len(pos)

    def world(p):
        return (np.array(p) - [760, 520, 0]) * [0.001, -0.001, 0.001]

    xyz = pos * [1000, -1000, 1000] + [760, 520, 0]
    x, y, z = xyz.T
    total = 360
    seconds = 10
    phase = np.linspace(0, np.pi * 2, total + 1)

    def add(a, type="VEC3", dtype="<f4", target=None):
        while len(buf) % 4:
            buf.append(0)
        idx = len(doc["accessors"])
        a = np.asarray(a, dtype=dtype)
        ar = a.tobytes()
        view = {"buffer": 0, "byteOffset": len(buf), "byteLength": len(ar)}
        if target:
            view["target"] = target
        doc["bufferViews"].append(view)
        buf.extend(ar)
        rec = {
            "bufferView": len(doc["bufferViews"]) - 1,
            "componentType": {"<f4": 5126, "u1": 5121}[dtype],
            "count": len(a),
            "type": type,
        }
        if type == "SCALAR":
            rec.update(min=[float(a.min())], max=[float(a.max())])
        doc["accessors"].append(rec)
        return idx

    time = add(np.linspace(0, seconds, total + 1), "SCALAR")
    nodes = [{"name": "Mixie", "mesh": 0, "skin": 0}]
    anim = {"name": "In the loop", "channels": [], "samplers": []}

    def animate(j, path, arr):
        data = add(arr, "VEC4" if path == "rotation" else "VEC3")
        anim["channels"].append(
            {"sampler": len(anim["samplers"]), "target": {"node": j + 1, "path": path}}
        )
        anim["samplers"].append(
            {"input": time, "output": data, "interpolation": "LINEAR"}
        )

    pivots = []

    def bone(name, point, parent=0, angles=None, scale=None):
        j = len(pivots)
        pivot = world(point)
        loc = pivot - pivots[parent] if j else pivot
        nodes.append({"name": name, "translation": loc.tolist()})
        if j:
            nodes[parent + 1].setdefault("children", []).append(j + 1)
        pivots.append(pivot)
        if angles is not None:
            r = Rotation.from_euler(
                "xyz", np.stack(np.broadcast_arrays(*angles), axis=-1), degrees=True
            ).as_quat()
            for k in range(1, len(r)):
                if np.dot(r[k - 1], r[k]) < 0:
                    r[k] *= -1
            animate(j, "rotation", r)
        if scale is not None:
            animate(j, "scale", scale)
        return j

    p = phase
    # Linger at the front. The float, roll and turn all close at ten seconds.
    spin = np.rad2deg(p - 0.70 * np.sin(p))
    root = bone(
        "Float and spin",
        [760, 520, 0],
        angles=(4 * np.sin(2 * p + 0.15), spin, 3.5 * np.sin(3 * p - 0.25)),
    )
    animate(
        0,
        "translation",
        np.stack(
            [
                0.018 * np.sin(2 * p),
                0.040 * np.sin(3 * p) - 0.011 * np.sin(6 * p),
                0.012 * np.cos(p),
            ],
            1,
        ),
    )
    weights = np.zeros((len(pos), 96), "f")
    weights[:, root] = 1

    def smooth(a):
        b = np.clip(a, 0, 1)
        return b * b * (3 - 2 * b)

    def rigid(sel, j):
        weights[sel] = 0
        weights[sel, j] = 1

    # Each curl follows its own skeletal chain. Blend weights along the
    # centerline, then feather into the body and adjacent branches.
    sel = (mat == 0) & (comp == 0)
    idx = np.where(sel)[0]
    pts = xyz[sel]
    limbs = [np.array(coords, float) for coords, _ in LIMBS]
    names = [
        "Mask arm",
        "Port curl",
        "Middle curl",
        "Starboard curl",
        "High curl",
        "Rear left",
        "Rear right",
    ]
    for i, line in enumerate(limbs):
        chain = []
        parent = 0
        for j, q in enumerate(line[:-1]):
            freq = [3, 3, 3, 4, 3, 4, 3][i]
            t = p * freq - i * 1.63 - j * 0.79
            amp = ([0.48, 1, 1.08, 0.98, 0.91, 0.88, 0.89][i]) * (
                0.46 if j == 0 else 1.0
            )
            angles = (
                amp * 6.2 * np.cos(t + 0.31),
                amp * 4.2 * np.sin(t - 0.75),
                amp * (6.1 + 0.52 * j) * np.sin(t),
            )
            parent = bone(names[i] + f".{j + 1:02d}", q[:3], parent, angles)
            chain.append(parent)
        gain = np.zeros(len(pts))
        local = np.zeros((len(pts), len(chain)))
        for j, (a, b) in enumerate(itertools.pairwise(line)):
            ab = b[:3] - a[:3]
            u = np.clip((pts - a[:3]) @ ab / np.dot(ab, ab), 0, 1)
            d = np.linalg.norm(pts - a[:3] - ab * u[:, None], axis=1) / (
                a[3] + u * (b[3] - a[3])
            )
            w = np.exp(-4.3 * d * d) * smooth((j + u) / 1.24)
            gain = np.maximum(gain, w)
            local[:, j] += w * (1 - u)
            local[:, min(j + 1, len(chain) - 1)] += w * u
        scale = np.clip(23000 * gain, 0, 340)
        for j, joint in enumerate(chain):
            weights[idx, joint] = scale * local[:, j] / np.maximum(local.sum(1), 1e-8)
        if i == 0:
            mask = bone(
                "Smiley",
                [111, 469, 62],
                parent,
                angles=(
                    6 * np.sin(3 * p),
                    7 * np.sin(3 * p + 0.2),
                    6 * np.sin(3 * p - 1.2),
                ),
            )
            rigid(
                ((mat == 0) & (comp > 0))
                | (mat == 4)
                | ((mat == 5) & (comp == 0))
                | ((mat == 3) & (comp >= 11)),
                mask,
            )
    # Flag hand, carrying staff and cloth.
    shoulder = bone(
        "Flag arm",
        [779, 393, 56],
        0,
        (2.1 * np.sin(3 * p), 3.3 * np.sin(2 * p), 3.3 * np.sin(3 * p - 0.6)),
    )
    hand = bone(
        "Flag handle",
        [1112, 307, 100],
        shoulder,
        (6 * np.sin(3 * p + 0.5), 5 * np.cos(2 * p), 3.6 * np.sin(3 * p - 0.83)),
    )
    arm = (mat == 1) & (comp == 0) & (x > 756) & (y < 508)
    weights[arm, 0] = 1 - smooth((x[arm] - 767) / 211)
    weights[arm, shoulder] = 1 - weights[arm, 0]
    grips = ((mat == 1) & (comp >= 6) & (comp < 9)) | ((mat == 5) & (comp > 0))
    rigid(grips, hand)
    # Use the same smoothly interpolated weights on the raised letter as the cloth.
    flag = (mat == 6) | (mat == 9)
    weights[flag] = 0
    span = 9
    u = np.clip(
        (x - 1201 + (y - 55) * 0.213) / (298 + (y - 55) * 0.213) * span, 0, span
    )
    prev = hand
    for j in range(span + 1):
        a = j / span
        theta = 5 * p - 7.1 * a
        f = bone(
            f"Pennant.{j + 1:02d}",
            [1188 + 311 * a, 154, 94 + 38 * np.sin(6.66 * a - 0.4) + 35 * a],
            prev,
            (
                1.55 * np.cos(theta),
                13 * np.cos(theta) + 3 * np.sin(2 * theta),
                3.9 * np.sin(theta + 0.13),
            ),
        )
        weights[flag, f] = np.maximum(0, 1 - np.abs(u[flag] - j))
        prev = f
    # All three zones of an eye have exactly the same rest pivot and weights.
    for j, center in enumerate(
        [
            (652, 205, 64),
            (584, 243, 111),
            (732, 239, 112),
            (640, 271, 186),
            (716, 268, 188),
        ]
    ):
        blink = sum(
            np.exp(-(((p - c - 0.003 * j) / 0.051) ** 2)) for c in [0.79, 5.46, 5.69]
        )
        lid = bone(
            f"Upper lid.{j + 1:02d}", center, 0, angles=(9 + 143 * blink, 0.0, 0.0)
        )
        rigid((mat == 1) & (comp == 9 + j), lid)
        eye = bone(
            f"Gaze.{j + 1:02d}",
            center,
            0,
            angles=(-5 * np.sin(2 * p + 0.04 * j), 10 * np.sin(3 * p - 0.2 * j), 0.0),
        )
        rigid(
            ((mat == 1) & (comp == j + 1)) | (((mat == 2) | (mat == 3)) & (comp == j)),
            eye,
        )

    # One quick raspberry as the eyes close. The base slides out first.
    # The curled tip trails the root and flicks sideways before retracting.
    def pulse(t, start, peak, hold, end):
        return smooth((t - start) / (peak - start)) * smooth((end - t) / (end - hold))

    sec = p * 10 / (2 * np.pi)
    slide = pulse(sec, 0.59, 0.92, 1.52, 1.91)
    curl = pulse(sec, 0.72, 1.04, 1.50, 1.74)
    flick = np.sin((sec - 1.02) * 12.5) * curl
    base_joint = bone(
        "Tongue slide",
        [671, 410, 101],
        0,
        angles=(11 * curl, -10 * curl + 3 * flick, -6 * curl),
    )
    animate(
        base_joint,
        "translation",
        np.array(nodes[base_joint + 1]["translation"])[None, :]
        + np.stack([-slide * 0.003, slide * 0.001, 0.118 * slide], 1),
    )
    mid = bone(
        "Tongue bend",
        [671, 410, 145],
        base_joint,
        angles=(44 * curl + 5 * flick, -8 * curl, -1 * curl),
    )
    tip = bone(
        "Tongue flick",
        [671, 410, 185],
        mid,
        angles=(22 * curl + 11 * flick, 13 * flick, 6 * flick),
    )
    sel = mat == 11
    weights[sel] = 0
    bend = smooth((z[sel] - 119) / 48)
    end = smooth((z[sel] - 161) / 50)
    weights[sel, base_joint] = 1 - bend
    weights[sel, mid] = bend - end
    weights[sel, tip] = end
    # Choose four influences, retaining exact equality at material seams.
    ji = np.argsort(-weights, axis=1, kind="stable")[:, :4]
    w = np.take_along_axis(weights, ji, axis=1)
    assert w.sum(1).min() > 0.99
    w /= w.sum(1, keepdims=True)
    ji[w == 0] = 0
    k = 0
    for pr, v in zip(primitives, vs):
        pr["attributes"]["JOINTS_0"] = add(ji[k : k + len(v)], "VEC4", "u1", 34962)
        pr["attributes"]["WEIGHTS_0"] = add(w[k : k + len(v)], "VEC4", "<f4", 34962)
        k += len(v)
    ib = np.tile(np.eye(4), (len(pivots), 1, 1))
    ib[:, :3, 3] = -np.array(pivots)
    doc["skins"] = [
        {
            "name": "Mixie rig",
            "joints": list(range(1, len(nodes))),
            "skeleton": 1,
            "inverseBindMatrices": add(ib.transpose(0, 2, 1), "MAT4"),
        }
    ]
    doc["nodes"] = nodes
    doc["scenes"][0]["nodes"] = [0, 1]
    doc["animations"] = [anim]
    doc["buffers"] = [{"byteLength": len(buf)}]
    js = json.dumps(doc, separators=(",", ":")).encode()
    js += b" " * ((-len(js)) % 4)
    (base / "mixie.glb").write_bytes(
        struct.pack("<4sIIII", b"glTF", 2, len(buf) + len(js) + 28, len(js), 0x4E4F534A)
        + js
        + struct.pack("<II", len(buf), 0x004E4942)
        + buf
    )
    print(
        "Rig ready",
        len(nodes) - 1,
        len(anim["channels"]),
        "channels",
        len(buf),
        "bytes",
    )


if __name__ == "__main__":
    make()

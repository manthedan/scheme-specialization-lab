"""Extract the two smooth body meshes and their front surfaces."""

import itertools
from pathlib import Path

import fast_simplification as fs
import numpy as np
from limbs import LIMBS
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter
from skimage.measure import marching_cubes

base = Path(__file__).resolve().parents[2] / "out" / "mixie" / "model"
base.mkdir(parents=True, exist_ok=True)
s = 5
origin = np.array([-50, -50, -510])
X, Y, Z = [np.arange(a, b, s, dtype="f") for a, b in zip(origin, [1540, 1110, 540])]
x, y, z = X[:, None, None], Y[None, :, None], Z[None, None, :]


def blob(cx, cy, cz, a, b, c):
    return (
        np.sqrt(((x - cx) / a) ** 2 + ((y - cy) / b) ** 2 + ((z - cz) / c) ** 2) - 1
    ) * min(a, b, c)


def join(a, b, k):
    return np.minimum(a, b) - 0.25 / k * np.maximum(k - np.abs(a - b), 0) ** 2


def strand(field, path, relief):
    cr = CubicSpline(np.arange(len(path)), path, bc_type="natural")
    pts = cr(np.linspace(0, len(path) - 1, (len(path) - 1) * 6 + 1))
    pad = relief + s * 2
    mi = np.maximum(
        0, ((np.min(pts[:, :3] - pts[:, 3:], axis=0) - pad - origin) / s).astype(int)
    )
    ma = np.minimum(
        field.shape,
        ((np.max(pts[:, :3] + pts[:, 3:], axis=0) + pad - origin) / s).astype(int) + 1,
    )
    block = field[tuple(map(slice, mi, ma))]
    sub = np.full_like(block, 1000)
    for a, b in itertools.pairwise(pts):
        r = max(a[3], b[3]) + pad
        lo = np.maximum(mi, ((np.minimum(a, b)[:3] - r - origin) / s).astype(int))
        hi = np.minimum(ma, ((np.maximum(a, b)[:3] + r - origin) / s).astype(int) + 1)
        view = sub[tuple(map(slice, lo - mi, hi - mi))]
        xx, yy, zz = (
            v[i:j] - w
            for v, i, j, w in zip(
                (x, y.transpose(1, 0, 2), z.transpose(2, 1, 0)), lo, hi, a
            )
        )
        yy = yy.transpose(1, 0, 2)
        zz = zz.transpose(2, 1, 0)
        u, v, w, d = b - a
        t = np.clip((xx * u + yy * v + zz * w) / (u * u + v * v + w * w), 0, 1)
        dist = np.sqrt((xx - u * t) ** 2 + (yy - v * t) ** 2 + (zz - w * t) ** 2) - (
            a[3] + d * t
        )
        np.minimum(view, dist, out=view)
    block[:] = join(block, sub, relief)


def save(field, name, tri):
    # The live reference uses screen coordinates with depth towards the viewer.
    f = gaussian_filter(field, 0.82)
    v, t, _n, _ = marching_cubes(f, level=0, spacing=(s, s, s), allow_degenerate=False)
    v += origin
    print(name, len(t), v.min(0), v.max(0), flush=True)
    v, t = fs.simplify(v, t, target_count=tri, agg=6)
    front = np.where(f < 0, np.arange(len(Z)), 0).max(2)
    a, b = np.indices(front.shape)
    u = f[a, b, front]
    w = f[a, b, front + 1]
    zz = Z[front] + s * u / (u - w + 1e-7)
    np.savez(base / (name + ".npz"), v=v, t=t, z=zz)


purple = blob(613, 660, -15, 410, 178, 282)
purple = join(purple, blob(602, 629, -78, 360, 160, 260), 66)
# Spirals have independent depth profiles, including two folded behind the body.
for coords, blend in LIMBS:
    strand(purple, coords, blend)
save(purple, "bramble", 26500)
del purple
head = blob(570, 540, 0, 302, 302, 266)
head = join(head, blob(437, 600, 0, 182, 153, 229), 94)
head = join(head, blob(780, 607, -12, 199, 111, 204), 86)
head = join(head, blob(612, 597, -10, 392, 147, 288), 76)
theta = np.arctan2(z + 0.001, x - 614)
edge = 569 + 12 * np.sin(5 * theta + 1.1) + 9 * np.sin(11 * theta - 1.3)
for p, w, l in [
    (2.69, 0.105, 86),
    (2.27, 0.12, 38),
    (1.84, 0.13, 91),
    (1.49, 0.19, 37),
    (1.19, 0.11, 81),
    (0.82, 0.18, 40),
    (0.43, 0.12, 75),
    (-0.2, 0.085, 54),
    (-0.7, 0.12, 80),
    (-1.25, 0.12, 54),
    (-1.7, 0.18, 86),
    (-2.27, 0.12, 72),
    (-2.8, 0.11, 65),
]:
    edge += l * np.exp(-(((theta - p) / w) ** 2))
head = -join(-head, edge - y, 28)
# The rising arm holding the lambda pennant.
strand(
    head,
    [
        (724, 370, 40, 86),
        (805, 405, 52, 61),
        (926, 421, 64, 47),
        (1014, 381, 71, 41),
        (1104, 302, 94, 36),
        (1133, 293, 97, 49),
    ],
    62,
)
save(head, "lime", 21300)

import json
import struct
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation


# Only the tightly packed layout of the shipped GLB is needed.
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


doc, buf = readglb(Path(__file__).resolve().parent.parent / "mixie.glb")
read = arrays(doc, buf)
prim = doc["meshes"][0]["primitives"]


def field(k):
    return np.vstack([read(p["attributes"][k]) for p in prim])


v = field("POSITION")
n = field("NORMAL")
ao = field("COLOR_0")[:, 0] / 255
joints = field("JOINTS_0")
weights = field("WEIGHTS_0")
mats = np.concatenate(
    [np.full(len(read(p["attributes"]["POSITION"])), p["material"]) for p in prim]
)
idx = np.concatenate(
    [
        read(p["indices"]).astype(np.int32)
        + sum(len(read(q["attributes"]["POSITION"])) for q in prim[:i])
        for i, p in enumerate(prim)
    ]
).reshape(-1, 3)
anim = doc["animations"][0]
skeleton = doc["skins"][0]
parents = {
    k - 1: i - 1
    for i, node in enumerate(doc["nodes"])
    for k in node.get("children", [])
}
rests = read(skeleton["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
frames = 361
pose = np.tile(np.eye(4), (frames, len(rests), 1, 1))
for i, node in enumerate(doc["nodes"][1:]):
    pose[:, i, :3, 3] = node["translation"]
for c in anim["channels"]:
    ch = c["target"]["path"]
    j = c["target"]["node"] - 1
    arr = read(anim["samplers"][c["sampler"]]["output"])
    if ch == "rotation":
        pose[:, j, :3, :3] = Rotation.from_quat(arr).as_matrix()
    if ch == "translation":
        pose[:, j, :3, 3] = arr
    if ch == "scale":
        pose[:, j, :3, :3] = arr[:, None, :] * np.eye(3)[None, :]
for j in range(1, len(rests)):
    pose[:, j] = pose[:, parents[j]] @ pose[:, j]
pose = (pose @ rests).astype("f")
assert np.max(np.abs(pose[0] - pose[-1])) < 1e-5
assert np.max(np.abs(weights.sum(1) - 1)) < 1e-5
assert idx.max() < len(v)
assert np.min(np.linalg.norm(n, axis=1)) > 0.99


def skin(frame):
    f = frame % 360
    t = f - int(f)
    return pose[int(f)] * (1 - t) + pose[int(f) + 1] * t

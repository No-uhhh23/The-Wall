#!/usr/bin/env python3
"""Reshapes the face of a men's VRoid base (a VRM file) into a manlier one:
lean cheeks with a clear corner to the jaw, a longer fine chin, longer nose,
narrower eyes with the outer corners up, stronger brows, ears closer in. Moves vertices only (file size, morphs, skinning and UVs stay), so run it
ONCE on a fresh export, after slim_vrm.py:
  python3 tools/men_face.py in.vrm out.vrm
Heights are measured from the head bone, so any export of the same base works.
"""
import json, struct, sys
import numpy as np


def bump(x, mid, width):
    """1 at mid, 0 beyond width either side, smooth."""
    t = np.clip(1 - np.abs(x - mid) / width, 0, 1)
    return t * t * (3 - 2 * t)


def main(src, dst):
    raw = bytearray(open(src, 'rb').read())
    n = struct.unpack_from('<I', raw, 12)[0]
    j = json.loads(raw[20:20 + n])
    base = 28 + n
    if j['asset'].get('extras', {}).get('men_face'):
        sys.exit('already reshaped')
    nodes = j['nodes']
    parent = {c: i for i, nd in enumerate(nodes) for c in nd.get('children', [])}
    i = j['extensions']['VRMC_vrm']['humanoid']['humanBones']['head']['node']
    hy = 0.0
    while i is not None:
        hy += nodes[i].get('translation', [0, 0, 0])[1]
        i = parent.get(i)
    face = next(m for m in j['meshes'] if m['name'].startswith('Face'))

    def view(ai, kind):
        a = j['accessors'][ai]
        bv = j['bufferViews'][a['bufferView']]
        size = {'VEC3': 3, 'SCALAR': 1}[a['type']]
        off = base + bv.get('byteOffset', 0) + a.get('byteOffset', 0)
        return np.frombuffer(raw, kind, a['count'] * size, off).reshape(-1, size)

    pos = view(face['primitives'][0]['attributes']['POSITION'], '<f4')
    p = pos.astype(float).copy()
    x, y, z = p[:, 0].copy(), p[:, 1] - hy, p[:, 2].copy()
    side = np.sign(x) * np.clip(np.abs(x) / 0.03, 0, 1)
    # a longer, leaner face: cheeks in, a clear jaw corner, a fine chin
    low = np.clip((0.040 - y) / 0.075, 0, 1)
    p[:, 0] *= 1 - 0.060 * low
    p[:, 0] += side * 0.0030 * bump(y, -0.022, 0.020)
    p[:, 0] -= side * 0.0020 * bump(y, 0.004, 0.022)
    # ears closer to the head
    ear = np.clip((np.abs(x) - 0.070) / 0.012, 0, 1) * bump(y, 0.035, 0.050)
    p[:, 0] -= side * (np.abs(x) - 0.070) * 0.45 * ear
    chin = np.clip((-0.020 - y) / 0.034, 0, 1)
    p[:, 1] -= 0.0125 * chin
    p[:, 2] += 0.0045 * chin * np.clip(z / 0.03, 0, 1)
    # eyes narrower and calmer, the outer corners a touch up
    eye = bump(np.abs(x), 0.034, 0.040) * bump(y, 0.042, 0.034) * np.clip(z / 0.02, 0, 1)
    p[:, 1] -= (y - 0.040) * 0.26 * eye
    p[:, 1] += (np.abs(x) - 0.030) * 0.10 * eye
    # nose: longer, a straight bridge
    nose = bump(x, 0, 0.013) * bump(y, 0.018, 0.036) * np.clip((z - 0.05) / 0.01, 0, 1)
    p[:, 2] += 0.0040 * nose
    # mouth and nose tip a little lower: more face between eyes and chin
    p[:, 1] -= 0.0045 * bump(y, -0.012, 0.030) * np.clip((z - 0.03) / 0.02, 0, 1)
    # brow ridge
    p[:, 2] += 0.0025 * bump(y, 0.066, 0.016) * np.clip((z - 0.03) / 0.02, 0, 1) * np.clip((0.07 - np.abs(x)) / 0.02, 0, 1)
    for pr in face['primitives']:
        if 'FaceBrow' in j['materials'][pr['material']]['name']:
            a = j['accessors'][pr['indices']]
            idx = np.unique(view(pr['indices'], {5123: '<u2', 5125: '<u4'}[a['componentType']]))
            mid = p[idx, 1].mean()
            p[idx, 1] = mid - 0.0050 + (p[idx, 1] - mid) * 1.35
            p[idx, 2] += 0.0012
    a = j['accessors'][face['primitives'][0]['attributes']['POSITION']]
    bv = j['bufferViews'][a['bufferView']]
    off = base + bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    out = p.astype('<f4')
    raw[off:off + out.nbytes] = out.tobytes()
    a['min'], a['max'] = out.min(0).tolist(), out.max(0).tolist()
    j['asset'].setdefault('extras', {})['men_face'] = 1
    js = json.dumps(j, separators=(',', ':'), ensure_ascii=False).encode()
    js += b' ' * (-len(js) % 4)
    body = bytes(raw[20 + n:])
    open(dst, 'wb').write(struct.pack('<4sIIII', b'glTF', 2, 20 + len(js) + len(body), len(js), 0x4E4F534A) + js + body)


main(*sys.argv[1:3])

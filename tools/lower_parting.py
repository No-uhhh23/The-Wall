#!/usr/bin/env python3
"""Brings the hair over the brow of a VRoid hair file down, so the forehead under a parting is no taller than
under a fringe: the front of the hair is turned forward about the middle of the skull. Vertices only.
Run ONCE on a fresh export, after slim_vrm.py (done on hair_female_5.vrm, 0.24):
  python3 tools/lower_parting.py in.vrm out.vrm [radians]
"""
import json, struct, sys
import numpy as np


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def main(src, dst, turn=.24):
    raw = bytearray(open(src, 'rb').read())
    n = struct.unpack_from('<I', raw, 12)[0]
    j = json.loads(raw[20:20 + n])
    base = 28 + n
    if j['asset'].get('extras', {}).get('lower_parting'):
        sys.exit('already lowered')
    nodes = j['nodes']
    parent = {c: i for i, nd in enumerate(nodes) for c in nd.get('children', [])}
    i = j['extensions']['VRMC_vrm']['humanoid']['humanBones']['head']['node']
    hy = 0.0
    while i is not None:
        hy += nodes[i].get('translation', [0, 0, 0])[1]
        i = parent.get(i)
    done = set()
    for m in j['meshes']:
        for pr in m['primitives']:
            ai = pr['attributes']['POSITION']
            if '_HAIR' not in j['materials'][pr['material']]['name'] or 'HairBack' in j['materials'][pr['material']]['name'] or ai in done:
                continue
            done.add(ai)
            a = j['accessors'][ai]
            bv = j['bufferViews'][a['bufferView']]
            off = base + bv.get('byteOffset', 0) + a.get('byteOffset', 0)
            p = np.frombuffer(raw, '<f4', a['count'] * 3, off).reshape(-1, 3).astype(float).copy()
            y, z = p[:, 1] - hy - .075, p[:, 2]
            w = turn * ss(-.02, .05, z) * ss(-.03, .03, y)      # the front, from the brow up
            p[:, 1] = hy + .075 + y * np.cos(w) - z * np.sin(w)
            p[:, 2] = z * np.cos(w) + y * np.sin(w)
            out = p.astype('<f4')
            raw[off:off + out.nbytes] = out.tobytes()
            a['min'], a['max'] = out.min(0).tolist(), out.max(0).tolist()
    print(len(done), 'meshes')
    j['asset'].setdefault('extras', {})['lower_parting'] = 1
    js = json.dumps(j, separators=(',', ':'), ensure_ascii=False).encode()
    js += b' ' * (-len(js) % 4)
    body = bytes(raw[20 + n:])
    open(dst, 'wb').write(struct.pack('<4sIIII', b'glTF', 2, 20 + len(js) + len(body), len(js), 0x4E4F534A) + js + body)


main(*sys.argv[1:3], *map(float, sys.argv[3:4]))

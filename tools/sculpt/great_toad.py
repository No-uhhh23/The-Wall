"""The toad everyone took for an island (Mirefen), from a scan of a living one:
"Japanese Eastern Toad, B. j. formosus" by ffish.asia / floraZia.com, CC BY 4.0 (models/beyond/CREDITS.md).

    python3 tools/sculpt/great_toad.py /tmp/toad.bin && godot --headless --path . --script res://tools/sculpt/great_toad.gd -- /tmp/toad.bin

One unit = its height, it looks along +z here (the bake turns it to -z), feet at 0. Every corner keeps the colour the
photographs gave it (COLOR.rgb) and how open it lies (COLOR.a)."""
import io, json, struct, sys
import numpy as np
from PIL import Image
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
import statues as s

UID = "163db7c45289408c856987720a64cfbb"
STAND = np.array([[-.50648, -.74598, .43243], [-.86048, .40516, -.30891], [.05524, -.52855, -.84710]])      # as the scan's own scene sets it on its feet
TURN = np.pi / 2
EYES = ((np.array([.187, .781, -.764]), .0395), (np.array([-.143, .793, -.763]), .0378))      # as in gate_sights.gd TOAD_EYES, a little less


def scan():
    f = s.fetch(UID); b = open(f, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); data = b[28 + n:]
    def view(i): v = j['bufferViews'][i]; return data[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]
        t = {5126: 'f4', 5125: 'u4', 5123: 'u2'}[a['componentType']]; m = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]
        return np.frombuffer(data, '<' + t, a['count'] * m, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, m)
    pic = [np.asarray(Image.open(io.BytesIO(view(i['bufferView']))).convert('RGB'), 'f4') / 255 for i in j['images']]
    P, I, C, base = [], [], [], 0
    for me in j['meshes']:
        for p in me['primitives']:
            m = j['materials'][p['material']]
            if 'tex' not in m['name']: continue                          # a box the scan came in
            t = pic[j['textures'][m['pbrMetallicRoughness']['baseColorTexture']['index']]['source']]
            uv = acc(p['attributes']['TEXCOORD_0']) % 1.0; h, w = t.shape[:2]
            x = np.clip(uv[:, 0] * w - .5, 0, w - 1.001); y = np.clip(uv[:, 1] * h - .5, 0, h - 1.001); i, k = x.astype(int), y.astype(int); fx, fy = (x - i)[:, None], (y - k)[:, None]
            C.append((t[k, i] * (1 - fx) + t[k, i + 1] * fx) * (1 - fy) + (t[k + 1, i] * (1 - fx) + t[k + 1, i + 1] * fx) * fy)
            v = acc(p['attributes']['POSITION']).astype(float); P.append(v); I.append(acc(p['indices']).reshape(-1, 3).astype(int) + base); base += len(v)
    return np.concatenate(P), np.concatenate(I), np.concatenate(C)


def whole(P, I, C):
    """Corners that were parted by the picture's seams joined again, and only the beast itself."""
    _, first, inv = np.unique(np.round(P / np.ptp(P) * 4e5).astype(np.int64), axis=0, return_index=True, return_inverse=True); inv = inv.ravel()
    n = len(first); cnt = np.bincount(inv, minlength=n)[:, None]
    Q = P[first]; K = np.stack([np.bincount(inv, C[:, k], n) for k in range(3)], 1) / cnt; J = inv[I]
    J = J[(J[:, 0] != J[:, 1]) & (J[:, 1] != J[:, 2]) & (J[:, 2] != J[:, 0])]
    e = np.concatenate([J[:, :2], J[:, 1:]]); _, of = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), False)
    J = J[of[J[:, 0]] == np.bincount(of).argmax()]; used = np.unique(J); m = np.zeros(n, int); m[used] = np.arange(len(used))
    return Q[used], m[J], K[used]


def toad():
    P, I, C = whole(*scan()); P = P @ STAND
    c, d = np.cos(TURN), np.sin(TURN); P = np.stack([P[:, 0] * c + P[:, 2] * d, P[:, 1], P[:, 2] * c - P[:, 0] * d], -1)
    lo, hi = np.percentile(P, .02, 0), P.max(0); P = (P - [(lo[0] + hi[0]) / 2, lo[1], (lo[2] + hi[2]) / 2]) / (hi[1] - lo[1])
    return P, I, C


if __name__ == "__main__":
    P, I, C = toad(); N = s.normals(P, I); o = s.hollows(P, I, N)
    P, N = P * [-1, 1, -1], N * [-1, 1, -1]
    for c, r in EYES:                                                     # its own eyes sink out of the way of the ones that move
        v = P - c; d = np.linalg.norm(v, axis=1); m = d < r * 1.16; P[m] = c + v[m] / d[m][:, None] * r * .78
    with open(sys.argv[1], 'wb') as f:
        f.write(struct.pack('<2I', len(P), len(I)))
        f.write(P.astype('<f4').tobytes()); f.write(N.astype('<f4').tobytes()); f.write(np.concatenate([C, o.reshape(-1, 1)], 1).astype('<f4').tobytes()); f.write(I[:, ::-1].astype('<u4').tobytes())
    print(len(P), len(I), np.ptp(P, 0))

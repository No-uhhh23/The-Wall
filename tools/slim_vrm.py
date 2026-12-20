"""Slim a VRoid VRM (glb): keep chosen meshes, keep chosen morph targets, drop the thumbnail,
and sweep every accessor / bufferView / image / texture / material nothing uses any more."""
import json, struct, sys, argparse

def read(p):
    b = open(p, 'rb').read()
    off = 12; j = None; bn = b''
    while off < len(b):
        l, t = struct.unpack_from('<II', b, off); c = b[off+8:off+8+l]; off += 8 + l
        if t == 0x4E4F534A: j = json.loads(c)
        elif t == 0x004E4942: bn = c
    return j, bn

def write(p, j, bn):
    js = json.dumps(j, separators=(',', ':')).encode()
    js += b' ' * ((4 - len(js) % 4) % 4)
    bn += b'\0' * ((4 - len(bn) % 4) % 4)
    total = 12 + 8 + len(js) + 8 + len(bn)
    with open(p, 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, total))
        f.write(struct.pack('<II', len(js), 0x4E4F534A)); f.write(js)
        f.write(struct.pack('<II', len(bn), 0x004E4942)); f.write(bn)

def tex_refs(o, out, key=''):
    if isinstance(o, dict):
        if key.endswith('Texture') and 'index' in o:
            out.append(o)
        for k, v in o.items():
            tex_refs(v, out, k)
    elif isinstance(o, list):
        for v in o:
            tex_refs(v, out, key)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('src'); ap.add_argument('dst')
    ap.add_argument('--keep-mesh', default='', help='substring of node names whose mesh stays (empty = all)')
    ap.add_argument('--targets', default='', help='comma list of morph target names to keep (empty = none)')
    a = ap.parse_args()
    j, bn = read(a.src)
    keep_t = [t for t in a.targets.split(',') if t]
    nodes = j['nodes']
    # 1. meshes to keep
    for n in nodes:
        if 'mesh' in n and a.keep_mesh and a.keep_mesh not in n.get('name', ''):
            del n['mesh']; n.pop('skin', None); n.pop('weights', None)
    used_mesh = sorted({n['mesh'] for n in nodes if 'mesh' in n})
    mesh_map = {o: i for i, o in enumerate(used_mesh)}
    tmap = {}   # old mesh -> {old target idx: new idx}
    meshes = []
    for o in used_mesh:
        m = j['meshes'][o]
        names = m.get('extras', {}).get('targetNames', [])
        if names:
            keep = [i for i, nm in enumerate(names) if nm in keep_t]
            tmap[o] = {old: new for new, old in enumerate(keep)}
            for pr in m['primitives']:
                if 'targets' in pr:
                    pr['targets'] = [pr['targets'][i] for i in keep]
                    if not pr['targets']: del pr['targets']
                pr.get('extras', {}).pop('targetNames', None)
            m['extras']['targetNames'] = [names[i] for i in keep]
            if not keep: del m['extras']['targetNames']
            if 'weights' in m:
                m['weights'] = [m['weights'][i] for i in keep] or None
                if m['weights'] is None: del m['weights']
        meshes.append(m)
    node_mesh_old = {}
    for i, n in enumerate(nodes):
        if 'mesh' in n:
            node_mesh_old[i] = n['mesh']; n['mesh'] = mesh_map[n['mesh']]
    j['meshes'] = meshes
    # 2. materials
    used_mat = sorted({pr['material'] for m in meshes for pr in m['primitives'] if 'material' in pr})
    mat_map = {o: i for i, o in enumerate(used_mat)}
    for m in meshes:
        for pr in m['primitives']:
            if 'material' in pr: pr['material'] = mat_map[pr['material']]
    j['materials'] = [j['materials'][o] for o in used_mat]
    # 3. VRM expressions / meta
    vrm = j.get('extensions', {}).get('VRMC_vrm', {})
    vrm.get('meta', {}).pop('thumbnailImage', None)
    ex = vrm.get('expressions', {})
    for group in ('preset', 'custom'):
        for name, e in list(ex.get(group, {}).items()):
            binds = []
            for b in e.get('morphTargetBinds', []):
                om = node_mesh_old.get(b['node'])
                if om is None or b['index'] not in tmap.get(om, {}): continue
                b['index'] = tmap[om][b['index']]; binds.append(b)
            e['morphTargetBinds'] = binds
            for key in ('materialColorBinds', 'textureTransformBinds'):
                e[key] = [dict(b, material=mat_map[b['material']]) for b in e.get(key, []) if b['material'] in mat_map]
    fp = vrm.get('firstPerson', {})
    if 'meshAnnotations' in fp:
        fp['meshAnnotations'] = [x for x in fp['meshAnnotations'] if 'mesh' in nodes[x['node']]]
    # 4. textures and images
    refs = []; tex_refs(j['materials'], refs)
    used_tex = sorted({r['index'] for r in refs})
    tex_map = {o: i for i, o in enumerate(used_tex)}
    for r in refs: r['index'] = tex_map[r['index']]
    textures = [j['textures'][o] for o in used_tex]
    used_img = sorted({t['source'] for t in textures if 'source' in t})
    img_map = {o: i for i, o in enumerate(used_img)}
    for t in textures:
        if 'source' in t: t['source'] = img_map[t['source']]
    j['textures'] = textures
    j['images'] = [j['images'][o] for o in used_img]
    # 5. accessors
    acc_used = set()
    for m in meshes:
        for pr in m['primitives']:
            acc_used.update(pr['attributes'].values())
            if 'indices' in pr: acc_used.add(pr['indices'])
            for t in pr.get('targets', []): acc_used.update(t.values())
    for s in j.get('skins', []):
        if 'inverseBindMatrices' in s: acc_used.add(s['inverseBindMatrices'])
    used_acc = sorted(acc_used)
    acc_map = {o: i for i, o in enumerate(used_acc)}
    for m in meshes:
        for pr in m['primitives']:
            pr['attributes'] = {k: acc_map[v] for k, v in pr['attributes'].items()}
            if 'indices' in pr: pr['indices'] = acc_map[pr['indices']]
            if 'targets' in pr: pr['targets'] = [{k: acc_map[v] for k, v in t.items()} for t in pr['targets']]
    for s in j.get('skins', []):
        if 'inverseBindMatrices' in s: s['inverseBindMatrices'] = acc_map[s['inverseBindMatrices']]
    j['accessors'] = [j['accessors'][o] for o in used_acc]
    # 6. bufferViews + binary
    bv_used = sorted({a_['bufferView'] for a_ in j['accessors'] if 'bufferView' in a_} | {im['bufferView'] for im in j['images'] if 'bufferView' in im})
    out = bytearray(); bv_map = {}; views = []
    for o in bv_used:
        v = dict(j['bufferViews'][o])
        out += b'\0' * ((16 - len(out) % 16) % 16)
        start = v.get('byteOffset', 0)
        chunk = bn[start:start + v['byteLength']]
        v['byteOffset'] = len(out); v['buffer'] = 0
        out += chunk; bv_map[o] = len(views); views.append(v)
    for a_ in j['accessors']:
        if 'bufferView' in a_: a_['bufferView'] = bv_map[a_['bufferView']]
    for im in j['images']:
        if 'bufferView' in im: im['bufferView'] = bv_map[im['bufferView']]
    j['bufferViews'] = views
    j['buffers'] = [{'byteLength': len(out)}]
    write(a.dst, j, bytes(out))
    print('%s: %d KB -> %d KB' % (a.src.split('/')[-1], len(bn) // 1024, len(out) // 1024))

main()

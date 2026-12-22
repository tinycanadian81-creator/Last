import os, json, struct, math

def parse_png_wh(data):
    if len(data) >= 24 and data[:8] == b'\x89PNG\r\n\x1a\n':
        return struct.unpack('>II', data[16:24])
    return None

def parse_jpeg_wh(data):
    if len(data) < 4 or data[:2] != b'\xff\xd8':
        return None
    i = 2
    while i < len(data) - 1:
        if data[i] != 0xff:
            i += 1
            continue
        while i < len(data) and data[i] == 0xff:
            i += 1
        if i >= len(data): break
        m = data[i]; i += 1
        if m in (0xD8, 0xD9, 0x01) or (0xD0 <= m <= 0xD7): continue
        if i + 2 > len(data): break
        l = struct.unpack('>H', data[i:i+2])[0]
        if m in (0xC0, 0xC1, 0xC2, 0xC3):
            if i + 7 <= len(data):
                h, w = struct.unpack('>HH', data[i+3:i+7])
                return (w, h)
        i += l
    return None

def is_pot(n):
    return n > 0 and (n & (n - 1)) == 0

def validate_glb(fp):
    issues = []
    raw = open(fp, 'rb').read()
    if len(raw) < 20:
        return {'ok': False, 'issues': ['file too small']}
    magic, version, total_len = struct.unpack('<4sII', raw[:12])
    if magic != b'glTF' or version != 2:
        return {'ok': False, 'issues': [f'bad header magic={magic} ver={version}']}
    if total_len != len(raw):
        issues.append(f'header total_len {total_len} != file size {len(raw)}')

    pos = 12
    gltf = None
    bin_data = b''
    while pos + 8 <= len(raw):
        clen, ctype = struct.unpack('<II', raw[pos:pos+8])
        cdata = raw[pos+8:pos+8+clen]
        if pos + 8 + clen > len(raw):
            issues.append('truncated chunk')
            break
        if ctype == 0x4E4F534A:
            gltf = json.loads(cdata.decode('utf-8'))
        elif ctype == 0x004E4942:
            bin_data = cdata
        pos += 8 + clen

    if gltf is None:
        return {'ok': False, 'issues': ['missing JSON chunk']}

    bvs = gltf.get('bufferViews', [])
    accs = gltf.get('accessors', [])
    meshes = gltf.get('meshes', [])
    mats = gltf.get('materials', [])
    imgs = gltf.get('images', [])
    skins = gltf.get('skins', [])
    anims = gltf.get('animations', [])
    nodes = gltf.get('nodes', [])
    exts = gltf.get('extensionsUsed', [])

    if 'KHR_materials_pbrSpecularGlossiness' in exts:
        issues.append('deprecated KHR_materials_pbrSpecularGlossiness still present')

    for n in nodes:
        nm = n.get('name', '')
        if 'VRaySun' in nm or 'PhysCamera' in nm:
            issues.append(f'aux node remains: {nm}')
        if 'camera' in n:
            issues.append(f'camera node remains: {nm}')

    for idx, bv in enumerate(bvs):
        end = bv.get('byteOffset', 0) + bv.get('byteLength', 0)
        if end > len(bin_data):
            issues.append(f'bufferView {idx} out of bounds ({end} > {len(bin_data)})')

    total_tris = 0
    total_verts = 0
    uv0_ok = 0
    norm_ok = 0
    total_prims = 0
    bbox_min = [1e30, 1e30, 1e30]
    bbox_max = [-1e30, -1e30, -1e30]
    for m in meshes:
        for p in m.get('primitives', []):
            total_prims += 1
            attrs = p.get('attributes', {})
            if 'POSITION' not in attrs:
                issues.append('primitive missing POSITION')
                continue
            acc = accs[attrs['POSITION']]
            total_verts += acc.get('count', 0)
            mn = acc.get('min')
            mx = acc.get('max')
            if mn and mx and len(mn) == 3 and len(mx) == 3:
                for k in range(3):
                    if not (math.isfinite(mn[k]) and math.isfinite(mx[k])):
                        issues.append('non-finite POSITION bounds')
                    else:
                        bbox_min[k] = min(bbox_min[k], mn[k])
                        bbox_max[k] = max(bbox_max[k], mx[k])
            if 'TEXCOORD_0' in attrs: uv0_ok += 1
            if 'NORMAL' in attrs: norm_ok += 1
            ic = accs[p['indices']]['count'] if 'indices' in p else acc['count']
            total_tris += ic // 3

    non_pot = []
    total_vram_mb = 0.0
    for idx, im in enumerate(imgs):
        if 'bufferView' in im:
            bv = bvs[im['bufferView']]
            idata = bin_data[bv.get('byteOffset', 0):bv.get('byteOffset', 0)+bv.get('byteLength', 0)]
            wh = parse_png_wh(idata) or parse_jpeg_wh(idata)
            if not wh:
                issues.append(f'image {idx} unrecognized header')
            else:
                w, h = wh
                total_vram_mb += (w * h * 4 * 1.3333) / (1024 * 1024)
                if not (is_pot(w) and is_pot(h)):
                    non_pot.append(f'{w}x{h}')

    bbox = [round(bbox_max[k] - bbox_min[k], 3) for k in range(3)] if bbox_min[0] < 1e29 else None
    ds_count = sum(1 for m in mats if m.get('doubleSided', False))
    mat_names = [m.get('name', '') for m in mats]
    return {
        'ok': len(issues) == 0,
        'bytes': len(raw),
        'meshes': len(meshes),
        'prims': total_prims,
        'verts': total_verts,
        'tris': total_tris,
        'uv0': f'{uv0_ok}/{total_prims}',
        'norm': f'{norm_ok}/{total_prims}',
        'mats': len(mats),
        'mat_names': mat_names,
        'ds_mats': ds_count,
        'imgs': len(imgs),
        'non_pot': non_pot,
        'vram_mb': round(total_vram_mb, 2),
        'skins': len(skins),
        'anims': len(anims),
        'exts': exts,
        'bbox': bbox,
        'issues': issues,
    }

def main():
    metrics = json.load(open('Reports/asset_metrics.json'))
    orig_map = {m['id']: m['source'] for m in metrics['models']}

    qa_results = {'optimized': [], 'lods': [], 'textures': []}
    print('=== QA: Assets_Optimized/*.glb ===')
    all_ok = True
    for fn in sorted(os.listdir('Assets_Optimized')):
        if not fn.endswith('.glb'): continue
        aid = fn[:-4]
        fp = os.path.join('Assets_Optimized', fn)
        res = validate_glb(fp)
        if aid in orig_map and os.path.exists(orig_map[aid]):
            ores = validate_glb(orig_map[aid])
            res['orig_bbox'] = ores['bbox']
            res['orig_skins'] = ores['skins']
            res['orig_anims'] = ores['anims']
            res['orig_uv0'] = ores['uv0']
            res['orig_mat_names'] = ores['mat_names'] if aid == 'btr80a' else []
            if ores['skins'] != res['skins']:
                res['issues'].append(f"SKIN COUNT CHANGED: {ores['skins']} -> {res['skins']}")
                res['ok'] = False
            if ores['anims'] != res['anims']:
                res['issues'].append(f"ANIM COUNT CHANGED: {ores['anims']} -> {res['anims']}")
                res['ok'] = False
            if aid == 'btr80a' and set(ores['mat_names']) != set(res['mat_names']):
                res['issues'].append(f"BTR80A MATERIAL NAMES CHANGED: {ores['mat_names']} -> {res['mat_names']}")
                res['ok'] = False
        qa_results['optimized'].append({'file': fn, **res})
        if not res['ok'] or res['non_pot']:
            all_ok = False
        status = 'PASS' if (res['ok'] and not res['non_pot']) else 'WARN'
        print(f"  [{status}] {fn:24s} | {res['bytes']/1048576:5.2f} MiB | M={res['meshes']:3d} T={res['tris']:6d} | UV0={res['uv0']:7s} N={res['norm']:7s} | DS={res['ds_mats']:2d}/{res['mats']:2d} | VRAM={res['vram_mb']:5.2f} | nonPOT={res['non_pot']} | skins={res['skins']} anims={res['anims']} | bbox={res['bbox']} vs {res.get('orig_bbox')} | issues={res['issues']}")

    print('\n=== QA: Assets_LOD/*/*.glb ===')
    lod_pass = 0
    lod_total = 0
    lod_issues = []
    for aid in sorted(os.listdir('Assets_LOD')):
        adir = os.path.join('Assets_LOD', aid)
        if not os.path.isdir(adir): continue
        for fn in sorted(os.listdir(adir)):
            if not fn.endswith('.glb'): continue
            lod_total += 1
            res = validate_glb(os.path.join(adir, fn))
            qa_results['lods'].append({'file': f'{aid}/{fn}', 'ok': res['ok'], 'bytes': res['bytes'], 'tris': res['tris'], 'issues': res['issues']})
            if res['ok']: lod_pass += 1
            else: lod_issues.append((f'{aid}/{fn}', res['issues']))
    print(f"  LOD files valid: {lod_pass}/{lod_total} | issues: {lod_issues}")

    print('\n=== QA: Assets_Textures/* ===')
    for fn in sorted(os.listdir('Assets_Textures')):
        fp = os.path.join('Assets_Textures', fn)
        raw = open(fp, 'rb').read()
        wh = parse_png_wh(raw) or parse_jpeg_wh(raw)
        pot = bool(wh and is_pot(wh[0]) and is_pot(wh[1]))
        qa_results['textures'].append({'file': fn, 'bytes': len(raw), 'res': f'{wh[0]}x{wh[1]}' if wh else '?', 'pot': pot})
        print(f"  [{'PASS' if pot else 'FAIL'}] {fn:28s} | {len(raw):7d} B | {wh[0]}x{wh[1]} | POT={pot}")

    with open('Reports/qa_validation.json', 'w') as f:
        json.dump(qa_results, f, indent=2)
    print(f"\nOVERALL OPTIMIZED GLB VALIDATION: {'ALL PASS' if all_ok else 'CHECK WARNINGS'}")

if __name__ == '__main__':
    main()

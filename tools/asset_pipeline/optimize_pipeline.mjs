import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import {
  dedup,
  prune,
  weld,
  flatten,
  join,
  metalRough,
  simplify,
} from '@gltf-transform/functions';
import { MeshoptSimplifier } from 'meshoptimizer';

const require = createRequire(import.meta.url);
const sharp = require('sharp');

const ROOT = process.cwd();
const PROFILES_PATH = path.join(ROOT, 'tools/asset_pipeline/profiles.json');
const OUT_OPT_DIR = path.join(ROOT, 'Assets_Optimized');
const OUT_LOD_DIR = path.join(ROOT, 'Assets_LOD');
const OUT_TEX_DIR = path.join(ROOT, 'Assets_Textures');
const OUT_REPORT_DIR = path.join(ROOT, 'Reports');

fs.mkdirSync(OUT_OPT_DIR, { recursive: true });
fs.mkdirSync(OUT_LOD_DIR, { recursive: true });
fs.mkdirSync(OUT_TEX_DIR, { recursive: true });
fs.mkdirSync(OUT_REPORT_DIR, { recursive: true });

function floorPow2(n) {
  if (n <= 2) return Math.max(1, n);
  return 1 << Math.floor(Math.log2(n));
}

function getDocStats(doc) {
  const root = doc.getRoot();
  let meshes = 0;
  let prims = 0;
  let verts = 0;
  let tris = 0;
  for (const m of root.listMeshes()) {
    meshes++;
    for (const p of m.listPrimitives()) {
      prims++;
      const pos = p.getAttribute('POSITION');
      const vc = pos ? pos.getCount() : 0;
      verts += vc;
      const idx = p.getIndices();
      const ic = idx ? idx.getCount() : vc;
      const mode = p.getMode();
      if (mode === 4) tris += Math.floor(ic / 3);
      else if (mode === 5 || mode === 6) tris += Math.max(0, ic - 2);
    }
  }
  const mats = root.listMaterials();
  const dsMats = mats.filter((m) => m.getDoubleSided()).length;
  const texs = root.listTextures();
  const skins = root.listSkins();
  const anims = root.listAnimations();
  const exts = root.listExtensionsUsed().map((e) => e.extensionName);
  return {
    meshes,
    prims,
    verts,
    tris,
    materials: mats.length,
    doubleSidedMats: dsMats,
    textures: texs.length,
    skins: skins.length,
    animations: anims.length,
    extensions: exts,
  };
}

function classifyTextures(doc) {
  const normalSet = new Set();
  const dataSet = new Set(); // metallicRoughness, occlusion
  const colorSet = new Set();
  for (const mat of doc.getRoot().listMaterials()) {
    if (mat.getNormalTexture()) normalSet.add(mat.getNormalTexture());
    if (mat.getMetallicRoughnessTexture()) dataSet.add(mat.getMetallicRoughnessTexture());
    if (mat.getOcclusionTexture()) dataSet.add(mat.getOcclusionTexture());
    if (mat.getBaseColorTexture()) colorSet.add(mat.getBaseColorTexture());
    if (mat.getEmissiveTexture()) colorSet.add(mat.getEmissiveTexture());
  }
  return { normalSet, dataSet, colorSet };
}

async function optimizeEmbeddedTextures(doc, opts) {
  const { maxTextureSize, maxTextureSizeWide, jpegQuality } = opts;
  const { normalSet, dataSet } = classifyTextures(doc);
  const root = doc.getRoot();
  let vramBeforeBytes = 0;
  let vramAfterBytes = 0;
  let resizedCount = 0;
  let reencodedCount = 0;

  for (const tex of root.listTextures()) {
    const imgBuf = tex.getImage();
    if (!imgBuf || imgBuf.byteLength === 0) continue;
    const isNormal = normalSet.has(tex);
    const isData = dataSet.has(tex);

    let meta;
    try {
      meta = await sharp(Buffer.from(imgBuf)).metadata();
    } catch {
      continue;
    }
    const w0 = meta.width || 0;
    const h0 = meta.height || 0;
    if (!w0 || !h0) continue;
    vramBeforeBytes += Math.round(w0 * h0 * 4 * 1.3333);

    // Preserve tiny utility textures like 2x1 color strips
    if (w0 <= 4 && h0 <= 4) {
      vramAfterBytes += Math.round(w0 * h0 * 4 * 1.3333);
      continue;
    }

    const cap = maxTextureSizeWide && w0 !== h0 ? maxTextureSizeWide : maxTextureSize;
    const tw = Math.min(floorPow2(w0), cap);
    const th = Math.min(floorPow2(h0), maxTextureSize);
    const needsResize = tw !== w0 || th !== h0;

    let hasAlpha = Boolean(meta.hasAlpha);
    if (hasAlpha) {
      // Check if alpha channel is actually used (not all 255)
      try {
        const stats = await sharp(Buffer.from(imgBuf)).stats();
        if (stats.channels.length >= 4 && stats.channels[3].min >= 254) {
          hasAlpha = false;
        }
      } catch {
        // Keep alpha conservatively
      }
    }

    let pipeline = sharp(Buffer.from(imgBuf));
    if (needsResize) {
      pipeline = pipeline.resize(tw, th, {
        fit: 'fill',
        kernel: isNormal ? 'lanczos3' : 'lanczos3',
      });
      resizedCount++;
    }

    let outBuf;
    let outMime;
    if (isNormal || isData || hasAlpha) {
      // Keep lossless PNG for normal maps, PBR metallic-roughness/AO, and real alpha
      outBuf = await pipeline.png({ compressionLevel: 9, palette: false }).toBuffer();
      outMime = 'image/png';
    } else {
      // Re-encode opaque RGB albedo/emissive to compact mozjpeg
      outBuf = await pipeline
        .flatten({ background: { r: 0, g: 0, b: 0 } })
        .jpeg({ quality: jpegQuality, mozjpeg: true })
        .toBuffer();
      outMime = 'image/jpeg';
    }

    // Only replace if resized, format changed to fix non-POT/alpha, or strictly smaller
    if (needsResize || outMime !== tex.getMimeType() || outBuf.byteLength < imgBuf.byteLength) {
      tex.setImage(new Uint8Array(outBuf));
      tex.setMimeType(outMime);
      reencodedCount++;
      vramAfterBytes += Math.round(tw * th * 4 * 1.3333);
    } else {
      vramAfterBytes += Math.round(w0 * h0 * 4 * 1.3333);
    }
  }

  return {
    vramBeforeMiB: +(vramBeforeBytes / (1024 * 1024)).toFixed(2),
    vramAfterMiB: +(vramAfterBytes / (1024 * 1024)).toFixed(2),
    resizedCount,
    reencodedCount,
  };
}

function stripAuxiliaryNodes(doc, patterns = []) {
  const root = doc.getRoot();
  let removed = 0;
  for (const node of [...root.listNodes()]) {
    const name = node.getName() || '';
    const hasCam = typeof node.getCamera === 'function' && node.getCamera() !== null;
    const isAuxName = patterns.some((p) => name.includes(p));
    const hasLightExt = node.listExtensions().some((e) => e.extensionName === 'KHR_lights_punctual');
    if ((hasCam || isAuxName || hasLightExt) && !node.getMesh() && node.listChildren().length === 0) {
      node.dispose();
      removed++;
    }
  }
  return removed;
}

function tuneMaterialsForMobile(doc, disableDoubleSidedOpaque, keepDoubleSidedBlendMask) {
  let dsDisabled = 0;
  for (const mat of doc.getRoot().listMaterials()) {
    const alphaMode = mat.getAlphaMode();
    if (alphaMode === 'OPAQUE') {
      if (disableDoubleSidedOpaque && mat.getDoubleSided()) {
        mat.setDoubleSided(false);
        dsDisabled++;
      }
    } else if (keepDoubleSidedBlendMask) {
      // Keep doubleSided on transparent/masked glass, foliage, decals
    }
  }
  return dsDisabled;
}

function stripSpecGlossExtensions(doc) {
  for (const ext of doc.getRoot().listExtensionsUsed()) {
    if (ext.extensionName === 'KHR_materials_pbrSpecularGlossiness') {
      ext.dispose();
    }
  }
}

async function processSingleAsset(entry, config, io) {
  const srcPath = path.join(ROOT, entry.source);
  if (!fs.existsSync(srcPath)) {
    throw new Error(`Missing source: ${srcPath}`);
  }
  const baseProfile = config.profiles[entry.profile];
  const opts = { ...baseProfile, ...entry };

  const origSize = fs.statSync(srcPath).size;
  const doc = await io.read(srcPath);
  const beforeStats = getDocStats(doc);

  const actions = [];

  // 1. Strip auxiliary cameras / V-Ray lights
  const auxRemoved = stripAuxiliaryNodes(doc, opts.stripAuxNames || []);
  if (auxRemoved > 0) actions.push(`stripped_${auxRemoved}_aux_nodes`);

  // 2. Convert deprecated KHR_materials_pbrSpecularGlossiness -> pbrMetallicRoughness
  if (opts.convertSpecGloss || beforeStats.extensions.includes('KHR_materials_pbrSpecularGlossiness')) {
    await doc.transform(metalRough());
    stripSpecGlossExtensions(doc);
    actions.push('converted_spec_gloss_to_metal_rough');
  }

  // 3. Deduplicate & prune before heavy ops
  await doc.transform(dedup(), prune({ keepLeaves: Boolean(opts.skinned || beforeStats.animations > 0) }));
  actions.push('dedup_prune');

  // 4. Tune doubleSided for mobile TBDR GPU
  const dsDisabled = tuneMaterialsForMobile(
    doc,
    Boolean(opts.disableDoubleSidedOpaque),
    opts.keepDoubleSidedBlendMask !== false,
  );
  if (dsDisabled > 0) actions.push(`disabled_double_sided_${dsDisabled}`);

  // 5. Flatten & join static meshes by material (massive draw call savings)
  if (opts.flattenNodes && !opts.skinned && beforeStats.skins === 0 && beforeStats.animations === 0) {
    await doc.transform(flatten());
    actions.push('flatten');
  }
  if (opts.joinStaticMeshes && !opts.skinned && beforeStats.skins === 0 && beforeStats.animations === 0) {
    await doc.transform(join({ keepNamed: false }));
    actions.push('join_by_material');
  }

  // 6. Optimize embedded textures (POT, alpha-safe, PNG for normal/MR/alpha, JPEG for opaque RGB)
  const texReport = await optimizeEmbeddedTextures(doc, opts);
  if (texReport.reencodedCount > 0 || texReport.resizedCount > 0) {
    actions.push(`textures_opt_${texReport.reencodedCount}(resized_${texReport.resizedCount})`);
  }

  // 7. Weld vertices before simplification
  await doc.transform(weld({ tolerance: 0.0001 }));
  actions.push('weld');

  // 8. LOD0 simplification (if above target tris)
  const postPrepStats = getDocStats(doc);
  const lockBorder = Boolean(opts.lockBorder);
  if (opts.lod0TargetTris && postPrepStats.tris > opts.lod0TargetTris * 1.05) {
    const ratio = Math.max(0.05, Math.min(1.0, opts.lod0TargetTris / postPrepStats.tris));
    await doc.transform(
      simplify({
        simplifier: MeshoptSimplifier,
        ratio,
        error: opts.simplifyErrorLod0 ?? 0.03,
        lockBorder,
      }),
    );
    await doc.transform(prune({ keepLeaves: Boolean(opts.skinned || beforeStats.animations > 0) }));
    actions.push(`lod0_simplify_ratio_${ratio.toFixed(3)}`);
  }

  // Write optimized LOD0
  const optFile = path.join(OUT_OPT_DIR, `${entry.id}.glb`);
  await io.write(optFile, doc);
  const optSize = fs.statSync(optFile).size;
  const afterStats = getDocStats(doc);

  // Copy LOD0 into Assets_LOD/<id>/
  const lodAssetDir = path.join(OUT_LOD_DIR, entry.id);
  fs.mkdirSync(lodAssetDir, { recursive: true });
  const lodResults = {
    LOD0: {
      file: `Assets_LOD/${entry.id}/${entry.id}_LOD0.glb`,
      bytes: optSize,
      verts: afterStats.verts,
      tris: afterStats.tris,
      distance: config.target.lodDistancesMeters.LOD0,
    },
  };
  fs.copyFileSync(optFile, path.join(lodAssetDir, `${entry.id}_LOD0.glb`));

  // Generate LOD1 / LOD2 / LOD3 from LOD0
  for (const level of ['LOD1', 'LOD2', 'LOD3']) {
    const ratio = config.lodRatios[level];
    const lodDoc = await io.read(optFile);
    // Only simplify if meaningful (>120 tris)
    if (afterStats.tris > 120) {
      await lodDoc.transform(
        simplify({
          simplifier: MeshoptSimplifier,
          ratio,
          error: Math.min(0.25, (opts.simplifyErrorLod ?? 0.04) * (level === 'LOD3' ? 2.5 : level === 'LOD2' ? 1.6 : 1.0)),
          lockBorder,
        }),
        prune({ keepLeaves: Boolean(opts.skinned || beforeStats.animations > 0) }),
      );
    }
    const lodPath = path.join(lodAssetDir, `${entry.id}_${level}.glb`);
    await io.write(lodPath, lodDoc);
    const lStats = getDocStats(lodDoc);
    lodResults[level] = {
      file: `Assets_LOD/${entry.id}/${entry.id}_${level}.glb`,
      bytes: fs.statSync(lodPath).size,
      verts: lStats.verts,
      tris: lStats.tris,
      distance: config.target.lodDistancesMeters[level],
    };
  }

  return {
    id: entry.id,
    category: entry.category,
    profile: entry.profile,
    source: entry.source,
    optimizedFile: `Assets_Optimized/${entry.id}.glb`,
    origSize,
    optSize,
    sizeReductionPct: +(((origSize - optSize) / origSize) * 100).toFixed(1),
    before: beforeStats,
    after: afterStats,
    textures: texReport,
    triReductionPct: beforeStats.tris > 0 ? +(((beforeStats.tris - afterStats.tris) / beforeStats.tris) * 100).toFixed(1) : 0,
    meshReductionPct: beforeStats.meshes > 0 ? +(((beforeStats.meshes - afterStats.meshes) / beforeStats.meshes) * 100).toFixed(1) : 0,
    actions,
    lods: lodResults,
  };
}

async function processStandaloneTextures() {
  const srcDir = path.join(ROOT, 'Assets_Original/local_textures');
  const results = [];
  const files = fs.readdirSync(srcDir).sort();
  for (const fn of files) {
    const src = path.join(srcDir, fn);
    const origBytes = fs.statSync(src).size;
    const meta = await sharp(src).metadata();
    const w0 = meta.width || 0;
    const h0 = meta.height || 0;
    const isNormal = fn.includes('_normal');
    const isFire = fn === 'fire_sheet_3x3.png';

    const vramBeforeMiB = +((w0 * h0 * 4 * 1.3333) / (1024 * 1024)).toFixed(2);
    let outName = fn;
    let tw = floorPow2(w0);
    let th = floorPow2(h0);
    if (isFire) {
      tw = 512;
      th = 512;
    }

    let p = sharp(src);
    if (tw !== w0 || th !== h0) {
      p = p.resize(tw, th, { fit: 'fill', kernel: 'lanczos3' });
    }

    let outBuf;
    let outFormat;
    if (isFire) {
      outBuf = await p.png({ compressionLevel: 9 }).toBuffer();
      outFormat = 'PNG (RGBA, POT)';
    } else if (isNormal) {
      // Save lossless PNG copy to stop JPEG artifact accumulation on normals
      outName = fn.replace(/\.jpg$/i, '.png');
      outBuf = await p.png({ compressionLevel: 9 }).toBuffer();
      outFormat = 'PNG (Normal lossless)';
    } else {
      const candidate = await p.jpeg({ quality: 86, mozjpeg: true }).toBuffer();
      if (tw === w0 && th === h0 && candidate.byteLength >= origBytes) {
        outBuf = fs.readFileSync(src);
        outFormat = 'JPEG (original kept)';
      } else {
        outBuf = candidate;
        outFormat = 'JPEG (mozjpeg q86)';
      }
    }

    const outPath = path.join(OUT_TEX_DIR, outName);
    fs.writeFileSync(outPath, outBuf);
    const vramAfterMiB = +((tw * th * 4 * 1.3333) / (1024 * 1024)).toFixed(2);
    const astc6MiB = +((tw * th * (16 / 36) * 1.3333) / (1024 * 1024)).toFixed(2);
    results.push({
      source: fn,
      output: `Assets_Textures/${outName}`,
      origBytes,
      optBytes: outBuf.byteLength,
      origRes: `${w0}x${h0}`,
      optRes: `${tw}x${th}`,
      format: outFormat,
      isNormal,
      hasAlpha: isFire,
      vramBeforeMiB,
      vramAfterMiB,
      estAstc6MiB: astc6MiB,
    });

    // Bonus 1024x1024 POT HQ variant for fire_sheet_3x3.png
    if (isFire) {
      const hqBuf = await sharp(src).resize(1024, 1024, { fit: 'fill', kernel: 'lanczos3' }).png({ compressionLevel: 9 }).toBuffer();
      fs.writeFileSync(path.join(OUT_TEX_DIR, 'fire_sheet_3x3_1024.png'), hqBuf);
    }
  }
  return results;
}

function writeGodotImportPresets(texResults) {
  const presetDir = path.join(OUT_REPORT_DIR, 'godot_import_presets');
  fs.mkdirSync(presetDir, { recursive: true });

  // Reference template for GL Compatibility + ETC2/ASTC VRAM compressed texture
  for (const t of texResults) {
    const fileName = path.basename(t.output);
    const resPath = `res://textures/external/${fileName}`;
    const normalFlag = t.isNormal ? 1 : 0;
    const content = `[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="${resPath}"

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map=${normalFlag}
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=1
`;
    fs.writeFileSync(path.join(presetDir, `${fileName}.import.template`), content);
  }

  // Reference template for external GLB scene import (GL Compatibility + ETC2/ASTC)
  const glbTemplate = `[remap]

importer="scene"
type="PackedScene"

[params]

nodes/root_type=""
nodes/root_name=""
nodes/root_script=null
array_mesh/deduplicate_surfaces=true
nodes/apply_root_scale=true
nodes/root_scale=1.0
nodes/import_as_skeleton_bones=false
nodes/use_name_suffixes=true
nodes/use_node_type_suffixes=true
meshes/ensure_tangents=true
meshes/generate_lods=true
meshes/create_shadow_meshes=true
meshes/light_baking=0
meshes/force_disable_compression=false
skins/use_named_skins=true
animation/import=true
animation/fps=30
animation/trimming=false
animation/remove_immutable_tracks=true
animation/import_rest_as_RESET=false
materials/extract=0
gltf/naming_version=2
gltf/embedded_image_handling=1
gltf/texture_map_mode=1
`;
  fs.writeFileSync(path.join(presetDir, 'external_model.glb.import.template'), glbTemplate);
}

async function main() {
  await MeshoptSimplifier.ready;
  const config = JSON.parse(fs.readFileSync(PROFILES_PATH, 'utf8'));
  const io = new NodeIO().registerExtensions(ALL_EXTENSIONS);

  console.log(`=== LAST TANK 3D ASSET OPTIMIZATION PIPELINE ===`);
  console.log(`Processing ${config.assets.length} GLB models...`);

  const modelReports = [];
  for (const entry of config.assets) {
    process.stdout.write(`-> ${entry.id} ... `);
    try {
      const r = await processSingleAsset(entry, config, io);
      modelReports.push(r);
      console.log(
        `OK | ${(r.origSize / 1048576).toFixed(2)}->${(r.optSize / 1048576).toFixed(2)} MiB (${r.sizeReductionPct}%) | ` +
        `M ${r.before.meshes}->${r.after.meshes} | T ${r.before.tris}->${r.after.tris} (${r.triReductionPct}%) | ` +
        `VRAM ${r.textures.vramBeforeMiB}->${r.textures.vramAfterMiB} MiB | ` +
        `LOD1=${r.lods.LOD1.tris} LOD2=${r.lods.LOD2.tris} LOD3=${r.lods.LOD3.tris}`,
      );
    } catch (err) {
      console.log(`FAILED: ${err.message}`);
      modelReports.push({ id: entry.id, source: entry.source, error: err.message });
    }
  }

  console.log(`\nProcessing standalone textures...`);
  const texReports = await processStandaloneTextures();
  for (const t of texReports) {
    console.log(`-> ${t.source} -> ${t.output} | ${t.origRes}->${t.optRes} | ${t.origBytes}->${t.optBytes} B | VRAM ${t.vramBeforeMiB}->${t.vramAfterMiB} MiB (ASTC6~${t.estAstc6MiB} MiB)`);
  }

  writeGodotImportPresets(texReports);

  const summary = {
    generatedAt: new Date().toISOString(),
    target: config.target,
    models: modelReports,
    textures: texReports,
    skipped: config.skipped,
  };
  fs.writeFileSync(path.join(OUT_REPORT_DIR, 'asset_metrics.json'), JSON.stringify(summary, null, 2));

  // CSV export
  const csvHeader = [
    'id', 'category', 'orig_mib', 'opt_mib', 'size_red_pct',
    'meshes_before', 'meshes_after', 'tris_before', 'tris_after', 'tri_red_pct',
    'ds_before', 'ds_after', 'vram_before_mib', 'vram_after_mib',
    'lod1_tris', 'lod2_tris', 'lod3_tris', 'skins_after', 'anims_after', 'status'
  ].join(',');
  const csvRows = modelReports.map((r) => {
    if (r.error) return `${r.id},,,,,,,,,,,,,,,,,,,ERROR:${r.error.replace(/,/g, ';')}`;
    return [
      r.id, r.category,
      (r.origSize / 1048576).toFixed(2), (r.optSize / 1048576).toFixed(2), r.sizeReductionPct,
      r.before.meshes, r.after.meshes, r.before.tris, r.after.tris, r.triReductionPct,
      r.before.doubleSidedMats, r.after.doubleSidedMats, r.textures.vramBeforeMiB, r.textures.vramAfterMiB,
      r.lods.LOD1.tris, r.lods.LOD2.tris, r.lods.LOD3.tris,
      r.after.skins, r.after.animations, 'OK'
    ].join(',');
  });
  fs.writeFileSync(path.join(OUT_REPORT_DIR, 'asset_metrics.csv'), [csvHeader, ...csvRows].join('\n'));
  console.log(`\nSaved Reports/asset_metrics.json and Reports/asset_metrics.csv`);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});

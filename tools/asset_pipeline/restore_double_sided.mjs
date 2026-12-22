import fs from 'node:fs';
import path from 'node:path';
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';

const ROOT = process.cwd();

// Materials verified as thin sheets, fences, wires, foliage, glass, roofs, flat decals, or open road planes
const RESTORE_MAP = {
  military_base_2: ['barbwire', 'Tree_Base', 'Dry_Median_Tree', 'Trees_Sheet', 'Fence', 'RIver_Side_Fence', 'FAR_PLANE'],
  the_gray_house: ['trees', 'old_roof'],
  shopping_mall: ['ograda'],
  little_shop: ['wire_115115115', 'Roof_2', 'Roof_3'],
  country_house: ['Glass_01', 'Shifer_01', 'Shifer_2', 'grgrass'],
  house: ['roof'],
  russian_roads_pack: ['grass', 'Road', 'Road1', 'Road3', 'Road2x', 'Road2x2', 'RoadYard', 'bord'],
  traffic_light: ['plates'],
};

async function applyToFile(io, filePath, matNames) {
  const doc = await io.read(filePath);
  const restored = [];
  for (const m of doc.getRoot().listMaterials()) {
    const nm = m.getName();
    if (matNames.includes(nm) && !m.getDoubleSided()) {
      m.setDoubleSided(true);
      restored.push(nm);
    }
  }
  const totalDs = doc.getRoot().listMaterials().filter((m) => m.getDoubleSided()).length;
  const totalMats = doc.getRoot().listMaterials().length;
  if (restored.length > 0) {
    await io.write(filePath, doc);
  }
  return { restored, totalDs, totalMats };
}

async function main() {
  const io = new NodeIO().registerExtensions(ALL_EXTENSIONS);
  const metricsPath = path.join(ROOT, 'Reports/asset_metrics.json');
  const metrics = JSON.parse(fs.readFileSync(metricsPath, 'utf8'));
  const report = {};

  console.log('=== RESTORING NECESSARY doubleSided=true FLAGS ===');
  for (const [aid, matNames] of Object.entries(RESTORE_MAP)) {
    const optPath = path.join(ROOT, 'Assets_Optimized', `${aid}.glb`);
    const res = await applyToFile(io, optPath, matNames);
    let lodFilesUpdated = 0;
    for (const lv of ['LOD0', 'LOD1', 'LOD2', 'LOD3']) {
      const lp = path.join(ROOT, 'Assets_LOD', aid, `${aid}_${lv}.glb`);
      if (fs.existsSync(lp)) {
        const lres = await applyToFile(io, lp, matNames);
        if (lres.restored.length > 0) lodFilesUpdated++;
      }
    }
    report[aid] = { ...res, lodFilesUpdated };
    console.log(`  [${aid}] restored ${res.restored.length} mats: ${res.restored.join(', ')} | DS=${res.totalDs}/${res.totalMats} | LODs updated=${lodFilesUpdated}/4`);

    const mEntry = metrics.models.find((x) => x.id === aid);
    if (mEntry) {
      mEntry.after.doubleSidedMats = res.totalDs;
      if (!mEntry.actions.includes('restored_double_sided_qa')) {
        mEntry.actions.push('restored_double_sided_qa');
      }
    }
  }

  fs.writeFileSync(metricsPath, JSON.stringify(metrics, null, 2));
  fs.writeFileSync(path.join(ROOT, 'Reports/double_sided_audit.json'), JSON.stringify(report, null, 2));

  // Sync CSV
  const csvHeader = 'id,category,orig_mib,opt_mib,size_red_pct,meshes_before,meshes_after,tris_before,tris_after,tri_red_pct,ds_before,ds_after,vram_before_mib,vram_after_mib,lod1_tris,lod2_tris,lod3_tris,skins_after,anims_after,status';
  const csvRows = metrics.models.map((r) => [
    r.id, r.category, (r.origSize / 1048576).toFixed(2), (r.optSize / 1048576).toFixed(2), r.sizeReductionPct,
    r.before.meshes, r.after.meshes, r.before.tris, r.after.tris, r.triReductionPct,
    r.before.doubleSidedMats, r.after.doubleSidedMats, r.textures.vramBeforeMiB, r.textures.vramAfterMiB,
    r.lods.LOD1.tris, r.lods.LOD2.tris, r.lods.LOD3.tris, r.after.skins, r.after.animations, 'OK'
  ].join(','));
  fs.writeFileSync(path.join(ROOT, 'Reports/asset_metrics.csv'), [csvHeader, ...csvRows].join('\n'));

  const totalOrigDs = metrics.models.reduce((s, x) => s + x.before.doubleSidedMats, 0);
  const totalOptDs = metrics.models.reduce((s, x) => s + x.after.doubleSidedMats, 0);
  console.log(`\nUPDATED TOTAL doubleSided: ${totalOrigDs} -> ${totalOptDs} (${(((totalOrigDs - totalOptDs) / totalOrigDs) * 100).toFixed(1)}% still disabled)`);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});

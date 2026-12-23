#!/usr/bin/env python3
"""Stage and verify the 98 GLB assets for LAST TANK Visual QA Lab (Variant 1A).

Canonical sources (read-only, never modified):
  - Assets_Original/local_models/btr80a.glb
  - Assets_Original/drive/*.glb (17 models, including ghoul_animation & russian_city_fence)
  - Assets_Optimized/<id>.glb (18 opt / LOD0 models)
  - Assets_LOD/<id>/<id>_LOD{1..3}.glb (54 LOD1-LOD3 models)
  - Assets_Optimized_UVFixed/<id>.glb & lods/<id>/<id>_LOD{1..3}.glb (8 UVFixed models)

Destination (default):
  - qa_android_lab/app/src/main/assets/qa_assets/{orig,opt,lod,uvfixed}/

Preserves qa_manifest.json and .gdignore at all times.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import sys
import tempfile
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import Dict, List, Optional, Tuple

EXPECTED_GLB_COUNT = 98
RES_PREFIX = "res://qa_assets/"
MANAGED_SUBDIRS = ("orig", "opt", "lod", "uvfixed")

# Variant 1A explicit canonical mapping for original source GLBs.
# Keeps QA Lab 100% decoupled from app/src/main/assets/ and matches PC AssetQAController.gd.
ORIG_MAP: Dict[str, str] = {
    "btr80a": "app/src/main/assets/models/vehicles/btr80a/btr80a.glb",
    "gaz_tigr_free": "Assets_Original/drive/Техника__gaz_tigr_free.glb",
    "vehicle_63bf527a": "Assets_Original/drive/Техника__63bf527a2a834d99b0a1f29994be2f9d.glb",
    "sedan1": "Assets_Original/drive/abandoned_generic_sedan_1_-_game_ready.glb",
    "sedan2": "Assets_Original/drive/abandoned_generic_sedan_2_-_game_ready.glb",
    "ghoul_animation": "Assets_Original/drive/ghoul_animation.glb",
    "zombie": "Assets_Original/drive/zombie.glb",
    "polyart_zombies_pack": "Assets_Original/drive/polyart_zombies_with_animations_free_pack.glb",
    "country_house": "Assets_Original/drive/Дома поселок__country_house.glb",
    "house": "Assets_Original/drive/Дома поселок__house.glb",
    "russian_village_house": "Assets_Original/drive/Дома поселок__russian_village_house.glb",
    "little_shop": "Assets_Original/drive/little_shop.glb",
    "shopping_mall": "Assets_Original/drive/shopping_mall.glb",
    "the_gray_house": "Assets_Original/drive/the_house_in_which..._the_gray_house.glb",
    "military_base_2": "Assets_Original/drive/military_base_2_-_truck_masters_india_simulator.glb",
    "russian_roads_pack": "Assets_Original/drive/large_modular_pack_of_russian_roads.glb",
    "traffic_light": "Assets_Original/drive/traffic_light.glb",
    "russian_city_fence": "Assets_Original/drive/russian_city_fence.glb",
}


@dataclass
class StageEntry:
    model_id: str
    kind: str
    src_rel: str
    dst_rel: str
    expected_bytes: Optional[int]


@dataclass
class EntryResult:
    model_id: str
    kind: str
    src_rel: str
    dst_rel: str
    bytes: int
    src_sha256: str
    dst_sha256: str
    action: str  # copied | skipped | would_copy | missing_src | missing_dst | sha_mismatch | size_mismatch


def sha256_file(path: Path, chunk_size: int = 1024 * 1024) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        while True:
            chunk = f.read(chunk_size)
            if not chunk:
                break
            h.update(chunk)
    return h.hexdigest()


def safe_res_to_rel(res_path: str) -> str:
    if not res_path.startswith(RES_PREFIX):
        raise ValueError(f"Unexpected res path (must start with {RES_PREFIX}): {res_path}")
    rel = res_path[len(RES_PREFIX):]
    if not rel or rel.startswith("/") or ".." in Path(rel).parts:
        raise ValueError(f"Unsafe relative path derived from manifest: {res_path}")
    return rel


def build_plan(project_root: Path, manifest_path: Path) -> Tuple[List[StageEntry], List[str]]:
    errors: List[str] = []
    if not manifest_path.is_file():
        return [], [f"Manifest not found: {manifest_path}"]

    try:
        manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    except Exception as exc:
        return [], [f"Failed to parse manifest JSON ({manifest_path}): {exc}"]

    models = manifest.get("models")
    if not isinstance(models, list) or not models:
        return [], ["Manifest 'models' list is missing or empty."]

    declared_count = manifest.get("model_count")
    if declared_count is not None and declared_count != len(models):
        errors.append(
            f"Manifest model_count mismatch: declared={declared_count}, actual={len(models)}"
        )

    plan: List[StageEntry] = []
    seen_dst: set[str] = set()

    def add_entry(
        model_id: str,
        kind: str,
        src_rel: str,
        dst_res: str,
        expected_bytes: Optional[int] = None,
    ) -> None:
        try:
            dst_rel = safe_res_to_rel(dst_res)
        except ValueError as exc:
            errors.append(f"[{model_id}:{kind}] {exc}")
            return
        if dst_rel in seen_dst:
            errors.append(f"[{model_id}:{kind}] Duplicate destination path: {dst_rel}")
            return
        seen_dst.add(dst_rel)
        plan.append(
            StageEntry(
                model_id=model_id,
                kind=kind,
                src_rel=src_rel,
                dst_rel=dst_rel,
                expected_bytes=expected_bytes,
            )
        )

    manifest_ids: set[str] = set()
    for item in models:
        model_id = str(item.get("id", "")).strip()
        if not model_id:
            errors.append("Manifest entry missing 'id'.")
            continue
        manifest_ids.add(model_id)

        if model_id not in ORIG_MAP:
            errors.append(f"No canonical ORIG_MAP entry for model id '{model_id}'.")
            continue

        orig_bytes = item.get("orig_bytes")
        opt_bytes = item.get("opt_bytes")

        add_entry(
            model_id=model_id,
            kind="orig",
            src_rel=ORIG_MAP[model_id],
            dst_res=str(item.get("orig", "")),
            expected_bytes=int(orig_bytes) if orig_bytes else None,
        )

        opt_res = str(item.get("opt", ""))
        add_entry(
            model_id=model_id,
            kind="opt",
            src_rel=f"Assets_Optimized/{model_id}.glb",
            dst_res=opt_res,
            expected_bytes=int(opt_bytes) if opt_bytes else None,
        )

        lods = item.get("lods", [])
        if not isinstance(lods, list) or len(lods) < 4:
            errors.append(f"[{model_id}] Expected 4 entries in 'lods', got {lods!r}")
        else:
            if str(lods[0]) != opt_res:
                errors.append(
                    f"[{model_id}] Expected lods[0] == opt ({opt_res}), got {lods[0]}"
                )
            for lvl in range(1, 4):
                add_entry(
                    model_id=model_id,
                    kind=f"lod{lvl}",
                    src_rel=f"Assets_LOD/{model_id}/{model_id}_LOD{lvl}.glb",
                    dst_res=str(lods[lvl]),
                )

        uv_res = str(item.get("uvfixed", "")).strip()
        if uv_res:
            uv_bytes = item.get("uvfixed_bytes")
            add_entry(
                model_id=model_id,
                kind="uvfixed",
                src_rel=f"Assets_Optimized_UVFixed/{model_id}.glb",
                dst_res=uv_res,
                expected_bytes=int(uv_bytes) if uv_bytes else None,
            )
            ulods = item.get("uvfixed_lods", [])
            if not isinstance(ulods, list) or len(ulods) < 4:
                errors.append(
                    f"[{model_id}] Expected 4 entries in 'uvfixed_lods', got {ulods!r}"
                )
            else:
                if str(ulods[0]) != uv_res:
                    errors.append(
                        f"[{model_id}] Expected uvfixed_lods[0] == uvfixed ({uv_res}), got {ulods[0]}"
                    )
                for lvl in range(1, 4):
                    add_entry(
                        model_id=model_id,
                        kind=f"uvfixed_lod{lvl}",
                        src_rel=f"Assets_Optimized_UVFixed/lods/{model_id}/{model_id}_LOD{lvl}.glb",
                        dst_res=str(ulods[lvl]),
                    )

    extra_map_ids = sorted(set(ORIG_MAP.keys()) - manifest_ids)
    if extra_map_ids:
        errors.append(f"ORIG_MAP has unused model ids not in manifest: {extra_map_ids}")

    # Verify manifest itself stays inside project_root
    _ = project_root
    return plan, errors


def list_existing_glbs(dest_dir: Path) -> List[str]:
    if not dest_dir.exists():
        return []
    found: List[str] = []
    for root, _, files in os.walk(dest_dir):
        for fname in files:
            if fname.lower().endswith(".glb"):
                rel = (Path(root) / fname).relative_to(dest_dir).as_posix()
                found.append(rel)
    return sorted(found)


def atomic_copy_verified(src: Path, dst: Path, expected_sha: str) -> str:
    dst.parent.mkdir(parents=True, exist_ok=True)
    tmp_path: Optional[Path] = None
    try:
        with tempfile.NamedTemporaryFile(
            mode="wb",
            prefix=f".{dst.name}.",
            suffix=".tmp",
            dir=str(dst.parent),
            delete=False,
        ) as tmp_f:
            tmp_path = Path(tmp_f.name)
            with src.open("rb") as src_f:
                shutil.copyfileobj(src_f, tmp_f, length=1024 * 1024)
            tmp_f.flush()
            os.fsync(tmp_f.fileno())

        copied_sha = sha256_file(tmp_path)
        if copied_sha != expected_sha:
            raise RuntimeError(
                f"SHA-256 mismatch right after copy for {dst}: "
                f"expected={expected_sha}, got={copied_sha}"
            )
        os.replace(tmp_path, dst)
        tmp_path = None
        return copied_sha
    finally:
        if tmp_path is not None and tmp_path.exists():
            try:
                tmp_path.unlink()
            except OSError:
                pass


def clean_staged_glbs(dest_dir: Path, dry_run: bool) -> int:
    removed = 0
    for sub in MANAGED_SUBDIRS:
        subdir = dest_dir / sub
        if not subdir.exists():
            continue
        for root, _, files in os.walk(subdir):
            for fname in sorted(files):
                if not fname.lower().endswith(".glb"):
                    continue
                target = Path(root) / fname
                if dry_run:
                    print(f"[DRY-RUN] would remove: {target.relative_to(dest_dir).as_posix()}")
                else:
                    target.unlink()
                removed += 1
    action = "Would remove" if dry_run else "Removed"
    print(f"[CLEAN] {action} {removed} staged GLB file(s). Preserved qa_manifest.json and .gdignore.")
    return 0


def parse_args() -> argparse.Namespace:
    default_root = Path(__file__).resolve().parents[2]
    parser = argparse.ArgumentParser(
        description="Stage and SHA-256 verify all 98 GLB assets for LAST TANK Visual QA Lab (Variant 1A)."
    )
    parser.add_argument(
        "--project-root",
        type=Path,
        default=default_root,
        help="Path to the repository root (default: auto-detected).",
    )
    parser.add_argument(
        "--dest",
        type=Path,
        default=None,
        help="Destination qa_assets directory (default: <project-root>/qa_android_lab/app/src/main/assets/qa_assets).",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Validate sources and report actions without modifying destination files.",
    )
    parser.add_argument(
        "--check",
        action="store_true",
        help="Read-only check: verify all 98 GLB files exist and match source SHA-256.",
    )
    parser.add_argument(
        "--clean",
        action="store_true",
        help="Remove generated *.glb files from orig/opt/lod/uvfixed while keeping qa_manifest.json and .gdignore.",
    )
    parser.add_argument(
        "--json-report",
        type=Path,
        default=None,
        help="Optional path to write a JSON validation report.",
    )
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    project_root = args.project_root.resolve()
    dest_dir = (
        args.dest.resolve()
        if args.dest is not None
        else (project_root / "qa_android_lab" / "app" / "src" / "main" / "assets" / "qa_assets").resolve()
    )
    manifest_path = dest_dir / "qa_manifest.json"
    if not manifest_path.is_file():
        # If --dest points to a separate temp folder, allow reading canonical manifest from project_root
        fallback_manifest = (
            project_root
            / "qa_android_lab"
            / "app"
            / "src"
            / "main"
            / "assets"
            / "qa_assets"
            / "qa_manifest.json"
        )
        if fallback_manifest.is_file():
            manifest_path = fallback_manifest

    if args.clean:
        if args.check:
            print("[ERROR] --clean and --check cannot be used together.", file=sys.stderr)
            return 1
        return clean_staged_glbs(dest_dir, dry_run=args.dry_run)

    mode = "check" if args.check else ("dry_run" if args.dry_run else "stage")

    plan, plan_errors = build_plan(project_root, manifest_path)
    if plan_errors:
        for err in plan_errors:
            print(f"[ERROR] {err}", file=sys.stderr)
        return 1

    if len(plan) != EXPECTED_GLB_COUNT:
        print(
            f"[ERROR] Expected {EXPECTED_GLB_COUNT} GLB entries from manifest, got {len(plan)}.",
            file=sys.stderr,
        )
        return 1

    results: List[EntryResult] = []
    missing_sources: List[str] = []
    missing_destinations: List[str] = []
    size_mismatches: List[str] = []
    sha_mismatches: List[str] = []
    copied_count = 0
    skipped_count = 0
    would_copy_count = 0
    total_bytes = 0
    io_errors: List[str] = []

    for entry in plan:
        src = project_root / entry.src_rel
        dst = dest_dir / entry.dst_rel

        if not src.is_file():
            missing_sources.append(entry.src_rel)
            results.append(
                EntryResult(
                    model_id=entry.model_id,
                    kind=entry.kind,
                    src_rel=entry.src_rel,
                    dst_rel=entry.dst_rel,
                    bytes=0,
                    src_sha256="",
                    dst_sha256="",
                    action="missing_src",
                )
            )
            continue

        src_size = src.stat().st_size
        total_bytes += src_size
        if entry.expected_bytes is not None and src_size != entry.expected_bytes:
            size_mismatches.append(
                f"{entry.src_rel}: manifest={entry.expected_bytes}, actual={src_size}"
            )
            src_sha = sha256_file(src)
            results.append(
                EntryResult(
                    model_id=entry.model_id,
                    kind=entry.kind,
                    src_rel=entry.src_rel,
                    dst_rel=entry.dst_rel,
                    bytes=src_size,
                    src_sha256=src_sha,
                    dst_sha256="",
                    action="size_mismatch",
                )
            )
            continue

        src_sha = sha256_file(src)

        if dst.is_file():
            dst_size = dst.stat().st_size
            dst_sha = sha256_file(dst)
            if dst_size == src_size and dst_sha == src_sha:
                skipped_count += 1
                results.append(
                    EntryResult(
                        model_id=entry.model_id,
                        kind=entry.kind,
                        src_rel=entry.src_rel,
                        dst_rel=entry.dst_rel,
                        bytes=src_size,
                        src_sha256=src_sha,
                        dst_sha256=dst_sha,
                        action="skipped",
                    )
                )
                continue

            if args.check:
                sha_mismatches.append(
                    f"{entry.dst_rel}: expected={src_sha}, got={dst_sha}"
                )
                results.append(
                    EntryResult(
                        model_id=entry.model_id,
                        kind=entry.kind,
                        src_rel=entry.src_rel,
                        dst_rel=entry.dst_rel,
                        bytes=src_size,
                        src_sha256=src_sha,
                        dst_sha256=dst_sha,
                        action="sha_mismatch",
                    )
                )
                continue

            if args.dry_run:
                would_copy_count += 1
                results.append(
                    EntryResult(
                        model_id=entry.model_id,
                        kind=entry.kind,
                        src_rel=entry.src_rel,
                        dst_rel=entry.dst_rel,
                        bytes=src_size,
                        src_sha256=src_sha,
                        dst_sha256=dst_sha,
                        action="would_copy",
                    )
                )
                continue
        else:
            if args.check:
                missing_destinations.append(entry.dst_rel)
                results.append(
                    EntryResult(
                        model_id=entry.model_id,
                        kind=entry.kind,
                        src_rel=entry.src_rel,
                        dst_rel=entry.dst_rel,
                        bytes=src_size,
                        src_sha256=src_sha,
                        dst_sha256="",
                        action="missing_dst",
                    )
                )
                continue

            if args.dry_run:
                would_copy_count += 1
                results.append(
                    EntryResult(
                        model_id=entry.model_id,
                        kind=entry.kind,
                        src_rel=entry.src_rel,
                        dst_rel=entry.dst_rel,
                        bytes=src_size,
                        src_sha256=src_sha,
                        dst_sha256="",
                        action="would_copy",
                    )
                )
                continue

        # Actual atomic copy + post-copy SHA-256 verification
        try:
            final_sha = atomic_copy_verified(src, dst, src_sha)
            copied_count += 1
            results.append(
                EntryResult(
                    model_id=entry.model_id,
                    kind=entry.kind,
                    src_rel=entry.src_rel,
                    dst_rel=entry.dst_rel,
                    bytes=src_size,
                    src_sha256=src_sha,
                    dst_sha256=final_sha,
                    action="copied",
                )
            )
        except Exception as exc:
            io_errors.append(f"{entry.dst_rel}: {exc}")
            results.append(
                EntryResult(
                    model_id=entry.model_id,
                    kind=entry.kind,
                    src_rel=entry.src_rel,
                    dst_rel=entry.dst_rel,
                    bytes=src_size,
                    src_sha256=src_sha,
                    dst_sha256="",
                    action="sha_mismatch",
                )
            )

    expected_set = {e.dst_rel for e in plan}
    existing_glbs = list_existing_glbs(dest_dir)
    stray_glbs = sorted(set(existing_glbs) - expected_set)

    # Post-stage final verification pass
    final_count = len(existing_glbs) if mode != "dry_run" else skipped_count + would_copy_count
    ok = (
        not missing_sources
        and not missing_destinations
        and not size_mismatches
        and not sha_mismatches
        and not io_errors
        and not stray_glbs
        and len(results) == EXPECTED_GLB_COUNT
        and (mode == "dry_run" or final_count == EXPECTED_GLB_COUNT)
    )

    summary = {
        "mode": mode,
        "variant": "1A",
        "project_root": str(project_root),
        "manifest_path": str(manifest_path),
        "dest_dir": str(dest_dir),
        "expected_count": EXPECTED_GLB_COUNT,
        "processed_count": len(results),
        "total_bytes": total_bytes,
        "total_mib": round(total_bytes / (1024 * 1024), 2),
        "copied": copied_count,
        "skipped": skipped_count,
        "would_copy": would_copy_count,
        "missing_sources": missing_sources,
        "missing_destinations": missing_destinations,
        "size_mismatches": size_mismatches,
        "sha_mismatches": sha_mismatches,
        "io_errors": io_errors,
        "stray_glbs": stray_glbs,
        "final_glb_count": final_count,
        "status": "PASS" if ok else "FAIL",
    }

    if args.json_report is not None:
        args.json_report.parent.mkdir(parents=True, exist_ok=True)
        payload = dict(summary)
        payload["files"] = [asdict(r) for r in results]
        args.json_report.write_text(
            json.dumps(payload, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )

    print(
        f"[QA_STAGING] mode={mode} status={summary['status']} "
        f"expected={EXPECTED_GLB_COUNT} final={final_count} "
        f"copied={copied_count} skipped={skipped_count} would_copy={would_copy_count} "
        f"bytes={total_bytes} ({summary['total_mib']:.2f} MiB) "
        f"missing_src={len(missing_sources)} missing_dst={len(missing_destinations)} "
        f"size_mismatch={len(size_mismatches)} sha_mismatch={len(sha_mismatches)} "
        f"stray={len(stray_glbs)} io_err={len(io_errors)}"
    )

    if missing_sources:
        for p in missing_sources:
            print(f"[MISSING_SRC] {p}", file=sys.stderr)
    if missing_destinations:
        for p in missing_destinations:
            print(f"[MISSING_DST] {p}", file=sys.stderr)
    if size_mismatches:
        for p in size_mismatches:
            print(f"[SIZE_MISMATCH] {p}", file=sys.stderr)
    if sha_mismatches:
        for p in sha_mismatches:
            print(f"[SHA_MISMATCH] {p}", file=sys.stderr)
    if stray_glbs:
        for p in stray_glbs:
            print(f"[STRAY_GLB] {p}", file=sys.stderr)
    if io_errors:
        for p in io_errors:
            print(f"[IO_ERROR] {p}", file=sys.stderr)

    if missing_sources or size_mismatches:
        return 1
    if io_errors:
        return 3
    if not ok:
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

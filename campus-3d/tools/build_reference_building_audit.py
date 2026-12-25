"""Audit every campus building against the official-map reconstruction records.

The report deliberately keeps unresolved source-review items visible. A passed
collision test says nothing about façade or roof fidelity, so this tool checks
that each runtime building has a source footprint, a native asset, and a
matching individual-rebuild record before the visual review step.
"""
from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CAMPUSES = ("east", "middle", "west", "north", "south", "hightech")


def load(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def main() -> None:
    queue = load(ROOT / "data/reconstruction/reference_review_queue.json")
    queue_by_region: dict[str, list[dict]] = {c: [] for c in CAMPUSES}
    for item in queue.get("items", []):
        queue_by_region.setdefault(item.get("region", "unknown"), []).append(item)

    report: dict = {"official_source": "https://map.ustc.edu.cn/", "regions": {}, "checks": []}
    total_buildings = total_parts = 0
    for campus in CAMPUSES:
        runtime = load(ROOT / f"data/blender_models/{campus}_campus.json")
        rebuild = load(ROOT / f"data/reconstruction/individual_rebuild/{campus}.json")
        rebuild_ids = {str(item.get("id")): item for item in rebuild.get("buildings", [])}
        asset_set = {str(path) for path in runtime.get("assets", [])}
        registration = runtime.get("asset_registration", {})
        runtime_ids = {str(item.get("id", "")) for item in runtime.get("buildings", [])}
        covered_queue: list[dict] = []
        unresolved_queue: list[dict] = []
        for item in queue_by_region.get(campus, []):
            legacy_id = str(item.get("id", ""))
            # Older review records used an infill_<region>_<poi> alias. The
            # current runtime generally exposes the same POI as p<poi>.
            base_id = legacy_id.removeprefix(f"infill_{campus}_")
            candidates = {legacy_id, base_id, f"p{base_id}"}
            if runtime_ids.intersection(candidates):
                covered_queue.append(item)
            else:
                unresolved_queue.append(item)
        records = []
        region_issues = []
        for building in runtime.get("buildings", []):
            bid = str(building.get("id", ""))
            asset = str(building.get("glb", ""))
            parts = [p for p in runtime.get("parts", []) if str(p.get("building_id")) == bid]
            source = rebuild_ids.get(bid, {})
            source_parts = source.get("parts", []) if isinstance(source, dict) else []
            has_source_footprint = bool(parts) and all(
                bool(p.get("polygon")) for p in parts
            )
            asset_exists = bool(asset) and (ROOT / asset).is_file()
            source_exists = bid in rebuild_ids
            record = {
                "id": bid,
                "label": building.get("label", ""),
                "asset": asset,
                "asset_exists": asset_exists,
                "source_record": source_exists,
                "source_status": source.get("reference_status", "") if isinstance(source, dict) else "",
                "parts": len(parts),
                "source_parts": len(source_parts),
                "footprint": has_source_footprint,
                "clone_of": building.get("clone_of", ""),
                "registered": asset in registration,
            }
            records.append(record)
            if not asset_exists:
                region_issues.append(f"{bid}: missing native asset {asset}")
            if not source_exists:
                region_issues.append(f"{bid}: missing individual-rebuild source record")
            if not has_source_footprint:
                region_issues.append(f"{bid}: missing runtime polygon")
        total_buildings += len(records)
        total_parts += sum(item["parts"] for item in records)
        report["regions"][campus] = {
            "official_reference": f"assets/reconstruction/references/full_{campus}/official_zoom2.png",
            "buildings": len(records),
            "parts": sum(item["parts"] for item in records),
            "assets": len(asset_set),
            "registered_assets": len(registration),
            "queued_for_manual_visual_review": len(queue_by_region.get(campus, [])),
            "queue_covered_by_runtime": len(covered_queue),
            "queue_unresolved": len(unresolved_queue),
            "queue_unresolved_ids": [str(item.get("id", "")) for item in unresolved_queue],
            "issues": region_issues,
            "records": records,
        }
        report["checks"].append({
            "region": campus,
            "assets_ok": all(item["asset_exists"] for item in records),
            "source_records_ok": all(item["source_record"] for item in records),
            "footprints_ok": all(item["footprint"] for item in records),
            "issues": len(region_issues),
        })

    report["totals"] = {
        "buildings": total_buildings,
        "parts": total_parts,
        "queued_for_manual_visual_review": len(queue.get("items", [])),
    }
    out_json = ROOT / "tools/qa/building_reference_audit_all.json"
    out_json.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    lines = [
        "# USTC building reference audit",
        "",
        "Source reference [map.ustc.edu.cn](https://map.ustc.edu.cn/)",
        "",
        f"The audit covers {total_buildings} runtime buildings and {total_parts} traced parts.",
        f"The source-review queue still contains {len(queue.get('items', []))} records that require a human visual decision.",
        "",
        "| Campus | Buildings | Parts | Native assets | Registered | Queue | Covered | Unresolved | Issues |",
        "|---|---:|---:|---:|---:|---:|---:|---:|---:|",
    ]
    for campus in CAMPUSES:
        region = report["regions"][campus]
        lines.append(
            f"| {campus} | {region['buildings']} | {region['parts']} | {region['assets']} | "
            f"{region['registered_assets']} | {region['queued_for_manual_visual_review']} | "
            f"{region['queue_covered_by_runtime']} | {region['queue_unresolved']} | {len(region['issues'])} |"
        )
    lines += [
        "",
        "The queue is intentionally reported instead of being silently relabelled."
        " Runtime collision and count tests cannot establish façade fidelity.",
        "",
        "See `building_reference_audit_all.json` for the per-building records.",
    ]
    out_md = ROOT / "tools/qa/building_reference_audit_all.md"
    out_md.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("BUILDING_REFERENCE_AUDIT", total_buildings, "buildings", total_parts, "parts", "queue", len(queue.get("items", [])))
    for campus in CAMPUSES:
        region = report["regions"][campus]
        print(campus, "buildings=", region["buildings"], "parts=", region["parts"], "issues=", len(region["issues"]), "queue=", region["queued_for_manual_visual_review"])


if __name__ == "__main__":
    main()

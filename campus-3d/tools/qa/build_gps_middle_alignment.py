"""Build the GPS-backed middle-campus alignment layer.

The official USTC map remains the semantic source for labels and campus
features. OpenStreetMap contributes the top-down GPS geometry used to correct
the middle-campus road network and the Taoli Yuan area. The output is stored in
the same 1280x760 authoring space consumed by native_campus_builder.gd.
"""

from __future__ import annotations

import json
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
OSM = ROOT / "tools" / "qa" / "ustc_middle_osm.json"
OUT = ROOT / "data" / "reconstruction" / "gps_middle_alignment.json"

# Nominatim campus bounds for the OSM way representing USTC Middle Campus.
# The small margin keeps the road shoulders and the west tunnel approach in
# frame while preserving a deterministic, top-down GPS projection.
MIN_LON = 117.25455
MAX_LON = 117.26130
MIN_LAT = 31.83905
MAX_LAT = 31.84370
WORLD_W = 6144.0
WORLD_H = 4608.0
AUTHORING_FACTOR = 6.063157894736842  # native_campus_builder.gd middle factor


def gps_to_world(lat: float, lon: float) -> tuple[float, float]:
    x = (lon - MIN_LON) / (MAX_LON - MIN_LON) * WORLD_W
    y = (MAX_LAT - lat) / (MAX_LAT - MIN_LAT) * WORLD_H
    return x, y


def world_to_overview(p: tuple[float, float]) -> list[float]:
    return [round(p[0] / AUTHORING_FACTOR, 3), round(p[1] / AUTHORING_FACTOR, 3)]


def centroid(geometry: list[dict]) -> tuple[float, float]:
    return (
        sum(float(p["lat"]) for p in geometry) / len(geometry),
        sum(float(p["lon"]) for p in geometry) / len(geometry),
    )


def road_width(tags: dict) -> float:
    kind = str(tags.get("highway", "service"))
    return {
        "trunk": 68.0,
        "primary": 62.0,
        "secondary": 58.0,
        "tertiary": 52.0,
        "residential": 42.0,
        "service": 28.0,
        "pedestrian": 22.0,
        "footway": 16.0,
        "steps": 13.0,
        "path": 14.0,
    }.get(kind, 24.0)


def main() -> None:
    source = json.loads(OSM.read_text(encoding="utf-8"))
    roads: list[dict] = []
    buildings: dict[str, dict] = {}
    landmarks: dict[str, dict] = {}

    for element in source.get("elements", []):
        tags = element.get("tags", {})
        geometry = element.get("geometry", [])
        if not geometry:
            continue

        highway = str(tags.get("highway", ""))
        if highway in {
            "trunk", "trunk_link", "primary", "secondary", "tertiary",
            "residential", "service", "pedestrian", "footway", "steps", "path",
        }:
            points = [world_to_overview(gps_to_world(p["lat"], p["lon"])) for p in geometry]
            if len(points) >= 2:
                roads.append({
                    "id": f"osm_{element['id']}",
                    "source_osm_id": element["id"],
                    "highway": highway,
                    "name": tags.get("name", ""),
                    "width": round(road_width(tags) / AUTHORING_FACTOR, 3),
                    "points": points,
                })

        if tags.get("building") or tags.get("amenity") in {"university", "college"}:
            if len(geometry) >= 3:
                key = str(tags.get("name", ""))
                if key:
                    poly = [world_to_overview(gps_to_world(p["lat"], p["lon"])) for p in geometry]
                    buildings[key] = {
                        "source_osm_id": element["id"],
                        "name": key,
                        "building": tags.get("building", ""),
                        "polygon": poly,
                        "center": world_to_overview(gps_to_world(*centroid(geometry))),
                    }

        name = str(tags.get("name", ""))
        if name in {"桃李苑餐厅", "中区学生活动中心", "中区学生公寓1号楼", "中区学生公寓2号楼", "中区学生公寓3号楼", "中区学生公寓4号楼", "中区学生公寓6号楼", "裙楼", "理化科学实验中心", "医学楼"}:
            landmarks[name] = {
                "source_osm_id": element["id"],
                "name": name,
                "kind": "way" if element["type"] == "way" else "node",
                "center": world_to_overview(gps_to_world(*centroid(geometry))),
            }

    # Node landmarks are not part of the way geometry loop above.
    for element in source.get("elements", []):
        tags = element.get("tags", {})
        name = str(tags.get("name", ""))
        if name == "桃李苑餐厅" and "lat" in element and "lon" in element:
            landmarks[name] = {
                "source_osm_id": element["id"],
                "name": name,
                "kind": "node",
                "center": world_to_overview(gps_to_world(element["lat"], element["lon"])),
            }

    # Building IDs are the independent native models already present in the
    # project. Centers are used by native_campus_builder.gd to calculate a
    # translation while preserving each building's authored local geometry.
    building_targets = {
        "p10756": "理化科学实验中心",
        "middle_red_slab_01": "中区学生公寓3号楼",
        "middle_red_slab_02": "中区学生公寓2号楼",
        "middle_red_slab_03": "中区学生公寓1号楼",
        "middle_red_slab_04": "中区学生公寓4号楼",
        "middle_red_slab_05": "裙楼",
        "middle_red_slab_06": "中区学生公寓6号楼",
        "middle_white_court": "桃李苑餐厅",
    }

    target_centers = {
        key: landmarks[name]["center"]
        for key, name in building_targets.items()
        if name in landmarks
    }

    result = {
        "schema_version": 1,
        "region": "middle",
        "source": {
            "official_map": "https://map.ustc.edu.cn/",
            "gps_geometry": "https://www.openstreetmap.org/way/298734692",
            "downloaded_overpass": "tools/qa/ustc_middle_osm.json",
            "notes": "GPS layer is top-down and supplements the official oblique USTC map. It does not replace semantic labels.",
        },
        "projection": {
            "min_lon": MIN_LON,
            "max_lon": MAX_LON,
            "min_lat": MIN_LAT,
            "max_lat": MAX_LAT,
            "world_size": [WORLD_W, WORLD_H],
            "authoring_factor": AUTHORING_FACTOR,
            "axis": "x=east, y=south",
        },
        "roads": roads,
        "landmarks": landmarks,
        "building_targets_overview": target_centers,
        "building_target_labels": building_targets,
        "counts": {
            "road_segments": len(roads),
            "named_landmarks": len(landmarks),
            "building_targets": len(target_centers),
        },
    }
    OUT.write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"GPS_MIDDLE_ALIGNMENT roads={len(roads)} landmarks={len(landmarks)} targets={len(target_centers)}")


if __name__ == "__main__":
    main()

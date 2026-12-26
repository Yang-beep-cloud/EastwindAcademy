extends SceneTree

const Builder = preload("res://scripts/world/native_campus_builder.gd")
var checks := 0
var failures := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(message)

func _init() -> void:
	call_deferred("run")

func run() -> void:
	var alignment: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/reconstruction/gps_middle_alignment.json"))
	check(alignment.get("region", "") == "middle", "GPS alignment region mismatch")
	check(int(alignment.get("counts", {}).get("road_segments", 0)) == 47, "GPS road count changed unexpectedly")
	check(alignment.get("building_targets_overview", {}).size() == 8, "GPS building target count mismatch")
	var data: Dictionary = Builder.region_data("middle")
	var factor := 2.0 / minf(1280.0 / 3072.0, 760.0 / 2304.0)
	var targets: Dictionary = alignment.get("building_targets_overview", {})
	var aligned := 0
	var roads_with_gps_width := 0
	for building in data.get("buildings", []):
		var id := str(building.get("id", ""))
		if not targets.has(id):
			continue
		aligned += 1
		var sum := Vector2.ZERO
		var count := 0
		for part in building.get("parts", []):
			for p in part.get("footprint", []):
				sum += Vector2(float(p[0]), float(p[1]))
				count += 1
		var center := sum / float(maxi(count, 1))
		var expected := Vector2(float(targets[id][0]), float(targets[id][1])) * factor
		check(center.distance_to(expected) < 0.1, id + " GPS center drift")
	for road in data.get("roads", []):
		if float(road.get("width", 0.0)) > 40.0:
			roads_with_gps_width += 1
	check(aligned == 8, "not all GPS building targets were applied")
	check(data.get("roads", []).size() >= 30, "GPS roads were not appended after boundary clipping")
	check(roads_with_gps_width > 0, "GPS road widths were not applied")
	check(data.get("explicit_trees", []).size() == 163, "official middle tree symbols were not loaded")
	print("GPS_MIDDLE_ALIGNMENT_TEST checks=%d failures=%d aligned=%d roads=%d" % [checks, failures, aligned, data.get("roads", []).size()])
	quit(1 if failures else 0)

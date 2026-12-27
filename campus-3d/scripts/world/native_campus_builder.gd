extends RefCounted
## Authoring utility only. Runtime loads editable .tscn scenes, NOT a flattened
## render of these nodes. Geometry is in official oblique SOURCE units, not metres.
const Building = preload("res://scripts/world/native_campus_building.gd")
const Props = preload("res://scripts/world/native_campus_props.gd")
const Graph = preload("res://scripts/world/campus_route_graph.gd")

const MAX_TREES := 520

static func read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

static func authored_region(id: String) -> Dictionary:
	var path="res://data/reconstruction/authored/"+id+".json"
	if FileAccess.file_exists(path):
		var authored=read(path)
		if authored.get("base","")=="traced_v1":
			var base: Dictionary=read("res://data/reconstruction/native_campuses_v1.json").regions[id].duplicate(true)
			var replace_ids: Array=authored.get("replace_ids",[])
			base.buildings=base.buildings.filter(func(b): return not str(b.id) in replace_ids)
			base.buildings.append_array(authored.get("buildings",[]))
			for key in ["lakes","tree_rows","groves","lawns","patches"]:
				if authored.has(key):
					if not base.has(key): base[key]=[]
					base[key].append_array(authored[key])
			return _refine(base,id)
		return _refine(authored,id)
	# Never synthesize unknown buildings from POI type or label. The pre-estimate
	# traced batch is the explicit fallback while the remaining regions are authored.
	return read("res://data/reconstruction/native_campuses_v1.json").regions[id]

static func _refine(source: Dictionary, id: String) -> Dictionary:
	var path="res://data/reconstruction/authored/refinements.json"
	if not FileAccess.file_exists(path): return _individual_buildings(source,id)
	var edits: Dictionary=read(path).get(id,{})
	for edit in edits.get("part_updates",[]):
		for building in source.buildings:
			if building.id==edit.building_id and int(edit.part_index)<building.get("parts",[]).size():
				building.parts[int(edit.part_index)].merge(edit.properties,true)
	for edit in edits.get("append_parts",[]):
		for building in source.buildings:
			if building.id==edit.building_id: building.parts.append_array(edit.parts)
	for key in ["buildings","patches","tree_rows","groves"]:
		if edits.has(key):
			if not source.has(key): source[key]=[]
			source[key].append_array(edits[key])
	return _individual_buildings(source,id)

static func _individual_buildings(source: Dictionary, id: String) -> Dictionary:
	# The complete reviewed building list supersedes old inferred POI boxes. Other
	# terrain data remains separate; no collision solver may move these landmarks.
	var path="res://data/reconstruction/individual_rebuild/"+id+".json"
	if FileAccess.file_exists(path):
		var authored=read(path)
		source.buildings=authored.buildings.duplicate(true)
		source["building_source"]=path
	return source

static func resolved_buildings(source: Array) -> Array:
	var result: Array=[]
	var by_id: Dictionary={}
	for raw in source:
		if not bool(raw.get("enabled",true)): continue
		var spec: Dictionary=raw.duplicate(true)
		if spec.has("clone_of"):
			if spec.get("geometry_locked_to_reference",false) and (spec.get("reuse_kind","")!="dormitory" or str(spec.get("reuse_evidence","")).is_empty()):
				push_error("Unapproved non-dormitory model reuse: "+str(spec.id))
				continue
			if not by_id.has(spec.clone_of):
				push_error("Missing earlier dormitory prototype: "+str(spec.clone_of))
				continue
			var base: Dictionary=by_id[spec.clone_of]
			var clone=base.duplicate(true)
			clone.merge(spec,true)
			clone["model_id"]=base.get("model_id",spec.clone_of)
			var delta=Vector2(spec.offset[0],spec.offset[1])
			clone["model_offset"]=Vector2(base.get("model_offset",Vector2.ZERO))+delta
			for part in clone.parts:
				for p in part.footprint: p[0]+=delta.x; p[1]+=delta.y
				for door in part.get("doors",[]): door.ground[0]+=delta.x; door.ground[1]+=delta.y
				if part.has("feature_center"): part.feature_center[0]+=delta.x; part.feature_center[1]+=delta.y
				for p in part.get("roof_path",[]): p[0]+=delta.x; p[1]+=delta.y
			spec=clone
		else:
			spec["model_id"]=spec.id
			spec["model_offset"]=Vector2.ZERO
		by_id[spec.id]=spec
		result.append(spec)
	return result

static func points(raw: Array, factor = 1.0, offset = Vector2.ZERO) -> PackedVector2Array:
	var result = PackedVector2Array()
	for p in raw: result.append((Vector2(p[0],p[1])*factor+offset).snapped(Vector2.ONE*2))
	return result

static func arrays(raw: PackedVector2Array) -> Array:
	var result: Array=[]
	for p in raw: result.append([p.x,p.y])
	return result

static func d201_spec(offset = Vector2.ZERO) -> Dictionary:
	var source=read("res://data/reconstruction/d201.json")
	var b: Dictionary=source.building
	var origin=Vector2(b.rect[0],b.rect[1])+offset
	var scale=Vector2(float(b.rect[2])/b.texture_size[0],float(b.rect[3])/b.texture_size[1])
	var parts: Array=[]
	for raw in b.ground_polygons_texture_px:
		var footprint: Array=[]
		for p in raw:
			var at=(Vector2(p[0],p[1])*scale+origin).snapped(Vector2.ONE*2)
			footprint.append([at.x,at.y])
		parts.append({"footprint":footprint,"height":93,"floors":3,"wall_color":"#b96343","roof_color":"#bfc4bc","trim_color":"#e5dbc1","doors":[{"ground":[b.entrance[0]+offset.x,b.entrance[1]+offset.y],"width":18,"height":25}]})
	# The walking/interaction point is in front of the wall. Put door geometry
	# on the closest actual main-wing edge, not at the walking marker in space.
	var approach=Vector2(b.entrance[0],b.entrance[1])+offset
	var footprint=points(parts[0].footprint)
	var nearest=Vector2.INF
	for i in range(footprint.size()):
		var candidate=Geometry2D.get_closest_point_to_segment(approach,footprint[i],footprint[(i+1)%footprint.size()])
		if candidate.distance_squared_to(approach)<nearest.distance_squared_to(approach): nearest=candidate
	parts[0].doors=[{"ground":[nearest.x,nearest.y],"width":18,"height":25}]
	for i in range(1,parts.size()): parts[i].doors=[]
	return {"id":"p10620","label":"第一教学楼 D201","parts":parts}

## 闸口朝向：取最近一段校区边界的走向，让校门/隧道口贴着围栏。
static func gate_rotation(position_raw: Array, boundary: Array) -> float:
	var p := Vector2(float(position_raw[0]), float(position_raw[1]))
	var pts := points(boundary)
	if pts.size() < 2:
		return 0.0
	var best := INF
	var angle := 0.0
	for i in range(pts.size()):
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var q := Geometry2D.get_closest_point_to_segment(p, a, b)
		var d := q.distance_to(p)
		if d < best:
			best = d
			angle = atan2(b.y - a.y, b.x - a.x)
	return angle


static func region_data(id: String) -> Dictionary:
	var live_inventory_path := "res://data/reconstruction/campus_inventory_live_20261226.json"
	var inventory=read(live_inventory_path if FileAccess.file_exists(live_inventory_path) else "res://data/reconstruction/campus_inventory.json")
	var region: Dictionary={}
	for r in inventory.regions:
		if r.id==id: region=r; break
	var factor=float(region.units_per_pixel)/minf(1280.0/region.width,760.0/region.height)
	var result={"id":id,"size":[region.width*2,region.height*2],"buildings":[],"lakes":[],"roads":[],"tree_rows":[],"groves":[],"lawns":[],"patches":[],"explicit_trees":[]}
	var gps_alignment: Dictionary={}
	if id=="middle" and FileAccess.file_exists("res://data/reconstruction/gps_middle_alignment.json"):
		gps_alignment=read("res://data/reconstruction/gps_middle_alignment.json")
	var source: Dictionary=authored_region(id)
	for item in resolved_buildings(source.buildings):
		if item.get("chunk","")=="d201":
			result.buildings.append(d201_spec(Vector2(4096,768)))
			continue
		var spec: Dictionary=item.duplicate(true)
		for part in spec.parts:
			part.footprint=arrays(points(part.footprint,factor))
			# Floor count controls facade rows; measured-on-reference elevation is a
			# separate field for halls/double-height storeys. Never rescale the avatar.
			part.height=float(part.get("height_overview",float(part.floors)*31.0/factor))*factor
			if part.has("roof_rise_overview"): part.roof_rise=float(part.roof_rise_overview)*factor
			if part.has("feature_center"): part.feature_center=arrays(points([part.feature_center],factor))[0]
			if part.has("feature_radius"): part.feature_radius=[part.feature_radius[0]*factor,part.feature_radius[1]*factor]
			if part.has("roof_path"):
				part.roof_path=arrays(points(part.roof_path,factor))
				part.roof_path_width=float(part.get("roof_path_width",2))*factor
			part.wall_color=part.get("wall_color",spec.get("wall_color","#bd8764"))
			for door in part.get("doors",[]): door.ground=arrays(points([door.ground],factor))[0]
		spec["model_offset"]=(spec.get("model_offset",Vector2.ZERO)*factor).snapped(Vector2.ONE*2)
		if spec.has("clone_of"):
			# Quantize the prototype once, then translate it. Independently rounding
			# every copied corner changed the expected footprint by up to 2.4 units.
			for prototype in result.buildings:
				if prototype.id==spec.model_id:
					spec.parts=prototype.parts.duplicate(true)
					for part in spec.parts:
						for p in part.footprint: p[0]+=spec.model_offset.x; p[1]+=spec.model_offset.y
						for door in part.get("doors",[]): door.ground[0]+=spec.model_offset.x; door.ground[1]+=spec.model_offset.y
						if part.has("feature_center"): part.feature_center[0]+=spec.model_offset.x; part.feature_center[1]+=spec.model_offset.y
						for p in part.get("roof_path",[]): p[0]+=spec.model_offset.x; p[1]+=spec.model_offset.y
					break
		result.buildings.append(spec)
	for lake in source.get("lakes",[]):
		var spec: Dictionary=lake.duplicate(true)
		spec.points=arrays(points(spec.points,factor))
		result.lakes.append(spec)
	for row in source.get("tree_rows",[]):
		if not gps_alignment.is_empty():
			continue
		var spec: Dictionary=row.duplicate(true)
		spec.points=arrays(points(spec.points,factor))
		result.tree_rows.append(spec)
	# 绿地/草坪/场地：来自 native_campuses.json 的可编辑配置
	for grove in source.get("groves", []):
		if not gps_alignment.is_empty():
			continue
		var gspec: Dictionary=grove.duplicate(true)
		gspec.boundary=arrays(points(gspec.get("boundary",[]),factor))
		# 间距与净距同样从 overview 换算到场景单位，否则会密到爆节点
		gspec["spacing"]=maxf(60.0,float(grove.get("spacing",20))*factor)
		gspec["clearance"]=maxf(12.0,float(grove.get("clearance",8))*factor)
		result.groves.append(gspec)
	for lawn in source.get("lawns", []):
		result.lawns.append(arrays(points(lawn,factor)))
	for patch in source.get("patches", []):
		var pspec: Dictionary=patch.duplicate(true)
		pspec.points=arrays(points(pspec.get("points",[]),factor))
		if pspec.has("track"):
			for key in ["center","radius_axis","radius_cross"]:
				pspec.track[key]=[pspec.track[key][0]*factor,pspec.track[key][1]*factor]
			pspec.points=arrays(Props.track_ring(pspec.track,1.0))
		result.patches.append(pspec)
	if not gps_alignment.is_empty():
		# The official reference, the GPS road layer and the tree symbols were
		# authored in different overview frames. Bring every middle-campus
		# layer into the GPS frame before baking the scene.
		_apply_gps_frame_to_buildings(result.buildings,gps_alignment,factor)
		_apply_gps_building_alignment(result.buildings,gps_alignment,factor)
		var tree_symbols_path="res://data/blender_models/tree_symbols/middle.json"
		if FileAccess.file_exists(tree_symbols_path):
			var tree_symbols=JSON.parse_string(FileAccess.get_file_as_string(tree_symbols_path))
			for i in range(tree_symbols.size()):
				var symbol: Dictionary=tree_symbols[i]
				var raw: Array=symbol.get("at",[])
				if raw.size()<2:
					continue
				var at:=_gps_world_point(Vector2(float(raw[0]),float(raw[1]))*factor,gps_alignment,factor)
				var kind:=str(symbol.get("kind","broadleaf"))
				var height:=82.0
				var variant:=0
				if kind=="columnar":
					height=94.0
					variant=1
				elif kind=="conifer":
					height=98.0
					variant=2
				result.explicit_trees.append({
					"id":"tree_symbol_%04d"%i,
					"position":[at.x,at.y],
					"height":height,
					"palette":"green",
					"variant":variant,
					"source_kind":kind,
					"confidence":float(symbol.get("score",1.0)),
				})
	# 保底：整校范围必须有一片绿地，否则校区会秃（数据里缺了也能兜住）
	var boundary_ov: Array=read("res://data/reconstruction/campus_transit.json").regions[id].boundary
	var covered := false
	for g in result.groves:
		var pts: Array = g.get("boundary", [])
		if pts.size() >= 3 and absf(_poly_area(pts)) > absf(_poly_area(arrays(points(boundary_ov)))) * 0.35:
			covered = true
			break
	if not covered:
		result.groves.append({
			"id": id + "_whole_campus",
			"boundary": arrays(points(boundary_ov, factor)),
			"spacing": 14.0 * 10.3333,
			"clearance": 5.0 * 10.3333,
			"height": 60,
		})
	var transit=read("res://data/reconstruction/campus_transit.json").regions[id]
	var routes=read("res://data/reconstruction/full_campus_routes.json").regions[id]
	var paths: Array=routes.paths.duplicate(true)
	paths.append_array(transit.extra_paths)
	var gps_appended: Array=[]
	var gps_clip_polygon:=PackedVector2Array()
	if not gps_alignment.is_empty():
		var clip_boundary:=_gps_world_points(points(transit.boundary,factor),gps_alignment,factor)
		if clip_boundary.size()>=3:
			var expanded_boundary:=Geometry2D.offset_polygon(clip_boundary,80.0,Geometry2D.JOIN_MITER)
			if not expanded_boundary.is_empty():
				gps_clip_polygon=expanded_boundary[0]
	if id=="middle" and FileAccess.file_exists("res://data/reconstruction/gps_middle_alignment.json"):
		for path_index in range(paths.size()):
			var transformed_path: Array=[]
			for p in paths[path_index]:
				var transformed_point:=_gps_world_point(Vector2(float(p[0]),float(p[1]))*factor,gps_alignment,factor)
				transformed_path.append([transformed_point.x,transformed_point.y])
			paths[path_index]=transformed_path
		# The GPS layer is the road authority for Middle Campus. Keep the authored
		# route graph for cross-campus links after transforming it into the same
		# frame, then append OSM paths for local service roads, pedestrian lanes
		# and the Taoli Yuan access loop.
		for gps_road in gps_alignment.get("roads",[]):
			var highway:=str(gps_road.get("highway",""))
			if highway in ["trunk","trunk_link","primary","secondary"]:
				continue
			var road_line:=PackedVector2Array()
			for p in gps_road.get("points",[]):
				road_line.append(_gps_world_point(Vector2(float(p[0]),float(p[1]))*factor,gps_alignment,factor))
			var clipped_lines: Array=[]
			if gps_clip_polygon.size()>=3:
				clipped_lines=Geometry2D.intersect_polyline_with_polygon(road_line,gps_clip_polygon)
			else:
				clipped_lines=[road_line]
			for clipped in clipped_lines:
				if clipped.size()<2:
					continue
				var road_points: Array=[]
				for point in clipped:
					road_points.append([point.x/factor,point.y/factor])
				paths.append(road_points)
				gps_appended.append(gps_road)
	for i in range(paths.size()):
		var road_spec={"id":"route_%02d"%i,"points":arrays(points(paths[i],factor)),"width":40}
		if id=="middle" and i>=routes.paths.size()+transit.extra_paths.size():
			var gps_index=i-routes.paths.size()-transit.extra_paths.size()
			if gps_index>=0 and gps_index<gps_appended.size():
				road_spec.width=float(gps_appended[gps_index].get("width",6.0))*factor
		result.roads.append(road_spec)
	var boundary_points:=points(transit.boundary,factor)
	if not gps_alignment.is_empty():
		boundary_points=_gps_world_points(boundary_points,gps_alignment,factor)
	result["boundary"]=arrays(boundary_points)
	result["station"]=transit.station.duplicate(true)
	var station_point:=points([transit.station.position],factor)
	if not gps_alignment.is_empty():
		station_point=_gps_world_points(station_point,gps_alignment,factor)
	result.station.position=arrays(station_point)[0]
	result["gates"]=[]
	for gate in transit.gates:
		var spec: Dictionary=gate.duplicate(true)
		var gate_point:=points([gate.position],factor)
		if not gps_alignment.is_empty():
			gate_point=_gps_world_points(gate_point,gps_alignment,factor)
		spec.position=arrays(gate_point)[0]
		spec["rotation"]=gate_rotation(spec.position,result.boundary)
		# 站牌文字按"本校区的门"来写，比数据里的"→ 目标校区"更好认
		if str(spec.get("mode",""))=="walk":
			spec["label"]="肥西路 · "+str(region.label)+"校门"
		else:
			spec["label"]="地下通道 · "+str(region.label)+"口"
		result.gates.append(spec)
	if id=="east":
		append_chunk(result,read("res://data/reconstruction/d201.json"),Vector2(4096,768))
	assign_doors(result.buildings, result.roads, result.get("lakes", []), result.get("boundary", []))
	return result


## Shift already-authored middle-campus meshes to GPS-backed centers. The local
## building geometry stays independent and editable. Only the instance
## translation changes, so the Blender/native silhouette is preserved.
static func _apply_gps_building_alignment(buildings: Array, alignment: Dictionary, factor: float) -> void:
	var targets: Dictionary=alignment.get("building_targets_overview",{})
	for building in buildings:
		var id:=str(building.get("id",""))
		if not targets.has(id):
			continue
		var raw_target: Array=targets[id]
		if raw_target.size()<2:
			continue
		var target:=Vector2(float(raw_target[0]),float(raw_target[1]))*factor
		var min_point:=Vector2(INF,INF)
		var max_point:=Vector2(-INF,-INF)
		var sum:=Vector2.ZERO
		var count:=0
		for part in building.get("parts",[]):
			for p in part.get("footprint",[]):
				var q:=Vector2(float(p[0]),float(p[1]))
				min_point=min_point.min(q)
				max_point=max_point.max(q)
				sum+=q
				count+=1
		if count<=0 or min_point==Vector2(INF,INF):
			continue
		var center:=sum/float(count)
		var delta:=target-center
		for part in building.get("parts",[]):
			for p in part.get("footprint",[]):
				p[0]=float(p[0])+delta.x
				p[1]=float(p[1])+delta.y
			for door in part.get("doors",[]):
				if door.has("ground"):
					door.ground[0]=float(door.ground[0])+delta.x
					door.ground[1]=float(door.ground[1])+delta.y
			if part.has("feature_center"):
				part.feature_center[0]=float(part.feature_center[0])+delta.x
				part.feature_center[1]=float(part.feature_center[1])+delta.y
			for p in part.get("roof_path",[]):
				p[0]=float(p[0])+delta.x
				p[1]=float(p[1])+delta.y
		building["gps_alignment"]={
			"target_center_overview": [raw_target[0],raw_target[1]],
			"delta_world": [delta.x,delta.y],
			"source": "gps_middle_alignment.json",
		}


## Convert the complete authored middle-campus layer into the top-down GPS
## overview frame. The matrix is stored in the NumPy lstsq layout
## [[a,d],[b,e],[tx,ty]]. This keeps old traced geometry, roads and explicit
## tree symbols in one coordinate space before the normal world-unit scale.
static func _gps_affine_point(point: Vector2, alignment: Dictionary) -> Vector2:
	var matrix: Array=alignment.get("projection",{}).get("overview_to_gps_affine",[])
	if matrix.size()<3 or matrix[0].size()<2 or matrix[1].size()<2 or matrix[2].size()<2:
		return point
	return Vector2(
		point.x*float(matrix[0][0])+point.y*float(matrix[1][0])+float(matrix[2][0]),
		point.x*float(matrix[0][1])+point.y*float(matrix[1][1])+float(matrix[2][1]))


static func _gps_affine_vector(vector: Vector2, alignment: Dictionary) -> Vector2:
	var matrix: Array=alignment.get("projection",{}).get("overview_to_gps_affine",[])
	if matrix.size()<2 or matrix[0].size()<2 or matrix[1].size()<2:
		return vector
	return Vector2(
		vector.x*float(matrix[0][0])+vector.y*float(matrix[1][0]),
		vector.x*float(matrix[0][1])+vector.y*float(matrix[1][1]))


static func _gps_world_point(point: Vector2, alignment: Dictionary, factor: float) -> Vector2:
	if alignment.is_empty():
		return point
	return _gps_affine_point(point/factor,alignment)*factor


static func _gps_world_points(points_raw: PackedVector2Array, alignment: Dictionary, factor: float) -> PackedVector2Array:
	var result:=PackedVector2Array()
	for point in points_raw:
		result.append(_gps_world_point(point,alignment,factor).snapped(Vector2.ONE*2))
	return result


static func _apply_gps_frame_to_buildings(buildings: Array, alignment: Dictionary, factor: float) -> void:
	var sx:=_gps_affine_vector(Vector2.RIGHT,alignment).length()
	var sy:=_gps_affine_vector(Vector2.DOWN,alignment).length()
	var scale_radius:float=(sx+sy)*0.5
	for building in buildings:
		var offset_variant=building.get("model_offset",Vector2.ZERO)
		var offset:=Vector2.ZERO
		if offset_variant is Vector2:
			offset=offset_variant
		elif offset_variant is Array and offset_variant.size()>=2:
			offset=Vector2(float(offset_variant[0]),float(offset_variant[1]))
		building["model_offset"]=_gps_affine_vector(offset/factor,alignment)*factor
		for part in building.get("parts",[]):
			for p in part.get("footprint",[]):
				var q:=_gps_world_point(Vector2(float(p[0]),float(p[1])),alignment,factor).snapped(Vector2.ONE*2)
				p[0]=q.x
				p[1]=q.y
			for door in part.get("doors",[]):
				if door.has("ground"):
					var ground:=_gps_world_point(Vector2(float(door.ground[0]),float(door.ground[1])),alignment,factor).snapped(Vector2.ONE*2)
					door.ground[0]=ground.x
					door.ground[1]=ground.y
			if part.has("feature_center"):
				var feature:=_gps_world_point(Vector2(float(part.feature_center[0]),float(part.feature_center[1])),alignment,factor).snapped(Vector2.ONE*2)
				part.feature_center[0]=feature.x
				part.feature_center[1]=feature.y
			if part.has("feature_radius"):
				part.feature_radius[0]=float(part.feature_radius[0])*scale_radius
				part.feature_radius[1]=float(part.feature_radius[1])*scale_radius
			for p in part.get("roof_path",[]):
				var roof:=_gps_world_point(Vector2(float(p[0]),float(p[1])),alignment,factor).snapped(Vector2.ONE*2)
				p[0]=roof.x
				p[1]=roof.y


## 入口自动生成：没有手工门数据的楼，取"朝向最近道路"的那条边中点开门。
## 这样每栋楼在近景都有门厅可看，而不是四面光墙；克隆楼按自己的轮廓单独算。
## 候选门口必须满足：门外 12 单位处不撞别的楼、不在水里、不越校区边界——
## 否则就是"开门见墙 / 开门下水"，玩家点过去会卡在门里。
static func assign_doors(buildings: Array, roads: Array, lakes = [], boundary = []) -> void:
	var obstacles: Array = []
	for building in buildings:
		for other in building.get("parts", []):
			var raw: Array = other.get("footprint", [])
			if raw.size() >= 3:
				var poly := _vec_poly(raw)
				var rect := Rect2(poly[0], Vector2.ZERO)
				for p in poly:
					rect = rect.expand(p)
				obstacles.append({"poly": poly, "owner": other, "box": rect.grow(2.0)})
	var water: Array = []
	for lake in lakes:
		var raw: Array = lake.get("points", [])
		if raw.size() >= 3:
			water.append(_vec_poly(raw))
	var border := _vec_poly(boundary if boundary is Array else [])
	for building in buildings:
		# 第一轮只给“门口干净”的体块开门；被别的体块整个吞掉的（塔楼坐在裙楼
		# 里那种）宁可不开。若整栋楼一个干净门口都没有，再挑埋得最浅的兜底。
		var manual := false
		var buried: Array = []
		for part in building.get("parts", []):
			if part.get("doors", []).size() > 0:
				manual = true
				continue
			var poly: Array = part.get("footprint", [])
			if poly.size() < 3:
				continue
			var shape := _vec_poly(poly)
			var center := shape[0]
			for p in shape:
				center += p
			center /= float(shape.size())
			var clear_distance := INF
			var clear_point := Vector2.INF
			var clear_edge := 0.0
			var best_cl := -INF
			var any_point := Vector2.INF
			var any_edge := 0.0
			for i in range(shape.size()):
				var a := shape[i]
				var b := shape[(i + 1) % shape.size()]
				var length := a.distance_to(b)
				if length < 20.0:
					continue
				var mid := (a + b) * 0.5
				# 门外一小块空地：门厅要落在自己能走到的地面上
				var outward := Vector2(-(b.y - a.y), b.x - a.x).normalized()
				if outward.dot(center - mid) > 0.0:
					outward = -outward
				var porch := mid + outward * 12.0
				# 净空=门口/门中点到最近障碍的带符号距离（负=埋在里面）
				var cl := minf(_door_clearance(mid, obstacles, part, water, border),
					_door_clearance(porch, obstacles, part, water, border))
				if cl > best_cl:
					best_cl = cl
					any_point = mid
					any_edge = length
				if cl <= 0.0:
					continue
				var d := distance_to_roads(mid, roads)
				if d < clear_distance:
					clear_distance = d
					clear_point = mid
					clear_edge = length
			if clear_point != Vector2.INF:
				_put_door(part, clear_point, clear_edge)
				manual = true
			elif any_point != Vector2.INF:
				buried.append({"part": part, "point": any_point, "edge": any_edge, "cl": best_cl})
		if manual or buried.is_empty():
			continue
		var pick: Dictionary = buried[0]
		for candidate in buried:
			if candidate.cl > pick.cl:
				pick = candidate
		_put_door(pick.part, pick.point, pick.edge)


static func _put_door(part: Dictionary, point: Vector2, edge_length: float) -> void:
	# 门宽随面宽收敛，太宽的楼门也别做到 40 单位
	var width: float = clampf(edge_length * 0.18, 18.0, 30.0)
	part["doors"] = [{"ground": [point.x, point.y], "width": width, "height": 26.0}]


static func _vec_poly(raw: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in raw:
		out.append(Vector2(float(p[0]), float(p[1])))
	return out


## Godot 4 的 Rect2 没带点到矩形距离的方法，自己算（在框内返回 0）。
static func _rect_point_distance(rect: Rect2, point: Vector2) -> float:
	var dx := maxf(maxf(rect.position.x - point.x, 0.0), point.x - rect.end.x)
	var dy := maxf(maxf(rect.position.y - point.y, 0.0), point.y - rect.end.y)
	return Vector2(dx, dy).length()


## 门口净空：点到最近障碍（别的楼体块 / 水面 / 校区外）的带符号距离。
## 正数=干净空地，负数=埋在里面（绝对值≈埋深），全空时给 200 表示随便开。
static func _door_clearance(point: Vector2, obstacles: Array, self_part, water: Array, border: PackedVector2Array) -> float:
	var clear := 1e9
	for entry in obstacles:
		if entry.owner == self_part:
			continue
		var box: Rect2 = entry.box
		if _rect_point_distance(box, point) > clear:
			continue  # 包围盒下界都追不上当前净空，省一次多边形计算
		var poly: PackedVector2Array = entry.poly
		var near := INF
		for i in range(poly.size()):
			near = minf(near, point.distance_to(Geometry2D.get_closest_point_to_segment(point, poly[i], poly[(i + 1) % poly.size()])))
		if Geometry2D.is_point_in_polygon(point, poly):
			near = -near
		clear = minf(clear, near)
	for poly in water:
		if Geometry2D.is_point_in_polygon(point, poly):
			clear = minf(clear, -25.0)
		else:
			var near := INF
			for i in range(poly.size()):
				near = minf(near, point.distance_to(Geometry2D.get_closest_point_to_segment(point, poly[i], poly[(i + 1) % poly.size()])))
			clear = minf(clear, near)
	if border.size() >= 3 and not Geometry2D.is_point_in_polygon(point, border):
		clear = minf(clear, -30.0)
	if clear >= 1e9:
		return 200.0
	return clear


static func distance_to_roads(point: Vector2, roads: Array) -> float:
	var best := INF
	for road in roads:
		var pts: Array = road.get("points", [])
		for i in range(pts.size() - 1):
			var a := Vector2(pts[i][0], pts[i][1])
			var b := Vector2(pts[i + 1][0], pts[i + 1][1])
			var d := point.distance_to(Geometry2D.get_closest_point_to_segment(point, a, b))
			if d < best:
				best = d
	return best


static func append_chunk(result: Dictionary, source: Dictionary, offset: Vector2) -> void:
	for key in ["roads","water","tree_rows","groves"]:
		var target="lakes" if key=="water" else key
		for item in source[key]:
			var spec: Dictionary=item.duplicate(true)
			var point_key="boundary" if key=="groves" else "points"
			spec[point_key]=arrays(points(spec[point_key],1.0,offset))
			result[target].append(spec)
	for lawn in source.lawns: result.lawns.append(arrays(points(lawn,1.0,offset)))

static func _poly_area(raw: Array) -> float:
	var a := 0.0
	var n := raw.size()
	for i in range(n):
		var p: Array = raw[i]
		var q: Array = raw[(i + 1) % n]
		a += float(p[0]) * float(q[1]) - float(q[0]) * float(p[1])
	return a * 0.5


static func _polygon(parent: Node, label: String, raw: Array, color: Color, z: int) -> void:
	var node=Polygon2D.new()
	node.name=label
	node.polygon=points(raw)
	node.color=color
	node.z_index=z
	node.antialiased=false
	parent.add_child(node)

static func build(data: Dictionary, host: Node, library_dir = "") -> Node2D:
	var world=Node2D.new()
	world.name="Native_"+str(data.id)
	world.y_sort_enabled=true
	world.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	host.add_child(world)
	world.set_meta("coordinate_space","official_oblique_source_not_metres")
	world.set_meta("geometry_version",3)
	world.set_meta("coverage_status","manual_reference_trace_not_site_survey")
	var sz: Array=data.size
	_polygon(world,"Outside",[[0,0],[sz[0],0],sz,[0,sz[1]]],Color("3b493f"),-12)
	_polygon(world,"CampusGround",data.boundary,Color("84916b"),-11)
	for i in range(data.lawns.size()): _polygon(world,"Lawn_%02d"%i,data.lawns[i],Color("92a57a"),-10)
	var obstacles: Array[PackedVector2Array]=[]
	var building_ids: Array=[]
	var modeled_poi_ids: Array=[]
	var footprint_preview: Array=[]
	var parts=0
	var errors: Array=[]
	var models: Dictionary={}
	var tree_models: Dictionary={}
	if not library_dir.is_empty(): DirAccess.make_dir_recursive_absolute(library_dir)
	for spec in data.buildings:
		modeled_poi_ids.append(spec.get("source_poi",spec.id))
		modeled_poi_ids.append_array(spec.get("aliases",[]))
		modeled_poi_ids.append_array(spec.get("source_aliases",[]))
		var model_id=str(spec.get("model_id",spec.id))
		if models.has(model_id):
			var shared: Dictionary=models[model_id]
			var clone: Node2D=shared.scene.instantiate()
			clone.name=("Building_"+str(spec.id)).validate_node_name()
			clone.position=shared.origin+spec.get("model_offset",Vector2.ZERO)
			clone.set_meta("building_id",spec.id)
			clone.set_meta("building_label",spec.label)
			clone.set_meta("prototype_id",model_id)
			world.add_child(clone)
			for part_spec in spec.parts:
				var poly=points(part_spec.footprint)
				obstacles.append(poly)
				footprint_preview.append(arrays(poly))
			building_ids.append(spec.id)
			parts+=shared.parts
			continue
		var building=Building.new()
		building.name=("Building_"+str(spec.id)).validate_node_name()
		var anchor=Vector2.INF
		for part_spec in spec.parts:
			for p in part_spec.footprint: anchor=anchor.min(Vector2(p[0],p[1]))
		building.position=anchor
		world.add_child(building)
		building.configure(spec)
		if not building.validation_errors.is_empty():
			errors.append(str(spec.id)+str(building.validation_errors))
			push_error(str(spec.id)+str(building.validation_errors))
		building.set_meta("source_status","manually_interpreted_oblique_reference_needs_review")
		building.set_meta("asset_kind",spec.get("asset_kind","unique"))
		building.set_meta("reference_status",spec.get("reference_status","needs_review"))
		building.set_meta("source_reference",spec.get("source_reference",""))
		building.set_meta("geometry_fingerprint",JSON.stringify(spec.parts).sha256_text())
		building_ids.append(spec.id)
		parts+=building.part_nodes.size()
		obstacles.append_array(building.collision_polygons)
		for shape in building.collision_polygons: footprint_preview.append(arrays(shape))
		var number_parts=building.part_nodes.size()
		building.set_meta("prototype_id",model_id)
		building.set_meta("source_origin",anchor)
		building.position=Vector2.ZERO
		own_and_strip(building,building)
		var packed=PackedScene.new()
		packed.pack(building)
		if not library_dir.is_empty():
			var model_path=library_dir+"/"+model_id.validate_filename()+".tscn"
			save_scene(packed,model_path)
			packed=load(model_path)
		models[model_id]={"scene":packed,"origin":anchor,"parts":number_parts}
		world.remove_child(building)
		building.free()
		var instance: Node2D=packed.instantiate()
		instance.position=anchor
		world.add_child(instance)
	for patch in data.get("patches", []):
		world.add_child(Props.make_ground_patch(patch))
	for lake in data.lakes:
		world.add_child(Props.make_lake(lake))
		obstacles.append(points(lake.points))
	for road in data.roads: world.add_child(Props.make_road(road))
	var tree_count=0
	var grove_probe=0
	if data.get("explicit_trees",[]).size()>0:
		# Official-map symbols are already reviewed positions. Preserve them
		# exactly instead of letting collision filtering delete avenue trees.
		for tree in data.explicit_trees:
			_add_tree_model(world,tree,tree_models,library_dir)
			tree_count+=1
	else:
		for row in data.tree_rows:
			var line=points(row.points)
			for i in range(line.size()-1):
				var length=line[i].distance_to(line[i+1])
				for step in range(0,int(length),int(row.spacing)):
					var at=line[i].lerp(line[i+1],float(step)/maxf(length,1))

					if _tree_clear(at,data,obstacles):
						_add_tree_model(world,{"id":"tree_%04d"%tree_count,"position":[at.x,at.y],"height":row.height,"palette":row.get("palette","green"),"variant":tree_count%3},tree_models,library_dir)
						tree_count+=1
		for grove in data.groves:
			var poly=points(grove.boundary)
			var bounds=Rect2(poly[0],Vector2.ZERO)
			for p in poly: bounds=bounds.expand(p)
			var row=0
			for y in range(int(bounds.position.y),int(bounds.end.y),int(grove.spacing)):
				if tree_count>=MAX_TREES: break
				row+=1
				for x in range(int(bounds.position.x)+(row%2)*int(grove.spacing)/2,int(bounds.end.x),int(grove.spacing)):
					if tree_count>=MAX_TREES: break
					# 抖动打散网格感（稳定哈希，不随帧变化）
					var jitter := float((x * 73856093) ^ (y * 19349663))
					var jx := fmod(absf(jitter), 1000.0) / 1000.0 - 0.5
					var jy := fmod(absf(jitter * 0.618), 1000.0) / 1000.0 - 0.5
					var at=Vector2(x + jx*float(grove.spacing)*0.85, y + jy*float(grove.spacing)*0.85)
					grove_probe+=1
					if Geometry2D.is_point_in_polygon(at,poly) and _tree_clear(at,data,obstacles,float(grove.get("clearance",12.0))):
						_add_tree_model(world,{"id":"tree_%04d"%tree_count,"position":[at.x,at.y],"height":grove.height,"variant":tree_count%3},tree_models,library_dir)
						tree_count+=1
	if data.has("station"): world.add_child(Props.make_stop(data.station))
	# 校区边界（围栏/绿篱），闸口处自动留门洞
	if data.get("boundary", []).size() >= 3:
		world.add_child(Props.make_boundary(data.boundary, data.get("gates", [])))
	for gate in data.get("gates", []):
		var gate_node: Node2D
		if gate.get("mode", "") == "tunnel":
			gate_node = Props.make_tunnel(gate)
		else:
			gate_node = Props.make_gate(gate)
		if gate_node != null:
			world.add_child(gate_node)
	world.set_meta("building_ids",building_ids)
	world.set_meta("build_errors",errors)
	world.set_meta("modeled_poi_ids",modeled_poi_ids)
	world.set_meta("building_count",building_ids.size())
	world.set_meta("part_count",parts)
	world.set_meta("unique_model_count",models.size())
	world.set_meta("reused_building_count",building_ids.size()-models.size())
	world.set_meta("tree_model_count",tree_models.size())
	world.set_meta("tree_count",tree_count)
	world.set_meta("grove_probe",grove_probe)
	world.set_meta("lake_count",data.lakes.size())
	world.set_meta("road_count",data.roads.size())
	world.set_meta("obstacles",obstacles)
	world.set_meta("footprint_preview",footprint_preview)
	world.set_meta("lake_preview",data.lakes.map(func(lake): return lake.points))
	return world

static func _add_tree_model(world: Node2D, spec: Dictionary, cache: Dictionary, library_dir: String) -> void:
	var key="tree_%s_%d_%d" % [spec.get("palette","green"),int(spec.height),int(spec.variant)]
	if not cache.has(key):
		var origin_spec=spec.duplicate(true)
		origin_spec.position=[0,0]
		origin_spec.id=key
		var prototype=Props.make_tree(origin_spec)
		own_and_strip(prototype,prototype)
		var packed=PackedScene.new()
		packed.pack(prototype)
		if not library_dir.is_empty():
			var path=library_dir+"/"+key+".tscn"
			save_scene(packed,path)
			packed=load(path)
		cache[key]=packed
		prototype.free()
	var tree: Node2D=cache[key].instantiate()
	tree.name="Tree_"+str(spec.id)
	tree.position=Vector2(spec.position[0],spec.position[1]).round()
	tree.set_meta("source_spec",spec)
	tree.set_meta("prototype_id",key)
	world.add_child(tree)

static func _tree_clear(at: Vector2, data: Dictionary, obstacles: Array[PackedVector2Array], clearance: float = 12.0) -> bool:
	# Sports grounds are open surfaces, never sites for automatic tree planting.
	for patch in data.get("patches",[]):
		if Geometry2D.is_point_in_polygon(at,points(patch.get("points",[]))): return false
	for shape in obstacles:
		if Geometry2D.is_point_in_polygon(at,shape): return false
		for i in range(shape.size()):
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at,shape[i],shape[(i+1)%shape.size()]))<clearance: return false
	for road in data.roads:
		var line=points(road.points)
		for i in range(line.size()-1):
			if at.distance_to(Geometry2D.get_closest_point_to_segment(at,line[i],line[i+1]))<float(road.width)*0.5+clearance: return false
	return true

static func own_and_strip(node: Node, scene_root: Node) -> void:
	for child in node.get_children():
		child.owner=scene_root
		if not child.scene_file_path.is_empty(): continue
		own_and_strip(child,scene_root)
	if node.get_script()!=null: node.set_script(null)

static func pack(world: Node2D, path: String) -> Error:
	own_and_strip(world,world)
	var scene=PackedScene.new()
	var error=scene.pack(world)
	if error!=OK: return error
	return save_scene(scene,path)

static func save_scene(scene: PackedScene, path: String) -> Error:
	# Publishing a complete file avoids a running game reading half a scene.
	var staging=path.get_basename()+".pending."+path.get_extension()
	var flags=ResourceSaver.FLAG_COMPRESS if path.get_extension()=="scn" else 0
	var error=ResourceSaver.save(scene,staging,flags)
	if error!=OK: return error
	return DirAccess.rename_absolute(staging,path)

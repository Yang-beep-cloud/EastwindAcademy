extends SceneTree
## Offline pass over the imported Godot geometry. A collision footprint does not
## include projecting piers, plinths and sills. Measure those independently.
const FOLDER:="res://data/campus_life/"
var offsets:={}
var missing:=0

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var locations=JSON.parse_string(FileAccess.get_file_as_string(FOLDER+"locations.json"))
	for region in locations:
		var data=JSON.parse_string(FileAccess.get_file_as_string("res://data/blender_models/"+region+"_campus.json"))
		var shell:=StaticBody3D.new()
		root.add_child(shell)
		for path in data.assets:
			if str(path).contains("landscape"): continue
			var asset:Node3D=load(path if str(path).begins_with("res://") else "res://"+path).instantiate()
			root.add_child(asset)
			for model:MeshInstance3D in asset.find_children("*","MeshInstance3D",true,false):
				if not model.mesh: continue
				var aabb:=model.global_transform*model.get_aabb()
				if aabb.position.y>2.5 or aabb.end.y<.2: continue
				var shape:=CollisionShape3D.new()
				shape.shape=model.mesh.create_trimesh_shape()
				shape.transform=model.global_transform
				shell.add_child(shape)
			asset.free()
		await physics_frame
		await physics_frame
		var space:=shell.get_world_3d().direct_space_state
		var count:=0
		for id in locations[region]:
			var entry:Dictionary=locations[region][id]
			var anchor:=Vector3(entry.wall[0],0.,entry.wall[1])
			var normal:=Vector3(entry.normal[0],0.,entry.normal[1])
			var axis:=Vector3(normal.z,0.,-normal.x)
			var protrusion:=0.0
			var found:=false
			for u in range(-6,7):
				for y:float in [.25,.75,1.25,1.85,2.24]:
					var pos:=anchor+axis*(u*.205 if entry.front else u*.075)+Vector3.UP*y
					var ray:=PhysicsRayQueryParameters3D.create(pos+normal*.88,pos-normal*.3)
					var hit:=space.intersect_ray(ray)
					if hit.is_empty(): continue
					var depth:float=(hit.position-anchor).dot(normal)
					found=true
					protrusion=maxf(protrusion,depth)
			if not found:
				push_error("No facade at "+id)
				missing+=1
				continue
			# The back of the first pane is 19 cm out from the original wall.
			# Preserve a walkable edge around the existing collision hull.
			var shift:=clampf(snappedf(protrusion-.16,.005),0.,.39)
			if shift>0:
				offsets[id]=roundi(shift*1000)/1000.0
				count+=1
			if protrusion>.55: print("Deep relief ",id," ",snappedf(protrusion,.01))
		print(region," / ",locations[region].size()," elevations, ",count," offsets")
		shell.free()
	if missing>0:
		quit(1)
		return
	if OS.get_cmdline_user_args().has("--write"):
		var file:=FileAccess.open(FOLDER+"relief.json",FileAccess.WRITE)
		file.store_string(JSON.stringify(offsets,"  ")+"\n")
		file.close()
	else:
		var saved=JSON.parse_string(FileAccess.get_file_as_string(FOLDER+"relief.json"))
		if saved!=offsets:
			push_error("Stale relief offsets")
			quit(1)
			return
	quit()

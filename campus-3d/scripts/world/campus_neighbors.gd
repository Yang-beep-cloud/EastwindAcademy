extends Node3D
## Decorative reliefs fit the existing walls. Actors share meshes with the
## player and have no blocking colliders on the previously baked walkways.
const KIT = preload("res://assets/campus_life/campus_visits.glb")
const BODY = preload("res://scripts/world/campus_student_body.gd")
var meshes:Dictionary={}
var actors:Dictionary={}
var hosts:Array[Dictionary]=[]
var signs:Dictionary={}
var buildings:Dictionary={}
var clock:=0.0
var cooldown:=0.0
var current:Dictionary={}

func _piece(parent:Node3D, id:String) -> MeshInstance3D:
	var mesh:=MeshInstance3D.new()
	mesh.mesh=meshes[id]
	mesh.name=id
	parent.add_child(mesh)
	return mesh

func _label(parent:Node3D,text:String,at:Vector3,size_m:float,billboard:bool) -> Label3D:
	var tag:=Label3D.new()
	tag.text=text
	tag.font_size=52
	tag.pixel_size=size_m/52.
	tag.outline_size=14 if billboard else 7
	tag.outline_modulate=Color("112535")
	tag.modulate=Color("fff2c6")
	tag.position=at
	tag.double_sided=false
	tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
	tag.fixed_size=billboard
	if billboard: tag.pixel_size=.00065
	tag.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(tag)
	return tag

func _style_hair(node:MeshInstance3D, shade:Color) -> void:
	for i in node.mesh.get_surface_count():
		var original:=node.mesh.surface_get_material(i) as StandardMaterial3D
		if original==null or original.resource_name not in ["Hair","Lock","Chestnut","Cocoa"]: continue
		var dye:=original.duplicate() as StandardMaterial3D
		var levels:={"Hair":0.0,"Lock":.08,"Chestnut":.2,"Cocoa":.29}
		dye.albedo_color=shade.lightened(levels[original.resource_name])
		node.set_surface_override_material(i,dye)

func setup(life,region:String) -> void:
	var kit:Node3D=KIT.instantiate()
	for entry:MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
		meshes[String(entry.name)]=entry.mesh
	kit.free()
	for place:Dictionary in life.regions[region]:
		var normal:Vector3=place.normal
		var facade:=Node3D.new()
		facade.name="Porch_"+str(place.id)
		add_child(facade)
		facade.transform=Transform3D(Basis.looking_at(-normal),life.vec(place.geo.wall))
		facade.position+=normal*float(life.relief.get(place.id,0.))
		if place.geo.front:
			_piece(facade,place.category.mesh)
			_piece(facade,"DoorName")
		else: _piece(facade,"WallPlaque").position.y=.61
		var label_text:String=life.short_label(place)
		var size_m:=minf(.194,(2.06 if place.geo.front else 1.0)/maxi(1,label_text.length()))
		var pos:=Vector3(0,2.237,.329) if place.geo.front else Vector3(0,2.23,.236)
		var tag:=_label(facade,label_text,pos,size_m,false)
		tag.visibility_range_end=30.
		facade.hide()
		buildings[place.id]=facade
		if place.host.is_empty(): continue
		var actor:=BODY.new()
		actor.name="Resident_"+str(place.id)
		add_child(actor)
		actor.dress(place.host.color)
		actor.idle_clock=float(str(place.id).hash()%600)*.01
		actor.model.find_child("CampusSatchel",true,false).visible=place.host.hat in ["Earphones","PlumBow"]
		_piece(actor.joints.Neck,place.host.hat)
		var shade:=Color(str(place.host.hair_color))
		_style_hair(actor.model.find_child("PixelHair",true,false),shade)
		if place.host.has("hair"): _style_hair(_piece(actor.joints.Neck,place.host.hair),shade)
		if place.host.hat=="CookHat": _piece(actor.joints.Spine,"KitchenApron")
		if place.host.hat=="BookSpecs": _piece(actor.joints.WristL,"SatchelBook")
		var ball:MeshInstance3D
		if place.host.get("ball",false):
			ball=_piece(actor,"Basketball")
			ball.position=Vector3(-.31,.56,.16)
		actor.position=life.vec(place.geo.host)+Vector3.UP*.022
		actor.face(normal)
		# The offset clock prevents a street of synchronised walks and blinks.
		hosts.append({"actor":actor,"place":place,"a":actor.position,"b":life.vec(place.geo.patrol)+Vector3.UP*.022,
			"ball":ball,"phase":float(str(place.id).hash()%120)*.1})
		actors[place.id]=actor
		var sign:=_label(self,place.host.name,actor.position+Vector3.UP*2.,.22,true)
		signs[place.id]=sign
		actor.hide()
		sign.hide()

func tick(delta:float, player:Node3D, life, region:String, focus:String, reduced:bool) -> void:
	var pos:=player.position
	clock+=delta
	cooldown-=delta
	if cooldown<=0:
		cooldown=.24
		for id in buildings:
			buildings[id].visible=pos.distance_squared_to(life.places[id].stop)<3600.
	for row:Dictionary in hosts:
		var actor:Node3D=row.actor
		var dist:=actor.position.distance_to(pos)
		actor.visible=dist<46.
		var sign:Label3D=signs[row.place.id]
		sign.visible=dist<11.
		if not actor.visible: continue
		var old:=actor.position
		var by_door:bool=pos.distance_to(row.place.stop)<8.
		if dist<2.35 or reduced or (by_door and old.distance_to(row.a)<.05):
			actor.face(pos-old if dist<4.7 else row.place.normal)
		else:
			var t:=fposmod(clock+row.phase,17.)
			var dest:Vector3=row.b if not by_door and t>4 and t<12.5 else row.a
			var next:=old.move_toward(dest,.89*delta)
			if next.distance_to(pos)>.78: actor.position=next
			if old.distance_to(next)<.0001: actor.face(row.place.normal)
		actor.step(actor.position-old,delta,false)
		if row.ball:
			# A parabolic bounce. Keep the ball in the off hand when walking.
			var t:=fposmod((clock+row.phase)*1.37,1.)
			var lift:=4*t*(1.-t) if not reduced and actor.intensity<.1 and dist<14 else 1.
			row.ball.position=Vector3(-.31,.145+.467*lift,.25)
			row.ball.rotation.x=(1.-lift)*1.3
			actor.joints.ShoulderL.rotation.x=-.37-.2*lift
		elif row.place.host.hat=="BookSpecs" and actor.intensity<.1 and dist>3.0:
			actor.joints.ElbowL.rotation.x=-1.22
			actor.joints.ShoulderL.rotation.x=-.54
			actor.joints.Neck.rotation.x+=.19
		if sign.visible:
			sign.position=actor.position+Vector3.UP*2.08
			var pending:bool=not life.arriving(row.place.id).is_empty()
			var intro:bool=not life.started(row.place.id).is_empty() and not life.journal().deliveries.has(row.place.id)
			sign.modulate=Color("ffdc76") if intro or pending else Color("d2ffeb")
			sign.text=("◆  " if pending else "！ " if intro else "")+str(row.place.host.name)
			if not reduced and dist>2.0 and dist<6.8 and fposmod(clock+row.phase,6.)<1.4:
				var wave:=sin(PI*fposmod(clock+row.phase,6.)/1.4)
				actor.joints.ShoulderR.rotation.z+=2.34*wave
				actor.joints.ElbowR.rotation.z+=wave*.42*sin(clock*13.)
	current=life.nearest(region,pos,focus,actors)

func greet(place:Dictionary,player:Node3D) -> void:
	if actors.has(place.id):
		var actor:Node3D=actors[place.id]
		actor.face(player.position-actor.position)
		actor.pose_at(player.position-actor.position,0.,0.,false)

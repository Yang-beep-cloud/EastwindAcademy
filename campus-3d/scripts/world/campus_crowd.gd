extends Node3D
## Keep long-distance walkers as distances on polylines. Only nearby people
## borrow a rig. The entire crowd shares the same Blender meshes.
const BODY=preload("res://scripts/world/campus_student_body.gd")
const Basket=preload("res://scripts/world/campus_basket.gd")
const COLORS=["ed9545","478fb7","e66573","c6a4e5","5885ce","79b374","ea6347","6e99bd","c68c57","5fc6b7"]
const MAX_WALKERS:=52
const RANGE:=58.
var walkers:Array=[]
var lanes:Array=[]
var pool:Array=[]
var active:Dictionary={}
var courts:Dictionary={}
var neighbors
var nearby:Dictionary={}
var passer
var clock:=0.
var refresh:=0.
var last_position:=Vector3.INF
var location:Dictionary
var timetable
var router
var stops:Array
var claims:Dictionary={}
var planes:Array=[]
var limit:=MAX_WALKERS
var last_minute:=-1
var path_requests:=0

func setup(life,region:String,hosts,calendar,network) -> void:
	neighbors=hosts
	timetable=calendar
	router=network
	stops=life.regions[region]
	location=life.routines[region]
	for lane in location.lanes:
		var curve:=Curve3D.new()
		curve.bake_interval=.65
		var bounds:=AABB()
		for raw in lane.path:
			var p:Vector3=life.vec(raw)+Vector3.UP*.035
			bounds=AABB(p,Vector3.ZERO) if curve.point_count==0 else bounds.expand(p)
			curve.add_point(p)
		var length:=curve.get_baked_length()
		var n:=int(lane.count)
		var rng:=RandomNumberGenerator.new()
		rng.seed=region.hash()+lanes.size()*7919
		var ids:=[]
		for j in n:
			var id:=walkers.size()
			var speed:=2.88 if id%8==2 else 1.15+float((id*53)%47)*.011
			var start:=length*(j+rng.randf_range(.16,.84))/n
			# Send pairs as well as single walkers in either direction.
			var heading:float=-1. if (j+lanes.size())%8 in [1,2,4,7] else 1.
			walkers.append({"curve":curve,"distance":length,"start":start,"speed":speed,"id":id,
				"pace":speed,"heading":heading,"progress":0.,"seen":-10.,"retired":-10.,
				"ticket":fposmod(.11+id*.61803399,1.),"look":id,"door":"","path":PackedVector3Array(),
				"turn":0,"detour":0.,"wait":0.,"depart":-1.})
			ids.append(id)
		lanes.append({"bounds":bounds.grow(RANGE+5.),"ids":ids})
	for row in location.hoops:
		var court:=Basket.new()
		court.name=row.id
		add_child(court)
		court.transform=Transform3D(Basis.looking_at(-life.vec(row.direction).normalized()),life.vec(row.rim))
		court.setup(row)
		court.hide()
		courts[row.id]=court

func _walker(row:Dictionary) -> Node3D:
	var actor
	if pool.is_empty():
		actor=BODY.new()
		add_child(actor)
		for gear in ["Earphones","PlumBow","RunnerCap","BookSpecs","RibbonHair","SidePart"]:
			neighbors._piece(actor.joints.Neck,gear)
		neighbors._piece(actor.joints.WristL,"SatchelBook")
	else: actor=pool.pop_back()
	var i:int=row.look
	actor.dress(COLORS[(i*3)%COLORS.size()])
	actor.model.find_child("CampusSatchel",true,false).visible=i%8 not in [2,3,6]
	for gear in ["Earphones","PlumBow","RunnerCap","BookSpecs"]:
		actor.joints.Neck.get_node(gear).visible=gear==["Earphones","PlumBow","RunnerCap","BookSpecs","","","RunnerCap",""][i%8]
	actor.joints.Neck.get_node("RibbonHair").visible=i%8 in [1,4]
	actor.joints.Neck.get_node("SidePart").visible=i%8 in [3,7]
	actor.joints.WristL.get_node("SatchelBook").visible=i%8 in [3,5]
	var hair:Color=Color(["352c3f","79433c","473531","77494f","493944","563c32"][i%6])
	for node in [actor.model.find_child("PixelHair",true,false),actor.joints.Neck.get_node("RibbonHair"),actor.joints.Neck.get_node("SidePart")]:
		neighbors._style_hair(node,hair)
	var p:=_position(row,clock)
	actor.position=p
	actor.pose_at(_along(row,row.progress),i*.93,1.,row.speed>2.)
	actor.idle_clock=i%9
	actor.show()
	return actor

func _distance(row:Dictionary,t:float) -> float:
	return fposmod(row.start+row.heading*row.speed*t,row.distance)

func _along(row:Dictionary,d:float) -> Vector3:
	var v:Vector3=row.curve.sample_baked(minf(d+.24,row.distance))-row.curve.sample_baked(maxf(d-.24,0.))
	return v.normalized()*row.heading

func _road(row:Dictionary,d:float) -> Vector3:
	var edge:=.29*smoothstep(0.,1.2,minf(d,row.distance-d))
	return row.curve.sample_baked(d)+_along(row,d).cross(Vector3.UP)*edge

# Only uninstantiated traffic wraps. Visible students have a finite journey.
func _position(row:Dictionary,t:float) -> Vector3:
	return _road(row,_distance(row,t))

func _camera_planes() -> void:
	planes.clear()
	var camera:=get_viewport().get_camera_3d()
	if not camera: return
	var centre:=camera.global_position-camera.global_basis.z*(camera.near+camera.far)*.5
	for plane:Plane in camera.get_frustum():
		planes.append(-plane if plane.is_point_over(centre) else plane)

func in_view(at:Vector3) -> bool:
	# A padded sphere covers the entire student, including the backpack,
	# moving limbs and the edge of the screen. Never just test the feet.
	var centre:=to_global(at)+Vector3.UP*.9
	for plane:Plane in planes:
		if plane.distance_to(centre)>1.45: return false
	return true

func _retire(id:int) -> void:
	var row:Dictionary=walkers[id]
	claims.erase(row.door)
	row.door=""
	row.retired=clock
	row.seen=-10.
	row.look+=13
	active[id].hide()
	pool.append(active[id])
	active.erase(id)

func _refresh(pos:Vector3) -> void:
	_camera_planes()
	var opening:=not last_position.is_finite() or last_position.distance_to(pos)>20.
	if opening:
		for i in active.keys(): _retire(i)
	var density:float=timetable.period.density
	last_minute=timetable.minute
	limit=maxi(1,roundi(MAX_WALKERS*density))
	var candidates:=[]
	var keep:={}
	for i in active:
		var row:Dictionary=walkers[i]
		var at:Vector3=active[i].position
		var d:=pos.distance_squared_to(at)
		if row.ticket<density: row.depart=-1.
		elif row.depart<0.: row.depart=clock+1.2+fposmod(row.id*2.33,7.)
		if in_view(at): row.seen=clock
		# Keep every on-screen identity, even beyond range or over the new
		# quota. Newly free slots may only be filled outside the frame.
		if not opening and (clock-row.seen<.85 or d<16.):
			keep[i]=true
		elif not opening and d<RANGE*RANGE and row.ticket<density and row.door=="":
			candidates.append([d*.5,i])
	for lane in lanes:
		if not lane.bounds.has_point(pos): continue
		for i in lane.ids:
			if active.has(i): continue
			var row:Dictionary=walkers[i]
			if row.ticket>=density or (not opening and clock-row.retired<3.): continue
			var point:=_position(row,clock)
			var d:=pos.distance_squared_to(point)
			if d>=RANGE*RANGE: continue
			var framed:=in_view(point)
			if not opening and (d<16. or framed): continue
			if d>100. and not framed: d*=4.
			candidates.append([d,i])
	candidates.sort_custom(func(a,b):return a[0]<b[0])
	for candidate in candidates:
		if keep.size()>=limit: break
		keep[candidate[1]]=true
	for i in active.keys():
		if not keep.has(i): _retire(i)
	for i in keep:
		if active.has(i): continue
		var row:Dictionary=walkers[i]
		row.progress=_distance(row,clock)
		row.depart=-1.
		row.detour=0.
		row.wait=0.
		row.turn=0
		row.path=PackedVector3Array()
		active[i]=_walker(row)
	_space_walkers()
	for row in location.hoops:
		var court=courts[row.id]
		court.visible=court.position.distance_squared_to(pos)<64.*64. or (court.visible and in_view(court.position))
		if court.visible and int(row.side)==1 and not is_instance_valid(court.cpu):
			court.enable_scrimmage(courts.keys().find(row.id)/2)
	last_position=pos

func _space_walkers() -> void:
	# Keep headway within each one-way stream, without reversing direction.
	var groups:={}
	for i in active:
		var row:Dictionary=walkers[i]
		if row.door!="": continue
		var key:int=row.curve.get_instance_id()*int(row.heading)
		if not groups.has(key): groups[key]=[]
		row.pace=row.speed
		groups[key].append([row.heading*row.progress,i])
	for group in groups.values():
		if group.size()<2: continue
		group.sort_custom(func(a,b):return a[0]<b[0])
		for k in range(group.size()-2,-1,-1):
			var front:Array=group[k+1]
			var row:Dictionary=walkers[group[k][1]]
			var gap:float=front[0]-group[k][0]
			if gap>1.75: continue
			var ahead:Dictionary=walkers[front[1]]
			var pace:float=0. if ahead.wait>0. else ahead.pace
			row.pace=clampf(pace+(gap-1.05)*1.8,0.,row.speed)

func _destination(row:Dictionary,at:Vector3) -> void:
	# Continue towards an unoccupied real building approach. Prefer one
	# ahead of the walker, reached through the same walk mesh as the player.
	if path_requests>=2: return
	path_requests+=1
	var heading:=_along(row,row.progress)
	var choices:=[]
	for place in stops:
		if claims.has(place.id): continue
		var diff:Vector3=place.stop-at
		var score:=diff.length()+maxf(0.,.25-heading.dot(diff.normalized()))*54.
		if in_view(place.stop): score+=125.
		score+=float((row.look*73+int(place.id.hash()))%19)
		choices.append([score,place])
	choices.sort_custom(func(a,b):return a[0]<b[0])
	for item in choices:
		var stop:Dictionary=item[1]
		var path:PackedVector3Array=router.route(at,stop.stop)
		if path.size()<2: continue
		for i in path.size(): path[i].y=.035
		row.path=path
		row.turn=1
		row.leg_metres=0.
		row.door=stop.id
		row.facing=-stop.normal
		claims[stop.id]=row.id
		return
	# A full set of occupied entrances is a waiting area, not a U-turn.
	row.door="waiting"
	row.facing=heading

func _travel(row:Dictionary,old:Vector3,pos:Vector3,delta:float) -> Vector3:
	if row.door!="":
		if row.turn>=row.path.size(): return old
		var origin:Vector3=row.path[row.turn-1]
		var target:Vector3=row.path[row.turn]
		# Interpolate from the original vertices. Repeated small steps from
		# the previous pose accumulate drift along long triangle boundaries.
		var length:=origin.distance_to(target)
		var distance:float=row.leg_metres+minf(1.52,row.speed)*delta
		var next:=target if distance>=length else origin.lerp(target,distance/length)
		if next.distance_to(pos)<.78 and next.distance_to(pos)<old.distance_to(pos): return old
		row.leg_metres=distance
		if distance>=length:
			row.turn+=1
			row.leg_metres=0.
		return next
	var ahead:=_along(row,row.progress)
	var across:=ahead.cross(Vector3.UP)
	var d:=clampf(row.progress+row.heading*row.pace*delta,0.,row.distance)
	var base:=_road(row,d)
	var forward:float=(pos-base).dot(ahead)
	var side:float=(pos-base).dot(across)
	# Step round the player and return to the line only after passing.
	if forward< -2.4 or forward>3. or absf(side)>1.25: row.detour=0.
	elif absf(side)<.86 and row.detour==0.:
		var offset:=side-.98 if side>0. else side+.98
		if router.contains(base+across*offset): row.detour=offset
		elif router.contains(base-across*offset): row.detour=-offset
	var target:Vector3=base+across*row.detour
	var next:=old.move_toward(target,delta*maxf(2.55,row.pace))
	if row.detour!=0. or old.distance_squared_to(base)>.25:
		if not router.contains(next):
			row.detour=0.
			next=old.move_toward(base,row.pace*delta)
	if next.distance_to(pos)<.70 and next.distance_to(pos)<old.distance_to(pos):
		row.wait+=delta
		if row.wait>1.7: _destination(row,old)
		return old
	row.wait=0.
	row.progress=d
	var remaining:float=row.distance-d if row.heading>0. else d
	if remaining<.12 or (row.depart>=0. and clock>=row.depart): _destination(row,next)
	return next

func court_at(pos:Vector3) -> Dictionary:
	for row in location.hoops:
		var court=courts[row.id]
		if pos.distance_squared_to(court.position)>50.: continue
		var foot:Vector3=court.to_local(pos)
		if absf(foot.x)<2.32 and foot.z>2.55 and foot.z<6.24 and absf(foot.y)<.35:
			return row
	return {}

func tick(delta:float,player:Node3D,reduced:bool) -> void:
	var pos:=player.position
	refresh-=delta
	clock+=delta
	path_requests=0
	if refresh<=0 or last_position.distance_squared_to(pos)>25. or last_minute!=timetable.minute:
		refresh=.27
		_refresh(pos)
	var closest:=1.9
	passer=null
	for i in active:
		var actor=active[i]
		var row:Dictionary=walkers[i]
		var old:Vector3=actor.position
		var next:=_travel(row,old,pos,delta)
		actor.position=next
		actor.step(next-old,delta,row.pace>2. and row.door=="")
		var arrived:bool=row.door!="" and row.turn>=row.path.size()
		if arrived:
			actor.face(row.facing)
			actor.joints.Neck.rotation.y=.26*sin(clock*.67+i)
		elif row.wait>0.: actor.face(pos-old)
		if row.look%8 in [3,5]:
			actor.joints.ElbowL.rotation.x=-1.28 if arrived else -.93
			if arrived: actor.joints.Neck.rotation.x=.28
		if next.distance_to(pos)<closest:
			closest=next.distance_to(pos)
			passer=actor
			actor.set_meta("walker_id",row.look)
	nearby=court_at(pos)
	for id in courts:
		var court=courts[id]
		if not court.visible or not is_instance_valid(court.cpu): continue
		var p:Vector3=court.to_local(pos)
		court.share_court(delta,p)

func say_hello(pos:Vector3) -> void:
	if not is_instance_valid(passer): return
	passer.face(pos-passer.position)
	var lines:=["耳机里的歌刚好放完，走到下一栋楼再听一首。","树下那条路凉快，一起走一段？","我先跑一圈，球场见！",
		"我去图书馆还书，你也要去吗？","听说篮球队在馆里练罚球，想去看看吗？","我刚抄完板书，先去找同学对一下答案。",
		"打开地图搜篮球场，到了白色脚印附近就能训练。","课间出来透口气。下节课在哪栋楼来着？"]
	Game.notice(lines[int(passer.get_meta("walker_id"))%lines.size()])

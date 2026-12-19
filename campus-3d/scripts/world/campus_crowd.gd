extends Node3D
## Keep long-distance walkers as distances on polylines. Only nearby people
## borrow a rig. The entire crowd shares the same Blender meshes.
const BODY=preload("res://scripts/world/campus_student_body.gd")
const Basket=preload("res://scripts/world/campus_basket.gd")
const COLORS=["ed9545","478fb7","e66573","c6a4e5","5885ce","79b374","ea6347","6e99bd","c68c57","5fc6b7"]
const MAX_WALKERS:=22
const RANGE:=45.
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

func setup(life,region:String,hosts) -> void:
	neighbors=hosts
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
		var offset:float=float((lanes.size()*47+23)%101)/101.
		var ids:=[]
		for j in n:
			var id:=walkers.size()
			var speed:=2.88 if id%8==2 else 1.15+float((id*53)%47)*.011
			var start:=length*(j+offset)/n
			if (j+lanes.size())%2==1: start=length*2.-start
			walkers.append({"curve":curve,"distance":length,"start":start,"speed":speed,"id":id})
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
	var i:int=row.id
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
	actor.pose_at(_position(row,clock+.08)-p,i*.93,1.,row.speed>2.)
	actor.idle_clock=i%9
	actor.show()
	return actor

func _position(row:Dictionary,t:float) -> Vector3:
	var length:float=row.distance
	var phase:=fposmod(float(row.start)+float(row.speed)*t,2.*length)
	var d:=pingpong(phase,length)
	var base:Vector3=row.curve.sample_baked(d)
	var along:Vector3=row.curve.sample_baked(minf(d+.24,length))-row.curve.sample_baked(maxf(d-.24,0.))
	# Pass on opposite sides, easing across the centre at either turning point.
	var offset:float=.29*smoothstep(0.,1.2,minf(d,length-d))
	return base+along.normalized().cross(Vector3.UP)*(offset if phase<length else -offset)

func _refresh(pos:Vector3) -> void:
	var candidates:=[]
	for lane in lanes:
		if not lane.bounds.has_point(pos): continue
		for i in lane.ids:
			var d:=pos.distance_squared_to(_position(walkers[i],clock))
			if d<RANGE*RANGE: candidates.append([d,i])
	candidates.sort_custom(func(a,b):return a[0]<b[0])
	var keep:={}
	for j in mini(candidates.size(),MAX_WALKERS): keep[candidates[j][1]]=true
	for id in active.keys():
		if not keep.has(id):
			active[id].hide()
			pool.append(active[id])
			active.erase(id)
	for id in keep:
		if not active.has(id): active[id]=_walker(walkers[id])
	for row in location.hoops:
		var court=courts[row.id]
		court.visible=court.position.distance_squared_to(pos)<64.*64.
		if court.visible and int(row.side)==1 and not is_instance_valid(court.cpu):
			court.enable_scrimmage(courts.keys().find(row.id)/2)
	last_position=pos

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
	if refresh<=0 or last_position.distance_squared_to(pos)>25.:
		refresh=.27
		_refresh(pos)
	var closest:=1.9
	passer=null
	for i in active:
		var actor=active[i]
		var row:Dictionary=walkers[i]
		var old:Vector3=actor.position
		var next:=_position(row,clock)
		# Yield along the path before walking straight into the player.
		if pos.distance_to(next)<.88 and pos.distance_to(next)<pos.distance_to(old):
			row.start-=row.speed*delta
			next=old
			actor.face(pos-old)
		actor.position=next
		actor.step(next-old,delta,row.speed>2.)
		if i%8 in [3,5]: actor.joints.ElbowL.rotation.x=-.93
		if next.distance_to(pos)<closest:
			closest=next.distance_to(pos)
			passer=actor
			actor.set_meta("walker_id",i)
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

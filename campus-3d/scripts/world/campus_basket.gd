extends Node3D
## Local origin below the hoop. +Z points into the painted court.
const KIT=preload("res://assets/campus_days/campus_days.glb")
const BODY=preload("res://scripts/world/campus_student_body.gd")
const R:=.122
const G:=9.81
const STEP:=1./240.
static var parts:Dictionary={}
var actor
var ball:MeshInstance3D
var net:MeshInstance3D
var mark:MeshInstance3D
var height:=3.05
var board:=.36
var floor_y:=.075
var state:="idle"
var power:=0.
var aim:=0.
var elapsed:=0.
var spin:=0.
var shot_no:=0
var clock:=0.
var velocity:=Vector3.ZERO
var swish:=0.
var first_bounce:=false
var made:=false
var contact:=""
var outcome:=""
var return_from:=Vector3.ZERO
var cpu
var partner
var seed_index:=0
var waiting:=false
var cpu_start:Vector3
signal resolved(success:bool, reason:String)
signal impact(kind:String,gain:float)
var pickup:Vector3
var last_tap:=-2.

static func piece(parent:Node, key:String, at:=Vector3.ZERO) -> MeshInstance3D:
	if parts.is_empty():
		var kit:=KIT.instantiate()
		for m in kit.find_children("*","MeshInstance3D",true,false): parts[str(m.name)]=m.mesh
		kit.free()
	var node:=MeshInstance3D.new()
	node.mesh=parts[key]
	node.name=key
	node.position=at
	parent.add_child(node)
	return node

func setup(info:Dictionary,indoor:=false) -> void:
	height=info.get("height",3.05)
	board=info.get("board",.36)
	floor_y=.035 if indoor else .094 if board<.3 else .07
	if indoor: piece(self,"Goal")
	piece(self,"Rim",Vector3.UP*height)
	net=piece(self,"Net",Vector3.UP*height)
	mark=piece(self,"Footmark",Vector3(0,floor_y+.036,4.45))
	mark.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ball=piece(self,"Ball")
	ball.hide()

func local_foot() -> Vector3:
	return to_local(actor.global_position)

func aim_point() -> Vector3:
	var pos:=local_foot()
	return Vector3(-pos.x,0,-pos.z).normalized().rotated(Vector3.UP,-aim)

func ready_player(student) -> void:
	actor=student
	actor.pose_at(aim_point() if actor.get_parent()==self else global_basis*aim_point(),0.,0.,false)
	actor.model.position=Vector3.ZERO
	state="ready"
	elapsed=0.
	ball.show()
	mark.hide()
	_dribble()

func reset_player() -> void:
	if is_instance_valid(actor):
		actor.model.position=Vector3.ZERO
		actor.pose_at(actor.basis.z,0.,0.,false)
	actor=null
	state="idle"
	ball.hide()
	mark.show()
	net.scale=Vector3.ONE
	power=0.
	aim=0.
	swish=0.

func target_power() -> float:
	var p:=local_foot()
	return clampf(.62+(Vector2(p.x,p.z).length()-4.45)*.063,.40,.84)

func press() -> void:
	if state!="ready": return
	pickup=ball.position
	state="charge"
	elapsed=0.
	power=0.

func release() -> void:
	if state!="charge": return
	pickup=ball.position
	state="rise"
	elapsed=0.
	made=false
	contact=""
	outcome=""
	first_bounce=false
	shot_no+=1

func _hands() -> Vector3:
	var center:Vector3=(actor.joints.WristR.global_position+actor.joints.WristL.global_position)*.5
	return to_local(center)+aim_point()*.118+Vector3.UP*.096

func _dribble() -> void:
	var cycle:=fposmod(clock*1.37,1.)
	if cycle<.13: _bounce(.19)
	var lift:=4.*cycle*(1.-cycle)
	actor.joints.ShoulderR.rotation.x=-.18-lift*.39
	actor.joints.ElbowR.rotation.x=-.25*lift
	var pos:=to_local(actor.to_global(Vector3(.31,0,.24)))
	pos.y=floor_y+R+lift*.51
	ball.position=pos
	ball.rotation.x=clock*2.

func _bounce(gain:float) -> void:
	if clock-last_tap>.18:
		impact.emit("bounce",gain)
		last_tap=clock

func _pose(bend:float, reach:float, lift:float, wrist:float) -> void:
	var j:Dictionary=actor.joints
	actor.model.position.y=lift
	j.Pelvis.position.y=actor.home.Pelvis.y-.185*bend
	j.Spine.rotation.x=.21*bend-.08*reach
	j.Neck.rotation.x=-.28-.18*bend
	for side in ["L","R"]:
		var s:=1. if side=="R" else -1.
		j["Hip"+side].rotation.x=-.72*bend
		j["Knee"+side].rotation.x=1.44*bend+.24*lift
		j["Ankle"+side].rotation.x=-.72*bend+.45*lift
		j["Shoulder"+side].rotation=Vector3(-1.05-1.22*reach, -s*.36,0.)
		j["Elbow"+side].rotation.x=-.69-.51*sin(PI*reach)+.32*reach
		j["Wrist"+side].rotation.x=-.33+.97*wrist

func _launch() -> void:
	state="flight"
	elapsed=0.
	ball.position=_hands()
	var p:=ball.position
	# Keep the entry angle steep enough to clear the front of a 45 cm hoop.
	var duration:=1.12+clampf((Vector2(p.x,p.z).length()-4.)*.074,-.12,.18)
	# Free flight starts at the moving wrists. The vertical component and
	# horizontal speed are independent of the eventual make/miss evaluation.
	var d:=Vector2(p.x,p.z).length()
	var error:=power-target_power()
	var excess:=error*(.16+minf(1.,absf(error)*2.9))
	velocity=aim_point()*(d/duration)*(1.+.62*excess)
	velocity.y=(height-p.y)/duration+.5*G*duration+1.05*excess
	spin=0.

func _impact(normal:Vector3, penetration:float, elasticity:float) -> void:
	ball.position+=normal*(penetration+.0001)
	var v:=velocity.dot(normal)
	if v<0.: velocity-=normal*(1.+elasticity)*v

func _physics(dt:float) -> void:
	var old:=ball.position
	velocity.y-=G*dt
	ball.position+=velocity*dt
	var p:=ball.position
	if absf(p.x)<.77+R and p.y>height-.2-R and p.y<height+.7+R and old.z>=-board+R and p.z< -board+R:
		_impact(Vector3.BACK,-board+R-p.z,.67)
		impact.emit("glass",.34)
		contact="打板"
	p=ball.position
	var radial:=Vector3(p.x,0,p.z)
	var nearest:=radial.normalized()*.228+Vector3.UP*height
	if radial.length_squared()<.000001: nearest.x=.228
	var delta:=p-nearest
	if delta.length()<R+.017 and not made:
		if contact!="碰框": impact.emit("rim",.31)
		_impact(delta.normalized(),R+.017-delta.length(),.62)
		contact="碰框"
	p=ball.position
	# Count only a descending crossing of the physical rim, never a power value.
	if not made and not first_bounce and old.y>=height and p.y<height and velocity.y<0.:
		var cross_pos:=old.lerp(p,(height-old.y)/(p.y-old.y))
		if Vector2(cross_pos.x,cross_pos.z).length() < .228-R:
			made=true
			swish=.42
			velocity.x*=.29
			velocity.z*=.29
			velocity.y*=.72
			outcome="空心入网" if contact=="" else contact+"命中"
			impact.emit("net",.73)
			resolved.emit(true,outcome)
	if ball.position.y<floor_y+R:
		if velocity.y<-.8: _bounce(minf(-velocity.y*.05,.36))
		_impact(Vector3.UP,floor_y+R-ball.position.y,.58)
		velocity*=Vector3(.78,1.,.78)
		first_bounce=true

func advance(delta:float) -> void:
	if state=="idle": return
	clock+=delta
	elapsed+=delta
	swish=maxf(0.,swish-delta)
	net.scale=Vector3.ONE+Vector3(-.13,.44,-.13)*sin(PI*swish/.42)
	var f:=aim_point()
	actor.face(global_basis*f if actor.get_parent()!=self else f)
	actor.step(Vector3.ZERO,delta,false)
	match state:
		"ready":
			_dribble()
		"charge":
			power=clampf(elapsed/1.32,0.,1.)
			var gather:=smoothstep(0.,.18,elapsed)
			_pose((.28+.72*power)*gather,0.,0.,0.)
			for side in ["L","R"]:
				actor.joints["Shoulder"+side].rotation.x*=gather
				actor.joints["Elbow"+side].rotation.x*=gather
			ball.position=pickup.lerp(_hands(),gather)
		"rise":
			var t:=clampf(elapsed/.32,0.,1.)
			var u:=smoothstep(0.,.9,t)
			var air:=clampf((elapsed-.088)/.50,0.,1.)
			_pose((.28+.72*power)*(1.-u),u,1.22*air*(1.-air),0.)
			ball.position=pickup.lerp(_hands(),smoothstep(0.,.10,elapsed))
			if t>=1.: _launch()
		"flight":
			var air:=clampf((elapsed+.232)/.50,0.,1.)
			var recover:=smoothstep(.30,.70,elapsed)
			_pose(.38*sin(PI*clampf((elapsed-.195)/.3,0.,1.)),1.-recover,1.22*air*(1.-air),smoothstep(0.,.12,elapsed))
			var relax:=smoothstep(.56,1.,elapsed)
			for side in ["L","R"]:
				for joint in ["Shoulder","Elbow","Wrist"]:
					actor.joints[joint+side].rotation*=1.-relax
			var rest:=delta
			while rest>.0000001:
				var dt:=minf(STEP,rest)
				_physics(dt)
				rest-=dt
			spin+=delta*10.
			ball.rotation.x=spin
			if (first_bounce and elapsed>1.96) or elapsed>2.75:
				if not made:
					outcome=contact+"弹出" if contact!="" else "偏出" if absf(aim)>.038 else "力量不足" if power<target_power() else "力量偏大"
					resolved.emit(false,outcome)
				state="return"
				elapsed=0.
				return_from=ball.position
		"return":
			var t:=clampf(elapsed/.82,0.,1.)
			var end:=to_local(actor.to_global(Vector3(.31,.64,.24)))
			var p:=return_from.lerp(end,t)
			var u:=t/.62 if t<.62 else (t-.62)/.38
			if t>=.62 and t<.76: _bounce(.175)
			p.y=lerpf(return_from.y,floor_y+R,u)+1.6*u*(1.-u) if t<.62 else lerpf(floor_y+R,end.y,u)+.7*u*(1.-u)
			ball.position=p
			ball.rotation.x-=delta*8.
			if t>=1.:
				state="ready"
				elapsed=0.
				power=0.
				aim=0.

func enable_scrimmage(index:int) -> void:
	seed_index=index
	cpu=BODY.new()
	add_child(cpu)
	cpu.position=Vector3(.75 if index%2 else -.95,floor_y,3.86)
	cpu_start=cpu.position
	cpu.dress(["f57742","65b5fd","cd486d","73b168"][index%4])
	partner=BODY.new()
	add_child(partner)
	partner.position=Vector3(1.84,floor_y,1.45)
	partner.dress(["ffb446","85ced3","ff9346"][index%3])
	for athlete in [cpu,partner]:
		athlete.model.find_child("CampusSatchel",true,false).hide()
	ready_player(cpu)
	mark.show()
	elapsed=-.29*(index%6)

# Move both players out of the lane before handing over the ball. Keep them
# visible at the sideline while the visitor is shooting.
func hand_over() -> void:
	if waiting or not is_instance_valid(cpu): return
	reset_player()
	partner.model.position=Vector3.ZERO
	waiting=true

func _move_athlete(student, point:Vector3, focus:Vector3, delta:float) -> void:
	var old:Vector3=student.position
	student.position=old.move_toward(point,3.65*delta)
	student.step(student.position-old,delta,false)
	if student.position.is_equal_approx(point): student.face(focus-point)

func share_court(delta:float,foot:Vector3) -> void:
	if not is_instance_valid(cpu): return
	if foot.z>-.1 and foot.z<7.9 and absf(foot.x)<3.35: hand_over()
	if not waiting:
		practice(delta)
		return
	if state=="idle" and (foot.z<-.65 or foot.z>8.65 or absf(foot.x)>4.15):
		_move_athlete(cpu,cpu_start,Vector3.ZERO,delta)
		_move_athlete(partner,Vector3(1.84,floor_y,1.45),cpu_start,delta)
		if cpu.position.is_equal_approx(cpu_start):
			waiting=false
			ready_player(cpu)
			mark.show()
		return
	var focus:=ball.position if state=="flight" else foot
	_move_athlete(cpu,Vector3(-3.8,floor_y,1.78),focus,delta)
	_move_athlete(partner,Vector3(-2.95,floor_y,.58),focus,delta)
	for student in [cpu,partner]:
		if student.pose!="idle": continue
		student.joints.Neck.rotation.x=-clampf((focus.y-1.25)*.16,0.,.46)
		if state=="flight" and made:
			for side in ["L","R"]:
				student.joints["Shoulder"+side].rotation.x=-2.37-.41*sin(clock*16.)
				student.joints["Elbow"+side].rotation.x=-.59

func practice(delta:float) -> void:
	if not is_instance_valid(cpu): return
	if state=="ready" and elapsed>1.35: press()
	if state=="charge" and power>=target_power()+([0.,.19,-.16,0.][(shot_no+seed_index)%4]): release()
	advance(delta)
	var dest:=Vector3(1.84,floor_y,1.45+sin(clock*1.56)*.58)
	if state=="flight":
		dest.x=clampf(ball.position.x+.66,-1.95,1.95)
		dest.z=clampf(ball.position.z,1.06,2.28)
	var old:Vector3=partner.position
	partner.position=old.move_toward(dest,delta*2.34)
	partner.step(partner.position-old,delta,false)
	if old.distance_to(partner.position)<delta*.7: partner.face(cpu.position-old)
	var leap:=sin(PI*clampf((elapsed-.78)/.5,0.,1.)) if state=="flight" else 0.
	partner.model.position.y=leap*.23
	for s in ["L","R"]: partner.joints["Shoulder"+s].rotation.x-=leap*2.54

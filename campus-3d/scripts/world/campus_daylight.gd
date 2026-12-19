extends RefCounted
## The campus and the follow camera own different environments. Keep their
## lighting in sync, and keep each instance's window materials local.
var last_second:=-1
var last_sky:Environment
var last_map:=false
var sources:Array[Vector3]=[]
var floodlights:Dictionary={}
var fixtures:Dictionary={}
var lights_on:=false
var last_focus:=Vector3.INF

func _environment(env:Environment, clock, atlas:bool) -> void:
	var day:float=clock.daylight
	var glow:float=clock.twilight
	env.ambient_light_color=Color("97b6ff").lerp(Color("e1edff"),day).lerp(Color("ffddcd"),glow*.6)
	env.ambient_light_energy=lerpf(.36 if atlas else .265,.56,day)
	env.background_color=Color("10192f").lerp(Color("1d3d48"),day)
	if env.sky:
		env.fog_light_color=Color("273462").lerp(Color("b2dcf0"),day).lerp(Color("f9ad87"),glow*.8)
		env.fog_density=lerpf(.005,.0021,day)

func update(view,clock) -> void:
	var env:Environment=view.follow.atmosphere
	var atlas:bool=view.overview and view.character!=null
	if last_second!=clock.seconds or env!=last_sky or last_map!=atlas:
		last_second=clock.seconds
		last_sky=env
		last_map=atlas
		var sun:DirectionalLight3D=view.world.get_node("WarmAfternoonSun")
		var hour:float=clock.seconds/3600.
		var day:float=clock.daylight
		var solar_angle:float=(hour-12.)*PI/13.
		var moon_angle:float=wrapf(hour,-12.,12.)*PI/13.
		var solar:=Vector3(-sin(solar_angle),.94*cos(solar_angle),.37).normalized()
		var moon:=Vector3(-sin(moon_angle),.43*cos(moon_angle),.72).normalized()
		var light:=moon.lerp(solar,day)
		light.y=maxf(light.y,.28)
		sun.basis=Basis.looking_at(-light.normalized(),Vector3.UP)
		sun.light_color=Color("94acff").lerp(Color("fff0ce"),day).lerp(Color("ff9256"),clock.twilight)
		sun.light_energy=lerpf(.134,.375,day)+clock.twilight*.087
		var foliage:=Color("415780").lerp(Color.WHITE,day).lerp(Color("f4b38c"),clock.twilight*.7)
		if view.grove.painted.shader:
			view.grove.painted.set_shader_parameter("light_dir",light.normalized())
			view.grove.painted.set_shader_parameter("sky_tint",Vector3(foliage.r,foliage.g,foliage.b))
		_environment(view.world.get_world_3d().environment,clock,atlas)
		if env:
			_environment(env,clock,false)
			var sky:ShaderMaterial=env.sky.sky_material
			sky.set_shader_parameter("daylight",day)
			sky.set_shader_parameter("twilight",clock.twilight)
			sky.set_shader_parameter("sun_dir",solar)
			sky.set_shader_parameter("moon_dir",moon)
		var late:float=smoothstep(22.,23.8,hour) if hour>12. else 1.-smoothstep(5.,6.5,hour)
		for surface in view.spring.palette.values():
			surface.set_shader_parameter("lamps",clock.lamps)
			surface.set_shader_parameter("occupancy",lerpf(.65,.18,late))
	var focus:Vector3=view.character.position if view.character else view.student_body.position
	if focus.distance_squared_to(last_focus)>4. or (clock.lamps>0. and not atlas)!=lights_on:
		_nearby(view.world,focus,clock.lamps>0. and not atlas)
	for i in fixtures:
		var lamp:OmniLight3D=fixtures[i]
		var dist:=focus.distance_to(lamp.position)
		lamp.light_energy=(2.95 if floodlights.has(i) else 1.65)*clock.lamps*(1.-smoothstep(12.,24.,dist))

func _nearby(world:Node3D,focus:Vector3,on:bool) -> void:
	last_focus=focus
	lights_on=on
	var wanted:=[]
	if on:
		for i in sources.size():
			var d:=focus.distance_squared_to(sources[i])
			if d<26.*26.: wanted.append([d,i])
		wanted.sort_custom(func(a,b):return a[0]<b[0])
	var keep:={}
	for j in mini(6,wanted.size()):
		var id:int=wanted[j][1]
		keep[id]=true
		if fixtures.has(id): continue
		var lamp:=OmniLight3D.new()
		lamp.name="EntryLight"+str(id)
		lamp.light_color=Color("ffbc70")
		lamp.omni_range=8.3
		lamp.omni_attenuation=1.35
		if floodlights.has(id):
			lamp.light_color=Color("fff0de")
			lamp.omni_range=13.
		lamp.position=sources[id]
		lamp.shadow_enabled=false
		world.add_child(lamp)
		fixtures[id]=lamp
	for id in fixtures.keys():
		if keep.has(id): continue
		fixtures[id].queue_free()
		fixtures.erase(id)

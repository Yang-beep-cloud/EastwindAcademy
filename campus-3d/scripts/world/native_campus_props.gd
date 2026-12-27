extends RefCounted
## Texture-free campus props. Every returned node is an ordinary native Godot
## node without a script, ready for PackedScene baking after assigning owners.
## Coordinates and sizes are campus SOURCE units. Tree/tunnel/stop positions
## denote ground pivots; road/lake points are already in parent SOURCE space.
## Optional colors/widths are data-driven. Invalid geometry yields an empty
## named root with validation_error metadata instead of invented geometry.

static func make_tree(spec: Dictionary) -> Node2D:
	var root = _root(spec,"Tree",true)
	var height = _number(spec.get("height",60),60,24,240)
	var variant = int(_number(spec.get("variant",0),0,-9999,9999))
	variant = posmod(variant,3)
	var pink = str(spec.get("palette","green"))=="pink"
	var dark = Color("435f3b") if not pink else Color("95657a")
	var mid = Color("5d8348") if not pink else Color("d59ba9")
	var light = Color("81a65c") if not pink else Color("ecc1c2")
	var width = height*(0.66 if variant!=1 else 0.57)
	var trunk_width = maxf(4.0,height*0.075)
	_polygon(root,"GroundShadow",_ellipse(Vector2(0,-1),Vector2(width*0.34,4)),Color("758061"))
	_rectangle(root,"Trunk",Rect2(-trunk_width*0.5,-height*0.46,trunk_width,height*0.46),Color("78533a"))
	_rectangle(root,"TrunkHighlight",Rect2(-trunk_width*0.5,-height*0.38,2,height*0.38),Color("aa8050"))
	var crown = PackedVector2Array([
		Vector2(-0.12,-1),Vector2(0.16,-1),Vector2(0.16,-0.95),Vector2(0.33,-0.95),
		Vector2(0.33,-0.85),Vector2(0.43,-0.85),Vector2(0.43,-0.69),Vector2(0.5,-0.69),
		Vector2(0.5,-0.47),Vector2(0.37,-0.47),Vector2(0.37,-0.35),Vector2(0.12,-0.35),
		Vector2(0.12,-0.31),Vector2(-0.18,-0.31),Vector2(-0.18,-0.36),Vector2(-0.4,-0.36),
		Vector2(-0.4,-0.47),Vector2(-0.5,-0.47),Vector2(-0.5,-0.69),Vector2(-0.41,-0.69),
		Vector2(-0.41,-0.84),Vector2(-0.28,-0.84),Vector2(-0.28,-0.94),Vector2(-0.12,-0.94)])
	for i in range(crown.size()):
		crown[i] = Vector2(crown[i].x*width,crown[i].y*height)
		if variant==2: crown[i].x=-crown[i].x
	_polygon(root,"CrownOutline",crown,dark)
	var core = PackedVector2Array()
	for p in crown: core.append((p-Vector2(0,-height*0.63))*0.87+Vector2(0,-height*0.65))
	_polygon(root,"Crown",core,mid)
	_polygon(root,"UpperLeaves",PackedVector2Array([
		Vector2(-width*0.28,-height*0.85),Vector2(-width*0.1,-height*0.85),
		Vector2(-width*0.1,-height*0.94),Vector2(width*0.12,-height*0.94),
		Vector2(width*0.12,-height*0.85),Vector2(width*0.25,-height*0.85),
		Vector2(width*0.25,-height*0.74),Vector2(width*0.06,-height*0.74),
		Vector2(width*0.06,-height*0.67),Vector2(-width*0.29,-height*0.67)]),light)
	_rectangle(root,"LeafCluster",Rect2(-width*0.31,-height*0.58,width*0.18,height*0.09),light)
	_circle_collision(root,"TrunkCollision",Vector2.ZERO,4.0)
	return root

static func make_lake(spec: Dictionary) -> Node2D:
	var root = _root(spec,"Lake",false)
	root.z_index=-3
	var points = _polygon_points(spec.get("points",[]))
	if points.is_empty():
		root.set_meta("validation_error","Lake requires a simple non-zero-area polygon")
		return root
	var shore_width = _number(spec.get("shore_width",5),5,2,30)
	var shore = _color(spec.get("shore_color","#b9aa7d"),Color("b9aa7d"))
	var water = _color(spec.get("water_color","#628e91"),Color("628e91"))
	var shores = Geometry2D.offset_polygon(points,shore_width,Geometry2D.JOIN_MITER)
	for i in range(shores.size()): _polygon(root,"Shore_%02d" % i,shores[i],shore)
	_polygon(root,"Water",points,water)
	var rims = Geometry2D.offset_polygon(points,-3.0,Geometry2D.JOIN_MITER)
	for i in range(rims.size()):
		var loop = rims[i].duplicate()
		loop.append(loop[0])
		_line(root,"ShallowRim_%02d" % i,loop,water.lightened(0.16),2.0)
	var bounds = Rect2(points[0],Vector2.ZERO)
	for point in points: bounds=bounds.expand(point)
	# Deterministic ripples are clipped to the real water outline. Sampling is
	# capped so large lakes do not generate unbounded numbers of editor nodes.
	var spacing = maxf(34.0,sqrt(bounds.size.x*bounds.size.y/120.0))
	var row = 0
	var y = bounds.position.y+spacing*0.5
	var ripple_index = 0
	while y<bounds.end.y:
		var x = bounds.position.x+spacing*(0.5+0.5*(row%2))
		while x<bounds.end.x:
			var width = 10.0+float((ripple_index+row)%3)*4.0
			var segment = PackedVector2Array([Vector2(x,y),Vector2(x+width,y)])
			var pieces = Geometry2D.intersect_polyline_with_polygon(segment,points)
			for piece in pieces:
				if piece.size()>1 and piece[0].distance_to(piece[-1])>=6.0:
					_line(root,"Ripple_%03d" % ripple_index,piece,water.lightened(0.25),2.0)
					ripple_index+=1
			x+=spacing*1.6
		row+=1
		y+=spacing
	var body = _body(root,"WaterCollision")
	var collision = CollisionPolygon2D.new()
	collision.name="WaterOutline"
	collision.polygon=points
	body.add_child(collision)
	return root

static func make_road(spec: Dictionary) -> Node2D:
	var root = _root(spec,"Road",false)
	root.z_index=-2
	var points = _points(spec.get("points",[]))
	if points.size()<2:
		root.set_meta("validation_error","Road requires at least two finite points")
		return root
	var width = _number(spec.get("width",32),32,4,300)
	var edge_color = _color(spec.get("edge_color","#c0b38e"),Color("c0b38e"))
	var road_color = _color(spec.get("color","#8b9189"),Color("8b9189"))
	_line(root,"WarmShoulder",points,edge_color.darkened(0.12),width+10.0)
	_line(root,"StoneCurb",points,edge_color,width+4.0)
	_line(root,"RoadSurface",points,road_color,width)
	if bool(spec.get("center_line",false)):
		var dash_index = 0
		for index in range(points.size()-1):
			var a = points[index]
			var b = points[index+1]
			var length = a.distance_to(b)
			var offset = 8.0
			while offset<length-4.0:
				var start = a.lerp(b,offset/length)
				var finish = a.lerp(b,minf(offset+12.0,length)/length)
				_line(root,"CenterDash_%03d" % dash_index,PackedVector2Array([start,finish]),Color("ddd3a4"),2.0)
				dash_index+=1
				offset+=30.0
	return root

static func make_tunnel(spec: Dictionary) -> Node2D:
	var root = _root(spec,"Tunnel",true)
	var width = _number(spec.get("width",60),60,44,160)
	var opening = _number(spec.get("opening_width",34),34,24,width-12)
	var door_height = _number(spec.get("opening_height",28),28,25,80)
	var wall = _color(spec.get("wall_color","#bcb49c"),Color("bcb49c"))
	var half = width*0.5
	var inner = opening*0.5
	var top = door_height+10.0
	_polygon(root,"PortalDarkness",PackedVector2Array([
		Vector2(-inner,0),Vector2(-inner,-door_height+6),Vector2(-inner+6,-door_height),
		Vector2(inner-6,-door_height),Vector2(inner,-door_height+6),Vector2(inner,0)]),Color("26363b"))
	_polygon(root,"PortalFloor",PackedVector2Array([
		Vector2(-inner,0),Vector2(-inner+4,-6),Vector2(inner-4,-6),Vector2(inner,0)]),Color("77776c"))
	_polygon(root,"LeftPillar",PackedVector2Array([
		Vector2(-half,0),Vector2(-half,-top+12),Vector2(-half+8,-top+4),
		Vector2(-inner+6,-door_height),Vector2(-inner,-door_height+6),Vector2(-inner,0)]),wall)
	_polygon(root,"RightPillar",PackedVector2Array([
		Vector2(inner,0),Vector2(inner,-door_height+6),Vector2(inner-6,-door_height),
		Vector2(half-8,-top+4),Vector2(half,-top+12),Vector2(half,0)]),wall.darkened(0.18))
	_polygon(root,"ArchLintel",PackedVector2Array([
		Vector2(-half+8,-top+4),Vector2(-half+16,-top),Vector2(half-16,-top),
		Vector2(half-8,-top+4),Vector2(inner-6,-door_height),Vector2(-inner+6,-door_height)]),wall.lightened(0.12))
	_line(root,"ArchTrim",PackedVector2Array([
		Vector2(-inner,0),Vector2(-inner,-door_height+6),Vector2(-inner+6,-door_height),
		Vector2(inner-6,-door_height),Vector2(inner,-door_height+6),Vector2(inner,0)]),Color("e1d5b8"),2.0)
	_rectangle(root,"LeftFoot",Rect2(-half-2,-4,half-inner+4,6),wall.darkened(0.22))
	_rectangle(root,"RightFoot",Rect2(inner-2,-4,half-inner+4,6),wall.darkened(0.28))
	_rectangle_collision(root,"LeftPillarCollision",Rect2(-half,-5,half-inner,10))
	_rectangle_collision(root,"RightPillarCollision",Rect2(inner,-5,half-inner,10))
	root.set_meta("clear_opening_width",opening)
	root.set_meta("opening_height",door_height)
	root.set_meta("interactive",true)
	return root

static func make_stop(spec: Dictionary) -> Node2D:
	var root = _root(spec,"BusStop",true)
	var campus_style := str(spec.get("campus_style", ""))
	if campus_style == "east_official_junction":
		return _make_official_junction_stop(root, spec, false)
	if campus_style == "west_official_roundabout":
		return _make_official_junction_stop(root, spec, true)
	if campus_style == "north_official_roadside" or campus_style == "south_official_roadside":
		return _make_official_roadside_stop(root, spec)
	# The interaction pivot is a clear walking area. Shelter legs, bench and sign
	# stay at x >= 20; their collisions cannot block the central radius of 16.
	_polygon(root,"BoardingMarker",_ellipse(Vector2(0,-1),Vector2(11,5)),Color("688d8d"))
	var marker = _ellipse(Vector2(0,-1),Vector2(11,5))
	marker.append(marker[0])
	_line(root,"BoardingRing",marker,Color("b6d5cf"),2.0)
	_rectangle(root,"ShelterShadow",Rect2(24,-4,62,8),Color("7e8068"))
	_rectangle(root,"ShelterBack",Rect2(30,-27,48,21),Color("9cbbb4"))
	_rectangle(root,"ShelterBackInset",Rect2(34,-23,40,13),Color("b6cec2"))
	_rectangle(root,"LeftShelterPost",Rect2(26,-31,4,31),Color("425e5d"))
	_rectangle(root,"RightShelterPost",Rect2(78,-31,4,31),Color("425e5d"))
	_polygon(root,"ShelterRoof",PackedVector2Array([
		Vector2(20,-32),Vector2(28,-38),Vector2(82,-38),Vector2(88,-32)]),Color("638c77"))
	_rectangle(root,"ShelterEave",Rect2(20,-32,68,4),Color("304e4c"))
	_rectangle(root,"Bench",Rect2(36,-8,34,4),Color("a27d50"))
	_rectangle(root,"BenchLeftFoot",Rect2(40,-4,4,4),Color("53635a"))
	_rectangle(root,"BenchRightFoot",Rect2(62,-4,4,4),Color("53635a"))
	_rectangle(root,"SignPole",Rect2(20,-29,2,29),Color("586765"))
	_rectangle(root,"StopSign",Rect2(14,-40,14,14),Color("e4dec4"))
	_rectangle(root,"StopSignInset",Rect2(16,-38,10,10),Color("377a91"))
	_rectangle(root,"BusGlyph",Rect2(18,-36,6,6),Color("e8e3cd"))
	_rectangle(root,"BusWindshield",Rect2(20,-34,2,2),Color("377a91"))
	_circle_collision(root,"LeftPostCollision",Vector2(28,0),3.0)
	_circle_collision(root,"RightPostCollision",Vector2(80,0),3.0)
	_circle_collision(root,"SignCollision",Vector2(21,0),3.0)
	_rectangle_collision(root,"BenchCollision",Rect2(36,-3,34,6))
	root.set_meta("interactive",true)
	root.set_meta("clear_boarding_radius",16.0)
	return root

static func _make_timetable_sign(root: Node2D, at: Vector2, pole_height: float = 27.0) -> void:
	# The official album endpoint serves the blue campus shuttle timetable. The
	# game draws its shape as geometry so the stop remains editable and readable
	# at pixel scale without shipping the source photograph.
	_rectangle(root,"TimetablePole",Rect2(at.x-1,at.y-pole_height,2,pole_height),Color("59666b"))
	_rectangle(root,"TimetableBoard",Rect2(at.x-13,at.y-pole_height-18,26,18),Color("104c9c"))
	_rectangle(root,"TimetableBoardHeader",Rect2(at.x-13,at.y-pole_height-18,26,4),Color("0b3b7c"))
	for row in range(3):
		_rectangle(root,"TimetableRow_%02d" % row,Rect2(at.x-10,at.y-pole_height-11+row*4,20,1),Color("e8eef2"))
	_rectangle(root,"TimetableBadge",Rect2(at.x+7,at.y-pole_height-15,3,3),Color("e5c15c"))

static func _make_official_junction_stop(root: Node2D, spec: Dictionary, roundabout: bool) -> Node2D:
	# East and West have different traffic geometry in the official oblique map.
	# Both are road-side pickup points rather than a reusable shelter asset.
	var marker = _ellipse(Vector2(0,0),Vector2(11,5))
	_polygon(root,"BoardingMarker",marker,Color("688d8d"))
	marker.append(marker[0])
	_line(root,"BoardingRing",marker,Color("b6d5cf"),2.0)
	if roundabout:
		_polygon(root,"RoundaboutAsphalt",_ellipse(Vector2.ZERO,Vector2(42,27)),Color("686e72"))
		# The official West point sits on the asphalt approach. The planted island
		# is offset from the boarding pivot, matching the oblique map junction.
		_polygon(root,"RoundaboutIsland",_ellipse(Vector2(0,18),Vector2(14,9)),Color("779954"))
		var island_ring:=_ellipse(Vector2(0,18),Vector2(14,9))
		island_ring.append(island_ring[0])
		_line(root,"RoundaboutCurb",island_ring,Color("d9cfaa"),3.0)
		for angle in [-1.15,-0.55,0.55,1.15]:
			var a:=Vector2(cos(angle),sin(angle))*Vector2(31,20)
			var b:=Vector2(cos(angle),sin(angle))*Vector2(41,25)
			_line(root,"RoundaboutLane_%s" % str(angle),PackedVector2Array([a,b]),Color("e4dfce"),2.0)
		for i in range(5):
			_rectangle(root,"RoundaboutCrossing_%02d" % i,Rect2(-32+i*7,-32,3,10),Color("ede9dc"))
		_make_timetable_sign(root,Vector2(18,8),29.0)
		_circle_collision(root,"RoundaboutIslandCollision",Vector2(0,18),13.0)
	else:
		_polygon(root,"EastRoadApron",PackedVector2Array([
			Vector2(-42,-26),Vector2(48,-26),Vector2(70,-8),Vector2(70,17),Vector2(-42,17)]),Color("686e72"))
		_line(root,"EastCurb",PackedVector2Array([Vector2(-42,18),Vector2(21,18),Vector2(47,2)]),Color("d9cfaa"),4.0)
		_rectangle(root,"EastSidewalk",Rect2(23,-43,45,11),Color("c7c3b4"))
		for i in range(5):
			_rectangle(root,"EastCrossing_%02d" % i,Rect2(18+i*6,-25,3,24),Color("ede9dc"))
		_polygon(root,"EastYieldMark",PackedVector2Array([Vector2(1,10),Vector2(12,10),Vector2(6,1)]),Color("d4b955"))
		_make_timetable_sign(root,Vector2(9,-5),31.0)
		_circle_collision(root,"EastSignCollision",Vector2(9,-5),3.0)
	root.set_meta("interactive",true)
	root.set_meta("clear_boarding_radius",16.0)
	root.set_meta("geometry_source",str(spec.get("source_photo","")))
	return root

static func _make_official_roadside_stop(root: Node2D, spec: Dictionary) -> Node2D:
	var marker = _ellipse(Vector2(0,0),Vector2(11,5))
	_polygon(root,"BoardingMarker",marker,Color("688d8d"))
	marker.append(marker[0])
	_line(root,"BoardingRing",marker,Color("b6d5cf"),2.0)
	_rectangle(root,"RoadsideApron",Rect2(-40,-18,80,36),Color("686e72"))
	_line(root,"RoadsideCurb",PackedVector2Array([Vector2(-40,20),Vector2(40,20)]),Color("d9cfaa"),4.0)
	for i in range(5):
		_rectangle(root,"RoadsideCrossing_%02d" % i,Rect2(-20+i*7,-17,3,18),Color("ede9dc"))
	_make_timetable_sign(root,Vector2(18,11),29.0)
	_circle_collision(root,"RoadsideSignCollision",Vector2(18,11),3.0)
	root.set_meta("interactive",true)
	root.set_meta("clear_boarding_radius",16.0)
	root.set_meta("geometry_source",str(spec.get("source_photo","")))
	return root

static func _root(spec: Dictionary, kind: String, positioned: bool) -> Node2D:
	var root = Node2D.new()
	root.name=(kind+"_"+str(spec.get("id","model"))).validate_node_name()
	root.y_sort_enabled=false
	root.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	root.set_meta("prop_kind",kind.to_lower())
	root.set_meta("source_spec",spec.duplicate(true))
	if positioned:
		var position = _point(spec.get("position",[0,0]))
		if position.is_finite(): root.position=position
		else: root.set_meta("validation_error","Position must be a finite coordinate pair")
	return root

static func _point(raw: Variant) -> Vector2:
	if raw is Vector2: return raw
	if raw is Array and raw.size()>=2:
		if (raw[0] is int or raw[0] is float) and (raw[1] is int or raw[1] is float): return Vector2(raw[0],raw[1])
	return Vector2.INF

static func _points(raw: Variant) -> PackedVector2Array:
	var result = PackedVector2Array()
	if not raw is Array and not raw is PackedVector2Array: return result
	if raw.size()>1024: return result
	for entry in raw:
		var point = _point(entry)
		if not point.is_finite(): return PackedVector2Array()
		if result.is_empty() or not result[-1].is_equal_approx(point): result.append(point)
	return result

static func _polygon_points(raw: Variant) -> PackedVector2Array:
	var result = _points(raw)
	if result.size()>2 and result[0].is_equal_approx(result[-1]): result.remove_at(result.size()-1)
	if result.size()<3 or Geometry2D.triangulate_polygon(result).is_empty(): return PackedVector2Array()
	for i in range(result.size()):
		for j in range(i+1,result.size()):
			if j==i+1 or (i==0 and j==result.size()-1): continue
			if Geometry2D.segment_intersects_segment(result[i],result[(i+1)%result.size()],result[j],result[(j+1)%result.size()])!=null: return PackedVector2Array()
	return result

static func _number(raw: Variant, fallback: float, minimum: float, maximum: float) -> float:
	if not raw is float and not raw is int: return fallback
	return clampf(float(raw),minimum,maximum) if is_finite(float(raw)) else fallback

static func _color(raw: Variant, fallback: Color) -> Color:
	if raw is Color: return raw
	if raw is String and Color.html_is_valid(raw): return Color.html(raw)
	return fallback

static func _stepped(raw: PackedVector2Array, closed = false) -> PackedVector2Array:
	var points = PackedVector2Array()
	if raw.is_empty(): return points
	points.append(raw[0].snapped(Vector2(2,2)))
	for i in range(raw.size() if closed else raw.size()-1):
		var a = raw[i]
		var b = raw[(i+1)%raw.size()]
		var steps = maxi(1,ceili(maxf(absf(b.x-a.x),absf(b.y-a.y))/2.0))
		for step in range(1,steps+1):
			var p = a.lerp(b,float(step)/steps).snapped(Vector2(2,2))
			var previous = points[-1]
			if p==previous: continue
			if p.x!=previous.x and p.y!=previous.y: points.append(Vector2(p.x,previous.y))
			points.append(p)
	if closed and points.size()>1 and points[0]==points[-1]: points.remove_at(points.size()-1)
	return points

static func _polygon(parent: Node, node_name: String, raw: PackedVector2Array, color: Color) -> void:
	if raw.size()<3: return
	var points = _stepped(raw,true)
	if Geometry2D.triangulate_polygon(points).is_empty(): points=raw
	if Geometry2D.triangulate_polygon(points).is_empty(): return
	var shape = Polygon2D.new()
	shape.name=node_name
	shape.polygon=points
	shape.color=color
	shape.antialiased=false
	parent.add_child(shape)

static func _rectangle(parent: Node, node_name: String, rect: Rect2, color: Color) -> void:
	_polygon(parent,node_name,PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)]),color)

static func _line(parent: Node, node_name: String, raw: PackedVector2Array, color: Color, width: float) -> void:
	var points = _stepped(raw)
	if points.size()<2: return
	var line = Line2D.new()
	line.name=node_name
	line.points=points
	line.width=width
	line.default_color=color
	line.antialiased=false
	line.joint_mode=Line2D.LINE_JOINT_BEVEL
	line.begin_cap_mode=Line2D.LINE_CAP_BOX
	line.end_cap_mode=Line2D.LINE_CAP_BOX
	parent.add_child(line)

static func _ellipse(center: Vector2, radius: Vector2) -> PackedVector2Array:
	var points=PackedVector2Array()
	for i in range(24):
		var angle=TAU*float(i)/24.0
		points.append(center+Vector2(cos(angle),sin(angle))*radius)
	return points

static func _body(parent: Node, node_name: String) -> StaticBody2D:
	var body=StaticBody2D.new()
	body.name=node_name
	body.collision_layer=1
	body.collision_mask=0
	parent.add_child(body)
	return body

static func _circle_collision(parent: Node, node_name: String, position: Vector2, radius: float) -> void:
	var body=_body(parent,node_name)
	body.position=position
	var collision=CollisionShape2D.new()
	collision.name="GroundShape"
	var shape=CircleShape2D.new()
	shape.radius=radius
	collision.shape=shape
	body.add_child(collision)

static func _rectangle_collision(parent: Node, node_name: String, rectangle: Rect2) -> void:
	var body=_body(parent,node_name)
	body.position=rectangle.get_center()
	var collision=CollisionShape2D.new()
	collision.name="GroundShape"
	var shape=RectangleShape2D.new()
	shape.size=rectangle.size
	collision.shape=shape
	body.add_child(collision)


## 校区边界：砖柱 + 铁艺栏杆 + 绿篱，闸口处留门洞。
## points 为闭合前的折线（overview 单位），gates 为闸口位置数组。
static func make_boundary(points_raw: Array, gates: Array, style: String = "fence") -> Node2D:
	var spec={"id":"boundary","style":style}
	var root=_root(spec,"Boundary",false)
	var line=_points(points_raw)
	if line.size()<3:
		root.set_meta("validation_error","Boundary needs at least three points")
		return root
	var gate_points: Array[Vector2]=[]
	for gate in gates:
		var raw: Variant=gate.get("position", gate) if gate is Dictionary else gate
		var p=_point(raw)
		if p.is_finite(): gate_points.append(p)
	var hedge: Color=Color("4c6047")
	var brick: Color=Color("8d8478")
	var iron: Color=Color("545e5c")
	var rail: Color=Color("6e7876")
	var closed=PackedVector2Array()
	for p in line: closed.append(p)
	closed.append(line[0])
	var clipped=0
	for i in range(closed.size()-1):
		var a: Vector2=closed[i]
		var b: Vector2=closed[i+1]
		var length=a.distance_to(b)
		if length<4.0: continue
		var dir=(b-a)/length
		# 把这条边按闸口切段
		var spans: Array=[]
		for gate in gate_points:
			var near=Geometry2D.get_closest_point_to_segment(gate,a,b)
			if gate.distance_to(near)>26.0: continue
			var u=clampf((near-a).dot(dir)/maxf(length,1.0),0.0,1.0)
			spans.append([u-length*0.0-14.0/maxf(length,1.0), u+14.0/maxf(length,1.0)])
		spans.sort_custom(func(x,y): return x[0]<y[0])
		var cursor=0.0
		var segments: Array=[]
		for span in spans:
			if span[0]>cursor: segments.append([cursor,minf(span[0],1.0)])
			cursor=maxf(cursor,span[1])
			clipped+=1
		if cursor<1.0: segments.append([cursor,1.0])
		for seg in segments:
			var s0: float=seg[0]
			var s1: float=seg[1]
			if s1-s0<0.004: continue
			var p0=a+dir*(length*s0)
			var p1=a+dir*(length*s1)
			_draw_fence_run(root,p0,p1,hedge,brick,iron,rail)
	return root


static func _draw_fence_run(root: Node2D, a: Vector2, b: Vector2, hedge: Color,
		brick: Color, iron: Color, rail: Color) -> void:
	var length=a.distance_to(b)
	if length<2.0: return
	var dir=(b-a)/length
	var nrm=Vector2(-dir.y,dir.x)
	# 绿篱基座（很低的深绿带，像素风）
	_polygon(root,"Hedge_%03d"%root.get_child_count(),PackedVector2Array([
		a+nrm*3.0,b+nrm*3.0,b-nrm*3.0,a-nrm*3.0]),hedge)
	# 栏杆上下横档
	_line(root,"RailTop_%03d"%root.get_child_count(),PackedVector2Array([a,b]),rail,2.0)
	_line(root,"RailBottom_%03d"%root.get_child_count(),PackedVector2Array([a,b]),rail.darkened(0.25),2.0)
	# 竖栅
	var bars=maxi(1,int(length/9.0))
	for i in range(bars+1):
		var p=a+dir*(length*float(i)/float(bars))
		_line(root,"Bar_%03d"%root.get_child_count(),
			PackedVector2Array([p+nrm*2.0,p-nrm*2.0]),iron,2.0)
	# 砖柱
	var piers=maxi(1,int(length/72.0))
	for i in range(piers+1):
		var p=a+dir*(length*float(i)/float(piers))
		_polygon(root,"Pier_%03d"%root.get_child_count(),PackedVector2Array([
			p+Vector2(-4,-14),p+Vector2(4,-14),p+Vector2(4,2),p+Vector2(-4,2)]),brick)
		_polygon(root,"PierCap_%03d"%root.get_child_count(),PackedVector2Array([
			p+Vector2(-6,-16),p+Vector2(6,-16),p+Vector2(6,-13),p+Vector2(-6,-13)]),brick.lightened(0.1))


## 步行校门：两根门柱 + 横梁 + 校名牌，放在闸口处。
## rotation 只用于让门柱沿围墙走向排开，文字保持水平不跟着转。
static func make_gate(spec: Dictionary) -> Node2D:
	var root=_root(spec,"Gate",true)
	var half=_number(spec.get("half_width",30),30,12,90)
	var wall=_color(spec.get("wall_color","#c2bba8"),Color("c2bba8"))
	var post_h=_number(spec.get("post_height",46),46,24,90)
	var ang=_number(spec.get("rotation",0.0),0.0,-PI*4.0,PI*4.0)
	var dir=Vector2(cos(ang),sin(ang))
	for side in [-1.0,1.0]:
		var p: Vector2=dir*(half*side)
		_polygon(root,"Post_%d"%int(side),PackedVector2Array([
			p+Vector2(-5,6),p+Vector2(5,6),p+Vector2(5,-post_h+6),p+Vector2(-5,-post_h+6)]),wall)
		_polygon(root,"PostCap_%d"%int(side),PackedVector2Array([
			p+Vector2(-7,-post_h+6),p+Vector2(7,-post_h+6),
			p+Vector2(7,-post_h+11),p+Vector2(-7,-post_h+11)]),wall.darkened(0.16))
	var a: Vector2=dir*(-half-6)+Vector2(0,-post_h-2)
	var b: Vector2=dir*(half+6)+Vector2(0,-post_h-2)
	_polygon(root,"Beam",PackedVector2Array([
		a+Vector2(-4,0),b+Vector2(4,0),b+Vector2(4,-10),a+Vector2(-4,-10)]),wall.darkened(0.1))
	_polygon(root,"BeamTrim",PackedVector2Array([
		a+Vector2(-4,-10),b+Vector2(4,-10),b+Vector2(4,-7),a+Vector2(-4,-7)]),Color("e6dfc6"))
	var label=Label.new()
	label.text=str(spec.get("label",""))
	label.add_theme_font_size_override("font_size",15)
	label.add_theme_color_override("font_color","e8f0e8")
	label.add_theme_color_override("font_outline_color",Color(0,0,0,0.85))
	label.add_theme_constant_override("outline_size",4)
	label.position=Vector2(0,-post_h-28)
	label.size=Vector2(150,20)
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.position.x=-75
	root.add_child(label)
	_circle_collision(root,"LeftPostCollision",dir*(-half)+Vector2(0,6),5.0)
	_circle_collision(root,"RightPostCollision",dir*half+Vector2(0,6),5.0)
	return root


## 运动场/广场等地面场地（铺色块 + 边线），z 在草地之上、道路之下。
static func make_ground_patch(spec: Dictionary) -> Node2D:
	var root=_root(spec,"Patch",true)
	root.z_index=-9
	if spec.get("kind","")=="track" and spec.has("track"):
		_make_athletics_track(root,spec.track)
		return root
	var poly=_polygon_points(spec.get("points",[]))
	if poly.size()<3:
		root.set_meta("validation_error","Patch needs at least three points")
		return root
	var kind=str(spec.get("kind","court"))
	var base=_color(spec.get("color","#b06a55"),Color("b06a55"))
	_polygon(root,"Surface",poly,base)
	var frame=_patch_frame(poly)
	match kind:
		"track":
			# 跑道：红色环 + 分道线 + 内场草地 + 足球场标线
			var inner=PackedVector2Array()
			for p in poly: inner.append(frame.center+(p-frame.center)*0.73)
			_polygon(root,"Infield",inner,Color("618a4d"))
			for lane in range(1,6):
				var ring=PackedVector2Array()
				var scale=1.0-float(lane)*0.036
				for p in poly: ring.append(frame.center+(p-frame.center)*scale)
				ring.append(ring[0])
				_line(root,"LaneLine_%02d"%lane,ring,Color("e8d9bc"),3.0)
			var loop=PackedVector2Array()
			for p in inner: loop.append(p)
			loop.append(inner[0])
			_line(root,"InfieldLine",loop,Color("dcd8c2"),3.0)
			# 足球场：按内场多边形再摆一个内接矩形，标线不会压到跑道上
			var pitch_frame=_patch_frame(inner)
			var half_long=pitch_frame.half.x*0.78
			var half_short=pitch_frame.half.y*0.48
			var pitch=PackedVector2Array([
				pitch_frame.center-pitch_frame.dir*half_long-pitch_frame.side*half_short,
				pitch_frame.center+pitch_frame.dir*half_long-pitch_frame.side*half_short,
				pitch_frame.center+pitch_frame.dir*half_long+pitch_frame.side*half_short,
				pitch_frame.center-pitch_frame.dir*half_long+pitch_frame.side*half_short])
			pitch.append(pitch[0])
			_line(root,"PitchBoundary",pitch,Color("e5e6c6"),3.0)
			_line(root,"Halfway",PackedVector2Array([
				pitch_frame.center-pitch_frame.side*half_short,
				pitch_frame.center+pitch_frame.side*half_short]),Color("e5e6c6"),3.0)
			var circle=PackedVector2Array()
			for i in range(25):
				var angle=TAU*float(i)/24.0
				circle.append(pitch_frame.center+pitch_frame.dir*cos(angle)*half_short*0.34
					+pitch_frame.side*sin(angle)*half_short*0.34)
			_line(root,"CenterCircle",circle,Color("e5e6c6"),3.0)
			for end in [-1.0,1.0]:
				var goal=pitch_frame.center+pitch_frame.dir*half_long*end
				var inset=pitch_frame.dir*half_long*0.12*end
				var span=pitch_frame.side*half_short*0.50
				_line(root,"Penalty_%d"%int(end),PackedVector2Array([
					goal-span,goal-inset-span,goal-inset+span,goal+span]),Color("e5e6c6"),3.0)
		"court":
			var loop=PackedVector2Array()
			for p in poly: loop.append(p)
			loop.append(poly[0])
			_line(root,"CourtLine",loop,Color("dcd8c2"),3.0)
			# 中间球网/中线
			_line(root,"CourtMid",PackedVector2Array([
				frame.center-frame.side*frame.half.y,
				frame.center+frame.side*frame.half.y]),Color("dcd8c2"),3.0)
			# 中圈
			var circle=PackedVector2Array()
			for i in range(25):
				var angle=TAU*float(i)/24.0
				var r=minf(frame.half.x,frame.half.y)*0.22
				circle.append(frame.center+frame.dir*cos(angle)*r+frame.side*sin(angle)*r)
			_line(root,"CourtCircle",circle,Color("dcd8c2"),3.0)
			# 两侧发球区
			for end in [-1.0,1.0]:
				var goal=frame.center+frame.dir*frame.half.x*end
				var inset=frame.dir*frame.half.x*0.42*end
				var span=frame.side*frame.half.y*0.62
				_line(root,"CourtBox_%d"%int(end),PackedVector2Array([
					goal-span,goal-inset-span,goal-inset+span,goal+span]),Color("dcd8c2"),3.0)
		_:
			var loop2=PackedVector2Array()
			for p in poly: loop2.append(p)
			loop2.append(poly[0])
			_line(root,"PatchEdge",loop2,base.darkened(0.22),2.0)
	return root


## 场地的长轴坐标系：最长边方向为 dir，垂直为 side，half 为沿两轴的半长。
static func _patch_frame(poly: PackedVector2Array) -> Dictionary:
	var center=Vector2.ZERO
	for p in poly: center+=p
	center/=float(poly.size())
	var dir=Vector2.RIGHT
	var longest=0.0
	for i in range(poly.size()):
		var edge=poly[(i+1)%poly.size()]-poly[i]
		if edge.length()>longest:
			longest=edge.length()
			dir=edge.normalized()
	var side=Vector2(-dir.y,dir.x)
	var half=Vector2(0.0,0.0)
	for p in poly:
		var v=p-center
		half.x=maxf(half.x,absf(v.dot(dir)))
		half.y=maxf(half.y,absf(v.dot(side)))
	return {"center":center,"dir":dir,"side":side,"half":half}

## Two equal-radius semicircles joined tangentially by parallel straights.
## Project a single ground-plane geometry into the map's oblique coordinates.
## Lane offsets change radius only, never straight length (unlike uniform scaling).
static func track_ring(track: Dictionary, radius_scale: float) -> PackedVector2Array:
	var center=_point(track.center)
	var axis=_point(track.radius_axis)
	var cross_axis=_point(track.radius_cross)
	var straight=axis*float(track.get("straight_ratio",1.16))
	var ring=PackedVector2Array()
	for end in [1.0,-1.0]:
		for i in range(49):
			var angle=-PI/2+PI*float(i)/48+(0 if end>0 else PI)
			ring.append((center+straight*end+(axis*cos(angle)+cross_axis*sin(angle))*radius_scale).snapped(Vector2.ONE*2))
	return ring

static func _make_athletics_track(root: Node2D, track: Dictionary) -> void:
	var lanes=clampi(int(track.get("lanes",8)),4,10)
	var lane_fraction=clampf(float(track.get("lane_fraction",0.025)),0.01,0.05)
	var inner_scale=1.0-lanes*lane_fraction
	root.set_meta("track_geometry","tangent_straights_equal_radius_semicircles")
	root.set_meta("lane_count",lanes)
	_polygon(root,"TrackSurface",track_ring(track,1.0),Color("ad594c"))
	var center=_point(track.center)
	var axis=_point(track.radius_axis)
	var cross_axis=_point(track.radius_cross)
	var straight=axis*float(track.get("straight_ratio",1.16))
	# Grass is a rectangular pitch, leaving the two red semicircular end zones.
	var long_axis=straight*1.03
	var short_axis=cross_axis*(inner_scale*0.96)
	for i in range(12):
		var a=-1.0+2.0*i/12
		var b=-1.0+2.0*(i+1)/12
		_polygon(root,"GrassStripe_%02d"%i,PackedVector2Array([
			center+long_axis*a-short_axis,center+long_axis*b-short_axis,
			center+long_axis*b+short_axis,center+long_axis*a+short_axis]),Color("618a4d") if i%2 else Color("789e5a"))
	for lane in range(lanes+1):
		var ring=track_ring(track,1.0-lane*lane_fraction)
		ring.append(ring[0])
		_line(root,"Lane_%02d"%lane,ring,Color("e8d9bc"),1.4)
	var pitch=PackedVector2Array([center-long_axis-short_axis,center+long_axis-short_axis,center+long_axis+short_axis,center-long_axis+short_axis,center-long_axis-short_axis])
	_line(root,"PitchBoundary",pitch,Color("e5e6c6"),2)
	_line(root,"Halfway",PackedVector2Array([center-short_axis,center+short_axis]),Color("e5e6c6"),2)
	var circle=PackedVector2Array()
	for i in range(49):
		var angle=TAU*i/48
		circle.append(center+(axis*cos(angle)+cross_axis*sin(angle))*0.22)
	_line(root,"CenterCircle",circle,Color("e5e6c6"),2)
	for end in [-1.0,1.0]:
		for dimensions in [Vector2(0.30,0.57),Vector2(0.13,0.27)]:
			var goal_line=center+long_axis*end
			var inset=long_axis*end*dimensions.x
			var span=short_axis*dimensions.y
			_line(root,"Penalty_%03d"%root.get_child_count(),PackedVector2Array([goal_line-span,goal_line-inset-span,goal_line-inset+span,goal_line+span]),Color("e5e6c6"),2)
	var start=center+straight*0.83
	_line(root,"FinishLine",PackedVector2Array([start+cross_axis*inner_scale,start+cross_axis]),Color("efe5d1"),2)

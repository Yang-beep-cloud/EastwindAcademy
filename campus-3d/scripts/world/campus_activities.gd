extends RefCounted
## Gameplay at outdoor service points. Building IDs are stable across visits.
## Save only JSON values, never the imported nodes, transforms or questions.
const DATA := "res://data/campus_life/"
var places: Dictionary = {}
var rules: Dictionary
var people: Dictionary
var courses := {"physics":[],"software":[],"math":[]}
var categories := {}
var regions := {}
var relief:Dictionary
var routines:Dictionary
var rooms:Dictionary
var courts:Dictionary={}

func _read(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func setup(directory) -> void:
	rules = _read(DATA+"activities.json")
	people = _read(DATA+"people.json")
	relief = _read(DATA+"relief.json")
	routines = _read(DATA+"routines.json")
	rooms = _read(DATA+"rooms.json")
	var locations:=_read(DATA+"locations.json")
	var course_keys:={"physics":"physics","programming":"software","calculus":"math"}
	for q in _read(DATA+"questions.json").questions:
		if q.reviewed and q.kind=="single" and course_keys.has(q.courseId):
			courses[course_keys[q.courseId]].append(q)
	for category in rules.categories: categories[category.id]=category
	for region in locations:
		var model:=_read("res://data/blender_models/"+str(region)+"_campus.json")
		regions[region]=[]
		var floors:={}
		var parts:={}
		for part in model.parts:
			var key:String=part.get("building_id",part.id)
			floors[key]=maxi(floors.get(key,0),int(part.floors))
			parts[key]=int(parts.get(key,0))+1
		for b in model.buildings:
			var geo:Dictionary=locations[region][b.id]
			var label:String=b.label
			var category:=classify(label,geo)
			if rules.programs.has(b.id):
				category=category.duplicate()
				category.title=rules.programs[b.id][0]
				category.text=rules.programs[b.id][1]
			elif category.id=="sports" and rules.training.has(b.id):
				category=category.duplicate()
				category.title="进馆打篮球" if b.id in rooms.gyms else rules.training[b.id]+"训练"
				if b.id in rooms.gyms: category.text="走到场内白色脚印旁按 F 准备投篮。"
			var host:Dictionary=people.hosts.get(b.id,{})
			var item:={"id":b.id,"label":label,"region":region,"kind":"campus_life","type":"building",
				"category":category,"host":host,"floors":floors[b.id],"parts":parts[b.id],
				"geo":geo,"stop":vec(geo.stop),"normal":vec(geo.normal)}
			places[b.id]=item
			regions[region].append(item)
	for entry in directory.entries:
		if entry.type!="building" or not places.has(entry.id): continue
		var place:Dictionary=places[entry.id]
		entry["person"]=place.host.get("name","")
		entry["activity"]=place.category.title
		entry.search+=" "+str(entry.person)+" "+str(place.host.get("role",""))+" "+str(entry.activity)
		if rooms.classes.has(entry.id): entry.search+=" 教室 自习 "+str(rooms.classes[entry.id][0])
		if entry.id in rooms.gyms: entry.search+=" 室内篮球场 打球 投篮"
	for region in routines:
		for row in routines[region].hoops:
			if int(row.side)!=0: continue
			var entry:Dictionary={"type":"court","kind":"court","region":region,"id":row.id,
				"label":row.label,"stop":vec(row.mark),"search":row.label+" 篮球场 投篮 罚球 打球 "+directory.regions[region].label}
			courts[row.id]=entry
			directory.entries.append(entry)

func nearest_court(place:Dictionary) -> String:
	var distance:=INF
	var goal:=""
	for item in courts.values():
		if item.region!=place.region: continue
		var d:float=place.stop.distance_to(item.stop)
		if d<distance:
			goal=item.id
			distance=d
	return goal

func classify(label: String, geo: Dictionary) -> Dictionary:
	for category:Dictionary in rules.categories:
		for term in category.match:
			if label.contains(term): return category
	if geo.get("residential",false): return categories.dorm
	return categories.observe

func vec(p: Array) -> Vector3:
	return Vector3(p[0],0,p[1])

func journal() -> Dictionary:
	if not Game.state.get("campus_journal") is Dictionary:
		Game.state["campus_journal"]={}
	var book:Dictionary=Game.state.campus_journal
	for key in ["stamps","chats","deliveries","notes","practice","events","meals","returned","records"]:
		if not book.get(key) is Dictionary: book[key]={}
	return book

func save_action(place: Dictionary, detail: String) -> String:
	var book:=journal()
	var first:bool=not book.stamps.has(place.id)
	book.stamps[place.id]=detail
	Game.save()
	return ("新印章　" if first else "已记录　")+detail+"　·　%d / %d"%[book.stamps.size(),places.size()]

func started(id: String) -> Dictionary:
	for task in people.errands:
		if task.from==id and journal().deliveries.get(id,"")!="done": return task
	return {}

func arriving(id: String) -> Dictionary:
	for task in people.errands:
		if task.to==id and journal().deliveries.get(task.from,"")=="carrying": return task
	return {}

func practice(place: Dictionary) -> Dictionary:
	var key:String=place.category.id
	if courses.has(key):
		var bank:Array=courses[key]
		var index:=int(journal().practice.get(place.id,0))
		var q:Dictionary=bank[(int(str(place.id).hash())+index)%bank.size()]
		return {"prompt":q.prompt,"options":q.options,"answer":int(q.answer),"reason":q.explanation,"source":q.sourceNote}
	if key=="observe":
		var high:=int(place.floors)
		var n:=1+int(str(place.id).hash()%3)
		var totals:=[high+1,high+2,high+3]
		totals[n-1]=high
		var options:=[]
		for value in totals: options.append("%d 层"%value)
		return {"prompt":"给这栋楼画一张速写。数数窗户，模型最高的部分有几层？","options":options,"answer":n-1,
			"reason":"%s 的模型由 %d 个体块构成，最高 %d 层。"%[short_label(place),place.parts,high],
			"source":"游戏模型观察 · 楼层和用途以实际建筑为准"}
	var q:Array=rules.quiz[key]
	return {"prompt":place.category.text,"options":q[0],"answer":int(q[1]),"reason":q[2],"source":"校园小卡 · 游戏内练习"}

func short_label(place: Dictionary) -> String:
	return str(place.label).get_slice(" · ",0).get_slice("（",0).strip_edges()

func nearest(region: String, at: Vector3, target: String, cast: Dictionary) -> Dictionary:
	var best:=INF
	var result:Dictionary={}
	for p:Dictionary in regions[region]:
		var distance:=Vector2(at.x-p.stop.x,at.z-p.stop.z).length()
		var npc:Node3D=cast.get(p.id)
		if is_instance_valid(npc): distance=minf(distance,at.distance_to(npc.position)+.15)
		if distance>2.75 or at.y<-.38: continue
		# Never open a conversation from the back of the wall.
		if (at-vec(p.geo.wall)).dot(p.normal)<.08: continue
		if p.id==target: return p
		if distance<best:
			best=distance
			result=p
	return result

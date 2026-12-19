extends Control
## Non-blocking outdoor encounters. The map owns all routes and transport.
signal closed
signal route_requested(id: String)
signal feature_requested(place: Dictionary)

const FIELD_THEME = preload("res://scripts/world/campus_pixel_theme.gd")
var campus
var life
var place:Dictionary={}
var book:Dictionary
var heading:Label
var message:Label
var footer:Label
var choices:GridContainer
var meter:ColorRect
var target:ColorRect
var cursor:ColorRect
var clock:=0.0
var zone:=.55
var streak:=0
var timing:=false
var previous_chats:=0
var last_focus:Button

func _ready() -> void:
	life=campus.life
	book=life.journal()
	theme=FIELD_THEME.create()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var dim:=ColorRect.new()
	dim.color=Color("0c202969" if place.is_empty() else "091b291c")
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(dim)
	var align:=VBoxContainer.new()
	align.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	align.alignment=BoxContainer.ALIGNMENT_END
	align.offset_left=86
	align.offset_right=-86
	align.offset_bottom=-32
	add_child(align)
	var card:=PanelContainer.new()
	align.add_child(card)
	var row:=AppUI.row(20)
	card.add_child(row)
	if not place.is_empty() and not place.host.is_empty():
		_portrait(row)
		previous_chats=int(book.chats.get(place.id,0))
		book.chats[place.id]=previous_chats+1
		Game.save()
	var col:=AppUI.column(9)
	row.add_child(AppUI.expand(col))
	var title:=AppUI.row()
	col.add_child(title)
	heading=AppUI.label("",21,Color("ffda8f"))
	title.add_child(AppUI.expand(heading))
	var close:=AppUI.button("离开   Esc",func(): closed.emit())
	close.name="Leave"
	close.custom_minimum_size.y=33
	title.add_child(close)
	message=AppUI.paragraph("",18,Color("fff7e2"))
	message.custom_minimum_size.y=52
	col.add_child(message)
	meter=ColorRect.new()
	meter.custom_minimum_size.y=22
	meter.color=Color("0b202c")
	col.add_child(meter)
	target=ColorRect.new()
	target.color=Color("e3a443")
	meter.add_child(target)
	cursor=ColorRect.new()
	cursor.color=Color.WHITE
	meter.add_child(cursor)
	choices=GridContainer.new()
	choices.add_theme_constant_override("h_separation",9)
	choices.add_theme_constant_override("v_separation",7)
	col.add_child(choices)
	footer=AppUI.paragraph("",14,Color("9ad8ca"))
	col.add_child(footer)
	if place.is_empty(): _journal()
	else: _home()

func _portrait(row:HBoxContainer) -> void:
	# Reuse the actual dressed rig from the walk scene, including glasses and hat.
	var badge:=AppUI.column(6)
	badge.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	row.add_child(badge)
	var edge:=PanelContainer.new()
	edge.add_theme_stylebox_override("panel",FIELD_THEME.frame(Color("153343"),Color("70b198"),4,4))
	badge.add_child(edge)
	var view:=SubViewport.new()
	view.own_world_3d=true
	view.size=Vector2i(126,136)
	view.render_target_update_mode=SubViewport.UPDATE_ONCE
	var picture:=TextureRect.new()
	picture.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	picture.custom_minimum_size=Vector2(126,136)
	edge.add_child(picture)
	picture.add_child(view)
	picture.texture=view.get_texture()
	var rig:Node3D=campus.neighbors.actors[place.id].model.duplicate()
	view.add_child(rig)
	var camera:=Camera3D.new()
	view.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=1.01
	camera.position=Vector3(-.75,1.57,2.15)
	camera.look_at(Vector3(0,1.34,0))
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("347674")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.88
	camera.environment=env
	var sun:=DirectionalLight3D.new()
	sun.light_energy=.9
	sun.rotation_degrees=Vector3(-39,-32,0)
	view.add_child(sun)
	var role:=AppUI.label(place.host.role,15,AppUI.MINT)
	role.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	badge.add_child(role)

func _show_page(title:String, line:String, hint:String="", cols:int=3) -> void:
	timing=false
	meter.hide()
	for node in choices.get_children():
		choices.remove_child(node)
		node.queue_free()
	choices.columns=cols
	heading.text=title
	message.text=line
	footer.text=hint
	last_focus=null

func _button(id:String,label:String,action:Callable) -> Button:
	var button:=AppUI.button(label,action)
	button.name=id
	button.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size=Vector2(110,39)
	choices.add_child(AppUI.expand(button))
	if last_focus==null:
		last_focus=button
		button.grab_focus()
	return button

func _back() -> void:
	_button("Back","返回",_home)

func _home() -> void:
	var who:String=place.host.get("name",place.category.title)
	var hello:String=place.host.get("hello",place.category.text)
	var task:Dictionary=life.started(place.id)
	var delivery:Dictionary=life.arriving(place.id)
	if not delivery.is_empty(): hello="你带来了「%s」？我正等着呢！"%delivery.item
	elif previous_chats>0:
		hello=place.host.get("returning",place.host.tip)
		if not task.is_empty() and book.deliveries.get(place.id)=="carrying": hello="还记得我们的约定吗？"+str(task.task)
		elif book.events.has("shared/"+place.id): hello="上次那份%s真好吃！今天还想逛哪里？"%book.events["shared/"+place.id]
		elif book.deliveries.get(place.id)=="done": hello="上次多亏了你，东西已经送到了。"+str(place.host.tip)
		elif book.events.has(place.id): hello="还记得你上次选的「%s」吗？大家都在等你来。"%book.events[place.id]
		elif book.records.get(place.id,0)==3: hello="上次连续命中三次的就是你吧！今天再来一组？"
		elif book.meals.has(place.id): hello="上回点的是%s。今天想换个口味吗？"%book.meals[place.id]
		elif place.category.id=="library" and not str(book.get("loan","")).is_empty(): hello="《%s》读到哪一页了？想还书的话，交给我就好。"%book.loan
	var where:=str(campus.region.label)+"   /   "+str(life.short_label(place))
	var stamp:String=book.stamps.get(place.id,"完成这里的活动，收集一枚印章")
	_show_page(who+"    ·    "+where,hello,stamp)
	if not delivery.is_empty(): _button("Deliver","交给对方 · "+delivery.item,_deliver.bind(delivery))
	_button("Activity",place.category.title,_activity)
	if life.rooms.classes.has(place.id):
		_button("Classroom","进教室自习",func(): feature_requested.emit({"kind":"classroom","id":place.id}))
	if place.id in life.rooms.gyms:
		var outdoor:String=life.nearest_court(place)
		if not outdoor.is_empty(): _button("Outdoor","导航到室外篮球场",func(): route_requested.emit(outdoor))
	if not place.host.is_empty():
		_button("Ask","聊聊这里",_chat)
		if not task.is_empty(): _button("Errand","查看委托" if book.deliveries.has(place.id) else "有什么我能帮的？",_errand.bind(task))
		if not str(book.get("box","")).is_empty(): _button("Share","分享 · "+book.box,_share)
	for marker in campus.markers:
		if marker.id!=place.id or marker.kind not in ["course","dialogue","notes","experiment"]: continue
		var title:String={"course":"课后答题","dialogue":"听投篮手的故事","notes":"语音纪要","experiment":"大学物理实验"}[marker.kind]
		if marker.id=="p10620" and not Game.state.get("experiment",{}).get("completed",false): title="大学物理实验"
		_button("Feature",title,func(): feature_requested.emit(marker))
		break

func _chat() -> void:
	_show_page(place.host.name+"    ·    "+place.host.role,place.host.tip,"已交谈 %d 次   /   %s"%[book.chats[place.id],life.short_label(place)])
	_button("Reply",place.host.question,_reply)
	_button("Activity",place.category.title,_activity)
	_back()

func _reply() -> void:
	book.events["chat/"+place.id]=true
	Game.save()
	_show_page(place.host.name,place.host.reply,"已记入集章册的相识记录")
	_button("Activity",place.category.title,_activity)
	_back()

func _share() -> void:
	var meal:String=book.box
	book.box=""
	book.events["shared/"+place.id]=meal
	Game.save()
	_show_page(place.host.name,"谢谢你分给我一份%s。下次在食堂碰到，换我请你！"%meal,"已分享餐盒")
	_back()

func _errand(task:Dictionary) -> void:
	var carrying:bool=book.deliveries.get(place.id)=="carrying"
	_show_page("顺路捎件东西    /    "+task.item,task.task,"可从全图的集章册重新查看路线")
	if carrying: _route_button(task.to,"带我去找")
	else: _button("Accept","好，我帮你带过去",_accept.bind(task))
	_back()

func _accept(task:Dictionary) -> void:
	book.deliveries[task.from]="carrying"
	Game.save()
	_errand(task)

func _deliver(task:Dictionary) -> void:
	if book.deliveries.get(task.from)!="carrying": return
	book.deliveries[task.from]="done"
	_show_page("委托完成    /    "+task.item,task.reply,life.save_action(place,"送达"+task.item))
	_back()

func _route_button(id:String,prefix:String="") -> void:
	var p:Dictionary=life.places[id]
	var name_tag:String=p.host.get("name",life.short_label(p)) if not prefix.is_empty() else life.short_label(p)
	_button("Route_"+id,prefix+name_tag,func(): route_requested.emit(id))

func _journal() -> void:
	var progress:PackedStringArray=[]
	var sent:=0
	var next_task:Dictionary={}
	for region in campus.regions:
		var count:=0
		for p in life.regions[region]:
			if book.stamps.has(p.id): count+=1
		progress.append("%s  %d/%d"%[campus.regions[region].label,count,life.regions[region].size()])
	for task in life.people.errands:
		if book.deliveries.get(task.from)=="done": sent+=1
		elif life.places[task.from].region==campus.region.id: next_task=task
	var pack:PackedStringArray=[]
	if not str(book.get("loan","")).is_empty(): pack.append("借阅《"+book.loan+"》")
	if not str(book.get("box","")).is_empty(): pack.append("餐盒 · "+book.box)
	for task in life.people.errands:
		if book.deliveries.get(task.from)=="carrying": pack.append(task.item)
	_show_page("校园集章册     %d / %d      ·      认识 %d 人      ·      完成委托 %d / %d"%[book.stamps.size(),life.places.size(),book.chats.size(),sent,life.people.errands.size()],
		"     ".join(progress)+"\n随身物品    "+("暂无" if pack.is_empty() else "、".join(pack)),
		"选择一项开始导航。地图上的绿色标记是人物，金色标记是校园事件。")
	for task in life.people.errands:
		if book.deliveries.get(task.from)=="carrying": _route_button(task.to,"送给 ")
	if not next_task.is_empty() and not book.deliveries.has(next_task.from): _route_button(next_task.from,"本区委托 · ")
	for p in life.regions[campus.region.id]:
		if not p.host.is_empty() and not book.chats.has(p.id) and p.id!=next_task.get("from"):
			_route_button(p.id,"去认识 ")
			break
	for p in life.regions[campus.region.id]:
		if not book.stamps.has(p.id):
			_route_button(p.id,"下一枚印章 · ")
			break
	if not book.stamps.is_empty(): _button("History","翻看印章",_history.bind(0))
	if not book.chats.is_empty(): _button("Friends","翻看相识记录",_friends.bind(0))

func _friends(page:int) -> void:
	var ids:Array=book.chats.keys().filter(func(id): return life.people.hosts.has(id))
	_show_page("相识记录    /    第 %d 页"%(page+1),"选一位朋友，查看上次聊过的事。","星号标记分享过餐盒的朋友")
	for i in range(page*6,mini(page*6+6,ids.size())):
		var p:Dictionary=life.places[ids[i]]
		var star:="★  " if book.events.has("shared/"+p.id) else ""
		_button("Person_"+p.id,star+p.host.name+" · "+p.host.role,_memory.bind(p,page))
	if page>0: _button("Previous","上一页",_friends.bind(page-1))
	if ids.size()>(page+1)*6: _button("Next","下一页",_friends.bind(page+1))
	_button("Journal","回到集章册",_journal)

func _memory(p:Dictionary,page:int) -> void:
	var line:String=p.host.hello
	if book.events.has("chat/"+p.id): line=p.host.question+"\n"+p.host.reply
	var hint:="%s   /   %s    ·    交谈 %d 次"%[campus.regions[p.region].label,life.short_label(p),book.chats[p.id]]
	if book.events.has("shared/"+p.id): hint+="    ·    分享了"+str(book.events["shared/"+p.id])
	_show_page(p.host.name+"    ·    "+p.host.role,line,hint)
	_route_button(p.id,"去找 ")
	_button("Friends","返回相识记录",_friends.bind(page))

func _history(page:int) -> void:
	var ids:Array=book.stamps.keys().filter(func(id): return life.places.has(id))
	ids.reverse()
	_show_page("收集的印章    /    第 %d 页"%(page+1),"选择一枚印章，重走那天的路线。","每个地点仅保留最近完成的活动")
	for i in range(page*6,mini(page*6+6,ids.size())):
		var p:Dictionary=life.places[ids[i]]
		_button("Return_"+p.id,life.short_label(p)+" · "+str(book.stamps[p.id]),route_requested.emit.bind(p.id))
	if page>0: _button("Previous","上一页",_history.bind(page-1))
	if ids.size()>(page+1)*6: _button("Next","下一页",_history.bind(page+1))
	_button("Journal","合上印章页",_journal)

func _activity() -> void:
	var key:String=place.category.id
	var text:String=place.category.text
	var id:String=place.id
	_show_page(life.short_label(place)+"    /    "+place.category.title,text,"活动仅在游戏内生效")
	match key:
		"library":
			if not str(book.get("loan","")).is_empty():
				message.text="你已经借了《%s》。归还后就可以借下一本。"%book.loan
				_button("Return","归还这本书",_return_book)
			else:
				var shelf:Array=life.rules.books.get(id,["朝花夕拾","飞鸟集","天工开物"])
				for i in shelf.size(): _button("Book"+str(i),"借《"+shelf[i]+"》",_borrow.bind(shelf[i]))
			if id!="p10662": _button("Notes","打开语音纪要",func(): feature_requested.emit({"kind":"notes"}))
		"food":
			if not str(book.get("box","")).is_empty():
				message.text="你还带着一份%s。吃完才能打包下一份，也可以带给同学。"%book.box
				_button("Eat","在这里吃掉",_eat)
			else:
				var menu:Array=life.rules.menu.get(id,life.rules.menu.default)
				for i in menu.size(): _button("Dish"+str(i),"打包 · "+menu[i],_order.bind(menu[i]))
		"dorm":
			if book.notes.has(id): message.text="上次的留言还在黑板上。\n「%s」"%book.notes[id]
			if not str(book.get("box","")).is_empty(): _button("Eat","开饭 · "+book.box,_eat)
			var notes:=["晚上一起去自习？","晒了被子，记得收！","我去跑步，给我留盏灯。"]
			for i in notes.size(): _button("Note"+str(i),notes[i],_note.bind(notes[i]))
			_button("Write","自己写一句",_write_note)
		"sports","youth":
			if life.rules.training.get(id,"")=="投篮":
				if id in life.rooms.gyms:
					feature_requested.emit({"kind":"gym","id":id})
					return
				var court:String=life.nearest_court(place)
				message.text="沈星指了指球场的方向。\n「故事听完了，去篮下试试吧。到了白色脚印旁按 F，按住空格蓄力，松开出手。」"
				_button("Outdoor","导航到"+str(life.courts[court].label),func(): route_requested.emit(court))
			else:
				streak=0
				_train()
		"stage":
			if book.events.has(id): message.text="上次你选了「%s」，现在可以改选。"%book.events[id]
			var acts:Array=life.rules.programs[id][2] if life.rules.programs.has(id) else ["诗歌朗诵","校园合唱","开场报幕"]
			for i in acts.size(): _button("Act"+str(i),acts[i],_perform.bind(acts[i]))
		"office":
			var offered:={}
			for p in life.regions[place.region]:
				if p.host.is_empty() or p.category.id=="office" or offered.has(p.category.id): continue
				offered[p.category.id]=true
				_button("Guide_"+p.id,life.short_label(p),_directions.bind(p))
				if offered.size()==5: break
		_: _question()
	_back()

func _result(line:String, stamp:String) -> void:
	_show_page(life.short_label(place),line,life.save_action(place,stamp))
	_button("Again","再看看 · "+place.category.title,_activity)
	_back()

func _directions(p:Dictionary) -> void:
	life.save_action(place,"问路去"+life.short_label(p))
	route_requested.emit(p.id)

func _borrow(value:String) -> void:
	book.loan=value
	_result("已借出《%s》。其他校区的图书馆也能还书。"%value,"借阅《"+value+"》")

func _return_book() -> void:
	var value:String=book.loan
	book.loan=""
	book.returned[value]=place.id
	_result("《%s》已上架，谢谢你把它带回来。"%value,"归还《"+value+"》")

func _order(value:String) -> void:
	book.box=value
	book.meals[place.id]=value
	_result("打包好了，趁热吃！还可以带回宿舍，或在聊天时分享给朋友。","打包"+value)

func _eat() -> void:
	var meal:String=book.box
	book.box=""
	_result("吃完了最后一口%s，把空餐盒收好。"%meal,"用餐 · "+meal)

func _note(value:String) -> void:
	value=value.strip_edges()
	if value.is_empty():
		footer.text="先写几个字再贴上去吧。"
		return
	book.notes[place.id]=value
	_result("黑板上留下了你的字迹。\n「%s」"%value,"楼下留言")

func _write_note() -> void:
	_show_page(life.short_label(place)+"    /    小黑板","写完按回车。这一条会替换你上次在这栋楼的留言。","最多 36 字，仅保存在当前游戏存档。",1)
	var entry:=LineEdit.new()
	entry.name="NoteText"
	entry.max_length=36
	entry.placeholder_text="想对室友说什么？"
	entry.text=book.notes.get(place.id,"")
	entry.custom_minimum_size.y=40
	entry.text_submitted.connect(_note)
	choices.add_child(AppUI.expand(entry))
	_button("Post","贴上留言",func(): _note(entry.text))
	_back()
	entry.grab_focus()
	entry.select_all()

func _perform(value:String) -> void:
	book.events[place.id]=value
	_result("「%s」已经写进活动记录。\n下一次来到这里，还可以改选。"%value,place.category.title+" · "+value)

func _question() -> void:
	var q:Dictionary=life.practice(place)
	message.text=q.prompt
	footer.text=q.source
	choices.columns=2 if q.options.size()>3 else 3
	for i in q.options.size():
		_button("Choice"+str(i),str(q.options[i]),_answer.bind(q,i))

func _answer(q:Dictionary,i:int) -> void:
	if i!=q.answer:
		_show_page("再想一想",q.reason,"本次没有盖章，可以重试")
		_button("Retry","再试一次",_activity)
		_back()
		return
	book.practice[place.id]=int(book.practice.get(place.id,0))+1
	_result("答对了！  "+str(q.reason),place.category.title)

func _train() -> void:
	timing=true
	clock=0.0
	zone=.35+.12*(int(place.id.hash())%3)
	meter.show()
	footer.text="在金色区域按空格或点击按钮，连续命中 3 次。个人纪录 %d / 3"%int(book.records.get(place.id,0))
	var action:String=life.rules.training.get(place.id,"击拍")
	_button("Hit",action+"   ·   空格",_strike)

func _process(delta:float) -> void:
	if not timing: return
	clock+=delta*(.52+streak*.1)
	var w:=meter.size.x
	target.position.x=(zone-.12)*w
	target.size=Vector2(.24*w,meter.size.y)
	cursor.position.x=pingpong(clock,1.0)*(w-7)
	cursor.size=Vector2(7,meter.size.y)

func _strike() -> void:
	if not timing: return
	var hit:=absf(pingpong(clock,1.)-zone)<=.12
	streak=streak+1 if hit else 0
	if streak>int(book.records.get(place.id,0)):
		book.records[place.id]=streak
		Game.save()
	if streak>=3:
		_result("三次都命中了！这次节奏掌握得真好。","三连命中")
		return
	message.text="命中！  %d / 3"%streak if hit else "差一点！等白线回到金色区再试试。"
	zone=.7 if zone<.5 else .3
	clock=0.0

func _input(event:InputEvent) -> void:
	if timing and event is InputEventKey and event.physical_keycode==KEY_SPACE:
		if event.pressed and not event.echo: _strike()
		get_viewport().set_input_as_handled()

extends RefCounted
## Same civil time used by the campus daily reset. The timetable is independent
## of the player's profile, frame rate and operating system time zone.
const CONFIG="res://data/campus_life/traffic.json"
const DAY=24*60
var schedule:Array=[]
var fallback:Dictionary
var minute:=-1
var period:Dictionary
var text:=""
var minute_override:=-1
var seconds:=0
var daylight:=1.
var twilight:=0.
var lamps:=0.
var phase:=""

func _init() -> void:
	var rules:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
	fallback=rules.default
	for entry in rules.periods:
		for span in entry.times:
			schedule.append({"start":_at(span[0]),"end":_at(span[1]),"period":entry})
	update()

func _at(hhmm:String) -> int:
	return int(hhmm.get_slice(":",0))*60+int(hhmm.get_slice(":",1))

func period_at(value:int) -> Dictionary:
	var t:=posmod(value,DAY)
	for span in schedule:
		var hit:bool=t>=span.start and t<span.end
		if span.start>span.end: hit=t>=span.start or t<span.end
		if hit: return span.period
	return fallback

func update() -> void:
	var current:=posmod(minute_override*60 if minute_override>=0 else floori(Time.get_unix_time_from_system())+8*3600,DAY*60)
	if seconds==current and minute>=0: return
	seconds=current
	var hour:=seconds/3600.
	# A repeatable, stylised Hefei spring day, with eased dawn and dusk.
	daylight=smoothstep(5.25,7.25,hour)*(1.-smoothstep(17.,19.5,hour))
	twilight=4.*daylight*(1.-daylight)
	lamps=1.-smoothstep(.05,.73,daylight)
	phase="清晨" if hour>=5.25 and hour<7.25 else "白天" if hour>=7.25 and hour<17. else "黄昏" if hour>=17. and hour<19.5 else "夜晚"
	var now:=int(seconds/60)
	if minute==now: return
	minute=now
	period=period_at(now)
	text="%02d:%02d   %s"%[minute/60,minute%60,period.name]

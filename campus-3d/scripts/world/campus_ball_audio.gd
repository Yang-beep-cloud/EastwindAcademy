extends Node
## Short procedural court sounds. Only the active practice session owns voices.
static var clips:Dictionary={}
var voices:Array[AudioStreamPlayer]=[]
var cursor:=0
signal played(clip:AudioStreamWAV,gain:float)

func _ready() -> void:
	for i in 4:
		var player:=AudioStreamPlayer.new()
		add_child(player)
		voices.append(player)
	if clips.is_empty():
		for kind in ["bounce","rim","glass","net"]:
			clips[kind]=_sound(kind)

func play(kind:String,gain:float) -> void:
	var voice:=voices[cursor]
	cursor=(cursor+1)%voices.size()
	voice.stream=clips[kind]
	voice.volume_db=linear_to_db(gain)
	voice.play()
	played.emit(voice.stream,gain)

func _exit_tree() -> void:
	for player in voices:
		player.stop()
		player.stream=null

static func _sound(kind:String) -> AudioStreamWAV:
	var wave:=AudioStreamWAV.new()
	wave.mix_rate=24000
	wave.format=AudioStreamWAV.FORMAT_16_BITS
	var data:=PackedByteArray()
	data.resize(roundi(wave.mix_rate*.36)*2)
	var rng:=RandomNumberGenerator.new()
	rng.seed=127
	var prev:=0.
	var low:=0.
	for i in data.size()/2:
		var t:=float(i)/wave.mix_rate
		var a:=TAU*t
		var sample:=0.
		var noise:=rng.randf_range(-1.,1.)
		low=lerpf(low,noise,.31)
		match kind:
			"net":
				var shape:=smoothstep(0.,.04,t)*(1.-smoothstep(.065,.27,t))
				sample=(low-prev)*shape*(.72+.28*cos(a*32.))
			"rim":
				sample=(.37*sin(a*563.)+.21*sin(a*1334.)+.17*sin(a*825.))*exp(-16.*t)+noise*.22*exp(-80.*t)
			"glass":
				sample=(.5*sin(a*173.)+.25*sin(a*286.)+.21*noise)*exp(-24.*t)
			"bounce":
				sample=(.61*sin(a*(90.+25.*exp(-t*48.)))+.25*sin(a*181.))*exp(-20.*t)+noise*.22*exp(-90.*t)
		prev=low
		data.encode_s16(2*i,roundi(sample*32000.*smoothstep(0.,.001,t)))
	wave.data=data
	return wave

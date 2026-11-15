class_name BakeryFeedback
extends Node

var enabled_sound = true
var enabled_haptics = true
var streams: Dictionary = {}

func _ready() -> void:
	for pair in [["tap",660.0],["coin",1046.5],["bake",783.99],["upgrade",1318.5],["draw",523.25],["rare",1567.98],["error",220.0]]:
		streams[pair[0]] = tone(pair[1],0.2 if pair[0] != "rare" else 0.65)

func tone(frequency: float, length: float) -> AudioStreamWAV:
	var stream = AudioStreamWAV.new()
	stream.mix_rate = 22050
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var bytes = PackedByteArray()
	bytes.resize(int(22050*length)*2)
	for i in range(bytes.size()/2):
		var t = float(i)/22050.0
		var envelope = minf(t*80.0,1.0)*pow(maxf(0.0,1.0-t/length),2.3)
		var sample = (sin(t*frequency*TAU)+sin(t*frequency*2*TAU)*0.18)*envelope*0.14
		bytes.encode_s16(i*2,int(sample*32767))
	stream.data = bytes
	return stream

func play(kind: String = "tap") -> void:
	if enabled_sound and streams.has(kind):
		var player = AudioStreamPlayer.new()
		player.stream = streams[kind]
		player.volume_db = -7
		add_child(player)
		player.finished.connect(player.queue_free)
		player.play()
	if not enabled_haptics: return
	# Godot 4.7's OS_AppleEmbedded routes this through Core Haptics on
	# supported iPhones, with the engine's system-vibration fallback.
	var patterns = {"tap":[12],"coin":[16,35,22],"bake":[20,60,30],"upgrade":[22,45,40],"draw":[15,65,15,65,30],"rare":[12,50,18,55,25,60,65],"error":[35]}
	var pattern: Array = patterns.get(kind,[12])
	for i in range(pattern.size()):
		if i%2 == 0: Input.vibrate_handheld(pattern[i],0.45 if kind == "tap" else 0.75)
		else: await get_tree().create_timer(pattern[i]/1000.0).timeout

func anticipation(duration: float) -> void:
	for i in range(5):
		await get_tree().create_timer(duration/7.0).timeout
		if enabled_sound:
			var player = AudioStreamPlayer.new()
			player.stream = tone(440.0*pow(1.16,i),0.12)
			player.volume_db = -18+i
			add_child(player)
			player.finished.connect(player.queue_free)
			player.play()
		if enabled_haptics: Input.vibrate_handheld(8+i*3,0.2+i*.1)

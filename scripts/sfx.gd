extends Node

var streams: Dictionary = {}
var players: Array[AudioStreamPlayer] = []
var muted: bool = false

func _ready() -> void:
	var names: Array[String] = ["swing", "hit", "zombie_die", "pickup", "door", "build", "turret", "hurt"]
	for nm in names:
		var path: String = "res://assets/audio/sfx_%s.wav" % nm
		if ResourceLoader.exists(path):
			streams[nm] = load(path)
	for i in range(6):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.volume_db = -3.0
		add_child(p)
		players.append(p)

func play(nm: String, pitch_jitter: float = 0.08, vol_db: float = -3.0) -> void:
	if muted or not streams.has(nm):
		return
	var target: AudioStreamPlayer = players[0]
	for p in players:
		if not p.playing:
			target = p
			break
	target.stream = streams[nm]
	target.volume_db = vol_db
	target.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	target.play()

func toggle_mute() -> bool:
	muted = not muted
	return muted

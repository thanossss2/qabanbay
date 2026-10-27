extends Node
## Small synthesized feedback cues; no downloaded or copyrighted recordings.
var enabled := true
var players: Array[AudioStreamPlayer] = []
var sounds: Dictionary = {}

func _ready() -> void:
	for i in range(6):
		var player := AudioStreamPlayer.new()
		player.volume_db = -15
		add_child(player)
		players.append(player)
	for name in ["jump", "spear", "hit", "hurt", "pickup", "charge", "win", "step"]:
		sounds[name] = _make_tone(name)

func play(name: String) -> void:
	if not enabled or not sounds.has(name):
		return
	for player in players:
		if not player.playing:
			player.stream = sounds[name]
			player.play()
			return

func _make_tone(name: String) -> AudioStreamWAV:
	var frequencies := {"jump": 420.0, "spear": 170.0, "hit": 110.0, "hurt": 85.0, "pickup": 880.0, "charge": 65.0, "win": 660.0, "step": 130.0}
	var duration := 0.12 if name != "win" else 0.65
	var rate := 22050
	var data := PackedByteArray()
	data.resize(int(duration * rate) * 2)
	for i in range(data.size() / 2):
		var t := float(i) / rate
		var freq: float = frequencies[name]
		if name == "jump":
			freq *= 1.0 + t * 4
		if name == "win":
			freq *= [1.0, 1.25, 1.5, 2.0][mini(3, int(t * 6))]
		var value := sin(TAU * freq * t) * (1.0 - t / duration) * 0.6
		if name in ["spear", "hit", "step", "charge"]:
			value += sin(t * 12871) * sin(t * 7231) * (1 - t / duration) * 0.3
		data.encode_s16(i * 2, int(clampf(value, -1, 1) * 24000))
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = rate
	sound.data = data
	return sound

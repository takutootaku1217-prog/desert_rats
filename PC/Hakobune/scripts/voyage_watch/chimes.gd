extends RefCounted
## 舟の整備音。1台のプレイヤーで一度だけ鳴らし、読み込みで前の便の音を捨てる。
## 音源は小さな鐘の倍音、圧力弁の空気音、工具の接触音を起動時に自作する。
const RATE := 16000
const GAIN_DB := -13.0
const NOTES := {
	# 開始秒 / 基音Hz / 振幅 / 減衰秒。熱は低く降り、ボルトは三度がたつく。
	"engine": [[0.0, 535.0, 0.40, 0.10], [0.18, 390.0, 0.45, 0.10]],
	"workshop": [[0.0, 786.0, 0.37, 0.048], [0.095, 689.0, 0.32, 0.044], [0.235, 551.0, 0.42, 0.07]],
	"clear": [[0.0, 491.0, 0.29, 0.061], [0.115, 737.0, 0.34, 0.097]],
}
var player: AudioStreamPlayer
var waves := {}


func _init(game) -> void:
	if DisplayServer.get_name() == "headless":
		return
	player = AudioStreamPlayer.new()
	player.name = "VoyageMachineBell"
	player.volume_db = GAIN_DB
	game.add_child(player)
	for key in NOTES:
		waves[key] = render(key)


static func render(key: String) -> AudioStreamWAV:
	var n := int(RATE * 0.54)
	var pcm := PackedByteArray()
	pcm.resize(2 * n)
	var random := RandomNumberGenerator.new()
	random.seed = 473
	var prev := 0.0
	for i in n:
		var t := float(i) / RATE
		var sound := 0.0
		for note in NOTES[key]:
			var dt: float = t - note[0]
			if dt < 0.0:
				continue
			var angle: float = dt * TAU * note[1]
			var tone := sin(angle) + 0.27 * sin(angle * 2.42) + 0.13 * sin(angle * 4.34)
			sound += tone * note[2] * minf(1.0, dt * 640.0) * exp(-dt / note[3])
		if key == "engine":
			var noise := random.randf_range(-1.0, 1.0)
			sound += (noise - prev) * sin(PI * i / n) * 0.07
			prev = noise
		var fade := minf(1.0, (n - i - 1) / 256.0)
		pcm.encode_s16(i * 2, roundi(31000.0 * fade * clampf(sound, -1.0, 1.0)))
	var wave := AudioStreamWAV.new()
	wave.mix_rate = RATE
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.data = pcm
	return wave


func play(key: String) -> void:
	if is_instance_valid(player):
		player.stop()
		player.stream = waves[key]
		player.play()


func stop() -> void:
	if is_instance_valid(player):
		player.stop()

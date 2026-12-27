extends RefCounted
## Sesler: bir kısmı kodla üretilir, kayıtlar "sesler" klasöründen gelir.

const RATE := 22050


static func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


static func noise_burst(seconds: float, decay: float, smooth: float, volume: float) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(seconds * RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var low := 0.0
	for i in out.size():
		var t := float(i) / RATE
		low = lerpf(low, rng.randf_range(-1.0, 1.0), smooth)
		var attack := minf(t / 0.015, 1.0)
		out[i] = low * attack * exp(-t * decay) * volume
	return _wav(out)


static func clack() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(0.3 * RATE))
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in out.size():
		var t := float(i) / RATE
		var v := 0.0
		for start: float in [0.0, 0.14]:
			if t >= start:
				var k := t - start
				v += (sin(TAU * 110.0 * k) + rng.randf_range(-0.5, 0.5)) * exp(-k * 55.0)
		out[i] = v * 0.4
	return _wav(out)


static func bell() -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(int(1.2 * RATE))
	for i in out.size():
		var t := float(i) / RATE
		out[i] = (sin(TAU * 880.0 * t) + 0.5 * sin(TAU * 1320.0 * t)) * exp(-t * 3.5) * 0.3
	return _wav(out)


## Kayıttan gelen ses: sesler/<ad>.ogg
static func file(name: String, loop: bool = false) -> AudioStream:
	var stream: AudioStreamOggVorbis = load("res://sesler/%s.ogg" % name)
	if stream != null and loop:
		stream.loop = true
	return stream


## Ses kanalları: ayarlar ekranındaki düğmeler bunları açıp kısar.
static func buses() -> void:
	for info: Array in [["Tren", "Master"], ["Hava", "Master"], ["Savas", "Master"], ["Lokomotif", "Tren"]]:
		if AudioServer.get_bus_index(info[0]) >= 0:
			continue
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, info[0])
		AudioServer.set_bus_send(i, info[1])
		if info[0] == "Lokomotif":      # kapalı vagonda boğuk duyulsun
			AudioServer.add_bus_effect(i, AudioEffectLowPassFilter.new())


## share: 0 (kapalı) .. 1 (tam)
static func set_volume(bus: String, share: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(i, share < 0.01)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(share * share, 0.0001)))


static func player(parent: Node, stream: AudioStream, db: float = 0.0, bus: String = "Master") -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	p.stream = stream
	p.volume_db = db
	p.max_polyphony = 3
	parent.add_child(p)
	return p

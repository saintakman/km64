class_name DKPlaceholderSounds
extends RefCounted
## Kodla üretilen geçici sesler. Faz 1'de gerçek kayıtlarla değişir.

## Dizel uğultusu.
static func hum() -> AudioStreamWAV:
	var rate := 22050
	var samples := PackedFloat32Array()
	var smooth := 0.0
	var noise := RandomNumberGenerator.new()
	noise.seed = 761
	for i in rate:
		var t := float(i) / rate
		smooth += (noise.randf_range(-1.0, 1.0) - smooth) * 0.04
		# Tam sayı frekanslar bir saniyelik döngüde dikişsiz kapanır
		samples.append(sin(TAU * 46.0 * t) * 0.35 + sin(TAU * 92.0 * t) * 0.16 + sin(TAU * 23.0 * t) * 0.2 + smooth * 1.1)
	var stream := _to_wav(samples, rate)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = rate
	return stream


## Ray ek yeri vuruşu.
static func clack() -> AudioStreamWAV:
	var rate := 22050
	var samples := PackedFloat32Array()
	var noise := RandomNumberGenerator.new()
	noise.seed = 64
	for i in int(rate * 0.35):
		var t := float(i) / rate
		var value := 0.0
		for hit in [0.0, 0.11]:
			if t >= hit:
				var u: float = t - hit
				value += (sin(TAU * 88.0 * u) * 0.8 + noise.randf_range(-1, 1) * 0.35) * exp(-u * 45.0)
		samples.append(value)
	return _to_wav(samples, rate)


## Rüzgâr ve kalabalık uğultusu, dört saniyelik döngü.
static func crowd() -> AudioStreamWAV:
	var rate := 11025
	var length := rate * 4
	var noise := RandomNumberGenerator.new()
	noise.seed = 1977
	var samples := PackedFloat32Array()
	samples.resize(length)
	var wind := 0.0
	for i in length:
		var t := float(i) / rate
		wind += (noise.randf_range(-1.0, 1.0) - wind) * 0.05
		samples[i] = wind * (0.9 + 0.35 * sin(TAU * t / 4.0))
	# Mırıltı: hece hece açılıp kapanan alçak sesler, döngü sınırında susar
	for voice in 9:
		var pitch := noise.randf_range(95.0, 210.0)
		var start := noise.randf_range(0.0, 2.6)
		for syllable in noise.randi_range(3, 7):
			var from := int((start + syllable * 0.19) * rate)
			var tone := pitch * noise.randf_range(0.9, 1.12)
			for k in int(rate * 0.15):
				if from + k >= length:
					break
				var t := float(k) / rate
				samples[from + k] += (sin(TAU * tone * t) + 0.6 * sin(TAU * tone * 3.0 * t) + 0.3 * sin(TAU * tone * 5.0 * t)) * sin(PI * t / 0.15) * 0.055
	var stream := _to_wav(samples, rate)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = length
	return stream


## Gar hoparlörünün üç notalı uyarısı.
static func chime() -> AudioStreamWAV:
	var rate := 22050
	var samples := PackedFloat32Array()
	for i in int(rate * 2.2):
		var t := float(i) / rate
		var value := 0.0
		for note in 3:
			var u := t - note * 0.42
			if u > 0.0:
				var tone: float = [392.0, 330.0, 262.0][note]
				value += (sin(TAU * tone * u) + 0.3 * sin(TAU * tone * 2.0 * u)) * exp(-u * 2.6) * 0.4
		samples.append(roundf(value * 24.0) / 24.0)
	return _to_wav(samples, rate)


## Akan su. flow: süre boyunca akış gücünü verir (0..1), tone: 0 kalın (sifon), 1 ince (musluk, çay).
static func water(seconds: float, tone: float, flow: Callable) -> AudioStreamWAV:
	var rate := 22050
	var samples := PackedFloat32Array()
	var noise := RandomNumberGenerator.new()
	noise.seed = 12
	var smooth := 0.0
	var slow := 0.0
	for i in int(rate * seconds):
		var t := float(i) / rate
		var white := noise.randf_range(-1.0, 1.0)
		smooth += (white - smooth) * lerpf(0.08, 0.4, tone)
		slow += (white - slow) * 0.02
		var bubbles := 0.65 + 0.35 * sin(TAU * (7.0 + 4.0 * tone) * t + sin(TAU * 1.7 * t) * 3.0)
		samples.append((smooth - slow) * bubbles * float(flow.call(t / seconds)) * lerpf(1.6, 0.7, tone))
	return _to_wav(samples, rate)


## Çakmağın kapağı ve taşı.
static func lighter() -> AudioStreamWAV:
	var rate := 22050
	var samples := PackedFloat32Array()
	var noise := RandomNumberGenerator.new()
	noise.seed = 9
	for i in int(rate * 1.8):
		var t := float(i) / rate
		var value := 0.0
		for hit in [0.05, 1.45]:
			if t >= hit:
				var u: float = t - hit
				value += (sin(TAU * 2900.0 * u) * 0.5 + sin(TAU * 4300.0 * u) * 0.3) * exp(-u * 60.0)
		if t > 0.35 and t < 0.47:
			value += noise.randf_range(-0.7, 0.7)
		elif t > 0.47 and t < 1.45:
			value += noise.randf_range(-0.04, 0.04)
		samples.append(value)
	return _to_wav(samples, rate)


## Yudum ya da sigaradan çekilen nefes.
static func breath(seconds: float, strength: float) -> AudioStreamWAV:
	return water(seconds, 1.0, func(x: float) -> float: return strength * sin(PI * x))


static func _to_wav(samples: PackedFloat32Array, rate: int) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i] * 0.7, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = bytes
	return stream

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


## Bardağa dolan çay ya da kahve: dolarken incelen baloncuklar.
static func pour() -> AudioStreamWAV:
	return _liquid(1.5, 110.0, Vector2(330, 620), Vector2(620, 1250), 0.05, func(x: float) -> float: return minf(x * 12.0, minf(1.0, (1.0 - x) * 7.0)))


## Sifon: kalın bir boşalma, sonunda guruldama.
static func flush() -> AudioStreamWAV:
	return _liquid(3.4, 75.0, Vector2(130, 420), Vector2(80, 260), 0.35, func(x: float) -> float: return minf(x * 10.0, pow(1.0 - x, 1.1)))


static func tap() -> AudioStreamWAV:
	return _liquid(1.8, 130.0, Vector2(480, 1300), Vector2(480, 1300), 0.06, func(x: float) -> float: return minf(x * 10.0, minf(1.0, (1.0 - x) * 5.0)) * 0.7)


static func toilet() -> AudioStreamWAV:
	return _liquid(4.5, 90.0, Vector2(300, 760), Vector2(260, 600), 0.03, func(x: float) -> float: return minf(x * 8.0, 1.0 - x) * 0.6)


## Yudum: iki kısa yutkunma.
static func sip() -> AudioStreamWAV:
	var rate := 22050
	var samples := _silence(0.5, rate)
	_drop(samples, rate, 0.02, 420.0, 0.05, 0.35, 0.5)
	_drop(samples, rate, 0.16, 190.0, 0.07, 0.8, 0.9)
	_drop(samples, rate, 0.29, 150.0, 0.08, 0.6, 0.8)
	return _to_wav(samples, rate)


## Sigaradan çekilen nefes: korun çıtırtısı.
static func ember() -> AudioStreamWAV:
	var rate := 22050
	var samples := _silence(0.9, rate)
	var noise := RandomNumberGenerator.new()
	noise.seed = 5
	for i in 26:
		_drop(samples, rate, noise.randf_range(0.05, 0.8), noise.randf_range(1500.0, 3200.0), 0.003, noise.randf_range(0.08, 0.3), 0.0)
	return _to_wav(samples, rate)


## Çakmak: kapak, taşın tırtıklı dönüşü, kapanan kapak.
static func lighter() -> AudioStreamWAV:
	var rate := 22050
	var samples := _silence(1.8, rate)
	for hit in [0.05, 1.45]:
		for tone in [[2350.0, 0.5], [3720.0, 0.3], [5100.0, 0.12]]:
			_drop(samples, rate, hit, tone[0], 0.022, tone[1], 0.0)
		_drop(samples, rate, hit, 420.0, 0.008, 0.4, 0.0)
	for i in 11:
		_drop(samples, rate, 0.36 + i * 0.009, 2600.0 + i * 70.0, 0.0022, 0.45, 0.0)
	_drop(samples, rate, 0.47, 170.0, 0.03, 0.35, -0.3)
	return _to_wav(samples, rate)


## Konsol düğmesi: bakalit tıkırtı.
static func button() -> AudioStreamWAV:
	var rate := 22050
	var samples := _silence(0.16, rate)
	_drop(samples, rate, 0.0, 1150.0, 0.006, 0.6, 0.0)
	_drop(samples, rate, 0.004, 310.0, 0.012, 0.7, -0.2)
	_drop(samples, rate, 0.075, 860.0, 0.005, 0.35, 0.0)
	return _to_wav(samples, rate)


## Kurşun kalem: kâğıda değen kısa, yumuşak vuruşlar.
static func pencil() -> AudioStreamWAV:
	var rate := 22050
	var samples := _silence(0.6, rate)
	var noise := RandomNumberGenerator.new()
	noise.seed = 41
	for stroke in 5:
		for i in 9:
			_drop(samples, rate, stroke * 0.1 + i * 0.007, noise.randf_range(900.0, 1700.0), 0.003, 0.28 * sin(PI * (i + 1) / 10.0), 0.0)
	return _to_wav(samples, rate)


## Yırtılan kâğıt: hızlanan ince tıkırtılar.
static func tear() -> AudioStreamWAV:
	var rate := 22050
	var samples := _silence(0.6, rate)
	var noise := RandomNumberGenerator.new()
	noise.seed = 9
	for i in 90:
		var x := pow(i / 90.0, 0.8)
		_drop(samples, rate, x * 0.5, noise.randf_range(1100.0, 2600.0), 0.004, 0.22 * sin(PI * minf(x + 0.05, 1.0)), 0.0)
	return _to_wav(samples, rate)


## Sıvı sesi: düz gürültü değil, perdesi yükselerek sönen yüzlerce baloncuk. Aralıklar (Hz) süre boyunca pitch_a'dan pitch_b'ye kayar.
## body: baloncukların altındaki boğuk su kütlesi.
static func _liquid(seconds: float, per_second: float, pitch_a: Vector2, pitch_b: Vector2, body: float, flow: Callable) -> AudioStreamWAV:
	var rate := 22050
	var samples := _silence(seconds, rate)
	var noise := RandomNumberGenerator.new()
	noise.seed = 12
	for i in int(per_second * seconds):
		var x := noise.randf()
		var span := pitch_a.lerp(pitch_b, x)
		var pitch := noise.randf_range(span.x, span.y)
		_drop(samples, rate, x * seconds, pitch, 9.0 / pitch, noise.randf_range(0.08, 0.3) * float(flow.call(x)), 0.5)
	var a := 0.0
	var b := 0.0
	var c := 0.0
	for i in samples.size():
		a += (noise.randf_range(-1.0, 1.0) - a) * 0.06
		b += (a - b) * 0.06
		c += (b - c) * 0.06
		samples[i] += c * 9.0 * body * float(flow.call(float(i) / samples.size()))
	return _to_wav(samples, rate)


## Tek baloncuk ya da tıkırtı: sönen sinüs. bend: perdenin sönerken ne kadar yükseldiği.
static func _drop(samples: PackedFloat32Array, rate: int, at: float, pitch: float, decay: float, volume: float, bend: float) -> void:
	var start := int(at * rate)
	var phase := 0.0
	for i in mini(int(decay * 6.0 * rate), samples.size() - start):
		var t := float(i) / rate
		phase += TAU * pitch * (1.0 + bend * t / (decay * 6.0)) / rate
		samples[start + i] += sin(phase) * volume * exp(-t / decay) * minf(t * 900.0, 1.0)


static func _silence(seconds: float, rate: int) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * rate))
	return samples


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

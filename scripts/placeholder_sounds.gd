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


## Trenin kornası: üç borulu, hafif titreyen tok bir akor.
static func horn() -> AudioStreamWAV:
	var rate := 22050
	var samples := PackedFloat32Array()
	var phases := [0.0, 0.0, 0.0]
	for i in int(rate * 2.0):
		var t := float(i) / rate
		var swell := minf(t / 0.09, 1.0) * (1.0 if t < 1.35 else exp(-(t - 1.35) * 7.0))
		var value := 0.0
		for pipe in 3:
			var tone: float = [185.0, 233.1, 277.2][pipe] * (1.0 - 0.04 * exp(-t * 16.0))
			phases[pipe] += tone / rate
			for harmonic in range(1, 7):
				value += sin(TAU * phases[pipe] * harmonic) / pow(harmonic, 1.15)
		samples.append(tanh(value * 0.42) * swell * (0.94 + 0.06 * sin(TAU * 5.5 * t)) * 0.8)
	return _to_wav(samples, rate)


## Uyarı zili: pirinç çanın art arda vuruşları.
static func bell() -> AudioStreamWAV:
	var rate := 22050
	var samples := _silence(1.6, rate)
	for hit in 9:
		for tone in [[1480.0, 0.4], [2960.0, 0.16], [3920.0, 0.08]]:
			_drop(samples, rate, hit * 0.085, tone[0], 0.16, tone[1], 0.0)
	return _to_wav(samples, rate)


## Pervane: alçak, düzgün bir mırıltı.
static func fan() -> AudioStreamWAV:
	return _drone([[88.0, 0.4], [176.0, 0.22], [264.0, 0.1], [12.0, 0.15]], 6.0)


## Kompresör: saniyede dört pat.
static func compressor() -> AudioStreamWAV:
	return _drone([[58.0, 0.5], [116.0, 0.25], [174.0, 0.12]], 4.0)


## Bir saniyelik dikişsiz döngü. Frekanslar tam sayıdır; beat saniyedeki vuruş sayısı.
static func _drone(tones: Array, beat: float) -> AudioStreamWAV:
	var rate := 22050
	var samples := PackedFloat32Array()
	for i in rate:
		var t := float(i) / rate
		var value := 0.0
		for tone in tones:
			value += sin(TAU * tone[0] * t) * tone[1]
		samples.append(value * (0.7 + 0.3 * cos(TAU * beat * t)))
	var stream := _to_wav(samples, rate)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = rate
	return stream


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


## Silah sesi: tok bir patlama ve kabinde sönen kısa yankısı. Hışırtı değil, boğuk bir vuruş ağırlıktadır.
static func gunshot() -> AudioStreamWAV:
	var rate := 22050
	var samples := _silence(1.1, rate)
	var noise := RandomNumberGenerator.new()
	noise.seed = 38
	var smooth := 0.0
	for hit in [[0.0, 1.0], [0.045, 0.35], [0.11, 0.2], [0.21, 0.1], [0.34, 0.05]]:
		var start := int(hit[0] * rate)
		var low: float = 0.55 if hit[1] == 1.0 else 0.14
		smooth = 0.0
		for i in int(rate * 0.5):
			var t := float(i) / rate
			smooth += (noise.randf_range(-1.0, 1.0) - smooth) * low
			var boom := sin(TAU * (52.0 * t + 2.2 * (1.0 - exp(-t * 34.0)))) * exp(-t * 13.0)
			samples[start + i] += (smooth * 1.5 * exp(-t * 42.0) + boom * 1.1) * float(hit[1])
	for i in samples.size():
		samples[i] = tanh(samples[i] * 1.2)
	return _to_wav(samples, rate)


## Tahta çekmece: raydaki kısa sürtünme ve sondaki tak.
static func drawer() -> AudioStreamWAV:
	var rate := 22050
	var samples := _silence(0.5, rate)
	var noise := RandomNumberGenerator.new()
	noise.seed = 14
	for i in 34:
		_drop(samples, rate, i * 0.008, noise.randf_range(240.0, 420.0), 0.006, 0.16, 0.0)
	_drop(samples, rate, 0.29, 165.0, 0.025, 0.8, -0.3)
	_drop(samples, rate, 0.295, 520.0, 0.008, 0.3, 0.0)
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


## Tüplü televizyon açılışı: röle tıkı, trafo uğultusu ve kısık, yumuşatılmış karlanma.
static func tube() -> AudioStreamWAV:
	var rate := 22050
	var samples := PackedFloat32Array()
	var noise := RandomNumberGenerator.new()
	noise.seed = 312
	var soft := 0.0
	var softer := 0.0
	for i in int(rate * 2.8):
		var t := float(i) / rate
		soft += (noise.randf_range(-1.0, 1.0) - soft) * 0.3
		softer += (soft - softer) * 0.3
		var rise := smoothstep(0.15, 0.7, t) * (1.0 - smoothstep(2.3, 2.8, t))
		var click := sin(TAU * 130.0 * t) * exp(-t * 60.0) * 0.9
		samples.append(click + rise * (softer * 0.55 + sin(TAU * 50.0 * t) * 0.2 + sin(TAU * 100.0 * t) * 0.1))
	return _to_wav(samples, rate)


## Tahta kapıya üç tok vuruş, kısa aradan sonra iki tane daha.
static func knock() -> AudioStreamWAV:
	var rate := 22050
	var samples := PackedFloat32Array()
	for i in int(rate * 2.6):
		var t := float(i) / rate
		var value := 0.0
		for hit in [0.4, 0.68, 0.96, 1.75, 2.0]:
			if t >= hit:
				var u: float = t - hit
				value += (sin(TAU * 118.0 * u) + 0.55 * sin(TAU * 243.0 * u) + 0.25 * sin(TAU * 410.0 * u)) * exp(-u * 34.0) * 0.75
		samples.append(value)
	return _to_wav(samples, rate)


## Sıvı sesi: düz gürültü değil, perdesi yükselerek sönen yüzlerce baloncuk. Aralıklar (Hz) süre boyunca pitch_a'dan pitch_b'ye kayar.
## body: baloncukların altındaki boğuk su kütlesi.
## Dükkân kapısının küçük yaylı çanı.
static func shop_bell() -> AudioStreamWAV:
	var rate := 22050
	var samples := PackedFloat32Array()
	for i in int(rate * 1.5):
		var t := float(i) / rate
		var value := 0.0
		for hit in [[0.0, 1.0], [0.13, 0.7], [0.24, 0.45], [0.38, 0.25]]:
			if t >= hit[0]:
				var u: float = t - hit[0]
				value += (sin(TAU * 2093.0 * u) + 0.5 * sin(TAU * 3140.0 * u) * exp(-u * 6.0) + 0.3 * sin(TAU * 5274.0 * u) * exp(-u * 14.0)) * exp(-u * 5.0) * float(hit[1]) * 0.3
		samples.append(value)
	return _to_wav(samples, rate)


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

extends SceneTree
## Synthetisiert die Kampf-/Bewegungs-Sounds (assets/audio/*.wav) – reproduzierbar, ohne externe Dateien.
## Aufruf: godot --headless --path . --script res://tools/build_sfx.gd
## Klang-Bausteine: Rauschen durch Ein-Pol-Filter (Tief-/Hochpass, wandernde Bandmitte), Sinus mit
## Tonhoehen-Abfall, inharmonische Teiltoene fuer Metall. Alles mono, 44,1 kHz, 16 Bit.

const RATE := 44100
const OUT := "res://assets/audio/"

var _seed := 1


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_save("hook_fire", _hook_fire())
	_save("hook_latch", _hook_latch())
	_save("slash", _slash())
	_save("hit", _hit(false))
	_save("hit_heavy", _hit(true))
	_save("land", _land())
	_save("wind_loop", _wind())
	quit()


func _save(name: String, samples: PackedFloat32Array) -> void:
	var peak := 0.0
	for v in samples:
		peak = maxf(peak, absf(v))
	var gain := 0.89 / maxf(peak, 0.0001)
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i] * gain, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	var err := wav.save_to_wav(OUT + name + ".wav")
	print("%s.wav: %s (%.2f s)" % [name, "OK" if err == OK else "Fehler %d" % err, samples.size() / float(RATE)])


func _noise() -> float:
	_seed = (_seed * 1103515245 + 12345) & 0x7fffffff
	return float(_seed) / float(0x7fffffff) * 2.0 - 1.0


## Ein-Pol-Tiefpass-Koeffizient fuer Grenzfrequenz f.
static func _lp(f: float) -> float:
	return 1.0 - exp(-TAU * f / RATE)


static func _env(t: float, attack: float, decay: float) -> float:
	return minf(t / maxf(attack, 0.0001), 1.0) * exp(-maxf(t - attack, 0.0) / decay)


## Haken abfeuern: kurzes helles "Zip" – Rauschband steigt schnell nach oben.
func _hook_fire() -> PackedFloat32Array:
	var n := int(0.2 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lo := 0.0
	var lo2 := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := lerpf(1200.0, 6500.0, minf(t / 0.12, 1.0))
		lo += (_noise() - lo) * _lp(f)
		lo2 += (lo - lo2) * _lp(f * 0.5)
		out[i] = (lo - lo2) * _env(t, 0.004, 0.05) + sin(TAU * 2600.0 * t) * _env(t, 0.0005, 0.006) * 0.4
	return out


## Einrasten: metallisches "Klink" aus inharmonischen Teiltoenen + Anschlag.
func _hook_latch() -> PackedFloat32Array:
	var n := int(0.3 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var hp := 0.0
	for i in n:
		var t := float(i) / RATE
		var ring := sin(TAU * 1870.0 * t) * 0.5 + sin(TAU * 3110.0 * t) * 0.35 + sin(TAU * 4980.0 * t) * 0.2
		var x := _noise()
		hp += (x - hp) * _lp(3000.0)
		out[i] = ring * _env(t, 0.001, 0.07) + (x - hp) * _env(t, 0.0005, 0.008) * 0.8
	return out


## Slash: Luft-Schwung – Rauschband wandert von tief nach hoch, weicher Einsatz.
func _slash() -> PackedFloat32Array:
	var n := int(0.32 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var a := 0.0
	var a2 := 0.0
	var b := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := lerpf(400.0, 2600.0, smoothstep(0.0, 0.18, t))
		a += (_noise() - a) * _lp(f * 1.4)
		a2 += (a - a2) * _lp(f * 1.4)
		b += (a2 - b) * _lp(f * 0.5)
		out[i] = (a2 - b) * _env(t, 0.05, 0.07)
	return out


## Treffer: tiefer Schlag mit Tonhoehen-Abfall + kurzer Knack + Krachen; heavy = tiefer und laenger.
func _hit(heavy: bool) -> PackedFloat32Array:
	var dur := 0.6 if heavy else 0.35
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var lo := 0.0
	var lo2 := 0.0
	var hp := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := (55.0 if heavy else 85.0) + (120.0 if heavy else 160.0) * exp(-t / 0.03)
		phase += TAU * f / RATE
		var thump := sin(phase) * _env(t, 0.002, 0.14 if heavy else 0.08)
		var x := _noise()
		lo += (x - lo) * _lp(1400.0)
		lo2 += (lo - lo2) * _lp(1400.0)
		hp += (x - hp) * _lp(5000.0)
		var crunch := lo2 * 2.0 * _env(t, 0.001, 0.05 if heavy else 0.03)
		var crack := (x - hp) * _env(t, 0.0003, 0.004) * 0.5
		out[i] = thump * 1.1 + crunch + crack
	return out


## Landung: dumpfer, tiefpassgefilterter Aufprall.
func _land() -> PackedFloat32Array:
	var n := int(0.28 * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lo := 0.0
	var lo2 := 0.0
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		lo += (_noise() - lo) * _lp(400.0)
		lo2 += (lo - lo2) * _lp(400.0)
		phase += TAU * (55.0 + 40.0 * exp(-t / 0.04)) / RATE
		out[i] = lo2 * 4.0 * _env(t, 0.003, 0.06) + sin(phase) * _env(t, 0.003, 0.07) * 0.8
	return out


## Fahrtwind-Schleife (2 s): gefiltertes Rauschen mit langsamem Schwanken, Enden ueberblendet.
func _wind() -> PackedFloat32Array:
	var n := 2 * RATE
	var out := PackedFloat32Array()
	out.resize(n)
	var a := 0.0
	var a2 := 0.0
	var a3 := 0.0
	for i in n:
		var t := float(i) / RATE
		var f := 500.0 + 250.0 * sin(TAU * 0.5 * t) + 150.0 * sin(TAU * 1.5 * t + 1.0)
		a += (_noise() - a) * _lp(f)
		a2 += (a - a2) * _lp(f)
		a3 += (a2 - a3) * _lp(f)
		out[i] = a3
	# Nahtlose Schleife: letzte 0,2 s in den Anfang blenden
	var fade := int(0.2 * RATE)
	for i in fade:
		var k := float(i) / fade
		out[i] = out[i] * k + out[n - fade + i] * (1.0 - k)
	out.resize(n - fade)
	return out

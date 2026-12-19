class_name Music
extends Node
## 移植自 style_study/mix_app.js：D 大調五聲、長音鋪底＋鐘琴。全部即時合成，無音檔。

const RATE := 22050
const SCALE := [0, 2, 4, 7, 9]
const BAR := 8.0
## 三個樂章：同一個調、同樣的速度與疏密，只是和弦走向、鋪底音色與鐘琴音域不同。
## 每個樂章 12 小節；最後 4 小節逐步混進下一個樂章的和弦與鐘聲，A→B→C→A 無縫輪轉。
const MOVES := [
	{"chords": [[0, 3, 7], [-1, 2, 6], [-2, 3, 5], [1, 4, 8]], "bell": 10, "tri": 0.04, "sine": 0.025, "air": 0.0, "attack": 3.5},
	{"chords": [[0, 2, 4], [-3, 0, 2], [-1, 1, 4], [-2, 2, 5]], "bell": 5, "tri": 0.022, "sine": 0.04, "air": 0.0, "attack": 4.2},
	{"chords": [[0, 3, 5], [-1, 3, 6], [-2, 1, 5], [-3, 2, 6]], "bell": 15, "tri": 0.034, "sine": 0.02, "air": 0.012, "attack": 3.0},
]
const MOVE_BARS := 12
const BLEND_BARS := 4

var enabled := false
var _pads: Array = []   # [樂章][和弦]
var _bells := {}
var _thread := Thread.new()
var _clock := 0.0
var _bar := 0
var _queue: Array = []   # [秒, 音, 音量]
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 17
	var idx := AudioServer.bus_count
	AudioServer.add_bus()
	AudioServer.set_bus_name(idx, "Genesis")
	var verb := AudioEffectReverb.new()
	verb.room_size = 0.88
	verb.damping = 0.35
	verb.wet = 0.28
	verb.dry = 0.85
	AudioServer.add_bus_effect(idx, verb)
	_thread.start(_render_pads)

func _exit_tree() -> void:
	if _thread.is_started():
		_thread.wait_to_finish()

static func freq(n: int) -> float:
	return 146.83 * pow(2.0, (floorf(n / 5.0) * 12 + SCALE[posmod(n, 5)]) / 12.0)

static func _tone(buf: PackedFloat32Array, f: float, dur: float, vol: float, attack: float, triangle := false) -> void:
	var count := mini(buf.size(), int(dur * RATE))
	var a := int(attack * RATE)
	var decay := pow(0.0001 / vol, 1.0 / maxf(1.0, count - a))
	var env := vol
	var phase := 0.0
	for i in count:
		var e: float
		if i < a:
			e = vol * i / a
		else:
			e = env
			env *= decay
		var w := 1.0 - 4.0 * absf(fposmod(phase + 0.25, 1.0) - 0.5) if triangle else sin(phase * TAU)
		buf[i] += w * e
		phase += f / RATE

static func _stream(buf: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buf.size() * 2)
	for i in buf.size():
		bytes.encode_s16(i * 2, int(clampf(buf[i] * 0.8, -1.0, 1.0) * 32767))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = bytes
	return s

func _render_pads() -> void:
	var out: Array = []
	for m in MOVES:
		var chord_set: Array = []
		for chord in m.chords:
			var buf := PackedFloat32Array()
			buf.resize(11 * RATE)
			for n in chord:
				_tone(buf, freq(n), 11.0, m.tri, m.attack, true)
				_tone(buf, freq(n) * 1.004, 11.0, m.sine, m.attack + 0.5)
				if m.air > 0.0:
					_tone(buf, freq(n) * 2.0, 11.0, m.air, m.attack + 1.0)
			_tone(buf, freq(chord[0] - 5), 11.0, 0.07, 3.0)
			chord_set.append(_stream(buf))
		out.append(chord_set)
		_set_pads.call_deferred(out.duplicate())    # 一個樂章好就先能播

func _set_pads(out: Array) -> void:
	_pads = out

## 這一小節從哪個樂章取材：樂章尾段，依比例混入下一個樂章。
func _move_for(bar: int) -> int:
	var cur := (bar / MOVE_BARS) % MOVES.size()
	var phase := bar % MOVE_BARS
	var into := phase - (MOVE_BARS - BLEND_BARS)
	var pick := cur
	if into >= 0 and _rng.randf() < float(into + 1) / (BLEND_BARS + 1):
		pick = (cur + 1) % MOVES.size()
	return mini(pick, _pads.size() - 1) if _pads.size() > 0 else pick

func _play(stream: AudioStream, gain := 1.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = "Genesis"
	p.volume_db = linear_to_db(gain)
	p.finished.connect(p.queue_free)
	add_child(p)
	p.play()

func bell(n: int, vol: float) -> void:
	if not _bells.has(n):
		var buf := PackedFloat32Array()
		buf.resize(int(2.6 * RATE))
		_tone(buf, freq(n), 2.6, 0.14, 0.006)
		_tone(buf, freq(n) * 4.0, 0.5, 0.0224, 0.004)
		_bells[n] = _stream(buf)
	_play(_bells[n], vol / 0.14)

func play_motif(notes: PackedInt32Array) -> void:
	for i in notes.size():
		_queue.append([_clock + 0.03 + i * 0.17, notes[i], 0.14])

func set_volume(v: float) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Genesis"), linear_to_db(clampf(v, 0.0001, 1.0)))

func set_enabled(on: bool) -> void:
	enabled = on
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Genesis"), not on)

var _next_bar := 0.0
func _process(delta: float) -> void:
	_clock += delta
	if enabled and not _pads.is_empty() and _clock >= _next_bar:
		_next_bar = _clock + BAR
		var m := _move_for(_bar)
		var chords: Array = MOVES[m].chords
		_play(_pads[m][_bar % 4])
		for k in 8:
			if _rng.randf() < 0.34:
				var n: int = MOVES[m].bell + chords[_bar % 4][_rng.randi_range(0, 2)] + (1 if _rng.randf() < 0.3 else 0)
				_queue.append([_clock + k + _rng.randf() * 0.05, n, 0.05 + _rng.randf() * 0.04])
		_bar += 1
	for e in _queue.duplicate():
		if e[0] <= _clock:
			_queue.erase(e)
			if enabled:
				bell(e[1], e[2])

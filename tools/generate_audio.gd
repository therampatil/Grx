extends SceneTree
## Generates 4 procedural 8-bit PCM WAV SFX into res://assets/audio/ (22050 Hz 16-bit mono, < 20 KB total):
##   shutter_click.wav     (~50 ms)  - mechanical ~1200 Hz square click with sharp decay
##   capture_chime.wav     (~130 ms) - pleasant C5 -> G5 two-note chime
##   completion_jingle.wav (~220 ms) - 3-note ascending C5 -> E5 -> G5 square arpeggio
##   lockon_chirp.wav      (~40 ms)  - quiet ~2000 Hz square blip with 5 ms attack/release
##
## Run headlessly with:
##   godot --headless --path . --script res://tools/generate_audio.gd

const SAMPLE_RATE := 22050
const CORRIDOR_JINGLE_SAMPLE_RATE := 11025
const MAX_TOTAL_BYTES := 30720
const AUDIO_DIR := "res://assets/audio"


func _init() -> void:
	var dir_err := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(AUDIO_DIR))
	if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
		push_error("Failed to create assets/audio directory: %s" % error_string(dir_err))
		quit(1)
		return

	var total_bytes := 0
	total_bytes += _write_wav("shutter_click.wav", _synth_shutter_click(), SAMPLE_RATE)
	total_bytes += _write_wav("capture_chime.wav", _synth_capture_chime(), SAMPLE_RATE)
	total_bytes += _write_wav("completion_jingle.wav", _synth_completion_jingle(), SAMPLE_RATE)
	total_bytes += _write_wav("lockon_chirp.wav", _synth_lockon_chirp(), SAMPLE_RATE)
	total_bytes += _write_wav("corridor_complete_jingle.wav", _synth_corridor_complete_jingle(), CORRIDOR_JINGLE_SAMPLE_RATE)

	print("Total audio bytes across 5 WAVs: %d / %d max" % [total_bytes, MAX_TOTAL_BYTES])
	if total_bytes > MAX_TOTAL_BYTES:
		push_error("Audio files exceed 30 KB budget: %d bytes" % total_bytes)
		quit(1)
		return
	quit(0)


func _square(phase_rad: float) -> float:
	return 1.0 if sin(phase_rad) >= 0.0 else -1.0


func _triangle(phase_rad: float) -> float:
	var u := fposmod(phase_rad / TAU, 1.0)
	return 4.0 * absf(u - 0.5) - 1.0


func _synth_shutter_click() -> PackedFloat32Array:
	var dur_s := 0.050
	var count := int(round(dur_s * SAMPLE_RATE))
	var out := PackedFloat32Array()
	out.resize(count)
	var freq := 1200.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var env := exp(-t * 95.0)
		var body := 0.72 * _square(TAU * freq * t) + 0.28 * _square(TAU * 420.0 * t)
		out[i] = clampf(body * env * 0.85, -1.0, 1.0)
	return out


func _synth_capture_chime() -> PackedFloat32Array:
	var dur_s := 0.130
	var count := int(round(dur_s * SAMPLE_RATE))
	var out := PackedFloat32Array()
	out.resize(count)
	var c5 := 523.25
	var g5 := 783.99
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var acc := 0.0
		if t < 0.072:
			var u1 := t / 0.072
			var env1 := minf(t / 0.004, 1.0) * (1.0 - u1 * 0.75)
			var w1 := 0.65 * _triangle(TAU * c5 * t) + 0.35 * sin(TAU * c5 * t)
			acc += w1 * env1 * 0.65
		if t >= 0.052:
			var t2 := t - 0.052
			var u2 := t2 / 0.078
			var env2 := minf(t2 / 0.004, 1.0) * (1.0 - u2)
			var w2 := 0.60 * _triangle(TAU * g5 * t2) + 0.25 * _square(TAU * g5 * t2) + 0.15 * sin(TAU * g5 * t2)
			acc += w2 * env2 * 0.75
		out[i] = clampf(acc, -1.0, 1.0)
	return out


func _synth_completion_jingle() -> PackedFloat32Array:
	var dur_s := 0.220
	var count := int(round(dur_s * SAMPLE_RATE))
	var out := PackedFloat32Array()
	out.resize(count)
	var notes := [
		{"f": 523.25, "t0": 0.000, "t1": 0.072}, # C5
		{"f": 659.25, "t0": 0.068, "t1": 0.142}, # E5
		{"f": 783.99, "t0": 0.138, "t1": 0.220}, # G5
	]
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var acc := 0.0
		for n in notes:
			var t0: float = n["t0"]
			var t1: float = n["t1"]
			if t >= t0 and t < t1:
				var dt := t - t0
				var span := t1 - t0
				var env := minf(dt / 0.005, 1.0) * (1.0 - (dt / span) * 0.85)
				acc += (0.7 * _square(TAU * float(n["f"]) * dt) + 0.3 * _triangle(TAU * float(n["f"]) * dt)) * env * 0.55
		out[i] = clampf(acc, -1.0, 1.0)
	return out


func _synth_lockon_chirp() -> PackedFloat32Array:
	var dur_s := 0.040
	var count := int(round(dur_s * SAMPLE_RATE))
	var out := PackedFloat32Array()
	out.resize(count)
	var freq := 2000.0
	for i in range(count):
		var t := float(i) / float(SAMPLE_RATE)
		var attack := minf(t / 0.005, 1.0)
		var release := minf((dur_s - t) / 0.005, 1.0)
		var env := minf(attack, release)
		out[i] = clampf(_square(TAU * freq * t) * env * 0.60, -1.0, 1.0)
	return out


func _synth_corridor_complete_jingle() -> PackedFloat32Array:
	var dur_s := 0.360
	var sr := CORRIDOR_JINGLE_SAMPLE_RATE
	var count := int(round(dur_s * sr))
	var out := PackedFloat32Array()
	out.resize(count)
	var notes := [
		{"f": 523.25, "t0": 0.000, "span": 0.110}, # C5
		{"f": 659.25, "t0": 0.055, "span": 0.110}, # E5
		{"f": 783.99, "t0": 0.110, "span": 0.115}, # G5
		{"f": 1046.50, "t0": 0.165, "span": 0.125}, # C6
		{"f": 1318.51, "t0": 0.220, "span": 0.140}, # E6
	]
	for i in range(count):
		var t := float(i) / float(sr)
		var acc := 0.0
		for n in notes:
			var t0: float = n["t0"]
			var span: float = n["span"]
			if t >= t0:
				var dt := t - t0
				if dt <= span:
					var attack := minf(dt / 0.006, 1.0)
					var decay := exp(-dt * 12.0)
					acc += _triangle(TAU * float(n["f"]) * dt) * attack * decay * 0.55
		out[i] = clampf(acc, -1.0, 1.0)
	return out


func _write_wav(filename: String, samples: PackedFloat32Array, sr: int = SAMPLE_RATE) -> int:
	var res_path := AUDIO_DIR.path_join(filename)
	var abs_path := ProjectSettings.globalize_path(res_path)
	var data_bytes := samples.size() * 2
	var bytes := PackedByteArray()
	bytes.resize(44 + data_bytes)

	# RIFF header
	_put_ascii(bytes, 0, "RIFF")
	bytes.encode_u32(4, 36 + data_bytes)
	_put_ascii(bytes, 8, "WAVE")
	# fmt chunk
	_put_ascii(bytes, 12, "fmt ")
	bytes.encode_u32(16, 16)         # PCM fmt chunk size
	bytes.encode_u16(20, 1)          # AudioFormat = 1 (PCM)
	bytes.encode_u16(22, 1)          # NumChannels = 1 (mono)
	bytes.encode_u32(24, sr)         # SampleRate
	bytes.encode_u32(28, sr * 2)     # ByteRate = SampleRate * BlockAlign
	bytes.encode_u16(32, 2)          # BlockAlign = 2 bytes
	bytes.encode_u16(34, 16)         # BitsPerSample = 16
	# data chunk
	_put_ascii(bytes, 36, "data")
	bytes.encode_u32(40, data_bytes)

	for i in range(samples.size()):
		var pcm := int(round(clampf(samples[i], -1.0, 1.0) * 32767.0))
		bytes.encode_s16(44 + i * 2, pcm)

	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		push_error("Failed opening %s for write" % abs_path)
		return 0
	f.store_buffer(bytes)
	f.close()
	print("Generated WAV: %s (%d bytes, %d Hz, %.1f ms)" % [res_path, bytes.size(), sr, (float(samples.size()) / sr) * 1000.0])
	return bytes.size()


func _put_ascii(buf: PackedByteArray, offset: int, s: String) -> void:
	for i in range(s.length()):
		buf[offset + i] = s.unicode_at(i)

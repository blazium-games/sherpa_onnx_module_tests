extends AutoworkTest


func _before_each() -> void:
	note_orphan_baseline()


func _after_each() -> void:
	assert_no_new_orphans("No orphan nodes should remain after SherpaOnnx audio utils test")


func test_pcm_to_audio_stream_wav_validation_and_clamping() -> void:
	var so = Engine.get_singleton("SherpaOnnx")

	assert_null(so.pcm_to_audio_stream_wav(PackedFloat32Array(), 16000), "Empty PCM should return null")
	assert_null(so.pcm_to_audio_stream_wav(PackedFloat32Array([0.1, 0.2]), 0), "Zero sample_rate should return null")
	assert_null(so.pcm_to_audio_stream_wav(PackedFloat32Array([0.1, 0.2]), -16000), "Negative sample_rate should return null")

	var pcm := PackedFloat32Array([-2.0, -1.0, -0.5, 0.0, 0.5, 1.0, 2.5])
	var wav: AudioStreamWAV = so.pcm_to_audio_stream_wav(pcm, 24000)
	assert_not_null(wav, "Valid PCM should produce AudioStreamWAV")
	assert_eq(wav.format, AudioStreamWAV.FORMAT_16_BITS, "Format should be 16-bit PCM")
	assert_eq(wav.mix_rate, 24000, "Mix rate should match requested sample_rate")
	assert_false(wav.stereo, "Output WAV should be mono")
	assert_eq(wav.data.size(), pcm.size() * 2, "16-bit mono WAV data should be 2 bytes per sample")

	var decoded: Dictionary = so.audio_stream_wav_to_pcm(wav)
	assert_eq(int(decoded["sample_rate"]), 24000, "Decoded sample_rate should match 24000")
	var out: PackedFloat32Array = decoded["samples"]
	assert_eq(out.size(), pcm.size(), "Decoded sample count should match input")
	assert_almost_eq(out[0], -1.0, 0.001, "Values < -1.0 should clamp to -1.0")
	assert_almost_eq(out[1], -1.0, 0.001, "-1.0 should round-trip")
	assert_almost_eq(out[2], -0.5, 0.001, "-0.5 should round-trip")
	assert_almost_eq(out[3], 0.0, 0.001, "0.0 should round-trip")
	assert_almost_eq(out[4], 0.5, 0.001, "0.5 should round-trip")
	assert_almost_eq(out[5], 1.0, 0.001, "1.0 should round-trip")
	assert_almost_eq(out[6], 1.0, 0.001, "Values > 1.0 should clamp to 1.0")


func test_audio_stream_wav_to_pcm_null_stereo_and_8bit() -> void:
	var so = Engine.get_singleton("SherpaOnnx")

	var null_res: Dictionary = so.audio_stream_wav_to_pcm(null)
	assert_eq(int(null_res["sample_rate"]), 0, "Null stream should yield sample_rate 0")
	assert_eq(PackedFloat32Array(null_res["samples"]).size(), 0, "Null stream should yield empty samples")

	# 16-bit stereo WAV: frame0 = (+16384, -16384) -> 0.0, frame1 = (+16384, +16384) -> +0.5
	var stereo16 := AudioStreamWAV.new()
	stereo16.format = AudioStreamWAV.FORMAT_16_BITS
	stereo16.mix_rate = 16000
	stereo16.stereo = true
	var raw16 := PackedByteArray()
	raw16.resize(8)
	raw16.encode_s16(0, 16384)
	raw16.encode_s16(2, -16384)
	raw16.encode_s16(4, 16384)
	raw16.encode_s16(6, 16384)
	stereo16.data = raw16

	var dec16: Dictionary = so.audio_stream_wav_to_pcm(stereo16)
	assert_eq(int(dec16["sample_rate"]), 16000)
	var s16: PackedFloat32Array = dec16["samples"]
	assert_eq(s16.size(), 2, "2 stereo frames should downmix to 2 mono samples")
	assert_almost_eq(s16[0], 0.0, 0.001, "Opposite L/R channels should average to 0.0")
	assert_almost_eq(s16[1], 0.5, 0.001, "Equal +0.5 L/R channels should average to 0.5")

	# 8-bit mono WAV: [0, 64, -64] -> [0.0, 0.5, -0.5]
	var mono8 := AudioStreamWAV.new()
	mono8.format = AudioStreamWAV.FORMAT_8_BITS
	mono8.mix_rate = 8000
	mono8.stereo = false
	var raw8 := PackedByteArray()
	raw8.resize(3)
	raw8.encode_s8(0, 0)
	raw8.encode_s8(1, 64)
	raw8.encode_s8(2, -64)
	mono8.data = raw8

	var dec8: Dictionary = so.audio_stream_wav_to_pcm(mono8)
	assert_eq(int(dec8["sample_rate"]), 8000)
	var s8: PackedFloat32Array = dec8["samples"]
	assert_eq(s8.size(), 3)
	assert_almost_eq(s8[0], 0.0, 0.01)
	assert_almost_eq(s8[1], 0.5, 0.01)
	assert_almost_eq(s8[2], -0.5, 0.01)


func test_audio_frames_to_mono_pcm() -> void:
	var so = Engine.get_singleton("SherpaOnnx")

	var empty_mono: PackedFloat32Array = so.audio_frames_to_mono_pcm(PackedVector2Array())
	assert_eq(empty_mono.size(), 0, "Empty frames should produce empty PCM")

	var frames := PackedVector2Array([
		Vector2(1.0, -1.0),
		Vector2(0.5, 0.5),
		Vector2(-0.2, -0.6),
	])
	var mono: PackedFloat32Array = so.audio_frames_to_mono_pcm(frames)
	assert_eq(mono.size(), 3)
	assert_almost_eq(mono[0], 0.0, 0.0001)
	assert_almost_eq(mono[1], 0.5, 0.0001)
	assert_almost_eq(mono[2], -0.4, 0.0001)


func test_resample_pcm() -> void:
	var so = Engine.get_singleton("SherpaOnnx")

	assert_eq(so.resample_pcm(PackedFloat32Array(), 16000, 8000).size(), 0, "Empty PCM should return empty")
	assert_eq(so.resample_pcm(PackedFloat32Array([0.1, 0.2]), 0, 16000).size(), 0, "from_rate <= 0 should return empty")
	assert_eq(so.resample_pcm(PackedFloat32Array([0.1, 0.2]), 16000, 0).size(), 0, "to_rate <= 0 should return empty")

	var ramp := PackedFloat32Array([0.0, 0.25, 0.5, 0.75])
	var same: PackedFloat32Array = so.resample_pcm(ramp, 16000, 16000)
	assert_eq(same.size(), ramp.size(), "Same-rate resample should preserve length")
	for i in range(ramp.size()):
		assert_almost_eq(same[i], ramp[i], 0.0001, "Same-rate sample %d should match" % i)

	var down: PackedFloat32Array = so.resample_pcm(ramp, 24000, 12000)
	assert_eq(down.size(), 2, "Halving sample rate should halve length")
	assert_almost_eq(down[0], 0.0, 0.0001)
	assert_almost_eq(down[1], 0.5, 0.0001)

	var up: PackedFloat32Array = so.resample_pcm(PackedFloat32Array([0.0, 1.0]), 8000, 16000)
	assert_eq(up.size(), 4, "Doubling sample rate should double length")
	assert_almost_eq(up[0], 0.0, 0.0001)
	assert_almost_eq(up[1], 0.5, 0.0001, "Linear interpolation midpoint should be 0.5")
	assert_almost_eq(up[2], 1.0, 0.0001)

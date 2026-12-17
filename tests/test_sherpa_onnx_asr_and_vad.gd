extends AutoworkTest

var _asr: SherpaOnnxASR = null


func _before_each() -> void:
	note_orphan_baseline()
	_asr = SherpaOnnxASR.new()
	add_child_autofree(_asr)


func _after_each() -> void:
	if is_instance_valid(_asr):
		_asr.unload_model()
	_asr = null
	free_all()
	assert_no_new_orphans("No orphan nodes should remain after SherpaOnnx ASR/VAD test")


func test_asr_api_methods_and_signals() -> void:
	assert_is(_asr, "Node", "SherpaOnnxASR should inherit Node")

	var expected_methods := [
		"load_offline_whisper",
		"load_offline_transducer",
		"load_offline_sense_voice",
		"transcribe",
		"transcribe_wav",
		"transcribe_async",
		"is_transcribing",
		"cancel_transcription",
		"load_online_transducer",
		"create_stream",
		"accept_waveform",
		"input_finished",
		"is_ready",
		"decode",
		"get_result",
		"is_endpoint",
		"reset_stream",
		"unload_model",
		"is_offline_loaded",
		"is_online_loaded",
		"get_last_error",
	]
	for method_name in expected_methods:
		assert_has_method(_asr, method_name, "SherpaOnnxASR should expose %s" % method_name)

	assert_has_signal(_asr, "transcription_completed", "SherpaOnnxASR should define transcription_completed")
	assert_has_signal(_asr, "transcription_failed", "SherpaOnnxASR should define transcription_failed")


func test_asr_properties_and_clamping() -> void:
	assert_eq(_asr.num_threads, 0, "Default num_threads should be 0")
	assert_eq(_asr.provider, SherpaOnnx.PROVIDER_CPU, "Default provider should be PROVIDER_CPU")
	assert_false(_asr.debug_mode, "Default debug_mode should be false")
	assert_eq(_asr.sample_rate, 16000, "Default sample_rate should be 16000")
	assert_eq(_asr.decoding_method, "greedy_search", "Default decoding_method should be greedy_search")

	_asr.num_threads = -3
	assert_eq(_asr.num_threads, 0, "num_threads should clamp to >= 0")
	_asr.num_threads = 2
	assert_eq(_asr.num_threads, 2)

	_asr.sample_rate = 1000
	assert_eq(_asr.sample_rate, 8000, "sample_rate should clamp to >= 8000")
	_asr.sample_rate = 96000
	assert_eq(_asr.sample_rate, 48000, "sample_rate should clamp to <= 48000")

	_asr.provider = SherpaOnnx.PROVIDER_DIRECTML
	assert_eq(_asr.provider, SherpaOnnx.PROVIDER_DIRECTML)
	_asr.debug_mode = true
	assert_true(_asr.debug_mode)
	_asr.decoding_method = "modified_beam_search"
	assert_eq(_asr.decoding_method, "modified_beam_search")


func test_asr_unloaded_defaults_and_error_paths() -> void:
	assert_false(_asr.is_offline_loaded())
	assert_false(_asr.is_online_loaded())
	assert_false(_asr.is_ready())
	assert_false(_asr.is_endpoint())
	assert_false(_asr.is_transcribing())

	var samples := PackedFloat32Array([0.0, 0.1, -0.1, 0.0])
	var res: Dictionary = _asr.transcribe(samples, 16000)
	assert_eq(String(res.get("text", "x")), "", "transcribe() when unloaded should return empty text")

	var wav_res: Dictionary = _asr.transcribe_wav(null)
	assert_eq(String(wav_res.get("text", "x")), "", "transcribe_wav(null) should return empty text")

	assert_eq(_asr.transcribe_async(samples, 16000), -1, "transcribe_async() when unloaded should return -1")
	assert_eq(_asr.create_stream(), ERR_UNCONFIGURED, "create_stream() when unloaded should return ERR_UNCONFIGURED")

	# Safe streaming no-ops when unloaded
	_asr.accept_waveform(samples, 16000)
	_asr.input_finished()
	_asr.decode()
	assert_eq(String(_asr.get_result().get("text", "x")), "", "get_result() when unloaded should return empty text")
	_asr.reset_stream()
	_asr.cancel_transcription()

	assert_ne(_asr.load_offline_whisper("/no/enc.onnx", "/no/dec.onnx", "/no/tok.txt"), OK)
	assert_ne(_asr.get_last_error(), "")
	assert_ne(_asr.load_offline_transducer("/no/enc.onnx", "/no/dec.onnx", "/no/join.onnx", "/no/tok.txt"), OK)
	assert_ne(_asr.get_last_error(), "")
	assert_ne(_asr.load_offline_sense_voice("/no/model.onnx", "/no/tok.txt"), OK)
	assert_ne(_asr.get_last_error(), "")
	assert_ne(_asr.load_online_transducer("/no/enc.onnx", "/no/dec.onnx", "/no/join.onnx", "/no/tok.txt"), OK)
	assert_ne(_asr.get_last_error(), "")


func test_vad_api_properties_and_error_paths() -> void:
	var vad := SherpaOnnxVAD.new()
	assert_not_null(vad, "SherpaOnnxVAD should instantiate")
	assert_is(vad, "RefCounted", "SherpaOnnxVAD should inherit RefCounted")

	var expected_methods := [
		"load_silero_vad",
		"load_ten_vad",
		"unload_model",
		"is_model_loaded",
		"get_last_error",
		"accept_waveform",
		"is_speech_detected",
		"is_empty",
		"pop_segment",
		"flush",
		"reset",
		"clear",
	]
	for method_name in expected_methods:
		assert_has_method(vad, method_name, "SherpaOnnxVAD should expose %s" % method_name)

	assert_eq(vad.num_threads, 1, "Default VAD num_threads should be 1")
	assert_eq(vad.provider, SherpaOnnx.PROVIDER_CPU, "Default VAD provider should be PROVIDER_CPU")
	assert_false(vad.debug_mode, "Default VAD debug_mode should be false")

	vad.num_threads = 0
	assert_eq(vad.num_threads, 1, "VAD num_threads should clamp to >= 1")
	vad.num_threads = 4
	assert_eq(vad.num_threads, 4)
	vad.provider = SherpaOnnx.PROVIDER_COREML
	assert_eq(vad.provider, SherpaOnnx.PROVIDER_COREML)
	vad.debug_mode = true
	assert_true(vad.debug_mode)

	assert_false(vad.is_model_loaded())
	assert_false(vad.is_speech_detected())
	assert_true(vad.is_empty())
	assert_eq(vad.pop_segment().size(), 0)

	# Safe no-ops when unloaded
	vad.accept_waveform(PackedFloat32Array([0.0, 0.1, -0.1]))
	vad.flush()
	vad.reset()
	vad.clear()

	assert_ne(vad.load_silero_vad("/nonexistent/silero_vad.onnx"), OK)
	assert_ne(vad.get_last_error(), "")
	assert_ne(vad.load_ten_vad("/nonexistent/ten_vad.onnx"), OK)
	assert_ne(vad.get_last_error(), "")

	vad.unload_model()
	assert_false(vad.is_model_loaded())

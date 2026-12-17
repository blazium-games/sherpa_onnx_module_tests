extends AutoworkTest

var _tts: SherpaOnnxTTS = null


func _before_each() -> void:
	note_orphan_baseline()
	_tts = SherpaOnnxTTS.new()
	add_child_autofree(_tts)


func _after_each() -> void:
	if is_instance_valid(_tts):
		_tts.unload_model()
	_tts = null
	free_all()
	assert_no_new_orphans("No orphan nodes should remain after SherpaOnnxTTS test")


func test_tts_api_methods_and_signals() -> void:
	assert_is(_tts, "Node", "SherpaOnnxTTS should inherit Node")

	var expected_methods := [
		"load_kokoro_model",
		"load_vits_model",
		"load_matcha_model",
		"unload_model",
		"is_model_loaded",
		"get_last_error",
		"speak",
		"speak_pcm",
		"speak_async",
		"speak_streaming",
		"is_generating",
		"cancel_generation",
		"get_speaker_count",
		"get_sample_rate",
	]
	for method_name in expected_methods:
		assert_has_method(_tts, method_name, "SherpaOnnxTTS should expose %s" % method_name)

	var expected_signals := [
		"model_loaded",
		"speech_generated",
		"generation_started",
		"generation_completed",
		"generation_failed",
		"generation_cancelled",
		"chunk_ready",
		"stream_completed",
	]
	for sig_name in expected_signals:
		assert_has_signal(_tts, sig_name, "SherpaOnnxTTS should define signal %s" % sig_name)


func test_tts_static_helpers() -> void:
	assert_eq(SherpaOnnxTTS.split_into_chunks("").size(), 0, "Empty text should produce 0 chunks")
	assert_eq(SherpaOnnxTTS.split_into_chunks("   \t\n  ").size(), 0, "Whitespace text should produce 0 chunks")

	var chunks: PackedStringArray = SherpaOnnxTTS.split_into_chunks("Hello world! How are you? Fine.")
	assert_eq(chunks.size(), 3, "Should split on !, ?, . boundaries")
	assert_eq(chunks[0], "Hello world!")
	assert_eq(chunks[1], "How are you?")
	assert_eq(chunks[2], "Fine.")

	var multiline: PackedStringArray = SherpaOnnxTTS.split_into_chunks("Line one\nLine two")
	assert_eq(multiline.size(), 2, "Should split on newline and keep trailing text")
	assert_eq(multiline[0], "Line one")
	assert_eq(multiline[1], "Line two")

	var threads: int = SherpaOnnxTTS.get_optimal_thread_count()
	assert_between(threads, 1, 8, "Optimal thread count should be between 1 and 8")


func test_tts_properties_and_clamping() -> void:
	assert_eq(_tts.speaker_id, 0, "Default speaker_id should be 0")
	assert_almost_eq(_tts.speed, 1.0, 0.0001, "Default speed should be 1.0")
	assert_eq(_tts.num_threads, 0, "Default num_threads should be 0")
	assert_eq(_tts.provider, SherpaOnnx.PROVIDER_CPU, "Default provider should be PROVIDER_CPU")
	assert_false(_tts.debug_mode, "Default debug_mode should be false")
	assert_eq(_tts.max_sentences, 2, "Default max_sentences should be 2")

	_tts.speaker_id = -5
	assert_eq(_tts.speaker_id, 0, "speaker_id should clamp to >= 0")
	_tts.speaker_id = 3
	assert_eq(_tts.speaker_id, 3)

	_tts.speed = 0.01
	assert_almost_eq(_tts.speed, 0.1, 0.0001, "speed should clamp to >= 0.1")
	_tts.speed = 99.0
	assert_almost_eq(_tts.speed, 3.0, 0.0001, "speed should clamp to <= 3.0")

	_tts.num_threads = -4
	assert_eq(_tts.num_threads, 0, "num_threads should clamp to >= 0")
	_tts.num_threads = 4
	assert_eq(_tts.num_threads, 4)

	_tts.provider = SherpaOnnx.PROVIDER_CUDA
	assert_eq(_tts.provider, SherpaOnnx.PROVIDER_CUDA)

	_tts.debug_mode = true
	assert_true(_tts.debug_mode)

	_tts.max_sentences = 0
	assert_eq(_tts.max_sentences, 1, "max_sentences should clamp to >= 1")
	_tts.max_sentences = 50
	assert_eq(_tts.max_sentences, 16, "max_sentences should clamp to <= 16")


func test_tts_unloaded_defaults_and_error_paths() -> void:
	assert_false(_tts.is_model_loaded(), "Fresh TTS should not have a loaded model")
	assert_false(_tts.is_generating(), "Fresh TTS should not be generating")
	assert_eq(_tts.get_speaker_count(), 0, "Unloaded speaker_count should be 0")
	assert_eq(_tts.get_sample_rate(), 0, "Unloaded sample_rate should be 0")
	assert_null(_tts.speak("hello"), "speak() when unloaded should return null")
	assert_eq(_tts.speak_pcm("hello").size(), 0, "speak_pcm() when unloaded should return empty")
	assert_eq(_tts.speak_async("hello"), -1, "speak_async() when unloaded should return -1")
	assert_eq(_tts.speak_streaming("Hello. World."), -1, "speak_streaming() when unloaded should return -1")

	assert_ne(_tts.load_kokoro_model("/nonexistent/m.onnx", "/nonexistent/v.bin", "/nonexistent/t.txt"), OK,
		"load_kokoro_model with missing paths should fail")
	assert_ne(_tts.get_last_error(), "", "Failed load_kokoro_model should set last_error")

	assert_ne(_tts.load_vits_model("/nonexistent/m.onnx", "/nonexistent/t.txt"), OK,
		"load_vits_model with missing paths should fail")
	assert_ne(_tts.get_last_error(), "", "Failed load_vits_model should set last_error")

	assert_ne(_tts.load_matcha_model("/nonexistent/a.onnx", "/nonexistent/v.onnx", "/nonexistent/t.txt"), OK,
		"load_matcha_model with missing paths should fail")
	assert_ne(_tts.get_last_error(), "", "Failed load_matcha_model should set last_error")

	# Safe no-op calls
	_tts.cancel_generation()
	_tts.unload_model()
	assert_false(_tts.is_model_loaded())

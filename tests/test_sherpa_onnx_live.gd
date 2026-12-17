extends AutoworkTest

var _tts: SherpaOnnxTTS = null
var _asr: SherpaOnnxASR = null
var _vad: SherpaOnnxVAD = null


func _before_each() -> void:
	note_orphan_baseline()


func _after_each() -> void:
	if is_instance_valid(_tts):
		_tts.unload_model()
	_tts = null
	if is_instance_valid(_asr):
		_asr.unload_model()
	_asr = null
	if _vad != null:
		_vad.unload_model()
		_vad = null
	free_all()
	assert_no_new_orphans("No orphan nodes should remain after live SherpaOnnx test")


func _ensure_live_library() -> bool:
	var lib := OS.get_environment("SHERPA_ONNX_LIB")
	if lib.is_empty():
		pending("Set SHERPA_ONNX_LIB to run live sherpa-onnx runtime tests")
		return false
	var so = Engine.get_singleton("SherpaOnnx")
	if not so.is_library_loaded():
		var err: int = so.load_library(lib)
		if err != OK:
			fail_test("Failed to load SHERPA_ONNX_LIB '%s': %s" % [lib, so.get_last_error()])
			return false
	return true


func test_live_library_load_and_diagnostics() -> void:
	if not _ensure_live_library():
		return
	var so = Engine.get_singleton("SherpaOnnx")
	assert_true(so.is_library_loaded(), "SherpaOnnx runtime should be loaded")
	assert_ne(so.get_loaded_library_path(), "", "Loaded library path should be non-empty")
	var diag: Dictionary = so.validate_runtime()
	assert_true(bool(diag.get("loaded", false)), "validate_runtime() should report loaded == true")


func test_live_tts_synthesis_and_streaming() -> void:
	if not _ensure_live_library():
		return
	var model_dir := OS.get_environment("SHERPA_TTS_MODEL")
	if model_dir.is_empty():
		pending("Set SHERPA_TTS_MODEL (directory with model.onnx & tokens.txt, plus optional voices.bin) to run live TTS tests")
		return

	_tts = SherpaOnnxTTS.new()
	add_child_autofree(_tts)
	watch_signals(_tts)

	var model_path := model_dir.path_join("model.onnx")
	var tokens_path := model_dir.path_join("tokens.txt")
	var voices_path := model_dir.path_join("voices.bin")
	var data_dir := model_dir.path_join("espeak-ng-data")
	var resolved_data := data_dir if DirAccess.dir_exists_absolute(data_dir) else ""

	var err: int = ERR_UNAVAILABLE
	if FileAccess.file_exists(voices_path):
		err = _tts.load_kokoro_model(model_path, voices_path, tokens_path, resolved_data)
	else:
		err = _tts.load_vits_model(model_path, tokens_path, resolved_data)
	assert_eq(err, OK, "Live TTS model load failed: %s" % _tts.get_last_error())
	assert_true(_tts.is_model_loaded())
	assert_signal_emitted(_tts, "model_loaded")
	assert_gt(_tts.get_sample_rate(), 0, "TTS sample rate should be > 0")

	var wav: AudioStreamWAV = _tts.speak("Hello Blazium.")
	assert_not_null(wav, "speak() should return AudioStreamWAV")
	assert_gt(wav.data.size(), 0, "Synthesized WAV should contain audio bytes")

	var req_id: int = _tts.speak_streaming("First sentence. Second sentence.")
	assert_gt(req_id, 0, "speak_streaming() should return positive request_id")
	var done: bool = await wait_for_signal(_tts.stream_completed, 30.0, "Streaming TTS should complete")
	assert_true(done, "stream_completed signal should be emitted")
	assert_signal_emitted(_tts, "chunk_ready")


func test_live_asr_transcribe() -> void:
	if not _ensure_live_library():
		return
	var model_dir := OS.get_environment("SHERPA_ASR_MODEL")
	if model_dir.is_empty():
		pending("Set SHERPA_ASR_MODEL (directory with model.onnx/encoder.onnx & tokens.txt) to run live ASR tests")
		return

	_asr = SherpaOnnxASR.new()
	add_child_autofree(_asr)

	var tokens_path := model_dir.path_join("tokens.txt")
	var model_path := model_dir.path_join("model.onnx")
	var enc_path := model_dir.path_join("encoder.onnx")
	var dec_path := model_dir.path_join("decoder.onnx")
	var join_path := model_dir.path_join("joiner.onnx")

	var err: int = ERR_UNAVAILABLE
	if FileAccess.file_exists(model_path):
		err = _asr.load_offline_sense_voice(model_path, tokens_path)
	elif FileAccess.file_exists(join_path):
		err = _asr.load_offline_transducer(enc_path, dec_path, join_path, tokens_path)
	else:
		err = _asr.load_offline_whisper(enc_path, dec_path, tokens_path)
	assert_eq(err, OK, "Live ASR model load failed: %s" % _asr.get_last_error())
	assert_true(_asr.is_offline_loaded())

	# Feed 0.5s of silence at 16 kHz to exercise full decode pipeline.
	var silence := PackedFloat32Array()
	silence.resize(8000)
	silence.fill(0.0)
	var result: Dictionary = _asr.transcribe(silence, 16000)
	assert_has(result, "text", "transcribe() should return Dictionary with 'text' key")


func test_live_vad_streaming() -> void:
	if not _ensure_live_library():
		return
	var vad_model := OS.get_environment("SHERPA_VAD_MODEL")
	if vad_model.is_empty():
		pending("Set SHERPA_VAD_MODEL (path to silero_vad.onnx) to run live VAD tests")
		return

	_vad = SherpaOnnxVAD.new()
	var err: int = _vad.load_silero_vad(vad_model)
	assert_eq(err, OK, "Live Silero VAD load failed: %s" % _vad.get_last_error())
	assert_true(_vad.is_model_loaded())

	var window := PackedFloat32Array()
	window.resize(512)
	window.fill(0.0)
	_vad.accept_waveform(window)
	assert_false(_vad.is_speech_detected(), "Pure silence should not trigger speech detection")
	_vad.flush()
	_vad.reset()
	_vad.clear()
	assert_true(_vad.is_empty(), "VAD queue should be empty after clear()")

extends AutoworkTest

var _tmp_dir: String = ""


func _before_each() -> void:
	note_orphan_baseline()
	_tmp_dir = OS.get_user_data_dir().path_join("autowork_sherpa_onnx_singleton_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_tmp_dir)


func _after_each() -> void:
	_remove_dir_recursive(_tmp_dir)
	_tmp_dir = ""
	assert_no_new_orphans("No orphan nodes should remain after SherpaOnnx singleton test")


func _remove_dir_recursive(path: String) -> void:
	if path.is_empty() or not DirAccess.dir_exists_absolute(path):
		return
	var da := DirAccess.open(path)
	if da == null:
		return
	da.list_dir_begin()
	var name := da.get_next()
	while not name.is_empty():
		if name != "." and name != "..":
			var child := path.path_join(name)
			if da.current_is_dir():
				_remove_dir_recursive(child)
			else:
				DirAccess.remove_absolute(child)
		name = da.get_next()
	da.list_dir_end()
	DirAccess.remove_absolute(path)


func _write_file(path: String, content: String) -> bool:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(content)
	f.close()
	return true


func test_classdb_registration_and_singleton() -> void:
	assert_true(ClassDB.class_exists("SherpaOnnx"), "SherpaOnnx should be registered in ClassDB")
	assert_true(ClassDB.class_exists("SherpaOnnxTTS"), "SherpaOnnxTTS should be registered in ClassDB")
	assert_true(ClassDB.class_exists("SherpaOnnxASR"), "SherpaOnnxASR should be registered in ClassDB")
	assert_true(ClassDB.class_exists("SherpaOnnxVAD"), "SherpaOnnxVAD should be registered in ClassDB")
	assert_true(ClassDB.is_parent_class("SherpaOnnxTTS", "Node"), "SherpaOnnxTTS should inherit Node")
	assert_true(ClassDB.is_parent_class("SherpaOnnxASR", "Node"), "SherpaOnnxASR should inherit Node")
	assert_true(ClassDB.is_parent_class("SherpaOnnxVAD", "RefCounted"), "SherpaOnnxVAD should inherit RefCounted")

	if ClassDB.class_exists("SherpaOnnxExportPlugin"):
		assert_true(ClassDB.is_parent_class("SherpaOnnxExportPlugin", "EditorExportPlugin"),
			"SherpaOnnxExportPlugin should inherit EditorExportPlugin")

	assert_true(Engine.has_singleton("SherpaOnnx"), "SherpaOnnx singleton should be registered")
	var singleton = Engine.get_singleton("SherpaOnnx")
	assert_not_null(singleton, "Engine.get_singleton('SherpaOnnx') should return instance")
	assert_is(singleton, "SherpaOnnx", "Singleton should be of class SherpaOnnx")


func test_singleton_api_methods() -> void:
	var singleton = Engine.get_singleton("SherpaOnnx")
	var expected_methods := [
		"load_library",
		"unload_library",
		"is_library_loaded",
		"get_version",
		"get_loaded_library_path",
		"get_last_error",
		"validate_runtime",
		"validate_model_files",
		"pcm_to_audio_stream_wav",
		"audio_stream_wav_to_pcm",
		"audio_frames_to_mono_pcm",
		"resample_pcm",
	]
	for method_name in expected_methods:
		assert_has_method(singleton, method_name, "SherpaOnnx should expose %s" % method_name)


func test_enum_constants() -> void:
	assert_eq(SherpaOnnx.PROVIDER_CPU, 0)
	assert_eq(SherpaOnnx.PROVIDER_CUDA, 1)
	assert_eq(SherpaOnnx.PROVIDER_COREML, 2)
	assert_eq(SherpaOnnx.PROVIDER_DIRECTML, 3)

	assert_eq(SherpaOnnx.MODEL_TTS_KOKORO, 0)
	assert_eq(SherpaOnnx.MODEL_TTS_VITS, 1)
	assert_eq(SherpaOnnx.MODEL_TTS_MATCHA, 2)
	assert_eq(SherpaOnnx.MODEL_TTS_KITTEN, 3)
	assert_eq(SherpaOnnx.MODEL_ASR_OFFLINE_WHISPER, 4)
	assert_eq(SherpaOnnx.MODEL_ASR_OFFLINE_TRANSDUCER, 5)
	assert_eq(SherpaOnnx.MODEL_ASR_OFFLINE_PARAFORMER, 6)
	assert_eq(SherpaOnnx.MODEL_ASR_OFFLINE_SENSE_VOICE, 7)
	assert_eq(SherpaOnnx.MODEL_ASR_OFFLINE_MOONSHINE, 8)
	assert_eq(SherpaOnnx.MODEL_ASR_ONLINE_TRANSDUCER, 9)
	assert_eq(SherpaOnnx.MODEL_ASR_ONLINE_PARAFORMER, 10)
	assert_eq(SherpaOnnx.MODEL_VAD_SILERO, 11)
	assert_eq(SherpaOnnx.MODEL_VAD_TEN, 12)


func test_project_settings_defaults() -> void:
	assert_true(ProjectSettings.has_setting("sherpa_onnx/runtime/bin_dir"))
	assert_true(ProjectSettings.has_setting("sherpa_onnx/runtime/auto_load"))
	assert_true(ProjectSettings.has_setting("sherpa_onnx/runtime/verify_sha256"))
	assert_true(ProjectSettings.has_setting("sherpa_onnx/export/bin_dir"))
	assert_true(ProjectSettings.has_setting("sherpa_onnx/export/require_runtime"))

	assert_eq(ProjectSettings.get_setting("sherpa_onnx/runtime/bin_dir"), "")
	assert_eq(ProjectSettings.get_setting("sherpa_onnx/runtime/auto_load"), true)
	assert_eq(ProjectSettings.get_setting("sherpa_onnx/runtime/verify_sha256"), false)
	assert_eq(ProjectSettings.get_setting("sherpa_onnx/export/bin_dir"), "res://sherpa_onnx/bin")
	assert_eq(ProjectSettings.get_setting("sherpa_onnx/export/require_runtime"), false)


func test_load_library_invalid_paths() -> void:
	var singleton = Engine.get_singleton("SherpaOnnx")
	if singleton.is_library_loaded():
		pending("Native sherpa-onnx runtime is pre-loaded; skipping unloaded error path check")
		return

	assert_eq(singleton.get_loaded_library_path(), "", "Loaded path should be empty when unloaded")

	var missing_path := _tmp_dir.path_join("nonexistent_sherpa.so")
	var err_missing: int = singleton.load_library(missing_path)
	assert_ne(err_missing, OK, "load_library should fail for nonexistent path")
	assert_false(singleton.is_library_loaded(), "Library should remain unloaded")
	assert_ne(singleton.get_last_error(), "", "get_last_error should explain failure")

	var corrupt_path := _tmp_dir.path_join("corrupt_sherpa.dll")
	assert_true(_write_file(corrupt_path, "not a native library"))
	var err_corrupt: int = singleton.load_library(corrupt_path)
	assert_ne(err_corrupt, OK, "load_library should fail for corrupt library file")
	assert_false(singleton.is_library_loaded(), "Library should remain unloaded")
	assert_ne(singleton.get_last_error(), "", "get_last_error should explain corrupt library")


func test_validate_runtime_missing_and_empty_dir() -> void:
	var singleton = Engine.get_singleton("SherpaOnnx")

	var res_missing: Dictionary = singleton.validate_runtime(_tmp_dir.path_join("no_such_dir"))
	assert_false(bool(res_missing.get("ok", true)), "Missing dir should fail validate_runtime")
	assert_has(res_missing, "loaded", "validate_runtime should include loaded flag")
	assert_has(res_missing, "capabilities", "validate_runtime should include capabilities dict")
	var caps: Dictionary = res_missing["capabilities"]
	for key in ["tts", "offline_asr", "online_asr", "vad"]:
		assert_has(caps, key, "capabilities should contain key '%s'" % key)

	var empty_dir := _tmp_dir.path_join("empty_runtime")
	DirAccess.make_dir_recursive_absolute(empty_dir)
	var res_empty: Dictionary = singleton.validate_runtime(empty_dir)
	assert_false(bool(res_empty.get("ok", true)), "Empty dir should fail validate_runtime")
	assert_ge(Array(res_empty.get("missing_files", [])).size(), 2, "Empty dir should list missing primary & companion libs")


func test_validate_model_files_missing_empty_and_valid() -> void:
	var singleton = Engine.get_singleton("SherpaOnnx")

	# Missing keys for Kokoro (requires model, voices, tokens)
	var res_kokoro_missing: Dictionary = singleton.validate_model_files(
		SherpaOnnx.MODEL_TTS_KOKORO,
		{"model": _tmp_dir.path_join("missing.onnx")}
	)
	assert_false(bool(res_kokoro_missing.get("ok", true)), "Missing Kokoro files should fail validation")
	assert_ge(Array(res_kokoro_missing.get("errors", [])).size(), 3, "Should report missing model, voices, tokens")

	# 0-byte file should be rejected
	var empty_file := _tmp_dir.path_join("empty.onnx")
	assert_true(_write_file(empty_file, ""))
	var res_empty_vad: Dictionary = singleton.validate_model_files(
		SherpaOnnx.MODEL_VAD_SILERO,
		{"model": empty_file}
	)
	assert_false(bool(res_empty_vad.get("ok", true)), "0-byte model file should fail validation")

	# Non-empty valid files should pass validation for each model family
	var f_model := _tmp_dir.path_join("model.onnx")
	var f_voices := _tmp_dir.path_join("voices.bin")
	var f_tokens := _tmp_dir.path_join("tokens.txt")
	var f_enc := _tmp_dir.path_join("encoder.onnx")
	var f_dec := _tmp_dir.path_join("decoder.onnx")
	var f_join := _tmp_dir.path_join("joiner.onnx")
	var f_voc := _tmp_dir.path_join("vocoder.onnx")
	for p in [f_model, f_voices, f_tokens, f_enc, f_dec, f_join, f_voc]:
		assert_true(_write_file(p, "dummy_bytes"))

	assert_true(bool(singleton.validate_model_files(SherpaOnnx.MODEL_TTS_KOKORO, {
		"model": f_model, "voices": f_voices, "tokens": f_tokens
	})["ok"]), "Valid Kokoro paths should pass")

	assert_true(bool(singleton.validate_model_files(SherpaOnnx.MODEL_TTS_VITS, {
		"model": f_model, "tokens": f_tokens
	})["ok"]), "Valid VITS paths should pass")

	assert_true(bool(singleton.validate_model_files(SherpaOnnx.MODEL_TTS_MATCHA, {
		"acoustic_model": f_model, "vocoder": f_voc, "tokens": f_tokens
	})["ok"]), "Valid Matcha paths should pass")

	assert_true(bool(singleton.validate_model_files(SherpaOnnx.MODEL_ASR_OFFLINE_WHISPER, {
		"encoder": f_enc, "decoder": f_dec, "tokens": f_tokens
	})["ok"]), "Valid Whisper paths should pass")

	assert_true(bool(singleton.validate_model_files(SherpaOnnx.MODEL_ASR_ONLINE_TRANSDUCER, {
		"encoder": f_enc, "decoder": f_dec, "joiner": f_join, "tokens": f_tokens
	})["ok"]), "Valid Online Transducer paths should pass")

	assert_true(bool(singleton.validate_model_files(SherpaOnnx.MODEL_ASR_OFFLINE_SENSE_VOICE, {
		"model": f_model, "tokens": f_tokens
	})["ok"]), "Valid SenseVoice paths should pass")

	assert_true(bool(singleton.validate_model_files(SherpaOnnx.MODEL_VAD_SILERO, {
		"model": f_model
	})["ok"]), "Valid Silero VAD path should pass")

	assert_true(bool(singleton.validate_model_files(SherpaOnnx.MODEL_VAD_TEN, {
		"model": f_model
	})["ok"]), "Valid Ten VAD path should pass")

	# Missing optional data_dir when specified should fail
	var res_bad_dir: Dictionary = singleton.validate_model_files(SherpaOnnx.MODEL_TTS_VITS, {
		"model": f_model, "tokens": f_tokens, "data_dir": _tmp_dir.path_join("missing_data_dir")
	})
	assert_false(bool(res_bad_dir["ok"]), "Nonexistent data_dir should fail validation")

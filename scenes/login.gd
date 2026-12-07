extends Control

const Api := preload("res://api_client.gd")
const CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
const SAVE_PATH := "user://login_cache.cfg"

var api: Api
var session_key := ""
var uid := 0
var loading: Control
var loading_label: Label
var ui_layers: Array = []
var remember_box: CheckBox
var retry_button: Button
var pending_user := ""
var pending_pass := ""
var login_stage := "startup"

@onready var status: Label = $Status
@onready var user_input: LineEdit = $Username
@onready var pass_input: LineEdit = $Password
@onready var login_button: Button = $LoginButton

func _ready() -> void:
	randomize()
	api = Api.new()
	add_child(api)
	_style()
	_load_saved()
	login_button.pressed.connect(_on_login_pressed)
	_check_version()

func _check_version() -> void:
	login_stage = "checkVersion"
	print("[Login] Memeriksa versi server...")
	login_button.disabled = true
	retry_button.visible = false
	status.text = "Menghubungi server..."
	if not api.call_api("SystemLoginService.checkVersion", ["1"], _on_version_checked, 8.0):
		status.text = "Gagal memulai pemeriksaan versi server."
		retry_button.visible = true

func _style() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/login_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	move_child(bg, 0)

	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.45)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	move_child(shade, 1)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(panel)

	ui_layers = [bg, shade, panel]

	var scene_bg := get_node_or_null("Background")
	if scene_bg != null:
		ui_layers.append(scene_bg)

	var margin := MarginContainer.new()
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 24)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var logo := TextureRect.new()
	logo.texture = load("res://assets/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(0, 90)
	vbox.add_child(logo)

	remember_box = CheckBox.new()
	remember_box.text = "Ingat saya"
	remember_box.add_theme_font_size_override("font_size", 16)

	for node in [user_input, pass_input, remember_box, login_button, status]:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		vbox.add_child(node)

	user_input.placeholder_text = "Username"
	pass_input.placeholder_text = "Password"
	for input in [user_input, pass_input]:
		input.custom_minimum_size = Vector2(0, 44)
		input.add_theme_font_size_override("font_size", 18)

	login_button.custom_minimum_size = Vector2(0, 48)
	login_button.add_theme_font_size_override("font_size", 20)

	status.add_theme_font_size_override("font_size", 14)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(0, 40)

	retry_button = Button.new()
	retry_button.text = "Coba Hubungkan Ulang"
	retry_button.custom_minimum_size = Vector2(0, 40)
	retry_button.visible = false
	retry_button.pressed.connect(_check_version)
	vbox.add_child(retry_button)

	loading = Control.new()
	loading.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading.mouse_filter = Control.MOUSE_FILTER_STOP
	loading.visible = false
	add_child(loading)

	var loading_bg := ColorRect.new()
	loading_bg.color = Color(0.05, 0.05, 0.08, 1.0)
	loading_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	loading.add_child(loading_bg)

	var spinner := Control.new()
	spinner.set_anchors_preset(Control.PRESET_CENTER)
	spinner.offset_left = -32
	spinner.offset_right = 32
	spinner.offset_top = -70
	spinner.offset_bottom = -6
	spinner.pivot_offset = Vector2(32, 32)
	spinner.draw.connect(func():
		spinner.draw_arc(Vector2(32, 32), 26.0, 0.0, PI * 1.5, 48, Color(0.92, 0.84, 0.55), 5.0, true)
	)
	loading.add_child(spinner)

	var spin_tween := spinner.create_tween().set_loops()
	spin_tween.tween_property(spinner, "rotation", TAU, 1.0).from(0.0)

	loading_label = Label.new()
	loading_label.text = "Memuat data akun..."
	loading_label.set_anchors_preset(Control.PRESET_CENTER)
	loading_label.offset_left = -160
	loading_label.offset_right = 160
	loading_label.offset_top = 10
	loading_label.offset_bottom = 40
	loading_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	loading_label.add_theme_font_size_override("font_size", 22)
	loading.add_child(loading_label)

	var pulse_tween := loading_label.create_tween().set_loops()
	pulse_tween.tween_property(loading_label, "modulate:a", 0.35, 0.8)
	pulse_tween.tween_property(loading_label, "modulate:a", 1.0, 0.8)

func _load_saved() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	user_input.text = str(cfg.get_value("login", "username", ""))
	pass_input.text = str(cfg.get_value("login", "password", ""))
	remember_box.button_pressed = bool(cfg.get_value("login", "remember", false))

func _save_login() -> void:
	var cfg := ConfigFile.new()
	var on := remember_box.button_pressed
	cfg.set_value("login", "remember", on)
	if on:
		cfg.set_value("login", "username", pending_user)
		cfg.set_value("login", "password", pending_pass)
	cfg.save(SAVE_PATH)

func _on_login_pressed() -> void:
	if api.is_busy():
		status.text = "Tunggu sebentar, server masih merespons..."
		return
	var username := user_input.text.strip_edges()
	var password := pass_input.text
	if username.is_empty() or password.is_empty():
		status.text = "Isi username dan password dulu"
		return
	pending_user = username
	pending_pass = password
	login_stage = "loginUser"
	print("[Login] Mengirim loginUser untuk username: ", username)
	var key := _random_text(16)
	var iv_seed := _random_text(8)
	var encrypted := encrypt_password(password, key, iv_seed)
	status.text = ""
	loading_label.text = "Masuk ke akun..."
	_show_loading(true)
	if not api.call_api("SystemLoginService.loginUser", [username, encrypted, iv_seed, 0, 0, key, 0, "seed", password.length()], _on_login_done):
		_fail("Server sedang sibuk, coba lagi.")

func _show_loading(on: bool) -> void:
	for n in ui_layers:
		n.visible = not on
	loading.visible = on

func _fail(msg: String) -> void:
	print("[Login][GAGAL] tahap=", login_stage, " | ", msg)
	_show_loading(false)
	status.text = msg

func _on_version_checked(res: Dictionary) -> void:
	if not res.get("ok", false):
		status.text = str(res.get("error", "Server tidak merespons."))
		retry_button.visible = true
		return
	var parsed = res.get("data")
	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("status", 0)) != 1:
		status.text = Api.extract_error(parsed, "Versi client tidak didukung server.")
		retry_button.visible = true
		return
	login_button.disabled = false
	retry_button.visible = false
	status.text = ""

func _on_login_done(res: Dictionary) -> void:
	print("[Login] Respons loginUser: ok=", res.get("ok", false), " http=", res.get("code", 0), " target=", res.get("target", ""))
	if not res.get("ok", false):
		_fail(str(res.get("error", "Login gagal.")))
		return
	var parsed = res.get("data")
	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("status", 0)) != 1 or not parsed.has("sessionkey"):
		_fail(Api.extract_error(parsed, "Login gagal."))
		return
	session_key = str(parsed["sessionkey"])
	uid = int(parsed.get("uid", 0))
	print("[Login] sessionkey dari server: ", parsed["sessionkey"]	)	
	if uid <= 0 or session_key.strip_edges().is_empty():
		login_stage = "loginUser response validation"
		_fail("Server menerima login, tetapi UID atau session key yang dikirim tidak valid. Periksa respons loginUser.")
		return
	loading_label.text = "Memuat daftar karakter..."
	login_stage = "getAllCharacters"
	print("[Login] Memanggil getAllCharacters dengan uid=", uid, " dan sessionkey_length=", session_key.length())
	if not api.call_api("SystemLoginService.getAllCharacters", [uid, session_key], _on_chars_done):
		_fail("Login diterima, tetapi permintaan getAllCharacters tidak berhasil dimulai.")

func _on_chars_done(res: Dictionary) -> void:
	print("[Login] Respons getAllCharacters: ok=", res.get("ok", false), " http=", res.get("code", 0), " target=", res.get("target", ""))
	if not res.get("ok", false):
		var detail := str(res.get("error", "Gagal memuat daftar karakter."))
		print("[Login][GAGAL] getAllCharacters: ", detail, " | response=", res.get("data", null))
		if detail.to_lower().contains("invalid session key") or detail.contains("Sesi berakhir"):
			_fail("Login diterima oleh server, tetapi getAllCharacters menolak session key. Perlu pemeriksaan pembuatan/validasi sesi di backend.")
		else:
			_fail("Gagal memuat daftar karakter: " + detail)
		return
	var parsed = res.get("data")
	if parsed is Dictionary and parsed.has("status") and int(parsed.get("status", 0)) != 1:
		_fail(Api.extract_error(parsed, "Gagal memuat daftar karakter."))
		return
	_save_login()
	Session.uid = uid
	Session.session_key = session_key
	Session.characters = _to_list(parsed)
	Session.selected = {}
	Session.char_data = {}
	Session.char_data_char_id = 0
	Session.character_data_cache = {}
	Session.character_appearance = {}
	Session.character_appearance_char_id = 0
	get_tree().change_scene_to_file("res://scenes/CharacterSelect.tscn")

func _to_list(parsed) -> Array:
	if parsed is Dictionary:
		var list = parsed.get("account_data", [])
		return list if list is Array else []
	if parsed is Array:
		return parsed
	return []

func _random_text(length: int) -> String:
	var out := ""
	for i in length:
		out += CHARS[randi() % CHARS.length()]
	return out

func encrypt_password(password: String, key16: String, iv_seed8: String) -> String:
	var iv := _pkcs7_pad(iv_seed8.to_utf8_buffer(), 16)
	var key := key16.to_utf8_buffer()
	var plain := _pkcs7_pad(password.to_utf8_buffer(), 16)
	var aes := AESContext.new()
	aes.start(AESContext.MODE_CBC_ENCRYPT, key, iv)
	var cipher := aes.update(plain)
	aes.finish()
	return Marshalls.raw_to_base64(cipher)

func _pkcs7_pad(data: PackedByteArray, block: int) -> PackedByteArray:
	var pad := block - (data.size() % block)
	var out := data.duplicate()
	for i in pad:
		out.append(pad)
	return out

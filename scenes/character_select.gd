extends Control

const Api := preload("res://api_client.gd")
const CharacterRendererScene := preload("res://CharacterRenderer.tscn")

var api: Api
var status: Label
var chars: Array = []
var selected := 0
var detail_name: Label
var detail_stats: Dictionary = {}
var talent_row: HBoxContainer
var preview_canvas: Control
var character_renderer: Node2D
var outfit_selector: OptionButton
var tiles: Array = []
var loading: Control
var confirm: ConfirmationDialog
var _active_detail_char_id := 0
var _pending_detail_char_id := 0
var _play_when_detail_ready := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	chars = Session.characters
	var viewport_size := get_viewport_rect().size
	var compact_layout := viewport_size.x < 1180.0
	var horizontal_margin := 16 if viewport_size.x < 900.0 else (22 if compact_layout else 30)
	var vertical_margin := 14 if viewport_size.y < 760.0 else 24

	api = Api.new()
	add_child(api)

	var bg := TextureRect.new()
	bg.texture = load("res://assets/login_bg.png")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", horizontal_margin)
	margin.add_theme_constant_override("margin_right", horizontal_margin)
	margin.add_theme_constant_override("margin_top", vertical_margin)
	margin.add_theme_constant_override("margin_bottom", vertical_margin)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10 if compact_layout else 16)
	margin.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.custom_minimum_size = Vector2(220, 58) if compact_layout else Vector2(260, 70)
	header.add_child(logo)
	var spacer_top := Control.new()
	spacer_top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer_top)
	var ver := Label.new()
	ver.text = "Versi 0.1.0"
	header.add_child(ver)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12 if compact_layout else 20)
	root.add_child(body)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 14)
	body.add_child(left)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	left.add_child(grid)
	_build_tiles(grid)
	left.add_child(_build_detail())

	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(300, 0) if compact_layout else Vector2(360, 0)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	right.add_child(_build_preview())

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root.add_child(footer)

	var del := Button.new()
	del.text = "Delete"
	del.custom_minimum_size = Vector2(120, 44) if compact_layout else Vector2(145, 50)
	del.pressed.connect(_on_delete)
	footer.add_child(del)

	var out := Button.new()
	out.text = "Logout"
	out.custom_minimum_size = Vector2(120, 44) if compact_layout else Vector2(145, 50)
	out.pressed.connect(_on_logout)
	footer.add_child(out)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)

	status = Label.new()
	status.size_flags_horizontal = Control.SIZE_SHRINK_END
	status.custom_minimum_size.x = 90 if compact_layout else 140
	status.clip_text = true
	footer.add_child(status)

	var play := Button.new()
	play.text = "PLAY"
	play.custom_minimum_size = Vector2(170, 44) if compact_layout else Vector2(200, 50)
	play.pressed.connect(_on_play)
	footer.add_child(play)

	_color_button(del, Color(0.6, 0.12, 0.12), Color(0.95, 0.4, 0.4))
	_color_button(out, Color(0.2, 0.25, 0.35), Color(0.5, 0.6, 0.8))
	_color_button(play, Color(0.1, 0.55, 0.7), Color(0.4, 0.9, 1.0))
	play.add_theme_font_size_override("font_size", 24)

	_hover(del)
	_hover(out)
	_hover(play)
	
	confirm = ConfirmationDialog.new()
	confirm.title = "Hapus Karakter"
	confirm.confirmed.connect(_do_delete)
	add_child(confirm)
	
	loading = _build_loading()
	add_child(loading)

	if not chars.is_empty():
		_select(0)

func _build_loading() -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.05, 0.08, 1.0)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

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
	root.add_child(spinner)
	var spin_tween := spinner.create_tween().set_loops()
	spin_tween.tween_property(spinner, "rotation", TAU, 1.0).from(0.0)

	var label := Label.new()
	label.text = "Memuat data karakter..."
	label.set_anchors_preset(Control.PRESET_CENTER)
	label.offset_left = -200
	label.offset_right = 200
	label.offset_top = 10
	label.offset_bottom = 40
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 22)
	root.add_child(label)
	var pulse_tween := label.create_tween().set_loops()
	pulse_tween.tween_property(label, "modulate:a", 0.35, 0.8)
	pulse_tween.tween_property(label, "modulate:a", 1.0, 0.8)

	return root

func _build_tiles(grid: GridContainer) -> void:
	var tile_height := clampf(get_viewport_rect().size.y * 0.12, 76.0, 96.0)
	for i in range(6):
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, tile_height)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if i < chars.size():
			var c: Dictionary = chars[i]
			b.text = "%s\nLv %d  |  ID %s" % [
				_s(c.get("character_name")),
				int(c.get("character_level", 0)),
				str(int(c.get("char_id", 0)))
			]
			b.pressed.connect(_select.bind(i))
		elif i == chars.size():
			b.text = "+ Karakter Baru"
			b.pressed.connect(_on_new)
		else:
			b.text = "Slot kosong"
			b.disabled = true
		grid.add_child(b)
		tiles.append(b)
		if not b.disabled:
			_hover(b)

func _build_detail() -> PanelContainer:
	var panel := PanelContainer.new()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)

	var icons := {"GOLD": "res://assets/icons/gold.png"}
	for key in ["GOLD", "TP", "SS"]:
		var box := PanelContainer.new()
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(box)
		var col := VBoxContainer.new()
		box.add_child(col)

		var k := Label.new()
		k.text = key
		k.add_theme_font_size_override("font_size", 12)
		col.add_child(k)

		var val_row := HBoxContainer.new()
		val_row.add_theme_constant_override("separation", 6)
		col.add_child(val_row)

		if icons.has(key):
			var icon := TextureRect.new()
			icon.texture = load(icons[key])
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.custom_minimum_size = Vector2(20, 20)
			val_row.add_child(icon)

		var val := Label.new()
		val.add_theme_font_size_override("font_size", 20)
		val_row.add_child(val)
		detail_stats[key] = val
	return panel

func _build_preview() -> VBoxContainer:
	var v := VBoxContainer.new()
	var viewport_size := get_viewport_rect().size
	var compact_layout := viewport_size.x < 1180.0 or viewport_size.y < 760.0
	v.add_theme_constant_override("separation", 8 if compact_layout else 12)

	detail_name = Label.new()
	detail_name.add_theme_font_size_override("font_size", 24)
	detail_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(detail_name)

	var t := Label.new()
	t.text = "KARAKTER"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)

	# Preview menggunakan rig karakter yang sama dengan CharacterRenderer.tscn.
	preview_canvas = Control.new()
	preview_canvas.custom_minimum_size = Vector2(0, clampf(viewport_size.y * 0.30, 170.0, 250.0))
	preview_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_canvas.clip_contents = true
	preview_canvas.resized.connect(_center_character_preview)
	v.add_child(preview_canvas)

	character_renderer = CharacterRendererScene.instantiate() as Node2D
	preview_canvas.add_child(character_renderer)
	call_deferred("_center_character_preview")

	outfit_selector = OptionButton.new()
	outfit_selector.add_item("Set 001", 0)
	outfit_selector.add_item("Set 6000", 1)
	outfit_selector.item_selected.connect(_on_preview_outfit_selected)
	outfit_selector.select(0)
	v.add_child(outfit_selector)

	var tt := Label.new()
	tt.text = "TALENT"
	tt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tt)

	talent_row = HBoxContainer.new()
	talent_row.add_theme_constant_override("separation", 8)
	v.add_child(talent_row)
	return v

func _center_character_preview() -> void:
	if not is_instance_valid(character_renderer) or not is_instance_valid(preview_canvas):
		return
	if preview_canvas.size.x <= 1.0 or preview_canvas.size.y <= 1.0:
		return

	var bounds: Rect2 = character_renderer.call("get_character_bounds")
	if bounds.size.x <= 0.0 or bounds.size.y <= 0.0:
		character_renderer.scale = Vector2.ONE
		character_renderer.position = preview_canvas.size * 0.5
		return

	var available_size := preview_canvas.size - Vector2(28.0, 28.0)
	var fit_x := available_size.x / bounds.size.x
	var fit_y := available_size.y / bounds.size.y
	var fit_scale := minf(minf(fit_x, fit_y), 1.0)
	fit_scale = maxf(fit_scale, 0.05)
	character_renderer.scale = Vector2.ONE * fit_scale
	var bounds_center := bounds.position + bounds.size * 0.5
	character_renderer.position = preview_canvas.size * 0.5 - bounds_center * fit_scale

func _on_preview_outfit_selected(index: int) -> void:
	if character_renderer == null:
		return
	if index < 0 or index >= outfit_selector.item_count:
		return
	var outfit_id := "set_001" if index == 0 else "set_6000"
	var changed := bool(character_renderer.call("change_outfit", outfit_id))
	if changed:
		call_deferred("_center_character_preview")

func _select(i: int) -> void:
	if i < 0 or i >= chars.size():
		return
	_pending_detail_char_id = 0
	selected = i
	for idx in tiles.size():
		var t: Button = tiles[idx]
		if idx == i and not t.disabled:
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color(0.25, 0.2, 0.08, 0.9)
			sb.border_color = Color(0.95, 0.8, 0.35)
			sb.set_border_width_all(3)
			sb.set_corner_radius_all(10)
			t.add_theme_stylebox_override("normal", sb)
		else:
			t.remove_theme_stylebox_override("normal")

	var c: Dictionary = chars[i]
	Session.selected = c
	_play_when_detail_ready = false
	_update_character_summary(c)

	var char_id := int(c.get("char_id", 0))
	if Session.char_data_char_id != char_id:
		Session.char_data = {}
		Session.char_data_char_id = 0
		Session.character_appearance = {}
		Session.character_appearance_char_id = 0
	var cache_key := str(char_id)
	if Session.character_data_cache.has(cache_key):
		var cached: Variant = Session.character_data_cache[cache_key]
		if cached is Dictionary:
			Session.char_data = cached
			Session.char_data_char_id = char_id
			Session.character_appearance = _extract_server_appearance(cached)
			Session.character_appearance_char_id = char_id
			_apply_character_details(c)
	else:
		_request_character_details(char_id)

	call_deferred("_center_character_preview")

func _update_character_summary(character: Dictionary) -> void:
	detail_name.text = "%s  Lv %d" % [
		_s(character.get("character_name")),
		int(character.get("character_level", 0))
	]
	detail_stats["GOLD"].text = _fmt(character.get("character_gold"))
	detail_stats["TP"].text = _fmt(character.get("character_tp"))
	detail_stats["SS"].text = _fmt(character.get("character_ss"))
	for child in talent_row.get_children():
		child.queue_free()
	for key in ["character_talent_1", "character_talent_2", "character_talent_3"]:
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var lbl := Label.new()
		lbl.text = _s(character.get(key))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.add_child(lbl)
		talent_row.add_child(chip)

func _character_data_value(key: String, fallback: Variant = null) -> Variant:
	var cd: Variant = Session.char_data.get("character_data", {})
	if cd is Dictionary and cd.has(key) and cd[key] != null:
		return cd[key]
	if Session.char_data.has(key) and Session.char_data[key] != null:
		return Session.char_data[key]
	return fallback

func _apply_character_details(character: Dictionary) -> void:
	# Ikuti struktur response yang memang dipakai project: character_data,
	# character_inventory, dan character_sets. Data mentah tetap dipertahankan.
	detail_stats["GOLD"].text = _fmt(_character_data_value("character_gold", character.get("character_gold", 0)))
	detail_stats["TP"].text = _fmt(_character_data_value("character_tp", character.get("character_tp", 0)))
	detail_stats["SS"].text = _fmt(_character_data_value("character_ss", character.get("character_ss", 0)))
	for index in range(1, 4):
		var key := "character_talent_%d" % index
		var value = _character_data_value(key, character.get(key, ""))
		var chip: Control = talent_row.get_child(index - 1) if talent_row.get_child_count() >= index else null
		if chip != null and chip.get_child_count() > 0 and chip.get_child(0) is Label:
			(chip.get_child(0) as Label).text = _s(value)
	status.text = "Data karakter tersinkron dari server."

func _extract_server_appearance(details: Dictionary) -> Dictionary:
	# Field names are confirmed by the original Ninja Sage SWF OutfitManager calls.
	# Flat Character fields take priority; profile-style `sets` fields are fallback.
	var flat_data: Dictionary = {}
	var raw_character_data: Variant = details.get("character_data", {})
	if raw_character_data is Dictionary:
		flat_data = raw_character_data
	var appearance_sources: Array[Dictionary] = [flat_data, details]
	var sets_data: Variant = details.get("sets", {})
	if sets_data is Dictionary:
		appearance_sources.append(sets_data)
	var character_sets_data: Variant = details.get("character_sets", {})
	if character_sets_data is Dictionary:
		appearance_sources.append(character_sets_data)

	var aliases := {
		"weapon_id": ["character_weapon", "weapon"],
		"back_item_id": ["character_back_item", "back_item"],
		"clothing_id": ["character_set", "clothing"],
		"hair_id": ["character_hair", "hairstyle", "hair_style"],
		"face_id": ["character_face", "face"],
		"hair_color": ["character_color_hair", "hair_color"],
		"skin_color": ["character_color_skin", "skin_color"]
	}
	var appearance: Dictionary = {}
	for normalized_key in aliases.keys():
		for source in appearance_sources:
			for source_key in aliases[normalized_key]:
				if source.has(source_key) and source[source_key] != null and str(source[source_key]) not in ["", "0", "null"]:
					appearance[normalized_key] = source[source_key]
					break
			if appearance.has(normalized_key):
				break
	return appearance

func _request_character_details(char_id: int) -> void:
	if char_id <= 0:
		status.text = "ID karakter tidak valid."
		return
	var cache_key := str(char_id)
	if Session.character_data_cache.has(cache_key):
		var cached: Variant = Session.character_data_cache[cache_key]
		if cached is Dictionary and int(Session.selected.get("char_id", 0)) == char_id:
			Session.char_data = cached
			Session.char_data_char_id = char_id
			Session.character_appearance = _extract_server_appearance(cached)
			Session.character_appearance_char_id = char_id
			_apply_character_details(Session.selected)
		return
	if _active_detail_char_id == char_id:
		return
	if api.is_busy():
		_pending_detail_char_id = char_id
		return
	_active_detail_char_id = char_id
	status.text = "Memuat data karakter dari server..."
	if not api.call_api(
		"SystemLoginService.getCharacterData",
		[char_id, Session.session_key],
		_on_selected_character_data.bind(char_id)
	):
		_active_detail_char_id = 0
		_pending_detail_char_id = char_id
		status.text = "Menunggu koneksi server..."

func _on_selected_character_data(res: Dictionary, requested_char_id: int) -> void:
	if _active_detail_char_id == requested_char_id:
		_active_detail_char_id = 0
	var cache_key := str(requested_char_id)
	var parsed: Variant = res.get("data")
	var error_message := ""

	if not res.get("ok", false):
		error_message = str(res.get("error", "Gagal memuat data karakter."))
	elif not (parsed is Dictionary):
		error_message = "Respons detail karakter bukan JSON object."
	elif parsed.has("status") and int(parsed.get("status", 0)) != 1:
		error_message = Api.extract_error(parsed, "Gagal memuat data karakter.")
	else:
		# Simpan response mentah agar field server yang belum dipetakan tidak hilang.
		Session.character_data_cache[cache_key] = parsed
		var appearance := _extract_server_appearance(parsed)
		print("[CharacterData] char_id=", requested_char_id,
			" response_keys=", parsed.keys(),
			" character_data_keys=", _dictionary_keys(parsed.get("character_data", {})),
			" inventory_keys=", _dictionary_keys(parsed.get("character_inventory", {})),
			" character_sets_keys=", _dictionary_keys(parsed.get("character_sets", {})),
			" appearance=", appearance)
		if int(Session.selected.get("char_id", 0)) == requested_char_id:
			Session.char_data = parsed
			Session.char_data_char_id = requested_char_id
			Session.character_appearance = appearance
			Session.character_appearance_char_id = requested_char_id
			_apply_character_details(Session.selected)
			if _play_when_detail_ready:
				_play_when_detail_ready = false
				_enter_main_menu()

	if not error_message.is_empty() and int(Session.selected.get("char_id", 0)) == requested_char_id:
		status.text = error_message
		if _play_when_detail_ready:
			loading.visible = false
			_play_when_detail_ready = false

	if _pending_detail_char_id > 0:
		var next_char_id := _pending_detail_char_id
		_pending_detail_char_id = 0
		if next_char_id != requested_char_id and not Session.character_data_cache.has(str(next_char_id)):
			call_deferred("_request_character_details", next_char_id)

func _dictionary_keys(value: Variant) -> Array:
	return value.keys() if value is Dictionary else []

func _hover(b: Button) -> void:
	b.mouse_entered.connect(func(): b.modulate = Color(1.15, 1.15, 1.15))
	b.mouse_exited.connect(func(): b.modulate = Color(1, 1, 1))

func _color_button(b: Button, bg: Color, border: Color) -> void:
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		var c := bg
		if state == "hover":
			c = bg.lightened(0.15)
		elif state == "pressed":
			c = bg.darkened(0.2)
		sb.bg_color = c
		sb.border_color = border
		sb.set_border_width_all(2)
		sb.set_corner_radius_all(10)
		b.add_theme_stylebox_override(state, sb)
	b.add_theme_color_override("font_color", Color(1, 1, 1))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))

func _s(v) -> String:
	return "-" if v == null else str(v)

func _fmt(v) -> String:
	var s := str(int(v) if v != null else 0)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "." + out
	return out

func _on_new() -> void:
	status.text = "Buat karakter baru belum dibuat."

func _on_delete() -> void:
	if chars.is_empty() or selected < 0 or selected >= chars.size():
		return
	var c: Dictionary = chars[selected]
	confirm.dialog_text = "Yakin hapus %s? Tindakan ini tidak bisa dibatalkan." % _s(c.get("character_name"))
	confirm.popup_centered()

func _do_delete() -> void:
	status.text = "Hapus karakter belum dibuat."

func _on_logout() -> void:
	Session.clear()
	get_tree().change_scene_to_file("res://scenes/Login.tscn")

func _on_play() -> void:
	if chars.is_empty() or selected < 0 or selected >= chars.size():
		return
	var c: Dictionary = chars[selected]
	var char_id := int(c.get("char_id", 0))
	Session.selected = c
	if char_id <= 0:
		status.text = "ID karakter tidak valid."
		return
	var cache_key := str(char_id)
	if Session.character_data_cache.has(cache_key):
		var cached: Variant = Session.character_data_cache[cache_key]
		if cached is Dictionary:
			_play_when_detail_ready = false
			Session.char_data = cached
			Session.char_data_char_id = char_id
			Session.character_appearance = _extract_server_appearance(cached)
			Session.character_appearance_char_id = char_id
			_enter_main_menu()
			return
	_play_when_detail_ready = true
	loading.visible = true
	_request_character_details(char_id)

func _enter_main_menu() -> void:
	loading.visible = false
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

extends Control

const Api := preload("res://api_client.gd")
const NAMES_PATH := "res://data/talents_min.json"
const MAP_PATH := "res://data/talent_map.json"
const MAX_LEVEL := 10

var api: Api
var status: Label
var gold_label: Label
var tp_label: Label
var back_btn: Button
var subtitle: Label
var content: VBoxContainer
var confirm: ConfirmationDialog
var names: Dictionary = {}
var tmap: Dictionary = {}
var owned: Dictionary = {}
var view := "landing"
var sel_talent := ""
var sel_slot := 1
var pending_action := ""
var pending_id := ""
var pending_slot := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	names = _load(NAMES_PATH)
	tmap = _load(MAP_PATH)

	api = Api.new()
	add_child(api)

	confirm = ConfirmationDialog.new()
	confirm.title = "Konfirmasi"
	confirm.confirmed.connect(_do_confirmed)
	add_child(confirm)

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
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 32)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 20)
	root.add_child(header)
	back_btn = Button.new()
	back_btn.custom_minimum_size = Vector2(200, 46)
	back_btn.pressed.connect(_on_back_btn)
	header.add_child(back_btn)
	var title := Label.new()
	title.text = "TALENT"
	title.add_theme_font_size_override("font_size", 28)
	header.add_child(title)
	subtitle = Label.new()
	subtitle.add_theme_font_size_override("font_size", 22)
	header.add_child(subtitle)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	gold_label = Label.new()
	gold_label.add_theme_font_size_override("font_size", 20)
	header.add_child(gold_label)
	tp_label = Label.new()
	tp_label.add_theme_font_size_override("font_size", 20)
	header.add_child(tp_label)

	content = VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	root.add_child(content)

	status = Label.new()
	root.add_child(status)

	_set_money()
	_request_list()

func _load(path: String) -> Dictionary:
	var p = JSON.parse_string(FileAccess.get_file_as_string(path))
	return p if typeof(p) == TYPE_DICTIONARY else {}

func _request_list() -> void:
	status.text = "Memuat talent..."
	var c: Dictionary = Session.selected
	_send("TalentService.getTalentSkills", [int(c.get("char_id", 0)), Session.session_key])

func _send(target: String, data: Array) -> void:
	if not api.call_api(target, data, _on_completed):
		status.text = "Tunggu sebentar..."

func _busy() -> bool:
	if api.is_busy():
		status.text = "Tunggu sebentar..."
		return true
	return false

func _on_completed(res: Dictionary) -> void:
	if not res.get("ok", false):
		status.text = str(res.get("error", "Permintaan gagal."))
		return
	var parsed = res.get("data")
	if typeof(parsed) != TYPE_DICTIONARY:
		status.text = "Respons server tidak valid."
		return
	var target := str(res.get("target", ""))

	if target == "TalentService.upgradeSkill":
		if int(parsed.get("status", 0)) != 1:
			status.text = Api.extract_error(parsed, "Gagal upgrade.")
			return
		var old_tp := _get_tp()
		var new_tp := int(parsed.get("current_tp", old_tp))
		owned[pending_id] = int(owned.get(pending_id, 0)) + 1
		_cd_set("character_tp", new_tp)
		_set_money()
		_render()
		status.text = "Upgrade berhasil (-%d TP)" % (old_tp - new_tp)
		return

	if target == "TalentService.discoverTalent":
		if int(parsed.get("status", 0)) != 1:
			status.text = Api.extract_error(parsed, "Gagal memilih talent.")
			return
		var newt := int(parsed.get("newt", 0))
		if newt >= 1 and newt <= 3:
			_cd_set("character_talent_%d" % newt, pending_id)
		_cd_set("character_gold", int(parsed.get("golds", _get_gold())))
		_set_money()
		sel_talent = ""
		_render()
		status.text = "Talent %s dipasang" % _talent_name(pending_id)
		return

	if target == "TalentService.resetTalents":
		if int(parsed.get("status", 0)) != 1:
			status.text = Api.extract_error(parsed, "Gagal reset talent.")
			return
		_cd_set("character_talent_%d" % pending_slot, "")
		status.text = "Talent slot %d direset" % pending_slot
		_request_list()
		return

	if int(parsed.get("status", 0)) != 1:
		status.text = Api.extract_error(parsed, "Gagal memuat talent.")
		return
	owned = {}
	for t in parsed.get("data", []):
		owned[_base(str(t.get("item_id", "")))] = int(t.get("item_level", 0))
	_render()
	status.text = ""

func _render() -> void:
	for child in content.get_children():
		child.queue_free()
	_set_money()
	match view:
		"landing":
			back_btn.text = "< Kembali"
			subtitle.text = ""
			_view_landing()
		"select":
			back_btn.text = "< Menu Talent"
			subtitle.text = "SELECT"
			_view_select()
		"upgrade":
			back_btn.text = "< Menu Talent"
			subtitle.text = "UPGRADE"
			_view_upgrade()

func _view_landing() -> void:
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 60)
	content.add_child(row)

	var sel := Button.new()
	sel.text = "SELECT"
	sel.custom_minimum_size = Vector2(320, 240)
	sel.add_theme_font_size_override("font_size", 30)
	sel.pressed.connect(_go.bind("select"))
	row.add_child(sel)

	var up := Button.new()
	up.text = "UPGRADE"
	up.custom_minimum_size = Vector2(320, 240)
	up.add_theme_font_size_override("font_size", 30)
	up.pressed.connect(_go.bind("upgrade"))
	row.add_child(up)

func _go(v: String) -> void:
	view = v
	sel_talent = ""
	_render()

func _view_select() -> void:
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 20)
	content.add_child(split)

	var left_scroll := ScrollContainer.new()
	left_scroll.custom_minimum_size = Vector2(380, 0)
	left_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(left_scroll)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	left_scroll.add_child(left)

	var equipped := _equipped_ids()
	for tid in _sorted_talent_ids():
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 44)
		b.text = "%s%s" % [_talent_name(tid), "  (terpasang)" if equipped.has(tid) else ""]
		if tid == sel_talent:
			b.modulate = Color(1, 0.9, 0.3)
		b.pressed.connect(_select_talent.bind(tid))
		left.add_child(b)

	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	right.add_child(rv)

	var dh := Label.new()
	dh.text = "DESKRIPSI"
	dh.add_theme_font_size_override("font_size", 22)
	rv.add_child(dh)

	if sel_talent == "":
		var hint := Label.new()
		hint.text = "Pilih talent di sebelah kiri."
		rv.add_child(hint)
		return

	var t: Dictionary = tmap.get("talents", {}).get(sel_talent, {})
	var nm := Label.new()
	nm.text = str(t.get("name", sel_talent))
	nm.add_theme_font_size_override("font_size", 24)
	rv.add_child(nm)

	var ds := Label.new()
	ds.text = str(t.get("desc", ""))
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rv.add_child(ds)

	var info := Label.new()
	info.text = "Jenis: %s   |   %s gold   |   %s token%s" % [
		str(t.get("mode", "-")), _fmt(int(t.get("gold", 0))), _fmt(int(t.get("tokens", 0))),
		"   |   Emblem" if bool(t.get("emblem", false)) else ""
	]
	rv.add_child(info)

	var pick := Button.new()
	pick.custom_minimum_size = Vector2(260, 50)
	pick.add_theme_font_size_override("font_size", 20)
	if equipped.has(sel_talent):
		pick.text = "Sudah terpasang"
		pick.disabled = true
	else:
		pick.text = "Pilih"
		pick.pressed.connect(_ask_pick.bind(sel_talent))
	rv.add_child(pick)

func _select_talent(tid: String) -> void:
	sel_talent = tid
	_render()

func _view_upgrade() -> void:
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 20)
	content.add_child(split)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(380, 0)
	left.add_theme_constant_override("separation", 6)
	split.add_child(left)
	var ph := Label.new()
	ph.text = "PRESET"
	ph.add_theme_font_size_override("font_size", 22)
	left.add_child(ph)

	var slot_names := {1: "Extreme", 2: "Secret 1", 3: "Secret 2"}
	for i in [1, 2, 3]:
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 50)
		b.text = "%s:  %s" % [slot_names[i], _talent_name(_slot_id(i))]
		if i == sel_slot:
			b.modulate = Color(1, 0.9, 0.3)
		b.pressed.connect(_select_slot.bind(i))
		left.add_child(b)

	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right.add_child(rv)

	var rh := Label.new()
	rh.text = "PILIHANNYA"
	rh.add_theme_font_size_override("font_size", 22)
	rv.add_child(rh)

	var tid := _slot_id(sel_slot)
	if tid == "":
		var empty := Label.new()
		empty.text = "Slot ini kosong. Pilih talent dulu di menu SELECT."
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rv.add_child(empty)
		return

	var tl := Label.new()
	tl.text = _talent_name(tid)
	tl.add_theme_font_size_override("font_size", 24)
	rv.add_child(tl)

	for sid in tmap.get("skills", {}).get(tid, []):
		var base := str(sid)
		var lvl := int(owned.get(base, 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		rv.add_child(row)

		var sl := Label.new()
		sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sl.text = "%s   Lv %d/%d" % [_skill_name(base), lvl, MAX_LEVEL]
		row.add_child(sl)

		var up := Button.new()
		up.custom_minimum_size = Vector2(150, 40)
		if lvl >= MAX_LEVEL:
			up.text = "Max"
			up.disabled = true
		else:
			up.text = "Upgrade"
			up.pressed.connect(_on_upgrade.bind(base))
		row.add_child(up)

	var reset := Button.new()
	reset.text = "Reset talent ini"
	reset.custom_minimum_size = Vector2(0, 44)
	reset.pressed.connect(_ask_reset.bind(sel_slot))
	rv.add_child(reset)

func _select_slot(i: int) -> void:
	sel_slot = i
	_render()

func _on_back_btn() -> void:
	if view == "landing":
		get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	else:
		_go("landing")

func _ask_pick(tid: String) -> void:
	var t: Dictionary = tmap.get("talents", {}).get(tid, {})
	var warn := ""
	if str(t.get("mode", "")) == "Extreme" and _slot_id(1) != "":
		warn = "\nTalent Extreme yang sekarang akan diganti."
	pending_action = "pick"
	pending_id = tid
	confirm.dialog_text = "Pilih talent %s? Biayanya %s gold dan %s token.%s" % [
		str(t.get("name", tid)), _fmt(int(t.get("gold", 0))), _fmt(int(t.get("tokens", 0))), warn
	]
	confirm.popup_centered()

func _ask_reset(slot: int) -> void:
	pending_action = "reset"
	pending_slot = slot
	pending_id = _slot_id(slot)
	confirm.dialog_text = "Reset talent %s? Biayanya 5 Ninja Seal Gan." % _talent_name(pending_id)
	confirm.popup_centered()

func _do_confirmed() -> void:
	if _busy():
		return
	var c: Dictionary = Session.selected
	var cid := int(c.get("char_id", 0))
	if pending_action == "pick":
		var t: Dictionary = tmap.get("talents", {}).get(pending_id, {})
		status.text = "Memilih talent..."
		_send("TalentService.discoverTalent", [cid, Session.session_key, str(t.get("mode", "Secret")), pending_id])
	elif pending_action == "reset":
		status.text = "Mereset talent..."
		_send("TalentService.resetTalents", [cid, Session.session_key, [pending_id]])

func _on_upgrade(base_id: String) -> void:
	if _busy():
		return
	pending_id = base_id
	status.text = "Mengupgrade..."
	var c: Dictionary = Session.selected
	_send("TalentService.upgradeSkill", [int(c.get("char_id", 0)), Session.session_key, base_id, false])

func _sorted_talent_ids() -> Array:
	var talents: Dictionary = tmap.get("talents", {})
	var keys := talents.keys()
	keys.sort_custom(func(a, b): return str(talents[a].get("name", a)) < str(talents[b].get("name", b)))
	return keys

func _equipped_ids() -> Array:
	var out: Array = []
	for i in [1, 2, 3]:
		var tid := _slot_id(i)
		if tid != "":
			out.append(tid)
	return out

func _slot_id(i: int) -> String:
	var v = _cd().get("character_talent_%d" % i)
	if v == null:
		return ""
	var s := str(v)
	return "" if s in ["", "0", "null"] else s

func _talent_name(tid: String) -> String:
	if tid == "":
		return "-"
	var t: Dictionary = tmap.get("talents", {}).get(tid, {})
	return str(t.get("name", tid))

func _skill_name(base: String) -> String:
	var info: Dictionary = names.get(base, {})
	return str(info.get("n", base))

func _base(id: String) -> String:
	return id.split(":")[0]

func _cd() -> Dictionary:
	return Session.char_data.get("character_data", {})

func _cd_set(key: String, value) -> void:
	var cd := _cd()
	cd[key] = value
	Session.char_data["character_data"] = cd

func _get_gold() -> int:
	return int(_cd().get("character_gold", 0))

func _get_tp() -> int:
	return int(_cd().get("character_tp", 0))

func _set_money() -> void:
	gold_label.text = "GOLD: %s" % _fmt(_get_gold())
	tp_label.text = "TP: %s" % _fmt(_get_tp())

func _fmt(v: int) -> String:
	var s := str(v)
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "." + out
	return out

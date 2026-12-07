extends Control

const Api := preload("res://api_client.gd")
const MAX_EQUIP := 8
const MAX_LEVEL := 10
const UP_COST := [5, 10, 25, 50, 100, 200, 300, 450, 600, 800]
const REQUIRE_LEVEL := 80
const DISCOVER_ORDER := ["toad", "snake"]
const DISCOVER_INFO := {
	"toad": ["Toad", 2000000],
	"snake": ["Snake", 2000000],
}
const DISCOVER_DESC := {}

var api: Api
var status: Label
var ss_label: Label
var equipped_label: Label
var back_btn: Button
var subtitle: Label
var content: VBoxContainer
var save_btn: Button
var confirm: ConfirmationDialog
var skill_data: Array = []
var equipped_ids: Array = []
var selected_ids: Array = []
var view := "landing"
var sel_id := ""
var sel_disc := ""
var pending_action := ""
var pending_discover := ""
var pending_upgrade_id := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	api = Api.new()
	add_child(api)

	confirm = ConfirmationDialog.new()
	confirm.title = "Konfirmasi"
	confirm.confirmed.connect(_on_confirmed)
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
	title.text = "SENJUTSU"
	title.add_theme_font_size_override("font_size", 28)
	header.add_child(title)
	subtitle = Label.new()
	subtitle.add_theme_font_size_override("font_size", 22)
	header.add_child(subtitle)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sp)
	ss_label = Label.new()
	ss_label.add_theme_font_size_override("font_size", 20)
	header.add_child(ss_label)

	equipped_label = Label.new()
	equipped_label.add_theme_font_size_override("font_size", 18)
	root.add_child(equipped_label)

	content = VBoxContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	root.add_child(content)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root.add_child(footer)
	status = Label.new()
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(status)
	save_btn = Button.new()
	save_btn.text = "Simpan Pasangan"
	save_btn.custom_minimum_size = Vector2(240, 52)
	save_btn.disabled = true
	save_btn.pressed.connect(_on_save)
	footer.add_child(save_btn)

	_request_list()

func _request_list() -> void:
	status.text = "Memuat senjutsu..."
	var c: Dictionary = Session.selected
	_send("SenjutsuService.getSenjutsuSkills", [int(c.get("char_id", 0)), Session.session_key])

func _send(target: String, data: Array) -> void:
	if not api.call_api(target, data, _on_completed):
		status.text = "Tunggu sebentar..."

func _busy() -> bool:
	if api.is_busy():
		status.text = "Tunggu sebentar..."
		return true
	return false

func _on_completed(res: Dictionary) -> void:
	var target := str(res.get("target", ""))
	if not res.get("ok", false):
		status.text = str(res.get("error", "Permintaan gagal."))
		if target == "SenjutsuService.equipSkill":
			_update_view()
		return
	var parsed = res.get("data")
	if typeof(parsed) != TYPE_DICTIONARY:
		status.text = "Respons server tidak valid."
		if target == "SenjutsuService.equipSkill":
			_update_view()
		return

	if target == "SenjutsuService.discoverSenjutsu":
		if int(parsed.get("status", 0)) != 1:
			status.text = Api.extract_error(parsed, "Gagal mempelajari senjutsu.")
			return
		var t := str(parsed.get("type", pending_discover))
		_set_cd("character_senjutsu", t)
		_request_list()
		return

	if target == "SenjutsuService.resetSenjutsu":
		if int(parsed.get("status", 0)) != 1:
			status.text = Api.extract_error(parsed, "Gagal reset senjutsu.")
			return
		_set_cd("character_senjutsu", "")
		skill_data = []
		equipped_ids = []
		selected_ids = []
		sel_id = ""
		sel_disc = ""
		view = "landing"
		_render()
		status.text = "Sage Mode berhasil direset"
		return

	if target == "SenjutsuService.upgradeSkill":
		if int(parsed.get("status", 0)) != 1:
			status.text = Api.extract_error(parsed, "Gagal upgrade.")
			return
		var spent := int(parsed.get("spent_ss", 0))
		for s in skill_data:
			if _base(s) == pending_upgrade_id:
				s["level"] = int(s.get("level", 0)) + 1
		_set_ss(_get_ss() - spent)
		_render()
		status.text = "Upgrade berhasil (-%s SS)" % _fmt(spent)
		return

	if target == "SenjutsuService.equipSkill":
		if int(parsed.get("status", 0)) != 1:
			status.text = Api.extract_error(parsed, "Gagal menyimpan pasangan.")
			_update_view()
			return
		var skills_str := str(parsed.get("skills", ""))
		var cs: Dictionary = Session.char_data.get("character_sets", {})
		cs["senjutsu_skills"] = skills_str
		Session.char_data["character_sets"] = cs
		equipped_ids = _split(skills_str)
		selected_ids = equipped_ids.duplicate()
		_render()
		status.text = "Pasangan tersimpan"
		return

	if int(parsed.get("status", 0)) != 1:
		status.text = Api.extract_error(parsed, "Gagal memuat senjutsu.")
		return
	skill_data = parsed.get("data", [])
	_set_ss(int(parsed.get("ss", 0)))
	equipped_ids = _read_equipped()
	selected_ids = equipped_ids.duplicate()
	_render()
	status.text = "" if not skill_data.is_empty() else "Belum punya senjutsu."

func _render() -> void:
	for child in content.get_children():
		child.queue_free()
	_update_view()
	save_btn.visible = view == "upgrade"
	match view:
		"landing":
			back_btn.text = "< Kembali"
			subtitle.text = ""
			_view_landing()
		"select":
			back_btn.text = "< Menu Senjutsu"
			subtitle.text = "SELECT"
			_view_select()
		"upgrade":
			back_btn.text = "< Menu Senjutsu"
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
	_render()

func _view_select() -> void:
	var learned := _learned()
	var split := _split_box()

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(380, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(scroll)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	scroll.add_child(left)

	for id in DISCOVER_ORDER:
		var info: Array = DISCOVER_INFO[id]
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 50)
		b.text = "%s   %s gold%s" % [info[0], _fmt(int(info[1])), "   (terpelajari)" if learned == id else ""]
		if id == sel_disc:
			b.modulate = Color(1, 0.9, 0.3)
		b.pressed.connect(_select_disc.bind(id))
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

	var cur := Label.new()
	cur.text = "Sage Mode kamu: %s" % (_disc_name(learned) if learned != "" else "belum ada")
	rv.add_child(cur)

	if learned != "":
		var reset_btn := Button.new()
		reset_btn.text = "Reset Sage Mode"
		reset_btn.custom_minimum_size = Vector2(260, 46)
		reset_btn.add_theme_font_size_override("font_size", 20)
		reset_btn.pressed.connect(_ask_reset)
		rv.add_child(reset_btn)

	if sel_disc == "":
		var hint := Label.new()
		hint.text = "Pilih Sage Mode di sebelah kiri."
		rv.add_child(hint)
		return

	var info: Array = DISCOVER_INFO[sel_disc]
	var nm := Label.new()
	nm.text = str(info[0])
	nm.add_theme_font_size_override("font_size", 24)
	rv.add_child(nm)

	var cost := Label.new()
	cost.text = "Biaya: %s gold" % _fmt(int(info[1]))
	rv.add_child(cost)

	var req := Label.new()
	req.text = "Syarat: Level %d, hanya bisa sekali" % REQUIRE_LEVEL
	req.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rv.add_child(req)

	var pick := Button.new()
	pick.custom_minimum_size = Vector2(260, 50)
	pick.add_theme_font_size_override("font_size", 20)
	if learned != "":
		pick.text = "Sudah punya Sage Mode"
		pick.disabled = true
	else:
		pick.text = "Pilih"
		pick.pressed.connect(_ask_discover.bind(sel_disc))
	rv.add_child(pick)

func _select_disc(id: String) -> void:
	sel_disc = id
	_render()

func _ask_discover(id: String) -> void:
	pending_action = "discover"
	pending_discover = id
	var info: Array = DISCOVER_INFO[id]
	confirm.dialog_text = "Pelajari %s? Biayanya %s gold." % [info[0], _fmt(int(info[1]))]
	confirm.popup_centered()

func _ask_reset() -> void:
	pending_action = "reset"
	confirm.dialog_text = "Reset Sage Mode? Semua skill yang sudah dipelajari akan hilang, gold, token, dan SS tidak dikembalikan. Biayanya 5 Ninja Seal Gan."
	confirm.popup_centered()

func _on_confirmed() -> void:
	if _busy():
		return
	var c: Dictionary = Session.selected
	var cid := int(c.get("char_id", 0))
	if pending_action == "discover":
		status.text = "Mempelajari senjutsu..."
		_send("SenjutsuService.discoverSenjutsu", [cid, Session.session_key, pending_discover])
	elif pending_action == "reset":
		status.text = "Mereset senjutsu..."
		_send("SenjutsuService.resetSenjutsu", [cid, Session.session_key])

func _view_upgrade() -> void:
	var split := _split_box()

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(380, 0)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(scroll)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	scroll.add_child(left)

	if skill_data.is_empty():
		var empty := Label.new()
		empty.text = "Belum punya senjutsu."
		left.add_child(empty)

	for s in skill_data:
		var id := _base(s)
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 44)
		var label := "%s   Lv %d/%d" % [str(s.get("name", id)), int(s.get("level", 0)), MAX_LEVEL]
		if selected_ids.has(id):
			label += "  (terpasang)"
		b.text = label
		if id == sel_id:
			b.modulate = Color(1, 0.9, 0.3)
		b.pressed.connect(_select_skill.bind(id))
		left.add_child(b)

	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	right.add_child(rv)

	var rh := Label.new()
	rh.text = "PILIHANNYA"
	rh.add_theme_font_size_override("font_size", 22)
	rv.add_child(rh)

	if sel_id == "":
		var hint := Label.new()
		hint.text = "Pilih senjutsu di sebelah kiri."
		rv.add_child(hint)
		return

	var s := _find(sel_id)
	var lvl := int(s.get("level", 0))
	var nm := Label.new()
	nm.text = str(s.get("name", sel_id))
	nm.add_theme_font_size_override("font_size", 24)
	rv.add_child(nm)

	var lv := Label.new()
	lv.text = "Level: %d/%d" % [lvl, MAX_LEVEL]
	rv.add_child(lv)

	var equipped := selected_ids.has(sel_id)
	var eq := Button.new()
	eq.custom_minimum_size = Vector2(260, 46)
	eq.add_theme_font_size_override("font_size", 20)
	if equipped:
		eq.text = "Lepas dari pasangan"
		eq.pressed.connect(_toggle_equip.bind(sel_id))
	elif selected_ids.size() >= MAX_EQUIP:
		eq.text = "Pasangan penuh (%d/%d)" % [selected_ids.size(), MAX_EQUIP]
		eq.disabled = true
	else:
		eq.text = "Pasang"
		eq.pressed.connect(_toggle_equip.bind(sel_id))
	rv.add_child(eq)

	if lvl >= MAX_LEVEL:
		var done := Label.new()
		done.text = "Sudah level maksimal."
		rv.add_child(done)
		return

	var cost := int(UP_COST[lvl])
	var cl := Label.new()
	cl.text = "Biaya upgrade ke Lv %d: %s SS" % [lvl + 1, _fmt(cost)]
	rv.add_child(cl)

	var have := Label.new()
	have.text = "SS kamu: %s" % _fmt(_get_ss())
	rv.add_child(have)

	var up := Button.new()
	up.text = "Upgrade"
	up.custom_minimum_size = Vector2(260, 50)
	up.add_theme_font_size_override("font_size", 20)
	up.disabled = _get_ss() < cost
	up.pressed.connect(_on_upgrade.bind(sel_id))
	rv.add_child(up)

func _split_box() -> HBoxContainer:
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 20)
	content.add_child(split)
	return split

func _select_skill(id: String) -> void:
	sel_id = id
	_render()

func _toggle_equip(id: String) -> void:
	if selected_ids.has(id):
		selected_ids.erase(id)
	elif selected_ids.size() < MAX_EQUIP:
		selected_ids.append(id)
	else:
		status.text = "Maksimal %d senjutsu terpasang" % MAX_EQUIP
	_render()

func _on_upgrade(base_id: String) -> void:
	if _busy():
		return
	pending_upgrade_id = base_id
	status.text = "Mengupgrade..."
	var c: Dictionary = Session.selected
	_send("SenjutsuService.upgradeSkill", [int(c.get("char_id", 0)), Session.session_key, base_id, false])

func _on_save() -> void:
	if _busy():
		return
	status.text = "Menyimpan..."
	save_btn.disabled = true
	var c: Dictionary = Session.selected
	_send("SenjutsuService.equipSkill", [int(c.get("char_id", 0)), Session.session_key, selected_ids])

func _update_view() -> void:
	var shown := "-" if selected_ids.is_empty() else ", ".join(PackedStringArray(selected_ids))
	equipped_label.text = "Terpasang (%d/%d): %s" % [selected_ids.size(), MAX_EQUIP, shown]
	var a := selected_ids.duplicate()
	a.sort()
	var b := equipped_ids.duplicate()
	b.sort()
	save_btn.disabled = a == b

func _on_back_btn() -> void:
	if view == "landing":
		get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")
	else:
		_go("landing")

func _learned() -> String:
	return str(_cd().get("character_senjutsu", "")).to_lower()

func _disc_name(t: String) -> String:
	if DISCOVER_INFO.has(t):
		return str(DISCOVER_INFO[t][0])
	return t.capitalize()

func _cd() -> Dictionary:
	return Session.char_data.get("character_data", {})

func _set_cd(key: String, value) -> void:
	var cd := _cd()
	cd[key] = value
	Session.char_data["character_data"] = cd

func _base(s: Dictionary) -> String:
	return str(s.get("id", "-")).split(":")[0]

func _find(id: String) -> Dictionary:
	for s in skill_data:
		if _base(s) == id:
			return s
	return {}

func _get_ss() -> int:
	return int(_cd().get("character_ss", 0))

func _set_ss(v: int) -> void:
	_set_cd("character_ss", v)
	ss_label.text = "SS: %s" % _fmt(v)

func _read_equipped() -> Array:
	var cs: Dictionary = Session.char_data.get("character_sets", {})
	return _split(str(cs.get("senjutsu_skills", "")))

func _split(raw: String) -> Array:
	var out: Array = []
	for part in raw.split(",", false):
		var base := part.split(":")[0].strip_edges()
		if base != "":
			out.append(base)
	return out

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

extends Node2D

const OUTFIT_PATH := "res://assets/outfits/"

# Format: [sprite_id, depth, scale_x, skew_1, skew_0, scale_y, x, y]
# Nilai transform dan mapping slot dipertahankan dari project yang dikirim.
const PARTS = {
	"Back": [34, 5, -0.9872284, -0.0025939941, -0.002609253, 0.9872284, -62, -2855],
	"Body/RightUpperArm": [38, 7, -0.9842529, 0.16514587, 0.16514587, 0.9842529, 347, -3353],
	"Body/RightShoe": [28, 11, -0.9940033, -0.004257202, -0.004257202, 0.9940033, 710, -257],
	"Body/RightUpperLeg": [12, 14, -0.9800415, 0.1461029, 0.14614868, 0.98002625, 333, -1899],
	"Body/RightLowerLeg": [24, 17, -0.9689331, 0.2096405, 0.2096405, 0.9689331, 451, -907],
	"Body/LeftUpperLeg": [16, 22, -0.9974823, -0.008895874, -0.008895874, 0.99749756, -274, -1938],
	"Body/LeftShoe": [32, 25, 0.99194336, 0.02407837, -0.02407837, 0.99194336, -724, -209],
	"Body/LeftLowerLeg": [20, 28, -0.9712372, -0.19578552, -0.1958313, 0.9712372, -448, -913],
	"Body/LowerBody": [44, 33, -0.9902344, 0.081832886, 0.081832886, 0.9902344, 25, -2473],
	"Body/RightLowerArm": [42, 38, -0.786438, 0.61058044, 0.61058044, 0.786438, 588, -2786],
	"Body/RightHand": [8, 42, -0.91122437, 0.361969, 0.36193848, 0.91122437, 919, -2379],
	"Body/UpperBody": [50, 46, -0.9990692, -0.0071868896, -0.0071868896, 0.9990692, 28, -3363],
	"Body/LeftUpperArm": [54, 56, -0.8179016, -0.56207275, -0.56207275, 0.8179016, -446, -3451],
	"Body/LeftLowerArm": [58, 70, -0.99809265, 0.008743286, 0.008743286, 0.99809265, -661, -2856],
	"Body/LeftHand": [4, 74, -0.810791, -0.5708618, -0.5708618, 0.810791, -751, -2376]
}


# Mapping sprite berdasarkan nama slot rig.
const OUTFITS = {
	"set_001": {
		"Back": 34,
		"Body/RightUpperArm": 38,
		"Body/RightShoe": 28,
		"Body/RightUpperLeg": 12,
		"Body/RightLowerLeg": 24,
		"Body/LeftUpperLeg": 16,
		"Body/LeftShoe": 32,
		"Body/LeftLowerLeg": 20,
		"Body/LowerBody": 44,
		"Body/RightLowerArm": 42,
		"Body/RightHand": 8,
		"Body/UpperBody": 50,
		"Body/LeftUpperArm": 54,
		"Body/LeftLowerArm": 58,
		"Body/LeftHand": 4
	},

	"set_6000": {
		"Back": 34,
		"Body/RightUpperArm": 38,
		"Body/RightShoe": 8,
		"Body/RightUpperLeg": 12,
		"Body/RightLowerLeg": 16,
		"Body/LeftUpperLeg": 24,
		"Body/LeftShoe": 20,
		"Body/LeftLowerLeg": 28,
		"Body/LowerBody": 44,
		"Body/RightLowerArm": 42,
		"Body/RightHand": 4,
		"Body/UpperBody": 48,
		"Body/LeftUpperArm": 52,
		"Body/LeftLowerArm": 56,
		"Body/LeftHand": 32
	}
}

var current_outfit: String = ""


func _ready() -> void:
	change_outfit("set_001")


func find_png(folder_path: String) -> String:
	var dir := DirAccess.open(folder_path)
	if dir == null:
		return ""

	for file_name in dir.get_files():
		if file_name.get_extension().to_lower() == "png":
			return folder_path.path_join(file_name)

	for folder_name in dir.get_directories():
		var result := find_png(folder_path.path_join(folder_name))
		if not result.is_empty():
			return result

	return ""


func make_transform(data: Array) -> Transform2D:
	var sx: float = float(data[2])
	var b: float = float(data[3])
	var c: float = float(data[4])
	var sy: float = float(data[5])
	var tx: float = float(data[6]) / 20.0
	var ty: float = float(data[7]) / 20.0

	return Transform2D(
		Vector2(sx, b),
		Vector2(c, sy),
		Vector2(tx, ty)
	)


func get_outfit_path(outfit_name: String) -> String:
	if OUTFITS.has(outfit_name):
		return OUTFIT_PATH.path_join(outfit_name)
	return ""


# Memastikan seluruh tekstur valid sebelum menghapus outfit yang sedang tampil.
# Dengan begitu, outfit lama tidak hilang apabila aset pengganti tidak lengkap.
func change_outfit(outfit_name: String) -> bool:
	if not OUTFITS.has(outfit_name):
		push_warning("Outfit tidak ditemukan: " + outfit_name)
		return false

	var outfit: Dictionary = OUTFITS[outfit_name]
	var base_path := get_outfit_path(outfit_name)
	if base_path.is_empty():
		return false

	var loaded_textures: Dictionary = {}
	var target_slots: Dictionary = {}

	for node_path in PARTS.keys():
		if not outfit.has(node_path):
			push_warning("Mapping outfit tidak memiliki slot: " + str(node_path))
			return false

		var slot := get_node_or_null(NodePath(node_path)) as Node2D
		if slot == null:
			push_warning("Slot rig tidak ditemukan: " + str(node_path))
			return false

		var sprite_id := int(outfit[node_path])
		var folder := base_path.path_join("DefineSprite_" + str(sprite_id))
		var png_path := find_png(folder)
		if png_path.is_empty():
			push_warning("PNG outfit tidak ditemukan: " + folder)
			return false

		var texture := load(png_path) as Texture2D
		if texture == null:
			push_warning("Tekstur outfit gagal dimuat: " + png_path)
			return false

		target_slots[node_path] = slot
		loaded_textures[node_path] = texture

	# Hapus sprite lama hanya setelah semua 15 slot dan tekstur lolos validasi.
	for node_path in PARTS.keys():
		var slot: Node2D = target_slots[node_path]
		for child in slot.get_children():
			if child is Sprite2D:
				child.free()

	# Pasang satu sprite untuk setiap slot rig.
	for node_path in PARTS.keys():
		var slot: Node2D = target_slots[node_path]
		var data: Array = PARTS[node_path]
		var sprite := Sprite2D.new()
		sprite.name = "CharacterSprite"
		sprite.texture = loaded_textures[node_path] as Texture2D
		sprite.transform = make_transform(data)
		slot.add_child(sprite)
		slot.z_index = int(data[1])

	current_outfit = outfit_name
	print("Outfit berhasil dimuat: ", outfit_name)
	return true


# Bounds karakter dalam koordinat lokal root renderer, dipakai untuk auto-fit preview.
func get_character_bounds() -> Rect2:
	var found := false
	var min_x := 0.0
	var min_y := 0.0
	var max_x := 0.0
	var max_y := 0.0

	for node_path in PARTS.keys():
		var slot := get_node_or_null(NodePath(node_path)) as Node2D
		if slot == null:
			continue

		for child in slot.get_children():
			var sprite := child as Sprite2D
			if sprite == null or sprite.texture == null:
				continue

			var rect := sprite.get_rect()
			var corners: Array[Vector2] = [
				rect.position,
				rect.position + Vector2(rect.size.x, 0.0),
				rect.position + rect.size,
				rect.position + Vector2(0.0, rect.size.y)
			]

			for corner in corners:
				var point := to_local(sprite.to_global(corner))
				if not found:
					min_x = point.x
					min_y = point.y
					max_x = point.x
					max_y = point.y
					found = true
				else:
					min_x = minf(min_x, point.x)
					min_y = minf(min_y, point.y)
					max_x = maxf(max_x, point.x)
					max_y = maxf(max_y, point.y)

	if not found:
		return Rect2()

	return Rect2(Vector2(min_x, min_y), Vector2(max_x - min_x, max_y - min_y))

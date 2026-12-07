extends Node

var uid := 0
var session_key := ""
var characters: Array = []
var selected: Dictionary = {}
var char_data: Dictionary = {}
var char_data_char_id := 0
var character_data_cache: Dictionary = {}
var character_appearance: Dictionary = {}
var character_appearance_char_id := 0

func clear() -> void:
	uid = 0
	session_key = ""
	characters = []
	selected = {}
	char_data = {}
	char_data_char_id = 0
	character_data_cache = {}
	character_appearance = {}
	character_appearance_char_id = 0

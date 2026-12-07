class_name ApiClient
extends Node

const API_URL := "http://ninjasage.test/api/call"
const DEFAULT_TIMEOUT := 12.0

var http: HTTPRequest
var _busy := false
var _active_target := ""
var _on_done: Callable

func _ready() -> void:
	http = HTTPRequest.new()
	http.timeout = DEFAULT_TIMEOUT
	add_child(http)
	http.request_completed.connect(_on_request_completed)

func is_busy() -> bool:
	return _busy or (http != null and http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED)

func call_api(target: String, data: Array, on_done: Callable, timeout_sec: float = DEFAULT_TIMEOUT) -> bool:
	if is_busy():
		return false
	if http == null:
		return false

	_busy = true
	_active_target = target
	_on_done = on_done
	http.timeout = timeout_sec

	var body := JSON.stringify({"target": target, "data": data})
	var err := http.request(API_URL, ["Content-Type: application/json"], HTTPClient.METHOD_POST, body)
	if err != OK:
		_busy = false
		_active_target = ""
		_on_done = Callable()
		var msg := "Gagal memulai permintaan ke server (%s)." % error_string(err)
		call_deferred("_emit_error", on_done, target, msg)
	return true

func _emit_error(on_done: Callable, target: String, msg: String) -> void:
	if on_done.is_valid():
		on_done.call({
			"ok": false,
			"target": target,
			"code": 0,
			"result": HTTPRequest.RESULT_CANT_CONNECT,
			"data": null,
			"error": msg,
		})

func _on_request_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var target := _active_target
	var on_done := _on_done
	_busy = false
	_active_target = ""
	_on_done = Callable()

	if not on_done.is_valid():
		return

	if result != HTTPRequest.RESULT_SUCCESS:
		on_done.call({
			"ok": false,
			"target": target,
			"code": code,
			"result": result,
			"data": null,
			"error": _result_message(result, int(http.timeout)),
		})
		return

	var text := body.get_string_from_utf8()
	var parsed: Variant = null
	if text.strip_edges() != "":
		parsed = JSON.parse_string(text)

	if code < 200 or code >= 300:
		var http_msg := extract_error(parsed, "Server error (HTTP %d)." % code)
		on_done.call({
			"ok": false,
			"target": target,
			"code": code,
			"result": result,
			"data": parsed,
			"error": http_msg,
		})
		return

	if parsed == null:
		on_done.call({
			"ok": false,
			"target": target,
			"code": code,
			"result": result,
			"data": null,
			"error": "Respons server tidak valid (bukan JSON).",
		})
		return

	on_done.call({
		"ok": true,
		"target": target,
		"code": code,
		"result": result,
		"data": parsed,
		"error": "",
	})

static func _result_message(result: int, timeout_sec: int) -> String:
	match result:
		HTTPRequest.RESULT_TIMEOUT:
			return "Koneksi timeout (%d detik). Server tidak merespons." % timeout_sec
		HTTPRequest.RESULT_CANT_RESOLVE:
			return "Alamat server tidak ditemukan. Periksa URL atau Laragon."
		HTTPRequest.RESULT_CANT_CONNECT, HTTPRequest.RESULT_CONNECTION_ERROR, HTTPRequest.RESULT_NO_RESPONSE:
			return "Tidak dapat terhubung ke server. Pastikan server lokal aktif."
		HTTPRequest.RESULT_TLS_HANDSHAKE_ERROR:
			return "Koneksi SSL/TLS gagal."
		HTTPRequest.RESULT_BODY_SIZE_LIMIT_EXCEEDED, HTTPRequest.RESULT_BODY_DECOMPRESS_FAILED:
			return "Respons server rusak atau melebihi batas ukuran."
		_:
			return "Koneksi ke server gagal (kode %d)." % result

static func extract_error(parsed: Variant, fallback: String = "Permintaan gagal.") -> String:
	if parsed is Dictionary:
		for key in ["error", "result", "message"]:
			if not parsed.has(key):
				continue
			var val: Variant = parsed[key]
			if val is String:
				var s: String = String(val).strip_edges()
				if s != "" and s != "0":
					if s.begins_with("Invalid session key"):
						return "Sesi berakhir atau tidak valid. Silakan login ulang."
					return s
		if int(parsed.get("status", -1)) == 2:
			return "Username atau password salah."
	return fallback

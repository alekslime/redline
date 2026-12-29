class_name Leaderboard
extends Node
## Your best laps of practice and time trials against everybody else's, on a server (server/leaderboard/ has it and says
## how to set one up). Nothing is sent before you switch on "Share my laps" on the leaderboard screen; then it is your
## name, the car, the circuit, the weather and the time. A lap that can't be sent waits on disk for the next time.
## It hangs on the root like Net and Music, so a change of circuit does not stop it.

signal answered(board: Dictionary)      ## {rows: [{name, car, ms, you}], you: {place, car, ms} or null}, or {error: String}
signal forgotten(done: bool)            ## the server has deleted your laps, or not

## Address of the server, without a slash at the end; "" = there is none yet, and the screen shows only this computer's laps
const SERVER := ""
## Raise it when the cars drive so differently that old laps can't be compared any more: the boards then begin empty
const VERSION := 1
const PATH := "user://leaderboard.cfg"
const ROADS: Array[String] = ["dry", "wet", "snow"]
const TIMEOUT := 10.0
const BETWEEN := 6.0                     ## seconds between two laps sent; the server takes no more than one every 5

static var server := SERVER              ## a test can put its own here

var _ask := HTTPRequest.new()
var _send := HTTPRequest.new()
var _forget := HTTPRequest.new()
var _key := ""                           # who you are to the server; it is told nothing else
var _waiting := {}                       # record -> [track, road, car, ms]: still to be sent
var _sent := {}                          # record -> ms: the best one the server has
var _sending := ""


static func of(tree: SceneTree) -> Leaderboard:
	var l := tree.root.get_node_or_null("Leaderboard") as Leaderboard
	if l == null:
		l = Leaderboard.new()
		l.name = "Leaderboard"
		tree.root.add_child.call_deferred(l)
	return l


static func there_is_one() -> bool:
	return server != ""


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for r: HTTPRequest in [_ask, _send, _forget]:
		r.timeout = TIMEOUT
		r.body_size_limit = 100000
		add_child(r)
	_ask.request_completed.connect(_on_answer)
	_send.request_completed.connect(_on_sent)
	_forget.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
		var done := result == HTTPRequest.RESULT_SUCCESS and code == 200
		if done:
			_sent = {}
			_waiting = {}
			_save()
		forgotten.emit(done))
	var cfg := ConfigFile.new()
	cfg.load(PATH)
	_key = str(cfg.get_value("player", "key", ""))
	var w: Variant = cfg.get_value("laps", "waiting", {})
	var s: Variant = cfg.get_value("laps", "sent", {})
	_waiting = w if w is Dictionary else {}
	_sent = s if s is Dictionary else {}


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "key", _key)
	cfg.set_value("laps", "waiting", _waiting)
	cfg.set_value("laps", "sent", _sent)
	cfg.save(PATH)


func _headers() -> PackedStringArray:
	if _key == "" and GameSettings.share_laps:
		_key = Crypto.new().generate_random_bytes(16).hex_encode()
		_save()
	var h := PackedStringArray(["Content-Type: application/json"])
	if _key != "":
		h.append("X-Player: " + _key)
	return h


## A lap that counts, driven alone. Sent when it is better than the one the server has.
func add_lap(track: TrackSpec, car_path: String, road: String, time: float) -> void:
	if not GameSettings.share_laps:
		return
	var record := "%d_%s" % [VERSION, LapRecords.key(track, car_path, road)]
	var ms := roundi(time * 1000.0)
	if ms >= int(_sent.get(record, 1 << 40)) or (_waiting.has(record) and ms >= int(_waiting[record][3])):
		return
	_waiting[record] = [track.records, road, car_path.get_file().get_basename(), ms]
	_save()
	send_waiting()


## One after the other; what does not arrive is tried again with the next lap or when the leaderboard is opened.
func send_waiting() -> void:
	if not GameSettings.share_laps or not there_is_one() or _waiting.is_empty() or _sending != "" or not is_inside_tree():
		return
	_sending = _waiting.keys()[0]
	var l: Array = _waiting[_sending]
	var body := JSON.stringify({"version": VERSION, "track": l[0], "road": l[1], "car": l[2], "ms": l[3], "name": GameSettings.player_name})
	if _send.request(server + "/v1/lap", _headers(), HTTPClient.METHOD_POST, body) != OK:
		_sending = ""


func _on_sent(result: int, code: int, _headers_back: PackedStringArray, _body: PackedByteArray) -> void:
	var record := _sending
	_sending = ""
	if not _waiting.has(record):
		return
	if result != HTTPRequest.RESULT_SUCCESS or code >= 500 or code == 429 or code == 404 or code == 401:
		return                               # later
	# Taken, or refused for good (400, 422): no use sending it again
	if code == 200:
		_sent[record] = _waiting[record][3]
	else:
		push_warning("Leaderboard: the server refused a lap (%d)" % code)
	_waiting.erase(record)
	_save()
	if not _waiting.is_empty():
		await get_tree().create_timer(BETWEEN).timeout
		send_waiting()


## The best laps there. `kind`: id of a championship class (Championship.SEASONS) or "all". answered brings them.
func ask(track: TrackSpec, road: String, kind: String) -> void:
	_ask.cancel_request()
	var url := "%s/v1/top?version=%d&track=%s&road=%s&class=%s" % [server, VERSION, track.records.uri_encode(), road, kind]
	if _ask.request(url, _headers()) != OK:
		answered.emit({"error": "The leaderboard can't be reached"})


func _on_answer(result: int, code: int, _headers_back: PackedStringArray, body: PackedByteArray) -> void:
	var got: Variant = JSON.parse_string(body.get_string_from_utf8()) if result == HTTPRequest.RESULT_SUCCESS and code == 200 else null
	if got is Dictionary and got.get("rows") is Array:
		answered.emit(got)
	else:
		answered.emit({"error": "The leaderboard can't be reached"})


## Takes every lap of yours off the server.
func forget_me() -> void:
	if _key == "" or not there_is_one() or _forget.request(server + "/v1/me", _headers(), HTTPClient.METHOD_DELETE) != OK:
		forgotten.emit(_key == "")


## The best laps on this computer, in the same form as the server's: one for every car.
static func here(track: TrackSpec, road: String, kind: String) -> Dictionary:
	var rows := []
	for i in GameSettings.CARS.size():
		var n := Championship.class_of(i)
		if kind != "all" and (n < 0 or Championship.SEASONS[n].id != kind):
			continue
		var t: float = LapRecords.read(LapRecords.key(track, GameSettings.CARS[i], road)).get("time", -1.0)
		if t > 0.0:
			rows.append({"name": GameSettings.player_name, "car": Championship.file_of(i), "ms": roundi(t * 1000.0), "you": false})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.ms < b.ms)
	return {"rows": rows.slice(0, 10), "you": null}

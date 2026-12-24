class_name Net
extends Node
## Online play: one player hosts, the others join by address. Every computer drives its own car and sends where
## it is 30 times a second (remote_driver.gd shows it on the others). The host chooses the race and starts it.
## It sits beside the scene (Net.of), so the connection survives when another circuit is loaded.
## Everything that arrives from another computer is checked before it is used.

signal people_changed
signal race_called                        ## the host started a race: `setup` and `grid` say which
signal everybody_ready(hold: float)       ## all have loaded; `hold` = seconds all five lights stay on
signal person_left(id: int, who: String)
signal finish_told(id: int, time: float)
signal ended(why: String)                 ## no longer connected
signal router_answered                    ## `public_address` is known, or the router said no (hosting)

const PORT := 24680                       ## UDP; hosting asks the router to open it (UPnP), or the host opens it by hand
const MOST := 8                           ## players, the host included
const VERSION := 6                        ## raise it when what is sent changes: different versions can't play together
const NAME_LENGTH := 12
const STATE_SIZE := 17                    ## numbers in one state: time, place 3, turn 4, speed 3, spin 3, pedals 2, steering
const SEND_EVERY := 2                     ## physics steps between two states
const LOAD_PATIENCE := 60.0               ## seconds the others wait for the slowest computer

var people := {}                          ## peer id -> {name, car, paint}; the host is 1
## The race: track, look, laps (indices into the GameSettings lists), and weather_at: seconds after lights out
## the weather starts to change, -1 = it stays.
var setup := {}
var grid: Array = []                      ## peer ids in the order of the grid
var called := false                       ## a race was called and not started yet (the circuit may still be loading)
var racing := false
var car: Car                              ## what is sent; set by game.gd
var drivers := {}                         ## peer id -> RemoteDriver, for this race

var public_address := ""                  ## hosting: the address on the internet, when the router opened the port
var router_said := ""                     ## hosting: "" while asking, then "open" or why it did not work

var _ready_ids := {}
var _upnp: UPNP
var _asking: Thread
var _patience := -1.0
var _step := 0


## The one connection of the game, made when first asked for.
static func of(tree: SceneTree) -> Net:
	var n := tree.root.get_node_or_null("Net") as Net
	if n == null:
		n = Net.new()
		n.name = "Net"                # the same path on every computer, or the messages find no one
		tree.root.add_child.call_deferred(n)      # as the game starts, the root is still busy adding the first scene
	return n


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_gone)
	multiplayer.connected_to_server.connect(func() -> void: _hello.rpc_id(1, VERSION, _me()))
	multiplayer.connection_failed.connect(func() -> void: leave.call_deferred("No answer from that address"))
	multiplayer.server_disconnected.connect(func() -> void: leave.call_deferred("The host has left"))


func active() -> bool:
	return is_inside_tree() and multiplayer.multiplayer_peer is ENetMultiplayerPeer


func hosting() -> bool:
	return active() and multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id() if active() else 0


## Opens a race for others. Returns what went wrong, or "".
func host() -> String:
	leave()
	var p := ENetMultiplayerPeer.new()
	if p.create_server(PORT, MOST - 1) != OK:
		return "Port %d is in use. Is another game already hosting?" % PORT
	multiplayer.multiplayer_peer = p
	people = {1: _clean(_me())}
	people_changed.emit()
	_open_router()
	return ""


## Asks the router to send the port to this computer, so friends on the internet can join without anybody setting
## up the router (UPnP; most home routers do it). Takes a few seconds, so on another thread.
func _open_router() -> void:
	public_address = ""
	router_said = ""
	if _asking:
		_asking.wait_to_finish()
	_asking = Thread.new()
	_asking.start(_ask_router)


func _ask_router() -> void:
	var u := UPNP.new()
	var said := ""
	var found := u.discover(2000, 2)
	if found != UPNP.UPNP_RESULT_SUCCESS or u.get_gateway() == null or not u.get_gateway().is_valid_gateway():
		said = "no router that opens ports by itself was found"
	elif u.add_port_mapping(PORT, PORT, "REDLINE", "UDP") != UPNP.UPNP_RESULT_SUCCESS:
		said = "the router would not open the port"
	_answer.call_deferred(u, said, u.query_external_address() if said == "" else "")


func _answer(u: UPNP, said: String, address: String) -> void:
	if _asking:
		_asking.wait_to_finish()
		_asking = null
	if not hosting():                 # left meanwhile
		if said == "":
			u.delete_port_mapping(PORT, "UDP")
		return
	_upnp = u if said == "" else null
	router_said = said if said != "" else "open"
	public_address = address
	router_answered.emit()


func _close_router() -> void:
	if _upnp:
		_upnp.delete_port_mapping(PORT, "UDP")
		_upnp = null
	public_address = ""
	router_said = ""


func _exit_tree() -> void:
	_close_router()
	if _asking:
		_asking.wait_to_finish()


## Joins the race at `address`. The answer comes later: people_changed, or ended.
func join(address: String) -> String:
	leave()
	address = address.strip_edges()
	if address == "":
		return "Type the address the host sees on their screen"
	var p := ENetMultiplayerPeer.new()
	if p.create_client(address, PORT) != OK:
		return "That is not an address"
	multiplayer.multiplayer_peer = p
	return ""


func leave(why := "") -> void:
	if not active():
		return
	multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_close_router()
	people = {}
	grid = []
	drivers = {}
	called = false
	racing = false
	_patience = -1.0
	ended.emit(why)


## Addresses others on the same network can use.
static func addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		var b := a.split(".")
		if b.size() == 4 and (b[0] == "192" and b[1] == "168" or b[0] == "10" or b[0] == "172" and int(b[1]) >= 16 and int(b[1]) < 32):
			out.append(a)
	return out


func _me() -> Dictionary:
	return {"name": GameSettings.player_name, "car": GameSettings.car, "paint": GameSettings.paints[GameSettings.car]}


## Call after choosing another car or colour.
func tell_me() -> void:
	if hosting():
		people[1] = _clean(_me())
		_people.rpc(people)
		people_changed.emit()
	elif active() and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		_hello.rpc_id(1, VERSION, _me())


static func _clean(info: Dictionary) -> Dictionary:
	var c := clampi(int(info.car) if info.get("car") is int else 0, 0, GameSettings.CARS.size() - 1)
	# Kept as sent, so the lobby names the car; rivals.gd drives a stand-in where it is not installed
	var colours := GameSettings.colours(load(GameSettings.CARS[c])).size()
	var n := str(info.get("name", "")).left(NAME_LENGTH).strip_escapes().strip_edges().to_upper()
	return {"name": n if n != "" else "DRIVER", "car": c,
			"paint": clampi(int(info.paint) if info.get("paint") is int else 0, 0, colours - 1)}


# ------------------------------------------------------------------ lobby

@rpc("any_peer", "call_remote", "reliable")
func _hello(version: int, info: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if version != VERSION:
		_refuse.rpc_id(id, "The host has another version of the game")
		return
	people[id] = _clean(info)
	_people.rpc(people)
	people_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _refuse(why: String) -> void:
	leave.call_deferred(why.left(80))


@rpc("authority", "call_remote", "reliable")
func _people(all: Dictionary) -> void:
	people = {}
	for id in all:
		if id is int and all[id] is Dictionary and people.size() < MOST:
			people[id] = _clean(all[id])
	people_changed.emit()


func _on_gone(id: int) -> void:
	if not people.has(id):
		return
	var who: String = people[id].name
	people.erase(id)
	drivers.erase(id)
	_ready_ids.erase(id)
	person_left.emit(id, who)
	people_changed.emit()
	if hosting():
		_people.rpc(people)
		_check_ready()


# ------------------------------------------------------------------ the race

## The host starts a race with what is chosen on the race screen. `weather_at`: see `setup`.
func call_race(weather_at := -1.0) -> void:
	var order: Array = people.keys()
	order.shuffle()
	_ready_ids = {}
	_patience = LOAD_PATIENCE
	_call.rpc({"track": GameSettings.track, "look": GameSettings.look, "laps": GameSettings.race_length,
			"weather_at": weather_at}, order)


@rpc("authority", "call_local", "reliable")
func _call(race: Dictionary, order: Array) -> void:
	setup = {"track": clampi(int(race.get("track", 0)), 0, GameSettings.TRACKS.size() - 1),
			"look": clampi(int(race.get("look", 0)), 0, GameSettings.LOOK_NAMES.size() - 1),
			"laps": clampi(int(race.get("laps", 0)), 0, GameSettings.LAP_CHOICES.size() - 1),
			"weather_at": clampf(float(race.get("weather_at", -1.0)), -1.0, 4.0 * 3600.0)}
	racing = false
	grid = order.filter(func(id: Variant) -> bool: return people.has(id))
	called = true
	race_called.emit()


## This computer has built the race and stands on the grid.
func loaded() -> void:
	called = false
	if hosting():
		_ready_ids[1] = true
		_check_ready()
	elif active():
		_loaded.rpc_id(1)


@rpc("any_peer", "call_remote", "reliable")
func _loaded() -> void:
	if multiplayer.is_server():
		var id := multiplayer.get_remote_sender_id()
		_ready_ids[id] = true
		if racing:
			_go.rpc_id(id, 0.6)       # too late for the start: follows the field
		else:
			_check_ready()


func _check_ready() -> void:
	if _patience < 0.0 or not _ready_ids.has(1):
		return
	for id in grid:
		if people.has(id) and not _ready_ids.has(id) and _patience > 0.0:
			return
	_patience = -1.0
	_go.rpc(randf_range(0.6, 2.0))


@rpc("authority", "call_local", "reliable")
func _go(hold: float) -> void:
	if called:
		return                        # this computer is still loading and misses the start
	racing = true
	everybody_ready.emit(clampf(hold, 0.2, 5.0))


## Back to the lobby while the others drive on.
func quit_race() -> void:
	grid = []
	called = false
	if active():
		_out.rpc()


@rpc("any_peer", "call_remote", "reliable")
func _out() -> void:
	var id := multiplayer.get_remote_sender_id()
	if grid.has(id) and people.has(id):
		grid.erase(id)
		drivers.erase(id)
		person_left.emit(id, people[id].name)
		if hosting():
			_check_ready()


func tell_finish(time: float) -> void:
	if active():
		_finish.rpc(time)


@rpc("any_peer", "call_remote", "reliable")
func _finish(time: float) -> void:
	if is_finite(time) and time > 0.0:
		finish_told.emit(multiplayer.get_remote_sender_id(), time)


# ------------------------------------------------------------------ where the cars are

func _process(delta: float) -> void:
	if _patience > 0.0 and hosting():
		_patience -= delta
		if _patience <= 0.0:
			_patience = 0.0
			_check_ready()


func _physics_process(_delta: float) -> void:
	if not active() or grid.is_empty() or people.size() < 2 or not is_instance_valid(car) or not car.is_inside_tree():
		return
	_step += 1
	if _step % SEND_EVERY != 0 or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	var p := car.global_position
	var q := car.global_basis.get_rotation_quaternion()
	var v := car.linear_velocity
	var w := car.angular_velocity
	_state.rpc(PackedFloat32Array([Time.get_ticks_msec() * 0.001, p.x, p.y, p.z, q.x, q.y, q.z, q.w,
			v.x, v.y, v.z, w.x, w.y, w.z, car.throttle_in, car.brake_in, car.steering]))


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _state(s: PackedFloat32Array) -> void:
	var d: RemoteDriver = drivers.get(multiplayer.get_remote_sender_id())
	if d == null or s.size() != STATE_SIZE:
		return
	for x in s:
		if not is_finite(x) or absf(x) > 1e6:
			return
	d.take(s)

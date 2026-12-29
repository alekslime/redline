class_name Music
extends Node
## The game's music: the songs in FOLDERS, in a shuffled order, through menus and races. A race begins with a song
## of its own, past its long intro; in the menus songs play from their start. Every new song shows its credit
## (song_credit.gd). It hangs on the root like Net, so a change of circuit, which loads the scene again, doesn't stop it.
##
## audio/free_music is in the repository: songs that may be passed on (its CREDITS.md). audio/music is for your own, which
## may not and stay on your computer; tools/make_music.py puts them there.
## Any .ogg or .mp3 with a title and artist tag will do; the optional tag "racestart" is where it starts in a race,
## in seconds. Without songs all of this is quiet.

const FOLDERS := ["res://audio/free_music", "res://audio/music"]
const FADE_IN := 0.8             ## seconds
const PAUSED_DB := -12.0         ## how much quieter it is behind the pause menu

var credit := SongCredit.new()
var racing := false              ## the song playing was started for a race

var _player := AudioStreamPlayer.new()
var _songs: PackedStringArray = []
var _queue: PackedStringArray = []      # what is left of this round of all songs, the next one last
var _now := ""
var _loading := false
var _quiet := false
var _tween: Tween


## The one player of the game, made when first asked for. Null while a tool runs the game: recordings and pictures
## have no music and no credit. (A tool that is about the music passes "music" after the "--".)
static func of(tree: SceneTree) -> Music:
	var args := OS.get_cmdline_args()
	if ("-s" in args or "--script" in args) and not "music" in OS.get_cmdline_user_args():
		return null
	var m := tree.root.get_node_or_null("Music") as Music
	if m == null:
		m = Music.new()
		m.name = "Music"
		tree.root.add_child.call_deferred(m)      # as the game starts, the root is still busy adding the first scene
	return m


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for folder: String in FOLDERS:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for file in ResourceLoader.list_directory(folder):
			if file.get_extension() in ["ogg", "mp3"]:
				_songs.append(folder.path_join(file))
	_player.bus = &"Music"
	_player.finished.connect(next)
	add_child(_player)
	add_child(credit)


## In the menus: whatever plays goes on, and the next race gets a song of its own.
func in_menus() -> void:
	racing = false
	if _now == "":
		next()


## A race begins. A restart keeps the song that is on.
func in_race() -> void:
	if not racing:
		racing = true
		next()


## Quieter behind the pause menu.
func set_quiet(on: bool) -> void:
	if on != _quiet:
		_quiet = on
		_fade_to(PAUSED_DB if on else 0.0, 0.3)


## Every song comes once before any comes again. A song takes 20 to 50 ms to load, so another thread does it: in a
## race that would be a few lost frames.
func next() -> void:
	if _songs.is_empty() or _loading:
		return
	if _queue.is_empty():
		var all := Array(_songs)
		all.shuffle()
		if all.size() > 1 and all.back() == _now:
			all.push_front(all.pop_back())
		_queue = PackedStringArray(all)
	_now = _queue[-1]
	_queue.remove_at(_queue.size() - 1)
	_loading = ResourceLoader.load_threaded_request(_now) == OK
	if not _loading:
		_drop()


func _process(_delta: float) -> void:
	if not _loading:
		return
	# Asked for only once it is there: Godot never frees what a waiting load_threaded_get() returned
	match ResourceLoader.load_threaded_get_status(_now):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return
		ResourceLoader.THREAD_LOAD_LOADED:
			_loading = false
			var song := ResourceLoader.load_threaded_get(_now) as AudioStream
			if song:
				_start(song)
				return
	_loading = false
	_drop()


## A file that is no song: never tried again.
func _drop() -> void:
	push_warning("Music: can't play " + _now)
	_songs.remove_at(_songs.find(_now))
	next()


func _start(song: AudioStream) -> void:
	var tags := tags_of(song)
	var start := float(tags.get("racestart", "0")) if racing else 0.0
	_player.stream = song
	_player.volume_db = -40.0
	_player.play(start if start < song.get_length() else 0.0)
	_fade_to(PAUSED_DB if _quiet else 0.0, FADE_IN)
	if GameSettings.master_volume > 0.001 and GameSettings.bus_volumes["Music"] > 0.001:
		credit.announce(tags.get("title", _now.get_file().get_basename().capitalize()), tags.get("artist", ""))


## The tags of a song, their names in small letters.
static func tags_of(song: AudioStream) -> Dictionary:
	var out := {}
	var tags: Variant = song.get("tags")
	if tags is Dictionary:
		for key: String in tags:
			out[key.to_lower()] = str(tags[key])
	return out


func _fade_to(db: float, seconds: float) -> void:
	if _tween:
		_tween.kill()
	if not is_inside_tree():
		_player.volume_db = db
		return
	_tween = create_tween()
	_tween.tween_property(_player, "volume_db", db, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## After the menus have had the key, so an N typed into a name is only a letter.
func _unhandled_input(event: InputEvent) -> void:
	if InputMap.has_action("next_song") and event.is_action_pressed("next_song"):
		next()

extends RefCounted
## Player settings shared by the menu, the map and the chapters.
## Static so every scene (and tool scripts) can read them without an autoload.
const PATH := "user://settings.cfg"
const Kazakh = preload("res://scripts/kazakh.gd")

static var loaded := false
static var music := 7 # 0..10
static var sfx := 8 # 0..10
static var fullscreen := false
static var shake := true
static var language := "kk" # "kk" or "ru"

static func ensure_loaded() -> void:
 if loaded:
  return
 loaded = true
 var file := ConfigFile.new()
 if file.load(PATH) == OK:
  music = clampi(int(file.get_value("audio", "music", music)), 0, 10)
  sfx = clampi(int(file.get_value("audio", "sfx", sfx)), 0, 10)
  fullscreen = bool(file.get_value("video", "fullscreen", fullscreen))
  shake = bool(file.get_value("video", "shake", shake))
  language = str(file.get_value("game", "language", language))
 apply()

static func save() -> void:
 var file := ConfigFile.new()
 file.set_value("audio", "music", music)
 file.set_value("audio", "sfx", sfx)
 file.set_value("video", "fullscreen", fullscreen)
 file.set_value("video", "shake", shake)
 file.set_value("game", "language", language)
 file.save(PATH)

static func apply() -> void:
 _bus("Music", music)
 _bus("SFX", sfx)
 Kazakh.enabled = language == "kk"
 if not DisplayServer.get_name() == "headless":
  var mode := DisplayServer.window_get_mode()
  var is_full := mode in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
  if fullscreen != is_full:
   DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)

## Music and effects get their own buses so each slider works on its own.
static func _bus(name: String, level: int) -> void:
 var index := AudioServer.get_bus_index(name)
 if index < 0:
  AudioServer.add_bus()
  index = AudioServer.bus_count - 1
  AudioServer.set_bus_name(index, name)
  AudioServer.set_bus_send(index, "Master")
 AudioServer.set_bus_mute(index, level <= 0)
 AudioServer.set_bus_volume_db(index, linear_to_db(level / 10.0) if level > 0 else -80.0)

static func kazakh() -> bool:
 return language == "kk"

## Picks the Kazakh or Russian line.
static func tr2(kk: String, ru: String) -> String:
 return kk if language == "kk" else ru

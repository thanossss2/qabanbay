extends SceneTree
## Bakes every chapter I flora sprite into res://art/flora_baked so the game
## (and the web build) never paints them at runtime. Run after changing
## scripts/pixel_flora.gd, then bump CACHE_VERSION there and re-import:
##   godot --headless --path . -s tools/bake_flora.gd
##   godot --headless --path . --import

func _initialize() -> void:
 call_deferred("run")

func run() -> void:
 var flora = load("res://scripts/pixel_flora.gd")
 var dir: String = flora.BUNDLE_DIR
 DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
 for file in DirAccess.get_files_at(dir):
  DirAccess.remove_absolute(dir.path_join(file))
 flora.cache_dir = dir
 var level = load("res://scenes/main.tscn").instantiate()
 root.add_child(level)
 print("Baked flora sprites: ", flora._baked.size())
 quit()

extends SceneTree
## Saves a screenshot of any scene after it settles.
## Usage: godot --path . -s tools/capture_scene.gd -- <scene path> <out png> [seconds] [keys...]
## Keys are pressed one per 0.4 s after the wait, e.g. "Down" "Enter".

func _initialize() -> void:
 call_deferred("run")

func run() -> void:
 var args := OS.get_cmdline_user_args()
 var scene: PackedScene = load(args[0])
 var out: String = args[1]
 var wait := float(args[2]) if args.size() > 2 else 1.5
 root.add_child(scene.instantiate())
 await create_timer(wait).timeout
 for i in range(3, args.size()):
  var key := OS.find_keycode_from_string(args[i])
  for pressed in [true, false]:
   var event := InputEventKey.new()
   event.keycode = key
   event.physical_keycode = key
   event.pressed = pressed
   root.push_input(event)
   await process_frame
  await create_timer(0.4).timeout
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png(out)
 quit()

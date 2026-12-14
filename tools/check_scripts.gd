extends SceneTree
## Loads scripts given after "--" and exits; parse errors print to the console.
func _initialize() -> void:
 for path in OS.get_cmdline_user_args():
  var s = load(path)
  print(path, " -> ", "OK" if s != null and s.can_instantiate() else "FAILED")
 quit()

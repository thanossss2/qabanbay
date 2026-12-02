extends SceneTree
const Presentation = preload("res://scripts/chapter_presentation.gd")
const Chapters = preload("res://scripts/chapter_data.gd")
const Kazakh = preload("res://scripts/kazakh.gd")
var checks := 0
var failures := 0

func check(ok: bool, message: String) -> void:
 checks += 1
 if not ok:
  failures += 1
  push_error(message)

func _initialize() -> void:
 call_deferred("run")

func run() -> void:
 for number in range(1,6):
  var cover = Presentation.new()
  root.add_child(cover)
  cover.configure(number,Chapters.stage(number),false,"")
  check(cover.get_node("StartButton") is Button,"Chapter %d has primary button" % number)
  check(cover.find_children("*","Button",true,false).size()==1,"Chapter %d has a single action" % number)
  # Chapter I is presented in Kazakh.
  var kk := func(text: String) -> String: return Kazakh.t(text) if number == 1 else text
  check(cover.chapter == number and cover.title_label.text == kk.call(Chapters.CHAPTERS[number-1].title).to_upper(),"Chapter %d has unique title" % number)
  check(cover.hook_label.text == kk.call(Chapters.CHAPTERS[number-1].hook),"Chapter %d has unique story hook" % number)
  check(cover.status_label.text.is_empty() and cover.start_button.text==kk.call("Продолжить"),"Chapter %d fresh status" % number)
  check(cover.start_button.position.y+cover.start_button.size.y<=720,"Chapter %d action fits viewport" % number)
  cover.configure(number,Chapters.stage(number),true,"1:23")
  check(cover.status_label.text.contains("1:23") and cover.start_button.text==kk.call("Продолжить"),"Chapter %d replay status" % number)
  var callbacks := {"start":false,"map":false}
  cover.start_requested.connect(func(): callbacks.start=true)
  cover.start_button.pressed.emit()
  check(callbacks.start,"Chapter %d callbacks work" % number)
  cover.free()
 print("Chapter presentation: %d checks, %d failures" % [checks,failures])
 quit(1 if failures else 0)

extends Control

const RADIUS := 57.0
var owner_id := -1
var displacement := Vector2.ZERO

func release() -> void:
 owner_id = -1
 displacement = Vector2.ZERO
 queue_redraw()

func track(index: int, point: Vector2, pressed: bool, starting: bool) -> bool:
 var offset := point - get_global_rect().get_center()
 if starting and owner_id == -1 and offset.length() <= size.x * 0.52:
  owner_id = index
 if owner_id != index: return false
 if pressed:
  displacement = (offset / RADIUS).limit_length(1.0)
  queue_redraw()
 else:
  release()
 return true

func _draw() -> void:
 # Pixel-art stick on the same ×2 grid as the menu.
 var UI = preload("res://scripts/ui/pixel_ui.gd")
 var p := (size * 0.25).floor()
 draw_set_transform(Vector2.ZERO, 0.0, Vector2(2, 2))
 UI.disc(self, p, 36, Color(0.07, 0.06, 0.1, 0.55))
 UI.ring(self, p, 36, UI.INK, 1)
 UI.ring(self, p, 35, Color(UI.GOLD, 0.8), 1)
 var chevron := ["X...", "XX..", ".XX.", "..XX", ".XX.", "XX..", "X..."]
 UI.bitmap(self, p + Vector2(24, -3), chevron, Color(UI.WOOL, 0.8))
 UI.bitmap(self, p + Vector2(-28, -3), chevron, Color(UI.WOOL, 0.8), 1, true)
 var thumb := (p + displacement * 21.0).floor()
 UI.disc(self, thumb + Vector2(0, 2), 13, Color(0, 0, 0, 0.4))
 UI.disc(self, thumb, 13, UI.INK)
 UI.disc(self, thumb, 12, UI.GOLD)
 UI.disc(self, thumb, 10, UI.FELT if owner_id != -1 else UI.INDIGO)
 UI.bitmap(self, thumb - Vector2(2, 2), ["..X..", ".XXX.", "XXXXX", ".XXX.", "..X.."], UI.GOLD)
 draw_set_transform(Vector2.ZERO)

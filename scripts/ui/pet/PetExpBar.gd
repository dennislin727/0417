extends Control

const _PetProgression := preload("res://scripts/progression/PetProgression.gd")

enum DisplayMode { STAR_ROW, PET_LEVEL }

var _mode: DisplayMode = DisplayMode.PET_LEVEL
var _star: int = 1
var _pet_level: int = 1
var _pet_exp: int = 0
var _pet_exp_to_next: int = 1


func set_star_level(star: int) -> void:
	_mode = DisplayMode.STAR_ROW
	_star = clampi(star, 1, 5)
	queue_redraw()


## 寵物戰鬥等級經驗條（藍→金，§9.8）；exp_to_next 為 0 表示已滿級
func set_pet_level_progress(level: int, exp_in_level: int, exp_to_next: int) -> void:
	_mode = DisplayMode.PET_LEVEL
	_pet_level = clampi(level, 1, _PetProgression.MAX_PET_LEVEL)
	_pet_exp = maxi(0, exp_in_level)
	_pet_exp_to_next = maxi(0, exp_to_next)
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(r, Color(0.06, 0.08, 0.12, 1.0))
	var ratio: float = 0.0
	if _mode == DisplayMode.STAR_ROW:
		ratio = float(_star) / 5.0
	else:
		if _pet_level >= _PetProgression.MAX_PET_LEVEL or _pet_exp_to_next <= 0:
			ratio = 1.0
		else:
			ratio = clampf(float(_pet_exp) / float(_pet_exp_to_next), 0.0, 1.0)
	var fill := Rect2(r.position + Vector2(2, 2), Vector2((r.size.x - 4.0) * ratio, r.size.y - 4.0))
	var steps: int = maxi(1, int(ceil(fill.size.x)))
	for i in range(steps):
		var t: float = 0.0
		if steps > 1:
			t = float(i) / float(steps - 1)
		var c: Color = Color(0.25, 0.55, 1.0, 1.0).lerp(Color(1.0, 0.82, 0.35, 1.0), t)
		var x0: float = fill.position.x + (float(i) / float(steps)) * fill.size.x
		var x1: float = fill.position.x + (float(i + 1) / float(steps)) * fill.size.x
		draw_rect(Rect2(Vector2(x0, fill.position.y), Vector2(x1 - x0, fill.size.y)), c)

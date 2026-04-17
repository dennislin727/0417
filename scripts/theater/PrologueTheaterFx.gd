extends RefCounted
class_name PrologueTheaterFx

## 序章劇場：嘟嘟 `SpriteFrames`。`scratch` 為完整一條動畫；`go`／`roll`／`bark` 優先讀子目錄，缺則自 `scratch` 圖列切段 fallback。

const DOODOO_ROOT := "res://assets/npc/doodoo"

const LIGHTBALL_FRAME_PATHS: PackedStringArray = [
	"res://assets/ui/lightball/frame0000.png",
	"res://assets/ui/lightball/frame0001.png",
	"res://assets/ui/lightball/frame0002.png",
]
## 與家園收成光球共用；調整時兩處動畫節奏一致。
const LIGHTBALL_FRAME_SEC := 0.5


static func build_doodoo_sprite_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	_add_anim_from_subdir(sf, "idle", "idle", 28)
	_add_anim_from_subdir(sf, "trans", "trans", 10)
	var scratch_paths := _collect_pngs_sorted(DOODOO_ROOT.path_join("scratch"))
	_add_anim_from_subdir(sf, "scratch", "scratch", 48)
	_add_anim_from_subdir(sf, "go", "go", 16)
	_add_anim_from_subdir(sf, "roll", "roll", 16)
	_add_anim_from_subdir(sf, "bark", "bark", 12)
	if not sf.has_animation("go"):
		_fill_from_scratch_segment(sf, "go", scratch_paths, 0, maxi(1, int(scratch_paths.size() / 3.0)))
	if not sf.has_animation("roll"):
		var a: int = int(scratch_paths.size() / 3.0)
		var b: int = int((scratch_paths.size() * 2) / 3.0)
		_fill_from_scratch_segment(sf, "roll", scratch_paths, a, maxi(a + 1, b))
	if not sf.has_animation("bark"):
		var c: int = int((scratch_paths.size() * 2) / 3.0)
		_fill_from_scratch_segment(sf, "bark", scratch_paths, c, scratch_paths.size())
	if sf.has_animation("idle"):
		sf.set_animation_speed("idle", 10.0)
	if sf.has_animation("go"):
		sf.set_animation_speed("go", 14.0)
	if sf.has_animation("roll"):
		sf.set_animation_speed("roll", 12.0)
	if sf.has_animation("scratch"):
		sf.set_animation_speed("scratch", 12.0)
	if sf.has_animation("bark"):
		sf.set_animation_speed("bark", 18.0)
	if sf.has_animation("trans"):
		sf.set_animation_speed("trans", 14.0)
	for anim_name in ["go", "scratch", "roll", "bark", "trans"]:
		if sf.has_animation(anim_name):
			sf.set_animation_loop(anim_name, false)
	return sf


static func _fill_from_scratch_segment(sf: SpriteFrames, anim_name: String, all_scratch: PackedStringArray, from_i: int, to_i: int) -> void:
	if all_scratch.is_empty():
		return
	var end_i: int = mini(to_i, all_scratch.size())
	if from_i >= end_i:
		return
	if sf.has_animation(anim_name):
		sf.remove_animation(anim_name)
	sf.add_animation(anim_name)
	for i in range(from_i, end_i):
		var p: String = all_scratch[i]
		if not ResourceLoader.exists(p):
			continue
		var tex: Texture2D = load(p) as Texture2D
		if tex != null:
			sf.add_frame(anim_name, tex)


static func _add_anim_from_subdir(sf: SpriteFrames, anim_name: String, sub: String, max_frames: int) -> void:
	var folder: String = DOODOO_ROOT.path_join(sub)
	var paths := _collect_pngs_sorted(folder)
	if paths.is_empty():
		return
	if sf.has_animation(anim_name):
		sf.remove_animation(anim_name)
	sf.add_animation(anim_name)
	var count: int = mini(paths.size(), max_frames)
	for i in count:
		var p: String = paths[i]
		if not ResourceLoader.exists(p):
			continue
		var tex: Texture2D = load(p) as Texture2D
		if tex == null:
			continue
		sf.add_frame(anim_name, tex)


static func _collect_pngs_sorted(folder: String) -> PackedStringArray:
	var names: Array[String] = []
	if DirAccess.open(folder) == null:
		return PackedStringArray()
	var da := DirAccess.open(folder)
	da.list_dir_begin()
	var n: String = da.get_next()
	while n != "":
		if not da.current_is_dir() and n.ends_with(".png") and not n.ends_with(".import"):
			names.append(folder.path_join(n))
		n = da.get_next()
	da.list_dir_end()
	names.sort()
	var packed := PackedStringArray()
	for s in names:
		packed.append(s)
	return packed


static func load_lightball_texture() -> Texture2D:
	if LIGHTBALL_FRAME_PATHS.is_empty():
		return null
	var p: String = LIGHTBALL_FRAME_PATHS[0]
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	return null


static func build_lightball_animated_sprite(frame_duration_sec: float) -> AnimatedSprite2D:
	var anim_spr := AnimatedSprite2D.new()
	anim_spr.centered = true
	var sf := SpriteFrames.new()
	var anim_name := "fly"
	sf.add_animation(anim_name)
	sf.set_animation_loop(anim_name, true)
	var added := 0
	for p in LIGHTBALL_FRAME_PATHS:
		if not ResourceLoader.exists(p):
			continue
		var tex: Texture2D = load(p) as Texture2D
		if tex != null:
			sf.add_frame(anim_name, tex, frame_duration_sec)
			added += 1
	if added == 0:
		anim_spr.queue_free()
		return null
	anim_spr.sprite_frames = sf
	anim_spr.play(anim_name)
	return anim_spr

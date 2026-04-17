extends Button


func setup(entry: Dictionary) -> void:
	var form_id: String = String(entry.get("form_id", ""))
	var star: int = clampi(int(entry.get("star_level", 1)), 1, 5)
	var level_lbl: Label = get_node_or_null("Margin/Content/StarLabel") as Label
	if level_lbl != null:
		level_lbl.text = "★%d" % star
	var tex_rect: TextureRect = get_node_or_null("Margin/Content/Icon") as TextureRect
	if tex_rect == null:
		return
	tex_rect.texture = null
	var path := "res://data/pets/%s.tres" % form_id
	if not ResourceLoader.exists(path):
		return
	var res: Resource = load(path)
	if res is PetResource:
		var pet: PetResource = res as PetResource
		if not pet.sprite_frames_path.is_empty():
			var sf: Resource = load(pet.sprite_frames_path)
			if sf is SpriteFrames:
				var frames: SpriteFrames = sf as SpriteFrames
				var tex: Texture2D = null
				if frames.has_animation("idle") and frames.get_frame_count("idle") > 0:
					tex = frames.get_frame_texture("idle", 0)
				elif frames.get_frame_count("default") > 0:
					tex = frames.get_frame_texture("default", 0)
				tex_rect.texture = tex

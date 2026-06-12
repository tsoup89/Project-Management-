class_name SpriteLib
extends RefCounted
## Helpers for slicing the generated sprite sheets (horizontal strips of
## fixed-width frames — see assets/sprites/MANIFEST.md) into SpriteFrames.


static func strip(path: String, frame_w: int, frame_h: int) -> Array[Texture2D]:
	var tex: Texture2D = load(path)
	var out: Array[Texture2D] = []
	@warning_ignore("integer_division")
	var count := tex.get_width() / frame_w
	for i in count:
		var at := AtlasTexture.new()
		at.atlas = tex
		at.region = Rect2(i * frame_w, 0, frame_w, frame_h)
		out.append(at)
	return out


## anims: { "name": { "frames": [indices], "fps": float, "loop": bool } }
static func make_frames(path: String, frame_w: int, frame_h: int, anims: Dictionary) -> SpriteFrames:
	var texs := strip(path, frame_w, frame_h)
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for anim_name: String in anims:
		var a: Dictionary = anims[anim_name]
		sf.add_animation(anim_name)
		sf.set_animation_speed(anim_name, a.get("fps", 6.0))
		sf.set_animation_loop(anim_name, a.get("loop", true))
		for i: int in a.frames:
			sf.add_frame(anim_name, texs[i])
	return sf


static func tex(path: String) -> Texture2D:
	return load(path)

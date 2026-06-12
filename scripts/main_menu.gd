extends Control
## Title screen. Gamepad-first: focus starts on START, A selects.

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("1a1c2c")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 8)
	add_child(vbox)

	var ham := TextureRect.new()
	ham.texture = SpriteLib.tex("res://assets/sprites/ham.png")
	ham.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ham.custom_minimum_size = Vector2(0, 28)
	vbox.add_child(ham)

	var title := Label.new()
	title.text = "The Adventures of\nLINNY JENKINS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("73eff7"))
	vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "a love story, with head-stomping"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", Color("566c86"))
	vbox.add_child(subtitle)

	vbox.add_child(_spacer(14))

	var start := _button("START")
	start.pressed.connect(_on_start)
	vbox.add_child(start)

	if GameState.max_level_unlocked > 1:
		var levels := HBoxContainer.new()
		levels.alignment = BoxContainer.ALIGNMENT_CENTER
		levels.add_theme_constant_override("separation", 6)
		vbox.add_child(levels)
		for i in range(1, SceneRouter.LEVELS.size() + 1):
			var b := _button("CH %d" % i)
			b.disabled = i > GameState.max_level_unlocked
			var level_index := i
			b.pressed.connect(func() -> void:
				GameState.reset_run()
				SceneRouter.start_level(level_index))
			levels.add_child(b)

	var quit := _button("QUIT")
	quit.pressed.connect(func() -> void: get_tree().quit())
	vbox.add_child(quit)

	var hint := Label.new()
	hint.text = "A — jump      X/B — run      stomp heads, bonk boxes, claim the HAM"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.position.y -= 28
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color("566c86"))
	add_child(hint)

	start.grab_focus()

	if GameState.smoke_mode and not SceneRouter.smoke_started:
		SceneRouter.run_smoke.call_deferred()


func _on_start() -> void:
	GameState.reset_run()
	SceneRouter.start_level(1)


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(140, 28)
	return b


func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

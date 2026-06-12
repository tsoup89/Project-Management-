class_name Hud
extends CanvasLayer
## In-game overlay: lives, score, current power-up, HANGRY countdown.

var _hearts: HBoxContainer
var _score_label: Label
var _form_icon: TextureRect
var _hangry_bar: ProgressBar
var _player: Player


func _ready() -> void:
	layer = 10
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_top", 6)
	margin.add_theme_constant_override("margin_right", 8)
	add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	margin.add_child(row)

	_hearts = HBoxContainer.new()
	_hearts.add_theme_constant_override("separation", 2)
	row.add_child(_hearts)

	_score_label = Label.new()
	_score_label.add_theme_font_size_override("font_size", 12)
	row.add_child(_score_label)

	_form_icon = TextureRect.new()
	_form_icon.stretch_mode = TextureRect.STRETCH_KEEP
	row.add_child(_form_icon)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	_hangry_bar = ProgressBar.new()
	_hangry_bar.custom_minimum_size = Vector2(90, 10)
	_hangry_bar.show_percentage = false
	_hangry_bar.max_value = Player.HANGRY_TIME
	_hangry_bar.modulate = Color("b13e53")
	_hangry_bar.visible = false
	row.add_child(_hangry_bar)

	GameState.lives_changed.connect(func(_n: int) -> void: _refresh_hearts())
	GameState.score_changed.connect(func(_n: int) -> void: _refresh_score())
	GameState.form_changed.connect(func(_f: int) -> void: _refresh_form())
	_refresh_hearts()
	_refresh_score()
	_refresh_form()


func bind_player(p: Player) -> void:
	_player = p


func _process(_delta: float) -> void:
	var show_bar := _player != null and is_instance_valid(_player) and _player.hangry
	_hangry_bar.visible = show_bar
	if show_bar:
		_hangry_bar.value = _player.hangry_left


func _refresh_hearts() -> void:
	for child in _hearts.get_children():
		child.queue_free()
	var heart_tex := SpriteLib.tex("res://assets/sprites/heart.png")
	for i in mini(GameState.lives, 6):
		var tr := TextureRect.new()
		tr.texture = heart_tex
		tr.stretch_mode = TextureRect.STRETCH_KEEP
		_hearts.add_child(tr)


func _refresh_score() -> void:
	_score_label.text = "SCORE %06d" % GameState.score


func _refresh_form() -> void:
	match GameState.form:
		GameState.Form.GIRAFFE:
			_form_icon.texture = SpriteLib.tex("res://assets/sprites/pickup_giraffe.png")
		GameState.Form.LIZARD:
			_form_icon.texture = SpriteLib.tex("res://assets/sprites/pickup_lizard.png")
		_:
			_form_icon.texture = null

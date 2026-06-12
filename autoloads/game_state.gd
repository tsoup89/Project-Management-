extends Node
## Global run state: lives, score, power-up form, level unlocks, input map.
## Registered as the "GameState" autoload.

enum Form { NONE, GIRAFFE, LIZARD }

signal lives_changed(lives: int)
signal score_changed(score: int)
signal form_changed(form: int)

const SAVE_PATH := "user://save.cfg"
const START_LIVES := 3

var lives: int = START_LIVES
var score: int = 0
var current_level: int = 1
var max_level_unlocked: int = 1
## Set on the command line (-- --smoke) so interstitials auto-skip during headless tests.
var smoke_mode: bool = false
## Mid-level respawn: which level the checkpoint belongs to (0 = none) and where.
var checkpoint_level: int = 0
var checkpoint_pos := Vector2.ZERO

var form: int = Form.NONE:
	set(value):
		form = value
		form_changed.emit(form)


func _ready() -> void:
	smoke_mode = "--smoke" in OS.get_cmdline_user_args()
	if smoke_mode:
		printerr("SMOKE: GameState ready, args=%s" % str(OS.get_cmdline_user_args()))
	_setup_input()
	_load_save()


func reset_run() -> void:
	lives = START_LIVES
	score = 0
	form = Form.NONE
	current_level = 1
	clear_checkpoint()
	lives_changed.emit(lives)
	score_changed.emit(score)


func add_score(amount: int) -> void:
	score += amount
	score_changed.emit(score)


## Removes a life. Returns true when the run is over.
func lose_life() -> bool:
	lives -= 1
	lives_changed.emit(lives)
	return lives <= 0


func set_checkpoint(level_index: int, pos: Vector2) -> void:
	checkpoint_level = level_index
	checkpoint_pos = pos


func clear_checkpoint() -> void:
	checkpoint_level = 0


func unlock_level(index: int) -> void:
	if index > max_level_unlocked:
		max_level_unlocked = index
		_save()


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "max_level_unlocked", max_level_unlocked)
	cfg.save(SAVE_PATH)


func _load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		max_level_unlocked = int(cfg.get_value("progress", "max_level_unlocked", 1))


# --- Input map (registered in code so the whole project stays text-reviewable) ---

func _setup_input() -> void:
	_action("move_left", [_key(KEY_A), _key(KEY_LEFT), _btn(JOY_BUTTON_DPAD_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0)])
	_action("move_right", [_key(KEY_D), _key(KEY_RIGHT), _btn(JOY_BUTTON_DPAD_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0)])
	_action("move_up", [_key(KEY_W), _key(KEY_UP), _btn(JOY_BUTTON_DPAD_UP), _axis(JOY_AXIS_LEFT_Y, -1.0)])
	_action("move_down", [_key(KEY_S), _key(KEY_DOWN), _btn(JOY_BUTTON_DPAD_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0)])
	_action("jump", [_key(KEY_SPACE), _key(KEY_Z), _btn(JOY_BUTTON_A)])
	_action("run", [_key(KEY_SHIFT), _key(KEY_X), _btn(JOY_BUTTON_X), _btn(JOY_BUTTON_B)])
	_action("attack", [_key(KEY_C), _key(KEY_F), _btn(JOY_BUTTON_Y)])
	_action("pause", [_key(KEY_ESCAPE), _btn(JOY_BUTTON_START)])


func _action(name: String, events: Array) -> void:
	if not InputMap.has_action(name):
		InputMap.add_action(name, 0.3)
	for ev in events:
		InputMap.action_add_event(name, ev)


func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	return ev


func _btn(button: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.device = -1
	ev.button_index = button
	return ev


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.device = -1
	ev.axis = axis
	ev.axis_value = value
	return ev

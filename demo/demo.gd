extends Control
## A small ship steered with a TouchPad. The stick moves it, FIRE shoots, DASH doubles the speed while
## held. The arrow keys, Space and Shift do the same through the same InputMap actions.
## On a computer, play it with the mouse.

const BACK := Color("#1d2433")
const GRID := Color("#273044")
const HULL := Color("#f2eee4")
const SHOT := Color("#ffc857")
const SPEED := 220.0

var pad: TouchPad
var ship := Vector2(480, 240)
var facing := Vector2.UP
var shots: Array[Dictionary] = []


func _ready() -> void:
	for a: Array in [["left", KEY_LEFT], ["right", KEY_RIGHT], ["up", KEY_UP], ["down", KEY_DOWN],
			["fire", KEY_SPACE], ["dash", KEY_SHIFT]]:
		var key := InputEventKey.new()
		key.keycode = a[1]
		InputMap.add_action(a[0], 0.0)
		InputMap.action_add_event(a[0], key)

	pad = TouchPad.new()
	pad.show_mode = TouchPad.Show.ALWAYS        # AUTO, the default, hides it on a computer
	add_child(pad)
	pad.layout_pad(["FIRE", "DASH"], [Color("e85a3a"), Color("3a9ae8")], 2.2, 3.2)
	pad.bind_actions({"FIRE": "fire", "DASH": "dash",
			"stick": {"left": "left", "right": "right", "up": "up", "down": "down"}})


func _process(delta: float) -> void:
	var move := Input.get_vector("left", "right", "up", "down", 0.0)
	if move != Vector2.ZERO:
		facing = move.normalized()
	ship += move * SPEED * (2.0 if Input.is_action_pressed("dash") else 1.0) * delta
	ship = ship.posmodv(size)
	if Input.is_action_just_pressed("fire"):
		shots.append({"at": ship + facing * 22.0, "way": facing})
	for s in shots:
		s["at"] += s["way"] * 520.0 * delta
	shots = shots.filter(func(s: Dictionary) -> bool: return Rect2(Vector2.ZERO, size).has_point(s["at"]))
	pad.next_frame()
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	for x in range(0, int(size.x), 60):
		draw_line(Vector2(x, 0), Vector2(x, size.y), GRID)
	for y in range(0, int(size.y), 60):
		draw_line(Vector2(0, y), Vector2(size.x, y), GRID)
	for s in shots:
		draw_circle(s["at"], 4.0, SHOT, true, -1.0, true)
	var side := facing.orthogonal()
	draw_colored_polygon([ship + facing * 22.0, ship - facing * 14.0 + side * 14.0, ship - facing * 7.0,
			ship - facing * 14.0 - side * 14.0], HULL)
	var v := pad.stick.vector()
	draw_string(get_theme_default_font(), Vector2(24, 36), "stick %+.2f, %+.2f    fingers %d" % [v.x, v.y, pad.finger_count()],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#a8b0c0"))

extends RefCounted
## The base of a test file: tests/test_*.gd extends this and does its checks in run().
## A failed check prints "    FAIL  [section] what"; the runner (tests/run.gd) sums them.
## run() must end with `finished = true`: a script error stops a function where it was, and the
## runner fails a test that never reached its end.

var passed := 0
var failed := 0
var finished := false
var _section := ""


func run() -> void:
	finished = true


func section(title: String) -> void:
	_section = title
	print("  · %s" % title)


func check(ok: bool, what: String) -> bool:
	if ok:
		passed += 1
	else:
		failed += 1
		print("    FAIL  %s%s" % [("[%s] " % _section) if _section != "" else "", what])
	return ok


func eq(actual: Variant, expected: Variant, what: String) -> bool:
	return check(actual == expected, "%s: %s, expected %s" % [what, actual, expected])


func near(actual: float, expected: float, what: String, within := 0.001) -> bool:
	return check(absf(actual - expected) <= within, "%s: %s, expected %s" % [what, actual, expected])


var tree: SceneTree:
	get: return Engine.get_main_loop() as SceneTree


## Lets `n` whole frames run. process_frame is sent before the nodes' _process, hence one more.
func frames(n: int) -> void:
	for i in n + 1:
		await tree.process_frame


func touch(finger: int, at: Vector2, down: bool) -> InputEventScreenTouch:
	var e := InputEventScreenTouch.new()
	e.index = finger
	e.position = at
	e.pressed = down
	return e


func drag(finger: int, at: Vector2) -> InputEventScreenDrag:
	var e := InputEventScreenDrag.new()
	e.index = finger
	e.position = at
	return e


func click(at: Vector2, down: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.position = at
	e.pressed = down
	return e

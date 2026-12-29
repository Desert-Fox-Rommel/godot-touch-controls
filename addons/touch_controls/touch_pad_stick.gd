class_name TouchPadStick
extends RefCounted
## A virtual stick's state and arithmetic. It draws nothing and reads no input; TouchPad does both,
## so every rule here can be tested without a screen. Directions have y pointing DOWN, as on screen.
##
## * It floats: the stick centres where the thumb lands. A stick in a fixed place has to be found,
##   and finding it means looking away from the game. Set `fixed` to keep it at `home` instead.
## * The centre is pulled in from the edges of clamp_rect, so that a full lean fits in every
##   direction. Without this a thumb that lands near the bottom of the screen cannot pull down.
## * A thumb that runs far past the rim drags the centre after it, so that turning back takes effect
##   at once however far the thumb has drifted.
## * Below the dead zone the output is zero. From there to the rim it rises smoothly from 0 to 1,
##   with no jump where the dead zone ends.

## The lean that counts as full, in the TouchPad's units.
var radius := 44.0
## The lean below which the stick reads zero. A very small one lets thumb wobble swing the direction.
var dead_zone := 12.0
## True: the centre is always `home`.
var fixed := false
## Where the idle stick is drawn, and the centre of a fixed one.
var home := Vector2.ZERO
## Where a touch takes the stick. An empty rect means anywhere.
var zone := Rect2()
## The centre is kept radius + margin inside this. An empty rect turns that off.
var clamp_rect := Rect2()
var margin := 8.0
## The centre trails a thumb that is further than follow x radius away. 0 turns that off.
var follow := 1.6
## Above 1, small leans give less and a full lean still gives 1.
var curve := 1.0
## True: it can still be held and is drawn grey, but reads zero.
var locked := false

## The finger holding it, or -1.
var finger := -1
var centre := Vector2.ZERO
## Where the thumb is.
var at := Vector2.ZERO


func active() -> bool:
	return finger != -1


## Whether a touch at `p` is in the stick's zone.
func takes(p: Vector2) -> bool:
	return zone.size == Vector2.ZERO or zone.has_point(p)


func begin(p_finger: int, p: Vector2) -> void:
	finger = p_finger
	centre = home if fixed else clamp_anchor(p)
	at = p


func move(p: Vector2) -> void:
	at = p
	if follow > 0.0 and not fixed:
		var v := at - centre
		if v.length() > radius * follow:
			centre = at - v.normalized() * radius * follow


func end() -> void:
	finger = -1
	at = centre


## The centre a floating stick takes when the thumb lands at `p`.
func clamp_anchor(p: Vector2) -> Vector2:
	if clamp_rect.size == Vector2.ZERO:
		return p
	var pad := radius + margin
	var r := clamp_rect
	var x := clampf(p.x, r.position.x + pad, r.end.x - pad) if r.size.x > pad * 2.0 else r.get_center().x
	var y := clampf(p.y, r.position.y + pad, r.end.y - pad) if r.size.y > pad * 2.0 else r.get_center().y
	return Vector2(x, y)


## The thumb's offset from the centre, unshaped. Not affected by `locked`.
func raw() -> Vector2:
	return at - centre if active() else Vector2.ZERO


## The analog output, no longer than 1. Zero when idle or locked.
func vector() -> Vector2:
	if not active() or locked:
		return Vector2.ZERO
	return shape(raw(), radius, dead_zone, curve)


## How far the stick leans, 0 to 1.
func strength() -> float:
	return vector().length()


## Whether the thumb is further out than k x radius: a sprint past the rim, for instance. With
## `follow` on, the thumb is never further out than follow x radius, so keep k below that.
func beyond(k: float) -> bool:
	return active() and not locked and raw().length() > radius * k


## Eight ways: x and y are each -1, 0 or 1. Zero inside the dead zone.
func direction8() -> Vector2i:
	if not active() or locked:
		return Vector2i.ZERO
	return sector8(raw(), dead_zone)


## Four ways: the stronger axis. Zero inside the dead zone.
func direction4() -> Vector2i:
	var d := direction8()
	if d.x != 0 and d.y != 0:
		var r := raw()
		return Vector2i(d.x, 0) if absf(r.x) >= absf(r.y) else Vector2i(0, d.y)
	return d


## Where to draw the knob: under the thumb, but held inside the ring.
func knob() -> Vector2:
	if not active():
		return home
	return centre + raw().limit_length(radius)


## The shaping behind vector(): offset `d` through a dead zone, a remap to 0..1 and a curve.
static func shape(d: Vector2, p_radius: float, p_dead: float, p_curve := 1.0) -> Vector2:
	var mag := d.length()
	if mag < p_dead or mag <= 0.0:
		return Vector2.ZERO
	var k := clampf((minf(mag, p_radius) - p_dead) / maxf(0.0001, p_radius - p_dead), 0.0, 1.0)
	if p_curve != 1.0:
		k = pow(k, p_curve)
	return d / mag * k


## The 45-degree sector behind direction8().
static func sector8(d: Vector2, p_dead: float) -> Vector2i:
	if d.length() < p_dead or d == Vector2.ZERO:
		return Vector2i.ZERO
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1),
			Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
	return dirs[int(roundf(fposmod(d.angle(), TAU) / (PI / 4.0))) % 8]

class_name TouchPadScreen
extends RefCounted
## What a layout needs to know about the screen: its safe area, how big a centimetre is, how low a
## thumb control may sit, and whether this is a touch device at all. Everything is static.
##
## * Sizes are physical, so that a button is as big under the thumb on a high-density phone as on a
##   cheap one. See px_per_cm() for how good the figure is on each platform.
## * Thumb controls keep off the bottom edge even when the safe area reaches it: a swipe from there
##   belongs to the system.
## * A touch device is chosen by platform, never by window shape. A narrow desktop window is still
##   a desktop.
## * Headless, there is no screen. The numbers are then fixed (96 dpi, one pixel per unit), or a
##   pretend phone's: see emulate().

## The least space under thumb controls.
static var thumb_floor_cm := 0.35
## At most this much of an Android navigation bar's height is added to it.
static var thumb_floor_max_cm := 0.6
## True: a native build measures a centimetre the way its platform's browser would (96 css px to
## the inch), so that sizes tuned in a mobile browser look the same in the app.
static var css_cm := false
## True: touch_first() says yes. For trying the touch layout on a computer.
static var force_touch := false

static var _override := Rect2()
static var _emu := {}
static var _insets := Vector4.ZERO
static var _insets_at := -1000000
static var _coarse := -1


## A phone or a tablet, in an app or in its browser. On the web the reported platform is not
## enough: an iPad says it is a Mac, and "request desktop site" hides a phone. So a page whose
## primary pointer is a finger counts too. A touch laptop's primary pointer is its trackpad, so it
## does not. Also true with force_touch, or when the game is run with "-- --touch-controls".
static func touch_first() -> bool:
	if force_touch or OS.get_cmdline_user_args().has("--touch-controls"):
		return true
	if OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios"):
		return true
	return OS.has_feature("web") and _web_coarse_pointer()


## `x` centimetres in `vp`'s units.
static func cm(vp: Viewport, x: float) -> float:
	return x * px_per_cm() / device_scale(vp)


## `x` millimetres in `vp`'s units.
static func mm(vp: Viewport, x: float) -> float:
	return cm(vp, x * 0.1)


## Screen pixels to a centimetre. Native builds use the dpi the system reports. A browser reports
## none, so there it is the css centimetre (96 css px to the inch), which on a phone is only about
## 0.6 of a real one. A desktop that reports 72 dpi or less is taken as 96.
static func px_per_cm() -> float:
	if _headless():
		return float(_emu.get("px_per_cm", 96.0 / 2.54))
	var dpi := float(DisplayServer.screen_get_dpi())
	if OS.has_feature("web") or dpi <= 72.0:
		dpi = 96.0 * maxf(1.0, DisplayServer.screen_get_scale())
	elif css_cm:
		# What the platform's browser would call devicePixelRatio.
		var ratio := dpi / 160.0 if OS.has_feature("android") else DisplayServer.screen_get_scale()
		dpi = 96.0 * maxf(1.0, ratio)
	return dpi / 2.54


## Screen pixels to one of `vp`'s units: the window's stretch.
static func device_scale(vp: Viewport) -> float:
	if _headless():
		return float(_emu.get("device_scale", 1.0))
	var s := absf(vp.get_screen_transform().get_scale().x)
	return s if s > 0.0 else 1.0


## The viewport's size in its own units.
static func view_size(vp: Viewport) -> Vector2:
	if _headless() and _emu.has("view"):
		return _emu["view"] as Vector2
	return vp.get_visible_rect().size


## The part of `vp` clear of notches, rounded corners and system bars, in `vp`'s units.
static func safe_area(vp: Viewport) -> Rect2:
	var r := _safe_area_window(vp)
	if _headless():
		var k := device_scale(vp)
		return Rect2(r.position / k, r.size / k)
	return (vp.get_screen_transform().affine_inverse() * r).abs()


## Pretend the safe area is `r`, in WINDOW pixels. Rect2() goes back to asking the system.
static func override_safe_area(r: Rect2) -> void:
	_override = r


## The y below which no part of a thumb control should reach, in `vp`'s units.
static func thumb_bottom(vp: Viewport) -> float:
	var nav_cm := _android_nav_inset() / px_per_cm()
	var floor_cm := maxf(thumb_floor_cm, minf(nav_cm, thumb_floor_max_cm))
	return minf(safe_area(vp).end.y, view_size(vp).y - cm(vp, floor_cm))


## For headless tests: pretend to be a phone, so that a game's own layout can be checked at many
## screen sizes. Keys, all optional:
##   view          the viewport's size, in its units
##   device_scale  screen pixels to one unit
##   px_per_cm     screen pixels to a centimetre
##   nav_px        an Android navigation bar's height, in screen pixels
## emulate({}) stops. Does nothing outside a headless run. For a notch, override_safe_area().
static func emulate(spec: Dictionary) -> void:
	_emu = spec.duplicate()


static func _headless() -> bool:
	return DisplayServer.get_name() == "headless"


static func _safe_area_window(vp: Viewport) -> Rect2:
	if _override.size.x > 0.0:
		return _override
	if _headless():
		return Rect2(Vector2.ZERO, view_size(vp) * device_scale(vp))
	var win := Vector2(DisplayServer.window_get_size())
	if OS.has_feature("mobile"):
		var s := DisplayServer.get_display_safe_area()
		if s.size.x > 0 and s.size.y > 0:
			return Rect2(s)
	elif OS.has_feature("web"):
		var i := _web_insets()
		return Rect2(i.x, i.y, win.x - i.x - i.z, win.y - i.y - i.w)
	return Rect2(Vector2.ZERO, win)


## The page's env(safe-area-inset-*) as left, top, right, bottom in canvas pixels. All zero unless
## the page's viewport meta tag says viewport-fit=cover. Measured again after a quarter of a second,
## not once per window size: turning a phone from one landscape to the other moves the notch to the
## other side and leaves the size the same.
static func _web_insets() -> Vector4:
	var now := Time.get_ticks_msec()
	if now - _insets_at < 250:
		return _insets
	_insets_at = now
	var v: Variant = JavaScriptBridge.eval("""(function () {
		try {
			var p = document.getElementById('godot-touch-controls-insets');
			if (!p) {
				p = document.createElement('div'); p.id = 'godot-touch-controls-insets';
				p.style.cssText = 'position:fixed;left:0;top:0;width:0;height:0;visibility:hidden;pointer-events:none;' +
					'padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)';
				document.body.appendChild(p);
			}
			var s = getComputedStyle(p), c = document.querySelector('canvas');
			var k = (c && c.clientWidth > 0) ? c.width / c.clientWidth : (window.devicePixelRatio || 1);
			return [s.paddingLeft, s.paddingTop, s.paddingRight, s.paddingBottom].map(function (x) {
				return (parseFloat(x) || 0) * k;
			}).join(',');
		} catch (e) { return '0,0,0,0'; }
	})()""", true)
	var n := str(v).split_floats(",")
	_insets = Vector4(n[0], n[1], n[2], n[3]) if n.size() == 4 else Vector4.ZERO
	return _insets


## Whether the page's primary pointer is a finger (CSS `pointer: coarse`). Asked once.
static func _web_coarse_pointer() -> bool:
	if _coarse < 0:
		var v: Variant = JavaScriptBridge.eval(
				"(window.matchMedia && matchMedia('(pointer: coarse)').matches) ? 1 : 0", true)
		_coarse = 1 if (v is int or v is float) and float(v) != 0.0 else 0
	return _coarse == 1


## The height of Android's navigation bar in screen pixels, even while it is hidden. 0 elsewhere, or
## when it cannot be read: any step may answer null.
static func _android_nav_inset() -> float:
	if _headless():
		return float(_emu.get("nav_px", 0.0))
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return 0.0
	var on: Variant = Engine.get_singleton("AndroidRuntime")
	for step: String in ["getActivity", "getWindow", "getDecorView", "getRootWindowInsets", "getStableInsetBottom"]:
		on = (on as Object).call(step)
		if on == null:
			return 0.0
	return maxf(0.0, float(on)) if on is int or on is float else 0.0

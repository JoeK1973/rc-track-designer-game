## The resolution setting: what's offered, and what a window does with each.
##   godot --headless --path . --script res://tools/screen_size_test.gd
## Without --headless (and with --xr-mode off) it tries them on a real window as well, which flashes up for a few seconds.
extends SceneTree

const ScreenSize = preload("res://scripts/screen_size.gd")
var failed := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	failed += 0 if ok else 1


func _init() -> void:
	var wide := Vector2i(3440, 1440)
	var offered: Array = ScreenSize.choices(wide).map(func(c: Array) -> String: return c[0])
	_check(offered[0] == "" and ScreenSize.choices(wide)[0][1].begins_with("3440 × 1440"), "an ultrawide's own resolution is first")
	_check(not "3440x1440" in offered and not "3840x2160" in offered and "2560x1440" in offered and "1920x1080" in offered, "then those it has room for")
	_check(ScreenSize.choices(Vector2i(1366, 768)).size() == 2, "a small laptop's list is short")
	for bad: Variant in [null, 5.0, "", "x", "10x10", "99999x99999", "1920x1080x2", "axb"]:
		_check(ScreenSize.read(bad) == Vector2i.ZERO, "'%s' isn't a resolution" % [bad])
	_check(ScreenSize.chosen("1920x1080", wide) == Vector2i(1920, 1080), "one that fits is used")
	_check(ScreenSize.chosen("3840x2160", wide) == Vector2i.ZERO, "one from a bigger monitor isn't: this one's own is")
	_check(ScreenSize.chosen("3440x1440", wide) == Vector2i.ZERO, "and its own is its own, whichever way it's kept")
	_real.call_deferred()


func _real() -> void:
	if DisplayServer.get_name() != "headless":
		var own := ScreenSize.monitor()
		for each: Array in [["", true, own], ["1280x720", true, Vector2i(1280, 720)], ["1280x720", false, Vector2i(1280, 720)], ["", true, own], ["", false, Vector2i.ZERO]]:
			ScreenSize.apply(root, each[0], each[1], false)
			await create_timer(0.7).timeout
			var drawn := Vector2i(root.get_visible_rect().size)
			_check(drawn == each[2] or (each[2] == Vector2i.ZERO and drawn.x > own.x * 0.9), "%s, %s: drawn at %s, in a window of %s on a %s monitor" % [
				"its own" if each[0] == "" else each[0], "fullscreen" if each[1] else "in a window", drawn, DisplayServer.window_get_size(), own])
		ScreenSize.apply(root, "1280x720", true, true)
		await create_timer(0.3).timeout
		_check(root.content_scale_mode == Window.CONTENT_SCALE_MODE_DISABLED, "in the headset the picture isn't touched")
	print("All passed" if failed == 0 else "%d failed" % failed)
	quit(failed)

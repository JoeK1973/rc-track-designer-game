## The track designer in windows that are too short for its settings and the track: it scrolls to the rest.
##   godot --headless --path . -s res://tools/designer_fit_test.gd
extends SceneTree

var failed := 0


func _init() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		failed += 1


func _frames(n := 8) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await _frames(20)
	main._open_designer()
	var d = main.designer
	for window: Vector2i in [Vector2i(1920, 1080), Vector2i(1600, 900), Vector2i(1470, 830), Vector2i(1366, 650), Vector2i(1280, 600), Vector2i(1024, 768), Vector2i(1000, 1400)]:
		root.size = window
		d._settings.visible = false
		await _frames()
		var closed: Rect2 = d.canvas.get_global_rect()
		_check(d._page.get_v_scroll_bar().visible == false and closed.end.y < window.y, "%s: with the settings closed it all fits" % window)
		d._settings.visible = true
		await _frames()
		_check(d._page.scroll_vertical == 0 and d._settings.get_global_rect().position.y > 0.0, "the settings open in view")
		d._page.scroll_vertical = 99999
		await _frames()
		var open: Rect2 = d.canvas.get_global_rect()
		var last: Rect2 = d._picking.get_parent().get_parent().get_parent().get_global_rect()
		_check(open.end.y < window.y and last.end.y <= window.y and last.end.x <= window.x, "and it scrolls to all the rest")
		if d._page.get_v_scroll_bar().visible:
			_check(absf(open.size.y - closed.size.y) < 2.0 and open.position.y > 0.0, "where the track has as much room as with them closed")
	# The mouse wheel, over the settings.
	root.size = Vector2i(1470, 830)
	d._page.scroll_vertical = 0
	await _frames()
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.factor = 1.0
	wheel.position = d._settings.get_global_rect().position + Vector2(60, 60)
	wheel.global_position = wheel.position
	root.push_input(wheel)
	await _frames()
	_check(d._page.scroll_vertical > 0, "the mouse wheel scrolls it")
	d._settings.visible = false
	await _frames()
	d._settings.visible = true
	await _frames()
	_check(d._page.scroll_vertical == 0, "opening the settings goes back to the top")
	print("FAILED %d" % failed if failed else "All passed")
	quit(1 if failed else 0)

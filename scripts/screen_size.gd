## The monitor's resolution (Options, Graphics): "" is the monitor's own, which is what the game starts in until
## another's chosen (Joe, 2 Jan 2027), or "1920x1080" and so on.
## Fullscreen, the whole picture is drawn at that size and stretched to fill the monitor, with black bars where it's another
## shape: the monitor itself is never switched over. In a window, it's the size of the window.
## The headset has its own (VR resolution), and triple screens always fill all three.
extends RefCounted

## The usual ones, biggest first. Only those that the monitor has room for are offered.
const USUAL: Array[Vector2i] = [Vector2i(5120, 2160), Vector2i(5120, 1440), Vector2i(3840, 2160), Vector2i(3840, 1600), Vector2i(3440, 1440),
	Vector2i(2560, 1600), Vector2i(2560, 1440), Vector2i(2560, 1080), Vector2i(1920, 1200), Vector2i(1920, 1080), Vector2i(1680, 1050),
	Vector2i(1600, 900), Vector2i(1366, 768), Vector2i(1280, 720)]
const LEAST := Vector2i(1024, 576) # no smaller: the menus would be too small to read


static func monitor() -> Vector2i:
	return DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())


static func key(size: Vector2i) -> String:
	return "%dx%d" % [size.x, size.y]


## What "1920x1080" says (Vector2i.ZERO: nothing that makes sense).
static func read(v) -> Vector2i:
	if not v is String or v.get_slice_count("x") != 2:
		return Vector2i.ZERO
	var size := Vector2i(v.get_slice("x", 0).to_int(), v.get_slice("x", 1).to_int())
	return size if size.x >= LEAST.x and size.y >= LEAST.y and size.x <= 16384 and size.y <= 16384 else Vector2i.ZERO


## What's offered on a monitor: [[key, what it's called]], its own first.
static func choices(own: Vector2i) -> Array:
	var out := [["", "%d × %d (your monitor's)" % [own.x, own.y]]]
	for size in USUAL:
		if size != own and size.x <= own.x and size.y <= own.y:
			out.append([key(size), "%d × %d" % [size.x, size.y]])
	return out


## The one chosen, if this monitor has room for it (ZERO: the monitor's own).
static func chosen(wanted: String, own: Vector2i) -> Vector2i:
	var size := read(wanted)
	return Vector2i.ZERO if size == own or size.x > own.x or size.y > own.y else size


static func apply(window: Window, wanted: String, fullscreen: bool, in_vr: bool) -> void:
	var size := chosen(wanted, monitor())
	var drawn := size if fullscreen and not in_vr else Vector2i.ZERO
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED if drawn == Vector2i.ZERO else Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_size = drawn
	if fullscreen:
		_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	var room := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
	var frame := DisplayServer.window_get_size_with_decorations() - DisplayServer.window_get_size() if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED else Vector2i(16, 39)
	if size == Vector2i.ZERO or size.x + frame.x > room.size.x or size.y + frame.y > room.size.y:
		_mode(DisplayServer.WINDOW_MODE_MAXIMIZED) # (as near as a window gets to it)
		return
	_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(size)
	DisplayServer.window_set_position(room.position + (room.size - size - frame) / 2 + Vector2i(frame.x / 2, frame.y - frame.x / 2))


static func _mode(want: DisplayServer.WindowMode) -> void:
	if DisplayServer.window_get_mode() != want:
		DisplayServer.window_set_mode(want)

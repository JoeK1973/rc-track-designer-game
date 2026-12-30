## Shrinks a full-window screen when the window is smaller than it needs, so
## that nothing's cut off on a small laptop. In a window with room for it,
## nothing changes, unless it's asked to be drawn bigger. The mouse follows the scale by itself.
extends RefCounted

const EDGE := 12.0


## screen: a Control filling the window (straight on a CanvasLayer).
## least: the smallest window it fits in at full size. most: how much bigger than that it's
## drawn if there's room, with EDGE px left round it.
static func fit(screen: Control, least: Vector2, most := 1.0) -> void:
	if not screen.is_inside_tree():
		return
	var window := screen.get_viewport_rect().size
	var k := minf(1.0, minf(window.x / least.x, window.y / least.y))
	if most > 1.0 and k >= 1.0:
		k = clampf(minf((window.x - EDGE * 2.0) / least.x, (window.y - EDGE * 2.0) / least.y), 1.0, most)
	if k <= 0.0:
		return # minimised
	screen.scale = Vector2(k, k)
	# As big as it needs to be to fill the window once it's been shrunk.
	screen.offset_right = window.x / k - window.x
	screen.offset_bottom = window.y / k - window.y


## The same, and again whenever the window changes size.
static func keep(screen: Control, least: Vector2) -> void:
	var window := screen.get_viewport()
	# (Not fit.bind(…): Godot takes two of those for the same one, whatever's bound,
	# so a second screen wasn't connected, and closing one let go of another's.)
	var again := func() -> void: fit(screen, least)
	window.size_changed.connect(again)
	screen.tree_exiting.connect(func() -> void:
		if window.size_changed.is_connected(again):
			window.size_changed.disconnect(again), CONNECT_ONE_SHOT)
	fit(screen, least)

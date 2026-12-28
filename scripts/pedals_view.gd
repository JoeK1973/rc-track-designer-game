## The followed car's controls in a replay: steering on a bar from left to right, throttle
## and brake filling theirs.
extends Control

const UiStyle = preload("res://scripts/ui_style.gd")
const THROTTLE := Color("1fa866")
const BRAKE := Color("e0524f")
const BACK := Color(0.055, 0.062, 0.08, 0.86)
const TROUGH := Color(1, 1, 1, 0.1)

var _now := [0.0, 0.0, 0.0]


func _init() -> void:
	size = Vector2(430, 44)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_controls(throttle: float, brake: float, stick: float) -> void:
	var now := [snappedf(throttle, 0.005), snappedf(brake, 0.005), snappedf(stick, 0.005)]
	if now != _now:
		_now = now
		queue_redraw()


func _draw() -> void:
	var box := UiStyle._box(BACK, 10)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	var bars := [["Brake", 14.0, 110.0], ["Steering", 140.0, 150.0], ["Throttle", 306.0, 110.0]]
	for b in bars:
		draw_string(UiStyle.FONT_SEMIBOLD, Vector2(b[1], 17), b[0], HORIZONTAL_ALIGNMENT_CENTER, b[2], 15, UiStyle.DIM)
		draw_rect(Rect2(b[1], 24, b[2], 10), TROUGH)
	draw_rect(Rect2(124.0 - 110.0 * _now[1], 24, 110.0 * _now[1], 10), BRAKE)
	draw_rect(Rect2(306.0, 24, 110.0 * _now[0], 10), THROTTLE)
	var at: float = 215.0 + 75.0 * _now[2]
	draw_rect(Rect2(minf(215.0, at), 24, absf(at - 215.0), 10), Color(UiStyle.ACCENT, 0.6))
	draw_rect(Rect2(at - 2.5, 20, 5, 18), Color.WHITE)

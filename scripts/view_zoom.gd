## Zooming the view on a monitor, with + and - (or =) or the mouse wheel. Each
## camera has its own, kept in settings.json. A headset can't zoom.
## The website's components/drive/viewZoom.ts is the same: keep them so.
extends RefCounted

const STEP := 1.1
const OUT := -5 # steps, as far out as it goes (0.62 times)
const IN := 16 # (4.6 times)
const WIDEST := 105.0 # degrees, up and down


static func limit(step: float) -> int:
	return clampi(roundi(step), OUT, IN)


static func times(step: int) -> float:
	return pow(STEP, step)


## The field of view (degrees) that shows things `by` times the size.
static func fov(degrees: float, by: float) -> float:
	return minf(maxf(degrees, WIDEST), rad_to_deg(2.0 * atan(tan(deg_to_rad(degrees) / 2.0) / by)))


## Seen from above: the middle of the picture along one side of the track, where
## `half` is how much of it shows either side. It follows the car, but not out past
## the track's edges; with the whole side in view it's the track's own middle.
static func middle(car: float, length: float, half: float) -> float:
	var margin := 0.75
	return length / 2.0 if half * 2.0 >= length + margin * 2.0 else clampf(car, half - margin, length + margin - half)


## Which way a key zooms: 1 in, -1 out, 0 neither. (The sign that's typed, or where
## + and - are on a British or American keyboard.)
static func key(event: InputEventKey) -> int:
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return 0
	if event.physical_keycode in [KEY_EQUAL, KEY_KP_ADD] or event.keycode in [KEY_EQUAL, KEY_PLUS]:
		return 1
	return -1 if event.physical_keycode in [KEY_MINUS, KEY_KP_SUBTRACT] or event.keycode in [KEY_MINUS, KEY_UNDERSCORE] else 0


static func says(step: int) -> String:
	return "Zoom: normal" if step == 0 else "Zoom: %d%%" % roundi(times(step) * 100.0)

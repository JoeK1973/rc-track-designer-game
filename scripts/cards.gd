## The pictures on Single player's cards: each outdoor track from above, and each car in each
## livery that comes with the game. Made by tools/make_card_pictures.gd (run it for a new track,
## car or livery).
extends RefCounted

const Assets = preload("res://scripts/assets.gd")
const Liveries = preload("res://scripts/liveries.gd")
const OutdoorLayout = preload("res://scripts/outdoor_layout.gd")

const DIR := "res://assets/cards/"
const LENGTHS := DIR + "tracks.json" # each one's racing line, in metres
const CAR := Vector2i(300, 200) # a car's picture, on its sheet
const ACROSS := 5 # of them

static var _lengths = null
static var _cars := {}


## An outdoor track's name here, or a built-in layout's ("" for any other track: a player's own layout, an indoor one).
static func key_of(track) -> String:
	if not (track is Dictionary) or str(track.get("outdoor", "")) == "":
		return ""
	var own := str(track.outdoor).get_base_dir().get_file()
	if not (track.get("layout") is Dictionary):
		return own
	var name := str(track.layout.name)
	if not track.get("official", false) or not OutdoorLayout.BUILT_IN.get(own, []).any(func(b: Dictionary) -> bool: return b.name == name):
		return ""
	return own + "_" + name.to_snake_case().replace(" ", "_")


## From above, or null if there isn't one.
static func track_picture(track) -> Texture2D:
	var key := key_of(track)
	var path := DIR + "tracks/%s.jpg" % key
	return Assets.texture(path) if key != "" and (ResourceLoader.exists(path) or FileAccess.file_exists(path)) else null


## Its racing line, in metres (0: not known).
static func length_of(track) -> float:
	if _lengths == null:
		var got = JSON.parse_string(FileAccess.get_file_as_string(LENGTHS)) if FileAccess.file_exists(LENGTHS) else null
		_lengths = got if got is Dictionary else {}
	return float(_lengths.get(key_of(track), 0.0))


## The liveries that come with the game for a car, all its bodies: [[heading or "", {id: name}]].
static func liveries_of(car: String) -> Array:
	if car != "mtc" and car != "tour5" and Liveries.SHELLS.has(car):
		return Liveries.SHELLS[car].keys().map(func(body: String) -> Array: return [Liveries.SHELLS[car][body], Liveries.stock_for(body)[0][1]])
	if car != "mtc":
		return Liveries.stock_for(car)
	return Liveries.stock_for("mtc").map(func(part: Array) -> Array: return ["Shell 1 " + str(part[0]).to_lower(), part[1]]) + [["Shell 2", Liveries.MTC_B]]


## A car in one of those liveries (null: a player's own design, or there isn't one).
static func car_picture(car: String, livery: String) -> Texture2D:
	var key := car + "|" + livery
	if _cars.has(key):
		return _cars[key]
	var ids: Array = []
	for part: Array in liveries_of(car):
		ids.append_array(part[1].keys())
	var path := DIR + "cars/%s.png" % car
	var at := ids.find(livery)
	if at < 0 or not (ResourceLoader.exists(path) or FileAccess.file_exists(path)):
		return null
	var t := AtlasTexture.new()
	t.atlas = Assets.texture(path)
	t.region = Rect2(Vector2(at % ACROSS, at / ACROSS) * Vector2(CAR), CAR)
	_cars[key] = t
	return t

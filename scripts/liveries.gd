## Car liveries: the stock five, the MTC's extra ones and the player's own designs.
##
## Custom liveries are PNG or JPG images in Documents/RC Track Sim/Liveries,
## painted over the template (res://assets/livery_template/, copied into that
## folder by install_template()). The touring car's texture layout is a flat
## sheet of views (tools/blender/convert_touring_car_livery.py), so an image
## painted on the template goes straight onto the body. A custom livery's id is
## "custom:" + its file name.
##
## The frontie's and the MTC's bodies are laid out differently (tools/frontie/,
## tools/mtc/), so designs for them go in folders of their own, Liveries/Frontie
## Liveries/MTC, Liveries/F1 (tools/f1/), Liveries/Formula Classic (tools/classic/)
## Liveries/1-5 Touring (tools/tc5/) and Liveries/1-5 4WD Hatch (tools/hatch5/), and one for each of the 1:5 four-wheel drive touring car's bodies (tools/tour5/): which folder a design is in says which car it's for.
##
## The MTC has two shells, and a livery is painted for one of them, so the livery
## says which shell the car wears: the second one's ids start with "b_", and its
## designs go in Liveries/MTC 2. It's the frontie's shape (tools/mtc/), laid out
## like it, so the frontie's stock liveries and template do for it too.
extends RefCounted

const STOCK := ["blaze", "venom", "scarlet", "sunburst", "silver"]
const STOCK_NAMES := {"blaze": "Blue blaze", "venom": "Venom green", "scarlet": "Scarlet",
	"sunburst": "Sunburst", "silver": "Silver"}
## The frontie's own (assets/textures/livery/frontie_<id>.jpg, tools/frontie/paint_pen.py).
const FWD_OWN := {"penlines": "Pen lines"}
## The MTC's own: the stock five by their colours, more colours, and the paint jobs
## (assets/textures/livery/mtc_<id>.jpg). Add new ones to LIVERY_IDS in
## online_race.gd, LIVERY_BASES in car_visual.gd and the website's carModel.ts.
const MTC_COLOURS := {"blaze": "Blue", "sky": "Sky blue", "teal": "Teal", "venom": "Green", "lime": "Lime",
	"sunburst": "Yellow", "orange": "Orange", "scarlet": "Red", "pink": "Pink", "purple": "Purple",
	"silver": "Silver", "white": "White"}
const MTC_PAINT_JOBS := {"riptide": "Riptide", "magma": "Magma", "venom_pro": "Venom", "nebula": "Nebula",
	"tiki": "Tiki", "glacier": "Glacier", "sunset": "Sunset", "midas": "Midas"}
const MTC_B := {"b_splash": "Splash", "b_blaze": "Blue blaze", "b_venom": "Venom green", "b_scarlet": "Scarlet",
	"b_sunburst": "Sunburst", "b_silver": "Silver"}
## The F1 car's own (assets/textures/livery/f1_<id>.jpg, tools/f1/paint.py).
const F1_OWN := {"speckle": "Speckle", "dart": "Dart", "pinstripe": "Pinstripe", "aurora": "Aurora", "retro": "Retro"}
## The Formula Classic's own (assets/textures/livery/classic_<id>.jpg, tools/classic/shell/paint.py).
const CLASSIC_OWN := {"ember": "Ember", "greenwood": "Greenwood", "chequer": "Chequer", "nineties": "Nineties", "cobalt": "Cobalt"}
## The 1:5 car's own (assets/textures/livery/tc5_<id>.jpg, tools/tc5/shell/paint.py).
const TC5_OWN := {"apex": "Apex", "regatta": "Regatta", "hornet": "Hornet", "graphite": "Graphite", "heritage": "Heritage"}
## The 1:5 four-wheel drive car's own (assets/textures/livery/hatch5_<id>.jpg, tools/hatch5/shell/paint.py).
const HATCH5_OWN := {"tiger": "Tiger", "rally": "Rally", "wasp": "Wasp", "candy": "Candy", "ivy": "Ivy"}
## The 1:5 four-wheel drive touring car's, for each of its bodies (more are to come): which body it
## has is which livery it wears (assets/textures/livery/tour5_<id>.jpg, tools/tour5/shell/paint.py).
const TOUR5_OWN := {
	"tour5_sport": {"ss_wildfire": "Wildfire", "ss_glacier": "Glacier", "ss_copper": "Copper", "ss_jade": "Jade", "ss_crimson": "Crimson", "ss_solar": "Solar"},
	"tour5_vee": {"vn_venom": "Venom", "vn_riptide": "Riptide", "vn_magma": "Magma", "vn_orchid": "Orchid", "vn_gunmetal": "Gunmetal", "vn_racer": "Racer"},
}
## The 1:12 cars' other bodies. A car's first is its own id, in the plain colours (the GTF for the GTs, the Mad Mini Max for the Minis), and these are
## "<car>_<body>", each with liveries of its own. The Coupe wears the same paint as the first (CarVisual.PAINTS says whose),
## so their ids are "start" and the colour's.
const EXTRA_BODIES := {
	"coupe": {"name": "Coupe", "cars": ["gt12", "gt12evo", "lmgt3"], "start": "gc_",
		"liveries": {"gc_blaze": "Blue blaze", "gc_venom": "Venom green", "gc_scarlet": "Scarlet", "gc_sunburst": "Sunburst", "gc_silver": "Silver"}},
	"hatch": {"name": "Hatch", "cars": ["mini"], "start": "mh_",
		"liveries": {"mh_blaze": "Blue blaze", "mh_venom": "Venom green", "mh_scarlet": "Scarlet", "mh_sunburst": "Sunburst", "mh_silver": "Silver"}},
}
## The bodies a car can have, and what they're called in Single Player and the Livery Viewer.
## (GTF and Mad Mini Max are Phat Bodies' names for them, used with their permission.)
const SHELLS := {"mtc": {"mtc": "Shell 1", "mtc_b": "Shell 2"},
	"tour5": {"tour5_sport": "Sports saloon", "tour5_vee": "Sports coupé"},
	"gt12": {"gt12": "GTF", "gt12_coupe": "Coupe"}, "gt12evo": {"gt12evo": "GTF", "gt12evo_coupe": "Coupe"}, "lmgt3": {"lmgt3": "GTF", "lmgt3_coupe": "Coupe"},
	"mini": {"mini": "Mad Mini Max", "mini_hatch": "Hatch"}}
const CUSTOM := "custom:"
const TEMPLATE_DIR := "res://assets/livery_template/"
const TEMPLATE_FILES := ["Livery template.psd", "Livery template.png", "Painted example.psd", "Painted example.png",
	"Sticker sheet.png", "README.txt"]
const TEMPLATE_GUIDE := "Livery template.png"
## The other cars' folders, templates (in TEMPLATE_DIR, the guide first; the
## layered ones are packed, and unpacked into the player's folder).
const FOLDERS := {"fwd": "Frontie", "mtc": "MTC", "mtc_b": "MTC 2", "f1": "F1", "classic": "Formula Classic", "tc5": "1-5 Touring", "hatch5": "1-5 4WD Hatch",
	"tour5_sport": "1-5 4WD Touring Sports saloon", "tour5_vee": "1-5 4WD Touring Sports coupe"}
const FILES := {
	"fwd": ["Frontie template.png", "Frontie template.psd.gz", "Painted frontie.psd.gz", "Painted frontie.png", "README.txt"],
	"mtc": ["MTC template.png", "MTC template.psd.gz", "Painted MTC.psd.gz", "Painted MTC.png", "README.txt"],
	"mtc_b": ["Frontie template.png", "Frontie template.psd.gz", "Painted frontie.psd.gz", "Painted frontie.png", "README.txt"],
	"f1": ["F1 template.png", "F1 template.psd.gz", "Painted F1.psd.gz", "Painted F1.png", "README.txt"],
	"classic": ["Formula Classic template.png", "Formula Classic template.psd.gz", "Painted Formula Classic.psd.gz", "Painted Formula Classic.png", "README.txt"],
	"tc5": ["1-5 Touring template.png", "1-5 Touring template.psd.gz", "Painted 1-5 Touring.psd.gz", "Painted 1-5 Touring.png", "README.txt"],
	"hatch5": ["1-5 4WD Hatch template.png", "1-5 4WD Hatch template.psd.gz", "Painted 1-5 4WD Hatch.psd.gz", "Painted 1-5 4WD Hatch.png", "README.txt"],
	"tour5_sport": ["Sports saloon template.png", "Sports saloon template.psd.gz", "README.txt"],
	"tour5_vee": ["Sports coupe template.png", "Sports coupe template.psd.gz", "README.txt"],
}
## The pack before the body was remade: a different layout, so it is taken away.
const OLD_TEMPLATE_FILES := ["1 Guide.png", "2 Wireframe overlay.png", "3 Stock blaze.jpg"]
## Pictures in the Liveries folder that aren't liveries.
const NOT_LIVERIES := ["sticker sheet"]
## Cars on the track get by with less than the viewer shows.
const TRACK_SIZE := 2048
const MAX_SIZE := 4096

static var _cache := {} # path -> [modified time, Texture2D]


## The folder players put their liveries in (made if missing).
static func folder() -> String:
	for arg in OS.get_cmdline_user_args(): # --liveries-dir=<path> (testing)
		if arg.begins_with("--liveries-dir="):
			var custom := arg.get_slice("=", 1)
			DirAccess.make_dir_recursive_absolute(custom)
			return custom
	var docs := OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if docs == "":
		docs = OS.get_user_data_dir()
	var dir := docs.path_join("RC Track Sim").path_join("Liveries")
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


## True if it comes with the game, for one of the cars or all of them.
static func is_stock(id: String) -> bool:
	return id in STOCK or MTC_COLOURS.has(id) or MTC_PAINT_JOBS.has(id) or MTC_B.has(id) or FWD_OWN.has(id) or F1_OWN.has(id) or CLASSIC_OWN.has(id) or TC5_OWN.has(id) or HATCH5_OWN.has(id) or tour5_body(id) != "" or extra_body(id) != ""


## Which of the 1:5 four-wheel drive touring car's bodies this livery is for ("" for any other car's).
static func tour5_body(id: String) -> String:
	for body: String in TOUR5_OWN:
		if TOUR5_OWN[body].has(id):
			return body
	return ""


## Which of EXTRA_BODIES this livery is for ("" for any other).
static func extra_body(id: String) -> String:
	for body: String in EXTRA_BODIES:
		if EXTRA_BODIES[body].liveries.has(id):
			return body
	return ""


## Which of EXTRA_BODIES a body (gt12_coupe, say) is ("" for any other).
static func extra_of(body: String) -> String:
	for extra: String in EXTRA_BODIES:
		if EXTRA_BODIES[extra].cars.any(func(car: String) -> bool: return body == car + "_" + extra):
			return extra
	return ""


## The name of a livery's paint: another body's without what its ids start with.
static func paint_of(id: String) -> String:
	var body := extra_body(id)
	return id.trim_prefix(EXTRA_BODIES[body].start) if body != "" else id.trim_prefix("b_")


## The body a car has to change to's livery: in the same paint if it comes in that, or its first.
static func on_body(id: String, body: String) -> String:
	var all: Array = []
	for part: Array in stock_for(body):
		all.append_array(part[1].keys())
	for other: String in all:
		if not is_custom(id) and paint_of(other) == paint_of(id):
			return other
	return all[0]


## Which body a car has with this livery on: the car's own id, "mtc_b", one of TOUR5_OWN's or one of EXTRA_BODIES' ("gt12_coupe").
static func body_for(id: String, car: String) -> String:
	if car == "mtc" and (MTC_B.has(id) or (is_custom(id) and car_for(id) == "mtc_b")):
		return "mtc_b"
	if car == "tour5":
		var body := car_for(id) if is_custom(id) else tour5_body(id)
		return body if TOUR5_OWN.has(body) else TOUR5_OWN.keys()[0]
	var extra := extra_body(id)
	return car + "_" + extra if extra != "" and car in EXTRA_BODIES[extra].cars else car


## The plain blue one, for each body (the 1:5 four-wheel drive touring car's have none: their first).
static func plain(body: String) -> String:
	if body == "tour5":
		body = TOUR5_OWN.keys()[0]
	if TOUR5_OWN.has(body):
		return TOUR5_OWN[body].keys()[0]
	if extra_of(body) != "":
		return EXTRA_BODIES[extra_of(body)].start + "blaze"
	return "b_blaze" if body == "mtc_b" else "blaze"


## The ones that come with the game for a body: [[heading or "", {id: name}]].
static func stock_for(car: String) -> Array:
	if TOUR5_OWN.has(car):
		return [["", TOUR5_OWN[car]]]
	if car == "tour5":
		return TOUR5_OWN.keys().map(func(body: String) -> Array: return [SHELLS.tour5[body], TOUR5_OWN[body]])
	if car == "mtc_b":
		return [["", MTC_B]]
	if extra_of(car) != "":
		return [["", EXTRA_BODIES[extra_of(car)].liveries]]
	if car == "fwd":
		return [["", STOCK_NAMES.merged(FWD_OWN)]]
	if car == "f1":
		return [["Colours", STOCK_NAMES], ["Paint jobs", F1_OWN]]
	if car == "classic":
		return [["Colours", STOCK_NAMES], ["Paint jobs", CLASSIC_OWN]]
	if car == "tc5":
		return [["Paint jobs", TC5_OWN], ["Colours", STOCK_NAMES]]
	if car == "hatch5":
		return [["Paint jobs", HATCH5_OWN], ["Colours", STOCK_NAMES]]
	return [["Colours", MTC_COLOURS], ["Paint jobs", MTC_PAINT_JOBS]] if car == "mtc" else [["", STOCK_NAMES]]


static func is_custom(id: String) -> bool:
	return id.begins_with(CUSTOM)


## Which body a custom livery is painted for ("tc", "fwd", "mtc", "mtc_b", "f1", "classic", "tc5", "hatch5" or one of TOUR5_OWN's bodies).
static func car_for(id: String) -> String:
	for car: String in FOLDERS:
		if id.substr(CUSTOM.length()).to_lower().begins_with(str(FOLDERS[car]).to_lower() + "/"):
			return car
	return "tc"


## The ones for a race's other cars, or [] where any will do: with several bodies, the
## next car always has another, and none has the player's until they've all been used.
static func rivals(car: String, mine := "") -> Array:
	if car == "mtc" or not SHELLS.has(car):
		return []
	var bodies: Array = SHELLS[car].keys()
	var own := body_for(mine, car)
	bodies.erase(own)
	bodies.append(own)
	var out: Array = []
	for i in 6:
		for b in bodies.size():
			var ids: Array = []
			for part: Array in stock_for(bodies[b]):
				ids.append_array(part[1].keys())
			var id: String = ids[(i + b) % ids.size()]
			if i < ids.size() and id != mine:
				out.append(id)
	return out


## True if a car can wear this livery.
static func fits(id: String, car: String) -> bool:
	if is_custom(id):
		return car_for(id) == body_for(id, car)
	if FWD_OWN.has(id):
		return car == "fwd"
	if F1_OWN.has(id):
		return car == "f1"
	if CLASSIC_OWN.has(id):
		return car == "classic"
	if TC5_OWN.has(id):
		return car == "tc5"
	if HATCH5_OWN.has(id):
		return car == "hatch5"
	if car == "tour5" or tour5_body(id) != "":
		return car == "tour5" and tour5_body(id) != ""
	if extra_body(id) != "":
		return car in EXTRA_BODIES[extra_body(id)].cars
	return id in STOCK or (car == "mtc" and is_stock(id))


## Where one of the cars' designs go (made if missing).
static func folder_for(car: String) -> String:
	if not FOLDERS.has(car):
		return folder()
	var dir := folder().path_join(FOLDERS[car])
	DirAccess.make_dir_recursive_absolute(dir)
	return dir


static func display_name(id: String) -> String:
	if is_custom(id):
		return id.substr(CUSTOM.length()).get_basename().replace("/", " / ")
	if tour5_body(id) != "":
		return TOUR5_OWN[tour5_body(id)][id]
	if extra_body(id) != "":
		return EXTRA_BODIES[extra_body(id)].liveries[id]
	return STOCK_NAMES.get(id, MTC_B.get(id, FWD_OWN.get(id, F1_OWN.get(id, CLASSIC_OWN.get(id, TC5_OWN.get(id, HATCH5_OWN.get(id, id)))))))


## The custom liveries in the folder: [{id, name, path, modified}], by name.
## Every picture in the Liveries folder and the folders in it (two deep: the
## Template folder's own pictures included), named "Folder / file" when in one.
static func list_custom() -> Array:
	var out := []
	_scan(folder(), "", 0, out)
	out.sort_custom(func(a, b) -> bool:
		var sa: bool = a.id.contains("/")
		var sb: bool = b.id.contains("/")
		if sa != sb:
			return sb # the folder's own designs first
		return a.name.naturalnocasecmp_to(b.name) < 0)
	return out


static func _scan(dir: String, rel: String, depth: int, out: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		var ext := f.get_extension().to_lower()
		if ext in ["png", "jpg", "jpeg", "webp"] and not f.get_basename().to_lower() in NOT_LIVERIES:
			var path := dir.path_join(f)
			var name := f.get_basename()
			if rel != "":
				name = rel.replace("/", " / ") + " / " + name
			out.append({"id": CUSTOM + rel.path_join(f) if rel != "" else CUSTOM + f, "name": name,
				"path": path, "modified": FileAccess.get_modified_time(path)})
	if depth < 2:
		for d in DirAccess.get_directories_at(dir):
			if not d.begins_with("."):
				_scan(dir.path_join(d), rel.path_join(d) if rel != "" else d, depth + 1, out)


static func path_of(id: String) -> String:
	return folder().path_join(id.substr(CUSTOM.length())) if is_custom(id) else ""


## True if a custom livery's file is there.
static func exists(id: String) -> bool:
	return is_custom(id) and FileAccess.file_exists(path_of(id))


## A custom livery's texture, or null if its file is missing or unreadable.
## Reloaded when the file changes (so a design saved from a paint program
## shows up straight away).
static func texture(id: String, max_size := MAX_SIZE) -> Texture2D:
	return texture_at(path_of(id), max_size) if is_custom(id) else null


static func texture_at(path: String, max_size := MAX_SIZE) -> Texture2D:
	if path == "" or not FileAccess.file_exists(path):
		return null
	var modified := FileAccess.get_modified_time(path)
	var key := "%s|%d" % [path, max_size]
	var hit: Array = _cache.get(key, [])
	if not hit.is_empty() and hit[0] == modified:
		return hit[1]
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	img.convert(Image.FORMAT_RGB8)
	var w := img.get_width()
	var h := img.get_height()
	if maxi(w, h) > max_size:
		var k := float(max_size) / maxi(w, h)
		img.resize(int(w * k), int(h * k), Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = [modified, tex]
	return tex


## Copies a car's template into Liveries/Template, or Liveries/Frontie/Template and so on;
## returns that folder.
static func install_template(car := "tc") -> String:
	var dir := folder_for(car).path_join("Template")
	DirAccess.make_dir_recursive_absolute(dir)
	if FILES.has(car):
		for f: String in FILES[car]:
			var bytes := FileAccess.get_file_as_bytes(_template_path(car, f))
			if f.ends_with(".gz"):
				bytes = bytes.decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
			if bytes.is_empty():
				push_warning("livery template file missing: " + f)
				continue
			var out := FileAccess.open(dir.path_join(f.trim_suffix(".gz")), FileAccess.WRITE)
			if out != null:
				out.store_buffer(bytes)
		return dir
	for f in OLD_TEMPLATE_FILES:
		if FileAccess.file_exists(dir.path_join(f)):
			DirAccess.remove_absolute(dir.path_join(f))
	for f in TEMPLATE_FILES:
		var bytes := FileAccess.get_file_as_bytes(TEMPLATE_DIR + f)
		if bytes.is_empty():
			push_warning("livery template file missing: " + f)
			continue
		var out := FileAccess.open(dir.path_join(f), FileAccess.WRITE)
		if out != null:
			out.store_buffer(bytes)
	return dir


static func _template_path(car: String, file: String) -> String:
	if car == "mtc_b" and file != "README.txt": # (the frontie's own)
		car = "fwd"
	return TEMPLATE_DIR + (car if car in ["mtc_b", "classic", "tc5", "hatch5"] or TOUR5_OWN.has(car) else str(FOLDERS[car]).to_lower()) + "/" + file


## The template guide as a texture (the viewer can show it on the car).
static func guide_texture(car := "tc") -> Texture2D:
	var bytes := FileAccess.get_file_as_bytes(_template_path(car, FILES[car][0]) if FILES.has(car) else TEMPLATE_DIR + TEMPLATE_GUIDE)
	if bytes.is_empty():
		return null
	var img := Image.new()
	if img.load_png_from_buffer(bytes) != OK:
		return null
	img.convert(Image.FORMAT_RGB8)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

## Shown before the game when a release needs a whole new program: downloads it
## and restarts into it (program_update.gd). Otherwise gets any tracks that are
## new or changed (track_packs.gd), then goes on to the game.
extends Control

const ProgramUpdate = preload("res://scripts/program_update.gd")
const TrackPacks = preload("res://scripts/track_packs.gd")
const Version = preload("res://scripts/version.gd")

var _label: Label
var _bar: ProgressBar
var _later: Button


func _ready() -> void:
	_build_ui()
	_run.call_deferred()


func _run() -> void:
	Engine.set_meta("program_update_looked", true)
	ProgramUpdate.clean() # what the last one left
	# (Not from program_update.gd: an older installed one doesn't know of Macs.)
	var manifest := "release-mac.json" if OS.get_name() == "macOS" else ProgramUpdate.MANIFEST
	var release = await ProgramUpdate.fetch_json(self, ProgramUpdate.update_url() + manifest)
	if ProgramUpdate.needed(release):
		print("Program update: %s" % release.version)
		_later.visible = true
		var why: String = await ProgramUpdate.fetch(self, release, _progress)
		if why == "":
			get_tree().quit()
			return
		_later.visible = false
		if why != "cancelled":
			print("Program update stopped: ", why)
			_progress(why, -1.0)
			await get_tree().create_timer(5.0).timeout
	elif release is Dictionary:
		_later.visible = true
		var why: String = await TrackPacks.fetch(self, release, _progress)
		_later.visible = false
		if why != "" and why != "cancelled":
			print("Tracks: ", why)
			_progress(why, -1.0)
			await get_tree().create_timer(3.0).timeout
	get_tree().change_scene_to_file("res://main.tscn")


func _progress(text: String, share: float) -> void:
	_label.text = text
	_bar.visible = share >= 0.0
	_bar.value = share * 100.0
	if text.begins_with("Restarting"):
		_later.visible = false


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.065, 0.08)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(620, 0)
	box.add_theme_constant_override("separation", 14)
	centre.add_child(box)
	var title := Label.new()
	title.text = Version.NAME.to_upper()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 40)
	box.add_child(title)
	_label = Label.new()
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_color_override("font_color", Color(0.7, 0.72, 0.76))
	_label.add_theme_font_size_override("font_size", 18)
	box.add_child(_label)
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(620, 10)
	_bar.show_percentage = false
	_bar.visible = false
	box.add_child(_bar)
	_later = Button.new()
	_later.text = "Not now"
	_later.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_later.visible = false
	_later.pressed.connect(func() -> void: ProgramUpdate.cancelled = true)
	box.add_child(_later)

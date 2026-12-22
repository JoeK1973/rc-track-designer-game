## Sets the password for Test mode (kept only as a salted hash in data/tester.json):
##   godot --headless --path . --script res://tools/tester/set_password.gd -- "the new password"
## Capitals and spaces at the ends don't matter. Everyone has to enter the new
## one after the next release.
extends SceneTree

const Tester = preload("res://scripts/tester.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or args[0].strip_edges().length() < 6:
		print("Give one password of 6 letters or more, in quotes.")
		quit(1)
		return
	var salt := Crypto.new().generate_random_bytes(16).hex_encode()
	var f := FileAccess.open("res://data/tester.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"salt": salt, "rounds": 20000, "hash": Tester.hash_password(args[0], salt, 20000)}, "  ") + "\n")
	print("Password set.")
	quit()

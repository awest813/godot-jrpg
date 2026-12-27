extends "res://addons/gd-plug/plug.gd"

# Every plugin is frozen to a commit that was tested with this project. To update one, change its
# commit, install again and run the automated tests (see addons/godot_jrpg/tests/README.md).
func _plugging():
	# 4.3.0
	plug("nathanhoad/godot_dialogue_manager", {"commit": "1537c4d1ca9e0d65bc9600fb755bb90ac3cb5c44"})
	plug("imjp94/gd-plug-ui", {"commit": "210bd2e4174a00ff2c3795f06e14edfe78088e54"})
	plug("KoBeWi/Godot-Universal-Fade", {"commit": "14b1616af2ed6c711d561596aac90d44c3b90742"})
	# 0.12.1.1
	plug("ramokz/phantom-camera", {"commit": "83f3b1a780460bb484e0732dfede9a1f9f6f1e9f"})
	# 0.3.0. The repository also contains its test framework, which is not needed here.
	plug("derkork/godot-safe-resource-loader", {
		"commit": "e0e8e8df44b9c6c98809c1646b613086b09df1e5",
		"include": ["addons/safe_resource_loader"],
	})

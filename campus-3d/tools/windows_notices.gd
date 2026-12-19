extends SceneTree
## Use the installed engine's own notices for this build.
func _initialize() -> void:
	var dest := OS.get_cmdline_user_args()[0]
	var file := FileAccess.open(dest, FileAccess.WRITE)
	if not file:
		quit(1)
		return
	file.store_line("Godot Engine " + str(Engine.get_version_info().string))
	file.store_line(Engine.get_license_text())
	file.store_line("\nThird-party components\n")
	for component in Engine.get_copyright_info():
		file.store_line(str(component.name))
		for part in component.parts:
			for holder in part.copyright:
				file.store_line("    " + str(holder))
			file.store_line("    License: " + str(part.license))
		file.store_line("")
	var licenses := Engine.get_license_info()
	for id in licenses:
		file.store_line("\n" + str(id) + "\n")
		file.store_line(str(licenses[id]))
	file.close()
	quit()

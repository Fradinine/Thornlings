extends SceneTree


func _initialize() -> void:
	var arguments := OS.get_cmdline_user_args()
	if arguments.size() != 1:
		push_error("Pass the output path for the Godot notices after --.")
		quit(1)
		return

	var engine_license := Engine.get_license_text()
	var components := Engine.get_copyright_info()
	var licenses := Engine.get_license_info()
	if engine_license.is_empty() or components.is_empty() or licenses.is_empty():
		push_error("The build engine did not provide the Godot license metadata.")
		quit(1)
		return

	var lines := PackedStringArray([
		"Godot Engine and third-party notices",
		"Godot version %s" % Engine.get_version_info().string,
		"",
		engine_license.strip_edges(),
		"",
		"Component copyright and license notices",
		"",
	])
	for component in components:
		lines.append(component.name)
		for part: Dictionary in component.parts:
			lines.append("  Files: " + ", ".join(PackedStringArray(part.files)))
			for owner: String in part.copyright:
				lines.append("  Copyright: " + owner)
			lines.append("  License: " + part.license)
		lines.append("")

	lines.append("License texts")
	lines.append("")
	var names := licenses.keys()
	names.sort()
	for license_name: String in names:
		lines.append(license_name)
		lines.append(licenses[license_name])
		lines.append("")

	var output := FileAccess.open(arguments[0], FileAccess.WRITE)
	if output == null:
		push_error("Cannot open the Godot notices file: " + error_string(FileAccess.get_open_error()))
		quit(1)
		return
	output.store_string("\n".join(lines))
	output.flush()
	var error := output.get_error()
	output.close()
	if error != OK:
		push_error("Cannot write the Godot notices: " + error_string(error))
		quit(1)
		return
	print("Wrote Godot notices for %d components and %d license texts." % [components.size(), licenses.size()])
	quit()
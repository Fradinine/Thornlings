extends RefCounted


static func save(config: ConfigFile, path: String) -> Error:
	var destination := ProjectSettings.globalize_path(path)
	var temporary := "%s.%d.tmp" % [destination, OS.get_process_id()]
	var error := config.save(temporary)
	if error == OK:
		error = DirAccess.rename_absolute(temporary, destination)
	if error != OK:
		DirAccess.remove_absolute(temporary)
	return error
extends SceneTree

const ENTRY := "res://cottage_raid.tscn"
const BASE_MAP := "res://fixtures/cottage-682-100.json"
const VARIANT_MAPS := "res://fixtures/cottage-variants.json"


func _initialize() -> void:
	call_deferred("_verify")


func _verify() -> void:
	if ResourceLoader.exists("res://tests/generated_raid_smoke.gd"):
		_fail("Development tests are present. Verify the release PCK.")
		return
	if ProjectSettings.get_setting("application/run/main_scene") != ENTRY:
		_fail("The Windows export should launch the playable cottage raid.")
		return
	if not FileAccess.file_exists(BASE_MAP) or not FileAccess.file_exists(VARIANT_MAPS):
		_fail("A cottage map fixture is missing from the release PCK.")
		return
	var base_map: Variant = JSON.parse_string(FileAccess.get_file_as_string(BASE_MAP))
	var variants: Variant = JSON.parse_string(FileAccess.get_file_as_string(VARIANT_MAPS))
	if not base_map is Dictionary or not variants is Array or variants.is_empty():
		_fail("The release PCK has invalid cottage fixture data.")
		return

	if change_scene_to_file(ENTRY) != OK:
		_fail("The packaged cottage raid could not start.")
		return
	await scene_changed
	var raid := current_scene
	raid.set_physics_process(false)
	var codes: Array[String] = []
	for fixture in [base_map] + variants:
		var index := codes.size()
		if not fixture is Dictionary or not fixture.get("code") is String or codes.has(fixture.code):
			_fail("The release PCK has a missing or duplicate cottage code.")
			return
		raid.show_layout(index)
		if raid.layout.get("code") != fixture.code or not _verify_raid(raid, fixture):
			_fail("Cottage %s did not load its patrol, spawn, or loot art." % fixture.code)
			return
		codes.append(fixture.code)
	if raid._map_picker.item_count != codes.size():
		_fail("The playable layout list does not match the release fixtures.")
		return
	print("Verified release PCK: %s." % ", ".join(codes))
	quit()


func _verify_raid(raid: Node, fixture: Dictionary) -> bool:
	if raid.patrol.points.size() < 2 or not raid.scout.position.is_equal_approx(raid._ground(fixture.exit)) \
			or raid.loot_markers.size() != fixture.items.size() or raid.loot_markers.is_empty():
		return false
	for marker: MeshInstance3D in raid.loot_markers:
		var material := marker.material_override as StandardMaterial3D
		if material == null or material.albedo_texture == null:
			return false
	return true


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
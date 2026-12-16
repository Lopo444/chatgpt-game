class_name SaveSystem
extends RefCounted

const CURRENT_FORMAT_VERSION: int = 8
const MIN_SAVE_SLOT: int = 1
const MAX_SAVE_SLOT: int = 3

var save_directory: String = "user://saves"


func _init(directory: String = "user://saves") -> void:
	save_directory = directory


func save_game(slot: int, game_state: GameState) -> Dictionary:
	if not _is_valid_slot(slot):
		return _error("Invalid save slot: %d" % slot)
	if game_state == null:
		return _error("Cannot save an empty game state.")
	if not create_save_directory():
		return _error("Could not create the save directory.")

	var save_data: Dictionary = {
		"format_version": CURRENT_FORMAT_VERSION,
		"saved_at": Time.get_datetime_string_from_system(false),
		"game_state": game_state.to_dictionary(),
	}
	var json_text: String = JSON.stringify(save_data, "\t")
	var target_path: String = get_save_path(slot)
	var temporary_path: String = target_path + ".tmp"

	var file: FileAccess = FileAccess.open(temporary_path, FileAccess.WRITE)
	if file == null:
		return _error("Could not open temporary save file.")
	file.store_string(json_text)
	file.flush()
	file.close()

	var rename_error: Error = DirAccess.rename_absolute(temporary_path, target_path)
	if rename_error != OK:
		_remove_file(temporary_path)
		return _error("Could not finalize the save file.")

	return {"ok": true, "path": target_path}


func load_game(
	slot: int,
	economy_definitions: Dictionary = {}
) -> Dictionary:
	if not _is_valid_slot(slot):
		return _error("Invalid save slot: %d" % slot)

	var save_path: String = get_save_path(slot)
	if not FileAccess.file_exists(save_path):
		return _error("Save slot %d does not exist." % slot)

	var file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return _error("Could not open save slot %d." % slot)
	var json_text: String = file.get_as_text()
	file.close()

	var parsed_data: Variant = JSON.parse_string(json_text)
	if parsed_data is not Dictionary:
		return _error("Save slot %d contains invalid JSON." % slot)
	if not is_valid_save_data(parsed_data, economy_definitions):
		return _error("Save slot %d is corrupted or incompatible." % slot)

	var loaded_state: GameState = GameState.new()
	if not loaded_state.from_dictionary(
		parsed_data["game_state"],
		int(parsed_data["format_version"]),
		economy_definitions
	):
		return _error("Save slot %d contains invalid game state data." % slot)

	return {
		"ok": true,
		"state": loaded_state,
		"saved_at": parsed_data["saved_at"],
	}


func get_slot_info(
	slot: int,
	economy_definitions: Dictionary = {}
) -> Dictionary:
	if not _is_valid_slot(slot):
		return {"exists": false, "valid": false, "saved_at": ""}

	var save_path: String = get_save_path(slot)
	if not FileAccess.file_exists(save_path):
		return {"exists": false, "valid": false, "saved_at": ""}

	var file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return {"exists": true, "valid": false, "saved_at": ""}
	var json_text: String = file.get_as_text()
	file.close()

	var parsed_data: Variant = JSON.parse_string(json_text)
	if (
		parsed_data is not Dictionary
		or not is_valid_save_data(parsed_data, economy_definitions)
	):
		return {"exists": true, "valid": false, "saved_at": ""}

	return {
		"exists": true,
		"valid": true,
		"saved_at": parsed_data["saved_at"],
	}


func delete_save(slot: int) -> bool:
	if not _is_valid_slot(slot):
		return false
	var save_path: String = get_save_path(slot)
	var temporary_path: String = save_path + ".tmp"
	_remove_file(save_path)
	_remove_file(temporary_path)
	return true


func create_save_directory() -> bool:
	if DirAccess.dir_exists_absolute(save_directory):
		return true
	return DirAccess.make_dir_recursive_absolute(save_directory) == OK


func get_save_path(slot: int) -> String:
	return save_directory.path_join("slot_%d.save" % slot)


static func is_valid_save_data(
	data: Dictionary,
	economy_definitions: Dictionary = {}
) -> bool:
	var format_version: Variant = data.get("format_version")
	if (
		format_version is not int
		and format_version is not float
	):
		return false
	if (
		format_version is float
		and not is_equal_approx(format_version, floor(format_version))
	):
		return false
	var format_version_int: int = int(format_version)
	if (
		format_version_int != 1
		and format_version_int != 2
		and format_version_int != 3
		and format_version_int != 4
		and format_version_int != 5
		and format_version_int != 6
		and format_version_int != 7
		and format_version_int != 8
	):
		return false
	if data.get("saved_at") is not String:
		return false
	var game_state_data: Variant = data.get("game_state")
	if game_state_data is not Dictionary:
		return false
	if not GameState.is_valid_state_dictionary(
		game_state_data,
		format_version_int
	):
		return false
	if format_version_int >= 3 and not economy_definitions.is_empty():
		var economy_data: EconomyData = EconomyData.new()
		economy_data.goods = economy_definitions["goods"]
		economy_data.industry_types = economy_definitions["industry_types"]
		return economy_data.is_valid_runtime_economic_state(
			game_state_data["economic_state"],
			game_state_data["countries"]
		)
	return true


static func _is_valid_slot(slot: int) -> bool:
	return slot >= MIN_SAVE_SLOT and slot <= MAX_SAVE_SLOT


static func _error(message: String) -> Dictionary:
	push_error(message)
	return {"ok": false, "error": message}


static func _remove_file(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)

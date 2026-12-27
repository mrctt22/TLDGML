extends Node

## Minimal prototype mod manager for the TLD Godot build.
##
## Contract used by the mods in this folder:
##   mods/<id>/mod.json          manifest (fields below)
##   mods/<id>/<pck>             optional resource pack, mounted before the game
##   mods/<id>/...               entry script named by "entry" (res:// path)
##
## The pack is mounted in _init, i.e. before the game's own autoloads run, so
## resources and scripts in the pack can override or extend the base game.
## Entry scripts are instantiated under /root once this node is ready. They are
## ordinary Node scripts and may wait for the game's Menu autoload themselves.
##
## Manifest fields:
##   id, name, version, api_version, game_version, engine, enabled,
##   pck (file name relative to the mod folder), entry (res:// path)
##
## The manager is intentionally small: it documents the loading contract so a
## fuller mod manager (or the TLD RevaMP loader) can take over these packages
## without changing the mod itself.

const MANAGER_API := 1
const LOG_PREFIX := "[TLDModManager] "

var api_version := MANAGER_API
var loaded: Array[Dictionary] = []

var _game_root := ""
var _pending_entries: Array[Dictionary] = []


func _init() -> void:
	_game_root = _find_game_root()
	_scan_mods()

func _ready() -> void:
	_activate_entries.call_deferred()


func _find_game_root() -> String:
	var forced := OS.get_environment("TLD_GAME_ROOT")
	if forced != "":
		return forced.replace("\\", "/").simplify_path().trim_suffix("/")
	if OS.has_feature("editor"):
		return ProjectSettings.globalize_path("res://").replace("\\", "/").simplify_path().trim_suffix("/")
	return OS.get_executable_path().get_base_dir().replace("\\", "/").simplify_path().trim_suffix("/")


func _scan_mods() -> void:
	var mods_dir := _game_root.path_join("mods")
	if not DirAccess.dir_exists_absolute(mods_dir):
		print(LOG_PREFIX, "no mods directory at ", mods_dir)
		return
	var dir := DirAccess.open(mods_dir)
	if dir == null:
		push_warning(LOG_PREFIX + "could not open " + mods_dir)
		return
	dir.list_dir_begin()
	var folder_name := dir.get_next()
	while folder_name != "":
		if dir.current_is_dir() and not folder_name.begins_with("."):
			_read_manifest(mods_dir.path_join(folder_name), folder_name)
		folder_name = dir.get_next()
	dir.list_dir_end()
	for record: Dictionary in _pending_entries:
		var entry_path := str(record.entry)
		if not ResourceLoader.exists(entry_path):
			push_error(LOG_PREFIX + "entry script missing for '" + str(record.id) + "': " + entry_path)
			continue
		loaded.append(record)
		print(LOG_PREFIX, "mounted ", record.id, " v", record.version)
	_pending_entries.clear()


func _read_manifest(folder: String, folder_name: String) -> void:
	var manifest_path := folder.path_join("mod.json")
	if not FileAccess.file_exists(manifest_path):
		return
	var file := FileAccess.open(manifest_path, FileAccess.READ)
	if file == null:
		push_warning(LOG_PREFIX + "cannot read " + manifest_path)
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		push_warning(LOG_PREFIX + "invalid JSON in " + manifest_path)
		return
	var manifest: Dictionary = parsed
	if not bool(manifest.get("enabled", true)):
		print(LOG_PREFIX, "disabled: ", folder_name)
		return
	var id := str(manifest.get("id", folder_name))
	var api := int(manifest.get("api_version", 1))
	if api != MANAGER_API:
		push_warning(LOG_PREFIX + "skipping '" + id + "': api_version " + str(api) + " (need " + str(MANAGER_API) + ")")
		return
	var required_game := str(manifest.get("game_version", "*"))
	var actual_game := str(ProjectSettings.get_setting("application/config/version", ""))
	if required_game != "*" and required_game != actual_game:
		push_warning(LOG_PREFIX + "skipping '" + id + "': needs game " + required_game + ", found " + actual_game)
		return
	var required_engine := str(manifest.get("engine", "*"))
	var version: Dictionary = Engine.get_version_info()
	var actual_engine := "%d.%d" % [int(version.get("major", 0)), int(version.get("minor", 0))]
	if required_engine != "*" and required_engine != actual_engine:
		push_warning(LOG_PREFIX + "skipping '" + id + "': needs Godot " + required_engine + ", found " + actual_engine)
		return
	var pck_name := str(manifest.get("pck", ""))
	if pck_name != "":
		var pck_path := folder.path_join(pck_name).replace("\\", "/")
		if not FileAccess.file_exists(pck_path):
			push_error(LOG_PREFIX + "skipping '" + id + "': PCK not found: " + pck_path)
			return
		if not ProjectSettings.load_resource_pack(pck_path, true):
			push_error(LOG_PREFIX + "skipping '" + id + "': failed to mount " + pck_path)
			return
	_pending_entries.append({
		id = id,
		name = str(manifest.get("name", id)),
		version = str(manifest.get("version", "0")),
		folder = folder,
		entry = str(manifest.get("entry", "")),
	})


func _activate_entries() -> void:
	for record: Dictionary in loaded:
		var entry_path := str(record.entry)
		if entry_path == "":
			continue
		var script := load(entry_path) as Script
		if script == null:
			push_error(LOG_PREFIX + "cannot load entry for '" + str(record.id) + "': " + entry_path)
			continue
		var instance: Variant = script.new()
		if not instance is Node:
			push_error(LOG_PREFIX + "entry for '" + str(record.id) + "' must extend Node")
			continue
		var node := instance as Node
		node.name = "Mod_" + str(record.id).validate_node_name()
		node.set_meta(&"mod_id", record.id)
		node.set_meta(&"mod_folder", record.folder)
		get_tree().root.add_child.call_deferred(node)
		print(LOG_PREFIX, "started ", record.id)

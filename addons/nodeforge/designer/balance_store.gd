@tool
extends RefCounted

const SafeFiles = preload("res://addons/nodeforge/core/safe_files.gd")
const PATH := "res://data/nodeforge/balance_presets.json"
const CATEGORIES := {"item": "Предметы", "enemy": "Враги", "weapon": "Оружие", "custom": "Свои"}
const STARTERS := [
	{"id": "pickup", "name": "Кристалл", "category": "item", "values": {"pickup_radius": 1.65}},
	{"id": "drone", "name": "Дрон", "category": "enemy", "values": {"move_speed": 4.8}},
	{"id": "weapon", "name": "Базовый урон", "category": "weapon", "values": {"damage": 25.0}},
]

var path := PATH
var rows: Array = []
var _baseline := ""
var _present := false
var _loaded := false

func read() -> String:
	if not FileAccess.file_exists(path):
		if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(path)):
			return "По пути библиотеки находится папка."
		rows = STARTERS.duplicate(true)
		_baseline = ""
		_present = false
		_loaded = true
		return ""
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return "Библиотека недоступна для чтения."
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return "Повреждён JSON библиотеки пресетов."
	var data: Dictionary = json.data
	if data.get("format_version") != 1 or not data.get("presets") is Array:
		return "Неизвестный формат библиотеки пресетов."
	var issue := _validate(data.presets)
	if not issue.is_empty():
		return issue
	rows = data.presets.duplicate(true)
	_baseline = text
	_present = true
	_loaded = true
	return ""

func write(candidate: Array) -> String:
	var issue := _validate(candidate)
	if not issue.is_empty():
		return issue
	if not _loaded or _present != FileAccess.file_exists(path):
		return "Библиотека изменилась на диске. Обновите список."
	var text := JSON.stringify({"format_version": 1, "presets": candidate}, "\t", true, true) + "\n"
	var result := SafeFiles.write_many([{"path": path, "text": text, "guard": _conflict}])
	if result.error != OK:
		return str(result.message)
	rows = candidate.duplicate(true)
	_baseline = text
	_present = true
	return ""

func _conflict(old: String) -> String:
	if _present and _baseline == old:
		return ""
	return "Библиотека изменилась на диске. Обновите список."

static func _validate(candidate: Array) -> String:
	var seen_ids := {}
	var names := {}
	for row in candidate:
		if not row is Dictionary or not row.get("id") is String or row.id.is_empty() or seen_ids.has(row.id):
			return "У каждого пресета должен быть уникальный идентификатор."
		if not CATEGORIES.has(row.get("category")) or not row.get("name") is String or row.name.strip_edges().is_empty():
			return "Укажите название и категорию пресета."
		var key := str(row.category) + "/" + str(row.name).strip_edges().to_lower()
		if names.has(key):
			return "В этой категории уже есть пресет с таким названием."
		if not row.get("values") is Dictionary or row.values.is_empty():
			return "Выберите хотя бы один параметр."
		for field in row.values:
			var number: Variant = row.values[field]
			if not field is String or not field.is_valid_identifier() or not (number is int or number is float) or not is_finite(number):
				return "Некорректное числовое значение в пресете «%s»." % row.name
		names[key] = true
		seen_ids[row.id] = true
	return ""

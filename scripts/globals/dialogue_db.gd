extends Node
## Carrega data/dialogues.json no boot. Cada entrada é uma "página" de
## diálogo com `lines` (array de strings) e `choices` (array de
## `{label, action, next?, shop_id?}`). Actions suportadas pelo
## DialoguePanel: `close`, `goto` (usa `next`), `open_shop` (usa `shop_id`).

const DIALOGUES_PATH := "res://data/dialogues.json"
const DIALOGUES_DIR := "res://data/dialogues"

const VARIANTS_DIR := "res://data/dialogue_variants"

var _dialogues: Dictionary = {}
## id -> [{when, lines, more, choices, add…}], na ordem dos arquivos
var _variants: Dictionary = {}

func _ready() -> void:
	var f := FileAccess.open(DIALOGUES_PATH, FileAccess.READ)
	if f == null:
		push_error("DialogueDB: não consegui abrir %s" % DIALOGUES_PATH)
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DialogueDB: %s não é um JSON object válido" % DIALOGUES_PATH)
		return
	_dialogues = parsed
	JsonDir.merge_into(_dialogues, DIALOGUES_DIR)
	_load_variants()

func _load_variants() -> void:
	if not DirAccess.dir_exists_absolute(VARIANTS_DIR):
		return
	for file in DirAccess.get_files_at(VARIANTS_DIR):
		if file.get_extension() != "json":
			continue
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(VARIANTS_DIR.path_join(file)))
		for id: String in data:
			_variants.get_or_add(id, []).append_array(data[id])

func variants() -> Dictionary:
	return _variants

func get_dialogue(id: String) -> Dictionary:
	if not _dialogues.has(id):
		push_warning("DialogueDB: dialogue_id desconhecido: %s" % id)
		return {}
	var page: Dictionary = _dialogues[id]
	if not _variants.has(id):
		return page
	page = page.duplicate()
	var replaced := false
	for v: Dictionary in _variants[id]:
		if not Story.check(v.get("when", "")):
			continue
		# A primeira variante com campos próprios troca a página; `more` e
		# `ask` de todas as que valem se somam.
		if not replaced:
			for key: String in v:
				if not key in ["when", "more", "ask"]:
					page[key] = v[key]
					replaced = true
		if v.has("more"):
			page["lines"] = page.get("lines", []) + v.more
			# Quem escreve o próprio agradecimento já disse tudo nele.
			if not v.has("thanks") or page.get("thanks") != v.thanks:
				page["more"] = page.get("more", []) + v.more
		if v.has("ask"):
			var own: Array = page.get("choices", [])
			var cut := maxi(0, own.size() - 1)
			page["choices"] = own.slice(0, cut) + v.ask + own.slice(cut)
			page["ask"] = page.get("ask", []) + v.ask
	return page

## A página como está no arquivo, sem variantes.
func base(id: String) -> Dictionary:
	return _dialogues.get(id, {})

func has_dialogue(id: String) -> bool:
	return _dialogues.has(id)

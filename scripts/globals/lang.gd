class_name Lang
extends RefCounted
## Idioma do jogo. O português dos dados e do código é a fonte: cada texto é a
## própria chave das tabelas `data/i18n/en/*.json` ({"português": "inglês"}).
## Texto sem tradução aparece em português.
##
## Como cada texto chega traduzido à tela:
##  - dados: `Lang.json(caminho)` lê o arquivo já no idioma atual;
##  - tabelas do código: `static var X := Lang.dict({...})` ou `Lang.list([...])`;
##  - frases soltas: `Lang.t("texto")`, antes do `%` quando houver.
## `python tools/i18n.py check` aponta o que falta. Ver docs/adding_content.md.

const DEFAULT := "pt"
const NAMES := {"pt": "Português", "en": "English"}
const DIR := "res://data/i18n"
## Campos de dados que são condição ou desenho, nunca texto de tela.
const SKIP_KEYS := ["when", "if", "rows", "script"]
const ARG := "--lang="

static var _code := ""
static var _table := {}
## Dados e tabelas vivos, para trocar de idioma sem ler tudo de novo.
static var _roots: Array = []
## Trocas feitas: [recipiente, chave, texto original].
static var _undo: Array = []
## Listas montadas a partir dos dados, refeitas depois da troca.
static var _caches: Array = []

static func code() -> String:
	if _code.is_empty():
		_code = _saved()
		_load_table()
	return _code

## O texto no idioma atual.
static func t(text: String) -> String:
	return text if code() == DEFAULT else String(_table.get(text, text))

## Muda o idioma do que já foi carregado. Telas abertas precisam ser refeitas:
## por isso a troca só é oferecida no menu inicial.
static func use(new_code: String) -> void:
	if not NAMES.has(new_code) or new_code == code():
		return
	# De volta ao português: primeiro o que foi trocado aqui, depois as cópias
	# que outro código tenha feito desses textos dentro dos mesmos dados.
	var back := {}
	for entry: Array in _undo:
		back[entry[0][entry[1]]] = entry[2]
		entry[0][entry[1]] = entry[2]
	_undo.clear()
	if not back.is_empty():
		_table = back
		for root: Variant in _roots:
			_translate(root, false)
	for cache: Variant in _caches:
		cache.clear()
	_code = new_code
	_load_table()
	if _code != DEFAULT:
		for root: Variant in _roots:
			_translate(root, true)

## Lê um JSON com os textos no idioma atual. `keep = false` para leituras de
## uma vez só, que ninguém guarda.
static func json(path: String, keep := true) -> Variant:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	_adopt(data, keep)
	return data

static func dict(data: Dictionary) -> Dictionary:
	_adopt(data, true)
	return data

static func list(data: Array) -> Array:
	_adopt(data, true)
	return data

## Lista ou dicionário que copia textos dos dados: a troca de idioma o esvazia.
static func cache(empty: Variant) -> Variant:
	_caches.append(empty)
	return empty

static func _adopt(data: Variant, keep: bool) -> void:
	if keep and (data is Dictionary or data is Array):
		_roots.append(data)
	if code() != DEFAULT:
		_translate(data, keep)

static func _translate(node: Variant, keep: bool) -> void:
	if node is Dictionary:
		for key: Variant in node:
			if not key is String or not key in SKIP_KEYS:
				_visit(node, key, keep)
	elif node is Array:
		for i in node.size():
			_visit(node, i, keep)

static func _visit(node: Variant, key: Variant, keep: bool) -> void:
	var value: Variant = node[key]
	if value is String:
		if _table.has(value):
			if keep:
				_undo.append([node, key, value])
			node[key] = _table[value]
	elif value is Dictionary or value is Array:
		_translate(value, keep)

static func _load_table() -> void:
	_table = {}
	if _code == DEFAULT:
		return
	var dir := DIR.path_join(_code)
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == "json":
			_table.merge(JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(file))))

## `--lang=en` na linha de comando (testes) ou a preferência gravada. Lida aqui
## porque os dados carregam antes do GameOptions.
static func _saved() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with(ARG) and NAMES.has(arg.trim_prefix(ARG)):
			return arg.trim_prefix(ARG)
	var config := ConfigFile.new()
	if config.load(options_path()) != OK:
		return DEFAULT
	var saved := str(config.get_value("game", "language", DEFAULT))
	return saved if NAMES.has(saved) else DEFAULT

## Arquivo de preferências; um save alternativo tem o seu.
static func options_path() -> String:
	var system: GDScript = load("res://scripts/globals/save_system.gd")
	var save: String = system.resolve_save_path(OS.get_cmdline_user_args(), OS.get_environment(system.ENV_VAR))
	return "user://options.cfg" if save == system.SAVE_PATH else save.get_basename() + "_options.cfg"

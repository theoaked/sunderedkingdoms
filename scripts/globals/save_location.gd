class_name SaveLocation
extends RefCounted
## Onde ficam o save e as preferências desta execução. Não depende de nenhum
## autoload: o idioma é lido daqui enquanto os scripts ainda carregam.
## As opções de caminho estão no cabeçalho de save_system.gd.

const DEFAULT := "user://save_slot_1.json"
const FILE_NAME := "save_slot_1.json"
const ARG := "--save-path="
const ENV_VAR := "TIBIA_SAVE_PATH"

static func current() -> String:
	return resolve(OS.get_cmdline_user_args(), OS.get_environment(ENV_VAR))

## Calcula o arquivo de save a partir dos argumentos de usuário e do valor da
## variável de ambiente (vazio = não definida). Sem efeitos colaterais.
static func resolve(user_args: PackedStringArray, env_value: String) -> String:
	var raw := ""
	for arg in user_args:
		if arg.begins_with(ARG):
			raw = arg.substr(ARG.length()).strip_edges()
	if raw.is_empty():
		raw = env_value.strip_edges()
	if raw.is_empty():
		return DEFAULT
	raw = raw.replace("\\", "/")
	# Relativo vira relativo ao user:// (nunca grava dentro do projeto).
	if raw.is_relative_path() and not raw.contains("://"):
		raw = "user://" + raw
	if raw.ends_with("/") or DirAccess.dir_exists_absolute(raw):
		raw = raw.trim_suffix("/") + "/" + FILE_NAME
	return raw

## Um save alternativo tem as próprias preferências ao lado.
static func options() -> String:
	var save := current()
	return "user://options.cfg" if save == DEFAULT else save.get_basename() + "_options.cfg"

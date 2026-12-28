extends Node
## Singleton com o estado global da partida que NÃO está nos componentes
## (classe, aparência do personagem, flags de quest). Estado de combate (level,
## xp, hp) e inventário moram nos próprios componentes Stats/Inventory e
## são salvos pelo SaveSystem via serialize().

## Vazio = personagem ainda não criado → main.gd mostra a criação.
## v9: é o ARQUÉTIPO informativo (id de data/archetypes.json, ex. "warrior",
## "druid"), a "classe" mais parecida com as skills — recalculado pelo
## Player a cada mudança de skill (`set_archetype`). Não trava nada e não
## muda stats; o nome legível vem de PlayerClassDB.archetype_name().
var player_class: String = ""
## Nome escolhido na criação ("" = sem nome, como nos saves antigos). Para
## mostrar, use `hero_name()`.
var player_name := ""
var quest_flags: Dictionary = {}
## Aparência do criador de personagem (v6): {"skin", "hair", "outfit"} com
## ids de data/character_options.json. Sempre completa (padrão no início e
## em save antigo). Mude por `set_appearance` (avisa o Visual do player).
var appearance: Dictionary = LpcAppearance.default_appearance()

signal name_changed
signal appearance_changed(appearance: Dictionary)
## v9: o arquétipo (player_class) mudou.
signal archetype_changed(archetype_id: String)

const NAME_MAX := 16

static func default_name() -> String:
	return Lang.t("Viajante")

func hero_name() -> String:
	return player_name if not player_name.is_empty() else default_name()

func set_player_name(value: String) -> void:
	player_name = clean_name(value)
	name_changed.emit()

## Letras de qualquer alfabeto, números, espaço, hífen, ponto e apóstrofo: o
## nome entra em textos com BBCode, `{marcador}` e `%`.
static func allowed_text(value: String) -> String:
	var out := ""
	for c in value:
		if c in " '-." or c.is_valid_int() or c.to_upper() != c.to_lower():
			out += c
	return out

static func clean_name(value: String) -> String:
	return " ".join(allowed_text(value).split(" ", false)).left(NAME_MAX).strip_edges()

## Troca o arquétipo informativo; emite `archetype_changed` se mudou.
func set_archetype(archetype_id: String) -> void:
	if archetype_id == player_class:
		return
	player_class = archetype_id
	archetype_changed.emit(archetype_id)

## Troca a aparência (completa/corrige ids inválidos) e avisa quem escuta
## (CharacterVisual do player recolore na hora).
func set_appearance(app: Variant) -> void:
	appearance = LpcAppearance.normalize_appearance(app)
	appearance_changed.emit(appearance.duplicate())

func set_flag(key: String, value: Variant) -> void:
	quest_flags[key] = value
	EventBus.flag_changed.emit(key, value)

func get_flag(key: String, default_value: Variant = null) -> Variant:
	return quest_flags.get(key, default_value)

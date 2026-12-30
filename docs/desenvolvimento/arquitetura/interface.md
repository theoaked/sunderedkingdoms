# Interface

## UI: pausa, foco, tema e descrições

### `UIPause` (`scenes/ui/ui_pause.gd`)

Pausa **compartilhada** entre os painéis modais (inventário, loja,
diálogo, saque, árvore). Cada painel chama
`UIPause.acquire(self)` ao abrir e `UIPause.release(self)` ao fechar; o
jogo só despausa quando **nenhum** painel visível segura a pausa.
`is_blocked(self)` = "o jogo está pausado por outra coisa" → o painel não
abre por cima (ex.: `I` com a loja aberta não faz nada). Quem segura é
guardado por `WeakRef` e só conta enquanto está visível — um painel
escondido por outro caminho não trava a pausa para sempre. A criação de personagem (`main.gd`) pausa direto com `get_tree().paused`, e o
`is_blocked` respeita isso.

**Por quê**: se cada painel mexesse em `paused`, fechar um despausaria o jogo mesmo com outro aberto.

### `UIFocus.remember` / `restore`

Mantêm o foco do controle quando uma lista é refeita. Vender, por exemplo, emite **dois** `changed`
(tira o item e soma o ouro). Como funciona (`shop_panel.gd`, `loot_panel.gd`):

1. A reconstrução é **adiada e agrupada** (`call_deferred`; na loja,
   flag `_refresh_queued`): vários `changed` no mesmo frame = uma reconstrução.
2. Antes de reconstruir, `UIFocus.remember(root)` fotografa o foco:
   `{key, list, index, root_index}`. `key` = meta `focus_key` do botão
   (`UIFocus.set_key(btn, "sell:bone")`), `list` = ancestral marcado com
   a meta `focus_list` (as VBox de comprar/vender/saque).
3. Depois, `UIFocus.restore(root, memo)` devolve o foco, nesta ordem: o
   botão com a mesma chave (mesmo item; aceita botão desabilitado, ex.
   "Comprar" sem ouro) → o vizinho na mesma posição da mesma lista (o
   item acabou) → a mesma posição geral → o primeiro focável. Tudo via
   `grab_deferred` (ignora Control que saiu da árvore).

### Tema global

- **Dois temas**, gerados por `tools/build_ui_theme.gd` a partir das
  texturas de `assets/ui/textures/` (desenhadas por
  `tools/build_ui_textures.py`) e das fontes de `assets/ui/fonts/`:
  - `assets/ui/medieval_theme.tres` — **global** (`project.godot` →
    `[gui] theme/custom`): pergaminho com moldura de madeira
    (`StyleBoxTexture` 9-slice), botões de madeira, moldura dourada de
    foco, tooltip de pergaminho, scrollbars, texto cor de tinta. Fonte
    Jersey 10 em 20 px (é pixel, grade de 10 px: use múltiplos de 10) e
    Jacquard 24 (gótica) em 36 px nos títulos.
  - `assets/ui/medieval_hud_theme.tres` — aplicado só no `HUD/Root`
    (`hud.tscn`): madeira escura semitransparente e texto claro com
    sombra. O que ele não define cai no tema global.
- **Variações de tipo** (Inspector → *Theme → Theme Type Variation*, ou
  `theme_type_variation = &"..."` no código), em vez de
  `add_theme_*_override` espalhado pelos painéis:

  | Variação | Base | Uso |
  |---|---|---|
  | `TitleLabel` | Label | título gótico do painel |
  | `HeaderLabel` | Label | título de seção |
  | `MutedLabel` | Label | texto secundário |
  | `LightLabel` | Label | texto claro sobre fundo escuro |
  | `InsetPanel` | PanelContainer | área rebaixada (listas, detalhes) |
  | `WoodPanel` | PanelContainer | madeira escura |
  | `BannerPanel` | PanelContainer | faixa de título |
  | `SlotButton` | Button | slot de item (texto à esquerda) |

- **Os `.tres` são gerados**: editar à mão funciona, mas rodar o
  `build_ui_theme.gd` de novo sobrescreve. Ver a [receita](../conteudo/interface.md#mudar-o-tema-da-ui-cores-bordas-fonte).
- A loja não tem scroll horizontal: `horizontal_scroll_mode = 0`
  (desligado) e linhas `ícone | nome (cortado com "…") + preço | botão`.

### Descrição e comparação de itens

- **`ItemInfo`** (`scenes/ui/item_info.gd`, estático): `bbcode(item_id,
  sell_ratio)` = `ItemDB.describe` + separador + `ItemDB.compare_bbcode`
  contra o `Equipment` do player; `tooltip(...)` monta o `RichTextLabel`
  do tooltip e **mede a altura antes** (o Godot posiciona o tooltip pelo
  tamanho mínimo na hora de abrir; sem isso ele vazava da tela).
- **`ItemButton`** (`Button`) e **`ItemLabel`** (`Label`): têm `item_id` e
  `sell_ratio`, sobrescrevem `_make_custom_tooltip` (tooltip rico) e
  emitem `item_hovered(item_id)` no foco (gamepad) ou no mouse.
- **`ItemDetails`** (`PanelContainer`, variação `InsetPanel`): painel
  lateral do inventário, da loja e do saque. Os painéis ligam
  `item_hovered → details.show_item(id)`; `refresh()` quando o equipamento
  muda (a comparação muda). É o que torna a comparação usável no controle,
  onde não há tooltip.

## Tela e resolução

`GameOptions.screen` (`scripts/globals/screen_options.gd`) cuida do modo da janela, da
proporção e da resolução, gravados em `[display]` do `options.cfg`.

- **Tela lógica**: nunca menor que 1280 × 720. 21:9 vira 1720 × 720; 4:3, 1280 × 960. Ancore
  os Controls e use `get_viewport_rect()`; não suponha 1280 × 720 como tamanho exato.
- **Resolução do desenho**: `_fit` troca o tamanho da textura da tela no `RenderingServer`,
  porque o Godot não oferece isso em 2D. O `Window` não fica sabendo, então mouse e layout
  não mudam. `_fit` roda adiado a cada `size_changed`.
- **Sem preferência gravada**, a janela fica como o sistema ou o `--resolution` a abriu. No
  editor com o jogo embutido só a escala é aplicada.
- Uma proporção ou resolução nova entra em `SHAPES`.

## Menu de personagem

`CharacterMenu` (`scenes/ui/character_menu.gd/.tscn`, `class_name
CharacterMenu`, CanvasLayer layer 9, `process_mode = ALWAYS`,
instanciado no `hud.tscn`, grupo `character_menu`) — **uma** janela com
abas no lugar dos painéis separados de inventário, talentos e mapa.

- **Abas** (`TAB_IDS`, nessa ordem): `inventory`, `talents`, `skills`,
  `map`, `quests`, `ranks`, `system`. Botões de aba com `focus_mode = NONE` (o d-pad fica no
  conteúdo; abas só por clique, `Q`/`E` ou LB/RB).
- **Atalhos** (`SHORTCUTS`): `toggle_inventory` → `inventory`,
  `toggle_perks` → `talents`, `world_map` → `map`. Fechado: abre na aba.
  Aberto: atalho de outra aba troca; da aba atual fecha (`toggle_tab`).
  `menu_tab_prev`/`menu_tab_next` trocam (pulando abas que recusam);
  `ui_cancel` pergunta antes à aba (`tab_cancel`) e senão fecha.
  `Esc` sem painel aberto cai no `main.gd`, que abre a `system`.
- **API**: `CharacterMenu.open_at(id)` (estática; usa
  `CharacterMenu.instance()` = primeiro nó do grupo), `open_tab(id) ->
  bool` (false se a aba não existe, outro modal está aberto ou a aba
  recusou), `close()`, `toggle_tab(id)`, `next_tab()`/`prev_tab()`,
  `is_open()`, `current_tab()`, `is_tab_open(id)`, `has_tab`,
  `get_provider`, `get_page`. Signals locais `tab_changed(id)`, `opened`,
  `closed`.
- **Pausa**: o menu segura o `UIPause` enquanto está aberto (os painéis
  embutidos **não** pausam sozinhos) e não abre se `UIPause.is_blocked`
  (loja, diálogo, saque).
- **Toasts**: com o menu aberto, `toast_requested` aparece no rodapé dele
  (`Status`), porque o toast do HUD fica atrás.
- A aba `talents` mostra "Talentos (N)" com pontos livres (ouve
  `PerkSystem.points_changed`/`perks_changed`).

### Contrato de aba ("provedor")

Cada aba tem um **provedor**: um objeto que entrega o conteúdo e recebe
avisos. Inventário, Talentos e Mapa são painéis próprios (`InventoryPanel` no `main.tscn`, `PerkTreePanel` criado pelo player,
`WorldMap` no HUD): eles têm `const TAB_ID`, entram no grupo
`character_menu_tab` e chamam `register_tab(TAB_ID, self)` (ou o menu os
adota em `_adopt_existing`, deferred). O menu **move** o Control do
conteúdo para dentro da página da aba (`MarginContainer`); a lógica fica
toda no painel original, cujo CanvasLayer fica escondido. Skills
(`skills_tab.gd`) e Missões (`quest_log_tab.gd`) são Controls criados
pelo próprio menu (são provedor e conteúdo ao mesmo tempo).

| Método do provedor | Obrigatório | Para quê |
|---|---|---|
| `get_tab_content() -> Control` | sim | o conteúdo da aba |
| `attach_menu(menu)` | não | recebe o menu; a partir daí `open()/close()/is_open()` do painel passam a falar com o menu (compat com código e checagens antigas) |
| `can_show_tab() -> bool` | não | false = não abre agora (ex.: mapa sem chão); `tab_unavailable_reason()` vira mensagem no rodapé |
| `on_tab_shown()` / `on_tab_hidden()` | não | atualizar, pôr foco / limpar estado (ex.: desarmar o "Soltar") |
| `tab_cancel() -> bool` | não | `Esc`/`B`: true = a aba consumiu (talentos saem do modo "escolher slot") |
| `tab_input(event) -> bool` | não | teclas próprias (inventário: X/Delete soltar, Y ordenar; mapa: zoom, centralizar, teleporte de teste) |

Sem menu (cena de teste sem HUD), os três painéis abrem sozinhos, pausando via `UIPause`.

- **Inventário** (`inventory_panel.gd`): três colunas —
  lista (linha por pilha; `sort_mode` `type`/`name`/`rarity`/`value`,
  `filter` `all`/`equip`/`use`/`misc`/`quest`), boneco (`CharacterVisual`
  em 4×, slots em `DOLL_SLOTS` em volta) e `ItemDetails` + ações. Soltar
  pede confirmação (`DROP_CONFIRM_TIME` 3 s) e cai num tile livre ao
  lado. Loja e saque continuam usando `ItemButton`/`ItemDetails`.
- **Sistema** (`save_menu.gd`, nó `SaveMenu` criado pelo `main.gd`): pausa,
  partidas e opções. O mesmo script desenha o menu inicial (`startup`),
  com as cores da tela de título; na aba usa o tema. Cada página diz para
  onde volta (`_page(back)`) e o `tab_cancel` segue esse caminho. A área
  útil da aba tem 570 px em 1280×720 (`check_save_menu` e `check_options`
  conferem se cada página cabe).
- **Skills** (`skills_tab.gd`): lê tudo do `Stats` por `SkillUI` (`get_skill`, `skill_mult`, `skill_points`) — nenhum número
  copiado.
- **Missões** (`quest_log_tab.gd`): só lê `QuestLog`/`QuestDB`.

## Ações de input

Definidas em `project.godot` (`[input]`). No editor: *Project Settings → Input Map*. Os números são
os do enum `JoyButton` do Godot.

| Ação | Teclado e mouse | Controle |
|---|---|---|
| `move_up/down/left/right` | WASD e setas | Analógico esquerdo (eixos 0 e 1) |
| `aim_up/down/left/right` | Mouse | Analógico direito (eixos 2 e 3) |
| `attack` | Botão esquerdo | RT (eixo 5) |
| `cast_1` a `cast_5` | `1` a `5` | X (2), Y (3), LT (eixo 4), LB (9), RB (10) |
| `target_lock` | `Tab` | L3 (7) |
| `interact` | `E` | A (0) |
| `potion_1` / `potion_2` | `Q` / `R` | D-pad ← (13) / → (14) |
| `mount` | `F` | D-pad ↑ (11) |
| `recall` | `H` | D-pad ↓ (12) |
| `toggle_inventory` | `I` | Back (4) |
| `toggle_perks` | `P` | Start (6) |
| `world_map` | `M` | R3 (8) |
| `toggle_minimap` | `N` | Share (15) |
| `menu_tab_prev` / `menu_tab_next` | `Q` / `E` | LB (9) / RB (10) |
| `save_game` / `load_game` | `F5` / `F9` | Nenhum |
| `ui_accept` / `ui_cancel` | Enter, Espaço / `Esc` | A (0) / B (1) |

As teclas do [modo de teste](../ambiente.md#modo-de-teste) são lidas direto em
`main.gd`, sem ação própria.

- **Mira** (`Player.get_aim_direction()`): analógico direito se estiver
  inclinado; senão o mouse, se foi o último dispositivo usado; senão a
  última direção do analógico (por 0,6 s) e depois a última direção de
  movimento. `get_aim_point(range)`: mouse = ponto do cursor (limitado ao
  alcance); gamepad = 150 px na direção da mira. A `Crosshair` segue.
- Com gamepad e algum Control com foco, o d-pad move o foco e não o
  personagem (`_pad_navigating_ui`). É só uma proteção extra: os painéis pausam o jogo.
- Movimento: `move_*` vira uma das 8 direções da grade (deadzone 0,3
  no analógico) — ver [Grade de tiles](mundo.md#grade-de-tiles).
- `B` é só `ui_cancel` (fechar/cancelar). A magia 3 (`cast_3`) fica no `LT`
  (gatilho = eixo 4; conta só quando é apertado).
- **Teclas repetidas de propósito**: `menu_tab_*` usa `Q`/`E` e
  LB/RB, que também são `interact` (`E`) e `cast_4`/`cast_5` (LB/RB). Não
  há conflito porque as ações de aba só são lidas pelo `CharacterMenu`
  **aberto** (jogo pausado; o player não processa). O
  `check_controls_v8.gd` ignora `ui_*` e `menu_tab_*` na busca de teclas
  repetidas. O `CharacterMenu._ensure_input()` registra as duas ações em
  runtime se o `project.godot` não as tiver.
- **Mira travada**: com alvo travado, `get_aim_direction()` e
  `get_aim_point()` apontam para ele (ver [Travar
  mira](combate-e-personagem.md#travar-mira)); `is_aiming_with_mouse()` devolve false.
- **`Player.mouse_world_position()`**: posição do mouse no mundo a
  partir do último `InputEventMouse` visto em `_input` (igual a
  `get_global_mouse_position()` no jogo, mas também funciona com eventos
  simulados nas checagens headless).

## Idioma e nome do jogador

O português dos dados e do código é a fonte e a chave da tradução:
`data/i18n/en/*.json` = `{"texto em português": "texto em inglês"}`. Os arquivos
são juntados numa tabela só; a divisão serve para achar as coisas.

| Peça | Papel |
|---|---|
| `Lang` (`scripts/globals/lang.gd`, estática) | `t("frase")`, `json(caminho)`, `dict({...})`, `list([...])`, `scene(raiz)`, `cache([])` e `use("en")`. |
| `SaveLocation` | Pasta do save e das preferências. Não depende de autoload: o `Lang` lê o idioma antes de eles existirem. |
| `NameEntry` (`scenes/ui/name_entry.gd`) | Campo do nome, com quadro de letras para o controle. |
| `NameTag` (`scripts/visual/name_tag.gd`) | Nome sobre a cabeça do jogador. Sobe com elmo e montaria. |

- **Troca sem reabrir**: `Lang` guarda os dicionários e listas que traduziu e
  desfaz a troca neles. Telas abertas não são refeitas; por isso o botão só
  existe no menu inicial.
- **Id não é traduzido**: nos dados, palavra solta em minúscula e sem acento é
  tratada como id. `Lang.dict` e `Lang.list` traduzem também essas.
- **Código nunca compara texto de tela**: compare ids.
- **Cópia de texto** guardada em variável estática usa `Lang.cache`, ou fica no
  idioma antigo depois da troca.
- **Save**: guarda textos em português. Contratos são refeitos ao carregar, no
  idioma atual.
- **Nome**: `GameState.player_name`. Para mostrar, `GameState.hero_name()`.
  `clean_name` tira `[`, `{` e `%`, que quebrariam os textos.

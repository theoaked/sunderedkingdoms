# Interface e sistemas

## Mudar o tema da UI (cores, bordas, fonte)

O visual dos menus é **gerado por script** em duas etapas:

1. `tools/build_ui_textures.py` (Python + Pillow) **desenha** os PNGs de
   `assets/ui/textures/` (pergaminho, madeira, botões, moldura de foco,
   tooltip, scrollbar, barras).
2. `tools/build_ui_theme.gd` (Godot headless) monta os dois temas a
   partir desses PNGs e das fontes:
   `assets/ui/medieval_theme.tres` (global) e
   `assets/ui/medieval_hud_theme.tres` (HUD).

> ⚠️ **Não edite os `.tres` à mão** (nem pelo painel Theme do editor) se
> pretende rodar o script de novo: o `build_ui_theme.gd` **sobrescreve os
> dois arquivos** e o ajuste manual se perde. Mude as constantes dos
> scripts e regenere.

**O que mudar e onde**

| Quero mudar… | Arquivo | O quê |
|---|---|---|
| Cor do texto, títulos, texto dos botões | `tools/build_ui_theme.gd` | constantes `INK`, `INK_MUTED`, `INK_TITLE`, `INK_HEADER`, `BTN_TEXT*`, `LIGHT_TEXT`, `GOLD` |
| Tamanho da letra | `tools/build_ui_theme.gd` | `BODY_SIZE` (Jersey 10: **use múltiplos de 10**, senão borra) e `TITLE_SIZE` |
| Fonte | `assets/ui/fonts/` + `tools/build_ui_theme.gd` | troque `FONT_BODY`/`FONT_TITLE`. Só fontes livres (OFL/CC0) — copie o arquivo de licença junto e registre em `assets/CREDITS.md` |
| Cor do pergaminho/madeira/dourado das bordas | `tools/build_ui_textures.py` | paleta no topo (`WOOD*`, `GOLD*`, `PARCH*`, `OUTLINE`) |
| Espessura da borda / desenho do painel | `tools/build_ui_textures.py` (`parchment_panel(border=...)`, `button(...)`…) **e** `tools/build_ui_theme.gd` (`_sbt(arquivo, margem, ...)`) | a margem 9-slice no `.gd` (px, já ampliados 2×) **tem que bater** com a borda desenhada no `.py` |
| Respiro interno dos painéis | `tools/build_ui_theme.gd` | o `Vector4(esq, cima, dir, baixo)` do `_sbt` |
| Nova variação (ex.: `DangerLabel`) | `tools/build_ui_theme.gd` → `_build_main` | `t.set_type_variation("DangerLabel", "Label")` + `t.set_color("font_color", "DangerLabel", Color(...))`; no nó: Inspector → *Theme Type Variation* = `DangerLabel` |

**Regenerar** (PowerShell, na pasta do projeto, com o `$godot` e o
`APPDATA` isolado da seção [Validações](../testes.md)):

```powershell
python tools/build_ui_textures.py
& $godot --headless --path . --import
& $godot --headless --path . --script res://tools/build_ui_theme.gd
```

A última linha deve imprimir `build_ui_theme: ... -> OK | ... -> OK`.
Depois abra o jogo (F5) e confira inventário, loja, diálogo e HUD.

- Precisa do Pillow (`pip install pillow`). As texturas são
  determinísticas (semente fixa): rodar de novo sem mudar nada gera os
  mesmos PNGs.
- O `--import` vem **antes** do `build_ui_theme.gd` porque o tema carrega
  os PNGs importados. Na primeira importação depois de clonar podem
  aparecer erros do tema (texturas ainda não importadas): rode o
  `--import` de novo e eles somem.
- Ajuste só para testar? Pode mexer no `.tres` pelo editor, ver o
  resultado e depois **passar o valor para o script**.
- Para um Control específico sem mexer no tema: Inspector → *Theme
  Overrides*. Prefira variação de tipo se for reaproveitar.

## Adicionar uma ação de input (teclado + gamepad)

1. *Project → Project Settings → Input Map*.
2. Digite o nome (ex.: `dodge`) e clique em **Add**.
3. Clique no **+** da ação e aperte a tecla. Clique no **+** de novo e
   aperte o botão no controle (ou escolha em *Joypad Buttons*/*Joypad
   Axes*). Botões já usados: A, B, X, Y, LB, RB, LT, RT, Back, Start,
   L3 (travar mira), R3 (mapa), Share/Misc1 (minimapa) e o d-pad (montaria, Retorno e poções); **livres**: o botão Guide e as paletas traseiras (botões 16–19,
   nem todo controle tem). Com o jogo pausado (menus), LB/RB e `Q`/`E`
   já trocam de aba — ações que só valem com o jogo pausado podem
   repetir botões de jogo; nesse caso, ponha um prefixo e inclua-o na
   exceção do `_check_input_map` do `tools/check_controls_v8.gd` (hoje
   `ui_*` e `menu_tab_*`).
4. No script: `Input.is_action_pressed("dodge")` (polling) ou
   `event.is_action_pressed("dodge")` em `_unhandled_input`.
5. Se a ação abrir um painel, trate `ui_cancel` para fechar e chame
   `get_viewport().set_input_as_handled()` — senão o mesmo botão também
   chega no player.
6. Painéis novos: dê foco ao primeiro botão com
   `UIFocus.focus_first(painel)` para o controle conseguir navegar. Se o
   painel deve pausar o jogo, use `process_mode = ALWAYS`,
   `UIPause.acquire(self)` ao abrir e `UIPause.release(self)` ao fechar
   (e não abra se `UIPause.is_blocked(self)`). Se a lista for reconstruída
   depois de um clique, use `UIFocus.remember`/`restore` para o foco não
   sumir (ver `scenes/ui/shop_panel.gd`).
7. Atualize as tabelas em [Controles](../../manual/controles.md) e em [Ações de input](../arquitetura/interface.md#ações-de-input).

> Ao salvar o Input Map, o Godot reescreve o `project.godot` inteiro.
> Confira o `git diff` antes de commitar.

Para um **6º slot de magia**: crie `cast_6` (tecla `6` + um botão livre),
aumente `SpellCaster.MAX_SLOTS` (`scripts/combat/spell_caster.gd`) para 6 e
acrescente o nome do botão em `PAD_BUTTONS` (`scenes/ui/spell_bar.gd`).

## Adicionar uma aba nova ao menu de personagem

O menu (`scenes/ui/character_menu.gd`) mostra uma aba para cada
**provedor** registrado. Uma aba nova (ex.: "Bestiário") precisa de 3
coisas:

1. **O id e o nome** em `character_menu.gd`: acrescente em `TAB_IDS` (a
   ordem da lista é a ordem das abas e do Q/E) e em `TAB_NAMES`:
   ```gdscript
   const TAB_IDS: Array[String] = ["inventory", "talents", "skills", "map", "quests", "ranks", "system", "bestiary"]
   static var TAB_NAMES := Lang.dict({ ..., "bestiary": "Bestiário" })
   ```
2. **O provedor**. Jeito mais simples (igual à aba Skills): um script que
   é o próprio conteúdo, criado pelo menu. Crie
   `scenes/ui/bestiary_tab.gd` (no Godot, com tabs):
   ```gdscript
   extends VBoxContainer
   ## Aba "bestiary" do menu de personagem.

   const TAB_ID := "bestiary"

   func _init() -> void:
       name = "BestiaryTab"
       size_flags_horizontal = Control.SIZE_EXPAND_FILL
       size_flags_vertical = Control.SIZE_EXPAND_FILL
       # monte os Labels/botões aqui

   # Obrigatório: o Control que vai dentro da aba.
   func get_tab_content() -> Control:
       return self

   # Opcional: chamado sempre que a aba aparece (atualize e ponha o foco
   # no primeiro botão para o controle navegar).
   func on_tab_shown() -> void:
       pass
   ```
   e registre no `_ready` do menu, junto das outras:
   ```gdscript
   register_tab("bestiary", (load("res://scenes/ui/bestiary_tab.gd") as GDScript).new())
   ```
   Se a aba já é um **painel que existe sozinho** (como o inventário), em
   vez disso o painel declara `const TAB_ID := "bestiary"`, faz
   `add_to_group("character_menu_tab")` no `_ready` e se registra com
   `CharacterMenu.instance().register_tab(TAB_ID, self)` (deferred) — o
   menu move o conteúdo dele para a aba. Veja `world_map.gd`
   (`_register_with_menu`, `attach_menu`).
3. **(Opcional) atalho**: crie a ação no Input Map (ver [ação de
   input](#adicionar-uma-ação-de-input-teclado--gamepad)) e acrescente em
   `SHORTCUTS` (`"toggle_bestiary": "bestiary"`). Sem atalho, a aba abre
   por clique ou Q/E / LB/RB.

Métodos opcionais do provedor (o menu só chama se existirem):
`attach_menu(menu)`, `can_show_tab() -> bool` (+
`tab_unavailable_reason() -> String`), `on_tab_shown()`,
`on_tab_hidden()`, `tab_cancel() -> bool` (Esc/B: true = a aba tratou)
e `tab_input(event) -> bool` (teclas próprias). Tabela completa em
[Menu de personagem](../arquitetura/interface.md#menu-de-personagem).

Cuidados:
- **Não pause** o jogo na aba: o menu já segura o `UIPause`.
- Não use `Q`, `E`, LB, RB, `Esc`/B nem os atalhos das outras abas dentro
  da aba — o menu os trata antes do `tab_input`.
- Para abrir a aba de outro lugar: `CharacterMenu.open_at("bestiary")`.
- Acrescente a aba no `tools/check_menu_v8.gd` (ex.: `open_at` devolve
  true e o conteúdo aparece) e em [Interface](../../manual/interface.md), no manual.

## Adicionar um sistema com estado salvável

1. No script do componente:
   ```gdscript
   func serialize() -> Dictionary:
       return { ... }  # só valores JSON (números, strings, arrays, dicts)

   func deserialize(data: Dictionary) -> void:
       # aplique data e re-emita signals pra UI atualizar
   ```
2. Filho do Player → chame em `Player.serialize()`/`deserialize()`
   (`scenes/player/player.gd`), como `equipment`, `spells` e `perks`.
   Global → agregue em `SaveSystem.save_game()`/`load_game()`, como o
   `world` do WorldManager. Atenção à **ordem** do load (ver
   [Ordem do load](../arquitetura/save.md#ordem-do-load)).
3. Trate a chave ausente (`data.get("x", padrão)`) para saves antigos
   continuarem carregando. Só aumente `SAVE_VERSION` se quebrar compatibilidade.

## Traduzir um texto

Escreva o texto em português, como sempre. Depois:

1. No código, passe a frase por `Lang.t`, **antes** do `%`:
   `Lang.t("Faltam %d.") % n`. Tabela de textos:
   `static var NAMES := Lang.dict({...})`, não `const`. JSON novo: leia com
   `Lang.json(caminho)`.
2. Rode `python tools/i18n.py check`. Ele lista o que falta, marcador que não
   bate (`%d`, `{player}`, `[b]`) e tradução que sobrou.
3. Acrescente a linha no arquivo de `data/i18n/en/` do assunto:
   `"texto em português": "texto em inglês"`.

- Mudou uma vírgula do português? A chave mudou: ajuste também na tabela.
- Sem tradução, o texto aparece em português. Nada quebra.
- Texto que não deve ser traduzido vai em `tools/i18n_ignore.txt`.
- Quebra de linha dentro de aspas: escreva `\n`.
- Nome de personagem: ver [nomes_personagens.md](../../lore/nomes_personagens.md).
- Para abrir o jogo direto em inglês: `-- --lang=en` no fim do comando. O teste
  `check_i18n` troca o idioma e procura sobras em português.

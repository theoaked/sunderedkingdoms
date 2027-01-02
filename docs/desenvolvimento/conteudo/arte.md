# Arte

A origem e a licença de cada arquivo ficam em [CREDITS.md](../../../assets/CREDITS.md). Registre lá todo
asset novo.

> **Economia**: resolva primeiro por código. Gere no PixelLab só o que o código não resolver.

## Arte do cenário

Para desenhar terrenos, edifícios, móveis, vegetação, veículos e objetos do mapa, siga o
[Guia de arte do mundo](../../arte-mundo/README.md). Ele mostra como desenhar a altura,
escolher a paleta da cidade e posicionar a base do desenho. A seção de
[reconstrução](../../arte-mundo/README.md#reconstrução) reúne os comandos que preservam a arte de personagens e ícones.

## Aparência dos personagens (PixelLab)

**Toda a arte de personagem é própria**, gerada no
[PixelLab](https://pixellab.ai) (estilo medieval sombrio, vista "low
top-down", desenhada em escala **1:1** — nunca reduza nem amplie um sprite,
isso distorce os pixels). Três peças:

- `assets/chars/<sheet_id>.png`: atlas com as animações de uma sheet.
- `assets/chars/<sheet_id>.json`: manifesto da sheet (onde cada animação
  está no atlas, `z` de cada camada e `foot`). **Gerado** pelo
  `tools/build_pixellab.py` — não edite à mão. Um arquivo por sheet: o jogo
  lê todos os `.json` da pasta e usa o nome do arquivo como id.
- `data/appearance.json`: quem usa quais sheets. **É aqui que você mexe.**
  Toda entrada tem `"native": true`.

Dois tipos de sheet:

| Prefixo | O que é | Como é feita |
|---|---|---|
| `plb_base` | corpo base único do player (nu, careca, roupa de baixo) | `build_pixellab.py --outfit` |
| `plb_pants`, `plb_boots` | calça e botas, sempre por baixo (`layers` da classe) | idem |
| `plb_tunic`, `plb_hair` | roupa padrão do slot vazio (`slot_defaults`: armadura → túnica, elmo → cabelo) | idem |
| `plb_<item_id>` | uma camada por item equipável (armaduras e elmos do PixelLab; armas e escudos desenhados em código) | idem |
| `pl_npc_<npc_id>` | folha antiga de reserva (só `walk`) | `build_pixellab.py <zip> <id>` |
| `pl_mob_<mob_id>` | mob/chefe inteiro numa sheet | idem |

Exemplos no `data/appearance.json`:

```json
"classes": {
  "knight": {"body": "male", "native": true,
             "layers": ["plb_base", "plb_pants", "plb_boots"],
             "slot_defaults": {"armor": ["plb_tunic"], "helmet": ["plb_hair"]}}
},
"items": {
  "iron_sword": {"pl": ["plb_iron_sword"]}
},
"mobs": {
  "wolf": {"native": true, "layers": ["pl_mob_wolf"]}
}
```

- `layers` (classe, NPC, mob): sheets sempre desenhadas.
- `pl` (item): sheets que entram no slot quando o item está equipado.
- `slot_defaults` (classe): sheets do slot quando ele está **vazio** (ou o
  item não tem `pl`). Slot sem nada aqui fica sem camada.
- A ordem de desenho vem do `z` de cada camada (no manifesto), não da ordem
  na lista: corpo 0, calça 10, botas 11, armadura 12, cabelo 13, elmo 14,
  arma/escudo 40 na frente e −1 atrás do corpo. Sheet com nome errado é
  **ignorada** (o resto aparece).
- Teste: F5 e olhe o personagem; para equipamento, equipe pelo inventário.
  Headless: `check_paperdoll.gd` ([Validações](../testes.md)).

### O personagem base no PixelLab

| O quê | ID no PixelLab |
|---|---|
| Corpo base 32 px (todos os personagens) | `5c623572-6924-4f41-8df4-4c3e10168332` |
| Animação `walk` (S/N/L) | grupo `d69236a4-6dd0-4588-a79c-3ba0b73cf775` |
| Animação `slash2` (skeleton-v3, S/N/L) | grupo `00381b23-9ea5-4801-84da-b8f72c63dc4e` |
| Animação `cast2` (skeleton-v3, S/N/L) | grupo `d62d3870-42bf-4d1b-a5d7-79aa164ea665` |
| Animação `death` (só S) | grupo `c8181920-0763-4d5e-a8b2-f2502715432f` |
| Animação `shoot` (skeleton-v3 `shoot_bow`, S/N/L) | veja o grupo com `get_character` |

O mesmo corpo serve a todos os personagens; o que muda é o equipamento.

### Custos e lições (leia antes de gastar)

A conta tem **2000 gerações por mês** (Tier 1, 8 jobs simultâneos). Custos
aproximados observados:

| Operação | Gerações |
|---|---|
| `make_item` (armadura/elmo nas rotações) | ≈ 6 |
| `dress_animation` (vestir 1 item em 1 animação) | ≈ 6–10 |
| Armadura/elmo completo (`make_item` + 5 animações) | ≈ 36–56 |
| Mob/NPC inteiro (personagem + animações) | ≈ 5–15; **≈ 10–12** (walk + ataque + morte em pixminimax) |
| Lote de 64 candidatos de ícone (ou de objetos de mapa) | ≈ 10 |
| Tileset do mapa (`create_topdown_tileset`, modo **standard**) | **1** por tileset |
| `take_apart` (arma "de mão" pelo PixelLab) | ≈ 26 + ≈ 10 do estado — por isso as armas são desenhadas em código |

Lições:
- **Sempre `estimate=true` antes** de algo caro: a ferramenta só diz o
  preço, não gera. Depois rode de verdade.
- Ataque/magia no **corpo nu** (paper doll): use **skeleton-v3 com `move`**
  (`slash`, `cast`, `shoot_bow`…). O pixminimax "inventa" uma espada grudada
  no corpo, que aparece embaixo de qualquer arma — inaceitável para camadas.
- O oeste é sempre o **espelho do leste**: gere só sul, norte e leste.
- `wait_for_jobs` libera os slots; o limite de 8 jobs é da conta inteira.
- Inspecione cada resultado (`pixelart_workbench inspect`) e refaça o que
  ficou ruim (apague antes com `delete_animation` / `delete_character`).
- Prompts descrevem o **estilo**, nunca pedem para copiar personagem de
  outro jogo. Registre o que gerou em `assets/CREDITS.md` (seção PixelLab).

### Nomes das animações

O `build_pixellab.py` reconhece a animação pelo **nome** que você deu no
PixelLab (dígitos e `_skel` no fim são ignorados — `slash2` vale como
`slash`):

| Nome no PixelLab | Vira no jogo | Uso |
|---|---|---|
| `walk` | `walk` | andar; o quadro 0 é a pose parada (rotação) |
| `slash` | `slash` | golpe corpo a corpo (todo ataque native, cajado inclusive) |
| `cast` | `spellcast` | magia |
| `shoot` | `shoot` | tiro (arco equipado no player; mob atirador usa sempre) |
| `death` | `hurt` | morte; pode ter só o sul (vale para todas as direções) |

Outros nomes são ignorados (o script avisa). Camada sem uma animação mostra
a pose parada do `walk` durante ela.

### Armadura ou elmo novo (PixelLab)

Exemplo: item `steel_helmet` (já criado em `data/items.json`, ver
[Item equipável](itens.md#item-equipável)). Custo ≈ 36–56 gerações.

1. No PixelLab, crie o item no corpo base (troque a descrição):
   ```
   character_equipment(character_id="5c623572-6924-4f41-8df4-4c3e10168332",
       action="make_item", slot="head", name="steel_helmet",
       description="dark steel knight helmet with a narrow visor",
       estimate=true)
   ```
   - `slot`: `head` (elmo), `top` (armadura/manto), `bottoms`, `shoes`,
     `hair`…
   - `name` **igual ao `item_id`**: o nome da sheet sai dele
     (`plb_steel_helmet`).
   - Confira o preço, repita sem `estimate=true` e espere com
     `wait_for_jobs`.
2. Vista o item em **todas** as animações do corpo (os IDs de grupo estão
   na tabela acima; `get_character` lista todos):
   ```
   character_equipment(character_id="5c623572-…", action="dress_animation",
       animation_group_id="<grupo>", item_ids=["<id do item>"], estimate=true)
   ```
   Uma chamada por animação: `walk`, `slash2`, `cast2`, `death` e `shoot`
   (o `shoot` só é obrigatório em item que o Paladino usa — sem ele a
   camada fica parada durante o tiro).
3. Confira no site/`action="show"` se o item ficou bom em cada direção.
4. Baixe o ZIP do outfit (traz o corpo e **todos** os itens):
   `https://api.pixellab.ai/mcp/characters/5c623572-6924-4f41-8df4-4c3e10168332/outfit`
   (sem login).
5. Monte as sheets:
   ```powershell
   python tools/build_pixellab.py --outfit outfit.zip plb
   ```
   Recria `plb_base` e **todas** as `plb_*` (incluindo as armas desenhadas
   em código) com o mesmo quadro e o pé alinhado. Se aparecer
   `aviso: item '...' sem as animações [...]`, falta um `dress_animation`.
   Logo depois, limpe de novo o cabelo (o build remonta o `plb_hair` sem
   essa correção):
   ```powershell
   python tools/fix_sheets_v6.py hair
   ```
   Confira com `git status assets/chars` que só mudaram as sheets
   esperadas (+ `plb_hair` idêntico ao commitado).
6. Em `data/appearance.json` → `items`:
   ```json
   "steel_helmet": {"pl": ["plb_steel_helmet"]}
   ```
7. Importe (abra o editor ou `--import`), rode o `check_paperdoll.gd` e o
   `check_appearance_v6.gd` (ver [Validações](../testes.md))
   e teste: F5 → equipe o elmo → ande, ataque, use magia e morra.
8. Commit com os PNGs, os `.png.import` e os `.json` de `assets/chars/`.

### Arma ou escudo novo (`pixellab_held.py`)

O PixelLab não faz item "de mão" com `make_item` (só com `take_apart`, caro
demais). Por isso armas, arcos, cajados e escudos são **pixel art escrita
em texto** dentro de `tools/pixellab_held.py` e colados na mão do corpo
quadro a quadro. Custo: **0 gerações**.

Como o script trata a arte — entenda antes de desenhar:
- A grade é desenhada **sem contorno**. O script gira a arma (16 direções,
  passos de 22,5°) e **só depois** põe o contorno escuro de 1 px em volta.
  Se você desenhar contorno na grade, ele sai dobrado. (Não existe mais a
  letra `o`/`OUTLINE` na paleta.)
- **Toda letra da grade precisa estar em `pal`** (menos `.`), senão o
  script para com `KeyError`. `G` = **empunhadura**: o pixel que fica na
  mão (pode ser 1 ou 2×2; ele é pintado com a cor `G` da paleta).
- A arma é desenhada **apontando para cima**; no golpe ela segue o
  antebraço sozinha (ângulo suavizado entre quadros).

**Exemplo 1 — espada** (`steel_sword`, já criada em `data/items.json`).
Em `tools/pixellab_held.py`, dentro de `WEAPONS = {...}`, cole (a chave é
o `item_id`):

```python
"steel_sword": {
    "kind": "sword",
    "pal": {"a": "#d6dbe0", "m": "#a0a7b0", "b": "#646a74", "w": "#ffffff",
            "d": "#8c9299", "k": "#50545c", "G": "#3e2c22", "e": "#4e3626", "p": "#8c9299"},
    "art": [
        "..w..",
        "..wb.",
        "..ab.",
        "..ab.",
        "..ab.",
        "..ab.",
        "..ab.",
        "..ab.",
        "..ab.",
        "..ab.",
        "kdddk",
        "..G..",
        "..e..",
        ".ppp.",
    ],
},
```

- `a`/`b` = lado claro/escuro da lâmina, `w` = brilho da ponta, `kdddk` =
  guarda, `e` = cabo, `ppp` = pomo. Todas as linhas com a **mesma
  largura** (aqui 5) deixam a grade fácil de ler.
- `kind`: `sword`, `axe`, `staff`, `bow` ou `shield` — define a mão (arco
  e escudo na esquerda, o resto na direita) e o ângulo parado (tabela
  `KINDS`: espada aponta para baixo ao andar; machado e cajado, para cima).

Os exemplos 2 e 3 são itens novos: crie `yew_bow` e `bronze_shield` em
`data/items.json` antes (ver [Item equipável](itens.md#item-equipável)).

**Exemplo 2 — arco** (`yew_bow`). O arco é a **madeira só**, vista de lado
(leste), barriga para a direita e empunhadura (`GG`) no meio. **Não
desenhe a corda**: ela é traçada pelo script entre a primeira e a última
linha (pixel mais à esquerda), com a cor **`s`** da paleta (obrigatória
em arco), e estica até a mão no `shoot`.

```python
"yew_bow": {
    "kind": "bow",
    "pal": {"w": "#7a5636", "l": "#4c3420", "t": "#cbbd9c", "s": "#bdb4a2", "G": "#30221a"},
    "art": [
        "t.....",
        ".ww...",
        "..wl..",
        "...wl.",
        "...wl.",
        "....wl",
        "....GG",
        "....GG",
        "....wl",
        "...wl.",
        "...wl.",
        "..wl..",
        ".ww...",
        "t.....",
    ],
},
```

(`t` = pontas, `w`/`l` = braço do arco claro/escuro, 2 px de grossura.)

**Exemplo 3 — escudo** (`bronze_shield`). Três desenhos: `art` (de
frente, sul), `back` (de costas, norte) e `side` — **vista 3/4** do leste
(oeste é espelho): coluna 0 = borda de trás, última coluna = borda da
frente, e a face aparecendo no meio. O script encosta o `side` na frente
do peito em cada quadro.

```python
"bronze_shield": {
    "kind": "shield",
    "pal": {"r": "#6a4a26", "R": "#c8964e", "w": "#a8743a", "v": "#865a2c",
            "b": "#e0c080", "G": "#e0c080", "y": "#4a3424", "z": "#3a2a1c", "t": "#2a1e16"},
    "art": [
        ".RRRRR.",
        "RwvwvwR",
        "rwvwvwr",
        "rwvbvwr",
        "rwbGbwr",
        "rwvbvwr",
        "rwvwvwr",
        ".rwvwr.",
        "..rrr..",
    ],
    "back": [
        ".rrrrr.",
        "rzyzyzr",
        "rzyzyzr",
        "rzyzyzr",
        "rttGttr",
        "rzyzyzr",
        "rzyzyzr",
        ".rzyzr.",
        "..rrr..",
    ],
    "side": [
        ".RR.",
        "rwvR",
        "rwvR",
        "rwvR",
        "rwbb",
        "rGbb",
        "rwvR",
        "rwvR",
        "rwvR",
        ".rr.",
    ],
},
```

(É o desenho do `wooden_shield` com outra paleta — o jeito mais seguro de
começar é copiar uma entrada existente do mesmo `kind` e trocar as cores.)

Depois:

1. Monte de novo as sheets com o ZIP do outfit (passo 4 da receita
   anterior; não precisa baixar outro se o corpo não mudou):
   ```powershell
   python tools/build_pixellab.py --outfit outfit.zip plb
   python tools/fix_sheets_v6.py hair
   ```
   A segunda linha refaz a limpeza do cabelo, que o build desfaz. Cada
   arma vira **uma sheet com duas camadas**: a da frente (z 40) e a
   `_back` (z −1, atrás do corpo: olhando para o norte, e no leste para a
   mão esquerda). Nome da sheet: `plb_<item_id>`.
2. `data/appearance.json` → `items` → `"steel_sword": {"pl": ["plb_steel_sword"]}`.
3. Importe, rode o `check_paperdoll.gd` e teste: F5 → equipe → olhe nas 4
   direções parado, andando, no golpe (espada/machado/cajado) ou no tiro
   (arco: a corda deve esticar até a mão) e na morte.
4. Ficou torto? Ajuste só a grade/paleta e rode o passo 1 de novo — é
   determinístico. Constantes de ajuste fino no topo do script:
   `HYSTERESIS` (quanto o ângulo "segura" antes de mudar),
   `STRING_MAX_PULL` (quanto a corda estica), `BOW_NORTH_CANT` (inclinação
   do arco no tiro para o norte), `SHIELD_SIDE_OVERLAP` (quanto o escudo
   de lado entra atrás do peito).

A posição da mão vem de `tools/pixellab_hands.json` (ombro, cotovelo e
pulso de cada braço em cada quadro, medidos com `estimate_skeleton` no
corpo nu). Só precisa medir de novo se o **corpo base** ganhar ou trocar
animações.

> O mesmo build aplica também os retoques de itens vestidos
> (`fix_worn_items`: gorro de couro sem abas, manto sombrio sem capuz) e
> apaga o risco acima da cabeça no tiro para o norte do `plb_base`
> (`fix_bare_shoot_north`). Nada disso gasta geração.

### Traje de NPC

Cadastre o ID de aparência e sua escala em `data/appearance.json` ou na respectiva frente.
Em `data/npc_outfits.json`, associe o ID em `looks` a uma ficha existente ou copie uma ficha em
`outfits` com um novo número. Use `variants` para individualizar um papel da história ou de uma missão.
Rode `python -B tools/build_npc_outfits.py` e reimporte no Godot. A composição e a ordem das peças
estão em [Visual](../arquitetura/visual.md#npcs-com-o-corpo-do-jogador).

### Mob ou folha antiga de NPC (PixelLab)

Exemplo: mob `ghoul`. Custo ≈ 5–15 gerações (**≈ 10–12
por mob** — ver os custos reais logo abaixo).

1. No PixelLab, crie o personagem (`create_character`) com o tamanho pelo
   **porte** — o quadro final fica maior que isso, mas a arte ocupa ~o
   tamanho pedido:

   | Porte | Tamanho | Exemplos atuais |
   |---|---|---|
   | pequeno / humano | 32 px | rato, aranha, morcego, slime, goblin, esqueleto, NPCs |
   | grande | ~40 px | orc, xamã orc, troll |
   | chefe / enorme | até 48 px (≤ 1,5 tile) | Troll das Cavernas, Guerreiro Esqueleto, Necromante |

   - **Quadrúpede** (lobo, rato): `body_type="quadruped"` + um template de
     animal.
   - Corpo nada humano (aranha, morcego, slime): siga as dicas do
     `create_character` (desenhar e rotacionar com `mode="pro"`/Pro Flash,
     usando um personagem pronto como referência de estilo).
2. Crie as animações com os [nomes certos](#nomes-das-animações), só sul,
   norte e leste:
   - mob: `walk`, um ataque — `slash` (corpo a corpo), `shoot` (arqueiro)
     ou `cast` (conjurador) — e `death` (só sul basta);
   - NPC: só `walk` (eles quase não andam).
3. Baixe o ZIP: `https://api.pixellab.ai/mcp/characters/<id>/download`.
4. Gere a sheet:
   ```powershell
   python tools/build_pixellab.py ghoul.zip pl_mob_ghoul
   ```
   Cria `assets/chars/pl_mob_ghoul.png` e `.json`. NPC usa `pl_npc_<npc_id>`.
5. Em `data/appearance.json` → `mobs` (ou `npcs`):
   ```json
   "ghoul": {"native": true, "layers": ["pl_mob_ghoul"]}
   ```
   O cadáver (último quadro da `death`), a placa de nome no topo da arte e
   o pé no tile saem sozinhos do manifesto.
6. Importe e teste (F5 / `check_journey_v5.gd`). Registre em
   `assets/CREDITS.md`.

> ⚠️ **Regerou um mob que o `fix_sheets_v6.py` corrige** (lobo, esqueleto,
> Guerreiro Esqueleto, aranha, morcego)? Tire o id do `FIXES` do script —
> senão, ao rodá-lo, ele volta a gravar a versão **antiga** corrigida por
> cima da nova. Ver a [receita (b2)](#retocar-uma-sheet-ou-ícone-por-código-fix_sheets_v6py).

Ids compostos herdam do "parente": `skeleton_archer` sem entrada usa a de
`skeleton`. Sem entrada nenhuma, o mob cai no sprite estático ou no
retângulo colorido — nada quebra.

#### Custos reais das criaturas de bioma (12 mobs de bioma, 133 gerações)

| Lote | Mobs | Gerações | Por mob |
|---|---|---|---|
| 1 | Guerreiro e Xamã Presa-Rubra, Árvore Apodrecida, Bandoleiro, Javali Selvagem, Saqueador das Dunas | 63 | ≈ 10,5 |
| 2 | Múmia, Escorpião Gigante, Yeti, Espectro Gélido, Golem de Magma, Horror do Vazio | 70 | ≈ 11,7 |

O que funcionou (use como modelo para um mob novo):

- **Personagem**: `create_character` para humanoides de 32/48 px;
  **Pro Flash** (`create_character_pro_flash`) para corpos estranhos
  (escorpião, horror). Quadrúpede com template de animal (o Javali usou
  `bear`).
- **Animações** em **pixminimax** (mais barato): `walk` pelo template
  `walking`; ataque (`slash` ou `cast`) e `death` custom; só sul, norte e
  leste (oeste = espelho); `death` só no sul basta. Faça `estimate=true`
  antes de cada lote.
- **Retoque por código em vez de regerar**: quadros de magia cortados,
  manchas soltas e transparência foram consertados no
  `tools/build_mobs_v7_n2.py fix` (0 gerações) — rode-o **depois** do
  `build_pixellab.py`; a marca `"v7_n2_fix"` no manifesto evita retocar
  duas vezes. Se um walk lateral sair ruim, dá para trocar só a direção
  (o Golem de Magma usa o walk sul do v3 e o leste/norte de um grupo
  pixminimax: mova `animations/walkpm/<dir>` para `animations/walk/<dir>`
  na pasta do ZIP antes do build).
- **Ícone do material por código** (0 gerações): mapa de gradiente ou
  recolor de um ícone parecido (`build_mobs_v7_n2.py icons`,
  `tools/build_mobs_v7_n1_icons.py`).
- **Defeitos que sobraram** (aceitos por custo): xamã perde
  o cajado no cast lateral, rastro no golpe oeste do bandoleiro, cadáver
  achatado do saqueador, javali de costas anda pouco, escorpião escuro na
  areia, golem de costas parece de frente. Confira esses pontos (sobretudo
  a direção norte e o cadáver) antes de aceitar um mob novo.

Depois da arte: entrada em `data/mobs.json` com o `level` base ([Mob
novo](criaturas.md#mob-novo), [level base](criaturas.md#ajustar-o-level-base-de-um-mob)),
`appearance.json` (`native`), material em `items.json` com loot fixo, e
[colocar no bioma](mundo.md#colocar-um-mob-num-bioma-biome_mobs--spawn_min).

### Retocar uma sheet ou ícone por código (`fix_sheets_v6.py`)

Antes de gastar gerações para consertar um detalhe (cor errada, tamanho,
um quadro fraco), tente por código. O `tools/fix_sheets_v6.py`
corrigiu sem gerar nada: lobo grande demais (reduzido de quadro 76 → 60
px), esqueleto avermelhado (troca de paleta), capa saturada e walk sul
duro do Guerreiro Esqueleto, bote da aranha, perfil do morcego, pixels
brancos soltos no cabelo do player, arcos finos nos ícones e o ícone do
Escudo Arcano. Custo: **0 gerações**.

Como ele funciona:
- A **entrada é sempre a versão original no git**:
  `git show <SRC_REV>:assets/chars/<id>.png` (e o `.json`), com
  `SRC_REV = "3c14878"` (as sheets originais). A saída sobrescreve
  `assets/chars/<id>.png/.json` (ou o ícone em `assets/sprites/`). Por
  isso rodar de novo dá **o mesmo resultado** — não acumula correção em
  cima de correção.
- Cada correção é uma função `fix_<id>()` registrada no dicionário
  `FIXES`. O manifesto corrigido ganha `"v6_fix": "<o que foi feito>"`.

Rodar (na raiz do projeto, precisa de Python + Pillow e do git):

```powershell
python tools/fix_sheets_v6.py              # todas
python tools/fix_sheets_v6.py wolf bat     # só algumas (ids sem o prefixo pl_mob_)
python tools/fix_sheets_v6.py hair         # cabelo do player (plb_hair)
python tools/fix_sheets_v6.py icons        # ícones de arco e Escudo Arcano
& $godot --headless --path . --import
```

Para **acrescentar** uma correção (ex.: clarear o `pl_mob_goblin`):

1. Escreva `def fix_goblin() -> None:` copiando uma parecida — a do
   `skeleton` é o modelo de troca de paleta: `img, man = load("pl_mob_goblin")`,
   `recolor(img, fn)` (`fn` recebe `(r, g, b)` e devolve a cor nova ou
   `None` para manter) e `save("pl_mob_goblin", img, man, "nota")`. Para
   mexer quadro a quadro use `map_frames(img, man, fn, ["slash"])`
   (`fn(quadro, anim, direção, coluna)` devolve o quadro novo).
2. Registre em `FIXES`: `"goblin": fix_goblin,`.
3. Se a sheet já mudou depois do `SRC_REV` (foi regerada), a entrada do
   git estaria velha: troque o `SRC_REV` para um commit que tenha a sheet
   atual **antes** de qualquer correção.
4. Rode `python tools/fix_sheets_v6.py goblin`, importe e confira no jogo
   (F5) e no `check_journey_v5.gd`. Commit com PNG e JSON.

⚠️ Cuidados:
- **Regerou no PixelLab** um mob/ícone que está no `FIXES`? Tire o id de
  lá (ou troque o `SRC_REV` e revise a correção). Senão a próxima
  execução sem argumentos grava a versão antiga por cima.
- **`hair` depois de todo `build_pixellab.py --outfit`**: o build remonta
  o `plb_hair` a partir do ZIP, sem a limpeza. Se o cabelo for regerado
  de verdade no PixelLab, troque o `SRC_REV` antes (senão volta o cabelo
  antigo) e refaça as faixas de cor do criador (receita (d)).

### Variante de mob por código (`build_variants_v7.py`)

Um mob "novo" recolorindo um existente (Lobo → Lobo da Neve), **0
gerações**. Mesma silhueta e animações da base; muda a cor, os stats, o
nome e o material. Exemplo: `swamp_spider` (aranha do pântano, base
`spider`).

1. Em `tools/build_variants_v7.py`, no dicionário `VARIANTS`, copie a
   entrada de uma variante da mesma base (ex.: `sand_spider`) e troque o
   id, o nome, as cores e o material:
   ```python
   "swamp_spider": {
       "base": "spider", "biome": "forest", "name": "Aranha do Pântano",
       "groups": [
           Group("corpo", [(0.24, "#2c3a1c"), (0.40, "#4f6a30"), (0.51, "#7d9a4e")],
                 hue=(0, 40), sat=(0.25, 0.6), lum=(0.24, 0.6)),
           # ... (copie os outros grupos da sand_spider e troque as cores)
       ],
       "mods": {"hp": 1.05}, "color": [0.35, 0.5, 0.25, 1.0],
       "mat": {"id": "swamp_spider_silk", "base": "spider_silk", "name": "Seda do Pântano",
               "description": "…", "ramp": [(0.06, "#1b2414"), (0.5, "#7d9a4e"), (0.8, "#d6e6b0")]},
   },
   ```
   - `groups`: quais cores da base trocar (faixas `hue`/`sat`/`lum` em
     HSV — copie as da variante parecida, que já acham a pelagem, o osso
     etc.) e a **rampa** nova (pares luminância → cor, do escuro ao
     claro). Contorno e sombras são mantidos sozinhos.
   - `biome`: define o `level` base (meio da faixa: floresta 10,
     planícies 22, deserto 37, neve 55, cataclismo 85 — `BIOME_LEVEL`).
   - `mods`: multiplicadores de `hp`, `dmg`, `xp`, `speed` (e `defense`
     somada) aplicados **depois** da escala pela fórmula. Valem só para
     criar a variante. As que já existem foram balanceadas direto no
     `mobs.json`: para refazer a arte delas, use `--no-data`.
   - `"rank": "elite"` se for elite (veja `ice_troll`).
   - `mat`: material novo (ícone recolorido a partir do ícone `base`).
2. Rode só a nova, com prévia, e importe:
   ```powershell
   python tools/build_variants_v7.py swamp_spider --preview=C:/temp/prev
   & $godot --headless --path . --import
   ```
   Grava `assets/chars/pl_mob_swamp_spider.png/.json`, o ícone
   `assets/sprites/items/swamp_spider_silk.png` e as chaves novas em
   `mobs.json`, `appearance.json` e `items.json` (`--no-data` = só as
   imagens). Abra a prévia (base × variante, ampliada) e ajuste a rampa
   até ficar bom.
3. Para a checagem testar a variante, acrescente `"swamp_spider":
   "spider"` no `VARIANTS` do `tools/check_mobs_v7_v.gd` (ela confere
   silhueta igual, cores diferentes, ataque, morte, cadáver e loot) e
   rode-a.
4. [Coloque no bioma](mundo.md#colocar-um-mob-num-bioma-biome_mobs--spawn_min).

⚠️ A entrada é a sheet base **do git** em `SRC_REV = "0564d68"`. Se a base
for regerada/corrigida depois, troque o `SRC_REV` para um commit com a
sheet nova, senão a variante continua saindo da antiga.

### Ícone novo (32×32)

Exemplo: ícone do item `steel_helmet` (ou da magia `chain_lightning`).
Custo ≈ 10 gerações por lote de até 64 candidatos — junte vários ícones
num lote só.

1. No PixelLab, use `create_1_direction_object` com vista `sidescroller`,
   tamanho **32 px**, uma descrição por item. Comece a descrição pela mesma
   base usada nos ícones atuais (estilo medieval sombrio, fundo
   transparente, contorno escuro) para manter paleta e estilo.
2. Escolha o melhor candidato e salve o PNG **32×32, fundo transparente**,
   sem redimensionar:
   - item: `assets/sprites/items/<item_id>.png`
   - magia: `assets/sprites/spells/<spell_id>.png`
   O `SpriteLookup` acha pelo id; não precisa editar JSON.
3. Itens da mesma família (ex.: cajado de carvalho × arcano) precisam ser
   distinguíveis à primeira vista (cor/forma).
4. Importe (editor ou `--import`) e registre em `assets/CREDITS.md`
   (seção "Ícones").

> O `tools/build_assets.py` **não mexe** nos ícones (só nos
> sprites DCSS de reserva e projéteis), e os scripts de ícones da v3 foram
> apagados. Mas o `fix_sheets_v6.py icons` regrava os 4 ícones de arco e o
> `arcane_shield` a partir da versão antiga do git: se trocar um desses
> ícones, tire-o do `fix_icons` (ou não rode `icons`).

### Cor nova no criador de personagem

As cores da criação de personagem vêm de `data/character_options.json`; o jogo
recolore por shader (`assets/shaders/palette_swap.gdshader`), sem arte
nova. Custo: **0 gerações**. Exemplo: um cabelo **Ruivo-escuro**.

1. Em `data/character_options.json` → `options` → `hair`, copie uma opção
   e troque `id`, `name`, `swatch` e a rampa:
   ```json
   {"id": "ruivo_escuro", "name": "Ruivo-escuro", "swatch": "#7e3420",
    "ramps": {"plb_hair": ["#401810", "#5a2214", "#7e3420", "#9c4a30"]}}
   ```
   - `id`: snake_case, sem acento (vai para o save). `name`: o que aparece
     na tela. `swatch`: cor do quadradinho.
   - A rampa precisa ter **o mesmo número de cores** do `src` da regra da
     sheet (`rules.plb_hair.src` tem 4; `plb_base` 6; `plb_tunic` 6;
     `plb_pants` 4), **do escuro para o claro** — cada cor ocupa o papel da
     cor-chave original na mesma posição, então a sombra continua sombra.
     Tamanho errado = a cor é ignorada (aviso no console).
   - Pele: grupo `skin`, sheet `plb_base`. Roupa: grupo `outfit`, com
     rampa para `plb_tunic` **e** `plb_pants` (sem a de `plb_pants`, a
     calça fica com a cor original).
   - Opção com `"ramps": {}` = arte original (é o caso dos padrões).
2. Rode o jogo com um [save alternativo](../testes.md) para
   cair na criação de personagem sem apagar o seu save:
   ```powershell
   & $godot --path . -- --save-path=C:/temp/teste_v6/
   ```
   (apague `C:/temp/teste_v6/` para ver a tela de novo). Escolha a cor e
   olhe a prévia girando; marque "Ver equipamento inicial" para ver com
   as peças.
3. Rode o `check_appearance_v6.gd` ([Validações](../testes.md)):
   ele confere quantidades, rampas e se contorno, roupa de baixo e cinto
   continuam com a cor original.
4. Mudar o **padrão**: `defaults` no mesmo arquivo. Saves que tinham um id
   que você **apagou** caem no padrão sem erro.

⚠️ As `rules` (faixa HSV de cada sheet: `hue`, `hue_width`, `sat`, `val`,
e as cores-chave `src`) foram medidas nas PNGs **atuais** de `plb_base`,
`plb_hair`, `plb_tunic` e `plb_pants`. Se alguma for **regerada** (ou o
`build_pixellab.py --outfit` mudar as cores), refaça a análise: liste as
cores opacas da sheet, ache a faixa que pega só a pele/cabelo/tecido e
escolha 4–6 cores-chave do escuro ao claro; depois rode o
`check_appearance_v6.gd`, que **acusa vazamento** (shader pintando
contorno, roupa de baixo ou cinto). Mudou a conta do shader? Mude também
a emulação no check.

## Adicionar um sprite estático

Para ícones, projéteis e mobs/NPCs **sem** sheet PixelLab. O jogo procura
o PNG pelo **id**; não precisa editar JSON nem cena. (Para gerar um ícone
novo no PixelLab, veja a [receita (c)](#ícone-novo-3232).)

1. PNG **32×32 px** com fundo transparente (pixel art).
2. Salve com o nome **exatamente igual ao id**:

   | Para… | Salve em |
   |---|---|
   | mob sem sheet PixelLab | `assets/sprites/mobs/<mob_id>.png` (olhando para a esquerda) |
   | ícone de item | `assets/sprites/items/<item_id>.png` |
   | player sem sheet (reserva) | `assets/sprites/player/<class_id>.png` |
   | NPC sem sheet PixelLab | `assets/sprites/npcs/<npc_id>.png` |
   | projétil | `assets/sprites/fx/<spell_id ou fx>.png` (apontando para a direita) |
   | ícone de magia | `assets/sprites/spells/<spell_id>.png` |

3. Volte ao editor (importa sozinho e cria o `.png.import`, que **vai para o
   git**) ou rode o import headless.
4. **Licença**: só arte sua ou com licença livre aprovada (CC0, CC-BY,
   CC-BY-SA/GPL com créditos). Registre a origem em `assets/CREDITS.md`.
   Não use sprites do Tibia nem de outros jogos comerciais.

> Os sprites DCSS de reserva (`mobs/`, `player/`, `npcs/`) e os projéteis
> (`fx/`) são gerados por `tools/build_assets.py`. Ele **não**
> toca nos ícones (`items/`, `spells/`) nem no atlas do mapa; rodá-lo de
> novo só regrava esses sprites de reserva.

## Comandos para regenerar

| Arte | Comando |
|---|---|
| Personagens | `python tools/build_pixellab.py …` e depois `python tools/fix_sheets_v6.py` |
| Peças equipadas | `python tools/build_equipped_models.py` (quebrado, veja [Pendências](../pendencias.md#ferramentas)) |
| Variantes de criatura | `python tools/build_variants_v7.py <id> --no-data` |
| Chefes recoloridos | `python tools/build_bosses_v7.py <id> --no-data` |
| Lendários | `python tools/build_legendaries.py` |
| Montarias | `python tools/build_mounts.py` |
| Terrenos, biomas, transições e árvores | `python -B tools/build_relief.py` |
| Casas, arquitetura e cortes | `build_houses.py`, `build_architecture.py`, `build_courts.py --world-only` |
| Móveis do cenário | `python -B tools/build_furniture.py --world-only`. Sem a opção, também gera dados de itens e ícones. |
| Carroças e barcos | `python tools/build_vehicles.py` |
| Objetos de missão, relíquias, acessórios de templo e jangada | `python -B tools/build_world_props.py` |
| Trajes de NPCs | `python -B tools/build_npc_outfits.py` |
| Folhas antigas por cor | `build_npcs_v7.py`, `build_regional_npcs.py`, `build_inn_npcs.py`, `build_chars_<frente>.py` |
| Ícones por código | `build_icons_v8.py`, `_v9_t1`, `_v9_t2`, `_v14`, `build_specialization_icons.py`, `build_ring_icons.py`, `build_elixir_icons.py`, `build_invisibility_icons.py`, `build_clock_icons.py`, `build_map_icons.py` |
| Áreas no chão | `python tools/build_area_art.py` |
| Formas do Druida | `python tools/build_druid_forms.py` |
| Partículas | `python tools/build_vfx_textures.py` |
| Texturas da interface | `python tools/build_ui_textures.py` |
| Sons | `python tools/fetch_sounds.py <pasta>`, depois `build_sounds.py <pasta>` e `build_ambience.py <pasta>` |

⚠️ Antes de rodar um gerador, veja o que ele escreve e confira com `git diff` depois. Vários foram seguidos de
ajustes à mão ou de outro gerador, e rodá-los sozinhos desfaz esse trabalho:

- `build_item_variants.py` e `build_legendaries.py` redesenham as peças antes do acabamento de
  `build_unique_models.py`. No primeiro, passe só o id novo.
- `build_items_v12.py` e `build_regional_gear.py` apagam itens e saques mais novos. Continuam na pasta porque
  outros scripts usam as tabelas deles.
- `build_variants_v7.py` e `build_bosses_v7.py` sem `--no-data` voltam a vida e o dano antigos de quem já existe.
- `build_regional_npcs.py` troca a roupa de uma moradora de Lenhafria em `data/appearance.json`.

Depois de gerar PNGs ou sons, importe: `& $godot --headless --path . --import`.

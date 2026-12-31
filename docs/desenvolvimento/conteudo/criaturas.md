# Criaturas e regiões

## Mob novo

Todos os mobs usam a mesma cena `scenes/enemies/enemy.tscn`; o que muda é a
entrada em `data/mobs.json`.

1. Em `data/mobs.json`:
   ```json
   "zombie": {
     "name": "Zumbi",
     "level": 6,
     "rank": "normal",
     "max_hp": 90,
     "move_speed": 45.0,
     "aggro_range": 220.0,
     "attack_range": 28.0,
     "attack_damage": 9,
     "attack_cooldown": 1.5,
     "xp_reward": 80,
     "defense": 2,
     "visual": {
       "body_color": [0.4, 0.55, 0.35, 1.0],
       "body_size": [22, 28]
     },
     "loot": [
       { "item_id": "bone", "count": 1 },
       { "item_id": "gold_coin", "count": 12 },
       { "item_id": "iron_helmet", "count": 1, "chance": 0.05 }
     ]
   }
   ```
2. Campos:
   - `level` (int): **level base** — o level em que os números deste
     bloco (`max_hp`, `attack_damage`, `xp_reward`, `defense`) valem.
     No jogo o mob nasce com o level da região e os stats escalam pela
     fórmula (ver [Level base de mob](#ajustar-o-level-base-de-um-mob)).
     Também alonga o respawn (de 20 a 40 s). A placa mostra o level
     real e a **cor** do nome compara com o level do player.
   - `rank`: `normal`, `elite` (placa prateada, respawn 60 s) ou `boss`
     (placa dourada, barra de chefe no topo, respawn 600 s).
     Em masmorra, todos voltam só dois dias do jogo depois.
   - `family`: `beast`, `undead`, `frost`, `flame`, `plant`, `vermin`, `folk` ou `stone`. Decide a fraqueza e a
     resistência (`FAMILIES` em `scripts/combat/states.gd`). Sem o campo, nenhuma das duas.
   - `element` e `bleeds` (opcionais): o estado que o golpe dela deixa no jogador.
   - `neutral` (bool, opcional): no mundo aberto o mob só reage depois de
     sofrer dano. Em masmorras é ignorado.
   - `max_hp`, `move_speed` (px/s; ÷ 32 = tiles por segundo — 64 = 2
     tiles/s; o player anda 140), `aggro_range` (px; distância em que
     começa a perseguir), `attack_range`, `attack_damage`,
     `attack_cooldown` (s), `xp_reward`.
   - **Grade**: mob corpo a corpo ataca quando está num dos **8
     tiles vizinhos** do player — o `attack_range` dele **não é usado**
     (pode deixar ~28 por compatibilidade). Só os mobs `ranged` usam o
     `attack_range` (distância de tiro, em px).
   - `defense` (opcional): reduz o dano que o mob recebe (2 de defesa = −1).
   - `visual.body_color` `[r,g,b,a]`: cor do retângulo quando não há arte.
   - `visual.body_size` `[largura, altura]`: tamanho da colisão (limitada a
     26 px para caber no tile; só serve para projéteis e áreas — o
     movimento é pela grade). Sem sheet PixelLab, também define a
     **escala do sprite** estático: maior lado ÷ 28, entre 0,7× e 1,4× (ver
     [Escala](#ajustar-a-escala-de-um-mob-ou-personagem)).
3. **Loot** (vai para o **corpo**): cada entrada tem `item_id` e `count`.
   Opcionais:
   - `chance`: de 0.0 a 1.0 (0.05 = 5%). Sem o campo = sempre cai.
   - `only_during_quest: "<quest_id>"`: só cai enquanto a quest está ativa.
4. **Mob que ataca à distância**: acrescente o bloco `ranged` e aumente
   `attack_range` (é a distância de onde ele atira, se tiver **linha de
   visão**; se o player chegar a menos de 4 tiles, ele recua):
   ```json
   "attack_range": 200.0,
   "ranged": {
     "projectile_speed": 260.0,
     "projectile_range": 300.0,
     "color": [0.75, 0.6, 0.35],
     "fx": "enemy_arrow"
   }
   ```
   O dano do projétil é o `attack_damage`. `fx` = sprite em
   `assets/sprites/fx/<fx>.png` (existem `enemy_arrow`, `dark_bolt` e os
   das magias, ex.: `fire_bolt`, usado pelo Xamã Orc). O rastro e o
   impacto desse projétil vêm de `data/vfx.json` → `projectiles.<fx>` (ver
   [Efeito visual](magias-e-talentos.md#efeito-visual-novo-vfx)); `fx` sem entrada lá = sem
   rastro.
5. **Visual**: gere a arte no PixelLab e dê uma entrada `native` em
   `appearance.json` → `mobs` ([receita (b)](arte.md#mob-ou-npc-novo-pixellab)).
   Sem isso, cai num sprite estático `assets/sprites/mobs/<mob_id>.png`
   olhando para a **esquerda** (animado por código) ou no retângulo
   colorido. Ids compostos herdam a arte do "parente": um
   `cave_spider` sem arte própria usa a da `spider`.
6. Ponha o mob no mapa com um [spawner](#colocar-o-mob-no-mapa-spawner).

A placa (nome, nível, vida), o ponto no minimapa, o corpo e o marcador de
quest funcionam sozinhos para qualquer mob novo.

### Golpe com aviso (`swing`)

Sem este campo, o golpe corpo a corpo tira vida na hora. Com ele, a criatura prepara, bate e
recupera. O normal é citar um estilo de `data/swings.json`: `"swing": "beast"`.

| Estilo | Para | Área do pesado |
|---|---|---|
| `quick` | bichos pequenos e rápidos | `cell` |
| `beast` | feras que saltam | `line` de 3 |
| `sting` | ferrões, mais lentos e fortes que `beast` | `line` de 3 |
| `blade` | quem usa arma | `front`, 2 fileiras |
| `captain` | chefes com arma, pesado mais frequente | `front`, 2 fileiras |
| `brute` | gigantes e golens | `around` |
| `ooze` | slimes | `around` |

Mudar um estilo muda todas as criaturas dele. Para uma só, escreva o bloco inteiro no lugar do nome:

```json
"swing": {
	"windup": 0.5,
	"recover": 0.2,
	"heavy": { "every": 4, "windup": 0.9, "recover": 0.8, "power": 2.0, "area": "front", "depth": 2 }
}
```

- `windup`: preparação (s). No fim dela, a criatura avança um passo se o alvo se afastou
  só um. Erra quem deu dois, quem esquivou durante a preparação e, se ela estiver lenta, quem deu um.
- `recover`: tempo parada depois do golpe.
- `heavy`: um a cada `every` golpes marca o chão e tira `power` × `attack_damage` de quem estiver
  nas células, jogador ou aliado. `area`: `cell` (a do alvo), `front` (três à frente, em `depth`
  fileiras), `line` (reta de `depth` células) ou `around` (as oito em volta). Vale onde o corpo está, não o destino do passo.
- `ground` (dentro de `heavy`): efeito de `data/vfx.json` que marca o chão, usado pelos estilos de criatura grande.
- `attack_cooldown` conta do início da preparação. Se `windup + recover` for maior, vale a soma.
- Andar um tile leva 0,23 s: para dar tempo de reagir a pé, use ao menos 0,4 no leve e 0,8 no
  pesado. `check_swing` confere esses mínimos.
- Criatura com `ranged` ignora `swing`. Os chefes dos finais não o usam: a luta deles tem avisos próprios.
- Em chefe com `swing`, um segundo atordoamento em 4 s vira só lentidão (`BOSS_STUN_GRACE`).

### Golpe que alcança (`reach`)

Um golpe pesado que sai de longe, contra quem só foge. Cita um estilo do bloco `reach` de `data/swings.json`:
`"reach": "charge"`. Exige `swing`.

| Estilo | `kind` | O que faz |
|---|---|---|
| `charge` | `charge` | corre em linha até o alvo e `past` células além |
| `ram` | `charge` | o mesmo, mais lento e mais forte, com marca no chão |
| `pounce` | `pounce` | salta na célula do alvo; pega também as quatro em volta |
| `roots`, `chain`, `bandage`, `frost_chain`, `ember_chain` | `pull` | cordão reto que arrasta o jogador para perto; só muda a cor (`cord`) |

- `min` e `max`: distância em células. Também precisa de linha de visão e de caber na tela mais fechada (`SCREEN`).
- `cooldown` é só dele. Entre duas criaturas quaisquer há ao menos `TOGETHER` s, para o bando não investir junto.
- `miss`: recuperação quando não acerta ninguém, a hora de revidar. `recover` vale quando acerta.
- Atordoar cancela até no ar, e criatura lenta não começa. `check_reach` confere os três tipos.

### Efeitos do golpe do mob no jogador

Em `data/mobs.json`, campos opcionais. Use chance baixa e duração curta: há
uma folga de 4 s depois de prender ou atordoar (`Ailments.GRACE`).

```json
"crit_chance": 0.06,
"on_hit": [
	{ "kind": "poison", "chance": 0.2, "pct": 0.15, "duration": 4 },
	{ "kind": "slow", "chance": 0.2, "factor": 0.65, "duration": 2 },
	{ "kind": "root", "chance": 0.12, "duration": 1.2 },
	{ "kind": "stun", "chance": 0.1, "duration": 0.7 }
]
```

`pct` do veneno é a fração do dano do mob por segundo. Por script (armadilha,
chefe), chame direto o nó: `Ailments.of(player).root(1.5)`.

## Chefe (boss)

1. No mob, use `"rank": "boss"` e acrescente o bloco `boss` (tudo opcional):
   ```json
   "rank": "boss",
   "boss": {
     "enrage_below": 0.5,
     "enrage_speed_mult": 1.3,
     "enrage_cooldown_mult": 0.6,
     "summon": { "mob_id": "skeleton", "count": 2, "interval": 12.0, "max_alive": 4, "range": 300.0 }
   }
   ```
   - **Fúria**: quando o HP cai abaixo de `enrage_below` (fração), multiplica
     `move_speed` e `attack_cooldown` (menor = ataca mais rápido), deixa o
     chefe avermelhado e mostra "X entra em fúria!".
   - **Invocação**: a cada `interval` s, se o player estiver a até `range`
     px, cria `count` lacaios (`mob_id`) em **tiles livres** em volta (até 2
     tiles de distância; sem tile livre, invoca menos), com no máximo
     `max_alive` vivos ao mesmo tempo.
   - Efeitos visuais automáticos: aura vermelha na fúria (`boss_enrage`),
     portal no chão na invocação (`boss_summon`) e explosão na morte
     (`boss_death`) — qualquer mob com bloco `boss` ganha.
   - **Golpes próprios**: `PATTERNS` em `scripts/world/boss_patterns.gd` dá dois a cada `enemy_id`. Um golpe novo é uma
     função `_nome()` que agenda avisos com `_warn` e `_after`, mais o nome e a dica em `TEXTS`. Confira com
     `check_boss_patterns.gd -- --only=<id>`.
2. Coloque o spawner do chefe na última sala da dungeon (nome sugerido
   `BossSpawn`), com um [baú](mundo.md#baú-de-recompensa) e um `MapExit` de volta
   por perto.
3. Matar o chefe registra a vitória no save (`bosses_defeated`) e mostra
   "Chefe derrotado: X!". Ele volta quando o jogador sai e entra de novo.

## Colocar o mob no mapa (spawner)

> **No mundo (overworld)** os spawners são **gerados**: não ponha à mão em
> `world_overworld.tscn` (o gerador apaga). Para mudar quais mobs
> aparecem num bioma, edite `biome_mobs` ([receita](mundo.md#mudar-os-mobs-de-um-bioma-biome_mobs));
> para os 21 spawners das clareiras do Bastião, edite `TOWN_SPAWNERS` no
> `tools/build_overworld.gd` (`["ZombieSpawn1", Vector2(816, 784),
> "zombie"]`, posição em px no centro de um tile) e rode o gerador. A
> receita abaixo vale para as **dungeons** (e mapas feitos à mão).

1. No Godot, abra o mapa: `world_crypt.tscn` ou `world_cave.tscn`.
2. No painel **Scene**, selecione o nó raiz (`WorldCrypt`, `WorldCave`…).
3. Arraste `scenes/world/enemy_spawner.tscn` do FileSystem para dentro dele
   (ou botão direito → *Instantiate Child Scene…*).
4. Renomeie (F2) para algo como `ZombieSpawn1`.
5. No **Inspector**:
   - `Mob Id`: `zombie` (igual à chave em `mobs.json`);
   - `Respawn Delay`: deixe **−1** (automático pelo rank/level) ou ponha
     segundos fixos;
   - `Leash Range`: distância máxima que o mob persegue antes de voltar
     (padrão 360 px; 0 = sem leash);
   - `Enemy Scene`: pode deixar vazio (usa `enemy.tscn`);
   - `Fixed Level`: **0** = sorteia o level na faixa da região onde o
     spawner está (o normal); > 0 = sempre esse level.
   - `Active Radius` (40) / `Despawn Margin` (8): só valem
     em mapa com lado > 160 células (o overworld) — o spawner dorme com o
     player mais longe que isso. Em dungeon não mudam nada.
6. Posicione **no centro de um tile** (ver a próxima seção). Nunca dentro
   de uma `SafeZone` (o mob não fica lá e o checador acusa erro). Evite
   paredes, água funda e árvores.
7. **Ctrl+S** para salvar a cena.
8. Rode `check_tile_collisions` ([Validações](../testes.md)).
9. Confira se o spawner caiu na **região** certa (a faixa de level vem
   dela) — ver a próxima receita.

### Grupos de três (`Squad`)

`scripts/enemies/squad.gd` lê os pontos do mapa e reparte trios com protetor, atirador e apoio, sempre do mesmo jeito.
Vale em masmorras inteiras e nos acampamentos. Para uma criatura nova entrar, acrescente os papéis dela em `CAN`; se ela
não atira, o elemento em `SHOTS` escolhe o tiro.

## Região nova (faixa de level)

As regiões ficam em `data/regions.json` (autoload `WorldRegions`). Elas
dizem o level dos mobs que nascem ali, o tier do loot, o bioma dos
lendários e se a área avisa "Região perigosa".

1. **Ache as células** do retângulo. Célula = posição ÷ 32 (arredondando
   para baixo). No editor, posicione o mouse no canto do mapa e leia a
   posição no rodapé da viewport 2D, ou selecione um nó e veja `Position`
   no Inspector: `(640, -352)` → célula `(20, -11)`. Os mapas usam as
   mesmas células do TileMap (o bloco do Bastião vai de −50..49 ×
   −40..39; o mundo inteiro de −165..734 × −307..292). No mundo, o
   `--preview` do gerador ajuda a achar as células.

   > ⚠️ **Mapa `overworld`**: o `build_overworld.gd` **reescreve** as
   > regiões desse mapa a cada execução. Só sobrevivem as de id começando
   > com **`town_`** (as do Bastião, herdadas do mapa antigo). Para uma
   > região à mão no mundo, use `"id": "town_<algo>"` — ou, melhor, mude o
   > gerador/`world_layout.json` (faixas de bioma, acampamento).
2. Acrescente em `regions` (a ordem não importa, a `priority` decide):
   ```json
   {
     "id": "town_bandit_road",
     "name": "Estrada dos Bandidos",
     "map": "overworld",
     "biome": "forest",
     "level": [5, 7],
     "loot_tier": 2,
     "priority": 10,
     "rects": [[10, 20, 12, 8]]
   }
   ```
   - `rects`: lista de `[x, y, largura, altura]` em células (x, y = canto
     de cima à esquerda). Vários retângulos = uma região em "L" etc.
     `rects: []` = **o mapa inteiro** (use para a região de fundo do mapa,
     com `priority: 0`).
   - `priority`: quando retângulos se sobrepõem, vence o maior (convenção:
     0 = fundo, 10 = áreas, 20 = sala do chefe / acampamento, 100 = cidade
     segura; no mundo também 50 = ruína, 15 = passagem da cratera, 5 =
     arredores do Bastião).
   - `biome`: `forest`, `desert`, `plains`, `snow`, `cataclysm` ou
     `dungeon`. Em `dungeon`, ponha também `"loot_biome": "<bioma>"` (de
     qual bioma saem os lendários; padrão `forest`).
   - `safe: true`: zona segura — sem aviso, mob no level base, sem loot de
     tier.
   - `level`: `[min, max]`. O aviso vermelho aparece para quem tem level
     ≤ `min − 4`.
3. Mapa novo? O `map` é o `map_id` do `WorldManager`
   ([Mapa/dungeon novo](mundo.md#novo-mapa-ou-dungeon)). Dê a ele pelo menos uma
   região de fundo; sem região, os mobs nascem no level base e não há
   loot de tier.
4. Teste: `check_regions_v7.gd` (JSON e ranges) e, no jogo, entre na área
   com um personagem de level baixo (aviso) e olhe o nível nas placas.

## Ajustar o level base de um mob

Regra: **o `level` do `mobs.json` é o level em que aqueles stats valem.**
O mob que nasce em outro level escala por
`f(L) = 1 + 0,04(L−1) + 0,002(L−1)²` (HP/dano/XP × `f(level)/f(base)`,
defesa × raiz disso, velocidade quase igual — detalhes no topo de
`scripts/enemies/enemy.gd` e em [Level do mob](../arquitetura/mundo.md#level-do-mob-scriptsenemiesenemygd)).

- **Quer o mob mais forte em todo lugar?** Aumente `max_hp`/`attack_damage`
  (os números), não o `level`.
- **Mudou o mob de área** (ex.: um mob nv 4 que agora vive numa dungeon
  nv 12–14)? Suba o `level` para perto do **meio da faixa** onde ele mais
  aparece — assim os números do JSON continuam sendo o que o jogador vê
  ali, e nas outras áreas ele escala.
- Subir o `level` sem mexer nos números deixa o mob **mais fraco** nos
  levels abaixo do novo base (a razão fica < 1). Ex.: o Necromante (base
  21) num level 10 teria ~59% da vida (820 em vez de 1400).
- Previsão sem jogar: `Enemy.stats_at_level("orc", 15)` devolve `{hp,
  damage, xp, defense, speed}` (use num script de teste).
- O respawn automático usa o level real do último mob (20 a 40 s).
- Mudar a **fórmula** (constantes `LEVEL_LINEAR`, `LEVEL_QUAD`,
  `LEVEL_SPEED_*` no `enemy.gd`) muda todos os mobs: atualize a tabela
  `TABLE` do `tools/check_regions_v7.gd` e o [manual](../../manual/criaturas.md).

## Ajustar a escala de um mob ou personagem

Os personagens cabem em **~1 tile** (32 px); chefes e trolls
chegam a ~1,5 tile.

1. **Personagem PixelLab (`native`)**: é desenhado **1:1**, então o tamanho
   é o da arte. Para mudar, **gere de novo no tamanho certo** (32 px
   pequeno/humano, ~40 px grande, até 48 px chefe — ver
   [receita (b)](arte.md#mob-ou-npc-novo-pixellab)). O campo `"scale"` da
   entrada no `appearance.json` ainda multiplica o tamanho, mas qualquer
   valor diferente de 1 **distorce os pixels** — evite.
   - **Não passe de ~1,5 tile** (48 px de arte): o corpo invade os tiles
     vizinhos, a placa de nome fica longe e o golpe parece "errar".
   - O pé vem do `foot` do manifesto; a placa de nome, do topo real da arte;
     o corpo no chão (loot), do último quadro da `death`. Tudo sozinho.
2. **Mob sem sheet PixelLab** (sprite estático em `assets/sprites/mobs/`):
   `data/mobs.json` → `visual.body_size`. Escala do sprite = maior lado
   ÷ 28, limitada entre 0,7 e 1,4. Ex.: `[22, 28]` → 28 ÷ 28 = 1,0.
   (O `body_size` também é a colisão, limitada a 26 px.) O divisor geral
   fica em `data/appearance.json` → `defaults.scale.static_div` (maior =
   menores). O `defaults.scale.lpc` que está ali é resto do LPC e não
   afeta mais nenhum personagem.

Teste: F5 e compare o personagem com um tile do chão (a grama/pedra do
mapa tem exatamente 1 tile). O pé fica perto da borda de baixo do tile.

## Grupos de caça, clareiras e paradas de viagem

- **Grupos de caça**: defina em `hunt_sites` (`data/world_layout.json`) id,
  nome, bioma, faixas, célula, raio e missões. A espécie e a quantidade vêm de
  `quests.json`. Toda missão de abate nova sem `marker_map` precisa entrar em
  um grupo. Rode `build_overworld.gd` e depois `check_hunt_sites.gd` e
  `check_quest_areas.gd`.
- **Clareiras**: `clearings` define áreas fixas, sem objetos nem encontros. A
  de (12, 42) é usada por oito testes de combate; não remova.
- **Nova parada de viagem**: basta o NPC com `travel_net`, `travel_stop` e
  `arrive_cell`. Para arte própria, adicione um modelo `<rede>_<parada>` em
  `MODELS` de `tools/build_vehicles.py` (numpy e Pillow); sem ele, vale a arte
  do bioma. Depois rode `check_travel_vehicles.gd`.
- Se um desembarque mudar de lugar ao regenerar, atualize `new` em
  `data/geography_v5.json` (`check_expansion.gd` acusa).

# Save

Cada parte do jogo expõe `serialize() -> Dictionary` e `deserialize(data)`. O `SaveSystem`
(`scripts/globals/save_system.gd`) só junta os blocos e grava em JSON. São dez espaços
(`SLOT_COUNT`), um por personagem:

| Arquivo | O que é |
|---|---|
| `user://save_slot_<n>.json` | Save manual |
| `user://save_slot_<n>_auto_<1 a 3>.json` | Automáticos. O 1 é sempre o mais novo: `_shift_autos` empurra os outros |

- `slot_path`, `has_save` e `read_slot` recebem `(slot, auto := 0)`; `auto` 0 é o manual.
- `save_game` num espaço que não é o ativo apaga os automáticos que estavam lá, porque eram de outro
  personagem.
- `AutoSave` (`scripts/globals/auto_save.gd`) é um `Timer` filho do Main, criado só em partidas abertas
  pelo menu e desligado nos testes por script (`AutoSave.enabled`).

## Formato

`SAVE_VERSION = 8`. Blocos do arquivo:

| Chave | De onde vem | Conteúdo |
|---|---|---|
| `version`, `saved_at`, `map_name` | `SaveSystem` | Versão e o que a lista de partidas mostra |
| `name`, `class`, `appearance`, `flags` | `GameState` | Nome, arquétipo (recalculado no load), cores e flags |
| `player.position` | Player | Centro do tile lógico |
| `player.stats` | `Stats` | Vida, mana, vigor, XP, nível, `skills` e `skill_points` |
| `player.inventory` | `Inventory` | Espaços, ouro e ampliações |
| `player.equipment` | `Equipment` | Item de cada um dos 11 slots |
| `player.spells` | `SpellCaster` | Barra e ataque padrão (`primary`) |
| `player.perks` | `PerkSystem` | Ranks e pontos livres |
| `quests` | `QuestLog` | Etapa, progresso, decisões e prazos |
| `world` | `WorldManager` | Mapa, baús, chefes, itens colhidos, renascimentos e `life` (dados desde a última morte) |
| `legendaries` | `LegendaryRegistry` | Lendários já encontrados |
| `map_fog` | `MapFog` | Áreas visitadas, comprimidas em base64 |
| `map_pin` | `MapPin` | Marcador do jogador |
| `clock` | `GameClock` | Hora do jogo e descanso |
| `housing` | `Housing` | Casas, móveis, aluguéis, residência e recarga do Retorno |
| `mounts` | `Mounts` | Montarias compradas e a equipada |
| `road_events` | `RoadEvents` | Ritmo dos encontros |
| `story` | `Story` | Crônicas lidas e `legacy_crown` |

**Não é salvo**: criaturas vivas, corpos, bônus temporários, recargas, itens soltos no chão e estado
de tela. Os máximos de vida, mana e vigor são recalculados.

## Migrações

`SaveSystem.migrate(data)` roda no começo do load e não altera o arquivo, que só muda no próximo
save. Um arquivo de versão **maior** que a do jogo gera um aviso e tenta carregar.

| Versão | O que mudou |
|---|---|
| 2 | `appearance`. Sem ela, vale a aparência padrão |
| 3 | O mapa `town` virou `overworld`, nas mesmas coordenadas |
| 4 | A classe virou pontos de skill (`LEGACY_CLASS_SKILLS`), mais 1 ponto livre por nível |
| 5 | Árvores refeitas: os pontos de talento são devolvidos |
| 6 | Mundo de 900 × 600: posição e névoa convertidas por `scripts/world/geography.gd` |
| 7 | Relógio e casas. Quem ficaria dentro de uma parede nova vai para a célula livre mais próxima (`_unstick`) |
| 8 | Cidades ampliadas (993 × 661): posição, névoa e móveis da casa própria andam com a cidade |
| 9 | Roda única de talentos: pontos devolvidos, origem deduzida das skills |

Campo novo e opcional não exige versão nova: leia com um padrão. Só aumente `SAVE_VERSION` se o
formato antigo deixar de servir. O passo a passo está em
[Sistema com estado salvável](../conteudo/interface.md#adicionar-um-sistema-com-estado-salvável).

## Ordem do load

A ordem importa, porque alguns blocos dependem de outros:

1. Relógio, casas, encontros, marcador e montarias.
2. `WorldManager`: carrega o mapa salvo, sem fade.
3. Nome e aparência, antes do personagem, para o visual já nascer recolorido.
4. Player. Os **talentos vêm antes dos stats**: a vida extra dos passivos precisa existir antes de
   restaurar a vida salva.
5. `QuestLog`, que precisa do inventário para as missões de coleta, e `Story`.
6. Flags, lendários e névoa.

Item ou magia que não existe mais vira espaço vazio. Talento removido devolve o ponto.

## Save alternativo

`SaveSystem.resolve_save_path` aceita `-- --save-path=<arquivo ou pasta/>` ou a variável
`TIBIA_SAVE_PATH`, nessa ordem. `is_default_path()` diz se é o save real, e as checagens que jogam
abortam nesse caso. Uso no dia a dia:
[Ambiente](../ambiente.md#jogar-sem-mexer-no-seu-save).

# Como adicionar conteúdo

Receitas passo a passo. Quase tudo é editar JSON em `data/`. Antes de criar algo, veja as
[regras](../../regras/README.md) do assunto.

| Quero mexer em… | Página |
|---|---|
| Itens, armas, slots, lendários, saque | [Itens](itens.md) |
| Magias, habilidades, talentos, ramos, arquétipos, efeitos visuais | [Magias e talentos](magias-e-talentos.md) |
| Criaturas, chefes, spawners, regiões, grupos de caça | [Criaturas e regiões](criaturas.md) |
| Lojas, missões e diálogos | [NPCs, missões e história](npcs-e-missoes.md) |
| Crônicas, elenco, falas que mudam e finais | [Arquivos da história](historia.md) |
| Mundo, cidades, estradas, masmorras, baús, tiles | [Mundo e mapas](mundo.md) |
| Casas, móveis, tavernas, montarias | [Casas e montarias](casas-e-montarias.md) |
| Sheets, ícones e sprites | [Arte](arte.md) |
| Tema, atalhos, abas, estado salvável, tradução | [Interface e sistemas](interface.md) |

## Regras gerais

- **IDs** são `snake_case`, sem acento nem espaço. Eles ligam JSON, cena e nome do PNG.
- **Texto que o jogador vê** pode ter acento e exige [tradução](interface.md#traduzir-um-texto)
  para o inglês. Nomes de personagem seguem a [tabela de nomes](../../lore/nomes_personagens.md).
- **JSON** não aceita vírgula sobrando nem comentário.
- Os dados são lidos ao iniciar: basta rodar de novo com F5.
- **Tudo num mapa** fica no centro de um tile: `célula × 32 + 16`. Veja
  [Posicionar no centro do tile](mundo.md#posicionar-no-centro-do-tile-npc-spawner-baú).
- **Arquivos gerados** não se editam à mão, porque o gerador sobrescreve: `world_overworld.tscn`,
  `overworld_tiles.tscn`, `regions.json` (mundo), `hunt_sites.json`, `house_furniture.json`,
  `perks/wheel.json` e `docs/catalogo.html`.
- Item, magia ou talento removido vira espaço vazio nos saves antigos.
- Mudou itens, habilidades ou ícones? Rode `python tools/build_catalog.py` para atualizar o
  [catálogo](../../catalogo.html).
- Antes de testar, leia [como proteger o seu save](../testes.md#antes-de-rodar).

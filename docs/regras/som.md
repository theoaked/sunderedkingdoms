# Som

**Só gravação real.** Nenhum som sintetizado: o jogo já teve todos os efeitos gerados por código e o usuário mandou
trocar. O som deve ser realista, sem perder o tema, e dar satisfação, sobretudo no combate.

> **Ninguém ouviu ainda.** Efeitos, ambientes e música foram conferidos por medição (volume, afinação, emenda). Falta a
> aprovação do usuário, de ouvido. Quem não ouve não deve dizer que "soa bem".

## Origem

- **CC0 ou domínio público**, com a origem de cada gravação em [`assets/audio/SOURCES.md`](../../assets/audio/SOURCES.md).
  Nada entra sem essa linha.
- Sem gravação do objeto real, use outro som real no lugar (foley) e anote na tabela de substituições.
- **OpenGameArt e Freesound não aceitam programas.** Peça ao usuário que baixe pelo navegador.
  `tools/fetch_sounds.py` baixa só do Internet Archive e do National Park Service.
- As gravações originais ficam numa pasta **fora** do repositório.
- Exceção: a trilha do prólogo (`assets/intro/travessia.ogg`) não faz parte desta lista e não deve mudar.

## Onde mexer

| Quero… | Arquivo |
|---|---|
| Efeito novo ou ajuste | `tools/build_sounds.py` (receitas) e `tools/sound_kit.py` (mesa de edição) |
| Ambiente | `tools/build_ambience.py` |
| Música | `tools/build_music.py` |
| Quando cada som toca | `scripts/globals/game_audio.gd`, `scripts/audio/` e `scripts/enemies/enemy_voice.gd` |

Os sintetizadores antigos (`build_audio.py`, `build_footsteps.py`, `build_enemy_sounds.py`, `build_impacts.py` e
`build_ambient_events.py`) foram apagados. **Não os traga de volta do git**: eles escrevem por cima das gravações.

## Padrões

- **Três a seis tomadas** nos sons mais ouvidos (`nome.wav`, `nome_v2.wav`…). O sorteio não repete a última.
- **Combate em camadas**: balanço da arma, material do alvo e peso da arma. Machado, maça, martelo e o quarto golpe da
  sequência pesam mais. Crítico e golpe final têm som próprio.
- **Acertar soa mais forte que errar** (cerca de 4 dB).
- **Aviso do golpe pesado, esquiva, esquiva perfeita e retorno** têm som próprio. Aviso sonoro sempre acompanha um visual.
- Dano recebido fica mais forte conforme a parte da vida perdida.
- Criaturas têm voz por família, com limite de vozes ao mesmo tempo.
- Passos seguem o terreno e os quadros de contato da animação. Cada transformação tem o seu perfil.
- **O ambiente abaixa durante a luta.** Cada masmorra tem eco próprio, que não alcança a interface.
- Volumes separados: geral, efeitos, interface, ambiente e música.

## Música

- Composição própria, escrita em notas e tocada com amostras da VSCO 2 (CC0). Nove faixas: floresta, planícies, deserto,
  neve, cratera, cidade, masmorra, combate e chefe.
- A faixa de luta entra quando uma criatura começa a lutar por perto e sai 5 s depois da última.
- Lugar novo entra em `PLACES` (`scripts/audio/music.gd`); fora dali, toca a de masmorra.

Teste com `check_audio`, `check_footsteps`, `check_enemy_sounds` e `check_music`.

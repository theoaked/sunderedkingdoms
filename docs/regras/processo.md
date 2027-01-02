# Processo de trabalho

## Preferências do usuário

- Conversa em português do Brasil. Está fazendo o primeiro jogo em Godot: diga onde clicar e o que olhar.
- **Decida o menor sozinho** e pergunte só o importante.
- **Entregue dizendo como testar** em poucos passos, e avise que é preciso reabrir o jogo.
- Ele joga, sente e pede ajustes aos poucos. "Passou no teste" não é "aprovado".
- **Para mudança ampla de arte, quer ver imagens antes.** Mostre antes e depois, ou opções.
- **Economize o PixelLab**: código e ferramentas grátis primeiro; estimativa sempre.
- **Pode quebrar save antigo** em mudança de mecânica. Avise.
- Próximos passos grandes, como novo balanceamento ou as técnicas sem lugar na roda, só com o ok dele.

## Save e testes

- `user://` é a mesma pasta para o jogo, o editor e qualquer cópia do projeto. Um save real já pode ter sido perdido por
  causa de um teste. Use `APPDATA` descartável **e** `--save-path` em toda execução.
- Uma pasta de teste para cada processo. No máximo cinco Godots ao mesmo tempo.
- **Não encerre um processo que você não abriu**: pode ser o editor do usuário.
- `lutas.csv`, na pasta do save real, é o registro de luta dele. Leia; não mova nem edite.
- `check_perf_v7` e `check_opening*` exigem `--fixed-fps 60`. Tempo de carga medido com a máquina ocupada não vale.
- Mudou mecânica? Acrescente ou ajuste um `tools/check_*.gd` e a linha dele em [testes](../desenvolvimento/testes.md).
- Um teste novo carrega as classes em tempo de execução (`load`), para abrir mesmo sem o cache do editor.

## Arquivos gerados

Não edite à mão. Mude a fonte e rode o gerador.

| Arquivo | Fonte |
|---|---|
| `scenes/world/world_overworld.tscn`, `overworld_tiles.tscn`, `data/hunt_sites.json`, `data/house_furniture.json` e as regiões do mundo em `data/regions.json` | `data/world_layout.json` e `tools/build_overworld.gd` |
| `data/perks/wheel.json` | `tools/build_skill_wheel.py` e `tools/src_wheel/` |
| `assets/sprites/npcs/outfits.png` e `poses.json` | `data/npc_outfits.json` e `python -B tools/build_npc_outfits.py` |
| `assets/tiles/city_walks.png`, `wall_torch.png` e `torch_light.png` | `python -B tools/build_street_art.py` |
| `docs/catalogo.html` | `tools/build_catalog.py` |
| `docs/analise-mecanicas/arvore-dados.js` | `tools/build_skill_wheel.py` |
| Temas da interface | `tools/build_ui_textures.py` e `tools/build_ui_theme.gd` |

**Um gerador pode desfazer trabalho mais novo.** Antes de rodar, leia o que ele escreve; depois, confira o `git diff`. A
lista dos perigosos está em [Arte](../desenvolvimento/conteudo/arte.md#comandos-para-regenerar) e
[Itens](../desenvolvimento/conteudo/itens.md). Nunca mude a semente do mundo.

## Texto e tradução

- Escreva em português. Código: `Lang.t("Faltam %d.") % n`. Tradução em `data/i18n/en/`, no arquivo do assunto.
- `python tools/i18n.py check` tem de dar zero. [Passo a passo](../desenvolvimento/conteudo/interface.md#traduzir-um-texto).
- Texto de regra é curto e diz o que acontece. "Aposta" e "extra" já confundiram; "receber" e "arriscar" funcionaram.

## Documentação

| O quê | Onde |
|---|---|
| Regra do jogo para quem joga | `docs/manual/` |
| Padrão que toda mudança respeita | `docs/regras/` |
| Passo a passo e funcionamento | `docs/desenvolvimento/` |
| História completa | `docs/lore/` |
| O que mudou e por quê | `docs/historico/devlog.md` |
| O que falta | `docs/desenvolvimento/pendencias.md` |

- Um assunto num lugar só; as outras páginas apontam. Descreva o presente.
- **Plano e roteiro são temporários.** Cumpridos, viram entrada no devlog e saem. Exceção: o
  [plano de mecânicas](../analise-mecanicas/plano.html), cujas caixas o usuário marca depois de jogar.
- **Captura, comparação e referência visual não entram no repositório.** Use uma pasta temporária.
- Script de uso único sai depois de cumprir o papel. Se um teste precisa de um arquivo de apoio, ele vai em
  `tools/fixtures/`.
- Nada de nome, email ou caminho da máquina de alguém nos arquivos.

## Git

- Commit e push só a pedido. Mesclar na `main` local está liberado; avise depois.
- Mensagem de commit em inglês, no imperativo, como as anteriores.
- Outra sessão pode estar trabalhando na mesma pasta. Confira o `git status` antes de começar e não toque no que não é seu.
- Imagem e som novos vão com origem e licença em `assets/CREDITS.md` ou `assets/audio/SOURCES.md`.

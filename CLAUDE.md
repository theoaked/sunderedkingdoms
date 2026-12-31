# Reinos Partidos: regras do projeto

RPG 2D single-player visto de cima, inspirado em Tibia, em **Godot 4.6** e GDScript, para Windows (exporta também
para Linux). Personagem sem classe fixa, mundo contínuo de cinco biomas, combate em grade. Em inglês, *Sundered
Kingdoms*. O conteúdo é quase todo JSON em `data/`.

O usuário fala português do Brasil e está aprendendo Godot. Responda em português, com passos curtos para testar.

## Sempre

1. **Nunca toque no save real.** O Godot usa a mesma pasta para o jogo e para os testes. Rode com `APPDATA` numa pasta
   descartável **e** `-- --save-path=<pasta>/`.
2. **Push e commit só quando o usuário pedir.** Mesclar trabalho próprio na `main` local está liberado.
3. **Todo texto que o jogador vê precisa de tradução** em `data/i18n/en/`. `python tools/i18n.py check` tem de dar zero.
4. **Não edite arquivo gerado** (lista em [processo](docs/regras/processo.md#arquivos-gerados)). E não rode um gerador
   sem ler o que ele reescreve: alguns desfazem ajustes mais novos.
5. **Arte por código antes de geração paga.** PixelLab só no essencial, com o custo estimado antes.
6. **Mudança ampla de arte: mostre imagens antes** de implementar.
7. **Um assunto, um lugar.** Documentação diz como o jogo é hoje; o que mudou e por quê vai no
   [devlog](docs/historico/devlog.md).
8. **Diga o que não foi jogado.** Teste e simulador não substituem o usuário jogando ou ouvindo.
9. **Decida o que é menor sozinho.** Pergunte só o que muda o jogo ou não tem volta.

## Rodar e testar

PowerShell, na pasta do projeto, com `$godot` apontando para o executável de console do Godot 4.6:

```powershell
$appdataReal = $env:APPDATA
$env:APPDATA = "$env:TEMP\rp_teste"; $qa = "$env:TEMP\rp_save"
New-Item -ItemType Directory -Force $env:APPDATA, $qa | Out-Null

& $godot --headless --path . --script res://tools/check_skill_wheel.gd -- --save-path=$qa/   # uma checagem
python -X utf8 tools/i18n.py check                    # tradução
python -X utf8 tools/build_skill_wheel.py --check     # roda de talentos

$env:APPDATA = $appdataReal
```

- Saída 0 é sucesso; cada erro aparece como `FALHOU: …`. A lista por assunto está em [testes](docs/desenvolvimento/testes.md).
- Rode os testes do que mudou durante o trabalho e a bateria inteira no fim, até cinco por vez, cada um com pasta própria.
- Falhou com a máquina ocupada? Repita aquele teste sozinho antes de concluir.
- Classe nova ou PNG novo: rode `--headless --path . --import` antes dos testes.

## O que ler antes de mexer

| Vou mexer em… | Leia |
|---|---|
| Sprite, efeito, animação, luz, interface | [docs/regras/estetica.md](docs/regras/estetica.md) |
| Fala, missão, nome, lugar, personagem | [docs/regras/lore.md](docs/regras/lore.md) |
| Combate, talento, criatura, chefe, números | [docs/regras/gameplay.md](docs/regras/gameplay.md) |
| Som, música, ambiente | [docs/regras/som.md](docs/regras/som.md) |
| Gerador, teste, documentação, commit | [docs/regras/processo.md](docs/regras/processo.md) |

As regras dizem **o que** respeitar. **Como** fazer está nas [receitas](docs/desenvolvimento/conteudo/README.md) e
**como o código funciona**, na [arquitetura](docs/desenvolvimento/arquitetura/README.md). O que falta está em
[pendências](docs/desenvolvimento/pendencias.md).

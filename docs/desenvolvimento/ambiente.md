# Ambiente de desenvolvimento

## Abrir e rodar

1. Baixe o [Godot 4.6 Standard](https://godotengine.org/download/windows/) e extraia. Não
   use a versão `.NET`: o projeto não usa C#.
2. No Project Manager, **Import** → `project.godot` → **Import & Edit**. A primeira abertura
   importa os PNGs e cria `.godot/`, que é cache local.
3. **F5** roda o jogo a partir de `scenes/ui/start_menu.tscn`.

O zip do Godot traz também o `..._console.exe`: é o mesmo programa, com mensagens no terminal.
Use-o para os [testes](testes.md).

Nos exemplos em PowerShell desta documentação, `$godot` é o caminho do executável:

```powershell
$godot = "C:\caminho\Godot_v4.6.2-stable_win64_console.exe"
```

## Jogar sem mexer no seu save

O Godot guarda os saves em `%APPDATA%\Godot\app_userdata\TibiaLikeRPG\`. Essa pasta é **a mesma**
para o editor, o jogo e qualquer cópia do projeto. Para testar à parte, aponte outra pasta:

```powershell
& $godot --path . -- --save-path=C:/temp/teste/
```

- Tudo depois de `--` é argumento do jogo. A pasta é criada no primeiro save, e o terminal
  confirma com `SaveSystem: usando save alternativo em …`.
- Para usar com F5, abra o editor com a variável definida:

  ```powershell
  $env:TIBIA_SAVE_PATH = "C:/temp/teste/"
  & $godot --path . -e
  ```

- Ordem de prioridade: argumento, variável, padrão. O valor pode ser um arquivo `.json` ou uma
  pasta.
- Para abrir direto em inglês: `-- --lang=en`.

## Modo de teste

Configurado em `data/debug.json`:

| Campo | Efeito |
|---|---|
| `enabled` | Liga ou desliga o modo |
| `f10_gold`, `f10_perk_points` | O que `F10` concede |
| `f11_levels` | Níveis por `F11` |

Com ele ligado:

| Atalho | Efeito |
|---|---|
| `F7` | Solta na mira, em rodízio, meteoro, pancada no chão e morte de chefe. `Shift+F7` liga e desliga as marcas |
| `F8` | Os 15 lendários na mochila (pede espaços livres) |
| `F10` | Ouro e pontos de talento |
| `F11` | Sobe níveis, com os pontos de cada um |
| `F12` | Godmode: imortal, recursos infinitos, mata com um golpe. Não vai para o save |
| Botão direito, `T` ou `Y` no mapa-múndi | Teleporte |
| **Esc → Opções → Recursos de teste** | Multiplicador de XP, godmode, mapa revelado, mudar o nome e recursos avulsos |

Com `enabled` em `false`, esse submenu some, e com ele o ajuste de XP e a troca de nome.
Partidas novas começam sem ouro ou pontos extras. O que você conceder entra no save.

O **registro de luta** grava uma linha por combate em `lutas.csv`, ao lado do save: duração, golpes
levados e evitados, esquivas, habilidades e poções. Serve para comparar antes e depois de mexer no
combate.

O jogo exportado ignora `enabled`: os recursos de teste só aparecem se ele for aberto com
`-- --test-mode`.

## Exportar

Os presets **Linux** e **Windows Desktop** estão em `export_presets.cfg`. No editor: *Project →
Export*. Os executáveis ficam fora do git e devem ser distribuídos pelo GitHub Releases.

**Publicar uma versão**: anexe à release o `.exe`, o `.x86_64` e os dois arquivos de `launcher/`,
que são sempre os mesmos. Quem usa o iniciador recebe a versão ao abrir o jogo.

- Vale a release marcada como *Latest*; rascunho e *pre-release* não chegam a ninguém.
- O iniciador pega o primeiro `.exe` (menos o `.console.exe`) ou `.x86_64`, com qualquer nome, e
  compara o SHA-256 que o GitHub calcula. Trocar o arquivo de uma release também atualiza.
- Release sem o arquivo de um sistema não atualiza quem joga nele.
- O iniciador não atualiza a si mesmo. Teste: `python tools/check_launcher.py`.

## Estrutura do projeto

```
scenes/          Cenas .tscn e scripts de cena
  player/  enemies/  npcs/  combat/
  world/         Mapas world_<id>.tscn, TileMaps, spawner, baú
  ui/            HUD, menu com abas, loja, diálogo, mapas, criação
scripts/
  globals/       Autoloads: bancos de dados, save, talentos, opções
  combat/        Stats, SpellCaster, projéteis, corpos, efeitos de itens
  abilities/     Habilidades com script próprio
  allies/        Invocações
  enemies/       IA dos inimigos
  finales/       Lutas com mecânica própria dos dez finais
  inventory/  mounts/  npcs/  audio/
  visual/  vfx/  Personagens em camadas e efeitos
  world/         Troca de mapa, grade, spawners, casas, encontros
data/            Todo o conteúdo do jogo, em JSON
assets/          Arte, áudio, tema e fontes (ver CREDITS.md)
tools/           Geradores (build_*), checagens (check_*) e simulações (sim_*)
docs/            Esta documentação
evidencias/      Capturas e dados de referência usados por alguns testes
```

## Problemas comuns

- **"Cannot open project"**: selecione o `project.godot`, não a pasta.
- **Erros de tema na primeira importação** (`medieval_theme.tres`): o tema foi lido antes das
  texturas. Importe de novo; some na segunda vez.
- **Menus cinza**: confira se *Project Settings → GUI → Theme → Custom* aponta para
  `res://assets/ui/medieval_theme.tres`.
- **Retângulos coloridos no lugar dos sprites**: os PNGs ainda não foram importados. Espere o
  editor terminar ou rode `& $godot --headless --path . --import`.
- **Erros estranhos depois de um `git pull`**: feche o Godot, apague `.godot/` e abra de novo.
- **O mapa parece desatualizado**: apague `user://cache/`. É só cache, não é save.
- **Uma edição no mapa sumiu**: o mundo é gerado, e o gerador sobrescreve as cenas. Edite
  `data/world_layout.json`: veja [Mundo e mapas](conteudo/mundo.md).
- **Tabs no lugar de espaços nos `.md`**: o Godot converte ao salvar. Não edite Markdown na aba
  Script.

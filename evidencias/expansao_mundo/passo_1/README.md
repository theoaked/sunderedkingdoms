# Referência do mundo antes da expansão

Medição de 26/12/2026 referente ao [passo 1 do plano](../../../docs/historico/planos/expansao-mundo-e-cacadas.md). A cena medida ainda tem as dimensões originais. Guardar esta pasta para comparar com a futura geração.

- O [inventário do mundo](baseline.json) registra a semente, as coordenadas por ID, as tarifas, os grupos de inimigos, os percursos e o resultado da primeira execução.
- As [medições de desempenho](desempenho.json) guardam as três execuções independentes.
- A pasta [saves](saves/) contém cinco partidas sintéticas no formato 5. O arquivo `.gdignore` mantém os dados de teste fora da importação do jogo.

## Limites e contagens

Semente 20261222. Grade de 600 × 450 com 32 px por célula. A primeira célula é (−110, −230) e a última é (489, 219), inclusive. Foram registrados 23 assentamentos, incluindo as ruínas, 6 acampamentos, 12 NPCs de campo, 13 entradas de mapa, 25 baús e 8 pontos de viagem. O porto tem chegadas diferentes para barco e carroça.

| Bioma | Células | Caminháveis | Seguras | Caminháveis fora das zonas seguras | Água | Montanha | Pontos de surgimento |
|---|---:|---:|---:|---:|---:|---:|---:|
| Floresta | 42.221 | 33.185 | 3.575 | 30.807 | 336 | 617 | 91 |
| Planícies | 96.379 | 79.155 | 7.464 | 74.306 | 14.353 | 208 | 155 |
| Deserto | 55.700 | 43.749 | 4.910 | 40.572 | 9.727 | 425 | 94 |
| Neve | 63.340 | 45.467 | 3.732 | 43.042 | 4.007 | 3.219 | 141 |
| Cratera | 12.360 | 9.195 | 0 | 9.195 | 0 | 2.184 | 45 |
| **Total** | **270.000** | **210.751** | **19.681** | **197.922** | **28.423** | **6.653** | **526** |

As colunas se sobrepõem. Cada célula é classificada pelo bioma de `WorldRegions`. A grade estática determina se é caminhável. Água inclui mar, margens rasas e água congelada. Montanha corresponde ao piso `mountain_wall`. As áreas seguras incluem paredes e construções.

O jogo possui 38 espécies no mundo aberto. Foi medida a quantidade de inimigos ativos depois de atualizar os pontos de surgimento e esperar três quadros em cada um dos 23 assentamentos e 6 acampamentos. A amostra variou de 5 a 25 inimigos simultâneos, com 19 no Bastião e 25 nas Ruínas de Valgelo. Esse máximo se refere aos locais amostrados.

**Caso de “Seiva escura”** — os quatro pontos de Árvores Apodrecidas do mundo aberto ficam em (−106, −16), (90, 54), (73, 66) e (−8, 66). A missão exige três abates. Mesmo os dois pontos mais próximos estão separados por 29 passos ortogonais em linha de grade, antes de considerar obstáculos. A distribuição atual explica por que procurar ao redor de um único marcador pode deixar a caça incompleta.

## Percursos

O teste usa caminhos ortogonais na grade real. O algoritmo A* atribui custo 1 às vias identificadas pelo piso e às células livres em zonas seguras, e custo 25 aos demais pisos externos. A coluna de conexão mostra quantos passos ainda precisaram desse segundo tipo de piso. Os caminhos são uma aproximação reproduzível das estradas, incluindo suas descontinuidades.

Os tempos vêm de passos executados pelo `GridMover` do cavaleiro a 140 px/s, com física de 60 Hz, sem combate, desvios de criaturas, acelerações ou pausas. O percurso começa e termina nos centros dos assentamentos, exceto na chegada à entrada do Forte. O trecho externo mede a distância da última célula segura da origem até a primeira do destino ou até a entrada do Forte.

| Percurso | Passos totais | Trecho externo | Passos de conexão | Tempo simulado |
|---|---:|---:|---:|---:|
| Bastião → Altarrubra | 245 | 192 | 0 | 56,0 s |
| Bastião → Porto da Bruma | 569 | 524 | 20 | 130,1 s |
| Bastião → Solmorto | 255 | 210 | 21 | 58,3 s |
| Bastião → Fortefrio | 313 | 275 | 0 | 71,6 s |
| Altarrubra → Porto da Bruma | 324 | 271 | 20 | 74,1 s |
| Altarrubra → Solmorto | 270 | 208 | 17 | 61,7 s |
| Altarrubra → Fortefrio | 316 | 275 | 1 | 72,2 s |
| Porto da Bruma → Solmorto | 462 | 433 | 2 | 105,6 s |
| Porto da Bruma → Fortefrio | 578 | 537 | 19 | 132,1 s |
| Solmorto → Fortefrio | 586 | 545 | 18 | 134,0 s |
| Bastião → Aldeia do Musgo | 150 | 117 | 11 | 34,3 s |
| Solmorto → Duna Partida | 114 | 84 | 0 | 26,1 s |
| Duna Partida → Forte dos Bandidos | 309 | 293 | 3 | 70,6 s |

Para os dez pares de grandes cidades, a mediana é de 320 passos entre centros e 275 entre os limites das zonas seguras. Na próxima comparação, usar os mesmos pares e calcular também a variação percentual de cada um.

## Desempenho

Foram feitas três execuções consecutivas, cada uma em um processo do Godot 4.6.2, modo de compatibilidade OpenGL, GeForce RTX 5070 Ti, 1280 × 720, sincronização vertical desligada. As três passaram nas 97 verificações. As coordenadas, contagens, trajetos e estados dos saves coincidiram.

| Métrica | Execução 1 | Execução 2 | Execução 3 |
|---|---:|---:|---:|
| Entrada em partida nova | 2,967 s | 2,934 s | 2,921 s |
| Quadro mediano na praça | 9,886 ms | 9,883 ms | 9,886 ms |
| Percentil 95 do quadro | 11,388 ms | 11,574 ms | 12,093 ms |
| Primeira abertura do mapa | 18,392 ms | 17,976 ms | 17,783 ms |
| Segunda abertura | 12,786 ms | 12,671 ms | 12,681 ms |
| Terceira abertura | 13,357 ms | 12,760 ms | 13,020 ms |
| Memória estática do Godot | 210,2 MiB | 210,2 MiB | 210,2 MiB |
| Memória de vídeo informada pelo Godot | 138,1 MiB | 138,1 MiB | 138,1 MiB |

A entrada inclui carregar a cena principal, selecionar o cavaleiro e aguardar os oito primeiros quadros do teste. Após 45 quadros de aquecimento, foram medidos 120 intervalos entre quadros na praça inicial. A abertura do mapa vai da solicitação da aba até o fim do primeiro quadro desenhado. A memória indica os contadores internos do Godot nesse local. Combate intenso, caminhada contínua e o consumo total do processo no Windows ficam fora dessa medição.

## Partidas para testar a migração

O diagnóstico usou apenas saves temporários novos. Para cada cenário, salvou, copiou, recarregou pelo sistema do jogo e conferiu posição, capacidade e missão. O teste preparou os itens e as descobertas diretamente para tornar as condições repetíveis.

| Arquivo | Local e célula | Espaços | Missão da bolsa | Paradas descobertas |
|---|---|---:|---|---:|
| [Praça](saves/praca_60.json) | Bastião (0, 0) | 60 | Bloqueada | 1 |
| [Oficina](saves/oficina_80.json) | Bastião (−13, −19) | 80 | Disponível | 1 |
| [Campo](saves/campo_80_ativa.json) | Floresta (54, −46) | 80 | Ativa | 8 |
| [Forte](saves/forte_80_bolsa.json) | Interior do Forte (7, 20) | 80 | Pronta para entrega | 8 |
| [Recompensa](saves/oficina_100_concluida.json) | Bastião (−13, −19) | 100 | Concluída | 8 |

A contagem de descobertas usa a névoa das chegadas. Uma parada liberada desde o início, como a Enseada, só entra na contagem se tiver sido revelada. No futuro, testar a migração com **cópias** destes arquivos em pastas temporárias. Preservar os originais desta referência.

## Como repetir a medição

Executar a partir da raiz do projeto, no PowerShell, com o executável do Godot 4.6.2 disponível como `godot`. Cada chamada deve usar uma pasta nova. O teste exige a opção `--baseline` e recusa o caminho de save padrão ou uma pasta com arquivos.

```powershell
$pasta = Join-Path $env:TEMP ([guid]::NewGuid().ToString())
New-Item -ItemType Directory -Path $pasta | Out-Null
godot --disable-vsync --position -32000,-32000 --resolution 1280x720 --path . --script res://tools/check_world_baseline.gd -- --baseline --save-path="$pasta/"
```

O relatório e as partidas são gravados em `$pasta`. Comparar o novo relatório por ID com [a referência original](baseline.json). Após a mudança de Baltar, adaptar a preparação das partidas novas no [diagnóstico](../../../tools/check_world_baseline.gd) e manter os saves antigos para validar a migração separadamente.

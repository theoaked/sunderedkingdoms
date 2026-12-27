# Mundo expandido, comparado com o passo 1

Medição de 26/12/2026 no mundo final (900 × 600, com grupos de caça e veículos).

- `mapa_completo.png`: mapa inteiro, 1 pixel por célula.
- `baseline.json`: inventário e percursos, mesmo formato do passo 1.
- `desempenho.json`: duas execuções do mundo antigo e duas do novo, alternadas, uma por vez, 1280 × 720, sem vsync.
- `testes.txt`: resumo da suíte completa.

## Percursos

Entre as cinco grandes cidades, o trecho externo cresceu 47% na mediana (centro a centro, 40%). A meta era 30%.

| Percurso | Trecho externo antes | Agora | Tempo antes | Agora |
|---|---:|---:|---:|---:|
| altarrubra → fortefrio | 275 | 457 | 72 s | 114 s |
| altarrubra → porto_bruma | 271 | 340 | 74 s | 90 s |
| altarrubra → solmorto | 208 | 317 | 62 s | 87 s |
| bastiao → altarrubra | 192 | 304 | 56 s | 82 s |
| bastiao → fortefrio | 275 | 354 | 72 s | 89 s |
| bastiao → musgo | 117 | 180 | 34 s | 48 s |
| bastiao → porto_bruma | 524 | 694 | 130 s | 171 s |
| bastiao → solmorto | 210 | 313 | 58 s | 82 s |
| duna → dg_forte | 293 | 394 | 71 s | 92 s |
| porto_bruma → fortefrio | 537 | 839 | 132 s | 203 s |
| porto_bruma → solmorto | 433 | 627 | 106 s | 155 s |
| solmorto → duna | 84 | 130 | 26 s | 37 s |
| solmorto → fortefrio | 545 | 700 | 134 s | 171 s |

## Área e população

| Bioma | Caminhável fora das zonas seguras, antes | Agora | Pontos antes | Agora |
|---|---:|---:|---:|---:|
| cataclysm | 9195 | 18560 | 45 | 98 |
| desert | 40572 | 85452 | 94 | 199 |
| forest | 30807 | 65881 | 91 | 176 |
| plains | 74306 | 153549 | 155 | 348 |
| snow | 43042 | 89808 | 141 | 286 |

## Desempenho

| Medida | Antes | Agora |
|---|---:|---:|
| Entrada no mundo | 3364.2 ms | 4519.1 ms |
| Quadro médio | 9.5 ms | 10.3 ms |
| Quadro p95 | 10.1 ms | 11.7 ms |
| Memória estática | 223.2 MB | 332.8 MB |
| Memória de vídeo | 141.6 MB | 148.9 MB |

Voltar de uma masmorra leva ~0,74 s (era ~0,50 s), sob a tela escura.

## Falhas restantes da suíte

Já existiam antes da expansão: `check_abilities_v9_t1` (Estrepes), `check_paperdoll`, `check_journey_v5` (altura do nome de NPCs), `check_tile_collisions` (vendedores dentro de casas) e `check_perf_v7` (caminhada sintética). A oficina de Duna soma um caso novo do mesmo tipo em `check_tile_collisions` e três em `check_journey_v5`.

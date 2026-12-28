# Combate

## Movimento

O mapa é uma grade de tiles de 32 px. Você e as criaturas andam de centro em centro.

- **Uma criatura por tile.** Se o caminho estiver ocupado, você só vira para ele.
- **Diagonal** leva 1,4 vez o tempo de um passo reto e não corta quina de parede.
- Projéteis e áreas de magia não ficam presos à grade.

## Atacar

- **Golpe**: acerta o tile mirado e os dois vizinhos, em arco. Lanças acertam 2 tiles
  em linha.
- **À distância**: projéteis param em parede, árvore e água funda.
- **Magias em ponto mirado** caem onde está a mira ou no alvo travado.

### Travar a mira

`Tab` ou `L3` trava no inimigo visível mais perto da mira, a até 10 tiles. De novo,
passa para o próximo; sem outro alvo, solta. Com a mira travada, ataques e magias vão
nele mesmo que o cursor esteja em outro lugar. Ela solta quando o alvo morre, sai da
tela ou se afasta demais.

## Dano e defesa

- **Golpe** = (16 + ataque da arma) × skill da arma × talentos e bônus. O tipo da arma
  ajusta velocidade e força: veja [Tipos de arma](equipamento.md#tipos-de-arma).
- **Crítico** multiplica por 1,5 (katanas, por 2,25).
- **Defesa**: cada 2 pontos tiram 1 do dano recebido. O mínimo é sempre 1.
- **Resistência a dano** entra depois da defesa e para em 60%.
- **Queimadura e veneno** ignoram a defesa.

| Número na tela | Significado |
|---|---|
| Branco | Dano normal no inimigo |
| Amarelo, maior, com `!` | Crítico |
| Verde, com `+` | Cura |
| Vermelho | Dano que você recebeu |

## Como os inimigos agem

- Quem luta de perto persegue desviando de obstáculos. Quem atira mantém distância e
  precisa de linha de visão.
- A perseguição termina se você se afastar bastante ou entrar numa cidade. O inimigo
  volta para casa e recupera a vida.
- Alguns golpes podem ser críticos, prender, atordoar, retardar ou envenenar. Os
  efeitos aparecem ao lado do orbe de vida.
- **Criaturas neutras** têm um anel âmbar na placa e só reagem se levarem dano: veja
  [Criaturas](criaturas.md#criaturas-neutras).

## Corpos e saque

Quem morre deixa um corpo com o saque. Chegue perto, interaja e use **Pegar** ou
**Pegar tudo**. O que não couber na mochila fica no corpo.

| Corpo | Dura |
|---|---|
| Com saque | 60 s |
| Vazio | 10 s |
| Com item lendário | 300 s |

O ouro e os itens extras dependem da [região](mundo.md#regiões-e-perigo).
Vencer criaturas acima do seu nível rende mais.

## Morte

O jogo para e mostra quem derrubou você, os últimos golpes e o que ganhou desde o
último renascimento. Você revive na cidade ou vila **conhecida** mais próxima, com as
barras cheias. **Não perde itens, ouro nem XP.**

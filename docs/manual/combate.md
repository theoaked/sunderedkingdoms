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

### Esquivar

`Espaço` ou `B` rola 2 passos para onde você anda, sem levar dano no caminho. Parado, você se
afasta de quem está à frente; andando contra um inimigo, sai de lado. Gasta 12 de vigor e recarrega
em 1 s. Com menos vigor que isso também funciona, mas a recarga sobe para 3 s.
Os rolamentos dos talentos vão mais longe e têm recarga separada.

**Esquiva perfeita**: rolar nos últimos 0,2 s do aviso não gasta vigor nem recarga e deixa seu
próximo golpe 50% mais forte por 2,5 s. Um clarão dourado confirma.

**Atravessar o inimigo**: o **Corte Transpassante** (Guerreiro) e o **Corte da Penumbra** (Assassino)
são golpes comuns até você acertar uma esquiva perfeita. Aí o próximo **golpe padrão** corpo a corpo já
sai como eles: leva você ao outro lado do inimigo, a até 5 tiles, cortando todos no caminho, sem gastar
vigor. Qual deles sai é o que está em **Contragolpe**, no menu de talentos (veja
[Contragolpe](talentos-e-magias.md#contragolpe)).

- O slot do golpe acende e mostra o contragolpe que vai sair. Com a habilidade na barra, o botão dela
  também funciona.
- Apertar o ataque durante a esquiva vale: o corte sai assim que ela termina.

- **Transpassante** faz sangrar.
- **Penumbra** corrói com sombra, e o próximo Golpe pelas Costas em 3 s vale como pelas costas.
- Um encantamento de arma também entra: com a Lâmina Flamejante, o corte queima e sangra.
- Sem lugar livre do outro lado, sai o golpe comum.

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
- **Golpes com aviso**: toda criatura de corpo a corpo prepara o golpe antes de bater. Atordoar
  durante a preparação cancela. Os chefes têm uma folga de 4 s entre um atordoamento e outro.
  - **Leve**: só a pose. A criatura avança atrás de quem deu um passo só: afaste-se dois, esquive ou
    deixe-a lenta.
  - **Pesado**: pinta o chão de vermelho, tira de 1,6 a 2 vezes o dano e deixa a criatura parada logo
    depois, que é a sua vez. Para sair andando, comece assim que a marca aparecer. No último instante,
    só a esquiva salva.
- **Cada tipo marca um desenho**, e a melhor saída muda:

  | Criaturas | Marca | Saída |
  |---|---|---|
  | Ratos, aranhas, goblins, morcegos | O seu tile | Qualquer lado |
  | Lobos, javalis, cães, escorpiões | Três tiles em linha reta | De lado |
  | Esqueletos, orcs, bandidos, guardas | Duas fileiras à frente | De lado ou para trás dela |
  | Trolls, golens, múmias, slimes | Tudo em volta dela | Para longe |

- Arqueiros e magos não preparam: o projétil já é o aviso. Os chefes dos finais avisam os golpes
  fortes, mas o golpe comum deles ainda sai na hora.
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

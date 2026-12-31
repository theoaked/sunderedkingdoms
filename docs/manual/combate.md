# Combate

## Movimento

O mapa é uma grade de tiles de 32 px. Você e as criaturas andam de centro em centro.

- **Uma criatura por tile.** Se o caminho estiver ocupado, você só vira para ele.
- **Só em quatro direções**: cima, baixo, esquerda e direita. Não há passo na diagonal.
- Projéteis e áreas de magia não ficam presos à grade.

## Atacar

- **Golpe**: acerta o tile mirado e os dois vizinhos, em arco. Lanças acertam 2 tiles
  em linha.
- **À distância**: projéteis param em parede, árvore e água funda.
- **Magias em ponto mirado** caem onde está a mira ou no alvo travado.

### Vigor, mana e ritmo

- Todo golpe básico gasta vigor. Segurar o botão esvazia a barra em qualquer nível.
- **A Faísca do Vento e a Flecha Simples levam 0,3 s** para sair, e você anda a 40% da velocidade enquanto isso. Elas vão
  para onde você mira no disparo. Esquivar ou usar uma técnica interrompe; levar um golpe, não.
- **Quem é atingido de longe corre** até você, se lutar de perto. Chefes não correm.
- **Sem vigor o básico ainda sai**, com metade da força.
- **Acertar uma técnica de vigor devolve** 8 + 8% do vigor máximo, uma vez por uso. Acertar a
  Faísca do Vento devolve mana.
- Em luta, vigor e mana voltam mais devagar: 80% do normal no nível 1, 35% do nível 30 em diante.
- Com o nível, as técnicas ganham força e o básico perde. No nível 50, uma técnica corpo a corpo bate
  80% mais, e o básico, 36% menos. No nível 1 nada muda.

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
- **Defesa**: contra golpes fortes, cada 2 pontos tiram perto de 1 do dano. Contra golpes fracos ela rende
  menos, e nunca zera o dano.
- **Resistência a dano** entra depois da defesa e para em 60%.
- **Queimadura e veneno** ignoram a defesa.

| Número na tela | Significado |
|---|---|
| Branco | Dano normal no inimigo |
| Amarelo, maior, com `!` | Crítico |
| Verde, com `+` | Cura |
| Vermelho | Dano que você recebeu |

### Estados e reações

Golpes de um elemento deixam um **estado** no alvo, mostrado na placa (três por vez, no máximo). Um segundo golpe,
do elemento certo, causa uma **reação**:

| Reação | Como | O que faz |
|---|---|---|
| **Descarga** | Raio em quem está molhado | Salta para até 3 vizinhos, com 60% do dano, e trava por 0,5 s |
| **Estilhaço** | Golpe pesado em quem está gelado | O gelo quebra: 70% do dano nele e em volta |
| **Combustão** | Fogo e veneno juntos | Explode o que faltava queimar, com sobra |
| **Banquete** | Sombra em quem sangra | Cura você, no máximo uma vez a cada 0,6 s |
| **Vapor** | Fogo em gelado, gelo em queimando | Apaga os dois e deixa o alvo molhado |
| **Fogo no mato** | Fogo em quem está ao lado de um arbusto, ou mirado no próprio arbusto | O arbusto queima e fere quem ficar perto |
| **Água eletrificada** | Raio numa poça ou em água rasa | Choque por 2,4 s em todo inimigo dentro da água: perto de 60% do golpe |
| **Nuvem em chamas** | Fogo na Nuvem Tóxica | A nuvem explode com todo o dano que ainda faltava |

- **Acenda o mato antes da luta**: mire num arbusto com um projétil de fogo, como a Seta de Fogo, e ele queima por 6 s. Com o
  mouse, vale o arbusto sob o ponteiro; no controle, o primeiro do caminho. As chamas também queimam você. O arbusto
  volta quando o mapa carrega de novo.
- O talento **Rastro de Brasas**, ligado à Seta de Fogo na roda do Mago, deixa chamas onde a seta termina, com ou sem
  arbusto. Essas duram 3 s e não ferem você.
- Áreas de fogo, como Meteoro, Onda Flamejante e Mar de Chamas, acendem até 3 arbustos por impacto.
- Quem está na **água** conta como molhado e não queima.
- **Marcado** recebe 10% mais dano de tudo. Marcam: as maldições do Bruxo, o dano sombrio ao longo do tempo e, com o
  talento **Olho de Águia**, a flecha que acerta a 5 passos ou mais.
- A mesma reação espera 1,5 s para se repetir no mesmo alvo.
- **Vale contra você também**, com menos força. Se estiver queimando, procure água.

### Gelo, poça e raio no chão

O chão guarda o elemento e reage ao próximo:

1. **Gelo.** O talento **Geada Rasteira**, ligado à Lança de Gelo na roda do Mago, deixa gelo por 4 s onde a lança
   termina. Inimigos em cima ficam gelados e mais lentos.
2. **Poça.** Fogo derrete o gelo. A reação **Vapor** também deixa uma poça, sem precisar de talento. Ela dura 5 s e
   molha quem pisa, você inclusive: serve para apagar o fogo. Gelo na poça a congela de novo.
3. **Choque.** Raio na poça atinge todos os inimigos dentro dela. O choque não fere você.

Ficam no máximo 6 manchas no chão; a mais antiga some.

### Famílias e fraquezas

Toda criatura pertence a uma família. A fraqueza dá **25% mais dano**, e a resistência, **25% menos**; ninguém é
imune. A placa mostra o símbolo da fraqueza.

| Família | Exemplos | Fraca contra | Resiste a |
|---|---|---|---|
| Fera | Lobo, javali, troll, rato | Fogo | Gelo |
| Morto-vivo | Esqueleto, múmia, necromante | Sagrado | Sombra |
| Gelo | Yeti, espectro gélido | Fogo | Gelo |
| Fogo | Cão infernal, slime de lava | Gelo | Fogo |
| Planta | Slime, árvore apodrecida | Fogo | Raio |
| Praga | Aranha, escorpião | Gelo | Veneno |
| Gente | Goblin, orc, bandido | Veneno | Sagrado |
| Pedra | Horror do vazio, Capataz | Raio | Veneno |

Um encantamento de arma nunca enfraquece o golpe: contra quem resiste, só o dano que ele soma cai.

### Cura e chefes

- **Poções** curam uma parte fixa e uma parte da sua vida máxima, e têm **recarga de 9 s**, a mesma para
  todas. Uma luta comum pede no máximo duas.
- **Diante de um chefe**, cura de magia, dreno e roubo de vida têm fôlego curto: 30% da vida máxima de
  uma vez, e depois 0,8% por segundo. Poções, barreiras e regeneração continuam inteiras.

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

- **Golpes que alcançam**: fugir em linha reta não basta. Lobos, chacais e javalis investem, aranhas saltam sobre
  você, e entes, trolls, múmias, yetis e golens de magma puxam quem está na linha. O chão se marca antes: dê um passo
  para o lado ou role. Quem erra fica parado por mais de um segundo, sua melhor chance de bater.
- Arqueiros e magos não preparam: o projétil já é o aviso. Os chefes dos finais avisam os golpes
  fortes, mas o golpe comum deles ainda sai na hora.
- Alguns golpes podem ser críticos, prender, atordoar, retardar ou envenenar. Os
  efeitos aparecem ao lado do orbe de vida.
- **Grupos de três**, em masmorras e acampamentos, dividem papéis. A ordem em que você os derruba muda a luta:
  - **Escudo azul**: enquanto está de pé, os companheiros a até 4 tiles levam 45% menos dano.
  - **Seta laranja**: atira de longe e tem menos vida.
  - **Cruz verde**: a cada 6 s prepara um canto que cura ou fortalece os outros. Atordoar interrompe.
- **Chefes de masmorra** têm dois golpes próprios cada um. O nome e a dica aparecem na primeira vez da luta. Eles
  mostram um, depois o outro, e com menos de 45% da vida emendam os dois. Enquanto prepara, o chefe fica parado.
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
barras cheias. **Não perde itens, ouro nem XP.** Qualquer tecla pula a animação.

Em masmorra com um [altar](mundo.md#altares-e-aposta) aceso, você também pode **tentar de novo no altar**: quem você
já derrubou continua no chão, e o chefe volta com a vida cheia. Contra chefes, a tela mostra quanto de vida
faltava e a sua melhor tentativa.

# Equipamento e inventário

O [catálogo](../catalogo.html) mostra os 658 itens com atributos e onde encontrar
cada um. Abra o arquivo no navegador. Esta página explica as regras.

## Mochila

- Começa com **20 espaços**. Itens empilháveis vão até 99 por espaço.
- Os **coureiros** ampliam de 10 em 10, seis vezes, até **80 espaços**: 500, 1.500,
  3.500, 7.500, 12.000 e 18.000 de ouro. Há oficina nas cinco cidades e em Duna Partida.
- Com 80 espaços, o Coureiro Baltar, de Duna Partida, oferece *O bolso que engoliu a
  estrada*, que rende mais 20.
- **Soltar** pede confirmação. O item some se você trocar de mapa. Itens de missão
  não podem ser soltos nem vendidos.
- As lojas compram por **50% do valor**. Vender um lendário pede confirmação, porque
  ele não volta a cair naquele save.

## Espaços de equipamento

São **11**: arma, mão oposta, elmo, armadura, ombros, luvas, cinto, calças, botas e
dois anéis. Nenhum item exige nível ou classe, e tudo aparece no personagem, menos os
anéis.

| Peça | Costuma dar |
|---|---|
| Armadura, elmo, escudo, calças | Defesa |
| Botas | Defesa e velocidade |
| Luvas | Defesa e crítico |
| Cinto | Vida e vigor máximos |
| Peças de tecido mágico | Poder mágico |
| Anéis | Bônus passivos variados. Dois iguais somam |

Dois anéis concedem magia: o **Anel da Nascente** dá Renovar e o **Sinete da Geada** dá
Nova de Gelo.

## Raridade e comparação

O nome vem na cor da raridade: **Comum** (marrom), **Incomum** (verde), **Raro** (azul),
**Épico** (roxo), **Lendário** (laranja) e **Missão** (dourado).

Ao focar um item no inventário, na loja ou no saque, o painel mostra atributos, a skill
com que ele escala e a comparação com o equipado: ▲ verde melhora, ▼ vermelho piora.

Armas são comparadas por **ataque por segundo** (dano por golpe × golpes por segundo), com o
valor atual e o novo: `▲ +22,1 Ataque por segundo (30,9 → 53)`. A conta usa só a arma, sem
skill, crítico nem o item da outra mão. O arco conta a cadência da **Flecha Simples**.

## Tipos de arma

O tipo define mãos, velocidade e força do golpe:

| Tipo | Mãos | Recarga do golpe | Golpes/s | Fator do golpe¹ | Crítico do golpe | Peso (andar) | Especial |
|---|---|---|---|---|---|---|---|
| Faca | 1 (também na oposta) | 0,38 s | 2,6 | ×0,60 | +8% | — | dual wield |
| Katana (rara) | 1 | 0,45 s | 2,2 | ×0,64 | +20%, dano ×2,25 | — | — |
| Espada | 1 | 0,55 s | 1,8 | ×0,92 | +5% | — | — |
| Varinha | 1 | 0,50 s | 2,0 | ×0,83 | — | — | poder mágico |
| Lança | 1 | 0,65 s | 1,5 | ×1,08 | — | — | acerta 2 tiles em linha |
| Machado | 1 | 0,70 s | 1,4 | ×1,20 | — | — | — |
| Martelo | 1 | 0,75 s | 1,33 | ×1,29 | — | — | 8% de chance de atordoar (0,5 s); deixa a mão oposta livre para o escudo |
| Espada longa | 2 | 0,85 s | 1,2 | ×1,50 | +5% | −4% | — |
| Cajado | 2 | 0,80 s | 1,25 | ×1,33 | — | — | poder mágico alto |
| Machado de batalha | 2 | 1,00 s | 1,0 | ×1,88 | — | −7% | — |
| Martelo de batalha | 2 | 1,10 s | 0,9 | ×1,98 | — | −9% | 25% de chance de atordoar (0,8 s) |
| Arco | 2 | — | — | — | — | — | não golpeia (o golpe vira soco) |
| Escudo | mão oposta | — | — | — | — | — | defesa |
| Escudo pesado | mão oposta | golpes +10% de recarga | — | — | — | −6% | defesa alta, bloqueia 5% do dano |
| Foco mágico | mão oposta | — | — | — | — | — | poder mágico + **habilidades** |

¹ **Dano por golpe** = (16 + ataque da arma) × recarga ÷ 0,6 × fator do tipo, antes da
skill e do crítico. O dano por segundo fica parecido entre os tipos: a faca bate pouco
e rápido, a espada longa bate forte e devagar. Armas de duas mãos rendem de 5% a 10% a
mais, para compensar a mão oposta vazia.

### Mãos e peso

- **Duas mãos**: equipar uma arma dessas guarda o item da mão oposta, e vice-versa. Sem
  espaço na mochila, o jogo recusa a troca.
- **Duas facas**: a mão oposta só aceita faca se a principal também for faca. Os golpes
  se alternam e a recarga cai 20%. Use o botão **Mão oposta**, `R` ou `R3`.
- **Focos mágicos** (grimório, orbe, pedra, relíquia) concedem habilidades enquanto
  equipados. Elas saem da barra quando você tira o foco.
- **Peso**: armas e escudos pesados reduzem a velocidade de 4% a 9%.

## Itens por bioma

Cada bioma tem equipamentos próprios, com materiais e força da região:

| Bioma | Tier | Materiais |
|---|---|---|
| Floresta | 1–3 | Couro de cervo, musgo, carvalho, espinheiro, âmbar, pele de lobo |
| Planícies | 2–3 | Milícia de Altarrubra, bronze, trigal, corvo, tormenta |
| Deserto | 3–4 | Dunas, sol, quitina de escorpião, escaravelho, nômade |
| Neve | 4 | Glacial, geada, pele de iéti, runas |
| Cataclismo | 5 | Obsidiana, magma, metal estelar, vazio, cinzas |

As lojas iniciais vendem peças comuns. Fora do Bastião aparecem incomuns e raras.
Épicos vêm da exploração de áreas avançadas e dos baús de masmorra.

## Lendários

São **15 itens únicos**, três por bioma, e cada um só existe uma vez por save. Caem de
**chefes de nível 60 ou mais** (Cripta Congelada, Caverna do Wyrm Branco, Coração da
Cratera e Abismo de Cinzas) e de dois baús da cratera. **Depois de oito desses chefes sem lendário, o próximo dá
um**: um aviso conta quantos faltam. Se o corpo sumir sem você pegar
o item, ele volta ao sorteio.

| Lendário | Bioma | Slot | Bônus | Efeitos |
|---|---|---|---|---|
| Presa-de-Espinho | Floresta | Arma | Ataque 18 | +20% dano de veneno; 35%: envenena (3/s por 4 s) |
| Arco do Ancião do Bosque | Floresta | Arma | Ataque 15 (dist.), Poder mágico 4 | +15% dano de veneno; 30%: lentidão −30% por 2 s |
| Coroa do Druida Esquecido | Floresta | Elmo | Defesa 3, Poder mágico 5 | Regeneração +1 HP/s e +1 mana/s |
| Cajado do Chamador de Tempestades | Planícies | Arma | Ataque 3, Poder mágico 17 | +25% dano de raio; 35%: corrente salta para 2 inimigos (50% do dano) |
| Égide da Aurora | Planícies | Escudo | Defesa 8 | Resistência a dano +6%, +0,5 HP/s (cor sagrada) |
| Cota do Corredor do Vento | Planícies | Armadura | Defesa 12, Poder mágico 3 | Velocidade +12%, vigor +3/s |
| Cimitarra do Sol Escaldante | Deserto | Arma | Ataque 20 | +25% dano de fogo; 40%: queima (5/s por 3 s) |
| Arco da Víbora das Dunas | Deserto | Arma | Ataque 17 (dist.), Poder mágico 3 | +20% dano de veneno; 35%: envenena (4/s por 4 s); rouba 4% como vida |
| Manto do Rei das Areias | Deserto | Armadura | Defesa 7, Poder mágico 9 | +10% dano de fogo; +1,5 mana/s; dano mágico +8% |
| Machado Mordida-de-Gelo | Neve | Arma | Ataque 22 | +25% dano de gelo; 50%: lentidão −45% por 2,5 s |
| Cajado do Coração Glacial | Neve | Arma | Ataque 3, Poder mágico 20 | +25% dano de gelo; 40%: lentidão −40% por 2 s |
| Elmo do Guardião do Inverno | Neve | Elmo | Defesa 6 | Vida máxima +30, resistência a dano +6% |
| Espadão da Queda Estelar | Cataclismo | Arma | Ataque 28 | +30% dano de fogo; 50%: queima (8/s por 3 s); rouba 6% como vida; crítico +6% |
| Cajado do Olho do Vazio | Cataclismo | Arma | Ataque 4, Poder mágico 25 | +30% dano de sombra; 30%: corrente para 3 inimigos (40%); rouba 5% como vida |
| Couraça do Coração da Cratera | Cataclismo | Armadura | Defesa 18, Poder mágico 4 | Resistência a dano +12%, +2 HP/s, vida máxima +40 |

- **Dano elemental** é um extra sobre o golpe e muda a cor do ataque.
- Os efeitos valem no golpe, nos projéteis e nas magias de área.
- Bônus passivos valem enquanto o item estiver equipado.

## Poções

| Poção | Efeito | Preço no Bastião |
|---|---|---|
| Cura Pequena | +25 de vida e 15% da vida máxima | 20 |
| Mana Pequena | +20 de mana e 15% da mana máxima | 20 |
| Cura | +60 de vida e 30% da vida máxima | 50 |
| Mana | +50 de mana e 30% da mana máxima | 50 |
| Vigor | +60 de vigor | 35 |

Outras poções, vendidas nas lojas regionais, restauram mais de um recurso. Todas dividem uma recarga de 9 s.

### Invisibilidade

| Poção | Duração | Preço | Onde comprar |
|---|---|---|---|
| Invisibilidade Pequena | 10 s | 90 | Bastião, Altarrubra, Porto Bruma, Solmorto |
| Invisibilidade | 20 s | 200 | Altarrubra, Porto Bruma, Solmorto, Fortefrio |
| Invisibilidade Grande | 40 s | 450 | Solmorto, Fortefrio |

- É o mesmo efeito de **Sumir**: os inimigos perdem você de vista e você anda 15%
  mais rápido.
- Atacar ou usar outra habilidade revela. O primeiro acerto causa 60% a mais.
- Qualquer personagem pode beber. Os talentos de Furtividade aumentam a duração.
- Um frasco menor não encurta o efeito que já corre, e não é gasto.
- Não aparece sozinha nos atalhos: escolha a poção no inventário.

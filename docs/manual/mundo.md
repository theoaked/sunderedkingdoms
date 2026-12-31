# Mundo, viagens e masmorras

O mundo dos **Reinos Partidos** é um mapa contínuo de 993 × 661 tiles, com cinco
biomas, cinco cidades, 17 vilarejos e 13 masmorras.

```
   NEVE (nv 40–70)  Pinhal · Nevasca · FORTEFRIO · Lareira · RUÍNAS DE VALGELO     CRATERA DO
   ----------------------------------------------------------------------------  CATACLISMO
   FLORESTA (1–20)            |  PLANÍCIES (10–35)                                (70–100)
   Vau dos Corvos · Musgo     |  Trigal · Vau Sereno · ALTARRUBRA · Moinho
   BASTIÃO DO CARVALHO (início)  Ponte Quebrada · Cruz das Viúvas · PORTO DA BRUMA  ~ mar
   Lenhafria                  |  Campo dos Ossos                                   ~ (leste)
   ----------------------------------------------------------------------------
   DESERTO (nv 25–50)  Poço Amargo · Pedra do Sol · Oásis · SOLMORTO · Duna · Escorpião
										 ~ mar (sul) ~
```

| Bioma | Níveis (estrada → longe) | Cidades | Vilarejos |
|---|---|---|---|
| **Floresta Sombria** (oeste) | 1–6 → 5–12 → 11–20 | Bastião do Carvalho | Aldeia do Musgo, Vau dos Corvos, Lenhafria |
| **Planícies de Cinza** (centro e leste) | 10–16 → 15–25 → 24–35 | Altarrubra, Porto da Bruma | Trigal Cinzento, Vau Sereno, Moinho do Enforcado, Ponte Quebrada, Cruz das Viúvas, Campo dos Ossos |
| **Deserto Rubro** (sul) | 25–31 → 30–40 → 39–50 | Solmorto | Poço Amargo, Oásis da Viúva, Duna Partida, Vila Escorpião, Pedra do Sol |
| **Ermos Gelados** (norte) | 40–47 → 46–58 → 57–70 | Fortefrio | Pinhal Branco, Aldeia da Nevasca, Lareira Velha |
| **Cratera da Estrela Caída** (nordeste) | 70–76 → 74–88 → 86–100 | Nenhuma | Nenhum |

- **Estradas** são o caminho mais seguro: quanto mais longe delas, maior o nível das
  criaturas.
- **Cidades e vilarejos** são zonas seguras. As **Ruínas de Valgelo**, na Neve, não são
  (nível 58–68).
- **Acampamentos tribais** são hostis: nível 13–20 na Floresta e 43–50 no Deserto.
- A **cratera** é cercada de montanhas. Só se entra pela Passagem das Cinzas, a oeste,
  ou pela Garganta do Fim, a sudoeste.

## Regiões e perigo

Cada área tem uma faixa de nível e um **tier de saque**, de 1 a 5. A criatura sorteia um
nível na faixa, e vida, dano e XP acompanham: o mesmo Goblin pode ser bem mais forte em
outro lugar. O nível real aparece na placa.

Ao entrar numa região cujo nível mínimo está **4 ou mais acima do seu**, aparece um aviso
vermelho no topo. Ele não impede a passagem.

| Mapa | Regiões (nível) |
|---|---|
| Arredores de Lenhafria | Vilarejo e estrada até o Bastião 1–2 |
| Arredores do Bastião | Clareira dos Ratos 1–2, Brejo do Sudoeste 2–3, Matagal do Oeste 2–3, Clareira do Norte 2–4, Margem do Sudeste 3–5, Acampamento Goblin 4–6, Cemitério Esquecido 4–6, Covil do Troll 6–8 |
| Cripta | Entrada 5–7, Profundezas 7–9, Câmara do Guardião 12–14 |
| Caverna | Entrada 12–13, Salão dos Orcs 13–15, Galerias do Nordeste 14–15, Toca do Troll 15–16, Santuário do Necromante 20–22 |

## Bastião do Carvalho

```
					[Caverna] (bem ao nordeste, trilha a partir da clareira NE)
						|
 [Cemitério/Cripta]  [Norte]   [Nordeste]
		  \            |           /
 [Oeste] -- estrada em anel em volta da muralha -- [Leste]
		  /     ( CIDADE murada — zona segura )      \
 [Sudoeste]          [Sul]                     [Sudeste]
```

A primeira cidade tem muralha com 11 portões e uma estrada em anel em volta. Dela saem
trilhas para as clareiras de caça. A **Cripta** fica no cemitério a noroeste, e a
**Caverna**, além da clareira nordeste.

## Viajar

- **Carroça ou trenó**: liga as cinco cidades e os 17 vilarejos. Fale com o cocheiro.
- **Barco**: do Porto da Bruma para a **Enseada do Sol Poente** (Deserto, sempre aberta)
  e o **Cabo Gelado** (Neve).
- Só dá para ir a lugares **já visitados**, menos os sempre abertos. O preço cresce com a
  distância, e a viagem gasta horas do jogo.
- Também há [montarias](cidades.md#montarias), a habilidade
  [Portal](talentos-e-magias.md#tipos-de-habilidade) e o
  [Retorno à residência](cidades.md#residência-e-retorno).

## Encontros ao acaso

Nas estradas e cidades surgem **16 tipos** de encontro, um por vez e no máximo 8 por dia
do jogo:

- **Na estrada**: patrulha (acompanhe-a, se a corte conhece você), assaltantes
  (pague, lute ou intimide), destroços de uma caravana com os atacantes ainda
  por perto, mercador ambulante, viajante ferido (às vezes é isca), peregrinos,
  guardas em combate, viajante em fuga, pedágio falso, caçador de recompensas e
  uma luz misteriosa à noite.
- **Na cidade**: batedor de carteira, arauto com as notícias do dia, músico,
  jogo de dados e discussão na padaria.

Dar as costas a um assaltante vira luta. Emboscadas não acontecem à vista de uma cidade
ou vila, nem com a sua vida abaixo da metade.

## Masmorras

| Masmorra | Bioma | Célula | Nível | Chefe |
|---|---|---|---|---|
| Cripta | Floresta | Noroeste do Bastião | 5–7 → 7–9 | Guerreiro Esqueleto (12–14) |
| Caverna | Floresta | Nordeste do Bastião | 12–13 → 13–16 | Necromante (20–22) |
| Toca das Raízes | Floresta | (−145, −68) | 12–16 → 15–19 | Raiz-Mãe Apodrecida (20) |
| Mina dos Anões Perdidos | Floresta | (132, 59) | 14–18 → 17–21 | Capataz Pedra-Negra (22) |
| Catacumbas de Altarrubra | Planícies | (305, 50) | 24–28 → 27–32 | Bispo Ossudo de Altarrubra (33) |
| Forte dos Bandidos | Planícies | (591, 148) | 26–30 → 29–34 | Barão Corvo, Senhor dos Bandidos (35) |
| Farol Afogado | Planícies | (731, 0) | 33–37 → 36–40 | Capitão Afogado (42) |
| Tumba do Rei Sem Nome | Deserto | (261, 257) | 34–40 → 39–46 | O Rei Sem Nome (48) |
| Ninho das Escorpiãs | Deserto | (−38, 218) | 40–45 → 44–50 | Rainha Escorpiã (52) |
| Cripta Congelada | Neve | (79, −306) | 68–72 → 71–76 | Arquilich Gélido (78) |
| Caverna do Wyrm Branco | Neve | (321, −300) | 69–74 → 73–78 | Wyrm Branco (80) |
| Coração da Cratera | Cataclismo | (636, −215) | 92–96 → 95–99 | Coração da Estrela Caída (100) |
| Abismo de Cinzas | Cataclismo | (594, −267) | 88–93 → 92–97 | Arauto das Cinzas (100) |

"Célula" é a posição da entrada no mundo: o Bastião é (0, 0), leste é x positivo e norte é
y negativo. O nível vai da entrada às partes fundas. Os dez finais das cortes e guildas
têm [masmorras próprias](missoes.md#a-história).

**Masmorra limpa fica limpa.** Criaturas e chefes não voltam com você lá dentro, nem ao sair e
entrar. Cada um volta **dois dias do jogo** depois de cair (48 minutos de partida; dormir e
viajar também contam). O baú da sala do chefe volta a oferecer uma peça cada vez que ele cai.

- A entrada é calma. No caminho há um **campeão**: uma criatura maior, com 2,2 vezes a vida e o triplo do XP. Antes
  do chefe há uma sala de descanso, sem inimigos. Ela não cura.
- O chefe fica na última sala, com um baú e uma escada de saída.
- Com pouca vida ele entra em **fúria**, e chama lacaios enquanto você está perto.
- Morrer lá dentro leva você ao lugar conhecido mais próximo da entrada ou, se preferir, ao último altar aceso.

### Altares e aposta

Passar perto de um altar o acende: se cair na masmorra, você pode recomeçar dele. Usar o altar (`E` / `A`) abre o **bônus
da expedição**, um extra de XP e ouro pelas criaturas que você derrubou ali:

- **Receber agora** paga 10% no primeiro altar. Depois disso, um novo bônus começa em 10%.
- **Arriscar** dobra o bônus no próximo altar: 20%, 40%, 80%. Vencer o chefe paga o bônus na hora, e sair da masmorra
  paga a porcentagem que você recusou por último.
- **Cair perde só o bônus.** O XP e o ouro das lutas continuam seus. A tela mostra os valores antes da escolha.

### Quando as criaturas voltam

| Rank | Tempo |
|---|---|
| Normal | 20 s (nível 1) a 40 s (nível 60 em diante) |
| Elite | 60 s, com a luta por perto encerrada |
| Chefe | Ao sair e entrar de novo, ou após cerca de 10 min lá dentro |

## Baús

Os baús de exploração abrem uma única vez por save.

- **25 baús de exploração** nos biomas. Se a mochila não comportar tudo, ele continua
  fechado.
- **13 baús de masmorra**, na sala do chefe. O baú mostra **três peças de tipos diferentes e você leva uma**: duas
  combinam com as suas skills, e a terceira é um convite a mudar. As outras ficam para quando o chefe cair de novo.
  Ouro e poções só saem na primeira vez.
- **12 baús de ferramenta**, em jangadas, atrás de paredes rachadas e no meio da lava.

## Ferramentas

São três, ganhas em missões. Não ocupam a mochila. Os lugares que elas abrem estão à vista desde o começo.

| Ferramenta | Quem dá | No mundo | Na luta |
|---|---|---|---|
| **Lanterna do Coveiro** | O guarda do Bastião, em **A luz do coveiro** | Mostra paredes rachadas em criptas e tumbas | Mortos-vivos comuns fogem por 3,5 s |
| **Gancho do Barqueiro** | Cocheiro Jacob, na Aldeia do Musgo, em **O gancho do barqueiro** | Atravessa rio e lago de um mourão a outro | Puxa uma criatura comum até você; você voa até as pesadas |
| **Botas de Cinza** | Artífice Runa, na Borda da Cratera, em **Botas para o fim do mundo** | 5 s andando na lava; depois ela queima 8% da vida por segundo | A esquiva deixa um rastro de fogo |

A missão seguinte de cada pessoa leva ao primeiro lugar que a ferramenta abre.

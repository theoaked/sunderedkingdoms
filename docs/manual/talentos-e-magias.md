# Talentos e magias

A árvore de talentos (`P` ou `Start`) é a principal forma de aprender habilidades.
São **16 ramos** com 619 talentos: 141 ativos e 478 passivos. Todos os ramos estão
abertos para qualquer personagem.

O [catálogo](../catalogo.html) lista cada habilidade, requisito e item que concede
magia. Abra o arquivo no navegador.

## Como a árvore funciona

- Cada nível dá **2 pontos**, válidos em qualquer ramo.
- **Ativas** (hexágonos) ensinam uma habilidade. Custam 2 pontos por rank, até o 5.
- **Passivas** (círculos) dão bônus permanentes e ficam ligadas a uma ativa.
- Dentro do ramo, um nó pede o anterior, o nível mínimo e a camada aberta:

| Camada | Pontos gastos no ramo |
|---|---|
| Básico | 0 |
| Núcleo | 6 |
| Avançado | 12 |
| Mestre | 20 |
| Supremo | 30 |

- A habilidade nova vai para o primeiro slot vazio da barra. Com os cinco cheios, a
  árvore pede para escolher um.
- **Cadência** reduz a recarga da técnica ligada a ela em 15% por rank. Somada ao
  equipamento, a redução para em 70%.
- **Esquecer tudo**: o botão da aba ou o Mestre Arcano Merrick devolvem todos os pontos por
  `max(100, nível × 40)` de ouro.

Cores do nó: dourado = no máximo, âmbar = parcial, verde = dá para comprar, pedra
clara = liberado sem pontos, cinza = bloqueado. O painel à direita explica o motivo.

## Ramos

| Ramo | Skill principal | Habilidades ativas |
|---|---|---|
| Guerreiro | Lâminas | Investida, Fio Serrado, Corte Transpassante, Lâmina Flamejante, Vendaval de Aço, Contra-ataque, Ciranda de Lâminas, Golpe Executor, Órbita de Aço |
| Cavaleiro | Defesa | Provocação, Abalo de Ferro, Arremetida, Marcha de Ferro, Golpe de Escudo, Campo de Escudos, Muralha de Escudo, Veredito |
| Paladino | Sagrada | Arma Consagrada, Fio da Aurora, Martelo da Justiça, Martelos da Alvorada, Aura de Devoção, Pilar Solar, Escudo Divino, Solo Sacro |
| Bárbaro | Armas Pesadas | Grito Bárbaro, Chuva de Aço, Arrancada Brutal, Turbilhão, Fenda da Fúria, Salto Esmagador, Chão em Fúria, Fúria Sangrenta, Terra Rasgada |
| Monge | Punhos | Rajada de Golpes, Palma Serena, Passo do Vento, Onda de Ki, Punhos do Trovão, Mandala dos Punhos, Palma Refletora, Lótus de Aço |
| Arqueiro | Arquearia | Disparo Múltiplo, Leque Polar, Cambalhota, Armadilha de Laço, Flecha Estilhaçante, Chuva de Flechas, Campo Incendiado, Flechas Congelantes, Lobo da Neve |
| Ladrão | Furtividade | Furto, Dardos Tóxicos, Disparada, Sumir, Bomba de Estilhaços, Lâmina Envenenada, Nuvem Tóxica, Estrepes, Fio da Fortuna |
| Assassino | Furtividade | Golpe pelas Costas, Presas Noturnas, Corte da Penumbra, Hemorragia, Leque de Adagas, Passo Sombrio, Véu da Meia-Noite, Lâmina Sombria, Lua de Sangue |
| Mago | Elemental | Seta de Fogo, Estilhaços, Lança de Gelo, Onda Flamejante, Meteoro, Mar de Chamas, Forma Ígnea, Selo de Brasas |
| Mago de Batalha | Elemental | Golpe Arcano, Forja Rúnica, Escudo de Mana, Detonação Arcana, Lâmina Encantada, Órbita Rúnica, Armas Espectrais, Sentinela |
| Feiticeiro | Elemental | Corrente de Raios, Três Sóis, Mimetismo, Chuva de Estrelas, Explosão em Cadeia, Tempestade Estática, Forma de Gárgula, Poço Astral |
| Necromante | Sombria | Erguer Esqueleto, Ossário, Dreno de Vida, Maré de Ossos, Invocar Espectro, Guarda Óssea, Covas Famintas, Arconte |
| Bruxo | Sombria | Maldição da Fraqueza, Cão do Pacto, Roubo de Mana, Chuva de Enxofre, Maldição da Lentidão, Poça de Corrupção, Forma de Sombra, Dízimo Rubro |
| Druida | Natural | Chamar Lobo, Chamar Urso, Erupção de Espinhos, Bosque de Espinheiros e 12 formas: Aranha, Javali, Lobo, Chacal, Slime Glacial, Urso, Escorpião, Ent, Cão Infernal, Espectro Gélido, Raiz Ancestral e Wyrm |
| Xamã | Natural | Totem da Tempestade, Raízes, Chamado do Trovão, Pisada do Trovão, Forma de Corvo, Tornado Ancestral, Revoada de Corvos, Árvore Vital |
| Curandeiro | Sagrada | Círculo de Cura, Luz Guia, Renovar, Onda Radiante, Portal, Jardim de Luz, Aura Protetora, Oásis |

## Tipos de habilidade

- **Invisibilidade**: os inimigos perdem você de vista. Atacar revela, e o primeiro
  golpe sai mais forte.
- **Encantamento de arma**: fogo, gelo, raio, veneno, sangue, sagrado ou sombra por
  algum tempo.
- **Movimento**: investidas, saltos e rolamentos seguem a direção em que você anda.
  Durante um rolamento você não recebe dano.
- **Invocações**: seguem você e atacam o seu alvo. São no máximo 4 ao mesmo tempo e
  somem ao trocar de mapa.
- **Transformações**: usar a mesma forma de novo desfaz, sem custo. Usar outra
  substitui. **Mimetismo** copia o inimigo mirado.
- **Portal**: leva a cidades e vilas já visitadas, até de dentro de uma masmorra.
  Cancelar devolve a mana. Com **Portal de Volta**, uma saída fica aberta por 60 s.
- **Ressurreição** (passiva do Curandeiro): você volta com parte da vida, uma vez a
  cada 5 minutos.

## Áreas e efeitos no chão

Cada ramo tem uma área instantânea, no **Núcleo**, e um efeito que permanece no
chão, no **Avançado**:

| Ramo | Área instantânea | Efeito que permanece |
|---|---|---|
| Guerreiro | **Vendaval de Aço**: uma cutilada larga varre um leque à frente e faz sangrar por 4 s. | **Ciranda de Lâminas**: espadas giram ao seu redor por 6 s e acompanham seus passos, cortando quem chegar perto. |
| Cavaleiro | **Marcha de Ferro**: uma onda de choque avança em linha reta. Soma 70% da defesa ao dano e atordoa por 1 s. | **Campo de Escudos**: finca escudos ao redor por 8 s. Inimigos dentro ficam 40% mais lentos; você sofre 12% menos dano enquanto pisar no campo. |
| Paladino | **Martelos da Alvorada**: cinco martelos de luz caem na área mirada. Cada impacto causa 50% mais dano a mortos-vivos. | **Pilar Solar**: um pilar de luz queima a área mirada por 7 s e cura aliados dentro dele. |
| Bárbaro | **Fenda da Fúria**: o machado racha o chão em uma linha à frente. Os atingidos ficam 50% mais lentos por 3 s. | **Chão em Fúria**: o solo ao redor treme por 6 s, fere e reduz a velocidade dos inimigos em 35%. |
| Monge | **Onda de Ki**: duas ondas partem do monge em todas as direções. Cada uma causa 75% do dano do Soco. | **Mandala dos Punhos**: desenha uma mandala por 7 s. Punhos de ki golpeiam os inimigos dentro dela e você recupera 2 de stamina por pulso. |
| Arqueiro | **Flecha Estilhaçante**: a flecha explode no ponto mirado e espalha farpas que sangram por 4 s. | **Campo Incendiado**: flechas em chamas cobrem a área mirada. O fogo permanece por 6 s e queima quem entrar. |
| Ladrão | **Bomba de Estilhaços**: arremessa uma bomba que explode na mira e atordoa por 0,8 s. | **Nuvem Tóxica**: quebra um frasco na mira. A nuvem dura 7 s, envenena e reduz a velocidade em 30%. |
| Assassino | **Leque de Adagas**: lança adagas em todas as direções. Causa 60% a mais em emboscadas ou contra vítimas lentas. | **Véu da Meia-Noite**: cobre a área mirada de sombras por 6 s. Fere, reduz a velocidade em 40% e abre a guarda para golpes pelas costas. |
| Mago | **Onda Flamejante**: um leque de fogo avança à frente e deixa os inimigos queimando por 3 s. | **Mar de Chamas**: incendeia a área mirada por 7 s. Quem pisa nas chamas continua queimando por 2 s. |
| Mago de Batalha | **Detonação Arcana**: energia explode ao redor do conjurador. Soma 40% da defesa ao dano. | **Órbita Rúnica**: runas giram ao seu redor por 7 s, seguem seus passos e ferem inimigos próximos. |
| Feiticeiro | **Chuva de Estrelas**: sete fragmentos caem na área mirada. Cada um explode em um pequeno raio. | **Tempestade Estática**: uma tempestade permanece na mira por 8 s. A cada pulso, raios atingem até três inimigos. |
| Necromante | **Maré de Ossos**: ossos irrompem em duas ondas ao redor. Os atingidos ficam 40% mais lentos por 2 s. | **Covas Famintas**: mãos mortas brotam na mira por 8 s, seguram os inimigos (60% mais lentos) e drenam 10% do dano. |
| Bruxo | **Chuva de Enxofre**: cinco brasas profanas caem na área mirada e queimam por 3 s. | **Poça de Corrupção**: uma poça se espalha na mira por 8 s. O dano cresce 10% a cada pulso. |
| Druida | **Erupção de Espinhos**: espinhos rompem o solo ao redor do druida e fazem sangrar por 4 s. | **Bosque de Espinheiros**: um espinheiro cresce na mira por 9 s. Fere, reduz a velocidade em 45% e cura aliados dentro dele. |
| Xamã | **Pisada do Trovão**: o chão ressoa ao redor do xamã. Fere e atordoa por 0,9 s. | **Tornado Ancestral**: um tornado nasce na mira e persegue inimigos por 7 s, ferindo tudo o que tocar. |
| Curandeiro | **Onda Radiante**: uma onda de luz fere inimigos e cura todos os aliados ao redor. | **Jardim de Luz**: flores de luz cobrem a área mirada por 9 s. Ferem inimigos e curam aliados a cada pulso. |

Passivas de área valem para **todas** as habilidades em área do personagem:

| Passiva | Por rank | Teto somando os ramos |
|---|---|---|
| Raio das habilidades em área | +5% na área instantânea, +4% no efeito do chão | +60% |
| Duração dos efeitos no chão | +10% | +75% |
| Força dos efeitos no chão (dano e cura) | +5% ou +6% | +60% |
| Ritmo dos efeitos no chão (mais pulsos no mesmo tempo) | +5% ou +6% | +40% |

Cada personagem mantém até dois efeitos da mesma habilidade, e o mais antigo sai. O
dano do chão não ativa efeitos de lendários nem provoca criaturas calmas.

## Ataques básicos

O **ataque padrão** é o primeiro slot da barra, com moldura dourada. Para trocar,
clique nele ou use o botão **"Ataque: …"** da aba Talentos. Serve qualquer ataque
básico ou habilidade que você conheça.

| Ataque | Custo | Dano | Recarga | Padrão para |
|---|---|---|---|---|
| Golpe | 14 de vigor | Da arma, nos 3 tiles à frente | Conforme a arma | Lâminas, Pesadas, Defesa, Furtividade |
| Soco | Vigor, conforme a recarga | Dos punhos, sem contar a arma | 0,45 s | Punhos |
| Flecha Simples | 4 de vigor | 10, alcance 340 px | 0,55 s | Arquearia |
| Faísca do Vento | Nenhum | 8, alcance 200 px | 0,45 s | Magias |

Se a habilidade escolhida também estiver na barra, as duas dividem a recarga.

## Contragolpe

É o que o ataque padrão corpo a corpo solta depois de uma esquiva perfeita. O espaço fica ao lado do
ataque padrão, na aba Talentos; clique nele para trocar.

- Sem nenhum contragolpe liberado, é o próprio ataque padrão, 50% mais forte.
- Ao comprar o **Corte Transpassante** ou o **Corte da Penumbra**, ele é equipado ali na hora, no lugar
  do anterior, e não ocupa a barra.
- Com os dois liberados, você escolhe. O golpe padrão continua entre as opções.

## Magias que não vêm da árvore

Todos conhecem **Cura** (18 de mana, +30 de vida), **Projétil Mágico** (15 de mana, 18
de dano) e **Disparo** (12 de vigor, 14 de dano). Outras vêm de equipamento, como os
focos e dois anéis, e só valem enquanto a peça estiver equipada: veja
[Focos mágicos](equipamento.md#mãos-e-peso).

**Magias de arco** somem da barra sem um arco na mão e voltam ao mesmo slot quando
você equipa um.

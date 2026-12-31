# Talentos e magias

A roda de talentos (`P` ou `Start`) é a principal forma de aprender habilidades. É **uma só para todos**:
523 talentos, dos quais 123 ensinam uma habilidade. As 16 classes são as **origens** na borda. Quanto mais
perto do centro, mais fortes os talentos e menos ligados a uma classe.

O [catálogo](../catalogo.html) lista cada habilidade, talento e item que concede magia. Abra o arquivo no
navegador.

## Como a roda funciona

- Na criação do personagem você escolhe **uma origem**. O jogo sugere a mais parecida com as suas skills.
  Ela já vem com um bônus e não custa pontos.
- Cada nível dá **2 pontos**. Um talento só abre se estiver ligado a outro que você já tem.
- As outras origens não servem de passagem. Só a pedra-chave **Segunda Origem** abre mais uma.
- Os anéis abrem pelo total de pontos gastos na roda:

| Anel | Pontos gastos | Nível mais cedo |
|---|---|---|
| Origens | 0 | 1 |
| Fronteiras | 10 | 6 |
| Caminhos | 30 | 16 |
| Domínios | 70 | 36 |
| Trono Partido (centro) | 120 | 61 |

| Tipo | Custo | O que dá |
|---|---|---|
| Pequeno | 1 | Um bônus permanente |
| Notável | 2 | Um bônus maior |
| Técnica | 2 por rank, até o 5 | Uma habilidade ativa, mais forte a cada rank |
| Pedra-chave | 3 (Segunda Origem: 5) | Muda uma regra, com um preço |

- **Caminho**: escolha um talento distante e a tela mostra o caminho mais barato e quanto falta. Dá para
  comprar o caminho inteiro de uma vez. Se ele passa por um anel fechado, o botão diz quantos pontos faltam gastar.
- A habilidade nova vai para o primeiro slot vazio da barra. Com a barra cheia, a tela pede para escolher um.
- **Esquecer tudo**: o botão da aba ou o Mestre Arcano Merrick devolvem todos os pontos por
  `max(100, nível × 40)` de ouro. A origem continua a mesma. Sem nenhum ponto gasto, dá para trocar de
  origem: escolha outra na roda e use **Nascer aqui**.

Na roda: arraste ou use o analógico direito para andar, e a roda do mouse ou `LT`/`RT` para o zoom. `L3`
mostra tudo. `/` busca pelo nome e `Y` ou `F` filtra por skill.

## Talentos que reagem

Uns 60 talentos pequenos e notáveis dependem dos [estados e reações](combate.md#estados-e-reações), ao menos três por
origem. Eles dão dano em quem está queimando, gelado, molhado, envenenado, sangrando, marcado ou lento, ou devolvem vida,
barreira, mana, vigor ou velocidade quando você causa uma reação. A própria origem sempre tem como causar o estado que
esses talentos pedem. Misturar duas origens vale mais que repetir um
elemento só.

## Pedras-chave

| Anel | Pedra-chave | O que muda | Preço |
|---|---|---|---|
| Domínios | Juramento de Ferro | Metade da sua defesa soma ao dano de todo golpe direto. | Você anda 15% mais devagar. |
| Domínios | Voz da Legião | O limite de invocações sobe de 4 para 6. | Seu próprio dano cai 30%. |
| Domínios | Mente sobre Carne | 40% do dano recebido sai da mana. | Toda cura em você vale metade. |
| Domínios | Reflexo Perfeito | O golpe depois da esquiva perfeita dá 100% a mais de dano, em vez de 50%. | A esquiva comum gasta o dobro de vigor. |
| Trono Partido | Técnica Pura | Habilidades causam 25% mais dano. | O ataque básico causa 40% menos. |
| Trono Partido | Sexto Sentido | A barra ganha um sexto espaço. | Todas as recargas ficam 15% maiores. |
| Trono Partido | Elementos em Choque | Lançar um elemento diferente do último causa 30% mais dano. | Repetir o mesmo elemento causa 15% menos. |
| Trono Partido | Sangue por Poder | Sem mana ou vigor, a habilidade gasta vida e sai mesmo assim. | A vida máxima cai 15%. |
| Trono Partido | Segunda Origem | Abre uma segunda origem, e você cresce a partir dela também. | Custa 5 pontos e só pode ser feita uma vez. |
| Trono Partido | Ressurreição | Ao cair, você volta com 40% da vida, uma vez a cada 5 minutos. | As curas em combate valem 20% menos. |

O **sexto espaço** usa a tecla `6` ou o D-pad para baixo: um toque lança, e segurar continua chamando o Retorno.

## Corrente de Raios e recuperação de mana

Na origem do **Feiticeiro**, Centelha, Estática, Mana Selvagem e Reação em Cadeia encurtam a recarga da
Corrente de Raios. Com as quatro, ela fica sem recarga. Segure o botão para emendar as descargas. Cada
lançamento custa 30 de mana antes dos descontos, independentemente de quantos inimigos o raio atingir. Se não
houver alvo ao alcance, a sequência aguarda sem gastar mana até aparecer outro alvo ou você soltar o botão.

| Origem | Talento | Mana recuperada |
|---|---|---|
| Mago | Estudo das Faíscas | 0,75 por acerto direto, inclusive crítico |
| Feiticeiro | Mana Selvagem | 3 por acerto crítico direto |
| Bruxo | Marca do Pacto | 1,5 quando o dano de um inimigo tira vida |

Os dois bônus de acerto se somam em críticos. Dano periódico indireto não
ativa esses bônus. A Marca do Pacto exige que o dano atravesse a barreira.

## Onde fica cada técnica

| Origem | Skill principal | Técnicas na borda |
|---|---|---|
| Guerreiro | Lâminas | Investida, Corte Transpassante, Vendaval de Aço |
| Cavaleiro | Defesa | Provocação, Golpe de Escudo, Abalo de Ferro |
| Paladino | Sagrada | Martelo da Justiça, Fio da Aurora, Martelos da Alvorada |
| Curandeiro | Sagrada | Círculo de Cura, Luz Guia, Renovar |
| Xamã | Natural | Totem da Tempestade, Chamado do Trovão, Pisada do Trovão |
| Druida | Natural | Chamar Lobo, Forma de Lobo, Erupção de Espinhos, Forma de Javali |
| Necromante | Sombria | Erguer Esqueleto, Ossário, Maré de Ossos |
| Bruxo | Sombria | Maldição da Fraqueza, Maldição da Lentidão, Cão do Pacto |
| Feiticeiro | Elemental | Corrente de Raios, Três Sóis, Chuva de Estrelas |
| Mago | Elemental | Seta de Fogo, Lança de Gelo, Onda Flamejante |
| Mago de Batalha | Elemental | Golpe Arcano, Forja Rúnica, Escudo de Mana |
| Assassino | Furtividade | Golpe pelas Costas, Corte da Penumbra, Leque de Adagas |
| Ladrão | Furtividade | Furto, Sumir, Bomba de Estilhaços |
| Arqueiro | Arquearia | Disparo Múltiplo, Flecha Estilhaçante, Chuva de Flechas, Campo Incendiado |
| Monge | Punhos | Rajada de Golpes, Palma Serena, Onda de Ki |
| Bárbaro | Armas Pesadas | Grito Bárbaro, Salto Esmagador, Chuva de Aço |

| Anel | Lugar | Técnicas |
|---|---|---|
| Fronteiras | Linha de Frente | Marcha de Ferro, Contra-ataque |
| Fronteiras | Juramento | Arma Consagrada, Campo de Escudos |
| Fronteiras | Altar | Aura Protetora, Onda Radiante, Portal |
| Fronteiras | Fonte | Árvore Vital, Jardim de Luz |
| Fronteiras | Clareira | Raízes, Forma de Corvo |
| Fronteiras | Vida e Morte | Bosque de Espinheiros, Invocar Espectro |
| Fronteiras | Sepulcro | Dreno de Vida, Covas Famintas |
| Fronteiras | Fogo Profano | Chuva de Enxofre, Poça de Corrupção |
| Fronteiras | Tempestade | Estilhaços, Tempestade Estática |
| Fronteiras | Forja | Órbita Rúnica, Mar de Chamas |
| Fronteiras | Lâmina Encantada | Lâmina Encantada, Lâmina Sombria |
| Fronteiras | Beco | Passo Sombrio, Hemorragia |
| Fronteiras | Emboscada | Armadilha de Laço, Estrepes |
| Fronteiras | Vento | Punhos do Trovão, Flechas Congelantes |
| Fronteiras | Corpo | Chão em Fúria, Mandala dos Punhos |
| Fronteiras | Fúria de Aço | Turbilhão, Ciranda de Lâminas |
| Caminhos | Caminho do Aço | Arrancada Brutal, Golpe Executor, Fenda da Fúria |
| Caminhos | Caminho da Fé | Pilar Solar, Muralha de Escudo |
| Caminhos | Caminho dos Espíritos | Forma de Aranha, Tornado Ancestral, Revoada de Corvos, Forma de Urso, Forma de Slime Glacial |
| Caminhos | Caminho do Além | Forma de Chacal, Chamar Urso, Dízimo Rubro, Forma de Escorpião, Forma de Ent |
| Caminhos | Caminho do Caos | Poço Astral, Forma de Sombra |
| Caminhos | Caminho Arcano | Lâmina Flamejante, Armas Espectrais, Sentinela |
| Caminhos | Caminho da Caça | Véu da Meia-Noite, Nuvem Tóxica, Lâmina Envenenada, Lobo da Neve |
| Caminhos | Caminho do Corpo | Lótus de Aço, Terra Rasgada |
| Domínios | Baluarte | Escudo Divino, Forma de Gárgula |
| Domínios | Ciclo | Forma de Espectro Gélido, Arconte, Forma de Raiz Ancestral |
| Domínios | Arcano | Forma Ígnea, Meteoro, Explosão em Cadeia |
| Domínios | Instinto | Fúria Sangrenta, Lua de Sangue, Forma de Cão Infernal |
| Trono Partido | Trono Partido | Forma de Wyrm, Mimetismo |

Algumas técnicas ganham um efeito extra em certo rank, como o Golpe de Escudo, que soma 120% da defesa no
rank 5. O painel do talento mostra.

## Tipos de habilidade

- **Invisibilidade**: os inimigos perdem você de vista. Atacar revela, e o primeiro
  golpe sai mais forte.
- **Encantamento de arma**: fogo, gelo, raio, veneno, sangue, sagrado ou sombra por
  algum tempo.
- **Movimento**: investidas, saltos e rolamentos seguem a direção em que você anda.
  Durante um rolamento você não recebe dano.
- **Invocações**: seguem você e atacam o seu alvo. São no máximo 4 ao mesmo tempo (6 com
  **Voz da Legião**) e somem ao trocar de mapa. A vida delas acompanha a sua. Em **Invocações**, no menu
  de talentos, escolha a ordem: **Atacar** (dano inteiro) ou **Proteger** (metade do dano, e o aliado mais
  perto recebe 35% de cada golpe que você levar).
- **Defesas ativas**: o Escudo Arcano (Mago) ergue uma barreira de 16% da vida. A Armadilha de Laço
  (Arqueiro) salta 2 passos para trás, deixa o laço no lugar e corta 40% do dano por 3 s.
- **Transformações**: usar a mesma forma de novo desfaz, sem custo. Usar outra
  substitui. **Mimetismo** copia o inimigo mirado.
- **Portal**: leva a cidades e vilas já visitadas, até de dentro de uma masmorra.
  Cancelar devolve a mana. Com **Portal de Volta**, uma saída fica aberta por 60 s.
- **Ressurreição** (pedra-chave): você volta com 40% da vida, uma vez a cada 5 minutos.

## Áreas e efeitos no chão

Cada origem inspira uma área instantânea e um efeito que permanece no chão:

| Inspirada em | Área instantânea | Efeito que permanece |
|---|---|---|
| Guerreiro | **Vendaval de Aço**: uma cutilada larga varre um leque à frente e faz sangrar por 4 s. | **Ciranda de Lâminas**: espadas giram ao seu redor por 6 s e acompanham seus passos, cortando quem chegar perto e fazendo sangrar por 3 s. |
| Cavaleiro | **Marcha de Ferro**: uma onda de choque avança em linha reta. Soma 70% da defesa ao dano e atordoa por 1 s. | **Campo de Escudos**: finca escudos ao redor por 8 s. Inimigos dentro ficam 40% mais lentos; você sofre 12% menos dano enquanto pisar no campo. |
| Paladino | **Martelos da Alvorada**: cinco martelos de luz caem na área mirada. Cada impacto causa 50% mais dano a mortos-vivos. | **Pilar Solar**: um pilar estreito de luz queima a área mirada por 6 s e cura aliados dentro dele. No fim ele explode. |
| Bárbaro | **Fenda da Fúria**: o machado racha o chão em uma linha à frente. Os atingidos ficam 50% mais lentos por 3 s. | **Chão em Fúria**: o solo ao redor treme por 6 s, fere e reduz a velocidade dos inimigos em 35%. |
| Monge | **Onda de Ki**: duas ondas partem do monge em todas as direções. Cada uma causa 75% do dano do Soco. | **Mandala dos Punhos**: desenha uma mandala por 7 s. Punhos de ki golpeiam os inimigos dentro dela e você recupera 2 de stamina por pulso. |
| Arqueiro | **Flecha Estilhaçante**: a flecha explode no ponto mirado e espalha farpas que sangram por 4 s. | **Campo Incendiado**: flechas em chamas cobrem a área mirada. O fogo permanece por 6 s e queima quem entrar. |
| Ladrão | **Bomba de Estilhaços**: arremessa uma bomba que explode na mira e atordoa por 0,8 s. | **Nuvem Tóxica**: quebra um frasco na mira. A nuvem dura 7 s, envenena e reduz a velocidade em 30%. |
| Assassino | **Leque de Adagas**: lança adagas em todas as direções. Causa 60% a mais em emboscadas ou contra vítimas lentas. | **Véu da Meia-Noite**: cobre a área mirada de sombras por 6 s. Fere, reduz a velocidade em 40% e abre a guarda para golpes pelas costas. |
| Mago | **Onda Flamejante**: um leque de fogo avança à frente e deixa os inimigos queimando por 3 s. | **Mar de Chamas**: incendeia a área mirada por 7 s. O fogo nasce pequeno e se espalha. Quem pisa nas chamas continua queimando por 2 s. |
| Mago de Batalha | — | **Órbita Rúnica**: runas giram ao seu redor por 7 s, seguem seus passos e ferem inimigos próximos. No fim, oito delas disparam para todos os lados. |
| Feiticeiro | **Chuva de Estrelas**: sete fragmentos caem na área mirada. Cada um explode em um pequeno raio. | **Tempestade Estática**: uma tempestade permanece na mira por 8 s. A cada pulso, raios atingem até três inimigos. |
| Necromante | **Maré de Ossos**: ossos irrompem em duas ondas ao redor. Os atingidos ficam 40% mais lentos por 2 s, e a segunda onda faz sangrar por 4 s. | **Covas Famintas**: mãos mortas brotam na mira por 8 s, seguram os inimigos (60% mais lentos) e drenam 10% do dano. |
| Bruxo | **Chuva de Enxofre**: cinco brasas profanas caem na área mirada e queimam por 3 s. | **Poça de Corrupção**: uma poça se espalha na mira por 8 s. O dano cresce 10% a cada pulso. |
| Druida | **Erupção de Espinhos**: espinhos rompem o solo ao redor do druida, fazem sangrar e envenenam por 4 s. | **Bosque de Espinheiros**: um espinheiro cresce na mira por 9 s. Fere, reduz a velocidade em 45% e cura aliados dentro dele. |
| Xamã | **Pisada do Trovão**: o chão ressoa ao redor do xamã. Fere e atordoa por 0,9 s. | **Tornado Ancestral**: um tornado nasce na mira e persegue inimigos por 7 s, ferindo tudo o que tocar. |
| Curandeiro | **Onda Radiante**: uma onda de luz fere inimigos e cura todos os aliados ao redor. | **Jardim de Luz**: flores de luz cobrem a área mirada por 9 s. Ferem inimigos e curam aliados a cada pulso. |

## Formas do Druida

Cada forma muda o corpo e o jeito de lutar. Nenhuma ataca sozinha: o poder vem do que você faz ou sofre.

| Forma | Poder |
|---|---|
| Javali | Depois de 3 passos sem parar, o próximo golpe básico corpo a corpo causa 60% mais dano e atordoa por 0,8 s |
| Chacal | A cada 4 s, o golpe básico corpo a corpo salta até um inimigo a até 3 passos e causa 40% mais dano |
| Escorpião | Metade dos acertos envenena por 4 s |
| Raiz Ancestral | Ao surgir, e quando apanha de perto, prende os inimigos próximos por 1,5 s, no máximo a cada 5 s |

## Passivas de área e de aura

**Força das auras** aumenta gritos, auras e escudos em grupo, incluindo Aura Protetora, Muralha de Escudo e Escudo Divino.
A redução de dano total para em 60%.

Passivas de área valem para **todas** as habilidades em área do personagem:

| Passiva | Por talento | Teto |
|---|---|---|
| Raio das habilidades em área | +6% ou +7,5% | +60% |
| Duração dos efeitos no chão | +15% | +75% |
| Força dos efeitos no chão (dano e cura) | +7,5% ou +9% | +60% |
| Ritmo dos efeitos no chão (mais pulsos no mesmo tempo) | +7,5% ou +9% | +40% |

Cada personagem mantém até dois efeitos da mesma habilidade, e o mais antigo sai. O
dano do chão não ativa efeitos de lendários nem provoca criaturas calmas.

## Ataques básicos

O **ataque padrão** é o primeiro slot da barra, com moldura dourada. Para trocar,
clique nele ou use o botão **"Ataque: …"** da aba Talentos. Serve qualquer ataque
básico ou habilidade que você conheça.

| Ataque | Custo | Dano | Recarga | Padrão para |
|---|---|---|---|---|
| Golpe | 14 de vigor, +1,2% por nível | Da arma, nos 3 tiles à frente | Conforme a arma | Lâminas, Pesadas, Defesa, Furtividade |
| Soco | Vigor, conforme a recarga | Dos punhos, sem contar a arma | 0,45 s | Punhos |
| Flecha Simples | 12 de vigor, +1,2% por nível | 8, alcance 340 px | 0,55 s, com 0,3 s de corda puxada | Arquearia |
| Faísca do Vento | Nenhum | 8, alcance 200 px | 0,45 s, com 0,3 s de conjuração | Magias |

Se a habilidade escolhida também estiver na barra, as duas dividem a recarga.

## Contragolpe

É o que o ataque padrão corpo a corpo solta depois de uma esquiva perfeita. O espaço fica ao lado do
ataque padrão, na aba Talentos; clique nele para trocar.

- Sem nenhum contragolpe liberado, é o próprio ataque padrão, 50% mais forte.
- Ao comprar o **Corte Transpassante** ou o **Corte da Penumbra**, ele é equipado ali na hora, no lugar
  do anterior, e não ocupa a barra.
- Com os dois liberados, você escolhe. O golpe padrão continua entre as opções.

## Magias que não vêm da roda

Todos conhecem **Cura** (18 de mana, +30 de vida), **Projétil Mágico** (15 de mana, 20
de dano, 0,35 s de conjuração; faz curva atrás do inimigo à frente dele) e **Disparo** (22 de vigor, 25 de dano + 1,5 vez o do arco, recarga de 5 s). O Disparo é o tiro pesado do arco:
puxa a corda por 0,8 s, a 20% do passo, e atravessa todos os inimigos em linha. Outras magias vêm de equipamento, como os
focos e dois anéis, e só valem enquanto a peça estiver equipada: veja
[Focos mágicos](equipamento.md#mãos-e-peso).

**Magias de arco** somem da barra sem um arco na mão e voltam ao mesmo slot quando
você equipa um.

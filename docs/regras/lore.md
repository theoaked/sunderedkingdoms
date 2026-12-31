# Lore

A fonte é o [livro da lore](../lore/livro_da_lore.md), escrito pelo usuário. Falas, preços, pistas e finais saem dele.
**Não altere o livro.** Se o jogo e o livro divergirem, avise.

## O mundo em poucas linhas

- **Pedrabrasa** era uma cidade de mil anos, construída na boca do vulcão adormecido **Magmord**. Ninguém tinha magia.
- **Há centenas de anos** um meteoro caiu ali: o **Cataclismo**. Abriu a cratera e trouxe magia, criaturas e mortos que
  se levantam. A cratera **não** é milenar; a cidade é que era.
- Ninguém sabe a origem do meteoro. Uns falam em castigo, outros em um deus expulso. São boatos, e devem soar como boato.
- Hoje são cinco reinos, cada um com uma **corte** (a oeste da cidade) e uma **guilda** (ao norte). Quase sempre as duas
  têm razão e brigam pelo mesmo pão, água ou madeira.
- Quem joga é alguém comum que chega de fora, sem profecia nem linhagem.

## Os Oito

| Deus | Domínio | Padroeiro do templo de |
|---|---|---|
| Vulkor, o Ferreiro Cego | Forja, terremotos, vulcões, ofício | Fortefrio |
| Sólvia, a Chama Serena | Sol, agricultura, cura, hospitalidade | Solmorto |
| Maelgoth, o Senhor das Cinzas | Morte, cremação, pragas, renovação | |
| Aurelia, a Dama do Juramento | Guerra, leis, honra, diplomacia | Altarrubra |
| Vaelen, o Sussurro da Maré | Oceanos, ventos, navegação, comércio | Porto da Bruma |
| Sylvara, a Tecelã de Raízes | Florestas, caça, medo do desconhecido | Bastião do Carvalho |
| Noctis, o Véu de Vidro | Segredos, astronomia, ciência proibida, espionagem | |
| Kaelor, o Relojoeiro de Osso | Tempo, calendários, história, destino | (santuário no campo) |

As imagens de praças, ruínas e templos ficam em `scripts/world/sacred_art.gd`.

## O segredo do autor

A parte IV do livro (capítulos 18 a 22) é **reservada**. Nenhum texto do jogo pode dizer:

- o nome **Véridis**, "Primeiro Erro" ou "Inominável", nem o que é o Escólio Vazio;
- como certeza, que o meteoro era um deus, ou de onde veio a magia. O boato público (acima) pode aparecer.

O que o jogo pode mostrar são **indícios sem explicação**: nove templos para oito deuses, nove matrizes de selo, um altar
de nove lados, nomes raspados, contas que sobram um, a Inquisição atrás de livros sem autor, um pergaminho que fala
de um nono deus com o nome incompleto. Ninguém no jogo sabe ligar as peças. Antes de escrever sobre isso, leia o apêndice
"Cronologia e continuidade" (memória pública e segredo de autor).

## Os cinco reinos

| Cidade | Bioma | Soberano | Corte | Guilda | Final da corte | Final da guilda |
|---|---|---|---|---|---|---|
| Bastião do Carvalho | Floresta | Rei Aldren | Salão das Folhas | Vigias do Carvalho | A Estrada de Dentro | O Canil das Vozes |
| Altarrubra | Planícies | Rainha Dahlia (antes, regência do Conde Bertram) | Corte das Espigas | Ceifeiros de Cinza | A Sala do Segundo Prato | Os Fornos da Fome |
| Porto da Bruma | Costa das planícies | Rainha Ondine | Paço das Marés | Irmandade da Bruma | O Tribunal da Baixa-Mar | A Enfermaria à Deriva |
| Solmorto | Deserto | Rei Nadir | Trono do Zênite | Guardiões da Cisterna | A Chancelaria Submersa | A Casa dos Odres Vazios |
| Fortefrio | Neve | Rainha Astrid | Salão Boreal | Sentinelas da Geada | A Hora sob Valgelo | A Garganta do Eco |

**Vilas**: Aldeia do Musgo, Vau dos Corvos e Lenhafria (floresta); Trigal Cinzento, Vau Sereno, Moinho do Enforcado, Ponte
Quebrada, Cruz das Viúvas e Campo dos Ossos (planícies); Poço Amargo, Oásis da Viúva, Duna Partida, Vila Escorpião e
Pedra do Sol (deserto); Pinhal Branco, Aldeia da Nevasca e Lareira Velha (neve). **Ruínas de Valgelo** é cidade morta. A
cratera não tem moradores estáveis. Nomes e níveis valem como estão em `data/world_layout.json` e `data/regions.json`.

## O que está no jogo

- **O começo** em Lenhafria, com a carroça quebrada (`inicio.json`).
- **A estrela caída** (`star_1` a `star_9` e dois finais, `saga.json`), marcador ciano.
- **O trono vazio** (`trono_1` a `trono_8`, mais uma memória). Altarrubra começa sem rainha. Leah, na fila do caldo em
  Trigal, é a rainha **Dahlia**. Enquanto `Story.has_queen()` for falso, a corte não abre missões. O fim da trama dá o
  posto máximo dela.
- **Dez finais**, um por corte e um por guilda, com mapa, chefe e decisão. Abrem depois do sexto serviço e **não** criam
  um sétimo posto. Quem já tomou uma decisão antes sempre encontra a consequência; quem não tomou tem um caminho padrão.
- **348 crônicas** em `data/lore/`: história, costumes, pistas, estradas, deuses, tribos e lembranças.
- **Templos, estátuas e o marco dos Nove.**
- **Peças de reputação** dos seis postos de cada casa.

## O que só está no livro

- A parte IV inteira (o segredo acima), incluindo os véridianos e o que se passa entre os Oito.
- O que o livro chama de **decisão em aberto**: por que o personagem foi atraído, o que é a "semente" das pedras da
  estrela, por que a queda foi em Magmord. Não invente resposta: pergunte.

Esta lista foi feita por busca nos dados e pelos apêndices, sem comparar cada cena do livro. Confira antes de afirmar que
uma cena existe.

## Como escrever

- **Curto e concreto.** Objeto, preço, gesto, número. Nada de discurso sobre o destino do mundo.
- Se o livro tem a fala pronta, **use a fala do livro**. Só encurte para caber.
- **Nenhuma decisão tem lado certo.** A consequência aparece num objeto, num gesto ou numa pessoa, não num sermão.
- Ninguém sabe mais do que deveria saber. A memória pública tem versões que se contradizem.
- **Nenhuma missão trava.** Falhar sempre permite tentar de novo.
- Limites: 420 caracteres na oferta e nas etapas, 700 na crônica, 34 no nome da missão.

## Nomes

- **Personagem tem nome em inglês nas duas línguas**: "Carreteira Zinnia", "Wagoner Zinnia". Profissão, título e apelido
  são traduzidos.
- **Deuses mantêm o nome do livro** nas duas línguas. **Lugares** têm o nome do livro em português e tradução no inglês
  (Porto da Bruma, *Mistharbor*); a tabela é `data/i18n/en/nomes.json`.
- O livro continua com os nomes originais. A ligação está em [nomes dos personagens](../lore/nomes_personagens.md); nome
  novo entra lá.
- Morador com fala ou serviço tem nome próprio.

Formato dos arquivos: [Arquivos da história](../desenvolvimento/conteudo/historia.md). Funcionamento:
[História e missões](../desenvolvimento/arquitetura/historia-e-missoes.md).

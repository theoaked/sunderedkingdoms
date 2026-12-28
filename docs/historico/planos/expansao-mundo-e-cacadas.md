# Plano de implementação — expansão do mundo, transportes e caçadas

**Estado em 26/12/2026** — passo 1 concluído. O passo 2 aguarda autorização. Os números de balanceamento são propostas para os próximos testes.

## 1. Resultado esperado

O jogador deve encontrar mais território selvagem entre as cidades, reconhecer de longe os pontos de viagem e conseguir completar uma caçada comum em uma única saída. Ao matar um alvo, deve saber onde procurar os demais. A missão final da mochila passa a começar e terminar em Duna Partida.

| Pedido | Proposta inicial | Como verificar |
|---|---|---|
| Dobrar o mapa | Passar de 600 × 450 para 900 × 600 células, de 270.000 para 540.000 | Medir a área total, a terra caminhável fora das cidades e os percursos entre portões |
| Preservar cidades | Manter as plantas, dimensões, bairros, palácios, comércios e rondas | Comparar os locais antes e depois, com capturas e testes de acesso |
| Destacar a viagem rápida | Equipar as cinco paradas terrestres e as três marítimas com veículos regionais | Chegar a cada NPC, abrir o diálogo e viajar nos dois sentidos permitidos |
| Criaturas neutras | Algumas espécies passam a reagir apenas quando atacadas | Aproximar-se, atacar, afastar-se e voltar, com e sem invocações |
| Mudar a missão da mochila | Transferir Baltar e a missão para Duna Partida e manter uma oficina comum no Bastião | Validar partidas novas, antigas, com missão ativa e com a recompensa recebida |
| Melhorar as caçadas | Áreas aproximadas, grupos suficientes e reposição por tempo de jogo | Completar “Seiva escura” sem recarregar o mapa e sem marcador preso em um cadáver |

**Interpretação de 2×.** A proposta dobra a superfície total. Os eixos crescem 50% e 33,3%, respectivamente. Dobrar ambos levaria a 1.080.000 células, quatro vezes a área atual. Preservar a escala de 32 px por célula e a velocidade de caminhada. A distância final de cada estrada será medida após a geração.

## 2. Preparação e ordem de execução

1. [x] Registrar o estado de referência do mundo, das paradas e dos saves antes de mover coordenadas.
2. [x] Ampliar a geografia e validar os caminhos. Em paralelo, desenvolver a neutralidade e a reposição de inimigos em mapas pequenos.
3. [x] Integrar os grupos de caça ao gerador e conectar o estado de cada ponto de surgimento aos dois mapas da interface.
4. [x] Posicionar os veículos e a oficina de Duna Partida na geografia validada. A arte pode começar antes, usando os recortes e as perspectivas das construções atuais.
5. [ ] Finalizar a migração de saves, medir desempenho, jogar as rotas críticas e ajustar o balanceamento. **Falta:** jogar as rotas críticas à mão e ajustar o balanceamento a partir disso.

**Coordenação dos arquivos.** Uma única frente deve alterar `data/world_layout.json` e `tools/build_overworld.gd` e regenerar o mundo. As frentes de combate, interface e arte podem trabalhar em paralelo usando os contratos das seções 4 a 7. Evitar mudanças manuais nos dados gerados que seriam apagadas na próxima geração.

### Passo 1 concluído em 26/12/2026

- [x] Registrar a semente atual, os limites do mapa, os centros dos assentamentos, as entradas de masmorras, as chegadas de viagem e as posições dos baús. As coordenadas atuais estão registradas por ID. As novas serão comparadas após a geração do passo 2.
- [x] Medir a duração dos trajetos a pé entre as cinco grandes cidades pelas estradas. Registrar também Bastião → Aldeia do Musgo, Solmorto → Duna Partida e Duna Partida → Forte dos Bandidos.
- [x] Contar células caminháveis, áreas seguras, água e montanhas por bioma, pontos de surgimento por espécie e inimigos simultaneamente ativos. A cena atual tem 526 pontos de surgimento no mundo aberto.
- [x] Criar saves de teste na praça, em uma oficina, em terreno selvagem, dentro de uma masmorra e com viagens desbloqueadas. Guardar cópias com 60, 80 e 100 espaços e com a missão da bolsa em estados diferentes.
- [x] Medir tempo de entrada no mundo, memória, tempo por quadro e abertura do mapa grande na mesma máquina e resolução. Usar pastas temporárias de save em todas as verificações.

**Resultados** — [Relatório do passo 1](../../../evidencias/expansao_mundo/passo_1/README.md) · [Coordenadas e contagens](../../../evidencias/expansao_mundo/passo_1/baseline.json) · [Cinco saves de teste](../../../evidencias/expansao_mundo/passo_1/saves) · [Ferramenta de medição](../../../tools/check_world_baseline.gd)

- Três execuções renderizadas a 1280 × 720, com 97 verificações aprovadas em cada uma. Entrada mediana de 2,934 s e primeira abertura mediana do mapa de 17,976 ms.
- Das 270.000 células atuais, 197.922 são caminháveis fora das zonas seguras. Foram encontrados 526 pontos de surgimento de 38 espécies. As 29 amostras locais registraram entre 5 e 25 inimigos ativos.
- Treze trajetos concluídos em simulação de caminhada sem combate. A mediana dos dez pares de grandes cidades foi de 320 passos entre centros e 275 passos entre os limites seguros.
- A missão “Seiva escura” pede três abates. Os quatro pontos de Árvores Apodrecidas estão dispersos. Os dois mais próximos distam pelo menos 29 passos ortogonais.
- Os cinco saves no formato 5 foram recarregados e conferidos, incluindo o estado pronto para entrega no Forte. Os arquivos reais do jogador ficaram fora do teste.

### Passos 2 a 4 concluídos em 26/12/2026

- Mundo de 900 × 600, renascimento por tempo, criaturas neutras, grupos de caça, áreas nos mapas, veículos, oficina de Duna Partida e migração dos saves (formato 6).
- [Medições e comparação](../../../evidencias/expansao_mundo/passo_2/README.md) · [Capturas dos mapas](../../../evidencias/expansao_mundo/passo_3) · [Capturas dos veículos e da oficina](../../../evidencias/expansao_mundo/passo_4)
- Decisões tomadas na execução: as espécies neutras continuam agressivas em masmorras; as entradas da Mina, das Catacumbas e da Tumba foram aproximadas da estrada para manter o nível do entorno.

**Próxima etapa** — jogar as rotas críticas e ajustar o balanceamento (passo 5).

## 3. Mundo aberto com o dobro da área

**Arquivos principais** — `data/world_layout.json`, `tools/build_overworld.gd`, `data/chests.json`, `scripts/world/grid.gd`, `scripts/world/tile_streamer.gd` e `scripts/world/town_life.gd`.

### 3.1 Geografia proposta

Usar origem aproximada `(-165, -307)` e manter o Bastião do Carvalho centrado em `(0, 0)`. Para a primeira geração, transformar posições globais por `x × 1,5` e `y × 4/3`, arredondando para a célula mais próxima. Os números abaixo são pontos de partida. Ajustar manualmente após conferir as rotas e a costa.

| Local | Centro atual | Centro proposto |
|---|---|---|
| Bastião do Carvalho | (0, 0) | (0, 0) |
| Altarrubra | (220, −5) | (330, −7) |
| Porto da Bruma | (415, 70) | (623, 93) |
| Solmorto | (105, 150) | (158, 200) |
| Fortefrio | (105, −170) | (158, −227) |
| Duna Partida | (190, 175) | (285, 233) |
| Forte dos Bandidos | (360, 90) | (540, 120) |

- [x] Transformar os centros das cidades, vilas, ruínas, acampamentos, masmorras, lagos, cratera, pontos de rios e desembarques. Reavaliar pontes, praias, largura das passagens e o comprimento do cais.
- [x] Conservar as coordenadas locais dos edifícios, guardas, NPCs, portas, balcões e rotas de moradores. Manter o bloco histórico do Bastião e suas entradas para a cripta e a caverna. Para objetos ligados a um local, como os baús de um acampamento, preservar o deslocamento em relação ao centro.
- [x] Em `_compute_terrain()`, substituir os limites absolutos de neve, deserto, floresta e litoral por referências proporcionais ao mapa. Revisar a cratera e as duas passagens em conjunto para manter o acesso ao núcleo. Conferir os limites reais do bioma das entradas.
- [x] Recalcular estradas e trilhas com os portões como referência. Conferir os cruzamentos depois da aplicação dos bairros expandidos. Os caminhos principais precisam funcionar com movimento exclusivamente horizontal e vertical.
- [x] Preservar os 25 baús do mundo aberto e os IDs de coleta. Garantir acesso pela célula ao sul, coerência do nível e bioma do equipamento e ausência de sobreposição com NPCs e pontos de surgimento.
- [x] Reposicionar os NPCs de campo junto aos pontos descritos nas missões. Revisar direções e referências geográficas em `data/quests.json` e `data/dialogues.json`, inclusive para as missões de coleta.

### 3.2 Como aproveitar os espaços novos

| Região | Composição proposta | Ligação com missões |
|---|---|---|
| Floresta Sombria | Clareiras entre bosques, troncos apodrecidos e trilhas que se afastam da estrada | Árvores Apodrecidas em mata profunda, lobos fora do portão norte e morcegos nos arredores |
| Planícies de Cinza | Campos de cultivo, cercas interrompidas e acampamentos junto às rotas comerciais | Javalis nos campos, goblins próximos a Trigal e bandoleiros no caminho do porto |
| Deserto Rubro | Dunas, corredores entre rochas, poços e restos de caravanas | Aranhas perto de Duna Partida e em uma segunda área próxima a Solmorto |
| Ermos Gelados | Bosques de pinheiros, lagos congelados, vales e passagens de montanha | Esqueletos longe das estradas, espectros em Valgelo e yetis no norte |
| Cratera da Estrela Caída | Borda de cinzas, rocha vulcânica e travessias legíveis sobre o terreno perigoso | Cães Infernais na borda e nas passagens, conservando a progressão de nível |

- [x] Comparar a distribuição das faixas `road`, `wild` e `deep` após recalcular as distâncias das estradas. Manter uma rota de menor risco e recompensar desvios para áreas profundas. Evitar que toda a área adicional fique na faixa de maior dificuldade.
- [x] Verificar se cada cidade ganhou distância de caminhada até os assentamentos vizinhos. Usar como meta inicial pelo menos 30% de aumento mediano entre as grandes cidades e crescimento da área selvagem caminhável em cada bioma. Corrigir trechos vazios ou estreitos após o primeiro percurso jogado. Mediana de 47%. **Falta:** o primeiro percurso jogado.
- [x] Regenerar `scenes/world/overworld_tiles.tscn`, `scenes/world/world_overworld.tscn` e `data/regions.json`. Repetir a geração com a mesma semente e comparar posições, acessos e populações.

## 4. Grupos de caça e distribuição de inimigos

**Ponto de partida** — das 38 missões de abate atuais, 25 têm alvos no mundo aberto sem indicação de outro mapa. As demais precisam manter a navegação até as entradas de mapas e os encontros especiais. Preparar uma tabela automática de missão, espécie, quantidade, região, objetivo geográfico e pontos acessíveis.

1. [x] Definir áreas de caça em `data/world_layout.json` com ID estável, bioma, faixas de dificuldade permitidas, referência geográfica, raio e IDs das missões atendidas. Ler de `data/quests.json` a espécie e a quantidade pedida para evitar duplicar os números.
2. [x] Reservar os locais após o planejamento das cidades e zonas protegidas. Reaproveitar pontos já compatíveis. Completar os grupos antes de distribuir o restante da fauna aleatória. Respeitar a espécie permitida pelo grupo regional de `biome_mobs`.
3. [x] Para inimigos comuns, começar com o total exigido mais uma unidade de margem em um raio aproximado de 12 a 18 células. Para elites, garantir a quantidade pedida e separar os encontros. Manter chefes únicos. Quando duas missões próximas usam o mesmo grupo, considerar a maior quantidade necessária.
4. [x] Distribuir posições caminháveis em pequenos conjuntos, com espaço para enfrentar um ou dois inimigos por vez. Verificar caminhos locais entre os pontos para impedir que um rio ou penhasco divida o grupo. Conservar a distância mínima atual de seis células entre pontos genéricos como referência.
5. [x] Excluir áreas seguras, portões, células de chegada, entradas, baús e rotas principais. Conferir a distância de agressão e o alcance de perseguição. Repetir o teste do portão norte do Bastião, onde lobos e aranhas já tentaram entrar.
6. [x] Gravar o ID da área nos pontos gerados, por exemplo no metadado `hunt_site`. Gerar um relatório de cobertura e sinalizar missão sem quantidade suficiente com ID, motivo e localização. Evitar completar uma caçada com inimigos de outra região distante.

| Caso para jogar | Quantidade pedida | População inicial proposta |
|---|---:|---:|
| Seiva escura, na mata profunda | 3 Árvores Apodrecidas | 4 |
| Caçadas de lobos do Bastião | 3 e 4 lobos | 5 compartilhados, longe da muralha |
| Trigal Cinzento | 5 Goblins Pardos | 6 |
| Duna Partida | 5 Aranhas das Areias | 6 |
| Corte de Solmorto | 6 Aranhas das Areias | 7 em outra área |
| Ermos Gelados | 2 Trolls do Gelo | 2 separados |

**Critério de aceite** — com os grupos disponíveis, cada missão comum deve poder ser concluída em uma visita à área indicada. Se outra caça já consumiu parte do grupo, o jogador pode esperar a reposição ou seguir para outra área compatível.

## 5. Reposição por tempo e criaturas neutras

### 5.1 Renascimento automático

O jogo já possui temporizadores em `scripts/world/enemy_spawner.gd`. Hoje os inimigos comuns levam de 90 a 180 segundos, elites levam 300 e chefes têm configuração de 600 segundos. A recriação do mapa também interfere nesse ciclo. O primeiro teste deve reproduzir a espera no mundo aberto e em uma caverna sem atravessar uma saída.

| Categoria | Proposta de teste | Regra |
|---|---|---|
| Comum | 20 a 40 segundos conforme nível | Reposição individual |
| Elite | 60 segundos | Evitar que reapareça durante o mesmo combate |
| Chefe | Manter a regra atual | Preservar o fluxo de saída e retorno das masmorras |
| Ponto com tempo explícito | Respeitar `respawn_delay` | Auditar exceções e registrar o motivo |

- [x] Registrar a morte real separadamente da remoção por distância, troca de mapa ou encerramento de cena. Garantir uma única contagem de morte, experiência e saque.
- [x] Em `scripts/world/world_manager.gd`, usar o relógio de jogo para registrar o instante de retorno de cada inimigo comum ou elite morto. Usar uma chave estável por mapa e ponto de surgimento. Salvar apenas prazos pendentes e remover os vencidos.
- [x] Ao trocar de mapa ou carregar o save, restaurar o tempo restante antes de criar o inimigo. Pausar a contagem nos menus que pausam o jogo. Saves antigos começam sem prazos pendentes.
- [x] Em áreas distantes, deixar o retorno pendente até a aproximação do jogador. Se o ponto estiver ocupado, dentro de uma área segura ou junto ao personagem, escolher uma posição próxima válida ou tentar de novo depois. Evitar reaparecer sobre o jogador e preservar o saque no chão.
- [x] Expor uma consulta leve de disponibilidade para o mapa. Distinguir vivo, pronto para surgir quando o jogador se aproximar e aguardando o prazo. A consulta do mapa não deve instanciar inimigos.

### 5.2 Neutralidade

**Arquivos** — `data/mobs.json`, `scripts/enemies/enemy.gd`, `scripts/allies/ally.gd`, `scenes/ui/nameplate.gd` e rotinas de seleção automática de alvo.

- [x] Definir por espécie uma propriedade opcional de neutralidade. Manter o comportamento atual como padrão. Testar inicialmente morcego comum, slime comum, javali selvagem, slime de gelo e chacal. Revisar essa seleção após jogar cada bioma. **Falta:** a revisão depois de jogar.
- [x] Enquanto tranquilo, o animal pode circular. Aproximar-se, passar ao lado, mirar e aceitar uma missão não iniciam combate. Permitir ataque manual e identificar o estado com um símbolo discreto e tom âmbar na placa.
- [x] Ao receber dano de um ataque, inclusive em área, a criatura passa a reagir à fonte responsável. Considerar autoria de projéteis e invocações. Evitar que companheiros e ataques automáticos escolham uma criatura tranquila sem ordem do jogador.
- [x] Aplicar perseguição, retorno e proteção das cidades já existentes. Restaurar a neutralidade após o retorno completo à origem ou ao renascer. Evitar provocar a espécie inteira.
- [x] Testar ataque letal no primeiro golpe, dano contínuo, aliados, troca de alvo, morte do jogador e retorno à origem. Conferir que o abate conta normalmente para a missão e gera saque uma única vez.

## 6. Áreas de missão nos mapas

**Arquivos** — `scenes/ui/quest_target.gd`, `scenes/ui/minimap.gd`, `scenes/ui/world_map.gd` e `scripts/globals/quest_log.gd`.

### Seleção do destino

1. [x] Preservar primeiro os destinos de entrega, conversa, coleta, saída para outro mapa e chefes únicos. Aplicar a área aproximada às caçadas de inimigos comuns e elites repetíveis.
2. [x] Procurar grupos da espécie vinculados à missão, priorizando o local citado no texto e a quantidade restante. Para mapas antigos sem metadados, agrupar pontos próximos e alcançáveis da mesma espécie.
3. [x] Calcular o centro e o raio a partir dos pontos de origem do grupo, com margem de poucas células. Manter a área estável durante o combate. A contagem disponível deve excluir os mortos e incluir pontos distantes prontos para surgir.
4. [x] Ao esgotar o grupo, indicar outro grupo compatível com alvos disponíveis. Se não houver, manter a área com aviso de reposição e tempo aproximado. Evitar alternância de destino a cada passo.
5. [x] Ao atingir a meta, remover a área imediatamente e orientar o jogador para o NPC de entrega ou a saída correta. Limpar a indicação ao concluir ou deixar de acompanhar a missão.

### Desenho e atualização

- [x] Compartilhar uma única resolução de destino entre os dois mapas. Preservar o contrato de `QuestTarget.find_target()` usado pela interface e pelos testes. Adicionar informação de raio em células, disponibilidade e próxima reposição para as caçadas.
- [x] Desenhar preenchimento translúcido e borda legível na cor da missão, com destaque para a missão acompanhada. Mostrar nome do alvo e progresso no mapa grande. Quando estiver fora do minimapa, indicar a direção da área.
- [x] Ajustar recorte, zoom, deslocamento e escala à nova extensão do mundo. A indicação pode orientar em região desconhecida sem revelar o terreno ou liberar viagens. Verificar sobreposição de duas missões no mesmo grupo.
- [x] Atualizar ao aceitar, abater, renascer, entregar, trocar de mapa ou carregar um save. Indexar os pontos por espécie e área ao carregar o mapa para evitar percorrer todos a cada quadro.

**Roteiro de aceite de “Seiva escura”** — aceitar a missão no Salão das Folhas. Confirmar a mesma área nos dois mapas. Abater a primeira árvore e verificar o progresso de 1/3, com a área ainda válida. Repetir em 2/3. Em 3/3, a área desaparece e surge a orientação para o rei Aldren. Entregar, salvar e recarregar. Repetir com o grupo já esgotado e conferir o retorno por tempo.

## 7. Pontos de viagem com identidade regional

**Arquivos** — `data/world_layout.json`, `scripts/world/travel.gd`, `scripts/world/overworld_relief.gd`, `tools/build_overworld.gd` e novos recursos em `assets/tiles/`.

Atualmente há cinco paradas de carroça e três de barco. Porto da Bruma atende às duas redes com NPCs diferentes. Preservar os destinos e os diálogos existentes. Preparar as artes para reutilização em futuras paradas de vilarejos.

| Parada | Direção de arte | Identificação à distância |
|---|---|---|
| Bastião do Carvalho | Carroça de carvalho, lona verde e ferragens | Folha dourada na flâmula |
| Altarrubra | Carroça de carga, toldo vermelho e sacas de cereal | Espiga na lateral |
| Porto da Bruma, terrestre | Carroça portuária azul, cordas e caixotes | Roda e bandeirola azul |
| Solmorto | Caravana com toldo ocre, alforjes e jarros de água | Sol turquesa e arreios de camelo |
| Fortefrio | Trenó de madeira, patins metálicos, mantas e lanternas | Estandarte com floco de neve |
| Porto da Bruma, marítima | Embarcação no cais e ponto de embarque ao lado de Tobias | Vela listrada e placa de âncora |
| Enseada do Sol Poente | Barca de pesca com vela alaranjada e redes | Boia e amarras na praia |
| Cabo Gelado | Barco reforçado, proa alta e peles | Lanterna fria e bandeira azul-clara |

- [x] Prototipar uma carroça e um barco na escala e inclinação das casas. Usar PixelLab, se disponível e útil, para produzir sprites originais. Validar primeiro as duas silhuetas no jogo antes de gastar créditos nas variantes. Guardar fontes, recortes, pivôs e configurações de importação.
- [x] Ancorar a arte pelos metadados `travel_net`, `travel_stop` e `arrive_cell`. Posicionar o casco na água e o barqueiro em terra. Se a bilheteria ficar longe do cais, sinalizar o percurso e manter o acesso ao diálogo.
- [x] Reservar apenas a base física do veículo. Aplicar ordenação por profundidade e oclusão coerente quando o personagem passar atrás da lona ou do casco. Testar o acesso pelo teclado, controle e mouse, sem obstruir rondas, saídas e chegadas.
- [x] Comparar os preços antigos e novos. O custo atual depende da distância entre as paradas. Manter a fórmula no primeiro teste e avaliar o impacto no ouro disponível antes de propor alteração econômica. Fórmula mantida; a soma das 13 rotas subiu 36%. **Falta:** avaliar o peso no ouro do jogador.

## 8. Oficina de Duna Partida

**Decisão proposta** — Baltar muda sua oficina para Duna Partida. Outro coureiro assume o balcão do Bastião. As melhorias adquiridas em todas as oficinas continuam valendo.

1. [x] Criar `market_couro_duna` em uma casa acessível da vila, com bancada, mochila em exposição, couro curtido e roupa apropriada ao deserto. Manter a Pastora Yara e o Mercador Faruk acessíveis. Verificar a escolha da arte por bioma, pois Duna não pertence à lista de capitais.
2. [x] Ajustar `data/appearance.json`, `data/world_layout.json`, `data/dialogues.json` e `scenes/ui/dialogue_panel.gd`. Mover o contrato especial para o diálogo de Baltar em Duna. Ao atingir 80 espaços, os demais vendedores devem indicar o novo destino.
3. [x] Atualizar `giver_npc_id`, texto de retorno e descrição de `crow_satchel` em `data/quests.json`, além da descrição de `folded_satchel` em `data/items.json`. Preservar os IDs da missão e do objeto. Conferir diário, marcadores e falas após a entrega.
4. [x] Manter seis compras de dez espaços até 80. A Bolsa das Mil Dobras permanece como saque garantido do Barão Corvo no Forte dos Bandidos durante a missão. A entrega em Duna Partida concede mais 20 espaços permanentes uma única vez.

**Gancho de roteiro sugerido** — Baltar acompanha as caravanas que cruzam Duna Partida. Seu aprendiz inventou um forro dobrável para levar mantimentos por longas distâncias. O Barão Corvo roubou a bolsa na última travessia. Ao recuperá-la, Baltar incorpora o forro à mochila já reforçada do jogador.

**Aceite** — testar 70, 80 e 100 espaços, compras feitas em cidades diferentes, missão aceita antes da atualização, bolsa já coletada ou depositada no banco e entrega já concluída. Uma missão antiga pronta para entrega deve apontar para Duna Partida sem exigir outra luta.

## 9. Migração dos saves e desempenho

**Arquivos** — `scripts/globals/save_system.gd`, `scripts/globals/map_fog.gd`, `scripts/world/world_manager.gd`, `scripts/world/travel.gd`, `scripts/abilities/portal.gd` e `scenes/ui/map_render.gd`.

- [x] Versionar a mudança de geografia. O formato atual de save é 5. Aplicar a migração uma única vez, antes de restaurar a posição no mundo aberto. Preservar coordenadas internas das masmorras e da área histórica do Bastião.
- [x] Dentro dos assentamentos, transportar o jogador pelo deslocamento relativo ao centro antigo. Em campo aberto, transformar a posição e procurar uma célula livre conectada à malha de caminhos. Se não houver posição local segura, usar a chegada do assentamento mais próximo e explicar o reposicionamento.
- [x] Remapear a névoa de exploração para os limites novos. Preservar por ID as células de chegada e os centros já descobertos, usados por viagem rápida e portais. Evitar liberar destinos desconhecidos. O modo de teste “Revelar todo o mapa” deve continuar reversível.
- [x] Preservar progresso das missões, itens, banco, baús abertos, recompensas únicas e registros de chefes. Carregar, salvar de novo e recarregar para provar que o deslocamento não se repete.
- [x] Verificar a memória dos mapas pré-renderizados, o carregamento da grade e a ativação de inimigos distantes. Medir os mesmos percursos da linha de base. Investigar aumentos relevantes de tempo de quadro ou travamentos ao entrar em regiões densas.

## 10. Testes e entrega

Executar com Godot 4.6 em pastas temporárias de save separadas. Adaptar coordenadas fixas nos testes usando o layout e os IDs reais. Manter as verificações de caminho, quantidade, origem do saque e segurança.

| Frente | Verificações existentes | Cobertura a acrescentar |
|---|---|---|
| Geração e acessos | `check_overworld_v7`, `check_regions_v7`, `check_cities_v7`, `check_houses`, `check_architecture` | Dimensões exatas, área selvagem, percursos antigos e novos, grupos sem isolamento, desembarques |
| Transporte | `check_markets`, `check_town_models` | Oito paradas, veículos, chegadas livres, rotas de moradores e tarifas |
| Combate | `check_mobs_v7_n1`, `check_mobs_v7_n2`, `check_mobs_v7_v`, `check_dungeons_v7` | Neutralidade, dano por aliado, espera local, troca de cena, ausência de duplicação |
| Missões e interface | `check_quests`, `check_hud_v8`, `check_options`, `check_markets` | Cobertura das 25 caçadas externas, atualização das áreas, névoa e navegação entre mapas |
| Mochila e saves | `check_progression`, `check_save_menu`, `check_v7_integration` | Transferência para Duna, saves antigos, viagens liberadas e uso do centésimo espaço |
| Desempenho | `check_perf_v7` com `--fixed-fps 60` | Atualizar a escala do cenário sintético e medir também o mapa real de 900 × 600 |

### Condições para encerrar a implementação

- [x] Todas as cidades, vilas, entradas, paradas e os 25 baús externos são alcançáveis a pé. O jogador atravessa as regiões com o movimento atual.
- [x] Cada caçada comum possui uma área com população compatível. Os marcadores acompanham o progresso e o renascimento ocorre sem recarregar a cena.
- [x] Animais neutros permanecem tranquilos até um ataque e voltam ao estado inicial após o fim da perseguição.
- [x] Os oito pontos de viagem têm arte adequada, interação funcional e chegadas desobstruídas.
- [x] A missão da mochila começa e termina em Duna Partida. Os saves antigos mantêm conquistas e destinos.
- [x] Entregar relatório de testes, comparação dos percursos e capturas do mapa completo, dos veículos, da oficina e da sequência de “Seiva escura” antes do primeiro abate, durante a caça e após a conclusão.

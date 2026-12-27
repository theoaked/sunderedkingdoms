from lib import *
def P(p,dx,dy): return off(p,dx,dy)
# --- Floresta
q('musgo_seven_years','O broto de sete anos','musgo_ancia',1,1.4,'Proteja o broto da Anciã Raiz e espalhe seu pólen em três clareiras.',
 ['O broto do quintal cresceu um palmo desde ontem. A floresta percebeu. Os famintos também.','Leve o pólen a três clareiras. Depois volte para o quintal, vai ter visita.'],
 'Três clareiras. Eu não vou ver as árvores grandes. Você vai. Quando vir, tire o chapéu.',
 [U('sapling','Espalhar pólen','Leve o pólen às clareiras',[(P('musgo',24,-14),'Clareira úmida'),(P('musgo',28,10),'Clareira queimada',['Debaixo da cinza, a terra está morna. Já tem algo querendo nascer.']),(P('musgo',-22,14),'Clareira das pedras')],hold=1.5,keep=True),
  DEF(P('musgo',14,-12),'Proteja o broto da Anciã',[[('spider',3)],[('wolf',4)]])],requires='sick_roots',items=[('ring_pine',1)])
q('musgo_boots','Botas de quem fica','musgo_mercador',1,0.8,'Recolha musgo-de-sola em volta da aldeia para o Mascate Folhas.',
 ['Vendi botas para três viajantes. Voltaram os três: escorrega! Claro que escorrega, isto é a Aldeia do Musgo.','Há um musgo que gruda em vez de escorregar. Forro as solas e ninguém mais cai na minha porta.'],
 'Gruda mesmo. Gruda demais, perdi um sapato no chão da loja. Leve um par, já com a sola certa.',
 [U('herbs','Raspar','Recolha musgo-de-sola',[(P('musgo',18,4),'Pedra verde'),(P('musgo',-16,-12),'Tronco caído',None,('spider',3)),(P('musgo',6,18),'Raiz coberta')],hold=1.2)],items=[('woodcutter_boots',1)])
q('corvos_silver_fish','O peixe que fala','corvos_pescadora',1,1.0,'Procure à tarde, no vau, o peixe prateado que Nena jura ter ouvido falar.',
 ['Um peixe me disse “bom dia”. Eu não bebo. Bebo pouco. Naquele dia, não.','Ele aparece à tarde nos remansos. Vá ouvir, para eu saber se preciso de descanso ou de testemunha.'],
 '“Boa tarde”? Ele disse BOA TARDE? E sabe as horas! Nunca mais como peixe às quartas.',
 [U('net','Escutar','Escute os remansos, à tarde',[(P('corvos',-14,10),'Remanso das pedras',['Só água.']),(P('corvos',12,14),'Remanso do salgueiro',['Uma bolha sobe e estoura. Parecia uma tosse.']),(P('corvos',18,-8),'Remanso fundo',['Um peixe prateado põe a cabeça para fora. “Boa tarde”, diz. E vai embora.'])],hold=2,period='tarde')],requires='rubra_fangs',items=[('swamp_trident',1)])
q('corvos_crow_post','Correio de corvo','corvos_guarda',1,1.0,'Pendure os três poleiros do correio de corvos do Vigia Odo.',
 ['Vigio sozinho. Se eu dormir, ninguém avisa ninguém. Então treinei corvos! Só faltam poleiros.','São três. Se um corvo lhe entregar um botão, aceite e agradeça. Eles levam a sério.'],
 'Primeira mensagem recebida: “comida”. A segunda também. Vamos trabalhar o vocabulário.',
 [U('banner','Pendurar','Pendure os poleiros',[(P('corvos',20,4),'Árvore torta'),(P('corvos',-18,-6),'Poste velho',['Um corvo larga um botão na sua mão e espera. Você agradece. Ele aprova.']),(P('corvos',4,-20),'Rocha alta',None,('goblin',3))],hold=1.5,keep=True)],items=[('ring_copper',1),('stamina_potion',2)])
q('lenhafria_dry_wood','Lenha que pega fogo','lenhafria_mercador',1,1.0,'Marque as árvores secas para o corte do Lenhador Bruno.',
 ['Todo mundo compra lenha minha uma vez. Depois compra casaco.','Tem árvore boa, sim, seca em pé, a leste. Marque três e eu corto antes da chuva.'],
 'Olhe esse fogo! Nem precisei soprar! Vou mudar o nome da vila.',
 [U('banner','Marcar','Marque as árvores secas',[(P('lenhafria',20,-6),'Carvalho seco'),(P('lenhafria',26,6),'Pinheiro oco',['Alguma coisa dorme lá dentro. Dormia.'],('bat',4)),(P('lenhafria',14,16),'Olmo partido')],hold=1.2,keep=True)],items=[('woodcutter_axe',1),('pine_elixir',1)])
q('lenhafria_lullaby','A canção de Clara','lenhafria_moradora',1,1.1,'Encontre a filha de Clara, perdida na mata, e traga-a de volta.',
 ['Minha menina foi atrás de um vaga-lume e o dia já virou. Ela se chama Bel e canta quando está com medo.','Se ouvir cantoria desafinada na mata, é ela. Por favor.'],
 'Bel! Você está de castigo até casar! ...Venha cá. Mais perto. Mais.',
 [ESC('folk_runner_bastiao','Menina Bel',P('lenhafria',30,-16),P('lenhafria',6,-4),'Traga Bel para casa',[(0.4,'wolf',3)],verb='Cantar junto',start='Bel segura a sua mão. “Você também canta mal”, ela diz, aliviada.')],items=[('health_potion',3),('ring_elm',1)])
# --- Planícies
q('trigal_hat_hen','A galinha de chapéu','trigal_camponesa',2,1.2,'Siga as penas até o acampamento dos goblins e resgate a galinha de chapéu.',
 ['A Generala sumiu. É a galinha de chapéu. Sim, o chapéu era dos goblins. Agora é dela.','Eles a querem de volta para ser rainha, imagino. Siga as penas.'],
 'Generala! De capa, agora? Eles puseram uma CAPA nela? ...Ficou bem.',
 [U('clue','Seguir','Siga as penas da Generala',[(P('trigal',16,-10),'Pena marrom'),(P('trigal',28,-4),'Grãos em fila'),(P('trigal',38,6),'Um trono de gravetos',['Vazio. Mas o assento ainda está quente.'])]),
  U('cage','Abrir','Liberte a Generala',[(P('trigal',46,12),'Gaiola enfeitada',['A Generala sai sem pressa, de capa. Olha os goblins como quem demite.'],('plains_goblin',5))],hold=2)],requires='grain_thieves',items=[('straw_belt',1),('ring_clay',1)])
q('trigal_flour_debt','A dívida do trigo','trigal_mercador',2,1.1,'Leve 150 moedas de Joaquim ao Moleiro Anselmo e traga o recibo.',
 ['Devo farinha ao Anselmo desde a cheia. Ele nunca cobrou. É isso que me tira o sono.','Adiante cento e cinquenta para mim? Devolvo com juros quando você voltar. Joaquim não esquece.'],
 'Um recibo com um coração desenhado. Anselmo, seu velho mole. Aqui está o seu dinheiro, e mais o meu sossego.',
 [D('moinho_mercador','gold',150,'Do Joaquim? Eu tinha perdoado essa dívida no mesmo dia. Mas não contei, porque ele ia ficar ofendido. Leve o recibo.','São cento e cinquenta. Se não tiver, diga que esqueci. Esqueci mesmo.','Pagar a dívida de Joaquim')],items=[('wheat_staff',1)])
q('vau_dark_river','Rio escuro','vau_sereno_barqueiro',2,1.3,'Recolha água em três pontos do rio e leve as amostras ao Boticário Orlan.',
 ['O rio está escuro desde que a estrela caiu. A gente se acostuma, e é isso que me assusta.','Encha três frascos, cada um mais ao norte. O Orlan, de Altarrubra, sabe ler água.'],
 'Cinza da cratera, então. Tão longe... Vou avisar quem bebe rio abaixo. E remar com luvas.',
 [U('satchel','Encher','Recolha amostras do rio',[(P('vau_sereno',10,12),'Água do vau'),(P('vau_sereno',16,-10),'Água da curva',['Um peixe nada em círculos perfeitos. Sem parar.']),(P('vau_sereno',12,-22),'Água da serra',['Morna. Um rio que desce da neve não devia ser morno.'])],hold=1.5),
  T('altarrubra_boticario',['Isto aqui é cinza de estrela. Vem da cratera, do outro lado das montanhas.','Não mata ninguém este ano. Nem no próximo. No outro, eu não sei.'],'Vou contar a ele.','Mostrar a água do rio')],items=[('ring_clay',1),('mana_potion',4)])
q('vau_north_coat','Casaco para o norte','vau_sereno_mercador',2,1.0,'Reúna 4 Peles de Lobo Pardo para os casacos de Lia do Vau.',
 ['Todo dia um herói passa aqui de camisa, a caminho da neve. Todo mês um volta de camisa, só que azul.','Traga peles de lobo pardo. Faço casacos e empurro no próximo teimoso.'],
 'Dão três casacos. O primeiro é seu. Não discuta, já vi sua camisa.',
 [COL('plains_wolf_pelt',4,'Reúna Peles de Lobo Pardo')],items=[('ash_wanderer_coat',1)])
q('moinho_creaking_rope','A corda que range','moinho_moleira',3,1.2,'Passe a noite no moinho e descubra o que faz a corda ranger.',
 ['A corda range toda noite, à mesma hora. O Anselmo diz que é o vento. O Anselmo dorme de vela acesa.','Fique lá quando escurecer. Olhe a corda, olhe embaixo da corda e olhe para cima. Nessa ordem.'],
 'Um saco de farinha pendurado, com um bilhete? “Devolvo com cem anos de atraso.” ...Então ele não era tão ladrão assim.',
 [U('clue','Olhar','Investigue o moinho, à noite',[(P('moinho',12,-10),'A corda',['Range, e não há vento.']),(P('moinho',16,-4),'O chão embaixo',['Farinha fresca, em forma de pegadas. Vão e voltam.']),(P('moinho',10,-16),'A viga do alto',['Um saco pendurado. A corda para de ranger quando você o tira de lá.'])],period='noite',ordered=True,wrong='Primeiro a corda, depois o chão, por fim a viga. Foi o que Dalva pediu.')],items=[('iron_warhammer',1)])
q('moinho_toll_road','O caminho do porto','moinho_guarda',3,1.4,'Derrube as barreiras dos bandidos e capture o chefe do bando.',
 ['Os bandidos cansaram de se esconder. Agora fazem barreira, com cadeira e tudo. Um deles cobra em cadeira de balanço.','Derrube as três barreiras. O da cadeira é o chefe. A cadeira pode ficar para mim?'],
 'Ela balança tão bem... Quero dizer: a estrada está livre, bom trabalho, cidadão.',
 [U('wreck','Derrubar','Derrube as barreiras',[(P('moinho',18,16),'Barreira de barris',None,('bandit',2)),(P('moinho',28,24),'Barreira de carroça',None,('bandit',3)),(P('moinho',36,34),'Barreira nova')],hold=2),
  B('bandit','Zeca Balanço',P('moinho',44,42),2.8,('bandit',2),'Encontre o chefe do bando')],items=[('bronze_gauntlets',1)])
q('moinho_wind','Vento emprestado','moinho_mercador',3,1.0,'Conserte as três velas do moinho antes que o vento mude.',
 ['Três velas rasgaram na mesma noite. Sem elas eu moo no braço, e meu braço já reclamou.','Os remendos estão prontos. Costure antes de o vento virar, senão ele leva você junto.'],
 'Está girando! Ouça! Parece um velho resmungando de felicidade.',
 [U('banner','Remendar','Remende as velas',[(P('moinho',-12,-10),'Vela do norte'),(P('moinho',-16,4),'Vela do oeste'),(P('moinho',-8,14),'Vela do sul')],hold=2.5,limit=200,late='o vento virou e rasgou tudo de novo')],again='Rasgou outra vez. Costurei remendos novos. Agora vai.',items=[('stamina_potion',5),('health_potion',3)])
q('ponte_last_stone','A última pedra','ponte_pedreiro',2,1.7,'Ajude Olga a terminar a ponte e segure o troll que sempre a derruba.',
 ['Terminei a ponte onze vezes. Onze. Sei o nome do troll e do filho do troll.','Faltam três pedras. Se você ficar comigo até ele aparecer, talvez a décima segunda dure.'],
 'De pé. Está de pé, e eu também. Vou ficar olhando mais um pouco. Pode ir, eu tranco.',
 [U('cairn','Assentar','Assente as últimas pedras',[(P('ponte',12,10),'Pedra da base'),(P('ponte',18,4),'Pedra do arco'),(P('ponte',20,12),'Pedra-chave',['Encaixa com um suspiro. Olga também suspira.'])],hold=2.5,keep=True),
  B('troll','Derruba-Doze',P('ponte',30,10),3.6,None,'Detenha o troll antes que ele chegue à ponte')],items=[('war_maul',1),('ring_clay',1)])
q('ponte_smuggled_bell','Coisas do outro lado','ponte_mercador',2,1.1,'Leve a encomenda de Teodoro à Mercadora Amira, na Pedra do Sol.',
 ['Vendo para os dois lados do rio. Metade não atravessa mais, então atravesse você.','São óculos escuros para a Amira. Ela diz que não vende óculos. Vai vender.'],
 'Vendeu todos no mesmo dia? Eu falei! Ninguém escuta o Teodoro até ficar rico.',
 [T('pedra_sol_mercador',['Óculos? Eu não... Espere. Posso olhar a pedra com isto? POSSO OLHAR A PEDRA!','Diga ao Teodoro que quero mais trinta. E que ele tinha razão. Não, só os trinta.'],'Trinta, então.','Entregar os óculos')],items=[('sun_elixir',2)])
q('cruz_unsent_name','O botão de cobre','cruz_viuva',3,1.5,'Procure no Forte dos Bandidos o que restou do marido de Celeste.',
 ['Um corvo me trouxe o botão. Se o botão voltou, talvez o resto também queira voltar.','Ele se chamava Álvaro. Procure por ele no forte. Traga o que couber na mão.'],
 'A aliança, a pena e o caderno. “Celeste, a conta fechou, volto amanhã.” ...Então ele vinha. Ele vinha para casa.',
 [U('satchel','Procurar','Procure sinais de Álvaro no Forte dos Bandidos',[((18,12),'Casaco pendurado',['Falta um botão de cobre.']),((32,24),'Mesa de contas',['Um caderno de impostos. A última página é uma carta.'],('bandit',3)),((44,14),'Parede riscada',['Dias contados em grupos de cinco. Na fresta, uma aliança.'])],hold=2,map='dg_forte')],requires='raven_debt',items=[('raven_feather_mantle',1)])
q('cruz_night_road','A estrada de noite','cruz_guarda',3,1.4,'Acenda as lanternas da estrada do porto, à noite.',
 ['De dia a estrada é segura. De noite, nem tanto. Sempre digo isso, e ninguém pergunta por que não acendo as lanternas.','Porque tenho medo. Pronto. Você vai?'],
 'Fui até a primeira lanterna. A pé. Sozinho. De noite! Amanhã tento a segunda.',
 [U('brazier','Acender','Acenda as lanternas da estrada',[(P('cruz',18,4),'Primeira lanterna'),(P('cruz',32,8),'Segunda lanterna',None,('bandit',3)),(P('cruz',46,10),'Terceira lanterna'),(P('cruz',60,14),'Quarta lanterna',None,('plains_wolf',4))],hold=1.5,period='noite',keep=True)],items=[('bronze_boots',1)])
q('cruz_widows_fund','O cofre das viúvas','cruz_mercador',3,1.2,'Recupere 5 Bolsas Roubadas para o cofre das viúvas.',
 ['Temos um cofre. Cada viúva põe o que pode e tira o que precisa. Mês passado alguém tirou tudo e não precisava.','Os bandoleiros dividiram em bolsas. Traga cinco e fecha a conta.'],
 'Fechou. A Celeste contou duas vezes. Ela contou sorrindo, faz anos que não via isso.',
 [COL('stolen_pouch',5,'Recupere Bolsas Roubadas')],items=[('black_plume_hat',1)])
q('ossos_quiet_dead','Conversa com os mortos','campo_ossos_coveiro',3,1.4,'Deixe uma oferenda em cada vala do Campo dos Ossos e ouça os mortos.',
 ['Os mortos daqui não ficaram satisfeitos com o resultado da batalha. Quarenta anos ouvindo reclamação.','Leve pão, vinho e sal às três valas. E escute. Eles só querem que alguém escute.'],
 'O sal era para o capitão! Ele detestava comida sem sal! Você é o primeiro que acerta.',
 [U('grave','Oferecer','Leve as oferendas às valas',[(P('campo_ossos',-20,-10),'Vala do norte',['Um murmúrio: “perdemos?” Você diz que empataram. O murmúrio para.']),(P('campo_ossos',18,-14),'Vala do leste',['“A minha mãe soube?” Você diz que sim.']),(P('campo_ossos',10,20),'Vala do capitão',['“Sal”, diz a terra, com gosto. “Finalmente.”'])],hold=2.5,ordered=False,keep=True)],items=[('bone_staff',1)])
q('ossos_bone_meal','Adubo de primeira','campo_ossos_mercador',3,1.0,'Reúna 8 Ossos Ressecados para o adubo de Osvaldo.',
 ['Osso do deserto dá um adubo que faz abóbora do tamanho de um bezerro. A Coveira não precisa saber.','Oito. Do deserto, hein? Os daqui têm dono.'],
 'Moídos, ninguém diz que já foram alguém. Leve uma abóbora. Leve duas. Leve, por favor, não cabem mais.',
 [COL('sand_bone',8,'Reúna Ossos Ressecados')],items=[('furn_plant_porto_bruma',1),('health_potion',4)])
q('raul_stubborn_mare','A égua mais velha','estrada_raul',3,1.3,'Encontre três fontes limpas para os cavalos de Raul e leve a tropa em segurança.',
 ['A égua mais velha não bebe água ruim. Se ela não bebe, ninguém bebe. É uma democracia.','Preciso de três fontes. Marque as boas. Ela vai conferir.'],
 'Bebeu nas três. Nunca a vi aprovar três coisas no mesmo dia. Nem comigo.',
 [U('totem','Marcar','Marque as fontes boas',[((420,14),'Fonte do capim'),((448,46),'Fonte da pedra',None,('plains_wolf',4)),((462,28),'Fonte escondida',['Clara, fria e sem nome. Se quiser, o nome é seu.'])],hold=1.5,keep=True)],requires='road_pack',items=[('bronze_greaves',1)])
# --- Deserto
q('poco_sweet_water','Água sem gosto','poco_aguadeira',4,1.3,'Leve um cantil do poço curado às três crianças do deserto.',
 ['A água sarou. Só que tem gente longe que ainda bebe do charco. Deixei três cantis prontos.','Ponha nas pedras de encontro. Eles pegam quando ninguém está olhando. Povo orgulhoso.'],
 'Devolveram os cantis vazios. Dentro de um tinha uma flor. No deserto! Onde acharam uma flor?',
 [U('satchel','Deixar','Deixe os cantis nas pedras de encontro',[(P('poco',24,10),'Pedra do norte'),(P('poco',-22,14),'Pedra do lagarto',None,('jackal',4)),(P('poco',8,28),'Pedra do sul',['Pegadas pequenas em volta. Alguém esperava, atrás da duna.'])],hold=1.5,keep=True)],requires='bitter_water',items=[('nomad_sash',1),('sun_elixir',2)])
q('poco_night_market','Feira da meia-noite','poco_mercador',4,1.2,'Encontre à noite o mercador sem rosto e compre dele o que Hamid perdeu.',
 ['Vendi a coisa errada. Um anel sem valor, da minha mãe. Quem o comprou só negocia à noite, no meio das dunas.','Leve trezentas moedas. Não pergunte o nome dele. Ele também não sabe.'],
 'É este. Tem o dente dela marcado, ela mordia para ver se era ouro. Nunca foi.',
 [V(P('poco',30,30),'Procure o mercador nas dunas, à noite',lines=['Uma tenda sem dono, uma vela sem fumaça.','“Trezentas”, diz a sombra. Você deixa as moedas. No lugar delas, um anel.'],period='noite')],items=[('ring_oasis',1)])
q('oasis_widow_garden','O jardim da viúva','oasis_viuvo',4,1.3,'Replante o jardim do oásis e afaste os chacais.',
 ['Ela plantava tâmaras em círculo. Dizia que linha reta é coisa de exército. Os chacais cavaram tudo.','Me ajuda a replantar? Em círculo. Ela confere.'],
 'Ela disse que o quarto está torto. Eu também achei. Deixe assim, ela gosta de ter do que reclamar.',
 [U('sapling','Plantar','Replante as tamareiras',[(P('oasis',16,-6),'Primeira cova'),(P('oasis',18,8),'Segunda cova'),(P('oasis',4,18),'Terceira cova'),(P('oasis',-14,10),'Quarta cova')],hold=1.5,keep=True),
  DEF(P('oasis',14,12),'Afaste os chacais',[[('jackal',5)],[('jackal',6)]])],items=[('scarab_belt',1)])
q('oasis_price','Preço de oásis','oasis_mercador',4,1.0,'Reúna 5 Peles de Chacal para os toldos de Layla.',
 ['Sabe por que cobro caro? Sombra. Sombra custa. Pele de chacal dá o melhor toldo que existe.','Traga cinco e eu lhe faço um preço de amigo. Uma vez.'],
 'Olhe que sombra. Fresca, funda, dá para guardar segredo nela. Preço de amigo, como prometi: de graça.',
 [COL('jackal_pelt',5,'Reúna Peles de Chacal')],items=[('nomad_shawl',1),('sun_elixir',1)])
q('duna_split','Quem rachou a duna','duna_mercador',4,1.3,'Examine a fenda de Duna Partida e conte a Faruk se foi raio ou deus.',
 ['Raio ou deus? A aldeia está dividida, igual à duna. Já houve soco. Já houve casamento cancelado.','Desça na fenda, olhe as três marcas e me diga. Eu anuncio, você corre.'],
 'Está anunciado! Metade me abraçou, metade me deve um soco. Foi um dia excelente para os negócios.',
 [U('clue','Examinar','Examine a fenda da duna',[(P('duna',16,-14),'Areia vitrificada',['Vidro. Só raio faz isso. Ou um deus com raio.']),(P('duna',22,-4),'Pegada na pedra',['Cinco dedos, do tamanho de uma carroça. Pode ser só um buraco.']),(P('duna',20,10),'Fundo da fenda',['Um eco responde antes de você falar.'])]),
  C('duna_mercador','Raio ou deus?',[('raio','Raio. Tem vidro no chão.','RAIO! Eu sabia! Quer dizer, sou neutro.'),('deus','Deus. O eco respondeu primeiro.','Um deus... Então é melhor eu baixar os preços. Um pouco.'),('eco','Um deus que foi atingido por um raio.','...Isso explica tudo e acaba com a briga. Você é um gênio ou um perigo.')],'Contar o que viu')],
 by={'raio':{'gold':200},'deus':{'gold':200},'eco':{'items':[{'item_id':'dune_bow','count':1}]}})
q('duna_third_goat','A terceira cabra','duna_pastora',4,1.4,'Encontre a cabra Fumaça no pasto distante e traga-a de volta inteira.',
 ['A terceira cabra voltou, comeu a horta e agora só pasta longe. Chama-se Fumaça, porque some.','Leve-a de volta para casa. Ela segue quem finge que sabe o caminho.'],
 'Chegou! E comeu o seu chapéu? A alça da bolsa? Ah, gostou de você. Ela só come o que gosta.',
 [ESC('duna_pastora','Menina com a cabra Fumaça',P('duna',30,18),P('duna',8,6),'Leve Fumaça para casa',[(0.4,'sand_spider',4)],verb='Fingir que sabe o caminho',start='A cabra olha para você. Mastiga. Decide acreditar.')],requires='goat_trail',items=[('chitin_greaves',1)])
q('duna_lining','O forro de Baltar','market_couro_duna',4,1.2,'Reúna 4 Sedas das Areias para o próximo forro de Baltar.',
 ['Forro bom é como mentira boa: ninguém vê e segura tudo. Estou sem seda.','Quatro meadas das aranhas grandes. A pequena desfia.'],
 'Que fio! Costurei um cinto com a sobra. Não estica, não range e não pergunta nada.',
 [COL('sand_spider_silk',4,'Reúna Sedas das Areias')],items=[('craft_desert_belt',1),('sun_elixir',1)])
q('escorpiao_white_skull','Paz com o Crânio Branco','escorpiao_guarda',4,1.7,'Leve um presente ao limite do Crânio Branco e enfrente quem não quer a paz.',
 ['Meu avô lutou contra o Crânio Branco. Meu pai também. Meu filho tem quatro anos e já tem uma lança. Chega.','Deixe este presente na pedra do limite. Se alguém atacar, não é o clã: é quem lucra com a guerra.'],
 'Deixaram um presente de volta. Uma lança de brinquedo. Meu filho não larga. Quebrei a outra.',
 [U('satchel','Deixar o presente','Deixe o presente na pedra do limite',[(P('escorpiao',16,40),'Pedra do limite',['Do outro lado, uma velha observa. Ela acena, uma vez só.'])],hold=2),
  B('nomad_raider','Lucro-de-Guerra',P('escorpiao',26,34),3.0,('nomad_raider',3),'Enfrente quem vive da guerra')],items=[('nomad_axe',1),('sun_elixir',2)])
q('escorpiao_first_hunt','A primeira caçada','escorpiao_cacadora',4,1.5,'Cace o escorpião Mil-Agulhas com o método da Caçadora Dália.',
 ['Força não caça escorpião. Barulho caça. Bata no chão três vezes, em três lugares, e ele vem achando que é comida.','Mil-Agulhas é velho e surdo de um lado. Bata forte.'],
 'Você bateu o pé e esperou? E ESPEROU? Ninguém espera! Minha aprendiza mais nova é você, a partir de hoje.',
 [U('snare','Bater no chão','Atraia Mil-Agulhas',[(P('escorpiao',-22,14),'Areia dura'),(P('escorpiao',-28,26),'Areia oca',['O chão devolve a batida. Alguém respondeu.']),(P('escorpiao',-20,34),'Areia que treme')],hold=1.5),
  B('giant_scorpion','Mil-Agulhas',P('escorpiao',-24,30),3.8,('giant_scorpion',1),'Enfrente Mil-Agulhas')],requires='desert_antidote',items=[('chitin_claws',1)])
q('escorpiao_pots','Não toque nos potes','escorpiao_mercador',4,1.0,'Recupere os três potes de veneno que um turista levou.',
 ['Eu disse “não toque nos potes”. Um turista ouviu “leve três”.','Ele fugiu para o norte e deixou cair pelo caminho. Pegue pela alça. Pela ALÇA.'],
 'Três potes e você ainda tem as duas mãos. Está contratado. Não, volte, é brincadeira. É?',
 [U('crate','Pegar pela alça','Recupere os potes de veneno',[(P('escorpiao',10,-18),'Pote inteiro'),(P('escorpiao',2,-30),'Pote borbulhando',None,('sand_spider',4)),(P('escorpiao',-10,-38),'Pote e uma luva',['A luva está vazia. Melhor não pensar nisso.'])],hold=2)],items=[('stinger_dagger',1)])
q('pedra_sol_dawn','Fazer o sol nascer','pedra_sol_sacerdote',4,1.3,'Toque os três gongos do amanhecer antes do meio-dia.',
 ['Toda manhã tocamos três gongos e o sol nasce. Hoje estou rouco, manco e sem ajudante.','Nascente, alto e poente. De manhã, senão ele se confunde. Não quero testar o que acontece se faltar.'],
 'Nasceu! Viu? Funciona. Todas as vezes, há mil anos. Quem somos nós para parar agora?',
 [U('bell','Tocar','Toque os gongos: nascente, alto e poente',[(P('pedra_sol',20,0),'Gongo do nascente'),(P('pedra_sol',2,-20),'Gongo do alto'),(P('pedra_sol',-20,2),'Gongo do poente',['O último som demora a morrer. A luz parece ouvir.'])],period='manha',ordered=True,wrong='O sol pisca, confuso. Recomece pelo nascente.')],items=[('ring_sun',1)])
q('pedra_sol_blind','A semana cega','pedra_sol_mercador',4,1.0,'Colha babosa-do-sol para os olhos de Amira.',
 ['Olhei para a pedra ao meio-dia. Sim. Eu. Que aviso todo mundo. Não ria, eu ouvi.','Babosa-do-sol cura em um dia. É aquela planta que... bem, a verde.'],
 'Enxergo! Você é mais baixo do que eu imaginava. E mais bonito. Um pouco dos dois.',
 [U('herbs','Colher','Colha babosa-do-sol',[(P('pedra_sol',16,14),'Babosa-do-sol'),(P('pedra_sol',-14,16),'Babosa-do-sol',None,('jackal',3)),(P('pedra_sol',24,-12),'Babosa-do-sol')],hold=1.2)],items=[('sun_elixir',3)])
q('zafir_tent','Tenda para cem','lua_zafir',4,1.4,'Finque as estacas da grande tenda e defenda a inauguração.',
 ['Costurei uma tenda para cem pessoas. Somos onze. Mas quem tem tenda recebe visita.','Finque as quatro estacas. E fique para a festa, os saqueadores sempre vêm às festas.'],
 'Vieram trinta! E os saqueadores, mas esses não contam. Ano que vem costuro para duzentos.',
 [U('banner','Fincar','Finque as estacas da tenda',[((246,150),'Estaca do oeste'),((252,164),'Estaca do sul'),((270,166),'Estaca do leste'),((262,146),'Estaca do norte')],hold=1.5,keep=True),
  DEF((250,158),'Defenda a festa',[[('nomad_raider',4)],[('desert_orc',3),('nomad_raider',2)]])],requires='stolen_silk',items=[('scarab_silk_gloves',1)])
q('salim_shadow','A sombra de Salim','tumba_salim',4,1.6,'Traga de volta a sombra que Salim esqueceu na Tumba do Rei Sem Nome.',
 ['Você tem duas sombras? Não? Então repare que eu não tenho nenhuma. Ficou lá dentro.','Leve esta vela. Acenda nas três paredes onde ela costuma se encostar. Fale com calma. Ela é tímida.'],
 'Olha ela ali! Esticada no chão, fingindo que nunca saiu. Ficou mais comprida. Andou se alimentando.',
 [U('brazier','Acender a vela','Procure a sombra na tumba',[((14,14),'Parede da entrada',['Uma sombra a mais. Quando você olha, ela some.']),((28,26),'Parede do salão',['Ela imita você, com meio segundo de atraso.'],('mummy',3)),((44,12),'Parede do fundo',['“Está escuro lá fora?”, pergunta a parede. Você diz que está de dia. Algo se prende ao seu calcanhar.'])],hold=2,map='dg_tumba',ordered=False)],items=[('mirage_staff',1)])
# --- Neve
q('pinhal_axe','Machado bonito','pinhal_lenhador',5,1.2,'Derrube três pinheiros-de-ferro para Gunnar.',
 ['O vento parou, os ossos calaram, e agora ouço que meu machado está cego. Era o barulho que disfarçava.','Pinheiro-de-ferro afia machado enquanto a gente corta. Marque três com o entalhe e eu termino.'],
 'Corta até o silêncio. Tome este, é irmão do meu. Bonito também, mas não conte a ele que é menos.',
 [U('sapling','Entalhar','Entalhe os pinheiros-de-ferro',[(P('pinhal',18,-8),'Pinheiro torto'),(P('pinhal',24,8),'Pinheiro gêmeo',None,('snow_wolf',4)),(P('pinhal',6,20),'Pinheiro velho',['Um coração entalhado: “G + H”. Você entalha do outro lado.'])],hold=2.5)],requires='silent_crypt',items=[('north_greataxe',1)])
q('pinhal_only_me','Só pinheiro, neve e eu','pinhal_mercador',5,1.1,'Deixe os convites de Helga pelas trilhas do norte.',
 ['Pinhal Branco: só pinheiro, neve e eu. E o Gunnar. O Gunnar não conta, o Gunnar não fala.','Vou dar um chá. Pregue estes convites nas trilhas. Alguém há de passar.'],
 'Veio um urso. Tomou chá. Comportou-se melhor que muita gente. E o Gunnar falou! Disse “passe o açúcar”.',
 [U('banner','Pregar','Pregue os convites',[(P('pinhal',26,-14),'Placa da trilha'),(P('pinhal',34,6),'Tronco partido',None,('ice_slime',4)),(P('pinhal',14,26),'Pedra redonda')],hold=1.5,keep=True)],items=[('furn_table_fortefrio',1),('rime_elixir',2)])
q('nevasca_dog','O cachorro da aldeia','nevasca_moradora',5,1.2,'Siga as pegadas do cachorro da aldeia na nevasca.',
 ['O cachorro sumiu com a coberta. A última! Não ligo para a coberta. Ligo, mas ligo mais para o cachorro.','As pegadas vão para o norte e tem coisa com dente por lá.'],
 'Você achou filhotes? SEIS? Dentro da coberta? ...Muito bem. Fique com esta pele. A coberta já tem dono. Donos.',
 [U('clue','Seguir','Siga as pegadas do cachorro',[(P('nevasca',12,-14),'Pegadas leves'),(P('nevasca',22,-22),'Fio de lã',None,('snow_wolf',4)),(P('nevasca',30,-14),'Toca na neve',['Um rabo abana. Depois outro. Depois mais cinco.'])])],requires='winter_pelts',items=[('yeti_mantle',1)])
q('nevasca_first_coat','Digo, armadura','nevasca_mercador',5,1.0,'Reúna 3 Pelos de Yeti para o agasalho de Erik.',
 ['Vendo agasalho. Digo, armadura. Digo, o agasalho É a armadura, se for de yeti.','Traga três pelos e eu paro de confundir os fregueses.'],
 'Quentinho e duro! Finalmente posso dizer as duas palavras sem mentir.',
 [COL('yeti_fur',3,'Reúna Pelos de Yeti')],items=[('yeti_fur_hood',1)])
q('lareira_ember','Brasa que não morre','lareira_velha',5,1.4,'Leve uma brasa da Lareira Velha até três casas de Valgelo.',
 ['Esta brasa veio de Valgelo, na noite da queda. Eu a trouxe numa panela, com oito anos.','Está na hora de ela visitar a rua dela. Três casas. A minha é a última.'],
 'A porta azul? Ainda está azul? Então fecharam direito. Minha mãe sempre mandava fechar.',
 [U('campfire','Acender','Leve a brasa às casas de Valgelo',[((378,-232),'Casa do padeiro'),((398,-238),'Casa da parteira',None,('frost_skeleton',4)),((390,-226),'Casa da porta azul',['Uma cadeira pequena perto da lareira. O fogo pega na primeira tentativa.'])],hold=2.5,keep=True)],requires='ruin_lanterns',items=[('ring_ice',1)])
q('lareira_not_friendly','Nada amigável','lareira_guarda',5,1.4,'Defenda Lareira Velha contra o que sai das ruínas à noite.',
 ['Nada que sai de lá é amigável. Digo isso a todo mundo. Hoje queria estar errado, tem muita coisa saindo.','Fique comigo no lado leste até passar. Não peço por mim. Está bem, peço.'],
 'Passou. Sabe que o último acenou antes de cair? Vou fingir que não vi.',
 [DEF(P('lareira',18,-6),'Segure o lado leste da aldeia',[[('frost_skeleton',4)],[('frost_wraith',3)],[('frost_wraith',2),('frost_skeleton',4)]],period='noite')],items=[('glacial_shield',1)])
q('lareira_stock','Depois daqui, só ruína','lareira_mercador',5,1.0,'Consiga lenha e gel para o estoque de inverno de Astrid.',
 ['Sou a última loja antes do fim do mundo. A responsabilidade é grande e o estoque é pequeno.','Quatro porções de gel congelado: conserva carne, remédio e, uma vez, o meu primo.'],
 'Estoque cheio! Se o mundo acabar, acaba de barriga cheia. O primo está ótimo, obrigada.',
 [COL('ice_gel',4,'Reúna Gel Congelado')],items=[('glacial_gauntlets',1)])
q('siv_highest','O ponto mais alto','pico_siv',5,1.5,'Suba com a equipe de Siv e deixe três bandeiras nos picos.',
 ['Desci todos vivos. Agora quero subir com um motivo melhor do que resgate.','Três picos, três bandeiras. Do último dá para ver a cratera. Leve um lenço, por causa do vento. É por causa do vento.'],
 'Eu chorei também na primeira vez. É o vento. É sempre o vento.',
 [U('banner','Fincar','Finque as bandeiras nos picos',[((246,-280),'Pico da agulha'),((272,-286),'Pico dos irmãos',None,('yeti',2)),((290,-276),'Pico da vista',['Longe, a cratera respira uma luz vermelha. Tudo entre você e ela parece pequeno.'])],hold=2,keep=True)],requires='fallen_ropes',items=[('winter_longbow',1)])
# --- Estrada: outros
q('oslo_brothers','Três batidas','mina_oslo',1,1.8,'Entre na Mina dos Anões Perdidos e liberte os mineiros das três galerias.',
 ['Meu irmão saiu, mas ficaram três galerias fechadas. Eles batem, eu bato de volta. Não sei dizer “aguentem” em batidas.','Abra as escoras. Eles acham a saída pelo som.'],
 'Todos fora! Contei vinte e dois capacetes e vinte e três homens. Um deles trouxe um anão. Um anão VIVO!',
 [U('cage','Abrir','Liberte os mineiros da mina',[((16,24),'Galeria do carvão'),((28,10),'Galeria inundada',['“Três batidas! É o Oslo?” Você bate de volta.'],('goblin',4)),((42,22),'Galeria funda',['Alguém muito baixo sai por último e pergunta em que ano estamos.'])],hold=2.5,map='dg_mina')],requires='miners_knock',items=[('mossiron_greaves',1)])
q('bia_quiver','Aljava vazia','trilha_bia',1,1.3,'Recupere as flechas de Bia e explore o acampamento Presa-Rubra.',
 ['Tenho duas flechas e uma péssima ideia. Minhas outras flechas ficaram fincadas em árvores, em volta do acampamento.','Recolha as quatro. E repare quantos guerreiros sobraram.'],
 'Quatro flechas e um número. Com isso já dá para dormir. Um olho de cada vez.',
 [U('satchel','Puxar','Recolha as flechas de Bia',[((-34,-118),'Flecha na bétula'),((-38,-98),'Flecha no totem',None,('tribal_warrior',1)),((-28,-108),'Flecha no chão'),((-44,-94),'Flecha na pedra',['Partiu a pedra ao meio. Bia não mencionou isso.'])],hold=1.2)],requires='lost_patrol',items=[('antler_bow',1),('hunter_hat',1)])
q('mila_leaves','Verdes por cima','toca_mila',1,1.3,'Colha folhas doentes para a Botânica Mila e leve o estudo à Anciã Raiz.',
 ['Verde por cima, preta por baixo. É bonita, se a gente esquecer que está morrendo.','Quatro folhas de lugares diferentes, e o meu caderno para a Anciã. Ela não lê, mas gosta dos desenhos.'],
 'Ela riscou minha teoria inteira e escreveu “quase”. QUASE! É o melhor dia da minha vida.',
 [U('herbs','Colher','Colha folhas doentes',[((-118,-54),'Folha de samambaia'),((-140,-58),'Folha de carvalho'),((-122,-34),'Folha de hera',None,('spider',3)),((-112,-42),'Folha dourada',['Esta está sarando.'])],hold=1),
  T('musgo_ancia',['Desenha bem, a menina. Aqui errou, a doença não sobe, ela desce. Mas errou por pouco.','Devolva o caderno. Escrevi uma palavra só, que é para ela não se acostumar.'],'Ela vai gostar.','Mostrar o caderno de Mila')],items=[('moss_wand',1),('mana_potion',2)])
q('cora_message','O recado de Cora','farol_cora',3,1.2,'Leve o recado da Náufraga Cora ao Faroleiro Rui e volte com a resposta.',
 ['Fiquei com raiva daquela luz por um ano. Agora ela voltou e aponta para o lugar certo.','Diga ao Rui que não foi culpa dele. Preciso que alguém diga em voz alta.'],
 'Ele acendeu duas vezes seguidas. Eu vi! Significa “obrigado”, na língua dos faróis. Ou “pedra”. Vou ficar com obrigado.',
 [T('porto_rui',['Ela está viva? A moça do segundo barco está viva?','...Diga que hoje, quando escurecer, eu pisco o farol duas vezes. Só para ela.'],'Ela vai olhar.','Um recado de Cora')],items=[('ring_sail',1),('tide_elixir',2)])
q('mara_lantern','Jantar às sete','enseada_barqueira',4,1.1,'Ajude Mara a preparar o jantar para o Barqueiro Tobias.',
 ['Vinte anos esperando, e agora faltam três horas e eu não tenho lanterna, nem flor, nem vergonha.','Acenda as lanternas da enseada para ele achar o cais. O homem conhece o mar inteiro e se perde na areia.'],
 'Ele chegou às seis e ficou escondido no barco até as sete. Eu vi. Não contei. Que jantar!',
 [U('brazier','Acender','Acenda as lanternas da enseada',[((NPCELL['enseada_barqueira'][0]-14,NPCELL['enseada_barqueira'][1]-6),'Lanterna da duna'),((NPCELL['enseada_barqueira'][0]-10,NPCELL['enseada_barqueira'][1]+10),'Lanterna da trilha')],hold=1.5,keep=True)],requires='ferry_song',items=[('ring_ink',1)])
q('sven_ice_eater','O gelo que come barco','cabo_barqueiro',5,1.4,'Quebre o gelo em volta do Cabo Gelado para o Barqueiro Sven.',
 ['O gelo daqui come barco. Não é modo de dizer: já vi mastigar.','Quebre as três placas grandes. Se ouvir um arroto, corra.'],
 'Água aberta! Olhe, dá até para ver o fundo. O fundo é feio. Mas dá para ver.',
 [U('ore','Quebrar','Quebre as placas de gelo',[((NPCELL['cabo_barqueiro'][0]-12,NPCELL['cabo_barqueiro'][1]-8),'Placa rangente'),((NPCELL['cabo_barqueiro'][0]-16,NPCELL['cabo_barqueiro'][1]+4),'Placa escura',None,('frost_skeleton',4)),((NPCELL['cabo_barqueiro'][0]-8,NPCELL['cabo_barqueiro'][1]+12),'Placa que mastiga',['Tem um remo mordido lá dentro.'])],hold=2.5)],items=[('eternal_ice_wand',1),('rime_elixir',2)])
q('otto_boots','Botas sem cheiro','cinzas_otto',6,1.0,'Queime as trilhas de cheiro que os cães infernais seguem.',
 ['Os cães voltaram. Seguem o cheiro do couro. Tentei andar descalço. Uma vez.','Queime sálvia nos três pontos da passagem. Eles odeiam. Eu também, mas eu aguento.'],
 'Nem um latido a noite toda. Dormi sentado, de botas. Que luxo.',
 [U('campfire','Queimar sálvia','Queime sálvia na passagem',[((496,-196),'Entrada da passagem'),((508,-204),'Curva da passagem',None,('hellhound',2)),((518,-198),'Saída da passagem')],hold=2)],requires='ash_hounds',items=[('ash_horned_helm',1)])
q('runa_coffee','Café para a borda','borda_runa',6,1.1,'Traga 3 Núcleos de Magma para a cafeteira e a forja de Runa.',
 ['A forja está ótima. O café, péssimo. A água ferve, mas de má vontade.','Três núcleos. Um para o café, um para a forja e um para quando o Otto quebrar o primeiro.'],
 'Preto, forte, com um leve gosto de vulcão. Beba. Se enxergar sons, é porque está bom.',
 [COL('magma_core',3,'Reúna Núcleos de Magma')],requires='living_coals',items=[('obsidian_gauntlets',1)])
# --- Consequências das decisões
q('after_cut','Os troncos marcados','lenhafria_mercador',1,1.2,'Derrube, com a bênção da Anciã, as três árvores podres que ela marcou.',
 ['O rei liberou o corte dos doentes. A Anciã marcou três com barro. Nunca vi alguém marcar árvore chorando.','Vá junto, porque árvore podre às vezes não quer ser cortada.'],
 'Fez clareira e entrou sol. No toco do meio já tem três brotos. A velha tinha razão, os dois tinham.',
 [U('snare','Cortar','Corte as árvores marcadas com barro',[(P('lenhafria',-18,-14),'Primeiro tronco'),(P('lenhafria',-26,-4),'Segundo tronco',None,('blighted_treant',1)),(P('lenhafria',-20,12),'Terceiro tronco')],hold=2.5)],requires='court_bastiao_4',requires_choice={'quest':'court_bastiao_4','option':'cortar'},items=[('lumber_greataxe',1)])
q('after_spare','Carvão para Lenhafria','musgo_ancia',1,1.2,'Leve o carvão da mina a Lenhafria, como o rei prometeu.',
 ['O rei poupou a mata por um ano. Agora alguém precisa impedir que Lenhafria congele por causa disso. Seria feio.','O carvão está na boca da mina de Oslo. Leve à Clara. Diga que fui eu que mandei. Ela vai estranhar.'],
 'Ela mandou um bolo? A Clara? Para mim? ...Está meio cru. Comi inteiro.',
 [U('crate','Carregar','Busque o carvão perto da mina',[((98,56),'Saco de carvão'),((104,64),'Saco de carvão',None,('goblin',3))],hold=1.5),
  T('lenhafria_moradora',['Da Anciã? Aquela que me chamou de assassina de árvore na feira?','Espere aqui. Tenho um bolo no forno.'],'Ela vai gostar.','Entregar o carvão')],requires='court_bastiao_4',requires_choice={'quest':'court_bastiao_4','option':'poupar'},items=[('druid_mantle',1)])
q('after_water','A resposta do clã','escorpiao_guarda',4,1.4,'Encontre-se com a anciã do Crânio Branco na pedra do limite.',
 ['Solmorto mandou água ao Crânio Branco. Ontem deixaram um recado na nossa cerca: querem falar com quem teve a ideia.','É você. Vá sem escudo na mão. Mas leve o escudo.'],
 'Trouxeram um tambor e tocaram até de manhã. Meu avô ia odiar. Eu dancei.',
 [V(P('escorpiao',22,46),'Vá à pedra do limite',lines=['A velha que acenou está sentada, com um odre vazio no colo.','“Quem dá água”, ela diz, “bebe na minha tenda.” E lhe entrega um colar de contas.']),
  T('market_guilda_solmorto',['Contas do Crânio Branco? Penduradas no nosso salão? Meu pai teria um ataque.','Pendure ali. Mais alto. Onde todo mundo veja.'],'Ficou bom.','As contas do Crânio Branco')],requires='market_guilda_solmorto_6',requires_choice={'quest':'market_guilda_solmorto_6','option':'agua'},items=[('scarab_belt',1)])
q('after_wall','O preço do muro','solmorto_guarda_s',4,1.4,'Reforce o muro do sul e responda ao último ataque do clã.',
 ['O muro está de pé e o clã está do lado de fora, com mais sede do que antes. Foi a escolha.','Reforce os três pontos. Eles vêm hoje.'],
 'Seguramos. Encontrei um odre pequeno na areia, desses de criança. Não vou comentar com ninguém. Só com você.',
 [U('cairn','Reforçar','Reforce o muro do sul',[((152,250),'Muro oeste'),((166,256),'Muro central'),((178,250),'Muro leste')],hold=2,keep=True),
  DEF((166,254),'Responda ao ataque',[[('nomad_raider',4)],[('desert_orc',4)]])],requires='market_guilda_solmorto_6',requires_choice={'quest':'market_guilda_solmorto_6','option':'muro'},items=[('sandstone_wall',1)])
q('after_return','A primeira casa','lareira_velha',5,1.6,'Ajude a reabrir a primeira casa de Valgelo.',
 ['A rainha disse que posso escolher a primeira casa. Escolhi a da porta azul. Tenho oitenta e poucos anos e estou mudando de casa.','Bata os pregos e espante o que estiver morando lá de graça.'],
 'Dormi lá. O teto range igualzinho. Igualzinho! Venha tomar chá, agora eu tenho endereço.',
 [U('wreck','Pregar','Conserte a casa da porta azul',[((388,-228),'A porta'),((394,-224),'O telhado'),((384,-222),'A cerca')],hold=2.5,keep=True),
  DEF((390,-222),'Defenda a primeira casa',[[('frost_skeleton',4)],[('frost_wraith',3)]])],requires='court_fortefrio_4',requires_choice={'quest':'court_fortefrio_4','option':'voltar'},items=[('ring_ice',1)])
q('after_memorial','Todos os nomes','lareira_velha',5,1.6,'Grave os nomes de Valgelo nas três pedras do memorial.',
 ['Ditei os nomes por quatro dias. Lembrei de todos. Do último só lembrei o apelido: Pipoquinha.','Grave nas três pedras. Comece pelas crianças, elas odiavam esperar.'],
 'Leu em voz alta? Todos? Obrigada. Agora posso começar a esquecer. Já estava na hora.',
 [U('grave','Gravar','Grave os nomes: crianças, mestres e guardas',[((386,-224),'Pedra das crianças',['O último nome é “Pipoquinha”.']),((394,-222),'Pedra dos mestres'),((402,-226),'Pedra dos guardas',['Sobrou espaço no fim. Você entalha: “e Torvald”.'])],hold=3,ordered=True,wrong='As crianças primeiro. Foi o que Ingrid pediu.',keep=True)],requires='court_fortefrio_4',requires_choice={'quest':'court_fortefrio_4','option':'memorial'},items=[('ring_ice',1)])
save('vilas')

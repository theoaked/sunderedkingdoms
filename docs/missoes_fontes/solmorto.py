from lib import *
A='court_solmorto'; G='market_guilda_solmorto'
q(A+'_3','O caminho da água',A,4,2.0,'Abra as três comportas do canal antigo, da nascente até a cidade.',
 ['A chave girou e a água correu um dia. Depois parou. As comportas do deserto continuam fechadas.','Abra a da nascente, depois a do meio, por fim a da cidade. Na ordem errada, a água volta e leva o canal junto.'],
 'Uma criança me perguntou que barulho era aquele. Tem seis anos e nunca tinha ouvido um rio.',
 [U('totem','Girar','Abra as comportas: nascente, meio, cidade',[((122,238),'Comporta da nascente',['O bronze geme. Por baixo da areia, um gorgolejo.']),((140,222),'Comporta do meio'),((150,232),'Comporta da cidade',['A água passa sob seus pés, gelada, com pressa.'],('sand_spider',4))],hold=2,ordered=True,wrong='A água recua com um estrondo. Recomece pela nascente.')],requires=A+'_2',items=[('sun_elixir',3)])
q(A+'_4','Três copos, um rei',A,4,2.0,'Leve a proposta do Rei Nadir ao Oásis da Viúva e a Duna Partida e aconselhe-o sobre a partilha da água.',
 ['Agora que há água, há inimigos. O oásis diz que a nascente é dele. Duna Partida diz que o canal passa por cima dos seus mortos.','Ouça os dois. Depois diga-me como reparto três copos quando só tenho dois.'],
 'Que assim seja. Meu avô repartia com a espada. Vamos ver se com a balança dura mais.',
 [T('oasis_viuvo',['A nascente era da minha mulher. Ela dizia: água que não corre apodrece.','Diga ao rei que pode levar. Mas que venha ele mesmo beber aqui, uma vez por ano, e lavar a própria caneca.'],'Ele vai lavar.','A proposta do rei'),
  T('duna_pastora',['Meu avô está enterrado sob aquele canal. Não quero ouro. Quero que a água passe devagar por ali.','E um bebedouro para as cabras. O avô gostava das cabras.'],'Um bebedouro. Certo.','A proposta do rei'),
  C(A,'Como reparto a água?',[('igual','Partes iguais para os três.','Iguais. A cidade é dez vezes maior e vai reclamar dez vezes mais. Que reclame com sede de justiça.'),
   ('sede','Mais para quem tem mais gente.','A cidade bebe primeiro, então. Eu mesmo explicarei ao Karim. Lavando a caneca.')],'Dar seu conselho')],
 requires=A+'_3',by={'igual':{'items':[{'item_id':'solar_pauldrons','count':1}]},'sede':{'items':[{'item_id':'dune_hourglass','count':1}]}})
q(A+'_5','Quem bebe sombra',A,4,2.8,'Examine os poços envenenados e cace a criatura que os visita à noite.',
 ['Três poços amanheceram negros. Os guardas viram uma sombra beber neles, e os guardas não bebem.','Olhe os poços de perto. Depois espere a noite.'],
 'Um escriba do Rei Sem Nome, ainda cumprindo ordens. Já tive ministros menos dedicados.',
 [U('clue','Examinar','Examine os poços escuros',[((182,186),'Poço do norte',['Tinta. É tinta de escrever, não veneno.']),((190,214),'Poço do leste',['Na borda, uma palavra repetida mil vezes: “sede, sede, sede”.']),((172,232),'Poço do sul',['Uma tira de bandagem molhada de tinta. Aponta para o sudeste.'])],hold=1.5),
  B('mummy','O Escriba Sedento',(196,238),3.4,('mummy',3),'Espere o escriba perto do último poço',period='noite')],requires=A+'_4',items=[('pharaoh_hammer',1)])
q(A+'_6','O nome do rei',A,4,4.2,'Reúna as letras do nome perdido na tumba e decida o que fazer com ele.',
 ['O rei da tumba não morreu do corpo, morreu do nome. Um inimigo mandou apagá-lo de cada pedra. É por isso que ele volta: ninguém sabe a quem chorar.','Há três letras que escaparam. Traga-as ao Leitor Amin.'],
 ['O sol nasceu diferente hoje. Mais perto, talvez.','Eu sou Nadir, filho de Samir, e meu nome está em todas as paredes. Acrescentei o seu embaixo. Pedra dura muito, amigo.'],
 [U('rune','Decalcar','Decalque as letras escondidas na tumba',[((16,28),'Letra atrás do vaso',['Um traço e dois pontos.']),((30,12),'Letra no teto',['Um círculo aberto.']),((44,20),'Letra sob o pé da estátua',['Três ondas, como água.'])],hold=2,map='dg_tumba'),
  C('solmorto_amin',['Um traço, um círculo, três ondas... Eu consigo ler. É um nome bonito. Dá para dizê-lo sem medo.','Escrevo na pedra, para que o chorem? Ou guardo comigo, para que descanse em silêncio?'],
   [('escrever','Escreva. Todo mundo merece um nome.','Então a pedra vai dizer: “Aqui dorme Azil, que teve sede”. Pronto. Ouviu? O vento parou.'),
    ('guardar','Guarde. Ele já foi chamado demais.','Fica entre mim, você e a areia. Ele que durma sem que ninguém bata à porta.')],'Mostrar as letras do nome')],
 requires=A+'_5',items=[('health_potion',6)],by={'escrever':{'items':[{'item_id':'sultan_turban','count':1}]},'guardar':{'items':[{'item_id':'mirage_staff','count':1}]}})
q(G+'_3','Doze jarros',G,4,1.6,'Encha os jarros de quatro poços do deserto antes que o sol os seque.',
 ['Cada guardião enche doze jarros no primeiro mês. Você já matou demais e carregou de menos.','São quatro poços. Se um jarro quebrar, a gente ri e você volta.'],
 'Doze cheios. Nenhum trincado. Metade dos meus homens não conseguiu isso na primeira vez. Eu incluído.',
 [U('satchel','Encher','Encha os jarros nos poços',[((180,176),'Poço das palmeiras'),((140,184),'Poço raso',None,('jackal',4)),((128,206),'Poço coberto'),((160,246),'Poço salgado')],hold=2,limit=420,late='o sol secou os jarros')],requires=G+'_2',again='Secou? O sol não perdoa conversa. Pegue outros jarros.',items=[('sun_elixir',2)])
q(G+'_4','Caravana sem rastro',G,4,2.0,'Siga os rastros de uma caravana sumida a leste e traga de volta o sobrevivente.',
 ['Uma caravana de sete camelos saiu de Duna Partida e não chegou. Sete camelos não somem. São camelos, dão trabalho até para sumir.','Siga o que sobrou. Se houver alguém vivo, traga.'],
 'O rapaz não fala desde ontem, mas pediu água duas vezes. É assim que começa. Obrigado.',
 [U('clue','Seguir','Siga os rastros a leste de Solmorto',[((232,214),'Sino de camelo',['Meio enterrado. Ainda toca.']),((240,204),'Areia preta',['Uma fogueira apagada às pressas. A panela ainda está cheia.']),((236,192),'Pegadas de uma pessoa só',['Curtas e tortas. Quem andou aqui estava ferido.'])]),
  ESC('solmorto_cameleiro','Cameleiro Jafar',(228,186),(180,196),'Traga Jafar até Solmorto',[(0.25,'jackal',4),(0.6,'nomad_raider',3)],verb='Dar água',start='Jafar bebe, engasga e aponta para trás de você.')],requires=G+'_3',items=[('dune_runner_boots',1)])
q(G+'_5','Mãe das Dunas',G,4,2.5,'Cace a aranha gigante que faz a areia afundar ao oeste.',
 ['A areia a oeste anda engolindo gente. Não é areia movediça. Movediça não deixa teia.','A gente a chama de Mãe das Dunas. Ela chama a gente de almoço.'],
 'A teia está dando a volta no salão, e ainda sobra para uma rede. Durma nela, se tiver coragem.',
 [B('sand_spider','Mãe das Dunas',(118,190),4.6,('sand_spider',5),'Encontre a Mãe das Dunas a oeste')],requires=G+'_4',items=[('chitin_cuirass',1)])
q(G+'_6','A sede do Crânio Branco',G,4,3.6,'Defenda a cisterna do sul e leve água ao inimigo, se achar que deve.',
 ['O Clã do Crânio Branco vem buscar a cisterna do sul. Toda ela. Vão chegar de noite, quando a pedra esfria.','Segure o ataque. E depois quero lhe pedir outra coisa, mais difícil.'],
 ['Meu pai dizia: um guardião não guarda a água. Guarda quem bebe.','A cadeira da ponta estava vazia desde que ele se foi. Sente.'],
 [DEF((164,252),'Defenda a cisterna do sul',[[('desert_orc',3)],[('nomad_raider',4)],[('desert_orc',3),('nomad_raider',3)]],radius=10,period='noite'),
  C(G,['Seguraram. Agora a coisa difícil. Entre os que fugiram havia crianças carregando odres vazios.','Mandaria água para eles? Eu não sei. Por isso estou perguntando.'],
   [('agua','Mande água. Criança não tem clã.','Vou eu mesmo, então, com dois camelos e nenhuma lança. Se eu não voltar, a culpa é sua. Se voltar, também.'),
    ('muro','Reforce o muro primeiro.','Muro. Sim. É mais seguro. Vou dormir pior, mas mais seguro.')],'A coisa mais difícil')],
 requires=G+'_5',by={'agua':{'items':[{'item_id':'scarab_buckler','count':1}]},'muro':{'items':[{'item_id':'sandstone_wall','count':1}]}})
q('noon_forge','A forja do meio-dia','solmorto_ferreiro',4,1.2,'Arranque vidro-do-raio de três crateras no deserto.',
 ['Quando o raio cai na areia, nasce vidro. Moído no aço, a lâmina canta.','Caíram três na última tempestade. Vá de manhã ou à tarde, à noite não se acha nem o próprio pé.'],
 'Ouça: encosto o dedo e ela canta um fá. Ou um fá sustenido, não entendo de música, entendo de faca.',
 [U('crystal','Arrancar','Arranque vidro-do-raio',[((206,176),'Cratera rasa'),((214,160),'Cratera funda',None,('giant_scorpion',2)),((186,166),'Cratera rachada')],hold=2.5)],items=[('caliph_scimitar',1)])
q('mummy_tears','Lágrima de múmia','solmorto_alquimista',4,1.3,'Leve 4 Bandagens de Múmia à Alquimista Zafira para o soro.',
 ['Todo mundo ri quando peço lágrima de múmia. Pois elas choram, sim: fica na bandagem.','Traga quatro. Torço, coo e vira remédio para os olhos. Irônico, não acha?'],
 'Cristalina. Alguém deve ter morrido com muita saudade. Os cegos da rua do poço vão agradecer sem saber a quem.',
 [D('solmorto_alquimista','mummy_wrappings',4,'Úmidas ainda! Estas choraram ontem.','Quatro bandagens. Não lave, pelo amor do sol, não lave.','Entregar as bandagens')],items=[('altar_elixir',2),('sun_elixir',2)])
q('scorpion_free_beds','Camas sem escorpião','solmorto_estalajadeira',4,1.3,'Tape as tocas de escorpião em volta da cidade para a Estalajadeira Nadi.',
 ['Prometo camas sem escorpião. Quase sempre. Ontem um hóspede bateu na bota e a bota bateu de volta.','Eles vêm de três tocas. Tape com pedra. Não com o pé.'],
 'Duas noites sem grito! Os hóspedes acham que fechei. Vou pôr uma placa: “aberto, só está calmo”.',
 [U('cairn','Tapar','Tape as tocas de escorpião',[((182,206),'Toca do leste'),((136,190),'Toca do oeste',None,('giant_scorpion',2)),((148,240),'Toca do sul')],hold=2,keep=True)],items=[('chitin_boots',1)])
q('camel_named_king','Um camelo chamado Rei','solmorto_cameleiro',4,1.2,'Siga as pegadas do camelo fugido de Rashid e mostre a ele o caminho de casa.',
 ['Meu melhor camelo se chama Rei. Pus o nome antes de saber que o rei ia saber. Fugiu ontem.','Ele só volta para casa se achar que a ideia foi dele. Chacoalhe este sino onde vir pegadas e finja que não liga.'],
 'Chegou sozinho, de nariz em pé, como se tivesse ido resolver negócios. Obrigado por não ter olhado para ele.',
 [U('bell','Chacoalhar','Toque o sino junto às pegadas do camelo',[((196,196),'Pegadas largas'),((212,190),'Cacto mastigado',['Até os espinhos. Esse camelo é um homem duro.']),((222,176),'Camelo ao longe',['Uma silhueta para, olha para o outro lado e começa a voltar “por acaso”.'])],ordered=True,wrong='O camelo se ofendeu e mudou de rumo. Recomece pelas pegadas largas.')],items=[('sandwalker_sandals',1)])
q('second_verse','A linha que falta','solmorto_amin',4,1.5,'Copie as inscrições das três estelas do deserto para o Leitor Amin.',
 ['A história do rei tem um pedaço em cada estela. Quem as espalhou não queria que alguém lesse tudo numa tarde.','Copie as três. Não corrija os erros. Os erros são a melhor parte.'],
 '“...e o rei deu a última água ao inimigo.” Então ele não era cruel. Era só alguém com sede. Preciso me sentar.',
 [U('rune','Copiar','Copie as três estelas',[((140,172),'Estela do norte',['“O rei abriu a cisterna no ano sem chuva...”']),((112,214),'Estela do oeste',['“...bebeu o povo, beberam as cabras, beberam os escribas...”'],('sand_skeleton',4)),((186,248),'Estela do sul',['“...e quando nada restava, o rei...” O resto está em outra letra, tremida.'])],hold=2)],requires='nameless_procession',items=[('scarab_relic',1)])
q('cistern_cloth','Pano para o rei','solmorto_nara',4,1.2,'Leve a trama dupla de Nara ao Alfaiate Zafir e volte com as medidas.',
 ['O rei quer um manto com a trama das múmias. Não contei a ele de onde vem a trama.','O Zafir, nas Tendas da Lua Seca, é o único que corta esse pano sem desfiar. Leve a amostra.'],
 'Ele cortou no viés? Claro, no viés! Passei um mês cortando reto feito um açougueiro.',
 [T('lua_zafir',['Trama dupla... Quem teceu isso devia estar com pressa de ficar para sempre.','Corte no viés, uma linha sim, outra não. E diga à Nara que sinto inveja. Ela vai gostar mais disso que do conselho.'],'Eu digo as duas coisas.','Mostrar a trama de Nara')],requires='well_linen',items=[('silk_dune_turban',1)])
q('buried_jars','Potes enterrados','solmorto_daro',4,1.2,'Enterre quatro potes de água na rota das caravanas para o Oleiro Daro.',
 ['Se cada rota tiver um pote enterrado, ninguém mais morre a meio caminho. Meu filho morreu a meio caminho.','Enterre até o gargalo e ponha a tampa. Quem precisar vai achar.'],
 'Quatro. Ele tinha quatro anos quando fez o primeiro pote. Torto como um camelo sentado. Este aqui é para você.',
 [U('satchel','Enterrar','Enterre os potes na rota',[((194,206),'Primeiro pote'),((214,214),'Segundo pote'),((236,226),'Terceiro pote',None,('jackal',4)),((258,234),'Quarto pote',['Alguém já deixou uma pedra marcando o lugar. Outra pessoa teve a mesma ideia.'])],hold=2,keep=True)],items=[('furn_barrel_solmorto',1),('sun_elixir',2)])
q('mirage_guest','O hóspede que não paga','inn_keeper_solmorto',4,1.4,'Descubra quem é o hóspede que Soraya só vê à noite.',
 ['Tem um hóspede no quarto do fundo. Janta, agradece e sai andando para o deserto. A cama amanhece feita e fria.','Siga-o. Ele sai à noite, para o norte.'],
 'Um guardião que morreu no posto... e vinha jantar porque eu dizia “volte sempre”. Bom. Vou continuar dizendo.',
 [U('clue','Seguir','Siga o hóspede, à noite, para o norte',[((162,176),'Pegadas que somem',['Vão ficando mais rasas, como se ele pesasse cada vez menos.']),((168,160),'Prato de Soraya',['Limpo, dobrado num guardanapo. Ao lado, uma moeda de duzentos anos.']),((174,148),'Lança cravada',['Um elmo de guardião por cima. O nome gravado: “Hassan, do turno da noite”.'])],period='noite')],items=[('nomad_robe',1),('furn_rug_solmorto',1)])
save('solmorto')

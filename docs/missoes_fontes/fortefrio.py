from lib import *
A='court_fortefrio'; G='market_guilda_fortefrio'
q(A+'_3','Chamar os distantes',A,5,1.9,'Leve o chamado da Rainha Astrid a Pinhal Branco, Aldeia da Nevasca e Lareira Velha.',
 ['Os passos estão abertos e ninguém passa. As aldeias aprenderam a viver sem rainha. Não as culpo.','Leve o chamado às três. Não ordene. Convide. Faz quarenta anos que ninguém convida.'],
 'Vêm os três! Preciso de cadeiras. Quantas cadeiras tem este castelo?',
 [T('nevasca_moradora',['Um convite? Com selo e tudo? A última carta do castelo pedia lenha.','Eu vou. Vou levar o cachorro também. Ele que se comporte.'],'O castelo aguenta.','Um convite da rainha'),
  T('pinhal_lenhador',['Festa, é? Não tenho roupa. Tenho um machado bonito.','Diga que vou de machado bonito.'],'Combina com o salão.','Um convite da rainha'),
  T('lareira_velha',['Dancei naquele salão com o avô dela. Pisou no meu pé a noite inteira.','Diga a Astrid que vou. E que espero que ela dance melhor.'],'Vou avisar.','Um convite da rainha')],requires=A+'_2',items=[('rime_elixir',3)])
q(A+'_4','O trono e a lareira',A,5,2.0,'Acenda os fogos de Valgelo e aconselhe a rainha sobre o destino da cidade morta.',
 ['No jantar todos falaram de Valgelo. Uns querem voltar. Outros querem que a neve termine de cobrir.','Acenda três fogos nas ruínas. Olhe em volta enquanto queimam. Depois me diga o que viu.'],
 'Está decidido. Valgelo esperou quarenta anos por uma resposta. Qualquer uma já é um alívio.',
 [U('brazier','Acender','Acenda os fogos nas ruínas de Valgelo',[((384,-236),'Braseiro da praça',['Uma boneca de pano, dura de gelo, sentada num banco.']),((396,-246),'Braseiro do templo',None,('frost_wraith',3)),((402,-232),'Braseiro do portão',['Do lado de dentro, marcas de unha. O portão estava trancado.'])],hold=2.5,keep=True),
  C(A,'O que faço com Valgelo?',[('voltar','Reconstrua. Aquilo ainda é uma cidade.','Então na primavera subimos com pregos e pão. Ingrid vai querer escolher a primeira casa.'),
   ('memorial','Deixe os mortos em paz. Faça um memorial.','Uma pedra com cada nome. Vou precisar que a Ingrid os dite. Vai levar dias. Que leve.')],'Dizer o que viu')],
 requires=A+'_3',by={'voltar':{'items':[{'item_id':'rune_mantle','count':1}]},'memorial':{'items':[{'item_id':'frost_hourglass','count':1}]}})
q(A+'_5','A ninhada branca',A,5,2.8,'Encontre os ovos do Wyrm Branco e enfrente o que os guarda.',
 ['O Wyrm não acordou por raiva. Acordou porque era mãe. Einar encontrou cascas do lado de fora da caverna.','Destrua os ovos que ainda estiverem gelados. Se algum estiver quente... use o seu juízo, eu não estarei lá.'],
 'Todos frios. Fico aliviada e não sei bem do quê.',
 [U('crystal','Examinar','Procure os ovos na Caverna do Wyrm',[((16,12),'Ovo rachado',['Vazio e frio. Uma geada azul cobre a casca por dentro.']),((28,26),'Ovo inteiro',['Pesa como pedra. É pedra.'],('snow_wolf',3)),((46,12),'Último ovo',['Frio. Você fica com a mão nele um tempo, para ter certeza.'])],hold=2,map='dg_wyrm'),
  B('ice_troll','Hrungar, Ladrão de Ninhos',(214,-252),3.4,('ice_troll',2),'Cace o troll que saqueou o ninho')],requires=A+'_4',items=[('runic_greatsword',1)])
q(A+'_6','A longa noite',A,5,4.2,'Defenda Fortefrio na noite mais longa do ano.',
 ['Hoje é a noite mais longa. Foi numa noite destas que Valgelo caiu. Os mortos também têm calendário.','As aldeias mandaram gente, e o Pinhal mandou um machado bonito. Acenda os fogos e fique comigo até amanhecer.'],
 ['Amanheceu. Amanheceu! Escute o pátio: estão cantando fora de tom, as quatro aldeias juntas.','Fortefrio nunca caiu. A partir de hoje a gente explica por quê: porque naquela noite você estava aqui.'],
 [U('brazier','Acender','Acenda os fogos da muralha, à noite',[((186,-232),'Fogo do leste'),((158,-262),'Fogo do norte'),((128,-230),'Fogo do oeste')],hold=1.5,period='noite'),
  DEF((158,-264),'Resista à longa noite',[[('frost_skeleton',5)],[('snow_wolf',4),('frost_skeleton',3)],[('frost_wraith',4)],[('ice_troll',2),('frost_wraith',3)]],radius=10,period='noite'),
  T('fortefrio_einar',['Contei as sentinelas três vezes. Estão todas. Todas!','Suba. Ela não vai admitir, mas está com os olhos vermelhos.'],'E você, capitão?','A noite terminou')],requires=A+'_5',items=[('frostsilver_kite',1),('rime_elixir',5)])
q(G+'_3','Fogo nos postos',G,5,1.6,'Reacenda os quatro postos avançados antes que o frio os tome.',
 ['Quatro postos, quatro fogueiras. Quando a primeira acende, a contagem começa: o gelo apaga a mais velha se você demorar.','Leve lenha seca. E dedos, se possível os dez.'],
 'Quatro luzes na serra. Voltou com quantos dedos? Ótimo, é o recorde da casa.',
 [U('campfire','Acender','Acenda os quatro postos avançados',[((196,-236),'Posto do leste'),((186,-256),'Posto da encosta'),((146,-264),'Posto do norte'),((122,-240),'Posto do oeste')],hold=2,limit=360,late='o gelo apagou as fogueiras')],requires=G+'_2',again='Apagaram todas. Acontece até comigo. Pegue mais lenha.',items=[('yeti_mittens',1),('rime_elixir',2)])
q(G+'_4','O sentinela que ficou',G,5,2.0,'Encontre o sentinela Leif na nevasca e traga-o de volta.',
 ['O Leif tocou a corneta uma vez, ontem. Uma vez quer dizer “estou bem”. Só que ele nunca toca quando está bem.','Vá até onde o som veio, ao sudeste. E traga-o a pé, no colo ou xingando.'],
 'Veio xingando! Então está inteiro. Leif, a corneta se toca DUAS vezes!',
 [V((206,-206),'Procure a corneta a sudeste de Fortefrio',lines='A corneta está pendurada num galho. O vento passa por ela e faz um som que quase parece um nome.'),
  ESC('fortefrio_guarda_n','Sentinela Leif',(218,-200),(180,-220),'Traga Leif até a muralha',[(0.25,'snow_wolf',3),(0.6,'frost_skeleton',4)],verb='Levantar Leif',start='“Eu ESTAVA bem”, ele diz, antes de cair no seu ombro.')],requires=G+'_3',items=[('snowstrider_boots',1)])
q(G+'_5','A viúva do inverno',G,5,2.5,'Cace a espectra que canta nos ermos ao oeste, à noite.',
 ['Uma mulher canta nos ermos. Quem vai atrás da voz é encontrado de manhã, sorrindo, duro feito tábua.','Ponha cera nos ouvidos. Ou cante mais alto. O Einar canta mais alto, é pavoroso, funciona.'],
 'Silêncio nos ermos. O pessoal jura que sente falta da música. O pessoal é idiota.',
 [B('frost_wraith','A Viúva do Inverno',(108,-236),4.0,('frost_wraith',3),'Siga o canto a oeste',period='noite')],requires=G+'_4',items=[('runic_leggings',1)])
q(G+'_6','Até o último posto',G,5,3.6,'Leve o fogo das Sentinelas até o último posto e segure-o.',
 ['Há um posto além de todos, a caminho da cratera. Está apagado desde que a estrela caiu.','Quem o acende vê os dois lados do mundo. Meu irmão foi o último a tentar. Leve a chama dele.'],
 ['Eu vi daqui. No começo achei que fosse uma estrela.','Meu irmão teria gostado de você. Teria perdido para você nos dados, também. A mesa das Sentinelas é sua.'],
 [V((300,-190),'Suba a estrada do leste com a chama',lines='O vento empurra a chama para trás. Ela se curva, mas não apaga.'),
  U('brazier','Acender','Acenda o último posto',[((440,-206),'O último posto',['Um nome riscado na pedra: “Torvald esteve aqui”. A última letra ficou pela metade.'],None)],hold=3,keep=True),
  DEF((440,-206),'Segure o último posto',[[('snow_wolf',5)],[('frost_skeleton',5)],[('ice_troll',2),('frost_wraith',2)]])],requires=G+'_5',items=[('runic_bastion',1),('ring_snow',1)])
q('unbreakable','Aço que não quebra','fortefrio_ferreiro',5,1.2,'Extraia ferro-do-frio em três veios congelados para Hrolf.',
 ['Bati a mesma espada nove vezes. Nove vezes partiu. O problema não sou eu, é o ferro com calor na alma.','Preciso de ferro que nunca viu sol. Os veios do norte servem.'],
 'Dez vezes bati e dez vezes ela me bateu de volta. ESTA não quebra.',
 [U('ore','Minerar','Extraia ferro-do-frio',[((170,-266),'Veio azul'),((196,-264),'Veio sob a neve',None,('frost_skeleton',4)),((140,-258),'Veio da parede')],hold=3)],items=[('runic_sword',1)])
q('warm_rune','A runa do calor','fortefrio_runista',5,1.4,'Aqueça as três pedras rúnicas em volta de Fortefrio, na ordem do dia.',
 ['Três pedras guardam o calor da cidade. Estão frias porque alguém as acordou fora de hora.','Siga o dia: primeiro a da manhã, onde o sol nasce; depois a do meio-dia, ao sul; por fim a da noite, a oeste.'],
 'Encoste a mão na parede. Morna, não é? Os gatos já descobriram. Estão todos do lado de fora, encostados.',
 [U('rune','Aquecer','Aqueça as pedras: manhã, meio-dia, noite',[((190,-224),'Pedra do leste'),((164,-192),'Pedra do sul'),((126,-222),'Pedra do oeste')],hold=2,ordered=True,wrong='A pedra estala e esfria. Recomece pela da manhã.')],items=[('arcane_druse',1)])
q('root_soup','Sopa de raiz','fortefrio_estalajadeiro',5,1.2,'Desenterre raízes-de-gelo para a sopa de Bjorn.',
 ['Minha sopa leva raiz-de-gelo. Sem ela é água quente com lembranças.','Crescem ao sul, debaixo da neve. Se morder a língua ao provar, está no ponto.'],
 'Mordi a língua! Perfeito! Sente, sente. Hoje ninguém paga a sopa. Só hoje, não espalhe.',
 [U('herbs','Desenterrar','Desenterre raízes-de-gelo',[((150,-190),'Raiz-de-gelo'),((172,-186),'Raiz-de-gelo',None,('ice_slime',4)),((186,-200),'Raiz-de-gelo'),((134,-198),'Raiz-de-gelo')],hold=1.5)],items=[('rime_elixir',4)])
q('sled_dogs','Cães de trenó','fortefrio_trenzeira',5,1.4,'Encontre os três cães de Inga antes do frio da noite.',
 ['Três dos meus cães se soltaram: Pipoca, Trovão e Senhora Müller. A Senhora Müller é a chefe.','Assobie perto das pegadas. Se a Senhora Müller aceitar, os outros vêm atrás. Vá logo, a noite aqui não avisa.'],
 'PIPOCA! TROVÃO! ...Senhora Müller. Perdoe a bagunça, senhora. Sim, senhora.',
 [U('bell','Assobiar','Encontre os cães de Inga',[((180,-208),'Pegadas pequenas',['Pipoca aparece com um graveto três vezes maior que ela.']),((196,-222),'Uivo grosso',['Trovão tem medo do próprio uivo. Vem correndo.'],('snow_wolf',3)),((202,-196),'Latido curto',['A Senhora Müller olha você de cima a baixo. Aprova, com reservas.'])],hold=1,limit=300,late='anoiteceu e os cães se esconderam')],again='Esconderam-se do frio. A Senhora Müller não perdoa atraso. Tente outra vez.',items=[('wool_lined_hood',1),('yeti_fur_belt',1)])
q('claw_marks','Muralha marcada','fortefrio_einar',5,1.5,'Reforce os três pontos fracos da muralha e detenha o ataque.',
 ['As marcas do Wyrm ficaram na muralha como lembrança. Os trolls acham que são degraus.','Escore três pontos. Depois fique por perto: eles não leem avisos.'],
 'Um deles tentou subir e escorregou no próprio amigo. Os homens não param de rir. Fazia tempo.',
 [U('cairn','Escorar','Reforce a muralha',[((182,-240),'Brecha do leste'),((150,-258),'Brecha do norte'),((130,-236),'Brecha do oeste')],hold=2.5,keep=True),
  DEF((184,-242),'Detenha os trolls',[[('snow_wolf',4)],[('ice_troll',3)]])],requires='white_claw',items=[('fortefrio_horned_helm',1)])
q('fever_night','Noite de febre','fortefrio_saga',5,1.4,'Leve o remédio de Saga à Aldeia da Nevasca antes que a febre piore.',
 ['O filho da vizinha da Freya está ardendo. O remédio está pronto e dura pouco fora do gelo.','Chegue à Aldeia da Nevasca em nove horas. De trenó, se já conhecer o caminho.'],
 'A febre baixou de madrugada. Mandaram uma meia de lã de presente. Só uma. A outra vem no inverno que vem.',
 [T('nevasca_moradora',['O remédio! Entre, entre. Já engoliu. Fez careta. Careta é bom, ontem nem careta fazia.'],'Que bom.','Entregar o remédio de Saga',limit=540,late='o remédio estragou',text='Leve o remédio a Freya, na Aldeia da Nevasca')],requires='frozen_salve',again='Estragou no caminho. Fiz outro, mais forte. Corra.',items=[('rime_elixir',3),('health_potion',5)])
q('grandfathers_chest','O baú do avô','fortefrio_brum',5,1.7,'Decifre o bilhete do avô de Brum e desenterre a herança em Valgelo.',
 ['Achei o bilhete do meu avô: “da fonte ao templo, do templo ao forno”. Ele era padeiro. Tudo nele terminava no forno.','É nas ruínas de Valgelo. Vá na ordem dele, senão ele levanta e briga com você.'],
 'Uma forma de pão e quarenta moedas de cobre. E um papel: “a fortuna é a forma”. Hahaha! Ele tinha razão. O cobre é seu. E um pouco mais.',
 [U('clue','Procurar','Siga o bilhete em Valgelo: fonte, templo, forno',[((380,-242),'A fonte congelada',['Um pão entalhado na borda, apontando para o templo.']),((392,-252),'O templo',['Outro pão entalhado, com uma mordida.']),((404,-240),'O forno',['Debaixo do tijolo solto, uma caixa.'],('frost_wraith',3))],hold=1.5,ordered=True,wrong='Nada aqui. O avô mandou começar pela fonte.')],items=[('ring_snow',1),('furn_fireplace_fortefrio',1)])
q('empty_chair','A cadeira vazia','inn_keeper_fortefrio',5,1.3,'Descubra de quem é a caneca que Gerda guarda há vinte anos.',
 ['Uma caneca. Vinte anos no gancho. O dono disse “segura para mim” e saiu na neve. Só sei que se chamava Torvald.','Pergunte por ele. Se estiver morto, quero beber com a caneca dele. Se estiver vivo, quero bater com ela.'],
 'No último posto, com a luz acesa. Então foi por uma boa razão. Um brinde, Torvald, seu cabeçudo.',
 [T('lareira_guarda',['Torvald? Passou por aqui faz vinte anos com uma tocha. Eu era menino. Ele me deu a luva dele.'],'E para onde ele foi?','Perguntar por Torvald'),
  T('cinzas_otto',['O das Sentinelas. Encontrei a corneta dele neste posto, quando cheguei. Limpa, em cima de um pano.','Ele segurou a passagem sozinho para que Valgelo fugisse. Alguns fugiram. Meu pai fugiu.'],'Vou contar a quem esperou.','Perguntar por Torvald')],items=[('north_hunter_cloak',1)])
save('fortefrio')

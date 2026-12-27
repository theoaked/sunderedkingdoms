from lib import *
A='court_altarrubra'; G='market_guilda_altarrubra'
q(A+'_3','O imposto do sino',A,2,2.0,'Leve o decreto da Rainha Dália a Trigal Cinzento e ao Moinho do Enforcado e volte com as respostas.',
 ['O sino custa trigo, e trigo custa paciência. Preciso que as vilas mandem um décimo da colheita para o inverno da cidade.','Leia o decreto em voz alta em Trigal e no Moinho. Repare mais nas caras do que nas palavras.'],
 'Vaiaram o décimo e aplaudiram a isenção dos moinhos. Está bom. Governar é escolher a vaia.',
 [T('trigal_camponesa',['Um décimo? Ano passado os goblins levaram três. Pelo menos a rainha manda recado antes.','Diga que pagamos. Mas queremos ver esse trigo num celeiro, não numa festa.'],'Vou dizer com essas palavras.','Ler o decreto da rainha'),
  T('moinho_moleira',['Leia de novo a parte dos moinhos. Isentos? Isentos mesmo?','Então moo o trigo da cidade de graça até a primavera. Conte a ela antes que eu mude de ideia.'],'Ela vai gostar.','Ler o decreto da rainha')],
 requires=A+'_2',items=[('stamina_potion',4)])
q(A+'_4','Duas viúvas, um campo',A,2,1.8,'Examine os marcos de um campo disputado ao norte da cidade e diga à rainha de quem é a terra.',
 ['Duas famílias juram que o mesmo campo é delas. Os Falcão dizem que o marco sempre esteve no carvalho; os Pardal, que ele estava na vala.','Pedra não mente, mas gente muda pedra de lugar. Vá ver.'],
 'Está julgado. Uma família vai me odiar por dez anos, a outra por vinte. Normal.',
 [U('clue','Examinar','Examine os marcos do campo ao norte',[((318,-52),'Marco do carvalho',['A terra em volta está fofa. O marco foi enfiado aqui há poucas semanas.']),((334,-60),'Marca na vala',['Um buraco quadrado, do tamanho exato do marco. O musgo em volta é velho.']),((346,-50),'Cerca partida',['Um pedaço de pano com um falcão bordado ficou preso no arame.'])]),
  C(A,'De quem é o campo?',[('pardal','Dos Pardal. O marco foi mudado da vala.','Pano bordado e terra fofa. Os Falcão vão devolver o campo e pagar a cerca.'),
   ('falcao','Dos Falcão. O marco está no carvalho.','Está onde está, então. Espero que você tenha olhado bem o chão em volta dele.'),
   ('dividir','Divida ao meio e plante carvalhos na linha.','Carvalho ninguém muda de lugar à noite. Gostei.')],'Dar o veredito')],
 requires=A+'_3',by={'pardal':{'items':[{'item_id':'wheat_prayer_book','count':1}]},'dividir':{'items':[{'item_id':'bronze_crest_helm','count':1}]}})
q(A+'_5','Fogo no trigal',A,2,2.8,'Defenda o celeiro real a leste da cidade durante a noite e capture quem mandou queimá-lo.',
 ['Um espião me vendeu uma data: esta noite. Vão pôr fogo no celeiro do leste com o décimo inteiro dentro.','Fique lá quando escurecer. E, se sobrar alguém que saiba falar, siga-o.'],
 'O trigo está inteiro e o inverno pode vir. Quanto ao tal Cinza-Fria, espalhei que ele fugiu. Os outros vão perder tempo procurando.',
 [DEF((372,-18),'Defenda o celeiro do leste',[[('plains_goblin',4)],[('bandit',3),('plains_goblin',2)],[('bandit',5)]],period='noite',verb='Montar guarda'),
  B('bandit','Cinza-Fria, o Incendiário',(392,-34),3.0,('bandit',3),'Siga o incendiário até o esconderijo')],
 requires=A+'_4',items=[('bronze_cuirass',1)])
q(A+'_6','A missa sem nome',A,2,4.2,'Acenda os três altares das Catacumbas de Altarrubra e devolva o descanso aos reis antigos.',
 ['O Bispo caiu, mas os túmulos dos primeiros reis continuam abertos. Sou descendente deles. Eles sabem disso e batem na tampa quando passo.','A Irmã Cora conhece a missa. Aprenda com ela, desça e acenda os altares. Eu vou esperar acordada.'],
 ['Silêncio. Você ouve? Nem eu.','Quando eu for para lá, daqui a muitos anos, quero que riam ao fechar a tampa. Até lá, você tem um lugar nesta corte.'],
 [T('altarrubra_irma',['A missa é curta. O primeiro fogo é para quem semeou. O segundo, para quem guardou. O terceiro, para quem repartiu.','Fora dessa ordem eles se ofendem. Reis são assim até depois de mortos.'],'Semear, guardar, repartir.','A rainha quer a missa dos reis'),
  U('altar','Acender','Acenda os altares: semear, guardar, repartir',[((16,10),'Altar com uma foice',['Uma foice de pedra e um punhado de sementes negras.']),((30,20),'Altar com uma chave',['Uma chave do tamanho de um braço.']),((42,30),'Altar com um pão partido',['Um pão de mármore, dividido em cinco.'])],hold=2,map='dg_catacumbas',ordered=True,wrong='O fogo se apaga com um sopro frio. Recomece por quem semeou.'),
  T('altarrubra_irma',['Senti daqui. Um cheiro de trigo molhado, no meio da pedra.','Suba ao palácio. Ela está fingindo que não ficou preocupada.'],'Vou até ela.','Os altares estão acesos')],
 requires=A+'_5',items=[('altar_kite_shield',1),('health_potion',5)])
q(G+'_3','Espantalhos de verdade',G,2,1.6,'Arme quatro espantalhos da guilda nos campos em volta de Altarrubra.',
 ['Os corvos aprenderam que palha não morde. Os goblins aprenderam antes.','Nossos espantalhos têm sino e tinta que cheira a troll. Finque quatro. Se vomitar, é normal.'],
 'Nenhum corvo desde ontem. Nenhum ceifeiro também, por causa do cheiro. Vamos ajustar a tinta.',
 [U('banner','Fincar','Arme os espantalhos nos campos',[((306,-28),'Campo do oeste'),((352,-32),'Campo do norte',None,('plains_goblin',3)),((364,12),'Campo do leste'),((318,30),'Campo do sul')],hold=2,keep=True)],requires=G+'_2',items=[('militia_pauldrons',1)])
q(G+'_4','A carroça das sementes',G,2,2.0,'Escolte o carroceiro Anacleto e suas sementes pela estrada ao sul de Altarrubra.',
 ['Semente é a única carga que vale mais daqui a seis meses. Os bandoleiros não sabem disso, mas roubam assim mesmo.','O Anacleto anda devagar e fala depressa. Proteja os dois hábitos.'],
 'Chegou tudo, menos a voz do Anacleto. Dizem que foi um alívio.',
 [ESC('trigal_mercador','Carroceiro Anacleto',(334,66),(330,26),'Escolte Anacleto até Altarrubra',[(0.2,'plains_wolf',3),(0.55,'bandit',3)],verb='Partir com ele',start='“Já contei do meu primo que virou sapo? Então, foi assim...”')],requires=G+'_3',items=[('militia_kite_shield',1)])
q(G+'_5','Presa-Quebrada',G,2,2.4,'Cace Presa-Quebrada, o javali que destruiu três colheitas.',
 ['Um javali do tamanho de uma mesa de doze lugares. Quebrou uma presa na parede do celeiro e voltou para quebrar a outra.','Os rastros vão para o oeste. O javali vem de lá também, geralmente correndo.'],
 'Medimos a presa: dois palmos e meio. Vai para a parede do salão, do lado da que ele deixou no celeiro.',
 [U('clue','Seguir','Siga os rastros do javali a oeste',[((300,-16),'Cerca atravessada',['A cerca não foi pulada. Foi atravessada.']),((284,-26),'Lama revirada',['Um rolo de lama fresca. O corpo que deitou aqui não cabe numa carroça.'])],hold=1),
  B('wild_boar','Presa-Quebrada',(268,-34),4.0,('wild_boar',3),'Encontre Presa-Quebrada')],requires=G+'_4',items=[('bearded_axe',1)])
q(G+'_6','A última ceifa',G,2,3.6,'Colha à tarde o trigo-de-cinza, defenda a colheita e acenda a fogueira da festa.',
 ['Há um trigo que só amadurece quando a terra tem cinza suficiente. Um pão dele sustenta um homem por três dias.','Colhe-se à tarde, senão azeda. E todo bicho da planície sente o cheiro.'],
 ['Prove. Não, prove devagar. Isso é o que plantamos quando ninguém acreditava que daria.','O mestre dos Ceifeiros sou eu, mas hoje quem corta a primeira fatia é você.'],
 [U('herbs','Colher','Colha o trigo-de-cinza',[((366,-44),'Trigo-de-cinza'),((378,-52),'Trigo-de-cinza'),((388,-44),'Trigo-de-cinza'),((376,-34),'Trigo-de-cinza')],hold=1.5,period='tarde'),
  DEF((378,-42),'Proteja a colheita',[[('wild_boar',3)],[('plains_wolf',5)],[('plains_goblin',4),('bandit',2)]],kind='banner'),
  U('campfire','Acender','Acenda a fogueira da festa',[((346,14),'Fogueira da colheita',['A cidade vê o fogo e alguém começa a tocar uma rabeca, muito mal.'])],hold=2,keep=True)],requires=G+'_5',items=[('altar_elixir',2),('ring_clay',1)])
# moradores
q('river_steel','Água do rio certo','altarrubra_ferreira',2,1.0,'Encha três cantis no rio do Vau Sereno e volte antes que a água esquente.',
 ['Dizem que tempero lâmina em sangue de touro. Bobagem. É a água do Vau Sereno, colhida perto da vila.','Mas tem de chegar fria. Água morna faz espada de cozinha.'],
 'Fria ainda. Escute o chiado... Isso é aço dizendo obrigado.',
 [U('satchel','Encher','Encha os cantis perto do Vau Sereno',[((374,-94),'Margem de pedras'),((394,-98),'Margem funda'),((396,-116),'Remanso')],hold=1.5),
  T('altarrubra_ferreira',['Passe para cá. Depressa, depressa!'],'Aqui está.','Entregar a água fria',limit=220,late='a água esquentou',text='Leve a água fria a Brasa')],
 again='Morna. Dá para sopa. Vá outra vez, e venha direto.',items=[('militia_sword',1)])
q('sleepless_city','Remédio para insônia','altarrubra_boticario',2,1.3,'Colha à noite cinco flores-de-lua nas planícies para o Boticário Orlan.',
 ['Metade da cidade não dorme. A outra metade não dorme porque a primeira fica andando.','A flor-de-lua resolve, mas só abre à noite. De dia parece alface.'],
 'Cinco abertas, perfeitas. Hoje Altarrubra ronca. Eu inclusive.',
 [U('herbs','Colher','Colha flores-de-lua',[((308,-36),'Flor-de-lua'),((292,8),'Flor-de-lua'),((312,42),'Flor-de-lua',None,('plains_wolf',3)),((350,40),'Flor-de-lua'),((374,2),'Flor-de-lua')],hold=1,period='noite')],items=[('health_potion',4),('mana_potion',4)])
q('grey_bull_recipe','A receita do Touro','altarrubra_taverneira',2,1.4,'Consiga ingredientes de três vilas para o ensopado de Mirta.',
 ['O ensopado do Touro Cinzento era famoso. Minha mãe morreu e levou a receita. Deixou três nomes: Rosa, Dalva e Nena.','Cada uma sabe um pedaço. Nenhuma sabe das outras. Típico da mamãe.'],
 'Cebola queimada, farinha tostada e a cabeça do peixe. A cabeça! Eu jogava fora a cabeça! Sente, a primeira tigela é sua.',
 [T('trigal_camponesa',['A mãe da Mirta vinha aqui comprar cebola. E queimava! Dizia que cebola dourada é para gente sem coragem.'],'Cebola queimada. Certo.','Perguntar do ensopado'),
  T('moinho_moleira',['Farinha tostada na panela seca, até cheirar a noz. Ela me pagou com uma canção para eu guardar segredo. Você não vai me fazer cantar.'],'Não precisa cantar.','Perguntar do ensopado'),
  T('corvos_pescadora',['Do Touro Cinzento? Longe, hein? Ela levava as cabeças do peixe e largava o resto comigo.','Eu achava que era doida. Aí provei o ensopado.'],'Faz sentido agora.','Perguntar do ensopado')],items=[('altar_elixir',1),('furn_table_altarrubra',1)])
q('unread_letters','Cartas que ninguém leu','altarrubra_joca',2,1.2,'Entregue as três cartas atrasadas do Mensageiro Joca.',
 ['Achei três cartas no fundo da bolsa. A mais velha tem... um ano. Se meu chefe souber, eu viro cocheiro.','Entrega para mim? Se perguntarem, foi o clima.'],
 'Ninguém gritou? O pedreiro chorou? Meu Deus. Nunca mais deixo nada no fundo da bolsa.',
 [T('vau_sereno_barqueiro',['“Volto antes do inverno.” Ele voltou, moço. Voltou antes da carta. Está ali dentro, roncando.'],'Melhor assim.','Entregar uma carta atrasada'),
  T('moinho_guarda',['Promoção? Aceita até... o verão passado. Bem. Eu gosto deste moinho mesmo.'],'Sinto muito.','Entregar uma carta atrasada'),
  T('ponte_pedreiro',['É a letra do meu pai. “A ponte não precisa ficar pronta. Precisa ter alguém tentando.”','Um ano eu passei querendo ouvir isso. Obrigada por trazer.'],'Era o mínimo.','Entregar uma carta atrasada')],items=[('courier_boots',1)])
q('last_name_book','Três nomes riscados','altarrubra_irma',2,1.1,'Conte às três pessoas do livro dos mortos que elas podem voltar a dormir.',
 ['Risquei os três nomes do livro, mas os donos dos nomes não sabem. Passam as noites esperando o sino.','Dê a notícia por mim. Gente viva precisa ouvir que está viva.'],
 'Então hoje há três casas em festa e ninguém vai saber o motivo. São as melhores festas.',
 [T('altarrubra_taverneira',['Meu nome? Naquele livro? E você me conta isso agora que passou?','...Uma rodada para todos. Não perguntem!'],'Parabéns por estar viva.','Seu nome estava no livro'),
  T('altarrubra_cocheiro',['Eu sabia. O cavalo andava me olhando com pena.'],'O cavalo pode parar.','Seu nome estava no livro'),
  T('cruz_guarda',['Bispo Ossudo? Chamou o Paulo da Cruz? Era por isso que as viúvas andavam me trazendo sopa!'],'Aproveite a sopa.','Seu nome estava no livro')],requires='last_mass',items=[('crimson_tiara',1)])
q('lost_flock','O rebanho sem pastor','altarrubra_ivo',2,1.5,'Toque o apito de Ivo nos quatro pastos e proteja o rebanho reunido.',
 ['O pastor quebrou o pé e o rebanho se espalhou. Leve um apito. Um sopro longo em cada pasto e elas descem sozinhas.','Os lobos também ouvem. Isso eu devia ter dito primeiro.'],
 'Contei quarenta e uma. Eram quarenta. Ninguém reclame da ovelha a mais.',
 [U('bell','Apitar','Toque o apito nos pastos',[((300,-40),'Pasto alto'),((288,-10),'Pasto das pedras'),((296,24),'Pasto baixo'),((320,44),'Pasto do riacho')]),
  DEF((314,28),'Proteja o rebanho',[[('plains_wolf',4)],[('plains_wolf',6)]])],requires='shepherd_whistles',items=[('ash_bow',1)])
q('tasting_bill','A conta do hóspede','inn_keeper_altarrubra',2,1.2,'Cobre a conta que o viajante Duarte deixou na estalagem de Dinis.',
 ['Um viajante chamado Duarte dormiu onze noites, bebeu por vinte e saiu pela janela. Do térreo, mas saiu.','Está em Porto da Bruma. Não quero briga, quero o dinheiro. Ou, pelo menos, uma boa desculpa.'],
 'Uma garrafa e um pedido de desculpas em verso. Já recebi pagamentos piores.',
 [C('inn_trader_porto_bruma',['Dinis! Ele ainda lembra? A janela estava aberta, foi quase um convite.','Tenho o dinheiro, ou tenho uma garrafa de vinho de naufrágio que vale o triplo. O que você leva?'],
   [('dinheiro','O dinheiro, até a última moeda.','Justo. Doeu, mas justo.'),('garrafa','A garrafa, com um pedido de desculpas.','Em verso! Deixe-me escrever. “Dinis, homem de fé, perdoe este que saiu de ré...”')],'Cobrar a conta de Dinis')],
 by={'dinheiro':{'gold':220},'garrafa':{'items':[{'item_id':'tide_elixir','count':3}]}})
q('coffin_table','Mesa para doze','market_carpintaria_altarrubra',2,1.4,'Recupere as tábuas de carvalho que os bandoleiros roubaram de Rufo.',
 ['A rainha encomendou uma mesa para doze. Os bandoleiros levaram as tábuas. O que eles vão fazer com tábua de carvalho, um piquenique?','Estão largadas em algum lugar a sudeste. Quem rouba madeira descobre logo que ela pesa.'],
 'Nem empenou! Sobra o suficiente para mais uma, menor. Leve para a sua casa, se tiver. Se não tiver, é um bom motivo.',
 [U('crate','Recolher','Recupere as tábuas roubadas',[((356,24),'Pilha largada'),((372,34),'Pilha escondida',None,('bandit',3)),((384,22),'Tábuas na vala')],hold=1.5)],items=[('furn_table_long_altarrubra',1)])
save('altarrubra')

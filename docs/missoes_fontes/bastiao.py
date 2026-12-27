from lib import *
A='court_bastiao'; G='market_guilda_bastiao'
# ---------------------------------------------------------------- corte
q('court_bastiao_3','Quatro mudas',A,1,2.2,'Plante as quatro mudas da Semente do Carvalho em volta do Bastião e proteja a última até a terra assentar.',
 ['A semente rendeu quatro mudas. Uma para cada portão, como no tempo do meu avô.','Plante-as fora dos muros. Os bichos sentem o cheiro da seiva nova, então fique perto da última até a terra assentar.'],
 'Quatro mudas de pé. Daqui a trinta anos alguém vai reclamar da sombra, e eu vou rir de onde estiver.',
 [U('sapling','Plantar','Plante as mudas em volta do Bastião',[((22,-26),'Muda do leste'),((-30,-24),'Muda do oeste'),((-34,20),'Muda do sul')],hold=2,keep=True),
  U('sapling','Plantar','Plante a última muda',[((34,24),'Muda do sudeste')],hold=2,keep=True),
  DEF((34,24),'Proteja a muda do sudeste',[[('rat',4)],[('wolf',2),('rat',2)],[('goblin',3)]],kind='banner',verb='Ficar de guarda')],
 requires='court_bastiao_2',items=[('health_potion',3)])
q('court_bastiao_4','O conselho da madeira',A,1,2.0,'Ouça Lenhafria e a Aldeia do Musgo sobre o corte de árvores e leve sua opinião ao Rei Aldren.',
 ['Os lenhadores querem cortar. A Anciã Raiz quer que ninguém toque num galho. Os dois lados juram que a floresta concorda com eles.','Já ouvi conselheiros demais. Vá até lá, escute, e me diga o que você faria.'],
 'Já mandei escrever. Lei boa é a que os dois lados reclamam na mesma altura.',
 [T('lenhafria_moradora',['O rei quer saber da lenha? Diga que o inverno aqui não espera decreto.','Cortamos o que já está doente. Mas, se proibirem tudo, queimamos os móveis.'],'Vou contar a ele.','O rei perguntou sobre o corte'),
  T('musgo_ancia',['Cada árvore tombada abre um buraco por onde a doença respira.','Mas a mentira também adoece: há troncos podres que ninguém teve coragem de derrubar. Diga isso ao rei. Vindo de mim, ele vai estranhar.'],'Ele vai saber.','O rei perguntou sobre as árvores'),
  C(A,['Então, o que você viu? Corte livre para os doentes, ou machado nenhum até a mata sarar?'],
   [('cortar','Corte só o que está podre.','Machado com regra. Lenhafria passa o inverno e a Anciã escolhe as árvores.'),
    ('poupar','Machado nenhum por um ano.','Um ano, então. Mandarei carvão da mina para Lenhafria. Vai custar caro ao tesouro e barato à floresta.')],'Trazer sua opinião')],
 requires='court_bastiao_3',by={'cortar':{'items':[{'item_id':'lumber_greataxe','count':1}]},'poupar':{'items':[{'item_id':'grove_totem','count':1}]}})
q('court_bastiao_5','Marcos da estrada',A,1,2.8,'Reerga os marcos de pedra da estrada do norte e acabe com o orc que os derruba.',
 ['Alguém derruba os marcos da estrada do norte. Sem eles, a carroça se perde na neblina e aparece vazia no dia seguinte.','Reerga os três. Se encontrar quem anda fazendo isso, não precisa trazer aqui para julgamento.'],
 'O cocheiro já contou os marcos na ida e na volta. Três e três. Fazia tempo que essa conta não fechava.',
 [U('cairn','Reerguer','Reerga os marcos da estrada do norte',[((2,-58),'Marco da curva',['Pedras espalhadas e pegadas largas em volta. O pé esquerdo pisa torto.']),((-6,-92),'Marco da neblina',None),((4,-124),'Marco da serra',['A última pedra foi quebrada a pancadas. As pegadas tortas descem para o leste.'])],hold=2,keep=True),
  B('orc','Pé-Torto, o Quebra-Marcos',(38,-112),2.6,('goblin',3),'Siga as pegadas tortas a leste da serra')],
 requires='court_bastiao_4',items=[('stamina_potion',4)])
q('court_bastiao_6','A noite das raízes',A,1,4.0,'Entre na Toca das Raízes, sele as três raízes-mestras e enfrente o que nasceu da Raiz-Mãe.',
 ['A Raiz-Mãe caiu, mas sonhei com ela três noites seguidas. A Anciã Raiz também. Isso não é sonho, é aviso.','Sele as raízes-mestras lá embaixo, na ordem em que cresceram: primeiro a que bebe água, depois a que bebe pedra, por fim a que bebe luz.'],
 ['Esta noite dormi sem sonhar.','Você fez pelo Bastião o que reis prometem em discurso. De hoje em diante, quando perguntarem quem é o herói deste lugar, não vou apontar para as estátuas.'],
 [U('rune','Selar','Sele as raízes: água, pedra e luz, nesta ordem',[((9,8),'A raiz que bebe água',['A casca está úmida e fria.']),((20,20),'A raiz que bebe pedra',['Lascas de rocha presas entre os nós.']),((31,9),'A raiz que bebe luz',['Fungos claros brilham em volta.'])],hold=1.5,map='dg_raizes',ordered=True,wrong='As raízes se soltam. Comece de novo pela que bebe água.'),
  T('musgo_ancia',['Selou as três? Então falta a que fugiu. Vi uma árvore andando perto do meu cercado, e não era por causa do vento.','Fogo e coragem, já lhe disse uma vez. Hoje talvez a coragem baste.'],'Eu cuido dela.','As raízes estão seladas'),
  B('blighted_treant','Filha da Raiz-Mãe',(128,-124),3.0,('blighted_treant',2),'Encontre a árvore que anda perto da Aldeia do Musgo')],
 requires='court_bastiao_5',items=[('druid_mantle',1),('pine_elixir',3)])
# ---------------------------------------------------------------- guilda
q(G+'_3','Ronda completa',G,1,1.6,'Acenda à noite os quatro braseiros da ronda em volta do Bastião.',
 ['Vigia que dorme cedo não é vigia. A ronda se faz no escuro, com os quatro braseiros acesos.','Se um deles amanhecer frio, o turno inteiro é seu de novo.'],
 'Da torre deu para contar os quatro. Alguém até bateu palma.',
 [U('brazier','Acender','Acenda os braseiros da ronda',[((26,-14),'Braseiro do leste'),((-18,-34),'Braseiro do norte'),((-36,8),'Braseiro do oeste'),((8,42),'Braseiro do sul')],hold=1.5,period='noite')],
 requires=G+'_2',items=[('stamina_potion',2)])
q(G+'_4','Dentes no mato',G,1,1.9,'Desarme as cinco armadilhas espalhadas a leste do Bastião.',
 ['Encontramos um cervo com a pata presa num ferro. Ninguém da vila usa armadilha assim.','São cinco, pelas nossas contas. Desarme devagar e olhe para os lados: quem põe a armadilha costuma ficar por perto.'],
 'Cinco ferros. O ferreiro vai fazer dobradiças com eles. Melhor destino, impossível.',
 [U('snare','Desarmar','Desarme as armadilhas a leste',[((44,-34),'Armadilha enferrujada'),((52,-44),'Armadilha com isca'),((62,-34),'Armadilha nova',['O ferro ainda está limpo. Foi posta hoje.'],('goblin',3)),((70,-24),'Armadilha escondida'),((46,-14),'Armadilha partida')],hold=2)],
 requires=G+'_3',items=[('deer_leather_boots',1)])
q(G+'_5','Dente-Cinzento',G,1,2.4,'Cace o lobo Dente-Cinzento, que só sai à noite no Bosque dos Lobos.',
 ['Tem um lobo velho que ensina os outros a abrir portão. Já o feriram quatro vezes e ele aprendeu com cada uma.','Só sai à noite, perto do Bosque dos Lobos. Leve luz e não leve pressa.'],
 'Então ele existia mesmo. O Nilo me deve dez moedas e eu devo a você bem mais que isso.',
 [B('wolf','Dente-Cinzento',(-16,-66),4.0,('wolf',3),'Cace Dente-Cinzento no Bosque dos Lobos',period='noite')],
 requires=G+'_4',items=[('wolf_pelt_hood',1)])
q(G+'_6','O cerco ao corte',G,1,3.4,'Segure o Corte dos Lenhadores contra três ondas de goblins e orcs.',
 ['Os goblins juntaram gente. Batedores contaram tochas de orc no meio.','Os lenhadores se recusam a sair. Segure o corte até eles cansarem de atacar. Se cair, voltamos e tentamos outra vez.'],
 ['Os lenhadores gravaram seu nome no tronco do meio. Com um erro de escrita, mas gravaram fundo.','A mesa do mestre é sua quando quiser. Tem mais contratos do que eu consigo ler.'],
 [DEF((55,-22),'Segure o Corte dos Lenhadores',[[('goblin',4)],[('goblin',3),('goblin_archer',2)],[('orc',2),('goblin_archer',2)]],radius=10),
  T('lenhafria_mercador',['Ouvi os tambores daqui! E depois ouvi eles pararem, o que foi bem melhor.','Diga à guilda que mando lenha seca. Da boa, da que pega fogo.'],'Eu digo.','O corte está seguro')],
 requires=G+'_5',items=[('lumber_greataxe',1),('pine_elixir',3)])
# ---------------------------------------------------------------- moradores
q('grave_flowers','Flores para o cemitério','villager',1,0.9,'Leve velas e flores aos quatro túmulos do Cemitério Esquecido, à tarde.',
 ['Desde que a cripta reabriu, ninguém visita os túmulos do noroeste. Minha avó está lá, e não gosta de ficar sozinha.','Leva estas flores à tarde? De noite eu não pediria isso nem a você.'],
 'Obrigada. Sonhei que ela reclamava das flores. Então chegaram direitinho.',
 [U('grave','Deixar flores','Deixe flores nos túmulos do noroeste',[((-36,-30),'“Berto, que não sabia nadar”'),((-30,-28),'“Dona Alma, avó de todos”',['A pedra está mais limpa que as outras. Alguém ainda cuida dela.']),((-34,-23),'Sem nome'),((-27,-22),'“Os três irmãos”')],period='tarde',keep=True)],requires='rat_problem')
q('honest_ore','Minério de verdade','blacksmith',1,1.5,'Extraia minério de quatro veios perto da Mina dos Anões Perdidos.',
 ['As lanças do Guarda ficaram prontas. Metade entortou. O minério que me vendem tem mais areia que ferro.','Perto da mina dos anões há veios de verdade. Traga-me pedra que mereça a bigorna.'],
 'Escute só. Este som, limpo, sem chiado. Isso sim é ferro. Fique com esta, foi a primeira da fornada.',
 [U('ore','Minerar','Extraia minério perto da mina',[((94,50),'Veio exposto'),((100,64),'Veio da encosta'),((116,62),'Veio fundo',None,('skeleton',3)),((90,38),'Veio do barranco')],hold=2.5)],requires='urgent_letter',items=[('iron_sword',1)])
q('three_mute_runes','Três runas mudas','mage_trainer',1,1.5,'Acorde as três runas ao redor do Bastião na ordem certa.',
 ['Há três pedras em volta da cidade que todos usam para amarrar cavalo. São runas. Dormem há séculos.','Acordam uma a uma, e têm ciúme: a mais velha primeiro. A mais velha fica onde o sol nasce. A do meio, onde ele se põe. A caçula olha para o norte.'],
 'Sentiu? Um zumbido nos dentes. É a cidade inteira afinada na mesma nota. Aproveite, dura pouco.',
 [U('rune','Despertar','Desperte as runas: nascente, poente e norte',[((38,2),'Runa do nascente'),((-42,-4),'Runa do poente'),((8,-46),'Runa do norte')],hold=1.5,ordered=True,wrong='A runa se cala, ofendida. Comece de novo pela mais velha.')],items=[('ring_elm',1),('mana_potion',2)])
q('first_nail','O primeiro prego','bastiao_tito',1,0.7,'Mostre o prego torto de Tito ao Ferreiro e ao carpinteiro Tonho.',
 ['Fiz outro prego! Este ficou... quase reto. Você mostra ao Ferreiro? Se eu for, ele me manda varrer.','E depois ao Tonho, da carpintaria. Ele entende de prego. Não diga que fui eu. Ou diga, se ele gostar.'],
 'O Tonho usou? Na escada da capela? Vou subir essa escada todo dia. Bem naquele degrau.',
 [T('blacksmith',['Hum. Cabeça gorda, corpo torto. Foi o Tito, não foi?','O meu primeiro saiu pior. Não conte a ele. Leve ao Tonho, quero ver a cara dele.'],'Pode deixar.','Mostrar o prego'),
  T('market_carpintaria_bastiao',['Torto para a esquerda. Sabe que é disso que eu precisava? O terceiro degrau da capela entorta para a direita.','Diga ao menino que o prego dele está segurando um padre inteiro.'],'Ele vai gostar de saber.','Mostrar o prego de Tito')],items=[('iron_mace',1)])
q('hot_bread_run','Pão ainda quente','inn_keeper_bastiao',1,1.0,'Leve a fornada de Berta à Anciã Raiz, na Aldeia do Musgo, antes que esfrie.',
 ['A Anciã Raiz já me curou de tudo, menos da teimosia. Hoje é aniversário dela e saiu uma fornada.','Tem de chegar quente. Conheço a carroça do Tomé: ele para em cada curva para conversar. Vá a pé, e vá depressa.'],
 'Chegou quente? Então ela vai fingir que não chorou. Coma um, sobrou.',
 [T('musgo_ancia',['Isso é pão da Berta. Senti o cheiro antes de ouvir seus passos.','Ela ainda põe erva-doce, depois de todos esses anos. Diga que estava... diga que estava bom.'],'Feliz aniversário.','Entregar o pão quente',limit=130,late='o pão esfriou',text='Leve o pão à Anciã Raiz')],
 again='Esfriou? Tem outra fornada saindo. Desta vez, sem parar para brigar com lobo.',items=[('health_potion',2)])
q('room_three','O hóspede do quarto três','inn_keeper_bastiao',1,1.6,'Descubra quem anda assaltando a despensa da estalagem de Berta.',
 ['Toda noite some comida da minha despensa. Queijo, linguiça, até um pote de picles. Quem rouba picles?','Procure pistas em volta da estalagem e me diga um nome. Mas tenha certeza: já expulsei o hóspede errado uma vez.'],
 'Pronto, assunto encerrado. A despensa agora tem tranca, e eu tenho a chave no pescoço.',
 [U('clue','Examinar','Procure pistas em volta da estalagem',[((-14,24),'Miolo de pão',['Farelos em linha reta, na altura de quem anda carregando demais. Vão da cozinha para a rua, não para os quartos.']),((-4,26),'Pote de picles vazio',['Mordidas pequenas nos picles. No vidro, marcas de dedo pretas, de fuligem.']),((2,22),'Banco encostado na janela',['O banco serve para alguém baixo alcançar o trinco. Embaixo dele, um prego torto.'])]),
  C('inn_keeper_bastiao','E então? Quem é o meu ladrão de picles?',
   [('corin','Corin, o viajante.','O Corin? Ele paga adiantado e almoça de luvas. Bem... vou ficar de olho. Mas o picles continua sumindo, viu?'),
    ('tito','Tito, o aprendiz do ferreiro.','Fuligem, prego torto e altura de menino. Claro! Ele trabalha até tarde e ninguém lembra de lhe dar janta. A partir de hoje tem um prato no fogão com o nome dele.'),
    ('gato','Foi o gato.','O gato não gosta de picles. Mas gosto da sua fé nele.')],'Dizer quem foi')],
 requires='hot_bread_run',by={'tito':{'items':[{'item_id':'health_potion','count':3}]}})
q('singing_wood','Madeira que canta','market_carpintaria_bastiao',1,1.3,'Leve 3 Cascas Apodrecidas à Moradora Clara e volte com a resposta para Tonho.',
 ['Fiz uma cama com madeira de Lenhafria. À noite ela geme. O casal devolveu a cama e quase devolveu o casamento.','A Clara entende de tora doente. Leve três cascas das árvores podres para ela comparar.'],
 'Banho de sal? Só isso? Vou salgar a oficina inteira. O gato vai adorar.',
 [D('lenhafria_moradora','rotten_bark',3,['Deixe ver. Preta por dentro, e o veio vira contra a mão... É a mesma doença.','Diga ao Tonho para lavar a tora com sal grosso e secar sete dias. A madeira para de gemer. A gente se acostuma, mas os outros não.'],'Preciso de três cascas das Árvores Apodrecidas para comparar.','Levar as cascas de Tonho')],items=[('furn_bookshelf_bastiao',1)])
q('morning_scale','A escala da manhã','bastiao_nilo',1,1.2,'Afine os três sinos de estrada na ordem que Nilo ensinou: grave, médio, agudo.',
 ['Sem os morcegos, o sino toca limpo. O problema é que agora ouço os outros três, os da estrada. Desafinados!','O grave fica ao sul, o médio ao leste e o agudo a oeste. Toque nessa ordem, do grave ao agudo. Fora de ordem, dói o dente.'],
 'Ouvi daqui! Grave, médio, agudo. Até o guarda parou de reclamar por um instante.',
 [U('bell','Tocar','Toque os sinos: sul, leste e oeste',[((4,48),'Sino grave'),((46,6),'Sino médio'),((-46,2),'Sino agudo')],ordered=True,wrong='Que barulho horrível. Recomece pelo grave, ao sul.')],requires='bell_bats',items=[('ring_copper',1)])
q('night_watch','Vigília no portão','guard',1,1.8,'Segure o portão sul do Bastião durante a noite.',
 ['Três noites seguidas alguma coisa testou o portão sul. Não é lobo. Lobo não testa, lobo entra.','Meus homens estão gastos. Fique com o posto uma noite. Só uma.'],
 'Esqueletos? Subindo pelo sul? Vou precisar de mais lanças. E de mais coragem, mas essa o Ferreiro não faz.',
 [DEF((2,36),'Guarde o portão sul',[[('skeleton',2)],[('goblin',3)],[('skeleton',3),('goblin_archer',1)]],period='noite',verb='Assumir o posto')],requires='wolf_hunt',items=[('iron_helmet',1)])
q('forest_patient','O paciente da floresta','healer',1,1.6,'Encontre o lenhador ferido a oeste e traga-o vivo até a Curandeira.',
 ['Um lenhador mandou recado por um corvo: perna machucada, a oeste, sem conseguir andar sozinho.','Eu iria, mas não sei usar espada. Traga-o andando devagar. Se ele disser que está bem, não acredite.'],
 'Perna, costela e orgulho. O orgulho vai demorar mais. Você fez bem em não o deixar vir sozinho.',
 [ESC('lenhafria_mercador','Lenhador Rufino',(-78,6),(-14,2),'Traga o lenhador ferido até a cidade',[(0.25,'wolf',2),(0.6,'spider',3)],verb='Ajudar a levantar',start='Rufino se apoia em você. Não vá longe dele.')],requires='herbal_remedy',items=[('health_potion',3)])
q('winter_blanket','Remendo de família','bastiao_lia',1,1.1,'Leve 3 Peles de Lobo ao coureiro Davi e busque a manta pronta para Lia.',
 ['Minha irmã vai ter um bebê em Lenhafria, e inverno lá não perdoa. Quero mandar uma manta.','O Davi, dos couros, curte peles melhor do que eu costuro. Leve três peles de lobo para ele.'],
 'Ficou macia. Já costurei o nome dentro. Só falta minha irmã escolher um nome. Costurei “Bebê”.',
 [D('market_couro_bastiao','wolf_pelt',3,['Para a irmã da Lia? Então não cobro. Dê uma volta no quarteirão... Pronto. Não me pergunte como, segredo do Baltar.'],'Três peles de lobo, sem furo de flecha, se der.','Levar as peles de Lia')],requires='seamstress_thread',items=[('furn_rug_bastiao',1)])
q('coach_wheel','A roda que foge','bastiao_cocheiro',1,1.3,'Conserte a carroça quebrada na estrada do leste e volte de carona com qualquer cocheiro.',
 ['Minha segunda carroça perdeu a roda na estrada do leste. O ajudante voltou a pé, chorando.','Ponha a roda no lugar. Depois faça uma viagem de carroça, qualquer uma, e me diga se o eixo range. O cliente nunca me conta a verdade.'],
 'Não rangeu? Nem na descida? Então o ajudante pode voltar a sorrir.',
 [U('wreck','Consertar','Conserte a carroça na estrada do leste',[((62,8),'Carroça sem roda',None,('goblin',2))],hold=3,keep=True),
  E('travel','Faça uma viagem de carroça ou barco')],items=[('stamina_potion',3)])
q('peddler_crates','Quem perde, acha','merchant',1,1.0,'Recupere as três caixas que caíram da carga do Vendedor.',
 ['Vim da estrada com doze caixas e cheguei com nove. Eu conto muito bem quando é prejuízo.','Devem ter caído ao sul e a oeste, onde a estrada sacode. Traga o que achar. Se abrir uma, finja que não abriu.'],
 'Poções, corda e... isto não é meu. Fique com isso, por favor. Antes que se mexa.',
 [U('crate','Recolher','Recolha as caixas perdidas',[((-24,40),'Caixa de poções'),((-50,12),'Caixa de cordas',None,('spider',2)),((18,52),'Caixa que faz barulho',['Alguma coisa arranha por dentro. Você decide carregar de longe do corpo.'])])],items=[('small_health_potion',4),('small_mana_potion',4)])
q('strange_wares','Mercadoria sem origem','inn_trader_bastiao',2,1.0,'Leve a caixa lacrada de Corin até Selma, na estalagem de Altarrubra.',
 ['Nós, viajantes, temos uma regra: cada caixa passa por cinco mãos e ninguém pergunta o que é.','Esta aqui está na segunda mão. A próxima é a Selma, na estalagem de Altarrubra. Você me faria um favor e quebraria só um pouquinho da regra.'],
 'Chegou à Selma? Ótimo. Eu também não sei o que tem dentro, se serve de consolo.',
 [T('inn_trader_altarrubra',['Uma caixa do Corin! Sacudiu? Não? Que pena, eu esperava que você soubesse.','Diga a ele que a terceira mão recebeu. E que ele me deve um jantar.'],'Eu aviso.','Entregar a caixa de Corin')],items=[('ring_copper',1),('stamina_potion',2)])
q('last_page','A última página','market_magia_bastiao',1,1.7,'Desça à Cripta e recupere as três páginas arrancadas do livro da loja.',
 ['Um cliente alugou um livro. Alugou! E devolveu sem as três últimas páginas. Foram parar na cripta, com o cliente.','As páginas não queimam, não molham e não perdoam quem lê em voz alta. Traga-as de boca fechada.'],
 'Uma, duas, três. E você leu, não leu? Está com a orelha azul. Passa até domingo.',
 [U('clue','Recolher','Recolha as páginas na Cripta',[((18,12),'Página 212',['“...e por isso nunca se deve abrir a tampa pelo lado de dentro.”']),((36,20),'Página 213',['“O guardião não dorme. Ele espera que você pense que dorme.”']),((46,10),'Página 214',['“Fim.” Embaixo, em outra letra: “será?”'])],map='crypt')],requires='rat_problem',items=[('apprentice_tome',1),('mana_potion',2)])
save('bastiao')

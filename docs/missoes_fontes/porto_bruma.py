from lib import *
A='court_porto_bruma'; G='market_guilda_porto_bruma'
q(A+'_3','Lista de naufrágios',A,3,2.0,'Examine os destroços espalhados pela costa e devolva à Escrivã Alda os nomes dos barcos.',
 ['O farol voltou. Agora quero saber quantos barcos ele nos custou. Ninguém fez essa lista porque ninguém queria somar.','Leia os nomes nos cascos e leve-os à Alda. Ela escreve sem borrar.'],
 'Quatro nomes. Mandei gravá-los no cais, onde os aprendizes amarram as cordas. Vão ler antes de zarpar.',
 [U('wreck','Ler o casco','Encontre os destroços na costa',[((640,56),'Casco virado',['“Boa Esperança.” Alguém riscou o “Boa”.']),((612,66),'Proa enterrada',['“Dona Marta”, em letras azuis bem cuidadas.']),((606,120),'Popa partida',['“Volto Já.”'],('bandit',3)),((638,130),'Bote sem remos',['Sem nome. Um desenho de criança: um peixe de chapéu.'])],hold=1.5),
  T('porto_alda',['Esperança, Marta, Volto Já... e o do peixe era do filho do Rui. Eu mesma escrevo esse.','Diga à rainha que a lista está pronta. E que eu não borrei.'],'Eu digo.','Entregar os nomes dos barcos')],requires=A+'_2',items=[('tide_elixir',3)])
q(A+'_4','O contrabandista honesto',A,3,2.0,'Procure o viajante Duarte, ouça o que ele sabe e decida o destino da carga.',
 ['Uma carga sem imposto entrou pelo cais do sul. O Duarte sabe de quem é. Ele sabe de tudo, menos de onde deixou a vergonha.','Descubra o que há nas caixas antes de me trazer uma opinião.'],
 'Entendido. O mar traz o que quer, eu só posso escolher a quem entrego.',
 [T('inn_trader_porto_bruma',['Imposto? Que palavra feia para uma manhã tão bonita.','As caixas estão na praia do sul. Abra uma. Depois venha me dizer que eu sou o bandido.'],'Vou ver com meus olhos.','A carga do cais do sul'),
  U('crate','Abrir','Abra as caixas na praia do sul',[((600,132),'Caixa sem selo',['Ataduras. Dezenas de rolos de atadura.']),((612,140),'Caixa úmida',['Frascos de remédio com o rótulo de Solmorto. Destino: Campo dos Ossos.'])],hold=1.5),
  C(A,'Remédio para o Campo dos Ossos, sem pagar imposto. O que faço com isso?',
   [('liberar','Deixe passar. É remédio.','Passa. E a partir de hoje remédio não paga cais. Devia ter sido assim sempre.'),
    ('taxar','Cobre o imposto. A lei é uma só.','A lei é uma só, e a fila de doentes também. Vou cobrar. Não vou gostar.')],'Contar o que havia nas caixas'),
  T('campo_ossos_coveiro',['Ouvi dizer que a rainha andou mexendo com as nossas caixas. Pois chegaram. As feridas daqui não perguntam pelo selo.'],'Que façam bom uso.','A carga de remédios',text='Avise a Coveira Ágata, no Campo dos Ossos')],
 requires=A+'_3',by={'liberar':{'items':[{'item_id':'crimson_silk_gloves','count':1}]},'taxar':{'gold':600}})
q(A+'_5','Os três faroletes',A,3,2.8,'Acenda à noite os faroletes da costa e enfrente quem os apaga.',
 ['Um farol só não basta. Meu pai tinha três faroletes na costa para os barcos pequenos. Alguém os apaga toda noite.','Acenda-os no escuro e espere no último. Quem apaga luz costuma voltar para conferir.'],
 'Vi os três da minha janela. O barco dos camaroneiros entrou cantando.',
 [U('brazier','Acender','Acenda os faroletes da costa',[((646,70),'Farolete do norte'),((652,96),'Farolete do cais'),((636,122),'Farolete do sul')],hold=2,period='noite'),
  B('bandit','Vela-Morta, o Apagador',(622,138),3.2,('bandit',4),'Espere o apagador perto do farolete do sul')],requires=A+'_4',items=[('harbor_trident',1)])
q(A+'_6','A coroa afogada',A,3,4.0,'Recupere no Farol Afogado a coroa do pai da rainha e entregue-a ao mar.',
 ['Meu pai não morreu no farol. Ele entrou lá por vontade própria, para negociar com o Capitão. Nunca contei isso a ninguém.','A coroa dele está em pedaços, lá embaixo. Não a quero na cabeça. Quero que descanse.'],
 ['Você a jogou de onde ele gostava de pescar? Não respondi, estou só molhada de maresia.','O Porto tem uma rainha, um farol e, agora, um amigo. Já é mais do que tinha.'],
 [U('satchel','Recolher','Recolha os pedaços da coroa no Farol Afogado',[((14,10),'Aro de prata',['Verde de limo. Uma alga cresceu exatamente onde ficava a testa.']),((24,22),'Três pérolas'),((34,14),'A safira partida',['Dentro da pedra, uma bolha de ar. Muito antiga.'])],hold=2,map='dg_farol'),
  T('porto_ervanaria',['A coroa do velho Olavo... Lave com esta água de alga antes. Sal tira o que o Capitão deixou nela.','Leve-a ao rochedo, onde ele pescava. E não olhe para trás. Não por magia, por respeito.'],'Obrigado, Salina.','Preparar a coroa'),
  U('altar','Entregar ao mar','Entregue a coroa ao mar, ao entardecer ou à noite',[((652,62),'Rochedo do velho rei',['A água se fecha sem barulho. Lá no fundo, por um instante, alguma coisa brilha de volta.'])],hold=2.5,period='noite',keep=True)],requires=A+'_5',items=[('storm_wand',1),('tide_elixir',4)])
q(G+'_3','Redes ao mar',G,3,1.6,'Solte as cinco redes presas ao longo da costa.',
 ['O pessoal largou as redes quando o farol mentiu. Agora estão presas nas pedras, pescando nada para ninguém.','Solte sem cortar. Rede leva um inverno para fazer.'],
 'Cinco inteiras! E numa delas veio um peixe com um anel. O anel é seu, o peixe já virou almoço.',
 [U('net','Soltar','Solte as redes presas',[((644,82),'Rede do cais'),((650,108),'Rede dos camarões'),((630,130),'Rede velha'),((616,72),'Rede com algo dentro',['Algo se debate, dá um tapa na sua mão e vai embora.']),((636,64),'Rede de fundo')],hold=2)],requires=G+'_2',items=[('ring_sail',1)])
q(G+'_4','Carga viva',G,3,2.0,'Escolte Marejada, a navegadora, da estrada da Cruz até o porto.',
 ['A Marejada conhece os recifes de cor. Sem ela, nem com farol a gente sai para o norte. Vem a pé pela estrada da Cruz das Viúvas.','Alguém prometeu prata para que ela não chegue. Então faça-a chegar.'],
 'Ela já está no cais xingando o nó dos aprendizes. Tudo voltou ao normal.',
 [ESC('porto_cocheira','Navegadora Marejada',(560,78),(596,88),'Leve Marejada até o porto',[(0.2,'bandit',3),(0.6,'bandit',4)],verb='Partir juntos',start='“Se eu disser para correr, corra. Se eu disser para nadar, também.”')],requires=G+'_3',items=[('bronze_buckler',1),('stamina_potion',4)])
q(G+'_5','O troll do pedágio',G,3,2.4,'Expulse o troll que cobra pedágio na estrada ao norte do porto.',
 ['Um troll descobriu o que é pedágio. Alguém ensinou a palavra a ele, e eu quero saber quem.','Cobra um cavalo por carroça. Só que cada carroça só tem um cavalo.'],
 'Morto? E a plaquinha de “PEGADIO”? Você trouxe a plaquinha? Que pena.',
 [B('troll','Dom Pedágio',(606,50),4.2,('plains_goblin',4),'Encontre o troll na estrada do norte')],requires=G+'_4',items=[('bronze_tower_shield',1)])
q(G+'_6','Noite de desembarque',G,3,3.6,'Defenda a praia do sul contra o desembarque dos saqueadores.',
 ['A Capitã Gancho tem irmãs. Três, para ser exato, e vêm juntas buscar a parte da família.','A maré boa é a da noite. Segure a praia do sul. Se a maré virar com você de pé, vencemos.'],
 ['Contamos quatro botes vazios na maré baixa. Vamos pintar de azul e pôr o seu nome num deles.','A Irmandade é feita de gente que volta. Você sempre volta. Sente à mesa.'],
 [DEF((610,128),'Segure a praia do sul',[[('bandit',5)],[('bandit',4),('orc',2)],[('orc',3),('bandit',3)],[('troll',1),('bandit',4)]],radius=10,period='noite'),
  T('porto_vigia',['Vi tudo daqui de cima. Contei as tochas entrando e contei as tochas apagando.','Deu a mesma conta. Vá descansar, eu fico de olho.'],'Boa vigia, Gil.','A praia está segura')],requires=G+'_5',items=[('raven_boots',1),('tide_elixir',3)])
q('rust_and_salt','Ferrugem e sal','porto_armeiro',3,1.2,'Entregue 3 Couros de Troll ao Armeiro Quilha.',
 ['Maresia come aço em um mês. Untei com óleo de baleia, de peixe, de cozinha. Nada.','Couro de troll sua uma gordura que a ferrugem detesta. Eu também detesto, mas eu não sou o problema.'],
 'Olhe esta lâmina: uma semana na água do porto e nem uma pinta. Fede como o inferno. Vendo com desconto.',
 [D('porto_armeiro','troll_hide',3,'Isso! Sinta esse cheiro! Não, espere, não sinta.','Três couros de troll. Quanto mais gordurosos, melhor.','Entregar os couros')],items=[('hunter_longbow',1)])
q('green_tide','Maré verde','porto_ervanaria',3,1.3,'Colha algas-de-lanterna na praia, à noite.',
 ['Tem uma alga que acende quando a maré sobe. Moída, cura febre de marinheiro. Sem moer, ilumina o banheiro.','Só aparece à noite. Se a alga piscar para você, essa não pegue.'],
 'Todas acesas! E nenhuma piscou? Uma piscou. Está bem, vou plantar essa num vaso.',
 [U('herbs','Colher','Colha algas-de-lanterna',[((640,76),'Alga-de-lanterna'),((648,100),'Alga-de-lanterna'),((632,126),'Alga que pisca',['Ela piscou. Vocês dois fingem que não.']),((614,132),'Alga-de-lanterna')],hold=1.2,period='noite')],items=[('tide_elixir',3)])
q('three_lies','Três histórias, uma verdade','porto_taverneiro',3,1.4,'Confira as três histórias de marinheiro e diga a Gaivão qual é verdadeira.',
 ['Apostei um barril. Três marinheiros, três histórias, e só uma é verdade.','O primeiro jura que há uma âncora de ouro no norte. O segundo, um sino que toca sozinho no oeste. O terceiro, uma cova com o próprio nome, ao sul. Vá ver e me diga em quem acreditar.'],
 'Barril é barril. Ganhando ou perdendo, a gente bebe do mesmo.',
 [U('clue','Conferir','Confira as três histórias',[((626,58),'A âncora',['É ferro pintado de amarelo. A tinta sai na unha.']),((596,96),'O sino',['Amarrado a um galho. O barbante ainda está novo.']),((618,136),'A cova',['A pedra diz “Bastos”. Embaixo, menor: “ainda não”. O musgo dentro das letras tem muitos anos.'])]),
  C('porto_taverneiro','Então? Quem falou a verdade?',[('ancora','O da âncora de ouro.','Pintada! O Mota pintou ontem, eu vi a mão dele. Perdi o barril.'),('sino','O do sino sozinho.','Com barbante? Ah, meu barril...'),('cova','O da cova com o próprio nome.','O Bastos! Ele mesmo mandou fazer, por garantia. Ganhei! Ganhamos! Tome a sua parte.')],'Dizer quem falou a verdade')],
 by={'cova':{'items':[{'item_id':'ring_ink','count':1}],'gold':300}})
q('ferry_song','A canção do barqueiro','porto_barqueiro',3,1.3,'Leve um recado de Tobias à Barqueira Mara, na Enseada do Sol Poente.',
 ['Há vinte anos faço a rota da Enseada. Há vinte anos dou bom-dia à Mara e mais nada.','Leve este recado. É curto. Levei vinte anos para encurtar.'],
 'Ela riu? Riu como? Não, não me conte. Conte. Não. ...Riu bonito?',
 [T('enseada_barqueira',['“O mar entre nós é pequeno.” Vinte anos para isso? Aquele homem rema mais depressa do que fala.','Diga que o jantar é às sete. E que, se atrasar vinte anos de novo, como sozinha.'],'Jantar às sete.','Um recado de Tobias')],items=[('silent_moss_boots',1)])
q('watch_for_gil','Olhos emprestados','porto_vigia',3,1.2,'Suba aos três mirantes da costa e conte os navios para o Vigia Gil.',
 ['Minha vista já não alcança o horizonte. Se contarem, me trocam por um menino com luneta.','Vá aos três mirantes e me diga o que vê. Eu escrevo como se fosse eu. É mentira pequena, para o farol grande.'],
 'Três velas brancas, uma preta parada, e gaivotas. Já escrevi. Obrigado por enxergar por mim.',
 [V((640,50),'Vá ao mirante do norte',lines='Duas velas brancas, bem longe. Uma delas acena com o sol.'),
  V((654,90),'Vá ao mirante do cais',lines='Uma vela branca, perto. Dá para ouvir alguém desafinando.'),
  V((628,138),'Vá ao mirante do sul',lines='Uma vela preta, parada. Não tem ninguém no convés. Vale a pena anotar.')],items=[('ring_sail',1)])
q('lamp_oil','Óleo para o farol','porto_rui',3,1.5,'Compre óleo na Cruz das Viúvas e leve-o ao Faroleiro Rui antes que o farol se apague.',
 ['Voltei ao posto e descobri que o óleo acabou no ano passado. Bem na minha vez.','A Vânia, da Cruz das Viúvas, vende óleo bom. Peça fiado em meu nome. Se ela rir, pague.'],
 'Encha até a borda. Isso. Hoje ninguém bate em pedra nenhuma, nem que se esforce.',
 [D('cruz_mercador','gold',150,['Fiado? O Rui? HA! Cento e cinquenta. Pronto, óleo do bom, queima até na chuva.','Diga a ele que a dívida do ano retrasado continua aqui.'],'São cento e cinquenta moedas. Fiado, só no enterro.','Comprar óleo para o farol'),
  T('porto_rui',['Chegou! Passe o barril, devagar, longe da vela.'],'Pronto.','Entregar o óleo',limit=300,late='o farol passou a noite apagado',text='Leve o óleo a Rui antes da noite')],
 requires='false_beacon',again='Passamos a noite batendo panela na ponta do cais. Ainda preciso do óleo.',items=[('furn_lamp_porto_bruma',1),('stamina_potion',4)])
q('ledger_ghost','O estivador que não existe','porto_alda',3,1.4,'Descubra quem recebe o salário do estivador “José Cais”.',
 ['Pago um tal José Cais há três anos. Hoje fui dar parabéns pelo aniversário dele. Ninguém conhece.','Alguém recebe por ele. Pergunte ao Gil e ao Tobias, que veem tudo, e me diga o que fazer.'],
 'Fechei o livro do José Cais. Na última linha escrevi “aposentado”. Ficou bonito.',
 [T('porto_vigia',['José Cais? Quem busca essa paga é uma menina, toda sexta. Vai para a casa verde, a dos seis irmãos.'],'Seis irmãos...','Perguntar por José Cais'),
  T('porto_barqueiro',['O pai deles era estivador. Morreu no “Volto Já”. Chamava-se José. O Cais fui eu que sugeri.','Se tem culpado, sou eu. Mas os meninos comem.'],'Vou pensar no que dizer.','Perguntar por José Cais'),
  C('porto_alda','Descobriu quem é José Cais?',[('contar','Seis órfãos do “Volto Já”.','...E eu achando que era ladrão. A paga continua. Com o nome certo e aumento.'),('calar','Um homem calado. Trabalha à noite.','Trabalha à noite. Hum. Sei. Vou acreditar em você, porque escrever isso é mais fácil que escrever a verdade.')],'Contar sobre José Cais')],requires='stolen_wages',by={'contar':{'xp':900},'calar':{'items':[{'item_id':'raven_dagger','count':1}]}})
q('captains_chair','A cadeira do capitão','market_carpintaria_porto_bruma',3,1.2,'Recolha madeira de naufrágio para Caio.',
 ['Madeira que afundou e voltou não racha nunca mais. Já passou pelo pior.','Tem pedaços bons na praia. Traga três e faço uma peça para mim e outra para você.'],
 'Sente. Não range, viu? E se fechar os olhos, balança um pouco. Isso eu não sei explicar.',
 [U('wreck','Recolher','Recolha madeira de naufrágio',[((634,60),'Costela de navio'),((646,116),'Leme quebrado',None,('plains_goblin',4)),((604,126),'Pedaço de mastro')],hold=2)],items=[('furn_showcase_porto_bruma',1)])
save('porto_bruma')

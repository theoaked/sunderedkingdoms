from lib import *
q('star_1','I · Um zumbido nos dentes','mage_trainer',1,2.0,'Recolha três lascas de estrela em volta do Bastião e durma para ouvir o que elas dizem.',
 ['O zumbido das runas não parou. Olhe esta taça: a água treme no mesmo ritmo, dia e noite. Como um coração.','Caíram lascas da estrela na floresta. Junte três e durma com elas debaixo do travesseiro, numa cama de verdade. Depois me conte.'],
 ['Cinco vozes e um coração. Escrevi tudo. Os antigos chamavam isso de Batida.','Uma das vozes era de mulher e rezava? Só pode ser em Altarrubra. Procure a Irmã Cora.'],
 [U('crystal','Recolher','Recolha as lascas de estrela',[((44,-52),'Lasca na clareira',['Morna. Pulsa na palma da mão.']),((-54,-42),'Lasca no tronco',None,('wolf',3)),((-48,34),'Lasca na lama',['As três batem juntas agora.'])],hold=2),
  E('sleep','Durma numa estalagem ou em casa')],requires='three_mute_runes',items=[('ring_pine',1),('mana_potion',5)])
q('star_2','II · A voz que reza','altarrubra_irma',2,2.4,'Ouça as três vozes nas Catacumbas de Altarrubra e descubra a quem os mortos rezavam.',
 ['Você também sonhou? Então não estou ficando velha. Rezo toda noite e, há um ano, alguém reza junto. Meio segundo atrasado.','Vem das catacumbas. Vá ouvir e copie as palavras. Não responda “amém”.'],
 ['“Que ela durma.” Os mortos não rezavam ao Bispo. Rezavam para que alguma coisa não acordasse.','Um dos barcos que vi no sonho tinha uma estrela na vela. Há uma náufraga no Farol. Leva o meu nome, a coitada.'],
 [U('clue','Escutar','Escute as vozes nas catacumbas',[((14,26),'Nicho da criança',['“Que ela durma”, sussurra a pedra.']),((28,14),'Nicho do ferreiro',['“Que ela durma.” E uma martelada, ao longe, no ritmo.'],('sand_skeleton',3)),((46,18),'Nicho sem corpo',['“...e que ninguém lhe dê um nome.”'])],hold=2,map='dg_catacumbas')],requires='star_1',items=[('templar_mace',1)])
q('star_3','III · A vela com a estrela','farol_cora',3,2.4,'Recupere o diário de bordo do segundo barco e leve-o à Rainha Ondina.',
 ['Não éramos pescadores. Eu nunca contei a ninguém. Levávamos uma caixa da cratera, e a caixa batia.','O diário do capitão ficou nos destroços, ao sul daqui. Leve à rainha, antes que outra pessoa ache.'],
 ['Então ela já sabia do sonho. As rainhas também dormem mal.','A caixa ia para Solmorto, para um leitor de pedras. Amin. O nome estava na etiqueta.'],
 [U('satchel','Recuperar','Encontre o diário de bordo',[((640,24),'Baú de marujo',['Meias. Muitas meias.']),((646,34),'Cabine partida',['O diário, embrulhado em lona. A última página diz: “ela bate mais forte perto da água”.'],('bandit',4))],hold=2),
  T('court_porto_bruma',['“Bate mais forte perto da água.” Eu ouço do meu quarto. Achei que fosse o mar.','A caixa afundou e o farol enlouqueceu na mesma noite. Não foi o Capitão. Foi ela.'],'Quem é ela?','Mostrar o diário de bordo')],requires='star_2',items=[('ring_ink',1),('tide_elixir',3)])
q('star_4','IV · O que Amin não leu','solmorto_amin',4,2.6,'Ajude Amin a decifrar as três pedras da estrela e proteja a leitura.',
 ['A caixa nunca chegou, mas a encomenda era minha. Há três pedras no deserto que caíram com a estrela. Têm escrita. Escrita que não é nossa.','Li duas palavras e parei. Tive medo de ler a terceira. Vá você.'],
 ['“Semente.” Não é uma estrela, então. É uma semente. E toda semente faz duas coisas: dorme ou acorda.','Em Fortefrio há uma runista que sabe fazer coisas dormirem.'],
 [U('rune','Ler','Leia as pedras da estrela: longe, perto, dentro',[((228,170),'Pedra negra ao norte',['“LONGE.” A palavra aparece na sua cabeça, não na pedra.']),((242,206),'Pedra negra na duna',['“PERTO.” O chão responde com uma batida.']),((206,244),'Pedra negra da tumba',['“DENTRO.” E mais nada, por muito tempo.'])],hold=2.5,ordered=True,wrong='As palavras se embaralham. A primeira é a mais distante: ao norte.'),
  DEF((206,240),'Proteja a última pedra',[[('mummy',3)],[('sand_skeleton',5)],[('mummy',3),('nomad_raider',2)]])],requires='star_3',items=[('scarab_wand',1),('sun_elixir',4)])
q('star_5','V · Como se nina uma estrela','fortefrio_runista',5,2.6,'Busque na Cripta Congelada a canção que fez dormir a primeira estrela.',
 ['Uma semente que bate. Minha avó cantava uma coisa assim: uma estrela que caiu, chorou, e alguém a fez dormir com uma canção.','A canção foi enterrada com quem a cantou, na Cripta Congelada. São três versos em três paredes. Traga todos.'],
 ['Cantei os três versos e a neve parou no ar. Durou o tempo de um susto.','Falta alguém que meça o tempo entre as batidas. Procure a Astrônoma Íris, na cratera. E agasalhe-se. É piada, lá faz calor.'],
 [U('rune','Decalcar','Copie os três versos na Cripta Congelada',[((14,28),'Primeiro verso',['“Quem caiu de tão longe tem direito de chorar.”']),((30,12),'Segundo verso',['“Quem chorou a noite inteira tem direito de dormir.”'],('frost_skeleton',4)),((46,24),'Terceiro verso',['“E quem dorme, um dia, tem direito de escolher.”'])],hold=2.5,map='dg_cripta_gelo')],requires='star_4',items=[('rime_katana',1),('rime_elixir',4)])
q('star_6','VI · Cinco coroas','cratera_iris',6,2.0,'Leve o aviso de Íris aos cinco soberanos e peça ajuda a cada um.',
 ['Medi. A cada noite a batida encurta um sopro. Ela acorda no próximo inverno, ou no próximo mês. Meu instrumento discorda de si mesmo.','Preciso de cinco reinos segurando o céu. Só você entrou nos cinco salões. Peça.'],
 'Os cinco disseram sim? Os CINCO? Aldren e Nadir não concordam nem sobre o dia da semana. Então a gente tem uma chance.',
 [T('court_bastiao',['Se a terra tremer, as raízes seguram. Mando lenha, corda e o meu melhor lenhador. Ele reclama muito. É bom.'],'O Bastião vem.','O aviso da cratera'),
  T('court_altarrubra',['Mando pão para um mês e o sino. Sim, o sino. Se é uma batida que ela quer, vai ouvir a nossa.'],'Altarrubra vem.','O aviso da cratera'),
  T('court_porto_bruma',['Mando barcos pela costa do norte e quem saiba navegar no escuro. Tenho experiência em dormir mal por causa dela.'],'O Porto vem.','O aviso da cratera'),
  T('court_solmorto',['Água. Ninguém pensa na água, e lá é fogo por todos os lados. Mando cem odres e um camelo chamado Rei.'],'Solmorto vem.','O aviso da cratera'),
  T('court_fortefrio',['Já perdi uma cidade para uma noite ruim. Não vou perder outra. Vou eu. Avise a Íris que ponha mais uma cadeira.'],'Fortefrio vem.','O aviso da cratera')],requires='star_5',items=[('ring_ice',1),('altar_elixir',5)])
q('star_7','VII · O contraverso','abismo_noa',6,2.6,'Desfaça os três versos do Arauto no Abismo de Cinzas.',
 ['O Arauto calou, mas os versos dele ficaram grudados nas paredes, repetindo. Ela ouve. É por isso que não dorme.','Apague de trás para a frente: o fim, o meio, o começo. Assim se descanta uma canção.'],
 ['Que silêncio... Eu não ouvia os meus próprios pensamentos há um ano. São mais bobos do que eu lembrava.','Vá até a Runa. Ela está forjando uma coisa que só pode ser usada uma vez.'],
 [U('totem','Calar','Apague os versos: o fim, o meio, o começo',[((46,30),'Verso do fim',['“...e nada respondeu.” Você passa a mão e as letras viram cinza.']),((30,14),'Verso do meio',['“...e o céu olhou para baixo...”'],('ash_skeleton',4)),((14,26),'Verso do começo',['“Era uma vez uma casa...” Este você apaga mais devagar.'])],hold=2.5,map='dg_abismo',ordered=True,wrong='A canção recomeça mais alto. Do fim para o começo.')],requires='star_6',items=[('void_boots',1)])
q('star_8','VIII · O sino de magma','borda_runa',6,2.8,'Leve os núcleos à forja de Runa e proteja a fundição do sino.',
 ['O sino de Altarrubra chegou rachado. Vou refundi-lo com magma. Vai tocar uma vez só, mas o mundo inteiro vai ouvir.','Preciso de dois núcleos. E de alguém entre mim e tudo o que o cheiro vai atrair.'],
 ['Está pronto. É feio, não é? É o sino mais feio que já fiz. Tenho tanto orgulho.','Leve à Íris. E olhe por onde pisa: se tocar antes da hora, não tem segunda vez.'],
 [D('borda_runa','magma_core',2,'Ainda fervendo. Perfeito. Afaste as sobrancelhas.','Dois Núcleos de Magma. Os golens da cratera têm de sobra.','Entregar os núcleos'),
  DEF((530,-184),'Proteja a fundição do sino',[[('hellhound',3)],[('ash_skeleton',4)],[('hellhound',2),('ash_skeleton',3)]])],requires='star_7',items=[('obsidian_shield',1)])
q('star_9','IX · O coração que caiu','cratera_iris',6,4.0,'Leve o sino ao Coração da Cratera, enfrente a última sombra e decida o destino da estrela.',
 ['Os cinco reinos estão na borda. Dá para ver as fogueiras daqui. Nunca tantos ficaram acordados pela mesma razão.','Desça. Toque o sino nos três pontos, na batida dela. O que sobrar do pesadelo vai tentar impedir. Depois venha me dizer o que você ouviu.'],
 ['Olhe a borda. Estão apagando as fogueiras, uma por uma. Vão dormir.','Vim medir a estrela que caiu. Vou escrever no relatório: “do tamanho de uma pessoa”. Vão achar que errei a conta.'],
 [U('bell','Tocar','Toque o sino no Coração da Cratera',[((14,24),'Primeira batida',['O som desce em vez de subir.']),((28,12),'Segunda batida',['As paredes respondem, atrasadas, como quem acorda.'],('magma_golem',2)),((44,26),'Terceira batida',['Silêncio. Depois, bem baixinho, alguém cantarola o terceiro verso.'])],hold=2.5,map='dg_coracao'),
  B('void_horror','O Pesadelo da Estrela',(46,16),3.4,('ash_skeleton',3),'Enfrente o pesadelo',map='dg_coracao'),
  C('cratera_iris',['Você voltou! O que ela disse? “Tem direito de escolher”? Ela perguntou a VOCÊ?','E o que você respondeu? Que durma, ou que vá para casa?'],
   [('dormir','Que durma aqui, com a gente cuidando.','Então seremos cinco reinos em volta de um berço. Vou precisar de turnos. E de uma canção mais comprida.'),
    ('partir','Que volte para casa.','Olhe para cima. Ali, perto da constelação do Arado. Aquele espaço vazio... não está mais vazio.')],'Contar o que você ouviu')],
 requires='star_8',items=[('ring_comet',1)],by={'dormir':{'items':[{'item_id':'star_fragment','count':1}]},'partir':{'items':[{'item_id':'star_circlet','count':1}]}})
q('star_10_sleep','X · A canção comprida','mage_trainer',6,2.0,'Junte um verso de cada reino para a canção que vai ninar a estrela.',
 ['A taça parou de tremer, sabia? Agora só balança de leve. Como quem respira dormindo.','Falta canção. A Íris quer um verso de cada canto do mundo, para revezar. Peça a gente comum. Reis rimam mal.'],
 ['Cinco versos, e nenhum rima com o outro. Ficou perfeito.','Você começou isto catando lascas na lama. Quando ela acordar, daqui a mil anos, vão contar que alguém dormiu com ela debaixo do travesseiro.'],
 [T('bastiao_nilo',['“Quando o sino bate três, é que o dia já se fez.” É o que sei. Serve?'],'Serve.','Pedir um verso'),
  T('trigal_camponesa',['“Galinha de chapéu não tem medo do céu.” Não ria, meus meninos dormem com essa.'],'É ótimo.','Pedir um verso'),
  T('porto_barqueiro',['“O mar entre nós é pequeno.” É emprestado. A dona deixou.'],'Obrigado, Tobias.','Pedir um verso'),
  T('solmorto_daro',['“Enterra a água, menino, que amanhã alguém tem sede.” Era do meu.'],'Vai ser o mais bonito.','Pedir um verso'),
  T('lareira_velha',['“Fecha a porta, deixa a brasa, quem saiu conhece a casa.” Minha mãe cantava. Agora canta ela.'],'Agora canta ela.','Pedir um verso')],
 requires='star_9',requires_choice={'quest':'star_9','option':'dormir'},items=[('star_robe',1)])
q('star_10_home','X · O lugar vazio','mage_trainer',6,2.0,'Apague os cinco faróis que os reinos acenderam para guiar a estrela de volta ao céu.',
 ['A taça parou. Fiquei olhando para ela a manhã toda, sentindo falta. Que ridículo, um velho com saudade de um tremor.','Ela subiu guiada pelas fogueiras dos cinco reinos. Agora já chegou. Alguém precisa ir a cada farol dizer que podem descansar.'],
 ['Olhe esta noite, perto do Arado. Pisca duas vezes. Na língua dos faróis quer dizer “obrigado”. Ou “pedra”.','Você começou isto catando lascas na lama. Termina com uma estrela lhe devendo um favor. Não conheço muita gente assim.'],
 [U('cairn','Encerrar a vigília','Visite os faróis dos cinco reinos',[((10,-50),'Vigília do Bastião',['Um lenhador dorme sentado. Você o cobre com o casaco dele.']),((343,-52),'Vigília de Altarrubra',['Deixaram pão para quem viesse. É para você.']),((648,68),'Vigília do Porto',['O farol pisca duas vezes, sozinho.']),((178,226),'Vigília de Solmorto',['Um camelo olha para o céu. Finge que não.']),((192,-240),'Vigília de Fortefrio',['Na neve, alguém escreveu: “boa viagem”.'])],hold=2,keep=True)],
 requires='star_9',requires_choice={'quest':'star_9','option':'partir'},items=[('star_leggings',1)])
save('saga')

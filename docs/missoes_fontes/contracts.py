from lib import *
def P(place,*pts): return {'place':place,'cells':[cell(p) for p in pts]}
def W(mob,name,near,place,power=2.4): return {'mob':mob,'name':name,'cell':cell(near),'place':place,'power':power}
def X(t,limit): return {'target':t,'target_name':nm(t),'place':where_of(t),'limit':limit}
def H(mob,n,place): return {'mob':mob,'count':n,'place':place}
def Gt(item,n,who): return {'item':item,'count':n,'who':who}
D_={
'bastiao':(90,200,[H('wolf',5,'Bosque dos Lobos'),H('goblin',6,'Acampamento Goblin'),H('spider',5,'matas do leste')],
 [Gt('spider_silk',4,'A Costureira Lia'),Gt('wolf_pelt',4,'O coureiro Davi'),Gt('bat_wing',5,'A loja de poções')],
 [X('musgo_ancia',200),X('lenhafria_moradora',200),X('corvos_pescadora',220)],
 [P('Bastião do Carvalho',(30,-20),(-26,-30),(-30,30)),P('estrada do norte',(6,-50),(-4,-80),(8,-105))],
 [W('goblin','Orelha-Rasgada',(66,-30),'o leste do Bastião'),W('wolf','Uivo-Rouco',(-20,-56),'o Bosque dos Lobos'),W('orc','Grumo, o Lento',(42,-20),'a mata a leste')]),
'altarrubra':(190,520,[H('plains_goblin',6,'Trigal Cinzento'),H('wild_boar',5,'Altarrubra'),H('plains_wolf',6,'estrada do porto')],
 [Gt('boar_tusk',4,'O Entalhador Ivo'),Gt('plains_wolf_pelt',4,'A coureira Íria'),Gt('plains_goblin_ear',6,'A guarda da cidade')],
 [X('vau_sereno_barqueiro',260),X('trigal_camponesa',320),X('moinho_moleira',380)],
 [P('campos de Altarrubra',(352,-30),(366,14),(310,24)),P('estrada do Vau Sereno',(340,-51),(360,-70),(376,-94))],
 [W('bandit','Navalha Zeca',(372,24),'a estrada do porto'),W('wild_boar','Quebra-Cerca',(300,-34),'os trigais'),W('troll','Pedregulho',(336,100),'as colinas do sul')]),
'porto_bruma':(330,900,[H('bandit',6,'Porto da Bruma'),H('plains_goblin',7,'estrada do porto'),H('plains_wolf',7,'colinas da costa')],
 [Gt('stolen_pouch',4,'A Escrivã Alda'),Gt('plains_wolf_pelt',5,'O coureiro Téo'),Gt('troll_hide',2,'O estaleiro')],
 [X('cruz_viuva',340),X('campo_ossos_coveiro',320),X('estrada_raul',400)],
 [P('costa do porto',(600,70),(590,110),(630,124)),P('estrada da Cruz',(580,84),(545,76),(505,66))],
 [W('bandit','Capitã Gancho',(596,120),'a praia do sul'),W('troll','Come-Âncora',(640,30),'os rochedos do norte'),W('orc','Maré-Ruim',(575,140),'os charcos do sul')]),
'solmorto':(520,1500,[H('jackal',7,'Oásis da Viúva'),H('sand_skeleton',7,'Solmorto'),H('sand_spider',7,'Duna Partida')],
 [Gt('mummy_wrappings',4,'A Tecelã Nara'),Gt('jackal_pelt',5,'A coureira Zara'),Gt('sand_spider_silk',5,'O Alfaiate Zafir')],
 [X('duna_pastora',360),X('oasis_viuvo',360),X('ponte_pedreiro',360)],
 [P('poços de Solmorto',(178,178),(184,222),(134,224)),P('estrada da Duna',(195,205),(230,220),(262,230))],
 [W('giant_scorpion','Ferrão-de-Vidro',(130,178),'as dunas do oeste'),W('mummy','O Escriba Calado',(200,244),'a tumba'),W('nomad_raider','Sombra de Lua Seca',(252,166),'as Tendas da Lua Seca')]),
'fortefrio':(850,2700,[H('snow_wolf',7,'Fortefrio'),H('frost_skeleton',7,'estradas de neve'),H('ice_troll',4,'Lareira Velha')],
 [Gt('snow_wolf_pelt',5,'O coureiro Bram'),Gt('ice_gel',5,'A Boticária Saga'),Gt('yeti_fur',3,'A Estalajadeira Gerda')],
 [X('lareira_velha',400),X('nevasca_moradora',480),X('pico_siv',420)],
 [P('muralhas de Fortefrio',(186,-246),(126,-240),(160,-196)),P('estrada da Lareira',(196,-215),(232,-198),(262,-180))],
 [W('snow_wolf','Presa de Vidro',(196,-250),'as muralhas'),W('ice_troll','Avô-Nevasca',(120,-256),'as colinas do norte'),W('yeti','O Que Derruba Pedras',(236,-276),'os picos do norte',2.0)]),
}
out={c:{'gold':g,'xp':x,'cards':{'hunt':h,'gather':a,'express':e,'patrol':p,'wanted':w}} for c,(g,x,h,a,e,p,w) in D_.items()}
json.dump(out,open(ROOT+'data/contracts.json','w',encoding='utf8',newline='\n'),ensure_ascii=False,indent='\t')
json.dump(own,open(os.path.dirname(os.path.abspath(__file__))+'/used_contracts.json','w'))

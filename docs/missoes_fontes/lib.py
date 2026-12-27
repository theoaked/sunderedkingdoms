import json, math, os
ROOT='C:/Users/eduar/OneDrive/Documents/workspace_python/game/'
MASKS=os.path.dirname(os.path.abspath(__file__))+'/../masks/'
L=json.load(open(ROOT+'data/world_layout.json',encoding='utf8'))
PLACES={s['id']:tuple(s['cell']) for s in L['settlements']}
NAMES={s['id']:s['name'] for s in L['settlements']}
NPC={}
for k,v in L['npcs'].items():
    if k[0]=='_': continue
    for e in v: NPC[e['id']]=(e['name'].split(' · ')[-1] if ' · ' in e['name'] else e['name'], k)
for e in L['field_npcs']: NPC[e['id']]=(e['name'],None)
FIELD={'mina_oslo':'Mina dos Anões Perdidos','trilha_bia':'trilha do Vau dos Corvos','toca_mila':'Toca das Raízes','estrada_raul':'estrada do porto','farol_cora':'Farol Afogado','lua_zafir':'Tendas da Lua Seca','tumba_salim':'Tumba do Rei Sem Nome','pico_siv':'picos do norte','cinzas_otto':'Passagem das Cinzas','borda_runa':'borda da cratera','abismo_noa':'Abismo de Cinzas','cratera_iris':'cratera'}
for k,n in {'merchant':'Vendedor','villager':'Aldeã','blacksmith':'Ferreiro','healer':'Curandeira','guard':'Guarda','mage_trainer':'Mestre Arcano'}.items(): NPC[k]=(n,'bastiao')
for c in ('bastiao','altarrubra','porto_bruma','solmorto','fortefrio'): NPC['market_guilda_'+c]=('Guilda',c)
NPC['enseada_barqueira']=('Barqueira Mara',None); NPC['cabo_barqueiro']=('Barqueiro Sven',None)
maps={}
def mask(m):
    if m not in maps:
        d=json.load(open(MASKS+m+'.json')); maps[m]=(d,open(MASKS+m+'.bin','rb').read())
    return maps[m]
def ok(m,x,y,open_=True):
    d,b=mask(m); X,Y,W,H=d['rect']
    def r(x,y): return X<=x<X+W and Y<=y<Y+H and b[(y-Y)*W+x-X]==1
    if not r(x,y): return False
    if open_ and sum(r(x+i,y+j) for i in(-1,0,1) for j in(-1,0,1))<9: return False
    if any(abs(x-a)<=2 and abs(y-c)<=2 for _,a,c in d['npcs']+d['exits']+d['chests']): return False
    return True
used={}
own={}
import glob,sys
_me=os.path.basename(sys.argv[0])[:-3]
for _f in glob.glob(os.path.dirname(os.path.abspath(__file__))+'/used_*.json'):
    if _me not in _f:
        for _m,_c in json.load(open(_f)).items(): used.setdefault(_m,[]).extend(tuple(x) for x in _c)
def cell(near,m='overworld',open_=True,gap=3,far=24):
    if isinstance(near,str): near=PLACES[near]
    x0,y0=near
    for rad in range(far):
        ring=[(x0+i,y0+j) for i in range(-rad,rad+1) for j in range(-rad,rad+1) if max(abs(i),abs(j))==rad]
        ring.sort(key=lambda c:(c[0]-x0)**2+(c[1]-y0)**2)
        for x,y in ring:
            if ok(m,x,y,open_) and all(max(abs(x-a),abs(y-b))>=gap for a,b in used.setdefault(m,[])):
                used[m].append((x,y)); own.setdefault(m,[]).append((x,y)); return [x,y]
    if open_: return cell(near,m,False,gap,far)
    raise Exception(('sem célula',near,m))
def around(near,n,r,m='overworld',turn=0.4):
    if isinstance(near,str): near=PLACES[near]
    return [cell((round(near[0]+r*math.cos(turn+i*math.tau/n)),round(near[1]+r*math.sin(turn+i*math.tau/n))),m) for i in range(n)]
def off(p,dx,dy): return (PLACES[p][0]+dx,PLACES[p][1]+dy)
BASE={1:(110,240),2:(290,700),3:(480,1200),4:(720,1750),5:(1050,2600),6:(1700,4300)}
QUESTS={}
def nm(x): return NPC[x][0]
def q(id,name,giver,tier,effort,desc,offer,done,steps,requires=None,items=None,by=None,where=None,**kw):
    assert giver in NPC,giver
    g,x=BASE[tier]
    rew={'gold':round(g*effort/10)*10,'xp':round(x*effort/10)*10}
    if items: rew['items']=[{'item_id':i,'count':n} for i,n in items]
    if by: rew['by_choice']=by
    place=where or (NAMES[NPC[giver][1]] if NPC[giver][1] in NAMES else FIELD.get(giver,''))
    d={'name':name,'description':desc,'giver_npc_id':giver,'return_to':'%s, %s'%(nm(giver),place)}
    if requires: d['requires']=requires
    if 'again' in kw: kw['again']=ls(kw['again'])
    d.update(kw)
    d['offer']=[offer] if isinstance(offer,str) else offer
    d['done']=[done] if isinstance(done,str) else done
    d['steps']=steps; d['reward']=rew
    assert id not in QUESTS,id
    QUESTS[id]=d
def ls(x): return [x] if isinstance(x,str) else x
def K(mob,n,text=None,**k):
    d={'type':'kill','target':mob,'count':n}
    if text: d['text']=text
    d.update(k); return d
def COL(item,n,text=None,**k):
    d={'type':'collect','target':item,'count':n}
    if text: d['text']=text
    d.update(k); return d
def where_of(npc):
    p=NPC[npc][1]
    return NAMES[p] if p in NAMES else FIELD.get(npc,'')
def T(npc,lines,reply=None,ask=None,**k):
    d={'type':'talk','target':npc,'target_name':'%s (%s)'%(nm(npc),where_of(npc)),'lines':ls(lines)}
    if reply: d['reply']=reply
    if ask: d['ask']=ask
    d.update(k); return d
def D(npc,item,n,lines,missing,ask=None,**k):
    d={'type':'deliver','target':npc,'target_name':'%s (%s)'%(nm(npc),where_of(npc)),'lines':ls(lines),'missing':ls(missing)}
    if item=='gold': d['gold']=n
    else: d['item']=item; d['count']=n
    if ask: d['ask']=ask
    d.update(k); return d
def C(npc,lines,opts,ask=None,**k):
    d={'type':'choice','target':npc,'target_name':'%s (%s)'%(nm(npc),where_of(npc)),'lines':ls(lines),
       'options':[{'id':i,'label':l,'reply':ls(r)} for i,l,r in opts]}
    if ask: d['ask']=ask
    d.update(k); return d
def V(near,text,radius=4,lines=None,label=None,map=None,**k):
    d={'type':'visit','text':text,'cell':cell(near,map or 'overworld'),'radius':radius}
    if map: d['map']=map
    if lines: d['lines']=ls(lines)
    if label: d['label']=label
    d.update(k); return d
def U(kind,verb,text,pts,hold=0,map=None,**k):
    """pts: lista de (perto_de|[célula], rótulo[, falas[, emboscada]])"""
    out=[]
    for p in pts:
        c=p[0] if isinstance(p[0],list) else cell(p[0],map or 'overworld')
        e={'cell':c,'label':p[1]}
        if len(p)>2 and p[2]: e['lines']=ls(p[2])
        if len(p)>3 and p[3]: e['ambush']={'mob':p[3][0],'count':p[3][1]}
        if len(p)>4: e['kind']=p[4]
        out.append(e)
    d={'type':'use','kind':kind,'verb':verb,'text':text,'points':out}
    if hold: d['hold']=hold
    if map: d['map']=map
    d.update(k); return d
def DEF(near,text,waves,radius=9,**k):
    d={'type':'defend','text':text,'cell':cell(near,k.get('map','overworld')),'radius':radius,
       'waves':[[{'mob':m,'count':n} for m,n in w] for w in waves]}
    d.update(k); return d
def ESC(npc,name,frm,to,text,ambush=(),radius=4,**k):
    d={'type':'escort','npc':npc,'name':name,'text':text,'cell':cell(frm),'to':cell(to,open_=False),'radius':radius}
    if ambush: d['ambush']=[{'at':a,'mob':m,'count':n} for a,m,n in ambush]
    d.update(k); return d
def B(mob,name,near,power=2.2,guards=None,text=None,**k):
    d={'type':'bounty','mob':mob,'name':name,'cell':cell(near,k.get('map','overworld')),'power':power}
    if guards: d['guards']={'mob':guards[0],'count':guards[1]}
    if text: d['text']=text
    d.update(k); return d
def E(event,text,**k): return {'type':'event','event':event,'count':1,'text':text,**k}
def save(name):
    json.dump(QUESTS,open(ROOT+'data/quests/%s.json'%name,'w',encoding='utf8',newline='\n'),ensure_ascii=False,indent='\t')
    print(name,len(QUESTS)); QUESTS.clear()
    json.dump(own,open(os.path.dirname(os.path.abspath(__file__))+'/used_%s.json'%name,'w'))
NPCELL={a:(x,y) for a,x,y in mask('overworld')[0]['npcs']}
for _k,_n in (('enseada_barqueira','Enseada do Sol Poente'),('cabo_barqueiro','Cabo Gelado')): FIELD[_k]=_n
FIELD['folk_runner_bastiao']='Bastião'

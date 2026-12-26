"""The one source of every item's story, and of the 66 things of the fallen.

  python3 scripts/items/build.py     checks everything, then writes
      backend/src/lib/game/item-lore.json      line, tale, links (EN + RU)
      backend/src/lib/game/fallen-hundred.ts   the 66 things and the loot table

src/*.txt is the text; fallen.py says who died where; catalog.json is the
production catalog of 2026-12-25; book.json lists the entries of the Book.
"""
import re,json,glob,runpy,os
os.chdir(os.path.dirname(os.path.abspath(__file__)))
g=runpy.run_path('fallen.py'); B,D=g['B'],g['D']
prod={i['catalog_id']:i for i in json.load(open('catalog.json'))}
book=json.load(open('book.json'))
AL=dict(amu_bandage='bandage_of_the_grove',amu_last_door_key='last_door_key',amu_nightlight='nightlight',amu_sixth_feather='sixth_feather',bel_twin_knot='twin_knot',bot_softstep='softstep_boots',chs_scorchscale='scorchscale_plate',chs_whelphide='whelphide_jerkin',glv_hellforged='hellforged_grips',glv_practice_wraps='practice_wraps',glv_stokers_gauntlets='stokers_gauntlets',glv_tongmasters_mitts='tongmasters_mitts',glv_trollgrip='trollgrip',helm_sentinels_visor='sentinels_visor',helm_your_own='your_own_helm',hlm_candlecap='candlecap',hlm_fallen_halo='fallen_halo',legs_nothings_stride='nothings_stride',nec_canary_charm='canary_charm',nec_ninth_candle='ninth_candle',rel_ashen_beads='ashen_beads',rel_crows_nest_glass='crows_nest_glass',rel_rejection_stamp='rejection_stamp',rel_shift_whistle='shift_whistle',rel_unlit_grimoire='unlit_grimoire',ring_gnawed_signet='gnawed_signet',shd_carapace='carapace_buckler',wpn_capsplitter='capsplitter',wpn_glassbreaker='glassbreaker',wpn_noonhammer='noonhammer',wpn_returned_arrow='returned_arrow',wpn_sunless_fang='sunless_fang',wpn_traitors_spear='traitors_banner_spear')
al=lambda x:'fallen_'+AL[x] if x in AL else x
rec={}
for f in sorted(glob.glob('src/[a-g]_*.txt')):
  cur=None
  for ln in open(f):
    ln=ln.rstrip('\n')
    if ln.startswith('@'):
      p=ln[1:].split('|'); assert len(p)==6,ln
      cur=dict(id=p[0],origin=p[1],era=p[2],thread=p[3],book=[x for x in p[4].split(',') if x],rel=[al(x) for x in p[5].split(',') if x])
      assert p[0] not in rec,p[0]; rec[p[0]]=cur
    elif re.match(r'[LEЛР]: ',ln): cur[{'L':'line','E':'tale','Л':'lineRu','Р':'taleRu'}[ln[0]]]=ln[3:]
sets={};
for ln in open('src/h_sets.txt'):
  ln=ln.rstrip('\n')
  if ln[:1]=='#':
    k,en,ru,o,bk,r=ln[1:].split('|'); cur=sets[k]=dict(owner=en,ownerRu=ru,tier=o,book=bk.split(','),kin=r)
  elif ln[:3]=='E: ':cur['tale']=ln[3:]
  elif ln[:3]=='Р: ':cur['taleRu']=ln[3:]
for ln in open('src/i_brood.txt'):
  k,e,r=ln.rstrip('\n').split('|'); s=next(x for x in sets if k.startswith(x)); slot=k[len(s)+1:].split('_')[0]
  i='brood_'+k; bk={'rot':'the-rot-sets','frost':'the-frost-sets','eclipse':'the-eclipse-sets','skargath':'skargaths-hide'}[sets[s]['tier']]
  kin='brood_%s_%s'%(sets[s]['kin'],slot)
  if kin not in prod: kin='brood_%s_chest'%sets[s]['kin']
  rec[i]=dict(id=i,origin='brood',era='forty',thread='hunters',book=[bk],rel=[kin],set=s,line='=',tale=e,taleRu=r)
rec['brood_skargaths_hide_weapon_mage']['line']='Cut from a horn. It is thirsty, not hot.'
rec['brood_skargaths_hide_weapon_mage']['lineRu']='Вырезан из рога. Он не горячий, он хочет пить.'
# the 66
T={'перчатки':'gloves','оружие':'weapon','реликвия':'relic','щит':'accessory','нагрудник':'chest','кольцо':'ring','ожерелье':'necklace','амулет':'amulet','шлем':'helmet','пояс':'belt','поножи':'legs','сапоги':'boots'}
LV={'training_camp':[1]*10,'desecrated_catacombs':[10]*10,'volcanic_forge':[20]*10}
for k,l in dict(fungal_grotto=30,scorched_mines=35,frozen_abyss=40,clockwork_citadel=42,realm_of_light=45).items(): LV[k]=[l+i//2 for i in range(10)]
LV['shadow_realm']=LV['infernal_throne']=[50]*10
W=dict(str=1,agi=1,int=1,vit=.8,end=.7,wis=.7,luk=.5,cha=.3)
pw=lambda s:sum(W[k]*v for k,v in s.items())
slug=lambda n:'fallen_'+re.sub(r'[^a-z0-9]+','_',n.lower().replace("'",'').replace('’','')).strip('_')
# trait/stat theme
S='''practice_wraps str end|gnawed_signet agi luk cha|tongmasters_mitts end vit str|sporeproof_mask vit wis end|capsplitter str vit end crush|twin_knot vit end agi|toadproof_greaves vit end str|bandage_of_the_grove vit wis end|stewmasters_ladle int wis vit poison|three_collars str vit agi|listening_stone int wis luk|barkhide_mantle vit end str|canary_charm wis luk agi|slagproof_boots end vit str|shift_whistle str end cha|carapace_buckler end vit str|stokers_gauntlets str end vit|whelphide_jerkin agi vit luk|glassbreaker str end vit crush|last_waltz int cha luk|pressure_girdle vit str end|lamplighters_ring wis int luk|packfrost_boots agi vit end|trollgrip str vit end|sentinels_visor vit end wis|crows_nest_glass agi luk wis|facet_ward wis vit luk|rimescale_mail vit end agi|ninth_candle wis int vit|tuskbreaker str vit end chill|loose_screw agi luk int|winding_key agi end luk|piston_fists str end vit|dancing_shoes agi luk cha|grounding_chain int wis end|boilerplate vit end str|clockwork_wingblade agi str luk bleed|rejection_stamp wis cha end|gatehouse_greaves end vit str|candlecap int wis luk|returned_arrow agi luk str keen|tamers_collar str cha vit|ashen_beads wis int vit|gilded_grips agi luk cha|sixth_feather vit wis luk|prismscale_leggings agi vit luk|shroud_of_thin_light int wis vit|noonhammer str vit end burn|nightlight wis vit int|softstep_boots agi luk end|lightless_gloves agi luk wis|your_own_helm str end vit|sunless_fang agi luk str poison|unlit_grimoire int wis luk|chain_of_seven_fears vit str end|oblivion_mail agi vit end|nothings_stride end vit wis|thousand_bite_boots vit end str|two_lead_leash str vit end|burnt_favour int cha luk|hellforged_grips str vit end|traitors_banner_spear str agi luk bleed|empty_reliquary int wis luk|scorchscale_plate vit str end|fallen_halo wis int vit|last_door_key end vit wis'''
TH={'fallen_'+x.split()[0]:x.split()[1:] for x in S.split('|')}
curve={}
for i in prod.values():
  if i['rarity']=='legendary' and not i['catalog_id'].startswith(('brood','trophy')) and i['item_type']!='consumable':
    curve.setdefault(i['item_type'],[]).append((i['item_level'],pw(i['base_stats'])))
curve['weapon'].append((30,66)); 
def leg(t,l):
  pts={}
  for a,b_ in curve[t]: pts.setdefault(a,[]).append(b_)
  pts=sorted((a,sum(v)/len(v)) for a,v in pts.items())
  # least squares line
  n=len(pts); mx=sum(p[0] for p in pts)/n; my=sum(p[1] for p in pts)/n
  k=sum((p[0]-mx)*(p[1]-my) for p in pts)/max(1e-9,sum((p[0]-mx)**2 for p in pts))
  if n==1:k=my/mx
  return my+k*(l-mx)
new=[];loot={}
dn={'training_camp':1}
for d,rows in B.items():
  for fl,r in enumerate(rows,1):
    boss,name,ty,ra,ch,img,who,story=r
    ex=[i for i in prod.values() if i['item_name']==name]
    if name=='Titanbind': ex=[prod['belt_titanbind']]
    if img.startswith('N:'):
      cid=slug(name); t=T[ty]; l=LV[d][fl-1]; th=TH[cid]; st=[x for x in th if x in W]; tr=[x for x in th if x not in W]
      if l<30: P={'uncommon':3.0,'rare':0}.get(ra) or {'ring':9.5,'gloves':15.5}[t]
      else: P=leg(t,l)*({'rare':.60,'epic':.72} if t=='weapon' else {'rare':.54,'epic':.68})[ra]
      fr=[.6,.4] if len(st)==2 else [.55,.28,.17]
      stats={s:max(1,round(P*f/W[s])) if W[s]>.5 else max(1,round(P*f)) for s,f in zip(st,fr)}
      # luk/cha are cheap: keep numbers readable, top up the main stat
      stats[st[0]]=max(1,round((P-sum(W[s]*stats[s] for s in st[1:]))/W[st[0]])) if W[st[0]]>=.5 else stats[st[0]]
      if W[st[0]]<=.5: 
        s=st[1]; stats[s]=max(1,round((P-sum(W[x]*stats[x] for x in st if x!=s))/W[s]))
      sell={'uncommon':25}.get(ra) if l<10 else (300 if l==10 else 560 if l==20 else (400+10*l if ra=='rare' else 600+20*l))
      new.append(dict(catalogId=cid,name=name,type=t,rarity=ra,level=l,stats=stats,power=round(pw(stats),1),sellPrice=sell,imageKey=cid,description=rec[cid]['line'],trait=tr[0] if tr else None,dungeon=d,floor=fl))
    else:
      assert ex,name
      cid=max(ex,key=lambda i:(i['catalog_id'].startswith('trophy'),i['item_level']))['catalog_id']
    loot.setdefault(d,[]).append(dict(floor=fl,catalogId=cid,chance=ch,boss=boss,who=who))
    rec[cid].update(dungeon=d,floor=fl,boss=boss,who=who)
allids=set(prod)|{n['catalogId'] for n in new}
err=[]
if set(rec)!=allids: err.append(('ids',set(rec)^allids))
if len(new)!=66: err.append(('new',len(new)))
for i,r in rec.items():
  for x in r['rel']:
    if x not in allids: err.append((i,'rel',x))
  for x in r['book']:
    if x not in book: err.append((i,'book',x))
  for k in('tale','taleRu'):
    if not r.get(k): err.append((i,'no',k))
  L=r['line']
  if L!='=' and len(L)>95: err.append((i,'long line',len(L)))
  if len(r['tale'])>430: err.append((i,'long tale',len(r['tale'])))
  if 'Hexar' in r['tale'] or 'Хексар' in r['taleRu']: err.append((i,'name'))
  if '—' in r['tale']+r['taleRu']: err.append((i,'dash'))
  if re.search(r'\bgods?\b',r['tale'],re.I): print('god?',i,r['tale'][:0]+re.search(r'.{30,60}\bgods?\b.{0,40}|.*',r['tale'],re.I).group(0)[:120])
ac=['acc_magic_orb','wpn_void_scepter','relic_orb_of_ages','wpn_crystalcore_staff','wpn_captive_comet','wpn_astral_codex','wpn_starfall_codex','neck_starbound_chain']
print(''.join(rec[a]['tale'][0] for a in ac))
print(len(rec),'ERR',len(err)); [print(e) for e in err]
if err: raise SystemExit(1)
if __name__=='__main__':
  # power sanity vs brood of the same tier
  for n in new:
    if n['level']>=30: 
      br=[pw(i['base_stats']) for i in prod.values() if i['catalog_id'].startswith('brood') and i['item_type']==n['type'] and i['item_level']<=n['level']]
      br=[pw(i['base_stats']) for i in prod.values() if i['catalog_id'].startswith('brood') and i['item_type']==n['type'] and i['item_level']==max(x for x in(30,40,50) if x<=n['level'])]
      fl_=' !!' if br and n['power']>min(br) else ''
    else: fl_=''
    print(n['catalogId'][7:],n['type'],n['rarity'][:4],n['level'],n['stats'],n['power'],n['sellPrice'],n['trait'] or '',fl_)
  js=lambda s:"'"+s.replace("'","\\'")+"'"
  lore={}
  for i,r in rec.items():
    L=r['line'] if r['line']!='=' else prod[i]['description']
    lore[i]=dict(line=L,tale=r['tale'],lineRu=r.get('lineRu'),taleRu=r['taleRu'],origin=r['origin'],era=r['era'],thread=r['thread'],book=r['book'],rel=r['rel'])
    for k in('set','dungeon','floor','who'):
      if r.get(k) and k!='who': lore[i][k]=r[k]
    lore[i]={k:v for k,v in lore[i].items() if v is not None}
  used={x for r in rec.values() for x in r['book']}
  json.dump(dict(items=lore,sets=sets,book={k:book[k] for k in sorted(used)}),open('../../backend/src/lib/game/item-lore.json','w'),ensure_ascii=False,indent=1)
  o=open('fallen-hundred.head.ts').read(); last=None
  for n in new:
    if n['dungeon']!=last: o+=f"  // {n['dungeon']}\n"; last=n['dungeon']
    st=', '.join(f'{k}: {v}' for k,v in n['stats'].items())
    o+=f"  {{ catalogId: '{n['catalogId']}', name: {js(n['name'])}, type: '{n['type']}', rarity: '{n['rarity']}', level: {n['level']}, stats: {{ {st} }}, sellPrice: {n['sellPrice']}, imageKey: '{n['imageKey']}', description: {js(n['description'])} }},\n"
  o+="]\n\nconst drop = (floor: number, catalogId: string, chance: number): BossDrop => ({ floor, catalogId, chance })\n\nexport const FALLEN_LOOT: Record<string, BossDrop[]> = {\n"
  for k,l in loot.items():
    o+=f'  {k}: [\n'
    for x in l:
      o+=f"    drop({x['floor']}, '{x['catalogId']}', {x['chance']}),\n"
      if x['catalogId']=='trophy_mage_wand': o+="    drop(6, 'trophy_arcane_scroll', 5),\n"
    o+='  ],\n'
  open('../../backend/src/lib/game/fallen-hundred.ts','w').write(o+'}\n')

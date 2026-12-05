#!/usr/bin/env python3
"""Trogdor-pack concepts built from the REAL 2.0.8 textures in KeepersWarCommand/Media (converted to PNG at build time).
Layout/hierarchy are KWC 3.0 concepts; the art is the shipped Trogdor art. Not in-game screenshots."""
import os,glob,sys
from PIL import Image
sys.argv=[sys.argv[0]]
from build_concepts import CSS,rc as _rc_text
# Concept-only stand-in for the client's round race faces (raceicon128-<race>-<sex> atlas). Original simple busts.
_SK={'Hu':('#e2b494','#5a3a22','',0),'Dw':('#d9a07a','#c0502a','beard',0),'Gn':('#ecc0a2','#9fd0f0','small',0),'NE':('#8d7cc4','#2fb59a','ears',0),
     'Or':('#6d9d4c','#1a1a1a','tusk',0),'Ud':('#a3b093','#2a2a2a','hollow',0),'Ta':('#8a5a3a','#3a2412','horns',0),'Tr':('#4f86a6','#e07a1f','tusk2',0)}
def rc(race,cls,col,size=''):
    skin,hair,feat,_=_SK.get(race,('#b3a58a','#333','',0))
    f=''
    if feat=='horns': f='<path d="M9 11 Q3 6 7 2 Q9 7 13 9Z M31 11 Q37 6 33 2 Q31 7 27 9Z" fill="#e8dcc0"/>'
    if feat in('ears',): f='<path d="M10 20 L0 12 L11 15Z M30 20 L40 12 L29 15Z" fill="%s"/>'%skin
    if feat=='tusk': f='<path d="M14 27 L13 21 L16 25Z M26 27 L27 21 L24 25Z" fill="#f4efd8"/>'
    if feat=='tusk2': f='<path d="M13 28 L11 21 L16 25Z M27 28 L29 21 L24 25Z" fill="#f4efd8"/><path d="M18 3 L22 3 L24 12 L16 12Z" fill="%s"/>'%hair
    beard='<path d="M12 24 Q20 40 28 24 Q20 30 12 24Z" fill="%s"/>'%hair if feat=='beard' else ''
    hollow='<circle cx="16" cy="19" r="2.2" fill="#111"/><circle cx="24" cy="19" r="2.2" fill="#111"/>' if feat=='hollow' else '<circle cx="16" cy="19" r="1.4" fill="#222"/><circle cx="24" cy="19" r="1.4" fill="#222"/>'
    head=18 if feat=='small' else 20
    svg=(f'<svg viewBox="0 0 40 40"><path d="M2 40 Q4 29 20 29 Q36 29 38 40Z" fill="#3a2e22"/>{f}'
         f'<ellipse cx="20" cy="19" rx="{head*0.55:.1f}" ry="{head*0.62:.1f}" fill="{skin}"/>'
         f'<path d="M9 17 Q10 5 20 5 Q30 5 31 17 Q26 10 20 10 Q14 10 9 17Z" fill="{hair}"/>{hollow}{beard}</svg>')
    return f'<span class="rc {size}">{svg}<u style="background:{col}">{cls}</u></span>'
HERE=os.path.dirname(os.path.abspath(__file__));ASSETS=os.path.join(HERE,'trogdor-assets')
SRC=os.path.join(HERE,'..','..','..','KeepersWarCommand','Media','WarRoomClassic')
os.makedirs(ASSETS,exist_ok=True)
for f in glob.glob(SRC+'/*.tga')+glob.glob(SRC+'/WorldPvP/*.tga'):
    Image.open(f).convert('RGBA').save(os.path.join(ASSETS,os.path.basename(f)[:-4]+'.png'))
A=lambda n:'trogdor-assets/'+n+'.png'
NEUTRAL=os.environ.get('NEUTRAL')=='1'
T=CSS+"""
.win{background:#070707}.win:before,.win:after{display:none}
.corner{position:absolute;width:56px;height:56px;z-index:7;background-size:100%% 100%%}
.plate{height:64px;padding:0 74px;border:0;background:none;border-image:url(%s) 0 140 0 140 fill/0 70px 0 70px stretch;box-shadow:none}
.plate .pc{display:none}.plate .x{display:none}
.plate.bnt{border-image-source:url(%s)}
.nav.on{background:url(%s) 0 0/100%% 100%% no-repeat;border:0;padding:9px 10px}
.nav i{border:0;background:center/contain no-repeat;width:20px;height:20px;border-radius:0}
.tier{border:0;background:var(--rowimg) 0 0/100%% 100%% no-repeat;height:54px}.tier:after{display:none}.tier.t1{height:62px}
.row.sel{background:url(%s) 0 0/100%% 100%% no-repeat}
.wood{background:url(%s) 0 0/100%% 100%%;border:0;height:30px;color:#2a1a08}
.pill.on{background:url(%s) 0 0/100%% 100%% no-repeat;border:0;padding:5px 14px;color:#fff}
.btn{background:url(%s) 0 0/100%% 100%% no-repeat;border:0;padding:8px 18px}
.btn.sec{background:url(%s) 0 0/100%% 100%% no-repeat;color:var(--parch)}
.tag{font-size:9px;color:var(--c);letter-spacing:.06em}
.pf{position:relative;width:104px;height:104px;margin:0 auto}.pf img{position:absolute;inset:0;width:100%%;height:100%%}.pf .rc{position:absolute;left:24px;top:30px}
.crest.tab{background:url(%s) center/62%% no-repeat,var(--bc,#8a1d18)}.crest.tab:after{content:none}
""" % (A('Header_Leaderboards'),A('Header_Bounty'),A('ClassicNavActive'),A('RowSelected'),A('ClassicTableHeader'),A('Tab_Selected'),A('ConceptPrimaryNormal'),A('ConceptSecondaryNormal'),A('Crest_SmallMark'))
if NEUTRAL:
    T=CSS+'''
.corner,.pf img{display:none}.plate{height:58px;border:1px solid #2F1E00;background:linear-gradient(90deg,#1a1411,#0d0b0a)}
.nav i{display:none}.wood{background:#A67846;color:#2a1a08;height:30px;border:0}
.win:before,.win:after{display:none}.pf{width:78px;height:78px}.pf .rc{left:8px!important;top:8px!important;transform:scale(1.15)}
.crest.tab{background:linear-gradient(135deg,#3b3b3b 50%,#7a1d12 50%)}.crest.tab:after{content:none}
.tier{background:var(--flat)!important;border:1px solid var(--edge);border-radius:2px}.tier:after{display:none}
'''
T+='.rc svg{width:100%;height:100%;border-radius:50%}.rc{font-size:0}'
ICON={'Dashboard':'Nav_Dashboard','Leaderboards':'Nav_Leaderboards','World PvP':'Nav_Operations','Bounty Board':'Nav_Bounty','Calls to Arms':'Nav_CTA','Guild Records':'Nav_Services','Guild Hall':'Nav_Services','Faction War Board':'Nav_Leaderboards','Tactical Map':'Nav_Sync','Alerts':'Nav_Alerts','Settings':'Nav_Settings'}
NAV=[('War Room',['Dashboard','Leaderboards','World PvP','Bounty Board','Calls to Arms','Guild Records']),('Guild Support',['Guild Hall','Tactical Map']),('Faction (opt-in)',['Faction War Board']),('Advanced',['Alerts','Settings'])]
def nav(active):
    h=''
    for g,items in NAV:
        h+=f'<div class="grp">{g.upper()}</div>'
        for n in items:
            b='<em>21</em>' if n=='Bounty Board' else ''
            h+=f'<div class="nav {"on" if n==active else ""}"><i style="background-image:url({A(ICON[n])})"></i>{n}{b}</div>'
    return h
def shell(sid,active,title,sub,body,plate_cls=''):
    corners=''.join(f'<i class="corner" style="{p};background-image:url({A("ConceptCorner"+k)})"></i>' for k,p in [('TL','left:-6px;top:-6px'),('TR','right:-6px;top:-6px'),('BL','left:-6px;bottom:-6px'),('BR','right:-6px;bottom:-6px')])
    return f'''<section class="screen" id="{sid}"><div class="win" style="overflow:visible">{corners}<div class="left"><div class="brand"><div class="crest tab" style="--bc:#7a1d12"></div><div><small>{'Your Guild' if NEUTRAL else 'Keepers of Trogdor'}</small><b>War Room</b></div></div>{nav(active)}<div class="help">/kt help</div></div><div class="right"><div class="plate {plate_cls}"><div><h1>{title}</h1><p>{sub}</p></div></div>{body}</div></div><div class="wm">CONCEPT · {'NEUTRAL DEFAULT (ANY GUILD, NO TROGDOR ART)' if NEUTRAL else 'TROGDOR ART PACK = REAL 2.0.8 TEXTURES'} · NOT AN IN-GAME SCREENSHOT</div></section>'''
W=('W','#C79C6E');M=('M','#69CCF0');D=('D','#FF7D0A');SH=('S','#0070DE');R=('R','#FFF569');WL=('Wl','#9482C9')
rows=[(1,'Gorehowl',(14,'High Warlord'),'12,480','Or',W,'Legendary','#ffc83d'),(2,'Frostwyrm',(13,'Warlord'),'9,114','Tr',M,'Epic','#b07cff'),(3,'Thornclaw',(12,'General'),'8,702','Ta',D,'Epic','#b07cff'),(4,'Lightbrand',(10,'Champion'),'2,310','Ta',SH,'Elite','#6fb4ff'),(5,'Deathmark',(9,'Centurion'),'2,044','Or',WL,'Elite','#6fb4ff'),(6,'Shadowstep',(5,'First Sergeant'),'1,320','Ud',R,'Standard','#b3a58a'),(7,'Stormcall',(3,'Sergeant'),'1,102','Or',SH,'Standard','#b3a58a'),(8,'Hexweaver',(0,'Unranked'),'998','Ud',WL,'Standard','#b3a58a')]
FLAT={'Legendary':('linear-gradient(90deg,#4a1a10,#1a0e0b)','#a8741f'),'Epic':('linear-gradient(90deg,#2e1a44,#140f1a)','#5a3a80'),'Elite':('linear-gradient(90deg,#14304a,#0e141a)','#2d5f8c'),'Standard':('#252221','#3a332e')}
def lrow(r,n,rk,v,race,cl,tier,c):
    h=62 if r==1 else 54 if r<6 else 46
    emb=(f'<b style="width:34px;color:{c};text-align:center;font-size:15px">#{r}</b>' if NEUTRAL else f'<img src="{A("Emblem_"+tier)}" style="width:34px;height:34px">') if r<6 else f'<b style="width:34px;color:var(--t2);text-align:center">#{r}</b>'
    return f'<div class="tier" style="--rowimg:url({A("Row_"+tier)});--flat:{FLAT[tier][0]};--edge:{FLAT[tier][1]};height:{h}px"><div>{emb}{rc(race,cl[0],cl[1],"m")}<div><span class="ser" style="font-size:{16 if r==1 else 13}px">{n}</span><small class="tag" style="--c:{c}"><span class="rk">{rk[0]}</span>{rk[1]}</small></div><span class="num ser" style="font-size:{23 if r==1 else 17}px">{v}</span></div></div>'
lb=''.join(lrow(*r) for r in rows)
S=[]
S.append(shell('s01','Leaderboards','Leaderboards','Honorable kills by guildmate — world PvP first.',f'''
<div style="display:flex;gap:8px;align-items:center"><span class="pill on">⚔ World PvP</span><span class="pill">Battlegrounds</span><span class="pill">Lifetime HKs</span><span class="pill" style="margin-left:auto">🔍 Find a guildmate</span><span class="pill">Show my rank</span><span class="btn">Refresh my stats</span></div>
<div style="display:flex;gap:10px;flex:1;min-height:0"><div style="flex:1.75;display:flex;flex-direction:column"><div class="wood">WORLD PVP HONORABLE KILLS · BGs EXCLUDED<span class="r">1–8 / 111</span><span class="nv">‹</span><span class="nv">›</span></div><div class="list" style="flex:1;overflow:hidden">{lb}</div></div>
<div class="card" style="flex:1"><h3>GOREHOWL</h3><div style="display:flex;gap:12px;align-items:center"><div class="pf"><img src="{A('Bounty_Legendary')}">{rc('Or','W','#C79C6E','l')}</div><div><div class="ser" style="font-size:15px">Orc Warrior · 60</div><div class="sub"><span class="rk">14</span>High Warlord · #1 of 111</div></div></div>
<div class="grid" style="grid-template-columns:repeat(3,1fr);margin:8px 0;gap:6px;text-align:center"><div><div class="stat" style="font-size:16px">12,480</div><div class="sub">WORLD HK</div></div><div><div class="stat" style="font-size:16px">+210</div><div class="sub">THIS WEEK</div></div><div><div class="stat" style="font-size:16px">#1</div><div class="sub">OF 111</div></div></div>
<div class="bar"><i style="width:92%"></i></div><div class="sub" style="margin:3px 0 8px">520 HK to next title</div><div class="tl"><div><b>2m</b> killed Jainax</div><div><b>3h</b> fell to Arthasx</div></div><div style="margin-top:6px"><span class="btn">Post bounty</span> <span class="btn sec">Watch</span></div></div></div>
'''))
def poster(n,cls,z,g,r,tier,race,cl,col,stamp='ACTIVE',k='',sel=False):
    o='outline:2px solid var(--gold);outline-offset:3px;' if sel else ''
    ic=rc(race,cl,col,"l").replace("<span class=",'<span style="left:15px;top:20px" class=',1)
    fr=A("Bounty_"+tier)
    return (f'<div class="poster" style="--r:{r}deg;{o}height:196px"><i class="pin"></i><div class="w">WANTED</div>'
            f'<div class="pf" style="width:78px;height:78px;margin-top:-4px"><img src="{fr}">{ic}</div>'
            f'<div class="nm">{n}</div><div class="sm">{cls}</div><div class="sm">{z}</div><div class="rw">{g}</div><span class="st {k}">{stamp}</span></div>')
P=''.join([poster('Arthasx','Human Warrior · 60 · R9','Hillsbrad · 4m','500g',-2,'Legendary','Hu','W','#C79C6E',sel=True),poster('Sylwind','Night Elf Rogue · 58','Arathi · 1h','250g',1.5,'Epic','NE','R','#FFF569'),poster('Jainax','Human Mage · 60','STV · 3h','120g',-1,'Epic','Hu','M','#69CCF0','CLAIMED','cl'),poster('Brakka','Dwarf Hunter · 57','Arathi · 5h','90g',1,'Standard','Dw','H','#ABD473'),poster('Mordain','Dwarf Priest · 60','Barrens · 1d','60g',-1.5,'Standard','Dw','P','#FFFFFF'),poster('Momo','Night Elf Druid · 60','Badlands · 13m','—',2,'Standard','NE','D','#FF7D0A')])
S.append(shell('s02','Bounty Board','Bounty Board','Mark enemies, report sightings, claim the kill.',plate_cls='bnt',body=f'''
<div style="display:flex;gap:8px;align-items:center"><span class="pill">🔍 Search targets or zones</span><span class="pill on">Active</span><span class="pill">Closed</span><span class="pill">All</span><span class="pill on" style="margin-left:12px">▦ Board</span><span class="pill">☰ List</span><span class="btn" style="margin-left:auto">New bounty</span></div>
<div style="display:flex;gap:12px;flex:1;min-height:0"><div style="flex:1.45;display:flex;flex-direction:column"><div class="wood">ACTIVE BOUNTIES · SORT: REWARD ▾<span class="r">1–6 / 21</span><span class="nv">‹</span><span class="nv">›</span></div><div style="display:grid;grid-template-columns:repeat(3,142px);gap:14px 12px;padding:10px 8px;background:var(--panel);border:1px solid #3a2c1a;flex:1;align-content:start;justify-content:center;overflow:hidden">{P}</div></div>
<div class="card" style="flex:1"><h3>ARTHASX — WANTED</h3><div class="sub" style="margin-bottom:6px">Posted by Vol · "camps our flight path"</div><div class="tl"><div><b>4m</b> Seen @ Hillsbrad (Vol)</div><div><b>1h</b> Seen @ Arathi (Gromma)</div></div>
<div style="margin:6px 0"><b class="ser">Pot: 500g · 4 guildmates</b> <span class="pill">honor system</span></div><div class="tl" style="margin-bottom:6px"><div><b>250g</b> Vol (poster)</div><div><b>150g</b> Thrall</div><div><b>70g</b> Gromma</div><div><b>30g</b> You</div></div><div class="sub">Pledged → Claimed → Confirmed → Paid → Received</div>
<div style="margin-top:8px"><span class="btn">Report sighting</span> <span class="btn sec">Add to the pot</span></div><div class="sub" style="margin-top:6px">Frame tier by pot: Legendary ≥500g · Epic ≥100g · Standard. Evidence: self-reported.</div></div></div>'''))
S.append(shell('s03','Dashboard','Dashboard','The state of the war at a glance.',f'''
<div class="grid" style="grid-template-columns:1.5fr 1fr"><div class="card" style="border-color:var(--gold2);background:linear-gradient(#3a1210,#0e0c0b)"><h3 style="color:#ff9a8a">⚑ ACTIVE CALL TO ARMS — URGENT</h3><div class="ser" style="font-size:19px">Defend Tarren Mill</div><div class="sub" style="margin:3px 0 8px">Commander Gromma · 9 responded · 4 min ago</div><span class="btn">Join the Fight</span> <span class="btn sec">Details</span></div>
<div class="card"><h3>YOUR STANDING</h3><div style="display:flex;gap:16px;align-items:center"><img src="{A('Emblem_Elite')}" style="width:52px"><div><div class="stat">#4</div><div class="sub">World PvP rank · <span class="rk">10</span>Champion</div></div><div><div class="stat" style="font-size:19px">2,310</div><div class="sub">World HK <span class="up">▲37 wk</span></div></div></div></div></div>
<div class="grid" style="grid-template-columns:1.6fr 1fr;flex:1;min-height:0;overflow:hidden"><div class="card"><h3>TOP BOUNTIES</h3><div style="display:flex;gap:8px;padding-top:4px;transform:scale(.9);transform-origin:0 0">{poster('Arthasx','Human Warrior · 60','Hillsbrad · 4m','500g',-2,'Legendary','Hu','W','#C79C6E')}{poster('Sylwind','Night Elf Rogue · 58','Arathi · 1h','250g',1.5,'Epic','NE','R','#FFF569')}{poster('Jainax','Human Mage · 60','STV · 3h','120g',-1,'Epic','Hu','M','#69CCF0','CLAIMED','cl')}{poster('Brakka','Dwarf Hunter · 57','Arathi · 5h','90g',1,'Standard','Dw','H','#ABD473')}</div><div class="sub" style="margin-top:8px">+4 more · <b style="color:var(--gold)">Open Bounty Board →</b></div></div>
<div class="card"><h3>WAR LOG</h3><div class="tl"><div><b>Thrall</b> killed Jainax @ STV</div><div><b>Gromma</b> opened Call to Arms</div><div><b>Vol</b> spotted Sylwind @ Hillsbrad</div><div><b>Bob</b> fell to Arthasx @ Arathi</div><div><b>Pledge</b> 250g on Sylwind</div><div><b>Thrall</b> confirmed kill on Jainax</div></div></div></div>'''))

def frow(rank,name,sub,race,cl,val,tag,tier):
    return f'<div class="tier" style="--rowimg:url({A("Row_"+tier)});--flat:{FLAT[tier][0]};--edge:{FLAT[tier][1]};height:50px"><div><b style="width:34px;color:{FLAT[tier][1]};text-align:center">#{rank}</b>{rc(race,cl[0],cl[1],"m")}<div><span class="ser" style="font-size:14px">{name}</span><small class="tag" style="--c:#b3a58a">{sub}</small></div><span class="num ser" style="font-size:16px">{val}</span><small class="tag" style="--c:#e0a030;margin-left:8px;min-width:78px;text-align:right">{tag}</small></div></div>'
FB=''.join([frow(1,'Arthasx','Human Warrior · Sylvana Realm · posted by Vol','Hu',W,'500g','3 guilds · UNVERIFIED','Legendary'),frow(2,'Sylwind','Night Elf Rogue · posted by Gromma','NE',R,'250g','2 guilds · UNVERIFIED','Epic'),frow(3,'Jainax','Human Mage · posted by Thrall','Hu',M,'120g','CLAIMED · unconfirmed','Epic'),frow(4,'Brakka','Dwarf Hunter · posted by Bob','Dw',('H','#ABD473'),'90g','1 guild','Standard'),frow(5,'Mordain','Dwarf Priest · posted by Ash','Dw',('P','#FFFFFF'),'60g','1 guild','Standard')])
S.append(shell('s04','Faction War Board','Faction War Board','Public, opt-in and self-reported. Not guild-private.',f'''
<div style="display:flex;gap:8px;align-items:center"><span class="pill on">Public bounties</span><span class="pill">Weekly World HK</span><span class="pill">Guild standings</span><span class="pill" style="margin-left:auto">Realm: Sylvana · Alliance</span><span class="btn">Post public bounty</span></div>
<div class="card" style="border-color:#E0A030;padding:6px 10px;display:flex;gap:14px;align-items:center"><b style="color:#E0A030">COVERAGE</b><span class="sub" style="margin:0">37 reporters seen this week · 6 guilds · last sync 2m ago · scores and claims are self-reported and unverified · not server-wide</span></div>
<div style="display:flex;gap:10px;flex:1;min-height:0"><div style="flex:1.7;display:flex;flex-direction:column"><div class="wood">PUBLIC BOUNTIES · SORT: POT ▾<span class="r">1–5 / 18</span></div><div class="list" style="flex:1;overflow:hidden">{FB}</div></div>
<div class="card" style="flex:1"><h3>ARTHASX — PUBLIC BOUNTY</h3><div class="sub">Expires in 5d 3h · honor system, no escrow</div><div class="tl" style="margin:8px 0"><div><b>250g</b> Vol (Olympus)</div><div><b>150g</b> Mira (Titan Watch)</div><div><b>100g</b> Dax (Olympus)</div></div><div class="sub">Pledged → Claimed → Confirmed by poster → Paid → Received. Labels only; KWC never moves gold.</div><div style="margin-top:8px"><span class="btn">Pledge</span> <span class="btn sec">Report claim</span> <span class="btn sec">Dispute</span></div></div></div>
<div class="card" style="display:flex;align-items:center;gap:14px;padding:8px 12px"><span class="pill on">Sharing: OFF</span><span class="sub" style="margin:0">Turn on to browse and send. Shares only: target, reward, pledges and your weekly HK. Never your guild's private bounties, positions, Calls to Arms or officer data. Turn off any time.</span></div>'''))
open(os.path.join(HERE,'concepts-'+('neutral' if NEUTRAL else 'trogdor')+'.html'),'w').write('<!DOCTYPE html><html><head><meta charset="utf-8"><title>KWC 3.0 concepts</title><style>'+T+'</style></head><body>'+''.join(S)+'</body></html>')

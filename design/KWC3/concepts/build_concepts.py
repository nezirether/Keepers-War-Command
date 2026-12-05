#!/usr/bin/env python3
"""Generates concepts.html (KWC 3.0 hybrid concepts). Original concepts, not in-game screenshots."""
CSS = r"""
:root{--void:#070707;--panel:#0e0c0b;--raised:#252221;--frame:#2f1e00;--bronze:#8a6a3b;--gold:#f2ca7e;--gold2:#d8a845;--crim:#601f1c;--crimhi:#8c2a25;--crimbtn:#592e28;--wood:#a67846;--wood2:#7d5630;--parch:#e9dcbc;--paper:#d9c79a;--t2:#b3a58a;--t3:#7e735f;--faction:#b8352b;--ok:#5e9b4a;--warn:#e0a030;--danger:#c0392b;--leg:#ffc83d;--epic:#b07cff;--elite:#6fb4ff}
*{box-sizing:border-box;margin:0;padding:0}
body{background:#030303;font:12px/1.35 "DejaVu Sans","Segoe UI",Arial,sans-serif;color:var(--parch)}
.ser{font-family:"DejaVu Serif",Georgia,serif;font-weight:700}
.screen{width:1000px;height:640px;position:relative;overflow:hidden;margin:0 0 20px;background:radial-gradient(ellipse at 20% 10%,#1b3a12 0,#0c1a09 50%,#050805 100%)}
.win{position:absolute;inset:14px;background:var(--void);border:3px solid var(--frame);box-shadow:0 0 0 1px #000,0 0 0 4px #6b4d1a,0 0 0 5px #000,0 10px 30px #000c;display:flex}
.win:before,.win:after{content:"";position:absolute;top:-12px;width:46px;height:20px;background:linear-gradient(#f2ca7e,#a67a30);clip-path:polygon(0 100%,10% 20%,50% 0,90% 20%,100% 100%);z-index:6}
.win:before{left:-8px}.win:after{right:-8px}
.wm{position:absolute;right:20px;bottom:18px;z-index:9;font-size:9px;letter-spacing:.12em;color:#fff9;background:#000a;padding:2px 6px;border:1px solid #fff4}
.left{width:176px;border-right:1px solid #3a2c1a;display:flex;flex-direction:column;background:#0b0908}
.brand{display:flex;gap:8px;align-items:center;padding:12px 12px 10px;border-bottom:1px solid #3a2c1a}
.crest{width:32px;height:38px;flex:none;background:var(--bc,var(--faction));border:2px solid var(--gold);clip-path:polygon(0 0,100% 0,100% 62%,50% 100%,0 62%);box-shadow:inset 0 0 8px #0009}
.brand small{display:block;font-size:9px;letter-spacing:.08em;color:var(--t2);text-transform:uppercase;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;max-width:110px}
.brand b{font:700 17px "DejaVu Serif",serif;color:var(--parch)}
.grp{font-size:9px;letter-spacing:.14em;color:var(--t3);padding:10px 12px 3px}
.nav{margin:0 8px 3px;padding:7px 8px;background:var(--raised);border:1px solid #1a1716;display:flex;gap:8px;align-items:center;color:var(--parch);border-left:3px solid #4a3a28}
.nav i{width:16px;height:16px;border:1px solid var(--bronze);background:#1a1411;display:inline-block;border-radius:2px;flex:none}
.nav.fl{padding:9px 8px}.nav.fl i{border-color:var(--gold)}
.nav.on{background:linear-gradient(#7a2622,#4d1815);border:1px solid var(--gold2);border-left:3px solid var(--gold)}
.nav em{margin-left:auto;font-style:normal;color:var(--gold);font-size:11px}
.help{margin-top:auto;padding:10px 12px;color:var(--t3);font-size:10px}
.right{flex:1;min-width:0;display:flex;flex-direction:column;padding:10px 12px;gap:10px}
.plate{height:52px;flex:none;display:flex;align-items:center;gap:12px;padding:0 12px;border:2px solid var(--bronze);background:linear-gradient(90deg,#1a1411,#2a2018 60%,#1a1411);box-shadow:inset 0 0 0 1px #000}
.plate .pc{width:30px;height:36px;background:var(--bc,var(--faction));border:2px solid var(--gold);clip-path:polygon(0 0,100% 0,100% 62%,50% 100%,0 62%)}
.plate h1{font:700 20px "DejaVu Serif",serif;color:var(--parch);line-height:1.05}.plate p{font-size:10px;color:var(--t2)}
.plate .x{margin-left:auto;width:28px;height:28px;border:2px solid var(--gold);background:#3a1210;color:var(--gold);text-align:center;line-height:24px;font-size:16px}
.plate .art{margin-left:auto;font-size:9px;color:var(--gold2);border:1px dashed var(--gold2);padding:2px 6px}
.pill{display:inline-block;padding:3px 10px;border:1px solid #6b5326;background:#15110e;color:var(--t2);border-radius:2px;font-size:11px}
.pill.on{background:linear-gradient(#8c2a25,#561a17);border-color:var(--gold2);color:#fff}
.pill.o{border-color:var(--warn);color:var(--warn);background:#3a2606}.pill.f{background:var(--faction);color:#fff;border-color:#e57}
.btn{display:inline-block;padding:6px 14px;border:1px solid var(--gold2);background:linear-gradient(#7a2622,#4d1815);color:var(--parch);border-radius:2px;font-weight:700}
.btn.sec{background:#15110e;border-color:#6b5326;color:var(--t2);font-weight:400}
.wood{display:flex;align-items:center;height:26px;padding:0 10px;background:linear-gradient(#b88850,#8f6535);border:1px solid #5a3d1c;color:#2a1a08;font-size:10px;letter-spacing:.08em;font-weight:700;gap:10px}
.wood span.r{margin-left:auto}.wood .nv{background:#1a1411;color:var(--gold);width:18px;height:16px;text-align:center;line-height:15px}
.list{background:var(--panel);border:1px solid #3a2c1a}
.row{display:flex;align-items:center;height:40px;padding:0 10px;gap:10px;border-bottom:1px solid #1e1a17;background:var(--raised)}
.row.alt{background:#1e1b1a}.row.sel{background:var(--crim);border-left:3px solid var(--gold)}
.ci{width:22px;height:22px;border-radius:50%;border:1px solid #000;box-shadow:0 0 0 1px #ffffff33;flex:none}
.num{margin-left:auto;font-variant-numeric:tabular-nums;text-align:right}
.tier{height:46px;border:1px solid #000;border-left:4px solid var(--c);position:relative;overflow:hidden;background:linear-gradient(90deg,var(--a),var(--b) 55%,var(--a))}
.tier:after{content:"";position:absolute;right:50px;top:-6px;width:150px;height:60px;background:radial-gradient(ellipse,var(--c),transparent 70%);opacity:.35}
.tier>div{position:relative;z-index:1;display:flex;align-items:center;gap:10px;height:100%;padding:0 12px}
.tier .crown{width:26px;height:26px;border:2px solid var(--c);border-radius:50%;text-align:center;line-height:22px;color:var(--c);background:#0008;font-size:12px}
.tier.t1{--c:#ffc83d;--a:#3b0b05;--b:#7a1d0e;height:56px}.tier.t2{--c:#b07cff;--a:#1d0830;--b:#3d1766}.tier.t3{--c:#6fb4ff;--a:#0a1a26;--b:#173a55}
.tier small{display:block;font-size:9px;letter-spacing:.06em;color:var(--c)}
.card{background:var(--panel);border:1px solid var(--bronze);padding:10px 12px;box-shadow:inset 0 0 0 1px #000}
.card h3{font:700 12px "DejaVu Serif",serif;color:var(--gold);letter-spacing:.05em;margin-bottom:6px}
.grid{display:grid;gap:10px}.sub{color:var(--t3);font-size:10px}.up{color:var(--ok)}
.stat{font:700 24px "DejaVu Serif",serif}
.tl{border-left:2px solid var(--bronze);margin-left:4px;padding-left:10px}.tl div{margin:0 0 6px;color:var(--t2)}.tl b{color:var(--parch)}
.bar{height:8px;background:#000;border:1px solid #3a2c1a}.bar i{display:block;height:100%;background:linear-gradient(90deg,#8c2a25,var(--gold))}
.poster{width:142px;height:196px;flex:none;background:linear-gradient(#e0cf9f,#c9b27a);color:#2a1d0c;border:2px solid #5a4020;box-shadow:0 4px 10px #000a,inset 0 0 22px #7a5a2a88;padding:7px;text-align:center;position:relative;transform:rotate(var(--r,0deg))}
.poster .w{font:700 17px "DejaVu Serif",serif;letter-spacing:.14em;color:#7a1d12;border-top:2px solid #7a1d12;border-bottom:2px solid #7a1d12;margin-bottom:5px}
.poster .pt{height:70px;margin:3px 14px;border:2px solid #4a3515;background:radial-gradient(circle at 50% 40%,#6b5a42 0 22%,#2f261a 23%)}
.poster .nm{font:700 13px "DejaVu Serif",serif;margin-top:4px}.poster .sm{font-size:9px;color:#4a3a22}.poster .rw{font:700 15px "DejaVu Serif",serif;color:#7a1d12;margin-top:3px}
.poster .st{position:absolute;top:88px;right:-12px;transform:rotate(18deg);background:var(--ok);color:#fff;font-size:9px;padding:1px 6px;font-weight:700}.poster .st.cl{background:var(--warn)}
.poster .pin{position:absolute;top:-5px;left:50%;width:12px;height:12px;border-radius:50%;background:#a22;box-shadow:0 2px 3px #000}
.toast{width:330px;background:linear-gradient(#2a2018,#120e0b);border:2px solid var(--bronze);padding:10px 12px;display:flex;gap:10px;box-shadow:0 6px 16px #000b}
.toast .ic{width:44px;height:44px;border:2px solid var(--gold);background:var(--crim);flex:none;display:flex;align-items:center;justify-content:center;font-size:20px}
.map{position:relative;flex:1;border:1px solid var(--bronze);background:radial-gradient(circle at 40% 55%,#3d4a2c,#2a3320 30%,#141b10 75%);overflow:hidden}
.dot{position:absolute;width:12px;height:12px;border-radius:50%;border:2px solid #000;transform:translate(-50%,-50%)}
.skull{position:absolute;color:#e55;font-size:15px;transform:translate(-50%,-50%)}
.heat{position:absolute;border-radius:50%;background:radial-gradient(circle,#d3341f99,#d3341f00 70%);transform:translate(-50%,-50%)}
.lock{background:repeating-linear-gradient(45deg,#00000033 0 6px,#00000055 6px 12px);border:1px dashed var(--warn);color:var(--warn);padding:8px;text-align:center}
.sw{display:inline-block;width:66px;height:46px;margin:0 6px 6px 0;border:1px solid #555;font-size:9px;padding:3px;font-weight:700;vertical-align:top}
.mono{font-family:"DejaVu Sans Mono",monospace;font-size:10px;color:var(--t2)}
"""
NAV=[('War Room',[('Dashboard',1),('Leaderboards',1),('World PvP',1),('Bounty Board',1),('Calls to Arms',0),('Guild Records',0)]),
     ('Guild Support',[('Guild Hall',0),('Raids',0),('Tactical Map',0)]),('Advanced',[('Alerts',0),('Settings',0)])]
def nav(active,badge=21,officer=False):
    h=''
    groups=NAV if not officer else [('Officer',[('Command Table',1),('Recruitment',1),('Officer Notices',0),('Roster & Ranks',0),('Do-Not-Contact',0)]),('Advanced',[('Settings',0)])]
    for g,items in groups:
        h+=f'<div class="grp">{g.upper()}</div>'
        for n,fl in items:
            b=f'<em>{badge}</em>' if n=='Bounty Board' and not officer else ''
            h+=f'<div class="nav {"fl" if fl else ""} {"on" if n==active else ""}"><i></i>{n}{b}</div>'
    return h
def shell(sid,active,title,sub,body,guild='Olympus',bc=None,officer=False,wm='CONCEPT · NOT IN-GAME',plate_extra='<div class="x">✕</div>',bg=None):
    st=f' style="--bc:{bc}"' if bc else ''
    ob='<div style="padding:0 12px 6px"><span class="pill o">OFFICER · rank 1 (War Council)</span></div>' if officer else ''
    return f'''<section class="screen" id="{sid}"{(' style="background:'+bg+'"') if bg else ''}><div class="win"><div class="left"{st}><div class="brand"><div class="crest"></div><div><small>{guild}</small><b>War Room</b></div></div>{ob}{nav(active,officer=officer)}<div class="help">/kt help</div></div><div class="right"{st}><div class="plate"><div class="pc"></div><div><h1>{title}</h1><p>{sub}</p></div>{plate_extra}</div>{body}</div></div><div class="wm">{wm}</div></section>'''
def poster(n,c,z,g,r,k='',t='ACTIVE',sel=False):
    o='outline:2px solid var(--gold);outline-offset:3px;' if sel else ''
    return f'<div class="poster" style="--r:{r}deg;{o}"><i class="pin"></i><div class="w">WANTED</div><div class="pt"></div><div class="nm">{n}</div><div class="sm">{c}</div><div class="sm">{z}</div><div class="rw">{g}</div><span class="st {k}">{t}</span></div>'
def lb_row(rank,name,sub,val,color,tier,tag):
    cls={1:'t1',2:'t2',3:'t2',4:'t3',5:'t3'}.get(rank)
    if cls: return f'<div class="tier {cls}"><div><span class="crown">♛</span><b class="ser" style="width:22px;color:var(--c)">#{rank}</b><i class="ci" style="background:{color}"></i><div><span class="ser" style="font-size:{15 if rank==1 else 13}px">{name}</span><small>{sub}</small></div><span class="num ser" style="font-size:{22 if rank==1 else 17}px;color:var(--parch)">{val}</span></div></div>'
    return f'<div class="row {"alt" if rank%2 else ""}"><b style="width:30px;color:var(--t2)">#{rank}</b><i class="ci" style="background:{color}"></i><div>{name}<div class="sub">{sub}</div></div><span class="num">{val}</span></div>'
S=[]
# 01 dashboard
S.append(shell('s01','Dashboard','Dashboard','The state of the war at a glance.','''
<div class="grid" style="grid-template-columns:1.5fr 1fr"><div class="card" style="border-color:var(--gold2);background:linear-gradient(#3a1210,#0e0c0b)"><h3 style="color:#ff9a8a">⚑ ACTIVE CALL TO ARMS — URGENT</h3><div class="ser" style="font-size:19px">Defend Tarren Mill</div><div class="sub" style="margin:3px 0 8px">Commander Gromma · 9 responded · 4 min ago</div><span class="btn">Join the Fight</span> <span class="btn sec">Details</span></div>
<div class="card"><h3>YOUR STANDING</h3><div style="display:flex;gap:16px;align-items:end"><div><div class="stat">#4</div><div class="sub">World PvP rank</div></div><div><div class="stat" style="font-size:19px">2,310</div><div class="sub">World HK <span class="up">▲37 wk</span></div></div></div></div></div>
<div class="grid" style="grid-template-columns:1.2fr 1fr;flex:1;min-height:0"><div class="card"><h3>TOP BOUNTIES</h3><div style="display:flex;gap:12px;padding-top:4px">'''+poster('Arthasx','Orc Warrior · 60','Hillsbrad · 4m','500g',-2)+poster('Sylwind','Elf Rogue · 58','Arathi · 1h','250g',1.5)+'''</div><div class="sub" style="margin-top:8px">+4 more · <b style="color:var(--gold)">Open Bounty Board →</b></div></div>
<div class="card"><h3>WAR LOG</h3><div class="tl"><div><b>Thrall</b> killed Jainax @ STV</div><div><b>Gromma</b> opened Call to Arms</div><div><b>Vol</b> spotted Sylwind @ Hillsbrad</div><div><b>Bob</b> fell to Arthasx @ Arathi</div><div><b>Pledge</b> 250g on Sylwind</div></div></div></div>'''))
# 02 leaderboard
rows=[(1,'Gorehowl','WARLORD','12,480','#C79C6E'),(2,'Frostwyrm','WARLORD','9,114','#69CCF0'),(3,'Thornclaw','WARLORD','8,702','#ABD473'),(4,'Lightbrand','WARLORD','2,310','#F58CBA'),(5,'Deathmark','WARLORD','2,044','#C41F3B'),(6,'Shadowstep','Officer · stale 3d','1,320','#FFF569'),(7,'Stormcall','Member','1,102','#0070DE'),(8,'Hexweaver','Member','998','#9482C9')]
lb=''.join(lb_row(r,n,s,v,c,0,0) for r,n,s,v,c in rows)
S.append(shell('s02','Leaderboards','Leaderboards','Honorable kills by guildmate — world PvP first.','''
<div style="display:flex;gap:8px;align-items:center"><span class="pill on">⚔ World PvP</span><span class="pill">Battlegrounds</span><span class="pill">Lifetime HKs</span><span style="margin-left:auto" class="pill">🔍 Find a guildmate</span><span class="pill">Show my rank</span><span class="btn">Refresh my stats</span></div>
<div style="display:flex;gap:10px;flex:1;min-height:0"><div style="flex:1.75;display:flex;flex-direction:column"><div class="wood">WORLD PVP HONORABLE KILLS · BGs EXCLUDED<span class="r">1–8 / 111</span><span class="nv">‹</span><span class="nv">›</span></div><div class="list" style="flex:1;overflow:hidden">'''+lb+'''</div></div>
<div class="card" style="flex:1"><h3>GOREHOWL</h3><div style="display:flex;gap:10px"><div style="width:56px;height:56px;border-radius:50%;border:3px solid var(--leg);background:#C79C6E66"></div><div><div class="ser" style="font-size:15px">Warrior · 60</div><div class="sub">Warlord · #1 of 111</div></div></div>
<div class="grid" style="grid-template-columns:repeat(3,1fr);margin:10px 0;gap:6px;text-align:center"><div><div class="stat" style="font-size:16px">12,480</div><div class="sub">WORLD HK</div></div><div><div class="stat" style="font-size:16px">+210</div><div class="sub">THIS WEEK</div></div><div><div class="stat" style="font-size:16px">#1</div><div class="sub">OF 111</div></div></div>
<div class="bar"><i style="width:92%"></i></div><div class="sub" style="margin:3px 0 8px">520 HK to next title</div><div class="sub">Last seen: Stranglethorn · 2m · Streak 6 · Nemesis Arthasx 9×</div><div class="tl" style="margin-top:8px"><div><b>2m</b> killed Jainax</div><div><b>3h</b> fell to Arthasx</div></div><div style="margin-top:8px"><span class="btn">Post bounty</span> <span class="btn sec">Watch</span></div></div></div>
<div class="sub">Values come from each member's own game statistics. Stale scores are labelled; nothing is estimated. Painted dragon rows = Trogdor art pack; other guilds get faction heraldry rows.</div>'''))
# 03 bounty
S.append(shell('s03','Bounty Board','Bounty Board','Mark enemies, report sightings, claim the kill.','''
<div style="display:flex;gap:8px;align-items:center"><span class="pill">🔍 Search targets or zones</span><span class="pill on">Active</span><span class="pill">Closed</span><span class="pill">All</span><span style="margin-left:12px" class="pill on" >▦ Board</span><span class="pill">☰ List</span><span style="margin-left:auto" class="btn">New bounty</span></div>
<div style="display:flex;gap:12px;flex:1;min-height:0"><div style="flex:1.45;display:flex;flex-direction:column"><div class="wood">ACTIVE BOUNTIES · SORT: REWARD ▾<span class="r">1–6 / 21</span><span class="nv">‹</span><span class="nv">›</span></div><div style="display:grid;grid-template-columns:repeat(3,142px);gap:20px 12px;padding:14px 8px;background:var(--panel);border:1px solid #3a2c1a;flex:1;align-content:start;justify-content:center">'''
+poster('Arthasx','Orc Warrior · 60','Hillsbrad · 4m','500g',-2,sel=True)+poster('Sylwind','Elf Rogue · 58','Arathi · 1h','250g',1.5)+poster('Jainax','Human Mage · 60','STV · 3h','120g',-1,'cl','CLAIMED')+poster('Brakka','Orc Hunter · 57','Arathi · 5h','90g',1)+poster('Mordain','Dwarf Priest · 60','Barrens · 1d','60g',-1.5)+poster('Momo','Cat Druid · 60','Badlands · 13m','—',2)+'''</div></div>
<div class="card" style="flex:1"><h3>ARTHASX — WANTED</h3><div class="sub" style="margin-bottom:6px">Posted by Vol · "camps our flight path"</div><div class="tl"><div><b>4m</b> Seen @ Hillsbrad (Vol)</div><div><b>1h</b> Seen @ Arathi (Gromma)</div></div>
<div style="margin:6px 0"><b class="ser">Pot: 500g · 4 guildmates</b> <span class="pill">honor system</span></div><div class="tl" style="margin-bottom:6px"><div><b>250g</b> Vol (poster)</div><div><b>150g</b> Thrall</div><div><b>70g</b> Gromma</div><div><b>30g</b> You</div></div><div class="sub">Pledged → Claimed → Confirmed → Paid → Received</div>
<div style="margin-top:8px"><span class="btn">Report sighting</span> <span class="btn sec">Add to the pot</span> <span class="btn sec">Claim kill</span></div><div class="sub" style="margin-top:6px">Evidence: self-reported by claimant.</div></div></div>'''))
# 04 dossier
S.append(shell('s04','World PvP','World PvP','Open-world kills, guildmate deaths and enemy scouting.','''
<div style="display:flex;gap:8px"><span class="pill">Leaderboard</span><span class="pill on">Enemies</span><span class="pill">Hot zones</span><span class="pill">Guildmate deaths</span></div>
<div style="display:flex;gap:10px;flex:1;min-height:0"><div style="width:250px;display:flex;flex-direction:column"><div class="wood">ENEMIES<span class="r">1–4</span></div><div class="list" style="flex:1"><div class="row sel"><span style="color:#C41F3B"><b>Arthasx</b></span><span class="num sub">4m ⚑</span></div><div class="row alt"><span style="color:#FFF569">Sylwind</span><span class="num sub">1h ⚑</span></div><div class="row"><span style="color:#69CCF0">Jainax</span><span class="num sub">3h</span></div><div class="row alt"><span style="color:#C79C6E">Brakka</span><span class="num sub">1d</span></div></div></div>
<div class="card" style="flex:1"><div style="display:flex;gap:12px"><div style="width:84px;height:84px;border-radius:50%;border:3px solid var(--gold2);background:radial-gradient(circle at 50% 38%,#6b5a42 0 24%,#2f261a 25%)"></div><div><div class="ser" style="font-size:22px;color:#e06a5a">Arthasx</div><div class="sub">Orc Death Knight · 60 · &lt;Scourge of Eld&gt;</div><div style="margin-top:6px"><span class="pill on">BOUNTY 500g</span> <span class="pill">WATCHED</span></div></div></div>
<div class="grid" style="grid-template-columns:repeat(4,1fr);margin:10px 0"><div class="card"><div class="stat" style="font-size:19px">17</div><div class="sub">Killed us</div></div><div class="card"><div class="stat" style="font-size:19px">5</div><div class="sub">We killed</div></div><div class="card"><div class="stat" style="font-size:19px">-12</div><div class="sub">Revenge</div></div><div class="card"><div class="stat" style="font-size:16px">Hillsbrad</div><div class="sub">Seen 4m</div></div></div>
<div class="tl"><div><b>4m</b> Hillsbrad — spotted by Vol</div><div><b>1h</b> Arathi — killed Bob</div><div><b>1d</b> STV — killed by Thrall</div></div><div style="margin-top:8px"><span class="btn">Post bounty</span> <span class="btn sec">Add note</span> <span class="btn sec">Unwatch</span></div></div></div>'''))
# 05 tactical
S.append(shell('s05','Tactical Map','Tactical Map','Guildmates, deaths and hot zones in the open world.','''
<div style="display:flex;gap:8px"><span class="pill">Eastern Kingdoms ▾</span><span class="pill on">☑ Guildmates</span><span class="pill on">☑ Deaths</span><span class="pill on">☑ Hot zones</span><span class="pill">☐ Sightings</span><span class="pill" style="margin-left:auto">Sharing: ON</span></div>
<div style="display:flex;gap:10px;flex:1;min-height:0"><div class="map"><div class="heat" style="left:42%;top:52%;width:150px;height:150px"></div><div class="heat" style="left:72%;top:30%;width:90px;height:90px"></div><i class="dot" style="left:44%;top:50%;background:#C79C6E"></i><i class="dot" style="left:47%;top:56%;background:#69CCF0"></i><i class="dot" style="left:40%;top:54%;background:#ABD473"></i><i class="dot" style="left:72%;top:32%;background:#F58CBA"></i><i class="skull" style="left:50%;top:47%">☠</i><i class="skull" style="left:68%;top:36%">☠</i><span class="pill" style="position:absolute;left:8px;bottom:8px">Never saved · open world only · stale after 60s</span></div>
<div style="width:200px;display:flex;flex-direction:column"><div class="wood">NEARBY</div><div class="card" style="flex:1"><div class="tl"><div><b style="color:#C79C6E">Gorehowl</b> 12s</div><div><b style="color:#69CCF0">Frostwyrm</b> 20s</div><div><b style="color:#ABD473">Thornclaw</b> 31s</div></div><h3 style="margin-top:8px">HOT ZONES 24h</h3><div class="sub">Hillsbrad 14 · Arathi 6 · STV 4</div></div></div></div>'''))
# 06 alerts
S.append(f'''<section class="screen" id="s06" style="background:linear-gradient(180deg,#3a5a7a,#1d2b1a 70%)"><div style="position:absolute;left:300px;top:60px;width:400px;border:3px solid var(--gold2);background:linear-gradient(#4a1812,#150b09);padding:14px;text-align:center;box-shadow:0 0 30px #c0392baa"><div style="font-size:10px;letter-spacing:.2em;color:#f99">BOUNTY SIGHTING</div><div class="ser" style="font-size:24px;color:var(--gold)">Arthasx — 500g</div><div class="sub" style="color:var(--parch)">Hillsbrad Foothills · reported by Vol</div><div style="margin-top:6px"><span class="btn">Target</span> <span class="btn sec">Dismiss</span></div></div>
<div style="position:absolute;right:20px;top:50px;display:flex;flex-direction:column;gap:10px"><div class="toast"><div class="ic">⚔</div><div><div class="ser" style="color:var(--gold)">Honorable Kill</div><div>You slew Jainax</div><div class="sub">World PvP · #4 on the leaderboard</div></div></div><div class="toast"><div class="ic">⚑</div><div><div class="ser" style="color:var(--gold)">Call to Arms</div><div>Defend Tarren Mill — Gromma</div></div></div><div class="toast" style="opacity:.85"><div class="ic">✉<sup style="background:var(--danger);color:#fff;border-radius:6px;padding:0 3px;font-size:9px">3</sup></div><div><div class="ser" style="color:var(--gold)">Letters held (in combat)</div><div class="sub">Delivered to the ✉ inbox when combat ends</div></div></div></div>
<div class="card" style="position:absolute;left:30px;bottom:40px;width:430px"><h3>ALERT RULES (concept)</h3><div class="sub">Open world only · suppressed in instances, BGs and loading screens · dropped, never queued · HK-only / all-kills · sound preview ▶ · per-alert size, duration, position · presets Everything / Only mine / Quiet</div></div><div class="wm">CONCEPT · NOT IN-GAME</div></section>''')
# 07 kwcc
S.append(shell('s07','Command Table','Command Table','Officer tools. Visible only to authorised ranks.','''
<div class="grid" style="grid-template-columns:repeat(4,1fr)"><div class="card"><div class="stat">14</div><div class="sub">Online</div></div><div class="card"><div class="stat">3</div><div class="sub">Open bounties</div></div><div class="card"><div class="stat">2</div><div class="sub">Rename claims</div></div><div class="card"><div class="stat">5</div><div class="sub">Recruits in cooldown</div></div></div>
<div style="display:flex;gap:10px;flex:1;min-height:0"><div style="flex:1.3;display:flex;flex-direction:column"><div class="wood">PROSPECTS<span class="r">1–3</span></div><div class="list" style="flex:1"><div class="row alt"><span>Kragg</span><span class="sub">Hunter 52</span><span class="pill num">Invited · 6d</span></div><div class="row"><span>Mira</span><span class="sub">Priest 60</span><span class="pill num" style="color:#f88">DNC</span></div><div class="row alt"><span>Tobin</span><span class="sub">Mage 48</span><span class="pill num">New</span></div></div></div>
<div style="flex:1;display:flex;flex-direction:column;gap:10px"><div class="card"><h3>BROADCAST NOTICE</h3><div class="mono" style="border:1px solid #3a2c1a;padding:6px;margin-bottom:6px">Raid night moved to 20:00…</div><span class="btn">Preview</span> <span class="btn sec">Send</span></div><div class="lock">🔒 Schedule Raid — needs the officer rank set by your guild leader<br><span class="sub">Locked states say why. Fails closed.</span></div></div></div>''',officer=True,wm='CONCEPT · NOT IN-GAME · SHIPS IN KWCC ONLY'))
# 08 design system
sw=''.join(f'<i class="sw" style="background:{c};color:{"#000" if l else "#fff"}">{n}<br>{c}</i>' for n,c,l in [('void','#070707',0),('raised','#252221',0),('frame','#2f1e00',0),('crimson sel','#601f1c',0),('crimson hi','#8c2a25',0),('wood','#a67846',1),('gold','#f2ca7e',1),('gold2','#d8a845',1),('parch','#e9dcbc',1),('paper','#d9c79a',1),('legend','#ffc83d',1),('epic','#b07cff',1),('elite','#6fb4ff',1),('ok','#5e9b4a',0),('warn','#e0a030',1)])
S.append(f'''<section class="screen" id="s08"><div class="win" style="flex-direction:column;padding:14px"><div class="ser" style="color:var(--gold);font-size:16px;margin-bottom:8px">KWC 3.0 HYBRID DESIGN SYSTEM · sampled from 2.0.8 in-game screenshots + new layouts</div><div style="display:grid;grid-template-columns:1fr 1fr;gap:14px"><div>{sw}<div class="mono" style="margin-top:6px">Type: MORPHEUS display (titles, numbers of note) · FRIZQT body 12 · caption 10<br>Grid 8px · rows 40/46/56 · list header = wood bar · window 1000×640 min 900×560</div></div>
<div><div style="margin-bottom:8px"><span class="btn">Primary</span> <span class="btn sec">Secondary</span> <span class="pill on">Active tab</span> <span class="pill">Tab</span> <span class="pill o">OFFICER</span></div><div class="wood" style="margin-bottom:8px">WOOD LIST HEADER<span class="r">1–8 / 111</span><span class="nv">‹</span><span class="nv">›</span></div><div class="list" style="margin-bottom:8px"><div class="row sel">Selected row (crimson)</div><div class="row">Row</div><div class="row alt">Alt row</div></div><div class="grid" style="grid-template-columns:1fr 1fr 1fr 1fr"><div class="card"><b>Empty</b><div class="sub">No bounties yet</div></div><div class="card"><b>Loading</b><div class="sub">Waiting for roster</div></div><div class="card"><b style="color:var(--warn)">Stale</b><div class="sub">as of 3d ago</div></div><div class="card"><b style="color:var(--danger)">Locked</b><div class="sub">Officer rank</div></div></div></div></div></div><div class="wm">CONCEPT · NOT IN-GAME</div></section>''')
# 09 brand
def brandcard(g,bc,extra=''): return f'<div class="card" style="--bc:{bc}"><div class="brand" style="border:0;padding:0"><div class="crest"></div><div><small>{g}</small><b>War Room</b></div></div><div class="sub" style="margin-top:6px">{extra}</div></div>'
S.append(f'''<section class="screen" id="s09"><div class="win" style="flex-direction:column;padding:14px;gap:10px"><div class="ser" style="color:var(--gold);font-size:16px">DYNAMIC GUILD BRANDING (same two-line brand block as 2.0.8, driven by the detected guild)</div><div class="grid" style="grid-template-columns:1fr 1fr">{brandcard('Olympus','#b8352b','Horde player → red heraldry. Neutral base art.')}{brandcard('Relentless','#b8352b','Any guild name, same layout.')}{brandcard("Warlord's",'#2f6fd0','Alliance player → blue. Apostrophes kept.')}{brandcard('','#555','Unguilded: "War Room" + banner "Join a guild to unlock guild features".')}</div>
<div class="card" style="border-color:var(--gold2);--bc:#7a1d12"><div class="brand" style="border:0;padding:0"><div class="crest"></div><div><small>Keepers of Trogdor</small><b>War Room</b></div><span class="pill o" style="margin-left:12px">OPTIONAL ART PACK · Trogdor</span></div><div class="sub" style="margin-top:6px">Painted dragon frame corners, dragon leaderboard rows, Trogdor crest, "Warlords of Trogdor" plate and Winter Veil art ship as an opt-in <b>theme pack</b>. Auto-enabled only when the detected guild is "Keepers of Trogdor"; elsewhere default off (Settings → Appearance).</div></div></div><div class="wm">CONCEPT · NOT IN-GAME</div></section>''')
html='<!DOCTYPE html><html><head><meta charset="utf-8"><title>KWC 3.0 hybrid concepts</title><style>'+CSS+'</style></head><body>'+''.join(S)+'</body></html>'
open('concepts.html','w').write(html)

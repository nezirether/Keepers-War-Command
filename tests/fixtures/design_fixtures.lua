-- Sample data shared by the design-framework tests (no real player names).
local F={}
F.leaders={
 {name='Gorehowl',race='Orc',class='WARRIOR',rank=14,value=12480,level=60},
 {name='Frostwyrm',race='Troll',class='MAGE',rank=13,value=9114,level=60},
 {name='Thornclaw',race='Tauren',class='DRUID',rank=12,value=8702,level=60},
 {name='Lightbrand',race='Tauren',class='SHAMAN',rank=10,value=2310,level=58},
 {name='Deathmark',race='Orc',class='WARLOCK',rank=9,value=2044,level=60},
 {name='Shadowstep',race='Undead',class='ROGUE',rank=5,value=1320,level=60},
 {name='Hexweaver',race='Scourge',class='warlock',rank=0,value=998,level=52},
 {name='Mystery',race=nil,class=nil,rank=nil,value=nil},
}
F.bounties={
 {target='Arthasx',race='Human',class='WARRIOR',level=60,zone='Hillsbrad Foothills',seenAge=240,reward='500g',status='active'},
 {target='Sylwind',race='Night Elf',class='ROGUE',level=58,zone='Arathi Highlands',seenAge=3600,reward='250 gold',status='active'},
 {target='Jainax',race='Human',class='MAGE',level=60,zone='Stranglethorn Vale',seenAge=10800,reward='120g',status='claimed'},
 {target='Brakka',race='Dwarf',class='HUNTER',level=57,zone='Arathi Highlands',reward='a mount',status='active'},
 {target='Momo',race='Night Elf',class='DRUID',level=60,zone='Badlands',reward='',status='weird'},
 {target='Unknown Enemy'},
}
return F

-- Original WarRoom3 art registry: empty means flat fallback; a registered file is faction-aware and layered,
-- and the decorative ring never replaces the native portrait.
local H=dofile('tests/harness/wow.lua')
local w=H.World()
w:AddMember({name='Ash Ember',rank=3,guid='Player-1-0000000A'})
local c=w:Client('Ash Ember')
w:LoadAddon(c,'KeepersWarCommand');w:Login(c);w:Advance(1)
local K=c.env.KWC;local D=K.Design
local root=c.env.CreateFrame('Frame',nil,c.env.UIParent)
-- start from an empty registry so the test does not depend on shipped files
for _,t in pairs(D.Art) do for k in pairs(t) do t[k]=nil end end
H.Check('no art registered: keys fall back to nothing',D.ArtPath('frameEdge')==nil and D.ArtPath('portraitRing')==nil)
D.Art.frameEdge.Shared='frame_edge';D.Art.titleBar.Horde='title_bar';D.Art.titleBar.Alliance='title_bar'
H.Check('shared art resolves to the Shared folder',D.ArtPath('frameEdge')==D.WR3Root..'Shared\\frame_edge.tga')
K.TextureLibrary.forced='Horde'
H.Check('faction art wins over Shared',D.ArtPath('titleBar')==D.WR3Root..'Horde\\title_bar.tga')
K.TextureLibrary.forced='Alliance'
H.Check('alliance resolves its own folder',D.ArtPath('titleBar')==D.WR3Root..'Alliance\\title_bar.tga')
H.Check('D.Texture prefers registered art',D.Texture('frameEdge')==D.WR3Root..'Shared\\frame_edge.tga')
local p=D.Widgets.Portrait(root,'m')
p:Set('Orc','WARRIOR','Male')
H.Check('portrait ring hidden with no ring art',not p.artRing:IsShown())
D.Art.portraitRing.Shared='portrait_ring';p:ApplyRingArt()
H.Check('ring layer shows over a still-populated portrait',p.artRing:IsShown() and p.state.race=='Orc')
D.Art.portraitRing.Shared=nil;p:ApplyRingArt()
H.Check('ring hides again without art',not p.artRing:IsShown())
-- three-slice plates
D.Art.buttonPrimary.Shared='button_primary'
local b=D.Widgets.Button(root,'Go',120,'primary',function() end,32)
b.slice:Apply()
H.Check('button slice shows caps and middle and hides the flat plate',b.slice.active and b.slice.l:IsShown() and b.slice.m:IsShown() and b.slice.r:IsShown() and not b.bg:IsShown())
D.Art.buttonPrimary.Shared=nil;b.slice:Apply()
H.Check('button returns to its flat plate without art',not b.slice.active and b.bg:IsShown() and not b.slice.l:IsShown())
D.Art.titleBar.Horde=nil;D.Art.titleBar.Alliance=nil
-- window frame: edge and corner are used together or not at all
do
 local f=c.env.CreateFrame('Frame',nil,c.env.UIParent);f:SetSize(900,600)
 D.Widgets.WindowFrame(f)
 H.Check('no frame art: full flat fallback',f.artApplied==false and f.trim[1]:IsShown() and f.studs[1]:IsShown() and not f.art.edges[1]:IsShown())
 D.Art.frameEdge.Shared='frame_edge';f:ApplyFrameArt()
 H.Check('edge alone does not replace the fallback',f.artApplied==false and f.trim[1]:IsShown() and not f.art.corners[1]:IsShown())
 D.Art.frameCorner.Shared='frame_corner';f:ApplyFrameArt()
 H.Check('edge and corner together replace trim, bevel and studs',f.artApplied==true and not f.trim[1]:IsShown() and not f.studs[1]:IsShown() and f.art.edges[3]:IsShown() and f.art.corners[4]:IsShown())
 D.Art.frameEdge.Shared=nil;D.Art.frameCorner.Shared=nil;f:ApplyFrameArt()
 H.Check('removing either restores the fallback',f.artApplied==false and f.trim[1]:IsShown())
end
H.Check('no Lua errors',#c.errors==0,tostring(c.errors[1]))
os.exit(H.Summary('design_art') and 0 or 1)

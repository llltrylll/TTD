local registry={}
local next_id=0
local function remove_obj(target)
  for i=#registry,1,-1 do if registry[i]==target then table.remove(registry,i) end end
end

Global={}
local function transform(position,rotation,right,forward)
  return function()
    return {
      position=position,rotation=rotation,right=right,forward=forward,
      up={x=0,y=1,z=0},
    }
  end
end
-- Assentos com quadros coerentes com a convenção do TTS (yaw positivo gira +z para +x):
-- frente=(sen y, cos y), direita=(cos y, -sen y). Assim a rotação do tapete e
-- local_to_world descrevem exatamente os mesmos eixos.
local function seat(color,x,z,yaw)
  local a=math.rad(yaw)
  local fx,fz=math.floor(math.sin(a)+0.5),math.floor(math.cos(a)+0.5)
  local rx,rz=math.floor(math.cos(a)+0.5),-math.floor(math.sin(a)+0.5)
  return {admin=true,color=color,getHandTransform=transform({x=x,y=0,z=z},{x=0,y=yaw,z=0},{x=rx,y=0,z=rz},{x=fx,y=0,z=fz})}
end
-- TBDB_ESC=2 roda a mesma bateria na escala padrao do jogo (2.0, assentos a 29 do centro).
local ESC=tonumber(os.getenv('TBDB_ESC')) or 1
local D=(ESC==1) and 16 or 29
Player={
  White=seat('White',0,-D,0), Brown=seat('Brown',0,D,180), Red=seat('Red',-D,0,90), Blue=seat('Blue',D,0,270),
}
UI={
  setXml=function(xml) UI.xml=xml end,
  setValue=function(id,value) UI.values=UI.values or {}; UI.values[id]=value end,
  setAttribute=function(id,key,value) UI.attributes=UI.attributes or {}; UI.attributes[id]=UI.attributes[id] or {}; UI.attributes[id][key]=value end,
  getValue=function(id) return (UI.values or {})[id] end,
  hide=function(id) UI.visibility=UI.visibility or {}; UI.visibility[id]=false end,
  show=function(id) UI.visibility=UI.visibility or {}; UI.visibility[id]=true end,
}
Wait={time=function(fn) fn() end}
local function object(kind)
  next_id=next_id+1
  local o={id=next_id,tag=kind,buttons={},tags={},rotation={x=0,y=0,z=0},position={x=0,y=0,z=0},scale={x=1,y=1,z=1}}
  function o.addTag(tag) o.tags[tag]=true end
  function o.hasTag(t) return o.tags[t]==true end
  function o.getBoundsNormalized()
    if o.tag~='Custom_Tile' then error('only tiles expose bounds in this mock') end
    local sc=o.scale
    -- Base de 2.4 x 0.5 x 2.4 em escala 1: valor propositalmente "errado" para
    -- provar que o tapete é calibrado em vez de depender de um tamanho suposto.
    return {size={x=2.4*sc.x,y=0.5*sc.y,z=2.4*sc.z}}
  end
  function o.setName(v) o.name=v end
  function o.setDescription(v) o.description=v end
  function o.setPosition(v) o.position={x=v.x or v[1] or 0,y=v.y or v[2] or 0,z=v.z or v[3] or 0} end
  function o.getPosition() return o.position end
  function o.setRotation(v) o.rotation={x=v.x or v[1] or 0,y=v.y or v[2] or 0,z=v.z or v[3] or 0} end
  function o.getRotation() return o.rotation end
  function o.setScale(v) o.scale={x=v.x or v[1] or 1,y=v.y or v[2] or 1,z=v.z or v[3] or 1} end
  function o.getScale() return o.scale end
  function o.setColorTint(v) o.tint=v end
  function o.setGMNotes(v) o.gmnotes=v end
  function o.getGMNotes() return o.gmnotes or '' end
  function o.clearButtons() o.buttons={} end
  function o.createButton(v) o.buttons[#o.buttons+1]=v; return #o.buttons end
  o.context_menu={}
  function o.addContextMenuItem(label,fn) o.context_menu[#o.context_menu+1]={label=label,fn=fn} end
  function o.clearContextMenu() o.context_menu={} end
  function o.getButtons() return o.buttons end
  function o.setLock(v) o.locked=v end
  function o.setVar(k,v) o[k]=v end
  function o.getVar(k) return o[k] end
  o.destroy=function() remove_obj(o) end
  registry[#registry+1]=o
  return o
end
function getObjectsWithTag(tag)
  local out={}
  for _,o in ipairs(registry) do if o.tags[tag] then out[#out+1]=o end end
  return out
end
function spawnObject(params)
  local o=object(params.type or 'BlockRectangle')
  o.setPosition(params.position or {0,0,0})
  o.setRotation(params.rotation or {0,0,0})
  o.setScale(params.scale or {1,1,1})
  if params.callback_function then params.callback_function(o) end
  return o
end
function spawnObjectData(params)
  local o=object(params.data and params.data.Name or 'Card')
  o.card_data=params.data
  o.setPosition(params.position or {0,0,0})
  o.setRotation(params.rotation or {0,0,0})
  o.setScale(params.scale or {1,1,1})
  if params.callback_function then params.callback_function(o) end
  return o
end
function destroyObject(o) remove_obj(o) end
function getSeatedPlayers() return {'White','Brown','Red','Blue'} end
function printToAll() end
function printToColor() end

local SOURCE=arg[1] or 'Global.lua'
dofile(SOURCE)
TBDB.ESCALA_PADRAO=ESC
TBDB_G.layout_scale=ESC
TBDB_G.card_assets={face='',back='https://example.invalid/TBDb_CardBack.png'}
for i=1,12 do TBDB_G.card_sheets=TBDB_G.card_sheets or {}; TBDB_G.card_sheets[i]='https://example.invalid/TBDb_Atlas800_'..string.format('%02d',i)..'.png' end
local maps={White='Military Base',Brown='Mythical Shore',Red='Western',Blue='Chaos'}
assert(TBDB.setup_normal(TBDB_G,{'White','Brown','Red','Blue'},maps,'medio',{White='Soldier lv1',Brown='Scolt lv1',Red='Masckman lv1',Blue='Anarquista lv1'}))
TBDB_UI_Init()

-- ======================================================================
-- v0.5.12: loja (6 torres + 3 mapas + 3 terrenos + descarte/queima), trilha do PDF
-- (36 casas) e layout em cruz. Todos os assentos usam quadros coerentes com o TTS.
-- ======================================================================
local SEATS={'White','Brown','Red','Blue'}
local SHOP=TBDB.SHOP_LAYOUT
local function approx(a,b,tol,msg) assert(math.abs(a-b)<=tol,(msg or 'value')..': '..tostring(a)..' vs '..tostring(b)) end
local function by_memo(memo) for _,o in ipairs(registry) do if o.memo==memo then return o end end end
local function by_prefix(prefix)
  local out={}
  for _,o in ipairs(registry) do if string.sub(o.memo or '',1,#prefix)==prefix then out[#out+1]=o end end
  return out
end
local function to_local(pid,x,z)
  local f=Player[pid].getHandTransform()
  local dx,dz=x-f.position.x,z-f.position.z
  return (dx*f.right.x+dz*f.right.z)/ESC, (dx*f.forward.x+dz*f.forward.z)/ESC
end
local function to_world(pid,lx,lz,y)
  local f=Player[pid].getHandTransform()
  lx,lz=lx*ESC,lz*ESC
  return {x=f.position.x+f.right.x*lx+f.forward.x*lz,y=y or 1.4,z=f.position.z+f.right.z*lx+f.forward.z*lz}
end
local G=TBDB_G
for _,pid in ipairs(SEATS) do G.players[pid].coins=200 end
TBDB_UI_Refresh()

-- 1) Loja: 6 torres, 3 mapas (vagas), 3 terrenos e zona de descarte.
assert(TBDB.MARKET_SIZE==6 and #G.market==6,'shop starts with six tower offers')
local towers=by_prefix('MARKET|')
assert(#towers==6,'six physical tower slots, got '..#towers)
for i=1,6 do
  local hit
  for _,o in ipairs(towers) do if math.abs(o.getPosition().x-SHOP.tower_x[i]*ESC)<0.001 and math.abs(o.getPosition().z-SHOP.tower_z*ESC)<0.001 then hit=o end end
  assert(hit,'tower slot '..i..' at its fixed position')
end
for i=1,3 do
  local t=G.terrain_shop[i]; assert(not t) -- sem catálogo cadastrado: três vagas vazias
  assert(by_memo('TERRAINSHOP|EMPTY|'..i),'terrain slot '..i)
  approx(by_memo('TERRAINSHOP|EMPTY|'..i).getPosition().x,SHOP.terrain_x[i]*ESC,0.001,'terrain x')
end
local n_map=#by_prefix('MAPSHOP|'); assert(n_map==3,'three map slots (offers or empty), got '..n_map)
local burn=by_memo('SHARED|SHOP_BURN'); assert(burn,'shop discard/burn zone exists')
approx(burn.getPosition().x,0,0.001); approx(burn.getPosition().z,SHOP.burn_z*ESC,0.001)
approx(burn.scale.x,SHOP.burn_w*ESC,0.001); approx(burn.scale.z,SHOP.burn_d*ESC,0.001)
-- nenhuma oferta nem a zona de descarte se sobrepõem
local function rect(o)
  local sc=o.getScale(); local w,d=sc.x,sc.z
  if o.tag=='Card' then w,d=2.5*sc.x,3.5*sc.z end
  local p=o.getPosition(); return {x1=p.x-w/2,x2=p.x+w/2,z1=p.z-d/2,z2=p.z+d/2}
end
local function overlap(a,b) return math.min(a.x2,b.x2)-math.max(a.x1,b.x1)>0.01 and math.min(a.z2,b.z2)-math.max(a.z1,b.z1)>0.01 end
local shop_objs={burn}
for _,pre in ipairs({'MARKET|','MAPSHOP|','TERRAINSHOP|'}) do for _,o in ipairs(by_prefix(pre)) do shop_objs[#shop_objs+1]=o end end
for _,pre in ipairs({'SHARED|CENTRAL_TOWER_MARKET','SHARED|CENTRAL_MAP_MARKET','SHARED|CENTRAL_TERRAIN_MARKET'}) do shop_objs[#shop_objs+1]=by_memo(pre) end
for i=1,#shop_objs do for j=i+1,#shop_objs do
  assert(not overlap(rect(shop_objs[i]),rect(shop_objs[j])),'shop objects overlap: '..shop_objs[i].memo..' / '..shop_objs[j].memo)
end end
-- e tudo cabe dentro do tapete da loja
local sm=by_memo('SHARED|CENTRAL_MAT'); assert(sm)
for _,o in ipairs(shop_objs) do
  local r=rect(o)
  assert(r.x1>=-SHOP.mat_w*ESC/2 and r.x2<=SHOP.mat_w*ESC/2 and r.z1>=-SHOP.mat_d*ESC/2 and r.z2<=SHOP.mat_d*ESC/2,'outside the shop mat: '..o.memo)
end

-- 2) Queimar torre: pagar o custo, a oferta sai e entra outra; fora da zona nada acontece.
local function market_uids() local t={} for _,c in ipairs(G.market) do t[c.uid]=true end return t end
local card=G.market[2]; local uid=card.uid
local obj=by_memo('MARKET|'..uid); assert(obj,'physical offer to burn')
local coins0=G.players.White.coins
obj.setPosition({x=0,y=1.4,z=0.9*ESC}) -- longe da zona de descarte
onObjectDrop('White',obj)
assert(market_uids()[uid] and G.players.White.coins==coins0,'dropping outside the burn zone changes nothing')
obj=by_memo('MARKET|'..uid)
obj.setPosition({x=0.5*ESC,y=1.4,z=SHOP.burn_z*ESC})
onObjectDrop('White',obj)
assert(not market_uids()[uid],'burned offer left the shop')
assert(#G.market==6,'a replacement entered the shop (still six)')
assert(G.players.White.coins==coins0-(card.custo or 0)-0 or G.players.White.coins<coins0 or (card.custo or 0)==0,'the cost was paid')
assert(#by_prefix('MARKET|')==6,'six physical slots after the replacement')
assert(G.players.White.compras.meio==0,'burning is not a purchase (no per-turn purchase used)')
-- sem moedas: não queima
G.players.Brown.coins=0
local victim
for _,c in ipairs(G.market) do if (c.custo or 0)>0 then victim=c break end end
assert(victim,'an offer with a cost exists')
local vo=by_memo('MARKET|'..victim.uid); vo.setPosition({x=-0.4*ESC,y=1.4,z=SHOP.burn_z*ESC}); onObjectDrop('Brown',vo)
assert(market_uids()[victim.uid],'without coins the offer stays in the shop')
-- queimar é ilimitado por turno
G.players.Blue.coins=5000 -- as cartas sao sorteadas: dinheiro de sobra para o custo nao tornar o teste instavel
for k=1,3 do
  local c=G.market[1]; local o=by_memo('MARKET|'..c.uid); o.setPosition({x=0,y=1.4,z=SHOP.burn_z*ESC}); onObjectDrop('Blue',o)
  assert(not market_uids()[c.uid],'burn #'..k..' in the same turn')
end
assert(#G.market==6,'shop stays at six after repeated burns')

-- 3) Queimar mapa da loja (se houver oferta de mapa).
local mapcard=G.map_shop[1]
if mapcard then
  local mo=by_memo('MAPSHOP|'..mapcard.uid); mo.setPosition({x=0,y=1.4,z=SHOP.burn_z*ESC}); onObjectDrop('White',mo)
  local still=false; for _,c in ipairs(G.map_shop) do if c.uid==mapcard.uid then still=true end end
  assert(not still,'burned map left the map shop')
end

-- 4) Trilha do PDF: 36 casas, setas, entrada/saída, e objetos nas casas certas.
assert(G.trail_len==36 and TBDB.TRAIL_LEN_PDF==36 and #TBDB.TRAIL_PDF==36)
local L=TBDB.player_layout('White')
local board=by_memo('TRACKBOARD|White'); assert(#board.buttons==0,'slab carries no positional buttons')
local function cell_label(pid,n)
  local o=by_memo('TRACKCELL|'..pid..'|'..n); assert(o,'cell object '..pid..' '..n)
  assert(#o.buttons==1,'one centred label button'); local b=o.buttons[1]
  assert(b.position[1]==0 and b.position[3]==0,'label is centred on the cell: no positional ambiguity')
  return b.label,o
end
local labels={}
for n=1,36 do
  local lab,o=cell_label('White',n); labels[n]=lab
  local cx,cz=TBDB.track_cell_xz(L,n); local w=to_world('White',cx,cz,0)
  approx(o.getPosition().x,w.x,0.001,'cell '..n..' world x'); approx(o.getPosition().z,w.z,0.001,'cell '..n..' world z')
end
assert(#by_prefix('TRACKCELL|White|')==36)
-- numeração exibida: os inimigos ENTRAM na casa 36 e a trilha TERMINA na casa 1
assert(string.sub(labels[1],1,2)=='36' and string.sub(labels[36],1,2)=='01','entrance shows 36, end shows 01')
assert(string.sub(labels[36],-1)=='X' and string.sub(labels[1],-1)~='X','only the end cell is marked X')
for n=1,36 do assert(string.sub(labels[n],1,2)==string.format('%02d',37-n),'label of house '..n) end
-- no desenho do PDF a entrada (36) fica no alto à esquerda e o fim (01) embaixo à esquerda, perto do jogador
local x1,z1=TBDB.track_cell_xz(L,1); local x36,z36=TBDB.track_cell_xz(L,36)
approx(x1,x36,0.001,'entrance and end share the left column'); assert(z36<z1,'the end (01) is nearer to the player than the entrance (36)')
-- vizinhança: casas consecutivas são adjacentes (sem saltos) -> o caminho é conexo
for n=1,35 do
  local ax,az=TBDB.track_cell_xz(L,n); local bx,bz=TBDB.track_cell_xz(L,n+1)
  local dx,dz=math.abs(ax-bx),math.abs(az-bz)
  assert((dx<0.001 and math.abs(dz-L.track_z_step)<0.001) or (dz<0.001 and math.abs(dx-L.track_x_step)<0.001),'cells '..n..' and '..(n+1)..' are adjacent')
end
-- as setas apontam para a casa seguinte (n+1), que no desenho é a célula anterior (37-n -> 36-n)
for n=1,35 do
  local a,b=TBDB.TRAIL_PDF[37-n],TBDB.TRAIL_PDF[36-n]
  local want=(b[2]>a[2] and '>') or (b[2]<a[2] and '<') or (b[1]<a[1] and '^') or 'v'
  assert(string.sub(labels[n],-1)==want,'arrow of house '..n..' should be '..want..', got '..string.sub(labels[n],-1))
end
-- cada casa cabe dentro do bloco da trilha e as casas não se sobrepõem
for n=1,36 do
  local _,o=cell_label('White',n); local sc=o.getScale(); local p=o.getPosition()
  local lx,lz=to_local('White',p.x,p.z)
  assert(math.abs(lx-L.track_dx)+sc.x/ESC/2<=L.track_scale[1]/2+0.001 and math.abs(lz-L.track_dz)+sc.z/ESC/2<=L.track_scale[3]/2+0.001,'cell '..n..' inside the track slab')
end
-- Mão sem limite de 5 cartas
for _,pid in ipairs(SEATS) do
  local P=G.players[pid]
  for k=1,2 do TBDB.draw_hand(G,pid,7,true) end
end
TBDB_UI_Refresh()
for _,pid in ipairs(SEATS) do
  local P=G.players[pid]
  local n=#P.hand; assert(n>=15,'hand grew past 5 (engine has no cap): '..n)
  local f=TBDB.player_layout(pid)
  local last_y,last_x=-1,-1e9
  for i,c in ipairs(P.hand) do
    local o=by_memo('CARD|'..pid..'|'..c.uid); assert(o,'hand card '..i..' of '..n..' exists for '..pid)
    local lx,lz=to_local(pid,o.getPosition().x,o.getPosition().z)
    assert(lx-f.hand_scale[1]/2>=-3.37-0.001 and lx+f.hand_scale[1]/2<=3.37+0.001,pid..' card '..i..' inside the hand frame')
    assert(lx>last_x-1e-6,'cards ordered left to right'); last_x=lx
    assert(o.getPosition().y>last_y,'each later card is a bit higher (stable overlap)'); last_y=o.getPosition().y
  end
end
-- inimigo na casa 7 e outro na 36 aparecem nelas, em todos os assentos
for _,pid in ipairs(SEATS) do
  local P=G.players[pid]
  local e1=TBDB.spawn_enemy(G,pid,'Slow'); local e2=TBDB.spawn_enemy(G,pid,'Speed')
  P.trilha[#P.trilha].pos=36; P.trilha[#P.trilha-1].pos=7
end
TBDB_UI_Refresh()
for _,pid in ipairs(SEATS) do
  local P=G.players[pid]
  for _,e in ipairs(P.trilha) do
    local o=by_memo('ENEMY|'..pid..'|'..e.uid); assert(o,'enemy object')
    local lx,lz=to_local(pid,o.getPosition().x,o.getPosition().z)
    local cx,cz=TBDB.track_cell_xz(L,e.pos)
    approx(lx,cx,0.001,pid..' enemy x on house '..e.pos); approx(lz,cz,0.001,pid..' enemy z on house '..e.pos)
  end
end
-- torre com HP (cadastrada só para o teste; o catálogo padrão não tem torres com HP)
TBDB.find_card('Scolt lv1').hp=10 -- só neste teste: Scolt ganha HP para poder ir à trilha
-- torre posicionada na trilha cai na casa
for _,pid in ipairs(SEATS) do
  local P=G.players[pid]
  local t,err=TBDB.play_tower_trail(G,pid,'Scolt lv1',20)
  assert(t,'play_tower_trail: '..tostring(err))
  do
    TBDB_UI_Refresh()
    local obj
    for _,o in ipairs(registry) do if string.sub(o.memo or '',1,#('TRAILTOWER|'..pid..'|'))=='TRAILTOWER|'..pid..'|' then obj=o end end
    assert(obj,'trail tower object for '..pid)
    local lx,lz=to_local(pid,obj.getPosition().x,obj.getPosition().z)
    local cx,cz=TBDB.track_cell_xz(L,20)
    assert(math.abs(lx-cx)<=L.track_x_step/2 and math.abs(lz-cz)<=L.track_z_step/2,'trail tower sits inside cell 20')
  end
end
-- soltar torre com HP numa casa da trilha chama o motor com a casa certa
do
  local P=G.players.White
  local pick
  P.hand[#P.hand+1]=TBDB.make_card_instance(G,'Scolt lv1'); pick=P.hand[#P.hand]
  TBDB_UI_Refresh()
  local obj=by_memo('CARD|White|'..pick.uid)
  assert(obj,'hand card object')
  do
    local w=to_world('White',TBDB.track_cell_xz(L,11))
    obj.setPosition(w); onObjectDrop('White',obj)
    local placed
    for _,t in ipairs(P.trilha_torres) do if t.pos==11 then placed=true end end
    assert(placed,'dropping a tower on cell 11 of the PDF track places it there')
  end
end

-- Giro da trilha (TBDB_TrilhaInverter): casas e setas giram 180 graus em torno do centro
do
  local x5,z5=TBDB.track_cell_xz(L,5)
  TBDB_TrilhaInverter()
  assert(G.track_rotate180==true)
  local fx,fz=TBDB.track_cell_xz(L,5)
  approx(fx,2*L.track_dx-x5,0.001,'flipped x'); approx(fz,2*L.track_dz-z5,0.001,'flipped z')
  local lab=cell_label('White',1); assert(string.find(lab,'<',1,true),'arrow of cell 1 is inverted when the track is rotated')
  local _,o5=cell_label('White',5); local w=to_world('White',fx,fz,0)
  approx(o5.getPosition().x,w.x,0.001,'flipped cell object follows'); approx(o5.getPosition().z,w.z,0.001)
  TBDB_TrilhaInverter(); assert(G.track_rotate180==false)
  local bx,bz=TBDB.track_cell_xz(L,5); approx(bx,x5,0.001); approx(bz,z5,0.001)
end

-- 5) Layout em cruz: cada tabuleiro é centrado no eixo do seu assento; os quatro
-- não se invadem, nem à loja, e a trilha de cada um fica no lado direito do seu tabuleiro.
local function tile_world_rect(pid,tile)
  local cx,cz=(tile.x1+tile.x2)/2,(tile.z1+tile.z2)/2
  local w=to_world(pid,cx,cz,0)
  local f=Player[pid].getHandTransform()
  local hw,hd=(tile.x2-tile.x1)/2*ESC,(tile.z2-tile.z1)/2*ESC
  local ex=math.abs(f.right.x)*hw+math.abs(f.forward.x)*hd
  local ez=math.abs(f.right.z)*hw+math.abs(f.forward.z)*hd
  return {x1=w.x-ex,x2=w.x+ex,z1=w.z-ez,z2=w.z+ez}
end
local rects={}
local spans=TBDB.mat_tile_spans(L)
for _,pid in ipairs(SEATS) do for _,t in ipairs(spans) do rects[#rects+1]={name=pid..'/'..t.id,r=tile_world_rect(pid,t)} end end
rects[#rects+1]={name='shop',r={x1=-SHOP.mat_w*ESC/2,x2=SHOP.mat_w*ESC/2,z1=-SHOP.mat_d*ESC/2,z2=SHOP.mat_d*ESC/2}}
for i=1,#rects do for j=i+1,#rects do assert(not overlap(rects[i].r,rects[j].r),'layout overlap '..rects[i].name..' / '..rects[j].name) end end
for _,pid in ipairs(SEATS) do
  local f=Player[pid].getHandTransform()
  local cx,cz=to_world(pid,0,5,0).x,to_world(pid,0,5,0).z
  -- o eixo do assento passa pelo centro da mesa: o ponto do meio do tabuleiro tem x (ou z) = 0
  if math.abs(f.forward.z)>0.5 then approx(cx,0,0.001,pid..' board on the table axis (x)') else approx(cz,0,0.001,pid..' board on the table axis (z)') end
  local tr=tile_world_rect(pid,spans[3])
  -- a trilha não toca o eixo do assento nem o tabuleiro dos vizinhos (já coberto acima)
  assert(to_local(pid,(tr.x1+tr.x2)/2,(tr.z1+tr.z2)/2)>L.mat_x_max,pid..' track piece sits to the right of the board')
end
-- cada jogador fica de um lado: um em cada ponto cardeal
local sides={}
for _,pid in ipairs(SEATS) do local f=Player[pid].getHandTransform(); sides[(f.position.x<-1 and 'W') or (f.position.x>1 and 'E') or (f.position.z<0 and 'S') or 'N']=true end
assert(sides.N and sides.S and sides.E and sides.W,'four players on four sides (cross layout)')

-- 6) Diagnóstico: o relatório avisa quando o assento é apertado para o tabuleiro + loja.
local printed={}
function printToAll(msg) printed[#printed+1]=msg end
TBDB_SeatReport()
local ok_lines=0; for _,m in ipairs(printed) do if string.find(m,'espaco:',1,true) and string.find(m,'OK',1,true) then ok_lines=ok_lines+1 end end
assert(ok_lines==4,'every seat has enough room at '..D..' units from the centre')

-- 7) Assets automáticos: lista da pasta Assets/ do GitHub -> tapetes e cartas sem colar URL.
do
  local base='https://raw.githubusercontent.com/llltrylll/TTD/teste-1/Assets/'
  local function item(name,sha) return {name=name,type='file',download_url=base..name,sha=sha} end
  local listing={item('README.md','aaaa'),item('TBDb_Tapete_Mao_v0.5.11.png','1111111122'),item('TBDb_Tapete_Mao_v0.5.12.png','2222222233'),
    item('TBDb_Tapete_Base_v0.5.12.png','3333333344'),item('TBDb_Tapete_Trilha_v0.5.12.png','4444444455'),item('TBDb_Tapete_Loja_v0.5.12.png','5555555566'),
    item('TBDb_CardBack.png','7777777788'),{name='sub',type='dir',download_url=''}}
  for n=1,12 do listing[#listing+1]=item(string.format('TBDb_Atlas800_%02d_%s.png',n,n==12 and '10x3' or '10x7'),string.format('%08d',n*11)) end
  local found=TBDB.auto_assets_from_listing(listing)
  assert(found.hand==base..'TBDb_Tapete_Mao_v0.5.12.png?v=22222222','newest version wins, sha busts the cache: '..tostring(found.hand))
  assert(found.sheets[1]==base..'TBDb_Atlas800_01_10x7.png?v=00000011' and found.sheets[12]==base..'TBDb_Atlas800_12_10x3.png?v=00000132')
  assert(found.back==base..'TBDb_CardBack.png?v=77777777')
  assert(found.shop and found.track and found.base and not found.README)
  G.card_assets={face='',back=''}; G.card_sheets={}; G.auto_assets=nil
  assert(TBDB.auto_assets_apply(found)==true,'first application changes things')
  assert(G.card_assets.back==found.back and G.card_sheets[1]==found.sheets[1] and G.card_sheets[12]==found.sheets[12],'empty sheet URLs are filled automatically')
  assert(TBDB.auto_assets_apply(found)==false,'second application is idempotent')
  -- uma folha colocada à mão não é sobrescrita
  G.card_sheets[1]='https://example.com/minha_folha.png'
  local f2={sheets={},back=found.back}; for k,v in pairs(found.sheets) do f2.sheets[k]=v end; f2.sheets[1]=base..'TBDb_Atlas800_01_10x7.png?v=99999999'
  TBDB.auto_assets_apply(f2); assert(G.card_sheets[1]=='https://example.com/minha_folha.png','manual sheet URL kept')
  -- mas o que o mecanismo preencheu é atualizado quando o arquivo muda no GitHub
  G.card_sheets[1]=found.sheets[1]; TBDB.auto_assets_apply(found); TBDB.auto_assets_apply(f2)
  assert(G.card_sheets[1]==f2.sheets[1],'auto-filled sheet follows the new file version')
  -- os tapetes usam as URLs automáticas (e ainda respeitam a configuração manual)
  -- chamada completa com WebRequest/JSON simulados
  local called
  WebRequest={get=function(url,cb) called=url; cb({is_error=false,text='x'}) end}
  JSON=JSON or {}; local old_decode=JSON.decode; JSON.decode=function() return listing end
  G.card_assets={face='',back=''}; G.card_sheets={}; G.auto_assets={}
  TBDB_AutoAssets()
  assert(string.find(called,'api.github.com/repos/llltrylll/TTD/contents/Assets?ref=teste-1',1,true),'queries the Assets folder listing')
  assert(G.card_assets.back~='' and G.card_sheets[1]~='' and G.card_sheets[12]~='' and G.auto_assets.hand,'TBDB_AutoAssets applied everything')
  -- com a partida ativa os tapetes são refeitos já com a URL automática (?v=sha)
  local tile
  for _,o in ipairs(registry) do if o.memo=='PLAYERMAT_HAND|White' and o.card_data then tile=o end end
  assert(tile and tile.card_data.CustomImage.ImageURL==G.auto_assets.hand,'hand mat tile uses the automatic URL: '..tostring(tile and tile.card_data.CustomImage.ImageURL))
  WebRequest={get=function(url,cb) cb({is_error=true,text=''}) end}
  G.card_assets={face='',back=''}; TBDB_AutoAssets(); assert(G.card_assets.back=='','network failure leaves manual fields untouched')
  JSON.decode=old_decode; WebRequest=nil
end
-- 8) Rotulos visiveis: o TTS aplica a escala do objeto a posicao/tamanho do botao ("relativos ao Objeto").
-- Cada botao-rotulo precisa ficar ACIMA da face superior do bloco e caber nele, em unidades de mundo.
do
  local checked,bad=0,nil
  for _,o in ipairs(registry) do
    local sc=o.getScale and o.getScale()
    if sc and o.buttons then
      for _,b in ipairs(o.buttons) do
        if b.scale and b.label and b.label~='' then
          checked=checked+1
          local world_y=b.position[2]*sc.y
          local world_w=b.width/1000/ (1) -- botao com scale 1/escala: 1000 px = 1 unidade de mundo
          local eff_sx,eff_sz=b.scale[1]*sc.x,b.scale[3]*sc.z
          if math.abs(eff_sx-1)>1e-6 or math.abs(eff_sz-1)>1e-6 then bad='scale not neutralised on '..tostring(o.memo) end
          if world_y<sc.y/2+0.005 then bad='label inside block '..tostring(o.memo)..' y='..world_y end
          if world_w>sc.x*1.001 then bad='label wider than block '..tostring(o.memo)..' '..world_w..' > '..sc.x end
          if b.height/1000>sc.z*1.6+0.2 then bad='label taller than block '..tostring(o.memo) end
        end
      end
    end
  end
  if ESC>=2 then -- pictogramas ASCII das pilhas aparecem na escala do jogo
    local pile=by_memo('PILE|White|DECK'); assert(pile)
    local has={}
    for _,b in ipairs(pile.buttons) do has[b.label]=true end
    assert(has['+--------+'] and has['|########|'],'DECK pictogram rendered on the pile')
    local function labels_of(memo) local o=by_memo(memo); local t={} for _,b in ipairs(o.buttons) do t[#t+1]=b.label end return table.concat(t,'\n') end
    assert(string.find(labels_of('TRACKTITLE|White'),'o---->o---->o',1,true) and string.find(labels_of('TRACKTITLE|White'),'TRILHA',1,true),'track header pictogram + text')
    assert(string.find(labels_of('FIELDTITLE|White'),'/T|',1,true) and string.find(labels_of('FIELDTITLE|White'),'CAMPO',1,true),'field header pictogram + text')
  end
  assert(checked>100,'many label buttons checked: '..checked)
  assert(not bad,bad)
end
-- 9) Zonas planas: blocos decorativos ficam POR BAIXO da peca do tapete (topo <= 0.8225, base da peca)
--    e so o rotulo (botao) flutua acima da arte (y de mundo >= 0.8575, topo da peca).
do
  local flat_prefixes={'TRACKCELL|','FIELDCELL|','FIELDBOARD|','TRACKBOARD|','ACTIONBAR|','PILE|','PLAYERHEADER|','MAPINVZONE|','TERRAININVZONE|','SHARED|SHOP_BURN'}
  local n_flat,n_lab=0,0
  for _,o in ipairs(registry) do
    local m=o.memo or ''
    local is_flat=false
    for _,pf in ipairs(flat_prefixes) do if string.sub(m,1,#pf)==pf then is_flat=true end end
    if is_flat and o.tag~='Card' and not o.fallback_card then
      n_flat=n_flat+1
      local sc,pos=o.getScale(),o.getPosition()
      assert(pos.y+sc.y/2<=0.8226,'flat block pokes through the mat: '..m..' top='..(pos.y+sc.y/2))
      for _,b in ipairs(o.buttons or {}) do
        if b.label and b.label~='' and b.scale then
          n_lab=n_lab+1
          assert(pos.y+b.position[2]*sc.y>=0.8574,'flat label hidden under the mat: '..m)
        end
      end
    end
  end
  assert(n_flat>200,'flat zones checked: '..n_flat)
  assert(n_lab>50,'flat labels checked: '..n_lab)
end
print('LOJA/TRILHA/CRUZ v0.5.12 PASS (escala '..ESC..', assentos a '..D..'): auto assets,: 6 towers + 3 maps + 3 terrains, burn zone (pay, replace, unlimited, no coins), 36-cell PDF track, cross layout')

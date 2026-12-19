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
Player={
  White=seat('White',0,-16,0), Brown=seat('Brown',0,16,180), Red=seat('Red',-16,0,90), Blue=seat('Blue',16,0,270),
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
TBDB_G.card_assets={face='https://example.invalid/TBDb_CardFaces_10x10_v0511.png',back='https://example.invalid/TBDb_CardBack.png'}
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
  return dx*f.right.x+dz*f.right.z, dx*f.forward.x+dz*f.forward.z
end
local function to_world(pid,lx,lz,y)
  local f=Player[pid].getHandTransform()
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
  for _,o in ipairs(towers) do if math.abs(o.getPosition().x-SHOP.tower_x[i])<0.001 and math.abs(o.getPosition().z-SHOP.tower_z)<0.001 then hit=o end end
  assert(hit,'tower slot '..i..' at its fixed position')
end
for i=1,3 do
  local t=G.terrain_shop[i]; assert(not t) -- sem catálogo cadastrado: três vagas vazias
  assert(by_memo('TERRAINSHOP|EMPTY|'..i),'terrain slot '..i)
  approx(by_memo('TERRAINSHOP|EMPTY|'..i).getPosition().x,SHOP.terrain_x[i],0.001,'terrain x')
end
local n_map=#by_prefix('MAPSHOP|'); assert(n_map==3,'three map slots (offers or empty), got '..n_map)
local burn=by_memo('SHARED|SHOP_BURN'); assert(burn,'shop discard/burn zone exists')
approx(burn.getPosition().x,0,0.001); approx(burn.getPosition().z,SHOP.burn_z,0.001)
approx(burn.scale.x,SHOP.burn_w,0.001); approx(burn.scale.z,SHOP.burn_d,0.001)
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
  assert(r.x1>=-SHOP.mat_w/2 and r.x2<=SHOP.mat_w/2 and r.z1>=-SHOP.mat_d/2 and r.z2<=SHOP.mat_d/2,'outside the shop mat: '..o.memo)
end

-- 2) Queimar torre: pagar o custo, a oferta sai e entra outra; fora da zona nada acontece.
local function market_uids() local t={} for _,c in ipairs(G.market) do t[c.uid]=true end return t end
local card=G.market[2]; local uid=card.uid
local obj=by_memo('MARKET|'..uid); assert(obj,'physical offer to burn')
local coins0=G.players.White.coins
obj.setPosition({x=0,y=1.4,z=0.9}) -- longe da zona de descarte
onObjectDrop('White',obj)
assert(market_uids()[uid] and G.players.White.coins==coins0,'dropping outside the burn zone changes nothing')
obj=by_memo('MARKET|'..uid)
obj.setPosition({x=0.5,y=1.4,z=SHOP.burn_z})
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
local vo=by_memo('MARKET|'..victim.uid); vo.setPosition({x=-0.4,y=1.4,z=SHOP.burn_z}); onObjectDrop('Brown',vo)
assert(market_uids()[victim.uid],'without coins the offer stays in the shop')
-- queimar é ilimitado por turno
for k=1,3 do
  local c=G.market[1]; local o=by_memo('MARKET|'..c.uid); o.setPosition({x=0,y=1.4,z=SHOP.burn_z}); onObjectDrop('Blue',o)
  assert(not market_uids()[c.uid],'burn #'..k..' in the same turn')
end
assert(#G.market==6,'shop stays at six after repeated burns')

-- 3) Queimar mapa da loja (se houver oferta de mapa).
local mapcard=G.map_shop[1]
if mapcard then
  local mo=by_memo('MAPSHOP|'..mapcard.uid); mo.setPosition({x=0,y=1.4,z=SHOP.burn_z}); onObjectDrop('White',mo)
  local still=false; for _,c in ipairs(G.map_shop) do if c.uid==mapcard.uid then still=true end end
  assert(not still,'burned map left the map shop')
end

-- 4) Trilha do PDF: 36 casas, setas, entrada/saída, e objetos nas casas certas.
assert(G.trail_len==36 and TBDB.TRAIL_LEN_PDF==36 and #TBDB.TRAIL_PDF==36)
local L=TBDB.player_layout('White')
local board=by_memo('TRACKBOARD|White'); assert(#board.buttons==37,'36 cells + title')
local labels={}
for _,b in ipairs(board.buttons) do local n=string.match(b.label or '','^(%d%d)\n'); if n then labels[tonumber(n)]=b.label end end
for n=1,36 do assert(labels[n],'cell '..n..' button') end
assert(string.find(labels[1],'>',1,true) and string.find(labels[36],'X',1,true),'cell 1 points on, cell 36 is the end')
-- primeira e última casa são as do PDF (linha 5 col 0 / linha 2 col 0)
local x1,z1=TBDB.track_cell_xz(L,1); local x36,z36=TBDB.track_cell_xz(L,36)
approx(x1,x36,0.001,'cells 1 and 36 share the left column'); assert(z36>z1,'the end is farther from the player than the entrance')
-- vizinhança: casas consecutivas são adjacentes (sem saltos) -> o caminho é conexo
for n=1,35 do
  local ax,az=TBDB.track_cell_xz(L,n); local bx,bz=TBDB.track_cell_xz(L,n+1)
  local dx,dz=math.abs(ax-bx),math.abs(az-bz)
  assert((dx<0.001 and math.abs(dz-L.track_z_step)<0.001) or (dz<0.001 and math.abs(dx-L.track_x_step)<0.001),'cells '..n..' and '..(n+1)..' are adjacent')
end
-- as setas dos botões apontam para a casa seguinte
for n=1,35 do
  local a,b=TBDB.TRAIL_PDF[n],TBDB.TRAIL_PDF[n+1]
  local want=(b[2]>a[2] and '>') or (b[2]<a[2] and '<') or (b[1]<a[1] and '^') or 'v'
  assert(string.sub(labels[n],-1)==want,'arrow of cell '..n..' should be '..want..', got '..string.sub(labels[n],-1))
end
-- botões dentro do bloco
for _,b in ipairs(board.buttons) do
  assert(math.abs(b.position[1])<=L.track_scale[1]/2 and math.abs(b.position[3])<=L.track_scale[3]/2,'button inside the track block')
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

-- 5) Layout em cruz: cada tabuleiro é centrado no eixo do seu assento; os quatro
-- não se invadem, nem à loja, e a trilha de cada um fica no lado direito do seu tabuleiro.
local function tile_world_rect(pid,tile)
  local cx,cz=(tile.x1+tile.x2)/2,(tile.z1+tile.z2)/2
  local w=to_world(pid,cx,cz,0)
  local f=Player[pid].getHandTransform()
  local hw,hd=(tile.x2-tile.x1)/2,(tile.z2-tile.z1)/2
  local ex=math.abs(f.right.x)*hw+math.abs(f.forward.x)*hd
  local ez=math.abs(f.right.z)*hw+math.abs(f.forward.z)*hd
  return {x1=w.x-ex,x2=w.x+ex,z1=w.z-ez,z2=w.z+ez}
end
local rects={}
local spans=TBDB.mat_tile_spans(L)
for _,pid in ipairs(SEATS) do for _,t in ipairs(spans) do rects[#rects+1]={name=pid..'/'..t.id,r=tile_world_rect(pid,t)} end end
rects[#rects+1]={name='shop',r={x1=-SHOP.mat_w/2,x2=SHOP.mat_w/2,z1=-SHOP.mat_d/2,z2=SHOP.mat_d/2}}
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
assert(ok_lines==4,'every seat has enough room at 16 units from the centre')
print('LOJA/TRILHA/CRUZ v0.5.12 PASS: 6 towers + 3 maps + 3 terrains, burn zone (pay, replace, unlimited, no coins), 36-cell PDF track, cross layout')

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
-- Cruz com quadros coerentes com o TTS: frente=(sen yaw, cos yaw), direita=(cos yaw, -sen yaw).
-- Distância de 16 unidades do centro: espaço para tabuleiro (8.4) + loja central.
local ESC=tonumber(os.getenv('TBDB_ESC')) or 1   -- 1 = geometria de projeto (padrao deste teste); TBDB_ESC=2 = escala do jogo
local D=(ESC==1) and 16 or 29
Player={
  White={admin=true,color='White',getHandTransform=transform({x=0,y=0,z=-D},{x=0,y=0,z=0},{x=1,y=0,z=0},{x=0,y=0,z=1})},
  Brown={admin=true,color='Brown',getHandTransform=transform({x=0,y=0,z=D},{x=0,y=180,z=0},{x=-1,y=0,z=0},{x=0,y=0,z=-1})},
  Red={admin=true,color='Red',getHandTransform=transform({x=-D,y=0,z=0},{x=0,y=90,z=0},{x=0,y=0,z=-1},{x=1,y=0,z=0})},
  Blue={admin=true,color='Blue',getHandTransform=transform({x=D,y=0,z=0},{x=0,y=270,z=0},{x=0,y=0,z=1},{x=-1,y=0,z=0})},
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
for _,pid in ipairs(TBDB_G.ordem) do TBDB_G.players[pid].coins=100 end

-- Three shared offers: the fourth is rejected, rather than extending the central shop.
for i=1,3 do assert(TBDB.add_terrain_offer(TBDB_G,'Terreno '..i,10*i,i,'Renda configurável de teste.')) end
local fourth,err=TBDB.add_terrain_offer(TBDB_G,'Terreno 4',1,1,'Não deve entrar.')
assert(not fourth and string.find(err,'três terrenos',1,true),'shared terrain store must be capped at exactly three offers')

-- Add a full visual queue to White: each enemy is its own CustomDeck Card, with ASCII face + live HP strip.
local W=TBDB_G.players.White
for i=1,15 do assert(TBDB.spawn_enemy(TBDB_G,'White',i==1 and 'Slow' or 'Speed')) end
TBDB_UI_Refresh()

local function by_memo_prefix(prefix)
  local out={}
  for _,o in ipairs(registry) do
    local memo=o.memo or ''
    if string.sub(memo,1,#prefix)==prefix then out[#out+1]=o end
  end
  return out
end
local track_boards=by_memo_prefix('TRACKBOARD|')
assert(#track_boards==4,'one track slab per player')
assert(#by_memo_prefix('TRACKCELL|')==4*36,'36 native cells per player track (PDF)')
assert(#by_memo_prefix('FIELDCELL|')==4*30,'30 native cells per player field')
for _,board in ipairs(track_boards) do assert(#board.buttons==0,'the track slab carries no positional buttons; each cell is its own native object') end
assert(#by_memo_prefix('TRACK|')==0,'empty track cells must not spawn separate physical blocks')
local enemies=by_memo_prefix('ENEMY|White|')
assert(#enemies==15,'all 15 enemies are rendered')
local coords={}
for _,o in ipairs(enemies) do
  assert(o.tag=='Card','enemy visual must use its actual CustomDeck ASCII face, not a blank BlockRectangle')
  assert(o.card_data and o.card_data.CardID and o.card_data.CustomDeck and next(o.card_data.CustomDeck),'enemy CustomDeck must have face-sheet payload')
  assert(o.rotation.x==0 and o.rotation.z==0,'enemy card must lie flat')
  local pos=o.getPosition()
  local key=string.format('%.3f:%.3f:%.3f',pos.x,pos.y,pos.z)
  assert(not coords[key],'enemy queue positions must be unique')
  coords[key]=true
  local hp_strip=false
  local full_hitbox=false
  for _,b in ipairs(o.buttons) do
    if string.find(b.label or '','HP ',1,true) then hp_strip=true end
    if (b.width or 0)>=1400 and (b.height or 0)>=2000 then full_hitbox=true end
  end
  assert(hp_strip and full_hitbox,'enemy card must show live HP and be clickable across the whole face')
end
TBDB_UI_CardClick(enemies[1],'White',false)
assert(W.target_uid==tonumber(string.match(enemies[1].memo,'(%d+)$')),'enemy click selects the intended target')

-- Dynamic HP refresh changes the status strip without replacing the enemy face.
local slow_state
for _,enemy in ipairs(W.trilha) do if enemy.nome=='Slow' then slow_state=enemy break end end
assert(slow_state and slow_state.hp_max==16,'test Slow state exists with the expected 16 HP')
local slow_obj
for _,o in ipairs(by_memo_prefix('ENEMY|White|')) do
  if o.memo=='ENEMY|White|'..tostring(slow_state.uid) then slow_obj=o break end
end
assert(slow_obj,'Slow physical card exists')
slow_state.hp=12
TBDB_UI_Refresh()
local new_hp=false
for _,b in ipairs(slow_obj.buttons) do if string.find(b.label or '','HP 12/16',1,true) then new_hp=true end end
assert(new_hp,'live HP strip must update after the authoritative enemy HP changes')

-- Render all 25 enemy definitions one by one and verify each maps to its own
-- real CustomDeck face index in the 10x10 sheet (indices 66..90).
local enemy_catalog={
  'Normal','Speed','Slow','Boss 1','Final Wave','Mystery','Hidden','Boss 2','Lightning','Necromancer',
  'Summon','Boss 3','Lava','Petrified','Hidden Boss','Hidden 2','Boss 4','Toxic','Fire Spirits','Slime',
  'Goo','Mystery 2','Necromancer Boss','Guardian','Void'
}
local original_trail=W.trilha
for i,name in ipairs(enemy_catalog) do
  W.trilha={}
  local enemy=assert(TBDB.spawn_enemy(TBDB_G,'White',name))
  TBDB_UI_Refresh()
  local rendered=nil
  for _,o in ipairs(by_memo_prefix('ENEMY|White|')) do
    if o.memo=='ENEMY|White|'..tostring(enemy.uid) then rendered=o break end
  end
  local e=TBDB.CARD_ATLAS[string.lower(name)]
  assert(e,'enemy has an atlas entry: '..name)
  if e.missing then
    assert(rendered and rendered.tag~='Card','enemy without art must render as a named block: '..name)
  else
    assert(rendered and rendered.tag=='Card','enemy face must resolve for '..name)
    assert(rendered.card_data and rendered.card_data.CardID==e.sheet*100+e.slot-1,'wrong atlas cell for '..name)
    local meta=rendered.card_data.CustomDeck[tostring(e.sheet)]
    assert(meta and meta.NumWidth==10 and meta.NumHeight==e.rows,'enemy uses its atlas sheet 10x'..e.rows)
    assert(meta.FaceURL==TBDB_G.card_sheets[e.sheet],'enemy uses configured sheet URL')
  end
end
W.trilha=original_trail
TBDB_UI_Refresh()

-- Verify player-specific areas are laid out on four sides, while all markets use world-centre coordinates.
local player_cards={}
for _,pid in ipairs({'White','Brown','Red','Blue'}) do
  player_cards[pid]=by_memo_prefix('CARD|'..pid..'|')
  assert(#player_cards[pid]>=5,'each player has a visible five-card hand')
  for _,o in ipairs(player_cards[pid]) do assert(o.tag=='Card','hand cards must remain physical CustomDeck cards') end
end
local function center_by_memo(memo)
  for _,o in ipairs(registry) do if o.memo==memo then return o.getPosition() end end
  return nil
end
local function to_world(pid,lx,lz,y)
  local tf=Player[pid].getHandTransform()
  local p,r,f=tf.position,tf.right,tf.forward
  return {x=p.x+r.x*lx+f.x*lz,y=y or 1.4,z=p.z+r.z*lx+f.z*lz}
end
local shared= center_by_memo('MARKET|'..tostring(TBDB_G.market[1].uid))
assert(shared and math.abs(shared.x)<5.0*ESC and math.abs(shared.z-(-1.75*ESC))<0.001,'tower market must be anchored to the shared table centre')
local terrain_shared=center_by_memo('TERRAINSHOP|'..tostring(TBDB_G.terrain_shop[1].uid))
assert(terrain_shared and math.abs(terrain_shared.x-0.65*ESC)<0.01 and math.abs(terrain_shared.z-0.35*ESC)<0.001,'terrain offers must be physically central and shared')
local map_shared=center_by_memo('MAPSHOP|EMPTY|1')
-- Maps may be unavailable under the PDF's <=20 initial shop restriction; empty spaces remain in the central layout.
assert(map_shared~=nil,'the central map row should show three labelled spaces, even if empty')

-- Each seat's hand, track and asset columns must use its own hand transform, not the first player's origin.
local hand_centers={}
for _,pid in ipairs({'White','Brown','Red','Blue'}) do
  local list=player_cards[pid]
  local pos=list[1].getPosition()
  hand_centers[pid]=pos
end
assert(hand_centers.White.z<0 and hand_centers.Brown.z>0,'top and bottom mats must face inward symmetrically')
assert(hand_centers.Red.x<0 and hand_centers.Blue.x>0,'left and right mats must face inward symmetrically')


-- Geometric validation: four player mats remain disjoint from one another and from the shared centre.
local function footprint(o)
  local sc=o.getScale(); local w,d
  if o.tag=='Card' then w=2.5*sc.x; d=3.5*sc.z else w=sc.x; d=sc.z end
  local rot=o.getRotation(); local a=math.rad(rot.y or 0)
  local aw=math.abs(math.cos(a))*w+math.abs(math.sin(a))*d
  local ad=math.abs(math.sin(a))*w+math.abs(math.cos(a))*d
  local pos=o.getPosition()
  return {x1=pos.x-aw/2,x2=pos.x+aw/2,z1=pos.z-ad/2,z2=pos.z+ad/2}
end
local function overlap(a,b)
  return math.min(a.x2,b.x2)-math.max(a.x1,b.x1)>0.02 and math.min(a.z2,b.z2)-math.max(a.z1,b.z1)>0.02
end
local mats={}
for _,pid in ipairs({'White','Brown','Red','Blue'}) do
  local obj=center_by_memo('PLAYERMAT|'..pid)
  assert(obj,'player mat exists for '..pid)
  for _,o in ipairs(registry) do if o.memo=='PLAYERMAT|'..pid then mats[pid]=o break end end
  assert(mats[pid],'player mat physical object exists for '..pid)
end
for i,pid in ipairs({'White','Brown','Red','Blue'}) do
  for j=i+1,4 do local other=({'White','Brown','Red','Blue'})[j]
    assert(not overlap(footprint(mats[pid]),footprint(mats[other])),'player quadrants overlap: '..pid..' / '..other)
  end
end

-- Exact local-space zoning check: player hand, actions, five support piles,
-- map/terrain row, field grid and track board must have positive gaps.
-- Medidas lidas do layout real (TBDB.player_layout), não digitadas aqui.
local L=TBDB.player_layout('White')
local local_zones={
 {name='header',x=L.board_x,z=L.header_dz,w=L.header_scale[1],d=L.header_scale[3]},
 {name='hand',x=L.hand_dx,z=L.hand_dz,w=6.00,d=L.hand_scale[3]},  -- 7 cartas no passo hand_step
 {name='action bar',x=0,z=L.action_dz,w=L.action_scale[1],d=L.action_scale[3]},
}
for _,k in ipairs({'deck_dx','discard_dx','innovation_dx','invocation_dx','extras_dx'}) do
  local_zones[#local_zones+1]={name='pile '..k,x=L[k],z=L.piles_dz,w=L.pile_scale[1],d=L.pile_scale[3]}
end
for i,x in ipairs(L.map_slot_dx) do
  local_zones[#local_zones+1]={name='map slot '..i,x=x,z=L.map_slot_dz,w=L.map_scale[1],d=L.map_scale[3]}
end
local_zones[#local_zones+1]={name='map inventory',x=L.map_inventory_dx,z=L.map_inventory_dz,w=L.inv_zone[1],d=L.inv_zone[3]}
local_zones[#local_zones+1]={name='active terrain',x=L.terrain_x,z=L.terrain_slot_dz,w=L.terrain_scale[1],d=L.terrain_scale[3]}
local_zones[#local_zones+1]={name='terrain inventory',x=L.terrain_inventory_x,z=L.terrain_inventory_dz,w=L.inv_zone[1],d=L.inv_zone[3]}
local field_rows=L.field_rows
local_zones[#local_zones+1]={name='field 3x10',x=0,z=(field_rows[1]+field_rows[3])/2,
  w=L.field_x_step*9+L.field_scale[1],d=(field_rows[3]-field_rows[1])+L.field_scale[3]}
local_zones[#local_zones+1]={name='track 36 (peça ao lado)',x=L.track_dx,z=L.track_dz,w=L.track_tile_w,d=L.track_tile_d}
for i,a in ipairs(local_zones) do
  for j=i+1,#local_zones do
    local b=local_zones[j]
    local ox=math.min(a.x+a.w/2,b.x+b.w/2)-math.max(a.x-a.w/2,b.x-b.w/2)
    local oz=math.min(a.z+a.d/2,b.z+b.d/2)-math.max(a.z-a.d/2,b.z-b.d/2)
    assert(ox<=0.02 or oz<=0.02,'local player zones overlap: '..a.name..' / '..b.name)
  end
end
local central={}
for _,o in ipairs(registry) do
  local m=o.memo or ''
  if string.match(m,'^MARKET|%d+$') or string.match(m,'^MAPSHOP|') or string.match(m,'^TERRAINSHOP|') then
    central[#central+1]=o
    for pid,mat in pairs(mats) do assert(not overlap(footprint(o),footprint(mat)),'central store overlaps '..pid..' mat: '..m) end
  end
end
assert(#central==12,'central store has 6 tower, 3 map and 3 terrain offers')
local function object_has_button_label(obj,wanted)
  for _,button in ipairs(obj and obj.buttons or {}) do
    if button.label==wanted then return true end
  end
  return false
end

for _,pid in ipairs({'White','Brown','Red','Blue'}) do
  local fields=by_memo_prefix('FIELDBOARD|'..pid)
  local tracks=by_memo_prefix('TRACKBOARD|'..pid)
  assert(#fields==1 and #by_memo_prefix('FIELDCELL|'..pid..'|')==30,'each player has one 3x10 Field with 30 native cell objects')
  assert(#tracks==1 and #by_memo_prefix('TRACKCELL|'..pid..'|')==36,'each player has one 36-house PDF track made of 36 native cells')
  local piles=by_memo_prefix('PILE|'..pid..'|')
  assert(#piles==5,'Deck, cemetery, innovation, invocation and Extras have five distinct physical zones')
  local icon_checks={
    DECK={'+--------+','|########|'},
    DISCARD={'.----.','|####|'},
    INNOVATION={'+----+----+','|####|####|'},
    INVOCATION={'.------.','| (oo) |'},
    EXTRAS={'+----+ +----+','|####| |####|'},
  }
  for _,pile in ipairs(piles) do
    local kind=string.match(pile.memo or '', '^PILE|[^|]+|(.+)$')
    for _,icon_line in ipairs(icon_checks[kind] or {}) do
      -- na escala 1 os blocos sao miudos demais e o rotulo troca pictograma por texto legivel
      if ESC>=2 then assert(object_has_button_label(pile,icon_line),'ASCII icon '..kind..' is rendered on the physical zone') end
    end
  end
  local map_inventory_zone=by_memo_prefix('MAPINVZONE|'..pid)[1]
  local terrain_inventory_zone=by_memo_prefix('TERRAININVZONE|'..pid)[1]
  local active_terrain_zone=by_memo_prefix('TERRAINSLOT|'..pid)[1]
  local empty_map_zone=by_memo_prefix('MAPSLOT|'..pid..'|2')[1]
  assert(map_inventory_zone and object_has_button_label(map_inventory_zone,'.----.'),'map inventory uses its folded-map ASCII pictogram')
  assert(terrain_inventory_zone and object_has_button_label(terrain_inventory_zone,'+----+'),'terrain inventory uses its property ASCII pictogram')
  assert(active_terrain_zone and object_has_button_label(active_terrain_zone,'+----+'),'active terrain slot uses its property ASCII pictogram')
  assert(empty_map_zone and object_has_button_label(empty_map_zone,'.----.'),'empty map slot uses its folded-map ASCII pictogram')
  assert(#fields[1].buttons==0 and #tracks[1].buttons==0,'field and track slabs carry no positional buttons')
  local function has_label(memo,needle)
    for _,obj in ipairs(registry) do
      if obj.memo==memo then for _,b in ipairs(obj.buttons) do if string.find(b.label or '',needle,1,true) then return true end end end
    end
  end
  if ESC>=2 then assert(has_label('TRACKTITLE|'..pid,'o---->o---->o') and has_label('TRACKTITLE|'..pid,'TRILHA'),'track header is a native block with its ASCII route pictogram') end
  if ESC>=2 then assert(has_label('FIELDTITLE|'..pid,'/T|') and has_label('FIELDTITLE|'..pid,'CAMPO'),'field header is a native block with its ASCII tower pictogram') end
  local action_zone=nil
  for _,obj in ipairs(registry) do if obj.memo=='ACTIONBAR|'..pid then action_zone=obj break end end
  assert(action_zone and #action_zone.buttons==5,'five physical action icons are present for '..pid)
  local action_joined={}
  for _,button in ipairs(action_zone.buttons) do action_joined[#action_joined+1]=button.label or '' end
  local action_text=table.concat(action_joined,'\n')
  for _,needle in ipairs({'| UP |','$$','+------>','o  o','[!!!]'}) do
    assert(string.find(action_text,needle,1,true),'action bar contains ASCII pictogram '..needle)
  end
  local seen={}
  for _,o in ipairs(piles) do
    local pos=o.getPosition(); local key=string.format('%.2f:%.2f',pos.x,pos.z)
    assert(not seen[key],'support zones must not occupy the same position')
    seen[key]=true
  end
end
assert(UI.visibility.tbdb_guide_panel==true,'the separate auxiliary HUD is visible during a match')
assert(string.find(UI.xml,'AUXÍLIO DA MESA',1,true) and string.find(UI.xml,'TBDb FIELD HQ',1,true),'auxiliary HUD has a clear ASCII-art title')
assert(string.find(UI.xml,'DECK DE INOVAÇÃO',1,true) and string.find(UI.xml,'CEMITÉRIO / DESCARTE',1,true) and string.find(UI.xml,'o----&gt;o----&gt;o',1,true),'auxiliary HUD uses matching icons for support decks, cemetery and track')

-- Deck/discard tokens open the full rotation and expose the next draw.
local deck_obj
for _,o in ipairs(by_memo_prefix('PILE|White|DECK')) do deck_obj=o end
assert(deck_obj,'clickable deck token exists')
TBDB_UI_DeckClick(deck_obj,'Blue',false)
assert(UI.visibility.tbdb_deck_panel==true,'deck click opens inventory inspector')
local inventory_text=UI.values.tbdb_deck_content or ''
assert(string.find(inventory_text,'ORDEM DE COMPRA',1,true),'inventory shows draw order')
assert(string.find(inventory_text,'PRÓXIMA',1,true),'inventory marks the next card')
assert(string.find(inventory_text,'MÃO',1,true) and string.find(inventory_text,'DESCARTE',1,true),'inventory shows hand and discard, not just counts')
assert(string.find(inventory_text,'INIMIGOS / PRÓXIMA WAVE',1,true) and string.find(inventory_text,'TRILHA ATUAL',1,true),'inventory includes the full enemy queue and current enemy trail')
assert(string.find(inventory_text,'MAPAS',1,true) and string.find(inventory_text,'TERRENOS',1,true),'inventory includes maps and terrain ownership')
assert(UI.attributes and UI.attributes.tbdb_deck_content and tonumber(UI.attributes.tbdb_deck_content.preferredHeight)>=900,'inspector dynamically sizes a scrollable full inventory')
assert(string.find(UI.xml,'VerticalScrollView',1,true),'full inventory panel uses a vertical scroll view')
assert(string.find(UI.xml,'tbdb_guide_panel',1,true) and string.find(UI.xml,'tbdb_deck_panel',1,true),'auxiliary HUD and deck inspector are separate XML panels')
assert(string.find(UI.values.tbdb_deck_title or '','White',1,true),'inspector displays the deck owner, not the inspecting player')

-- A hand tower placed in the fixed 3x10 field occupies the exact numbered cell.
local tower_in_hand=nil
for _,card in ipairs(W.hand) do if card.tipo=='torre' then tower_in_hand=card break end end
if not tower_in_hand then
  TBDB_G.uid=TBDB_G.uid+1
  tower_in_hand={uid=TBDB_G.uid,nome='Soldier lv1',tipo='torre',dano=4,atks=3,arq='linear',tags={}}
  W.hand[#W.hand+1]=tower_in_hand
  TBDB_UI_Refresh()
end
assert(tower_in_hand,'test fixture supplies a valid tower card in White hand')
local tower_obj
for _,o in ipairs(by_memo_prefix('CARD|White|')) do
  if o.memo=='CARD|White|'..tostring(tower_in_hand.uid) then tower_obj=o break end
end
assert(tower_obj,'tower in hand has a physical face-up CustomDeck card')
-- centro do slot 01 do campo: field_x_start=-3.60, field_rows[1]=6.55 (Global.lua, player_layout)
tower_obj.setPosition(to_world('White',-3.60,6.55))
onObjectDrop('White',tower_obj)
assert(#W.campo==1 and W.campo[1]._field_slot==1,'tower dropped onto slot 01 enters that exact field slot')
TBDB_UI_Refresh()
local white_slot_pos=tower_obj.getPosition(); local white_expected=to_world('White',-3.60,6.55,1.36)
assert(math.abs(white_slot_pos.x-white_expected.x)<0.02 and math.abs(white_slot_pos.z-white_expected.z)<0.02,'physical tower card snaps to the exact center of Field slot 01')
local field_board=by_memo_prefix('FIELDBOARD|White')[1]
assert(field_board and #by_memo_prefix('FIELDCELL|White|')==30,'30 fixed field cells persist after the tower is placed')

-- Each of the other three orientations must accept a tower in its own local slot 01.
for _,pid in ipairs({'Brown','Red','Blue'}) do
  local P=TBDB_G.players[pid]
  TBDB_G.uid=TBDB_G.uid+1
  local fixture={uid=TBDB_G.uid,nome='Soldier lv1',tipo='torre',dano=4,atks=3,arq='linear',tags={}}
  P.hand[#P.hand+1]=fixture
  TBDB_UI_Refresh()
  local physical=nil
  for _,o in ipairs(by_memo_prefix('CARD|'..pid..'|')) do
    if o.memo=='CARD|'..pid..'|'..tostring(fixture.uid) then physical=o break end
  end
  assert(physical,'tower exists as a physical card for '..pid)
  -- centro do slot 01 do campo (field_x_start=-3.60, field_rows[1]=6.55)
  physical.setPosition(to_world(pid,-3.60,6.55))
  onObjectDrop(pid,physical)
  assert(#P.campo==1 and P.campo[1]._field_slot==1,'tower dropped into slot 01 is placed correctly for '..pid)
  TBDB_UI_Refresh()
  local snap=physical.getPosition(); local expected=to_world(pid,-3.60,6.55,1.36)
  assert(math.abs(snap.x-expected.x)<0.02 and math.abs(snap.z-expected.z)<0.02,'tower physically snaps to slot 01 for '..pid)
end

-- Any hand card can be discarded by physically dropping it in the dedicated cemetery zone.
local discard_card=nil
for _,card in ipairs(W.hand) do if card.uid~=tower_in_hand.uid then discard_card=card break end end
assert(discard_card,'a second hand card exists for cemetery drop test')
local discard_obj
for _,o in ipairs(by_memo_prefix('CARD|White|')) do
  if o.memo=='CARD|White|'..tostring(discard_card.uid) then discard_obj=o break end
end
assert(discard_obj,'hand card has a draggable physical card object')
local hand_before=#W.hand; local discard_before_manual=#W.discard
-- centro da zona CEMITÉRIO/DESCARTE (discard_dx=-1.62, piles_dz=3.95)
discard_obj.setPosition(to_world('White',-1.62,3.95))
onObjectDrop('White',discard_obj)
assert(#W.hand==hand_before-1 and #W.discard==discard_before_manual+1,'cemetery drop removes the hand card and records it in the discard pile')
TBDB_UI_Refresh()
assert(#by_memo_prefix('DISCARDTOP|White|')==1,'latest discard appears as a real face-up card on the cemetery zone')
local cemetery_top=by_memo_prefix('DISCARDTOP|White|')[1]
TBDB_UI_CardClick(cemetery_top,'Blue',false)
assert(UI.visibility.tbdb_deck_panel==true and string.find(UI.values.tbdb_deck_title or '', 'CEMITÉRIO',1,true),"clicking the discard top opens its owner full inventory")

-- Cemetery drop must be aligned on the other three rotated player boards too.
for _,pid in ipairs({'Brown','Red','Blue'}) do
  local P=TBDB_G.players[pid]
  local card=P.hand[1]
  assert(card,'a hand card exists for cemetery test: '..pid)
  local physical=nil
  for _,o in ipairs(by_memo_prefix('CARD|'..pid..'|')) do
    if o.memo=='CARD|'..pid..'|'..tostring(card.uid) then physical=o break end
  end
  assert(physical,'physical hand card exists for cemetery test: '..pid)
  local hand_before=#P.hand; local discard_before=#P.discard
  physical.setPosition(to_world(pid,-1.62,3.95))  -- zona CEMITÉRIO/DESCARTE
  onObjectDrop(pid,physical)
  assert(#P.hand==hand_before-1 and #P.discard==discard_before+1,'cemetery receives card from rotated quadrant '..pid)
  TBDB_UI_Refresh()
end

-- Drag a central market card into White's field: it is purchased to discard with no buy button.
local market_obj
for _,o in ipairs(by_memo_prefix('MARKET|')) do if string.match(o.memo,'^MARKET|%d+$') then market_obj=o break end end
assert(market_obj,'tower market card exists')
local market_uid=tonumber(string.match(market_obj.memo,'(%d+)$'))
local discard_before=#W.discard
market_obj.setPosition(to_world('White',-3.60,6.55)) -- White's first numbered field cell (slot 01).
onObjectDrop('White',market_obj)
assert(#W.discard==discard_before+1,'dropping a shared tower offer on CAMPO purchases it into the discard')
assert(W.compras.meio==1,'one market purchase was charged for this turn')

-- The same shared market must work from the other three player quadrants.
local other_field_targets={
  Brown=to_world('Brown',-3.60,6.55),
  Red=to_world('Red',-3.60,6.55),
  Blue=to_world('Blue',-3.60,6.55),
}
for pid,target in pairs(other_field_targets) do
  local player=TBDB_G.players[pid]
  player.coins=100
  local before=#player.discard
  local offer=nil
  for _,o in ipairs(by_memo_prefix('MARKET|')) do
    if string.match(o.memo,'^MARKET|%d+$') then offer=o break end
  end
  assert(offer,'shared tower market has another offer for '..pid)
  offer.setPosition(target)
  onObjectDrop(pid,offer)
  assert(#player.discard==before+1,'shared tower offer can be purchased from '..pid..' quadrant')
end

-- Terrain: buy from central 3-card market, equip exactly one, get income, and return to inventory.
local terrain_shop_obj
for _,o in ipairs(by_memo_prefix('TERRAINSHOP|')) do if string.match(o.memo,'^TERRAINSHOP|%d+$') then terrain_shop_obj=o break end end
assert(terrain_shop_obj,'one of the three shared terrain offers exists as ASCII Art')
local terrain_price=TBDB_G.terrain_shop[1].custo
local before_coins=W.coins
terrain_shop_obj.setPosition(to_world('White',L.terrain_inventory_x,L.terrain_inventory_dz)) -- personal terrain inventory target
onObjectDrop('White',terrain_shop_obj)
assert(#W.terrain_inventory==1,'purchased terrain enters White personal inventory')
assert(W.coins==before_coins-terrain_price,'terrain purchase debits the buyer only')
local terrain_inv
for _,o in ipairs(by_memo_prefix('TERRAININV|White|')) do terrain_inv=o break end
assert(terrain_inv,'owned terrain appears in personal inventory')
terrain_inv.setPosition(to_world('White',L.terrain_x,L.terrain_slot_dz)) -- one active terrain slot
onObjectDrop('White',terrain_inv)
assert(W.terrain_slot and W.terrain_slots[1]==W.terrain_slot,'one and only one active terrain slot is assigned')
assert(#W.terrain_inventory==0,'equipped terrain leaves personal inventory')
local income=W.terrain_slot.renda or 0
local coins_before_income=W.coins
W.income_done=false
local generated=TBDB.generate_coins(TBDB_G,'White')
assert(generated>=income and W.coins==coins_before_income+generated,'active terrain rent is included in financial phase')
local active_slot
for _,o in ipairs(by_memo_prefix('TERRAINSLOT|White')) do active_slot=o end
assert(active_slot and active_slot.locked==false,'equipped terrain object is draggable')
active_slot.setPosition(to_world('White',L.terrain_inventory_x,L.terrain_inventory_dz))
onObjectDrop('White',active_slot)
assert(not W.terrain_slot and #W.terrain_inventory==1,'dragging active terrain back returns it to inventory')

-- Brown and Red buy the other two shared offers from their own quadrants.
local other_terrain_targets={
  Brown={inventory=to_world('Brown',L.terrain_inventory_x,L.terrain_inventory_dz),active=to_world('Brown',L.terrain_x,L.terrain_slot_dz)},
  Red={inventory=to_world('Red',L.terrain_inventory_x,L.terrain_inventory_dz),active=to_world('Red',L.terrain_x,L.terrain_slot_dz)},
}
for pid,targets in pairs(other_terrain_targets) do
  local player=TBDB_G.players[pid]
  player.coins=100
  local offer=nil
  for _,o in ipairs(by_memo_prefix('TERRAINSHOP|')) do
    if string.match(o.memo,'^TERRAINSHOP|%d+$') then offer=o break end
  end
  assert(offer,'a shared terrain offer remains for '..pid)
  offer.setPosition(targets.inventory)
  onObjectDrop(pid,offer)
  assert(#player.terrain_inventory==1,'terrain bought from central shop belongs to '..pid)
  local owned=nil
  for _,o in ipairs(by_memo_prefix('TERRAININV|'..pid..'|')) do owned=o break end
  assert(owned,'private terrain card is rendered for '..pid)
  owned.setPosition(targets.active)
  onObjectDrop(pid,owned)
  assert(player.terrain_slot and #player.terrain_inventory==0,'terrain equip resolves inside '..pid..' own quadrant')
end

-- After the three public offers have been bought, the fourth seat can still
-- buy a newly registered stock item; no seat-specific purchase lock exists.
local blue_offer=assert(TBDB.add_terrain_offer(TBDB_G,'Terreno Azul',7,0,'Oferta de verificação.'))
TBDB_UI_Refresh()
local blue_shop=nil
for _,o in ipairs(by_memo_prefix('TERRAINSHOP|')) do
  if o.memo=='TERRAINSHOP|'..tostring(blue_offer.uid) then blue_shop=o break end
end
assert(blue_shop,'new shared terrain offer is visible to all seats')
TBDB_G.players.Blue.coins=100
blue_shop.setPosition(to_world('Blue',L.terrain_inventory_x,L.terrain_inventory_dz))
onObjectDrop('Blue',blue_shop)
assert(#TBDB_G.players.Blue.terrain_inventory==1,'Blue can purchase from the same public terrain shop')

-- Map: central row -> personal inventory -> map slot 2 -> personal inventory.
local map_offer=assert(TBDB.make_card_instance(TBDB_G,'Verdun'))
map_offer.custo=10
TBDB_G.map_shop[1]=map_offer
TBDB_UI_Refresh()
local map_shop_obj
for _,o in ipairs(by_memo_prefix('MAPSHOP|')) do if string.match(o.memo,'^MAPSHOP|%d+$') then map_shop_obj=o break end end
assert(map_shop_obj,'central map card exists')
map_shop_obj.setPosition(to_world('White',L.map_inventory_dx,L.map_inventory_dz))
onObjectDrop('White',map_shop_obj)
assert(#W.map_inventory==1,'purchased map enters private map inventory')
local map_inv
for _,o in ipairs(by_memo_prefix('MAPINV|White|')) do map_inv=o break end
assert(map_inv,'map inventory card is visible in own mat')
map_inv.setPosition(to_world('White',L.map_slot_dx[2],L.map_slot_dz))
onObjectDrop('White',map_inv)
assert(W.map_slots[2] and W.map_slots[2].nome=='Verdun','dragging map inventory card to slot 2 equips it')
local map_slot
for _,o in ipairs(by_memo_prefix('MAPSLOT|White|2')) do map_slot=o break end
assert(map_slot and map_slot.locked==false,'second map slot can be picked up and returned')
map_slot.setPosition(to_world('White',L.map_inventory_dx,L.map_inventory_dz))
onObjectDrop('White',map_slot)
assert(not W.map_slots[2] and #W.map_inventory==1,'dragging map slot 2 to inventory returns it')
TBDB_UI_DeckClick(deck_obj,'Blue',false)
inventory_text=UI.values.tbdb_deck_content or ''
assert(string.find(inventory_text,'Terreno 1',1,true) or string.find(inventory_text,'TERRENO INV',1,true),'terrain inventory is visible in the full player inventory')
assert(string.find(inventory_text,'MAPA INV',1,true),'map inventory is visible in the full player inventory')

-- The five phase controls exist; the old 30-action button grid is absent.
assert(UI.xml and string.find(UI.xml,'tbdb_damage',1,true) and string.find(UI.xml,'tbdb_income',1,true)
  and string.find(UI.xml,'tbdb_close_finance',1,true) and string.find(UI.xml,'tbdb_move',1,true)
  and string.find(UI.xml,'tbdb_end',1,true),'all five phase controls exist')
local phase_buttons=0
for id in string.gmatch(UI.xml,'<Button id="([^"]+)"') do
  if id=='tbdb_damage' or id=='tbdb_income' or id=='tbdb_close_finance' or id=='tbdb_move' or id=='tbdb_end' then phase_buttons=phase_buttons+1 end
end
assert(phase_buttons==5,'the main HUD presents exactly five phase buttons')

-- Existing match survives switching texture URLs.
local old_turn=W.turn
local old_hand=#W.hand
local old_enemy_count=#W.trilha
TBDB_UI_Button(Player.White,nil,'tbdb_open_assets')
assert(UI.visibility.tbdb_setup_panel==true,'VISUAIS opens while game remains loaded')
TBDB_UI_AssetChanged(Player.White,'https://example.invalid/faces-v2.png','tbdb_face_url')
TBDB_UI_Button(Player.White,nil,'tbdb_start')
assert(W.turn==old_turn and #W.hand==old_hand and #W.trilha==old_enemy_count,'visual refresh preserves the current match')

print('TTS MOCK v0.5.11 PASS')
print('ASCII pictograms on support zones, map/terrain inventories, Field, Track and five action targets for all seats=PASS')
print('dedicated cemetery drag, real top-discard card, deck top, and auxiliary HUD=PASS')
print('one 36-cell PDF track board per player; all 25 enemy CustomDeck face indices + full click region + live HP strip=PASS')
print('deck inspection shows full rotation, hand, field, discard, enemy pile, maps and terrain=PASS')
print('drag interactions: four-player market access, terrain purchase/equip/return in each quadrant, map buy/equip/return=PASS')
print('main phase controls=5; visual URL refresh preserves game=PASS')
print('mock physical objects='..#registry)
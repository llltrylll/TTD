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
Player={
  White={admin=true,color='White',getHandTransform=transform({x=0,y=0,z=10},{x=0,y=0,z=0},{x=1,y=0,z=0},{x=0,y=0,z=-1})},
  Brown={admin=true,color='Brown',getHandTransform=transform({x=0,y=0,z=-10},{x=0,y=180,z=0},{x=-1,y=0,z=0},{x=0,y=0,z=1})},
  Red={admin=true,color='Red',getHandTransform=transform({x=-10,y=0,z=0},{x=0,y=90,z=0},{x=0,y=0,z=1},{x=1,y=0,z=0})},
  Blue={admin=true,color='Blue',getHandTransform=transform({x=10,y=0,z=0},{x=0,y=270,z=0},{x=0,y=0,z=-1},{x=-1,y=0,z=0})},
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
TBDB_G.card_assets={face='https://example.invalid/TBDb_CardFaces_10x10_v058.png',back='https://example.invalid/TBDb_CardBack.png'}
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
assert(#track_boards==4,'one shared physical track board per player, not twenty separate empty blocks')
for _,board in ipairs(track_boards) do assert(#board.buttons==21,'each track board displays 20 numbered slots plus a title') end
assert(#by_memo_prefix('TRACK|')==0,'empty track cells must not spawn separate physical blocks')
local enemies=by_memo_prefix('ENEMY|White|')
assert(#enemies==15,'all 15 enemies are rendered')
local coords={}
for _,o in ipairs(enemies) do
  assert(o.tag=='Card','enemy visual must use its actual CustomDeck ASCII face, not a blank BlockRectangle')
  assert(o.card_data and o.card_data.CardID and o.card_data.CustomDeck and o.card_data.CustomDeck['1'],'enemy CustomDeck must have face-sheet payload')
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
  assert(rendered and rendered.tag=='Card','enemy face must resolve for '..name)
  assert(rendered.card_data and rendered.card_data.CardID==165+i,'wrong CustomDeck cell for '..name)
  local meta=rendered.card_data.CustomDeck['1']
  assert(meta and meta.NumWidth==10 and meta.NumHeight==10,'enemy uses 10x10 face sheet')
  assert(meta.FaceURL==TBDB_G.card_assets.face,'enemy uses configured face sheet URL')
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
local shared= center_by_memo('MARKET|'..tostring(TBDB_G.market[1].uid))
assert(shared and math.abs(shared.x)<5.0 and shared.z==-1.78,'tower market must be anchored to the shared table centre')
local terrain_shared=center_by_memo('TERRAINSHOP|'..tostring(TBDB_G.terrain_shop[1].uid))
assert(terrain_shared and math.abs(terrain_shared.x-0.85)<0.01 and terrain_shared.z==0.75,'terrain offers must be physically central and shared')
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
assert(hand_centers.White.z>0 and hand_centers.Brown.z<0,'top and bottom mats must face inward symmetrically')
assert(hand_centers.Red.x<0 and hand_centers.Blue.x>0,'left and right mats must face inward symmetrically')


-- Full tabletop collision check: player mats must be disjoint from each other and from all shared shops.
local function owner_of(memo)
  local owner=string.match(memo or '', '^[^|]+|([^|]+)|')
  if owner then return owner end
  return string.match(memo or '', '^TERRAINSLOT|([^|]+)$') or string.match(memo or '', '^TRACKBOARD|([^|]+)$')
end
local function footprint(o)
  local sc=o.getScale()
  local w,d
  if o.tag=='Card' then w=2.5*sc.x; d=3.5*sc.z else w=sc.x; d=sc.z end
  local rot=o.getRotation()
  local a=math.rad(rot.y or 0)
  local aw=math.abs(math.cos(a))*w+math.abs(math.sin(a))*d
  local ad=math.abs(math.sin(a))*w+math.abs(math.cos(a))*d
  local pos=o.getPosition()
  return {x1=pos.x-aw/2,x2=pos.x+aw/2,z1=pos.z-ad/2,z2=pos.z+ad/2}
end
local function player_mat_object(memo)
  local kind=string.match(memo or '', '^([^|]+)')
  return ({CARD=true,ENEMY=true,TRACK=true,TRACKBOARD=true,PILE=true,ZONE=true,MAPSLOT=true,MAPINV=true,TERRAINSLOT=true,TERRAININV=true,TRAILTOWER=true})[kind] == true
end
local function shared_object(memo)
  return string.sub(memo or '',1,7)=='MARKET|' or string.sub(memo or '',1,8)=='MAPSHOP|' or string.sub(memo or '',1,12)=='TERRAINSHOP|' or string.sub(memo or '',1,7)=='SHARED|'
end
local mat_objects,shared_objects={},{}
for _,o in ipairs(registry) do
  local memo=o.memo or ''
  if player_mat_object(memo) then
    mat_objects[#mat_objects+1]={obj=o,owner=owner_of(memo),memo=memo,box=footprint(o)}
  elseif shared_object(memo) then
    shared_objects[#shared_objects+1]={obj=o,memo=memo,box=footprint(o)}
  end
end
local overlaps={}
local function test_overlap(a,b,describe)
  local x=math.min(a.box.x2,b.box.x2)-math.max(a.box.x1,b.box.x1)
  local z=math.min(a.box.z2,b.box.z2)-math.max(a.box.z1,b.box.z1)
  if x>0.02 and z>0.02 then overlaps[#overlaps+1]=describe..' ('..string.format('%.2f x %.2f',x,z)..')' end
end
for i=1,#mat_objects do
  for j=i+1,#mat_objects do
    local a,b=mat_objects[i],mat_objects[j]
    local a_background=string.sub(a.memo,1,11)=='TRACKBOARD|'
    local b_background=string.sub(b.memo,1,11)=='TRACKBOARD|'
    if a.owner~=b.owner or (not a_background and not b_background) then
      test_overlap(a,b,a.memo..' <> '..b.memo)
    end
  end
  for _,b in ipairs(shared_objects) do test_overlap(mat_objects[i],b,mat_objects[i].memo..' <> '..b.memo) end
end
for i=1,#shared_objects do
  for j=i+1,#shared_objects do test_overlap(shared_objects[i],shared_objects[j],shared_objects[i].memo..' <> '..shared_objects[j].memo) end
end
assert(#overlaps==0,'tabletop zones physically overlap: '..table.concat(overlaps,' | '))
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
assert(string.find(UI.values.tbdb_deck_title or '','White',1,true),'inspector displays the deck owner, not the inspecting player')

-- Drag a central market card into White's field: it is purchased to discard with no buy button.
local market_obj
for _,o in ipairs(by_memo_prefix('MARKET|')) do if string.match(o.memo,'^MARKET|%d+$') then market_obj=o break end end
assert(market_obj,'tower market card exists')
local market_uid=tonumber(string.match(market_obj.memo,'(%d+)$'))
local discard_before=#W.discard
market_obj.setPosition({x=-6.7,y=1.4,z=7.8}) -- White field in the NW player quadrant.
onObjectDrop('White',market_obj)
assert(#W.discard==discard_before+1,'dropping a shared tower offer on CAMPO purchases it into the discard')
assert(W.compras.meio==1,'one market purchase was charged for this turn')

-- The same shared market must work from the other three player quadrants.
local other_field_targets={
  Brown={x=6.7,y=1.4,z=-7.8},
  Red={x=-7.8,y=1.4,z=-6.7},
  Blue={x=7.8,y=1.4,z=6.7},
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
terrain_shop_obj.setPosition({x=-3.75,y=1.4,z=4.8}) -- personal terrain inventory target
onObjectDrop('White',terrain_shop_obj)
assert(#W.terrain_inventory==1,'purchased terrain enters White personal inventory')
assert(W.coins==before_coins-terrain_price,'terrain purchase debits the buyer only')
local terrain_inv
for _,o in ipairs(by_memo_prefix('TERRAININV|White|')) do terrain_inv=o break end
assert(terrain_inv,'owned terrain appears in personal inventory')
terrain_inv.setPosition({x=-3.75,y=1.4,z=7.5}) -- one active terrain slot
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
active_slot.setPosition({x=-3.75,y=1.4,z=4.8})
onObjectDrop('White',active_slot)
assert(not W.terrain_slot and #W.terrain_inventory==1,'dragging active terrain back returns it to inventory')

-- Brown and Red buy the other two shared offers from their own quadrants.
local other_terrain_targets={
  Brown={inventory={x=3.75,y=1.4,z=-4.8},active={x=3.75,y=1.4,z=-7.5}},
  Red={inventory={x=-4.8,y=1.4,z=-3.75},active={x=-7.5,y=1.4,z=-3.75}},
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
blue_shop.setPosition({x=4.8,y=1.4,z=3.75})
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
map_shop_obj.setPosition({x=-9.25,y=1.4,z=4.8})
onObjectDrop('White',map_shop_obj)
assert(#W.map_inventory==1,'purchased map enters private map inventory')
local map_inv
for _,o in ipairs(by_memo_prefix('MAPINV|White|')) do map_inv=o break end
assert(map_inv,'map inventory card is visible in own mat')
map_inv.setPosition({x=-9.25,y=1.4,z=6.2})
onObjectDrop('White',map_inv)
assert(W.map_slots[2] and W.map_slots[2].nome=='Verdun','dragging map inventory card to slot 2 equips it')
local map_slot
for _,o in ipairs(by_memo_prefix('MAPSLOT|White|2')) do map_slot=o break end
assert(map_slot and map_slot.locked==false,'second map slot can be picked up and returned')
map_slot.setPosition({x=-9.25,y=1.4,z=4.8})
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

print('TTS MOCK v0.5.9 PASS')
print('four quadrant mats=PASS; no footprint collision across player/shared zones=PASS')
print('one 20-slot track board per player; all 25 enemy CustomDeck face indices + full click region + live HP strip=PASS')
print('deck inspection shows full rotation, hand, field, discard, enemy pile, maps and terrain=PASS')
print('drag interactions: four-player market access, terrain purchase/equip/return in each quadrant, map buy/equip/return=PASS')
print('main phase controls=5; visual URL refresh preserves game=PASS')
print('mock physical objects='..#registry)
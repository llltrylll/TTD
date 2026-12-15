local registry = {}
local next_id = 0
local function remove_obj(target)
  for i=#registry,1,-1 do if registry[i] == target then table.remove(registry,i) end end
end

Global = {}
Player = {
  White = {
    admin = true,
    color = 'White',
    getHandTransform = function()
      return {
        position={x=0,y=0,z=9},
        rotation={x=31,y=180,z=47},
        right={x=-1,y=0,z=0},
        forward={x=0,y=0,z=1},
        up={x=0,y=1,z=0},
      }
    end,
  }
}
UI = {
  setXml=function(xml) UI.xml=xml end,
  setValue=function(id,value) UI.values=UI.values or {}; UI.values[id]=value end,
  getValue=function(id) return (UI.values or {})[id] end,
  hide=function(id) UI.visibility=UI.visibility or {}; UI.visibility[id]=false end,
  show=function(id) UI.visibility=UI.visibility or {}; UI.visibility[id]=true end,
}
Wait={time=function(fn) fn() end}

local function object(kind)
  next_id=next_id+1
  local o={tag=kind,buttons={},tags={},rotation={x=0,y=0,z=0},position={x=0,y=0,z=0},scale={x=1,y=1,z=1}}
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
function getSeatedPlayers() return {'White'} end
function printToAll() end
function printToColor() end

-- Load the actual Global Lua in a mocked TTS host.
local source = arg[1] or 'Global.lua'
dofile(source)
TBDB_G.card_assets={face='https://example.invalid/faces.png',back='https://example.invalid/back.png'}
assert(TBDB.setup_normal(TBDB_G,{'White'},'Military Base','medio','Soldier lv1'))
local P=TBDB_G.players.White

-- Add 15 enemies to the same logical house. The visual rack must separate them.
for i=1,15 do assert(TBDB.spawn_enemy(TBDB_G,'White', i==1 and 'Slow' or 'Speed')) end
TBDB_UI_Refresh()

local enemy_objs={}
local enemy_one
for _,o in ipairs(registry) do
  local memo=o.memo or ''
  if string.match(memo,'^ENEMY|White|') then
    enemy_objs[#enemy_objs+1]=o
    if not enemy_one then enemy_one=o end
  end
end
assert(#enemy_objs==15,'all enemies should be rendered')
local seen={}
local seen_count=0
for _,o in ipairs(enemy_objs) do
  local p=o.getPosition()
  local key=string.format('%.3f:%.3f:%.3f',p.x,p.y,p.z)
  assert(not seen[key],'enemy markers overlap at identical coordinates')
  seen[key]=true
  seen_count=seen_count+1
  assert(o.rotation.x==0 and o.rotation.z==0,'enemy card/block must remain flat')
end

-- HP text must remain after transparent selection hitbox is added.
local hp_label=false
for _,b in ipairs(enemy_one.buttons) do
  if b.label and string.find(b.label,'HP ',1,true) then hp_label=true end
end
assert(hp_label,'enemy HP label was removed by its click hitbox')
local button_count=#enemy_one.buttons
assert(button_count>=3,'enemy should have multiple ASCII text lines plus a hitbox; got '..button_count)

-- Click enemy and hand card using the registered object memo.
TBDB_UI_CardClick(enemy_one,'White',false)
assert(P.target_uid==tonumber(string.match(enemy_one.memo,'(%d+)$')),'enemy click should select target')
local hand_obj
for _,o in ipairs(registry) do
  if string.match(o.memo or '', '^CARD|White|') and o.tag=='Card' then hand_obj=o break end
end
assert(hand_obj,'hand card Card object was created')
assert(hand_obj.rotation.x==0 and hand_obj.rotation.z==0,'hand card should be flat, yaw preserved')
TBDB_UI_CardClick(hand_obj,'White',false)
assert(P.selected and P.selected.zone=='hand','hand card click should select hand card')

-- Market cards must also be selectable for BUY / REMOVE buttons.
local market_obj
for _,o in ipairs(registry) do if string.match(o.memo or '', '^MARKET|') then market_obj=o break end end
assert(market_obj,'market card exists')
TBDB_UI_CardClick(market_obj,'White',false)
assert(P.selected and P.selected.zone=='market','market click should select market card')

-- Add an owned map into inventory; clicking it must select it for EQUIP.
local map_card=assert(TBDB.make_card_instance(TBDB_G,'Verdun'))
P.map_inventory[#P.map_inventory+1]=map_card
TBDB_UI_Refresh()
local map_obj
for _,o in ipairs(registry) do if string.match(o.memo or '', '^MAPINV|White|') then map_obj=o break end end
assert(map_obj,'map inventory Card object exists')
TBDB_UI_CardClick(map_obj,'White',false)
assert(P.selected and P.selected.zone=='map_inventory','map inventory click should select map')

-- Add terrain offer via UI admin callback, then select it physically and buy.
TBDB_UI_TerrainFieldChanged(Player.White,'Lote de Teste','tbdb_terrain_name')
TBDB_UI_TerrainFieldChanged(Player.White,'12','tbdb_terrain_cost')
TBDB_UI_TerrainFieldChanged(Player.White,'2','tbdb_terrain_income')
TBDB_UI_TerrainFieldChanged(Player.White,'Renda de 2 por turno','tbdb_terrain_effect')
TBDB_UI_AddTerrain(Player.White,nil,'tbdb_terrain_add')
assert(#TBDB_G.terrain_shop==1,'admin terrain offer should be added')
TBDB_UI_Refresh()
local terrain_shop_obj
for _,o in ipairs(registry) do if string.match(o.memo or '', '^TERRAINSHOP|') then terrain_shop_obj=o break end end
assert(terrain_shop_obj,'terrain shop offer has physical ASCII visual')
TBDB_UI_CardClick(terrain_shop_obj,'White',false)
assert(P.selected and P.selected.zone=='terrain_shop','terrain shop click should select offer')

-- Changing the texture URL in an active match must not reset game state.
local old_coins=P.coins
local old_turn=P.turn
local old_hand=#P.hand
local old_enemy_count=#P.trilha
TBDB_UI_Button(Player.White,nil,'tbdb_open_assets')
assert(UI.visibility.tbdb_setup_panel==true and UI.visibility.tbdb_hud_panel==false,'VISUAIS button should open asset setup without closing the match')
TBDB_UI_AssetChanged(Player.White,'https://example.invalid/faces-v2.png','tbdb_face_url')
TBDB_UI_AssetChanged(Player.White,'https://example.invalid/back.png','tbdb_back_url')
TBDB_UI_Button(Player.White,nil,'tbdb_start')
assert(P.coins==old_coins and P.turn==old_turn and #P.hand==old_hand and #P.trilha==old_enemy_count,'applying visuals must preserve turn, coins, hand and enemy queue')
assert(UI.visibility.tbdb_hud_panel==true and UI.visibility.tbdb_setup_panel==false,'applying visuals returns to HUD')
local found_new_sheet=false
for _,o in ipairs(registry) do
  if o.tag=='Card' and o.card_data and o.card_data.CustomDeck and o.card_data.CustomDeck['1'] then
    if o.card_data.CustomDeck['1'].FaceURL=='https://example.invalid/faces-v2.png' then found_new_sheet=true end
  end
end
assert(found_new_sheet,'existing match visuals must respawn with the updated face sheet URL')

-- Layout uses existing 10x10 images; all non-card units remain ASCII labels.
local all_ok=true
for _,o in ipairs(registry) do
  local memo=o.memo or ''
  if string.match(memo,'^ENEMY|') and o.tag~='BlockRectangle' then all_ok=false end
end
assert(all_ok,'enemy tokens should be ASCII blocks with live HP text, not static CustomDeck faces')

print('TTS MOCK PASS')
print('rendered enemies='..#enemy_objs..'; distinct enemy positions='..seen_count..'; ASCII HP buttons on enemy='..button_count)
print('card clicks=hand/market/map inventory; terrain create/select; flat card orientation=PASS')
print('VISUAIS asset refresh preserves active match state and rebuilds CustomDeck cards=PASS')
print('total mock objects='..#registry)
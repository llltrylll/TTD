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
  White=seat('White',0,-4,0), Brown=seat('Brown',2,3,180), Red=seat('Red',-3,1,0), Blue=seat('Blue',1,1,90),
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
function getSeatedPlayers() return {'White'} end
MSGS={}
function printToAll(m) MSGS[#MSGS+1]=tostring(m) end
function printToColor() end


local SOURCE=arg[1] or 'Global.lua'
dofile(SOURCE)
TBDB.ESCALA_PADRAO=2
TBDB_G.layout_scale=2
TBDB_G.card_assets={face="",back=""}
TBDB_G.card_assets={face="",back="https://example.invalid/TBDb_CardBack.png"}
TBDB_G.card_sheets={}
for i=1,12 do TBDB_G.card_sheets[i]="https://example.invalid/TBDb_Atlas800_"..string.format("%02d",i)..".png" end

-- 1) a tabela cobre os 100 nomes do catalogo (mesmos nomes do CSV)
local A=TBDB.CARD_ATLAS
local n=0; for _ in pairs(A) do n=n+1 end
assert(n==100,'CARD_ATLAS must cover 100 catalog names, got '..n)

-- 2) cada carta com arte cai dentro da folha (10 colunas; 7 linhas nas folhas 1..11, 3 na 12)
local used={}
local textured,missing=0,0
for name,e in pairs(A) do
  if e.missing then
    missing=missing+1
    assert(not TBDB.card_textured_for(name),'sem arte nao pode ser textura: '..name)
  else
    textured=textured+1
    assert(e.sheet>=1 and e.sheet<=12,'sheet out of range: '..name)
    local rows=(e.sheet==12) and 3 or 7
    assert(e.rows==rows,'rows wrong for '..name)
    assert(e.slot>=1 and e.slot<=10*rows,'slot out of sheet for '..name..': '..e.slot)
    local key=e.sheet..':'..e.slot
    assert(not used[key],'duas cartas na mesma casa do atlas: '..key..' ('..name..')')
    used[key]=true
    assert(TBDB.card_textured_for(name),'carta com arte deve ser texturizada: '..name)
  end
end
assert(textured==89 and missing==11,'expected 89 textured + 11 sem arte, got '..textured..' / '..missing)

-- 3) CardID do TTS = folha*100 + (casa-1): unico por carta
local ids={}
for name,e in pairs(A) do
  if not e.missing then
    local id=e.sheet*100+(e.slot-1)
    assert(not ids[id],'CardID duplicado: '..id)
    ids[id]=name
  end
end

-- 4) uma carta com arte real vira Card com a folha correta (e nao o bloco)
local sample=A["carta de moeda"]
assert(sample and sample.sheet==8 and sample.slot==38,'carta de moeda esta na folha 8, casa 38 (CSV)')
-- sniper de jogador (nao o vilao "Villan sniper"): lv1 na folha 7 casa 5; lv4 sem versao de jogador
assert(A["sniper lv1"].sheet==7 and A["sniper lv1"].slot==5,'sniper lv1 deve ser o de jogador (folha 7, casa 5)')
assert(A["sniper lv4"].missing,'sniper lv4 sem versao de jogador deve ser bloco com o nome')
-- 5) sem a folha da carta, ela nao vira textura mesmo com verso
TBDB_G.card_sheets[sample.sheet]=""
assert(not TBDB.card_textured_for("carta de moeda"),'sem a folha da carta, sem textura')
TBDB_G.card_sheets[sample.sheet]="https://example.invalid/TBDb_Atlas800_08.png"

-- 6) a rotina de assets automaticos reconhece as 12 folhas pelo nome
local base="https://raw.githubusercontent.com/llltrylll/TTD/teste-1/Assets/"
local listing={}
for i=1,12 do listing[#listing+1]={name=string.format("TBDb_Atlas800_%02d_%s.png",i,i==12 and "10x3" or "10x7"),type="file",download_url=base..string.format("TBDb_Atlas800_%02d.png",i),sha="abcdef12"..string.format("%02d",i)} end
local found=TBDB.auto_assets_from_listing(listing)
for i=1,12 do assert(found.sheets[i] and string.find(found.sheets[i],"?v=abcdef12",1,true),'sheet '..i..' recognized') end

-- 7) clique direito numa carta da mao: menu nativo com as acoes da regra (moeda, comprar, ...)
TBDB_G.players=TBDB_G.players or {}
TBDB_Teste4()
local P=TBDB_G.players.White
local moeda=nil
for _,c in ipairs(P.hand) do if c.nome=="Carta de moeda" then moeda=c end end
if not moeda then
  table.insert(P.hand,TBDB.make_card_instance and TBDB.make_card_instance(TBDB_G,"Carta de moeda") or nil)
end
TBDB_UI_Refresh()
local menu_obj
for _,o in ipairs(registry) do
  if o.memo and string.sub(o.memo,1,5)=="CARD|" and o.context_menu and #o.context_menu>0 then
    local labels={}
    for _,m in ipairs(o.context_menu) do labels[#labels+1]=m.label end
    if table.concat(labels,"|"):find("moeda",1,true) then menu_obj=o break end
  end
end
assert(menu_obj,'uma carta de moeda na mao deve ter menu de clique direito')
local labels={}; for _,m in ipairs(menu_obj.context_menu) do labels[#labels+1]=m.label end
assert(table.concat(labels,"|"):find("Gerar +1 moeda",1,true) and table.concat(labels,"|"):find("Comprar 1 carta",1,true),'carta de moeda oferece +1 moeda e comprar 1 carta: '..table.concat(labels,"|"))

-- acionar "Gerar +1 moeda" pelo menu: moeda sobe e a carta sai da mao
local coins_before=P.coins
local nh=#P.hand
for _,m in ipairs(menu_obj.context_menu) do if m.label=="Gerar +1 moeda" then m.fn("White") end end
assert(P.coins==coins_before+1,'Gerar +1 moeda deve somar 1 moeda: '..tostring(coins_before)..' -> '..tostring(P.coins))
assert(#P.hand==nh-1,'a carta usada sai da mao')

print("ATLAS800 v0.5.12 PASS: 100 nomes mapeados (89 com arte + 11 sem arte), casas dentro de cada folha (10x7 / 10x3), CardID unico, folhas reconhecidas no GitHub.")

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
TBDB.ESCALA_PADRAO=1
TBDB_G.layout_scale=1
TBDB_G.card_assets={face="",back=""}
TBDB_G.mat_assets={enabled=false}
TBDB_UI_Init()

local function by_memo(memo) for _,o in ipairs(registry) do if o.memo==memo then return o end end end
local function count(prefix) local n=0 for _,o in ipairs(registry) do if o.memo and string.sub(o.memo,1,#prefix)==prefix then n=n+1 end end return n end
local function kinds() local k={} for _,o in ipairs(registry) do k[o.tag]=(k[o.tag] or 0)+1 end return k end

-- 1. Uma pessoa, sem imagens de cartas: a partida COMECA (modo sem texturas)
TBDB_UI_Button(Player.White,nil,'tbdb_start')
assert(TBDB_G.setup and #TBDB_G.ordem==1,'a partida deveria iniciar sem URLs de cartas')
local warned=false
for _,m in ipairs(MSGS) do if string.find(m,'SEM TEXTURAS',1,true) then warned=true end end
assert(warned,'deveria avisar do modo sem texturas')
local k=kinds()
assert((k.Card or 0)==0 and (k.CardCustom or 0)==0,'sem URLs nao pode haver objeto Card')
assert(#registry>100,'trilha/campo/loja devem existir: '..#registry)
local hand=0
for _,o in ipairs(registry) do if o.memo and string.sub(o.memo,1,11)=='CARD|White|' then hand=hand+1 end end
assert(hand>=5,'mao deve aparecer como blocos: '..hand)

-- 2. TBDB_Teste4: quatro assentos de uma vez, cada um no seu lado
TBDB_Teste4()
assert(#TBDB_G.ordem==4)
for _,pid in ipairs({'White','Brown','Red','Blue'}) do
  assert(count('TRACKCELL|'..pid..'|')==36,pid..' sem as 36 casas')
  assert(count('FIELDCELL|'..pid..'|')==30,pid..' sem as 30 casas de campo')
end
local k2=kinds()
assert((k2.Card or 0)==0 and (k2.CardCustom or 0)==0)
local pos=by_memo('TRACKCELL|Red|36').position
assert(pos.x<-3,'trilha de Red deve ficar do lado oeste: '..pos.x)

-- 3. Com as imagens, as cartas voltam a ser Card de verdade, sem sobrar bloco
TBDB_G.card_assets={face='',back='https://example.invalid/b.png'}
for i=1,12 do TBDB_G.card_sheets=TBDB_G.card_sheets or {}; TBDB_G.card_sheets[i]='https://example.invalid/TBDb_Atlas800_'..string.format('%02d',i)..'.png' end
destroy=nil
TBDB_UI_Button(Player.White,nil,'tbdb_start')
local k3=kinds()
assert((k3.Card or 0)>0 or (k3.CardCustom or 0)>0,'com URLs devem existir cartas texturizadas')
print('SEM TEXTURAS v0.5.12 PASS: partida inicia sem imagens, 4 assentos via TBDB_Teste4, cartas texturizadas voltam com URLs ('..#registry..' objetos)')

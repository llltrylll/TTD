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
TBDB_G.card_assets={face="",back="https://example.invalid/TBDb_CardBack.png"}
TBDB_G.card_sheets={}
for i=1,12 do TBDB_G.card_sheets[i]="https://example.invalid/TBDb_Atlas800_"..string.format("%02d",i)..".png" end
TBDB_Teste4()
local out={}
local function fp(o)
  local sc=o.getScale(); local rot=o.getRotation(); local p=o.getPosition()
  local a=math.rad(rot.y or 0)
  local aw=math.abs(math.cos(a))*sc.x+math.abs(math.sin(a))*sc.z
  local ad=math.abs(math.sin(a))*sc.x+math.abs(math.cos(a))*sc.z
  return {memo=o.memo or "", tag=o.tag or "", x1=p.x-aw/2,x2=p.x+aw/2,z1=p.z-ad/2,z2=p.z+ad/2,y=p.y,yaw=rot.y or 0,sy=sc.y}
end
for _,o in ipairs(registry) do
  local f=fp(o)
  local m=f.memo
  out[#out+1]=string.format('%q,%q,%.4f,%.4f,%.4f,%.4f,%.4f,%.1f,%.4f',m,f.tag,f.x1,f.x2,f.z1,f.z2,f.y,f.yaw,f.sy)
end
local fh=io.open(os.getenv("DUMP_OUT") or "/tmp/mesa.csv","w")
fh:write("memo,tag,x1,x2,z1,z2,y,yaw,sy\n")
for _,l in ipairs(out) do fh:write(l.."\n") end
fh:close()
print("objects dumped: "..#out)

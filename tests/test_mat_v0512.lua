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
function getSeatedPlayers() return {'White','Brown','Red','Blue'} end
function printToAll() end
function printToColor() end

local SOURCE=arg[1] or 'Global.lua'
dofile(SOURCE)
TBDB.ESCALA_PADRAO=1  -- geometria de projeto (escala 1); a escala 2 tem teste proprio
TBDB_G.layout_scale=1
TBDB_G.card_assets={face='https://example.invalid/TBDb_CardFaces_10x10_v0511.png',back='https://example.invalid/TBDb_CardBack.png'}
local maps={White='Military Base',Brown='Mythical Shore',Red='Western',Blue='Chaos'}
assert(TBDB.setup_normal(TBDB_G,{'White','Brown','Red','Blue'},maps,'medio',{White='Soldier lv1',Brown='Scolt lv1',Red='Masckman lv1',Blue='Anarquista lv1'}))
TBDB_UI_Init()

-- ======================================================================
-- v0.5.12: tapetes visuais. Confere POSIÇÃO e TAMANHO contra as coordenadas
-- reais dos objetos nativos, nos quatro assentos, e a ausência de botões falsos.
-- ======================================================================
local fixture=dofile(arg[2] or 'tests/fixtures/mat_geometry_v0512.lua')
local SEATS={'White','Brown','Red','Blue'}
local function approx(a,b,tol,msg) assert(math.abs(a-b)<=tol,(msg or 'value')..': '..tostring(a)..' vs '..tostring(b)) end

local function by_memo(memo)
  for _,o in ipairs(registry) do if o.memo==memo then return o end end
end
local function count_memo_prefix(prefix)
  local n=0
  for _,o in ipairs(registry) do if string.sub(o.memo or '',1,#prefix)==prefix then n=n+1 end end
  return n
end
local function to_local(pid,x,z)
  local f=Player[pid].getHandTransform()
  local dx,dz=x-f.position.x,z-f.position.z
  return dx*f.right.x+dz*f.right.z, dx*f.forward.x+dz*f.forward.z
end
local function local_rect(pid,o)
  -- tamanho local: o bloco é girado só em yaw, então largura segue "right" do assento
  local sc=o.getScale()
  local lx,lz=to_local(pid,o.getPosition().x,o.getPosition().z)
  local w,d=sc.x,sc.z
  if o.tag=='Custom_Tile' then local b=o.getBoundsNormalized().size; w,d=b.x,b.z end
  if o.tag=='Card' then w,d=2.5*sc.x,3.5*sc.z end
  return {cx=lx,cz=lz,w=w,d=d}
end
local function find_item(list,id) for _,it in ipairs(list) do if it.id==id then return it end end error('fixture item missing: '..id) end

-- Qualquer refresh anterior pode ter deixado objetos; força um ciclo limpo.
TBDB_UI_Refresh()
local before_count=#registry
TBDB_UI_Refresh()
assert(#registry==before_count,'a second refresh must not create or destroy objects (no churn)')

-- 1) Peças do assento (como no jogo físico: MÃO/AÇÕES, BASE, TRILHA), separadas, com folga.
local L=TBDB.player_layout('White')
local MAT_W=L.mat_x_max-L.mat_x_min
local base_url='https://raw.githubusercontent.com/llltrylll/TTD/teste-1/Assets/'
local TILES={
  {id='hand', key='PLAYERMAT_HAND|',file='TBDb_Tapete_Mao_v0.5.12.png'},
  {id='base', key='PLAYERMAT|',     file='TBDb_Tapete_Base_v0.5.12.png'},
  {id='track',key='PLAYERMAT_TRACK|',file='TBDb_Tapete_Trilha_v0.5.12.png'},
}
local mats={}   -- mats[pid][id]
for _,pid in ipairs(SEATS) do
  mats[pid]={}
  for _,t in ipairs(TILES) do
    local o=by_memo(t.key..pid)
    assert(o,t.id..' tile missing for '..pid)
    assert(o.tag=='Custom_Tile',t.id..' must be a textured Custom_Tile')
    assert(o.card_data.CustomImage.ImageURL==base_url..t.file,t.id..' tile URL')
    assert(o.card_data.CustomImage.CustomTile.Stretch==true,'texture must stretch to the full tile')
    assert(o.locked==true and o.interactable==false,'tile must be locked and non-interactable (never blocks cards or drags)')
    assert(#o.buttons==0,'tile carries no buttons: no fake buttons')
    assert(o.tags['tbdb_v056_visual'] and o.tags['tbdb_mat_tile'],'tile tags')
    local f=fixture.tiles[t.id]
    local b=o.getBoundsNormalized().size
    approx(b.x,f.x2-f.x1,0.005,pid..' '..t.id..' width'); approx(b.z,f.z2-f.z1,0.005,pid..' '..t.id..' depth'); approx(b.y,0.035,0.001,pid..' '..t.id..' thickness')
    local r=local_rect(pid,o)
    approx(r.cx,(f.x1+f.x2)/2,0.005,pid..' '..t.id..' local x'); approx(r.cz,(f.z1+f.z2)/2,0.005,pid..' '..t.id..' local z')
    approx(o.getPosition().y,0.84,0.001,pid..' '..t.id..' height')
    mats[pid][t.id]=o
  end
  assert(mats[pid].hand.scale.x~=MAT_W,'calibration must have corrected the nominal scale (mock base is 2.4)')
  -- folga visível entre peças consecutivas (a mesa aparece entre elas) e nada de sobreposição
  local th,tb,tt=fixture.tiles.hand,fixture.tiles.base,fixture.tiles.track
  assert(tb.z1-th.z2>=0.08,pid..' hand and base tiles must be separated by a visible gap')
  assert(th.z1==L.mat_z_min and tb.z2==L.mat_z_max,'hand+base tiles span the board footprint')
  assert(tt.x1-tb.x2>=0.4,pid..' track tile is a separate piece beside the board (gap '..(tt.x1-tb.x2)..')')
  assert(tb.x1==L.mat_x_min and tb.x2==L.mat_x_max and th.x1==tb.x1,pid..' board is centred on the seat axis')
end
assert(count_memo_prefix('PLAYERMAT')==12,'3 tiles x 4 seats')

-- 2) Os quatro tapetes de jogador não se sobrepõem entre si nem ao tapete central.
local function world_rect(o)
  local pos=o.getPosition(); local b=o.getBoundsNormalized().size
  local a=math.rad(o.getRotation().y or 0)
  local aw=math.abs(math.cos(a))*b.x+math.abs(math.sin(a))*b.z
  local ad=math.abs(math.sin(a))*b.x+math.abs(math.cos(a))*b.z
  return {x1=pos.x-aw/2,x2=pos.x+aw/2,z1=pos.z-ad/2,z2=pos.z+ad/2}
end
local function overlap(a,b) return math.min(a.x2,b.x2)-math.max(a.x1,b.x1)>0.02 and math.min(a.z2,b.z2)-math.max(a.z1,b.z1)>0.02 end
local center_mat=by_memo('SHARED|CENTRAL_MAT')
assert(center_mat and center_mat.tag=='Custom_Tile','shop mat missing')
assert(#center_mat.buttons==0 and center_mat.locked and center_mat.interactable==false)
assert(center_mat.card_data.CustomImage.ImageURL==base_url..'TBDb_Tapete_Loja_v0.5.12.png','shop mat URL')
local cb=center_mat.getBoundsNormalized().size
approx(cb.x,TBDB.SHOP_LAYOUT.mat_w,0.005,'shop mat width'); approx(cb.z,TBDB.SHOP_LAYOUT.mat_d,0.005,'shop mat depth')
approx(center_mat.getPosition().x,0,0.001,'shop x'); approx(center_mat.getPosition().z,0,0.001,'shop z')
local all_tiles={}
for _,a in ipairs(SEATS) do for _,t in ipairs(TILES) do all_tiles[#all_tiles+1]={name=a..'/'..t.id,r=world_rect(mats[a][t.id])} end end
for i,x in ipairs(all_tiles) do
  assert(not overlap(world_rect(center_mat),x.r),'shop mat overlaps '..x.name)
  for j=i+1,#all_tiles do assert(not overlap(x.r,all_tiles[j].r),'tiles overlap '..x.name..' / '..all_tiles[j].name) end
end

-- 3) Cada moldura do tapete cai exatamente sobre o objeto nativo correspondente.
local pairs_player={
  {'pile:DECK','PILE|%s|DECK'},{'pile:DISCARD','PILE|%s|DISCARD'},{'pile:INNOVATION','PILE|%s|INNOVATION'},
  {'pile:INVOCATION','PILE|%s|INVOCATION'},{'pile:EXTRAS','PILE|%s|EXTRAS'},
  {'mapslot:1','MAPSLOT|%s|1'},{'mapslot:2','MAPSLOT|%s|2'},{'mapinv','MAPINVZONE|%s'},
  {'terrain','TERRAINSLOT|%s'},{'terraininv','TERRAININVZONE|%s'},
  {'fieldboard','FIELDBOARD|%s'},{'trackboard','TRACKBOARD|%s'},
}
local checked=0
for _,pid in ipairs(SEATS) do
  for _,p in ipairs(pairs_player) do
    local frame=find_item(fixture.player,p[1])
    local o=by_memo(string.format(p[2],pid)); assert(o,'object missing '..string.format(p[2],pid))
    local r=local_rect(pid,o)
    approx(r.cx,(frame.x1+frame.x2)/2,0.02,pid..' '..p[1]..' center x')
    approx(r.cz,(frame.z1+frame.z2)/2,0.02,pid..' '..p[1]..' center z')
    approx(r.w,frame.x2-frame.x1,0.03,pid..' '..p[1]..' width')
    approx(r.d,frame.z2-frame.z1,0.03,pid..' '..p[1]..' depth')
    -- e está inteiro dentro de UMA peça (a da sua faixa)
    local owner=(string.match(p[1],'^pile') or string.match(p[1],'^map') or string.match(p[1],'^terrain') or p[1]=='fieldboard') and 'base' or 'track'
    local tf=fixture.tiles[owner]
    assert(r.cx-r.w/2>=tf.x1-0.001 and r.cx+r.w/2<=tf.x2+0.001,pid..' '..p[1]..' leaves its tile in x')
    assert(r.cz-r.d/2>=tf.z1-0.001 and r.cz+r.d/2<=tf.z2+0.001,pid..' '..p[1]..' leaves its '..owner..' tile in z')
    checked=checked+1
  end
  -- barra de ações: só a faixa em Z é desenhada (os botões são nativos)
  local ab=local_rect(pid,by_memo('ACTIONBAR|'..pid)); local band=find_item(fixture.player,'band:02')
  approx(ab.cz,(band.z1+band.z2)/2,0.02,pid..' action band z'); approx(ab.d,band.z2-band.z1,0.03,pid..' action band depth')
  local th=fixture.tiles.hand; local tbase=fixture.tiles.base
  -- layout v0.5.12: barra de ações fica na faixa do tapete base (acima da mão)
  assert(ab.cz-ab.d/2>=tbase.z1 and ab.cz+ab.d/2<=tbase.z2,pid..' action bar inside the base tile')
  -- cabeçalho do jogador fica na borda da mesa, à frente do tapete da mão (sem sobrepor)
  local hdr=local_rect(pid,by_memo('PLAYERHEADER|'..pid))
  assert(hdr.cz+hdr.d/2<=th.z1+0.001 and hdr.cz-hdr.d/2>=-0.001,pid..' header sits on the seat edge, in front of the hand tile')
  -- mão: todas as cartas ficam dentro da moldura tracejada
  local hand=find_item(fixture.player,'hand'); local n=0
  for _,o in ipairs(registry) do
    if string.sub(o.memo or '',1,#('CARD|'..pid..'|'))=='CARD|'..pid..'|' then
      local lx,lz=to_local(pid,o.getPosition().x,o.getPosition().z)
      -- cartas da mão: dentro da faixa do tapete da mão (layout v0.5.12: z 0.40..2.20)
      if math.abs(lx)<4 and lz>hand.z1-0.1 and lz<hand.z2+0.1 then
        local hr=local_rect(pid,o)
        assert(hr.cx-hr.w/2>=hand.x1-0.04 and hr.cx+hr.w/2<=hand.x2+0.04 and hr.cz-hr.d/2>=hand.z1-0.04 and hr.cz+hr.d/2<=hand.z2+0.04,
          pid..' hand card extends outside the hand frame')
        n=n+1
      end
    end
  end
  assert(n>=5,pid..' expected the dealt hand inside the hand frame, saw '..n)
end
assert(checked==48,'48 native zones aligned with their frames (12 x 4 seats)')

-- 4) Lojas centrais: cada oferta cai numa moldura do tapete central (coordenadas do mundo).
local matched={}
for _,o in ipairs(registry) do
  local m=o.memo or ''
  if string.match(m,'^MARKET|') or string.match(m,'^MAPSHOP|') or string.match(m,'^TERRAINSHOP|') then
    local sc=o.getScale(); local w,d=sc.x,sc.z
    if o.tag=='Card' then w,d=2.5*sc.x,3.5*sc.z end
    local found
    for _,it in ipairs(fixture.shop) do
      if it.kind~='mat' and math.abs((it.x1+it.x2)/2-o.getPosition().x)<0.02 and math.abs((it.z1+it.z2)/2-o.getPosition().z)<0.02 then found=it end
    end
    assert(found,'central offer without a frame: '..m)
    approx(w,found.x2-found.x1,0.03,m..' width'); approx(d,found.z2-found.z1,0.03,m..' depth')
    assert(not matched[found.id],'two offers on one frame: '..found.id); matched[found.id]=true
  end
end
local n=0; for _ in pairs(matched) do n=n+1 end
assert(n==12,'12 central offers aligned with 12 frames (6 towers, 3 maps, 3 terrains), got '..n)

-- 5) Nenhum botão falso: o tapete não desenha caixas de ação nem números de casas.
for _,list in ipairs({fixture.player,fixture.shop}) do
  for _,it in ipairs(list) do
    assert(it.kind~='action' and it.kind~='field' and it.kind~='track','duplicated native control drawn: '..it.id)
  end
end
assert(#by_memo('FIELDBOARD|White').buttons==0 and #by_memo('TRACKBOARD|White').buttons==0,'no positional grid buttons; cells are native objects')

-- 6) Orientação: o yaw do tapete reproduz os eixos locais (x=direita, z=frente) usados por local_to_world.
for _,pid in ipairs(SEATS) do
  local f=Player[pid].getHandTransform()
  for _,t in ipairs(TILES) do
  local a=math.rad(by_memo(t.key..pid).getRotation().y)
  approx(math.sin(a),f.forward.x,0.001,pid..' tile +z axis x'); approx(math.cos(a),f.forward.z,0.001,pid..' tile +z axis z')
  approx(math.cos(a),f.right.x,0.001,pid..' tile +x axis x'); approx(-math.sin(a),f.right.z,0.001,pid..' tile +x axis z')
  end
end
-- 6b) Rotação do assento: o tapete segue o yaw de cada assento.
local want_yaw={White=0,Brown=180,Red=90,Blue=270}
for pid,yaw in pairs(want_yaw) do for _,t in ipairs(TILES) do approx(mats[pid][t.id].getRotation().y,yaw,0.001,pid..' '..t.id..' yaw') end end

-- 7) yaw de calibração (caso a imagem saia girada no TTS real): 180 mantém a pegada.
TBDB_G.mat_assets.yaw=180
TBDB_UI_Refresh()
for pid,yaw in pairs(want_yaw) do
  local o=by_memo('PLAYERMAT|'..pid)
  approx(o.getRotation().y,(yaw+180)%360,0.001,pid..' mat yaw offset')
  local r=local_rect(pid,o); approx(r.cx,0,0.005,pid..' x after yaw'); approx(r.w,MAT_W,0.005,pid..' width after yaw')
  approx(r.d,fixture.tiles.base.z2-fixture.tiles.base.z1,0.005,pid..' depth after yaw')
end
TBDB_G.mat_assets.yaw=0
TBDB_UI_Refresh()

-- 8) Retorno exato ao comportamento v0.5.11 quando o tapete é desligado.
TBDB_G.mat_assets.enabled=false
TBDB_UI_Refresh()
assert(by_memo('SHARED|CENTRAL_MAT')==nil,'central mat removed when disabled')
for _,pid in ipairs(SEATS) do
  local o=by_memo('PLAYERMAT|'..pid)
  assert(o and o.tag=='BlockRectangle','plain v0.5.11 block returns for '..pid)
  approx(o.scale.x,MAT_W,0.001); approx(o.scale.z,L.mat_z_max-L.mat_z_min,0.001)
end
assert(count_memo_prefix('PLAYERMAT')==4,'only the single v0.5.11 block per seat remains')
TBDB_G.mat_assets.enabled=true
TBDB_G.mat_assets.base='ftp://invalid'
TBDB_UI_Refresh()
assert(by_memo('PLAYERMAT|White').tag=='BlockRectangle','invalid URL falls back to the plain block')
TBDB_G.mat_assets.base=''
TBDB_UI_Refresh()
assert(by_memo('PLAYERMAT|White').tag=='Custom_Tile' and by_memo('SHARED|CENTRAL_MAT'),'mats return after re-enabling')
assert(count_memo_prefix('PLAYERMAT')==12,'exactly three tiles per seat after toggling')
-- uma URL inválida só numa peça solta essa peça, sem derrubar as outras
TBDB_G.mat_assets.track='not a url'
TBDB_UI_Refresh()
assert(by_memo('PLAYERMAT_TRACK|White')==nil and by_memo('PLAYERMAT_HAND|White') and by_memo('PLAYERMAT|White').tag=='Custom_Tile','a bad URL drops only that tile')
TBDB_G.mat_assets.track=''
TBDB_UI_Refresh()
assert(count_memo_prefix('PLAYERMAT')==12)


-- Comandos de diagnóstico do console não podem falhar.
local printed={}
local old_print=printToAll
printToAll=function(msg) printed[#printed+1]=tostring(msg) end
function getObjects() return registry end
TBDB_SeatReport(); TBDB_MatDiagnostic()
printToAll=old_print
local seen_ok,seen_bad=0,0
for _,m in ipairs(printed) do
  if string.find(m,'erro ',1,true) or string.find(m,'NÃO ENCONTRADO',1,true) or string.find(m,'FORA DO LUGAR',1,true) then seen_bad=seen_bad+1 end
  if string.find(m,' OK',1,true) or string.find(m,'dist_centro',1,true) then seen_ok=seen_ok+1 end
end
assert(seen_bad==0,'diagnostic commands reported a problem')
assert(seen_ok>=4,'diagnostic commands produced output ('..seen_ok..')')

-- Exporta as pegadas reais dos objetos (para tools/gerar_previa.py). Só roda com TBDB_DUMP=<arquivo>.
local dump_path=os.getenv('TBDB_DUMP')
if dump_path and dump_path~='' then
  local out={}
  local function add(scope,memo,x,z,w,d,tag) out[#out+1]=string.format('{"scope":"%s","memo":"%s","x":%.4f,"z":%.4f,"w":%.4f,"d":%.4f,"tag":"%s"}',scope,memo,x,z,w,d,tag) end
  for _,pid in ipairs(SEATS) do
    for _,o in ipairs(registry) do
      local m=o.memo or ''
      local tail=string.match(m,'^[A-Z_]+|'..pid..'|?') and true
      if tail then
        local r=local_rect(pid,o); add(pid,m,r.cx,r.cz,r.w,r.d,o.tag)
      end
    end
  end
  for _,o in ipairs(registry) do
    local m=o.memo or ''
    if string.match(m,'^MARKET|') or string.match(m,'^MAPSHOP|') or string.match(m,'^TERRAINSHOP|') or string.match(m,'^SHARED|CENTRAL_[A-Z]+_MARKET') or m=='SHARED|SHOP_BURN' then
      local sc=o.getScale(); local w,d=sc.x,sc.z
      if o.tag=='Card' then w,d=2.5*sc.x,3.5*sc.z end
      add('world',m,o.getPosition().x,o.getPosition().z,w,d,o.tag)
    end
  end
  local f=assert(io.open(dump_path,'w')); f:write('['..table.concat(out,',\n')..']'); f:close()
end

print('MAT v0.5.12 PASS: 3 separate tiles x 4 seats + shop mat, 4 seats x 12 native zones aligned, 12 shop offers aligned, calibration, yaw, fallback, no fake buttons ('..checked..' zone checks)')

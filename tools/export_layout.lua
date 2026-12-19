-- Exporta o layout real de um assento (player_layout) do Global.lua em JSON.
-- Uso: texlua tools/export_layout.lua Global.lua > layout.json
-- O gerador de tapetes (tools/gerar_tapete.py) desenha a partir deste JSON,
-- de modo que o tapete nunca fica com cópias manuais das coordenadas.

Global = {}
Player = {}
UI = {setXml = function() end, setValue = function() end, hide = function() end, show = function() end}
Wait = {time = function() end}
function printToAll() end
function printToColor() end
function getObjectsWithTag() return {} end
function getSeatedPlayers() return {} end

dofile(arg[1] or "Global.lua")
assert(TBDB and TBDB.player_layout, "TBDB.player_layout não está exportado pelo Global.lua")

local function encode(v)
  local t = type(v)
  if t == "number" then
    if v == math.floor(v) then return string.format("%d", v) end
    return string.format("%.6f", v)
  elseif t == "string" then
    return '"' .. v:gsub('\\', '\\\\'):gsub('"', '\\"') .. '"'
  elseif t == "boolean" then
    return tostring(v)
  elseif t == "table" then
    local n = 0
    for _ in pairs(v) do n = n + 1 end
    if n == #v then
      local out = {}
      for i, x in ipairs(v) do out[i] = encode(x) end
      return "[" .. table.concat(out, ",") .. "]"
    end
    local keys = {}
    for k in pairs(v) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    local out = {}
    for _, k in ipairs(keys) do
      local value = v[k]
      if value == nil then value = v[tonumber(k)] end
      out[#out + 1] = encode(k) .. ":" .. encode(value)
    end
    return "{" .. table.concat(out, ",") .. "}"
  end
  error("tipo não exportável: " .. t)
end

assert(TBDB.mat_tile_spans, "TBDB.mat_tile_spans não está exportado pelo Global.lua")
local layout = TBDB.player_layout("White")
layout.tiles = TBDB.mat_tile_spans(layout)
-- centros das casas da trilha do PDF (coordenadas locais do assento)
layout.track_cells = {}
for n = 1, #TBDB.TRAIL_PDF do
  local x, z = TBDB.track_cell_xz(layout, n)
  layout.track_cells[n] = {x = x, z = z}
end
io.write(encode({versao = TBDB.VERSAO, layout = layout, shop = TBDB.SHOP_LAYOUT}), "\n")

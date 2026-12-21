-- =====================================================================
-- TBDb - motor de regras e modo normal (v0.5.12 tapetes visuais ASCII)
-- Lógica pura: não usa nada do Tabletop Simulator, por isso dá para testar fora dele.
-- Escrito para Lua 5.2 (é o que o Tabletop Simulator usa): sem //, goto, operadores de bit.
-- =====================================================================
TBDB = {}

-- Toda mensagem do TBDb tambem vai para o Console do sistema (tecla ~), nao so para o chat.
-- Sem isso, quem esta com o console aberto nao ve o resultado de lua TBDB_SeatReport().
if type(printToAll)=="function" and not TBDB_PRINT_WRAPPED then
  TBDB_PRINT_WRAPPED=true
  local base_print_all=printToAll
  printToAll=function(msg,color)
    pcall(base_print_all,msg,color)
    if type(log)=="function" then pcall(log,tostring(msg)) end
  end
end

do
local M = TBDB
M.VERSAO = "0.5.12"
-- Regras do PDF: loja do meio com 6 torres; trilha de 36 casas (p.4).
M.MARKET_SIZE = 6
M.TRAIL_LEN_PDF = 36
-- Numeração mostrada ao jogador: os inimigos ENTRAM na casa 36 e a trilha TERMINA na casa 1
-- (pedido do usuário). Internamente pos=1 é a entrada e pos=trail_len o fim; só o número
-- exibido é invertido: casa_num(pos) = 37 - pos.
function M.casa_num(pos) return M.TRAIL_LEN_PDF + 1 - (tonumber(pos) or 1) end

-- sorteio (os testes trocam esta função por uma fixa)
M.rng = function(n) return math.random(n) end

-- ---------------------------------------------------------------------
-- utilidades
-- ---------------------------------------------------------------------
local function norm(s)
  s = string.lower(tostring(s or ""))
  s = string.gsub(s, "^%s+", "")
  s = string.gsub(s, "%s+$", "")
  s = string.gsub(s, "%s+", " ")
  return s
end

local function copy(t)
  if type(t) ~= "table" then return t end
  local r = {}
  for k, v in pairs(t) do r[k] = copy(v) end
  return r
end

-- "scolt lv4" -> "scolt" (para saber se duas cartas são cópias uma da outra)
local function base_name(s)
  local r = string.gsub(norm(s), " lv%d+$", "")
  return r
end

local function num(n)
  if n == math.floor(n) then return string.format("%d", n) end
  return string.format("%.1f", n)
end

local function say(G, msg) G.saida[#G.saida + 1] = msg end

local function remove_by_uid(list, uid)
  for i, x in ipairs(list) do
    if x.uid == uid then
      table.remove(list, i)
      return x
    end
  end
  return nil
end

local function new_uid(G)
  G.uid = (G.uid or 0) + 1
  return G.uid
end

-- ---------------------------------------------------------------------
-- BANCO DE CARTAS (texto, sem imagem)
-- Para adicionar uma carta nova basta copiar uma linha de def{...} e mudar os números.
-- tags: chaves minúsculas sem acento. Valor true = só liga; número = o "X" da habilidade.
--   hunter, critico, critico_plus, perfurar, h, hplus, b, adrenalina, cx=10,
--   militar, militar_plus, combo=4, solo, permanecer, enfraquecer, lentidao=1,
--   area_plus, fortaleza, recarga
-- arq: linear | bruto | area | suporte | invocacao. Elite é legado e não usado pelo set padrão.
-- ---------------------------------------------------------------------
M.CARTAS = {}
local function def(c) M.CARTAS[norm(c.nome)] = c end
M.def = def

-- =====================================================================
-- SET BÁSICO DO PDF (modo padrão; cartas transcritas para teste textual)
-- Os preços/estatísticas abaixo seguem as tabelas e os decks iniciais do PDF.
-- Cartas cujo efeito exige outra mecânica continuam visíveis, mas não são
-- inventadas: o texto aparece na carta e a execução fica assinalada no log.
-- =====================================================================

-- Recursos
 def{nome="Carta de moeda", tipo="recurso", custo=1, familia="recurso_moeda",
     efeito="Escolha: gerar 1 moeda OU comprar 1 carta do deck.", acao="moeda"}
 def{nome="Carta de caveira", tipo="recurso", familia="recurso_caveira",
     efeito="Recurso raro / sujeira de deck. Sem efeito automático documentado.", acao="caveira"}
 def{nome="Carta de Recursos", tipo="recurso", custo=2, familia="recurso_coringa",
     efeito="Escolha: gerar 1 moeda OU ser considerada uma caveira.", acao="coringa"}

-- Torres básicas (origem Tower Battles, salvo Market, cuja origem no PDF é Tower Blitz)
 def{nome="Scolt lv1", tipo="torre", lv=1, familia="scolt", custo=0, evol=1, dano=4, atks=1, moeda=1, arq="linear", efeito="+1 moeda"}
 def{nome="Scolt lv2", tipo="torre", lv=2, familia="scolt", custo=3, evol=3, dano=8, atks=1, moeda=3, arq="linear", efeito="+3 moedas"}
 def{nome="Scolt lv3", tipo="torre", lv=3, familia="scolt", custo=7, evol=5, dano=16, atks=1, moeda=5, arq="linear", efeito="+5 moedas"}
 def{nome="Scolt lv4", tipo="torre", lv=4, familia="scolt", custo=12, evol=8, dano=20, atks=1, moeda=8, arq="linear", efeito="+8 moedas"}
 def{nome="Scolt lv5", tipo="torre", lv=5, familia="scolt", custo=18, dano=25, atks=1, arq="linear", efeito="H, Hunter", tags={h=true,hunter=true}}

 def{nome="Sniper lv1", tipo="torre", lv=1, familia="sniper", custo=5, evol=3, dano=3, dano_distancia=9, atks=1, arq="bruto", efeito="3 dano comum / 9 dano à distância"}
 def{nome="Sniper lv2", tipo="torre", lv=2, familia="sniper", custo=8, evol=5, dano=4, dano_distancia=12, atks=1, arq="bruto", efeito="4 dano comum / 12 dano à distância"}
 def{nome="Sniper lv3", tipo="torre", lv=3, familia="sniper", custo=12, evol=7, dano=5, dano_distancia=15, atks=1, arq="bruto", efeito="H, +1 moeda", tags={h=true}, moeda=1}
 def{nome="Sniper lv4", tipo="torre", lv=4, familia="sniper", custo=18, evol=10, dano=6, dano_distancia=24, atks=1, arq="bruto", efeito="H, +2 moedas", tags={h=true}, moeda=2}
 def{nome="Sniper lv5", tipo="torre", lv=5, familia="sniper", custo=25, dano=8, dano_distancia=40, atks=1, arq="bruto", efeito="H, +3 moedas", tags={h=true}, moeda=3}

 def{nome="Soldier lv1", tipo="torre", lv=1, familia="soldier", custo=5, evol=1, dano=4, atks=3, moeda=3, arq="linear", efeito="+3 moedas"}
 def{nome="Soldier lv2", tipo="torre", lv=2, familia="soldier", custo=8, evol=3, dano=10, atks=3, moeda=4, arq="linear", efeito="+4 moedas"}
 def{nome="Soldier lv3", tipo="torre", lv=3, familia="soldier", custo=15, evol=7, dano=10, atks=3, moeda=5, arq="linear", efeito="+5 moedas, H", tags={h=true}}
 def{nome="Soldier lv4", tipo="torre", lv=4, familia="soldier", custo=25, evol=12, dano=15, atks=6, moeda=6, arq="linear", efeito="+6 moedas, H", tags={h=true}}
 def{nome="Soldier lv5", tipo="torre", lv=5, familia="soldier", custo=45, dano=25, atks=7, moeda=8, arq="linear", efeito="+8 moedas, H, Militar", tags={h=true,militar=true}}

 def{nome="Commander lv1", tipo="torre", lv=1, familia="commander", custo=12, evol=10, dano=0, atks=1, arq="suporte", efeito="Remova 1 carta. (efeito de suporte ainda manual)"}
 def{nome="Commander lv2", tipo="torre", lv=2, familia="commander", custo=24, evol=24, dano=0, atks=1, arq="suporte", efeito="Remova 1 carta. (efeito de suporte ainda manual)"}
 def{nome="Commander lv3", tipo="torre", lv=3, familia="commander", custo=48, evol=50, dano=0, atks=1, arq="suporte", efeito="Remova 1 carta; +1 Commander Rage (invocação não automatizada)"}
 def{nome="Commander lv4", tipo="torre", lv=4, familia="commander", custo=96, evol=120, dano=0, atks=1, arq="suporte", efeito="+1 Jeep do Paraguai e +1 Commander Rage (não automatizado)"}
 def{nome="Commander lv5", tipo="torre", lv=5, familia="commander", custo=192, dano=0, atks=1, arq="suporte", efeito="+1 Jeep do Paraguai, +1 Commander Rage e +1 caça (não automatizado)"}

 def{nome="Masckman lv1", tipo="torre", lv=1, familia="masckman", custo=12, evol=4, dano=14, atks=1, moeda=5, arq="linear", efeito="+5 moedas"}
 def{nome="Masckman lv2", tipo="torre", lv=2, familia="masckman", custo=18, evol=10, dano=26, atks=1, moeda=8, arq="linear", efeito="+8 moedas, H", tags={h=true}}
 def{nome="Masckman lv3", tipo="torre", lv=3, familia="masckman", custo=30, evol=25, dano=45, atks=1, moeda=12, arq="linear", efeito="+12 moedas, H+", tags={h=true,hplus=true}}
 def{nome="Masckman lv4", tipo="torre", lv=4, familia="masckman", custo=50, evol=45, dano=50, atks=1, moeda=16, arq="linear", efeito="+16 moedas, H+", tags={h=true,hplus=true}}
 def{nome="Masckman lv5", tipo="torre", lv=5, familia="masckman", custo=85, dano=135, atks=1, moeda=20, arq="linear", efeito="+20 moedas, H+, Crítico", tags={h=true,hplus=true,critico=true}}

 def{nome="Anarquista lv1", tipo="torre", lv=1, familia="anarquista", custo=14, evol=5, dano=3, atks=1, arq="suporte", efeito="+1 Android (invocação ainda não automatizada)"}
 def{nome="Patrol lv1", tipo="torre", lv=1, familia="patrol", custo=8, evol=3, dano=0, atks=1, moeda=5, arq="invocacao", efeito="+1 Jeepão lv1, +5 moedas (invocação ainda não automatizada)"}
 def{nome="Farm lv1", tipo="torre", lv=1, familia="farm", custo=5, evol=2, dano=0, atks=1, moeda=25, arq="suporte", efeito="+25 moedas"}
 def{nome="Farm lv2", tipo="torre", lv=2, familia="farm", custo=10, evol=5, dano=0, atks=1, moeda=50, arq="suporte", efeito="+50 moedas"}
 def{nome="Market lv1", tipo="torre", lv=1, familia="market", custo=6, evol=3, dano=0, atks=1, moeda=20, arq="suporte", origem="Tower Blitz", efeito="+20 moedas; descarte 1 moeda para +1 ataque (bônus de ataque ainda manual)"}

 def{nome="Shotgun lv1", tipo="torre", lv=1, familia="shotgun", custo=3, evol=3, dano=7, atks=1, moeda=6, arq="linear", efeito="+6 moedas, múltiplos alvos (2; alvo múltiplo ainda não automatizado)", tags={alvos=2}}
 def{nome="Shotgun lv2", tipo="torre", lv=2, familia="shotgun", custo=6, evol=8, dano=14, atks=1, moeda=7, arq="linear", efeito="+7 moedas, múltiplos alvos (2; alvo múltiplo ainda não automatizado)", tags={alvos=2}}
 def{nome="Enforcer lv1", tipo="torre", lv=1, familia="enforcer", custo=12, evol=5, dano=30, atks=1, moeda=1, arq="linear", efeito="+1 moeda"}
 def{nome="Enforcer lv2", tipo="torre", lv=2, familia="enforcer", custo=18, evol=10, dano=35, atks=1, moeda=2, arq="linear", efeito="+2 moedas"}
 def{nome="Commando lv1", tipo="torre", lv=1, familia="commando", custo=15, evol=10, dano=25, atks=1, arq="linear", efeito="Recarga", tags={recarga=true}}
 def{nome="Commando lv2", tipo="torre", lv=2, familia="commando", custo=25, evol=15, dano=35, atks=1, arq="linear", moeda=5, efeito="Recarga, +5 moedas", tags={recarga=true}}
 def{nome="Fragger lv1", tipo="torre", lv=1, familia="fragger", custo=1, evol=1, dano=2, atks=1, moeda=5, arq="linear", efeito="+5 moedas"}
 def{nome="Fragger lv2", tipo="torre", lv=2, familia="fragger", custo=2, evol=2, dano=4, atks=1, moeda=7, arq="area", efeito="+7 moedas"}
 def{nome="Tuber lv1", tipo="torre", lv=1, familia="tuber", custo=8, evol=3, dano=8, atks=1, arq="linear", efeito="8 dano inicial / 8 dano final em área (dano final não automatizado)"}
 def{nome="Scarecrow", tipo="torre", familia="scarecrow", custo=15, dano=0, atks=1, arq="suporte", efeito="Afastar e Medo (selecione um inimigo e use as ações do HUD)", tags={afastar=true,medo=1}}
 def{nome="Cryogunner lv1", tipo="torre", lv=1, familia="cryogunner", custo=4, evol=2, dano=0, atks=1, moeda=5, arq="linear", efeito="Afastar, +5 moedas", tags={afastar=true}}
 def{nome="Cryogunner lv2", tipo="torre", lv=2, familia="cryogunner", custo=6, evol=5, dano=0, atks=1, moeda=10, arq="linear", efeito="Afastar, +10 moedas", tags={afastar=true}}
 def{nome="Cryogunner lv3", tipo="torre", lv=3, familia="cryogunner", custo=10, evol=8, dano=12, atks=1, moeda=0, arq="area", efeito="Afastar; área", tags={afastar=true}}
 def{nome="Cryogunner lv4", tipo="torre", lv=4, familia="cryogunner", custo=20, evol=14, dano=30, atks=1, arq="area", efeito="Afastar; área", tags={afastar=true}}
 def{nome="Cryogunner lv5", tipo="torre", lv=5, familia="cryogunner", custo=40, dano=65, atks=1, moeda=0, arq="area", efeito="Afastar; área", tags={afastar=true}}

 def{nome="Shotgun lv3", tipo="torre", lv=3, familia="shotgun", custo=12, evol=14, dano=28, atks=1, moeda=8, arq="linear", efeito="+8 moedas, múltiplos alvos (3; alvo múltiplo ainda não automatizado)", tags={alvos=3}}
 def{nome="Fragger lv3", tipo="torre", lv=3, familia="fragger", custo=3, evol=6, dano=6, atks=1, moeda=9, arq="area", efeito="+9 moedas, H", tags={h=true}}
 def{nome="Fragger lv4", tipo="torre", lv=4, familia="fragger", custo=6, dano=12, atks=1, moeda=11, arq="area", efeito="+11 moedas, H", tags={h=true}}
 def{nome="Tuber lv2", tipo="torre", lv=2, familia="tuber", custo=16, evol=6, dano=8, atks=1, arq="linear", efeito="8 dano inicial / 16 dano final em área (dano final não automatizado)"}
 def{nome="Patrol lv2", tipo="torre", lv=2, familia="patrol", custo=16, evol=4, dano=0, atks=1, moeda=10, arq="invocacao", efeito="+1 Jeepão lv2, +10 moedas (invocação não automatizada)"}
 def{nome="Barraca lv1", tipo="torre", lv=1, familia="barraca", custo=10, evol=4, dano=0, atks=1, moeda=5, arq="invocacao", efeito="+1 M4zin lv1, +5 moedas (invocação não automatizada)"}
 def{nome="Barraca lv2", tipo="torre", lv=2, familia="barraca", custo=20, evol=7, dano=0, atks=1, moeda=10, arq="invocacao", efeito="+1 M4zin lv2, +10 moedas (invocação não automatizada)"}
 def{nome="Mercenary lv1", tipo="torre", lv=1, familia="mercenary", custo=8, evol=3, dano=4, atks=1, moeda=10, arq="linear", efeito="+10 moedas"}
 def{nome="Mercenary lv2", tipo="torre", lv=2, familia="mercenary", custo=12, evol=6, dano=24, atks=1, moeda=12, arq="linear", efeito="+12 moedas"}
 def{nome="Mercenary lv3", tipo="torre", lv=3, familia="mercenary", custo=20, evol=15, dano=48, atks=1, moeda=14, arq="linear", efeito="+14 moedas, CX2", tags={cx=2}}
 def{nome="Snowballer lv1", tipo="torre", lv=1, familia="snowballer", custo=1, evol=8, dano=5, atks=1, arq="linear", efeito="Afastar", tags={afastar=true}}
 def{nome="Snowballer lv2", tipo="torre", lv=2, familia="snowballer", custo=2, evol=8, dano=10, atks=1, arq="linear", efeito="Afastar", tags={afastar=true}}
 def{nome="Mortal lv1", tipo="torre", lv=1, familia="mortal", custo=8, evol=3, dano=8, atks=1, arq="bruto", efeito="4 dano em área / 8 no alvo (divisão de dano não automatizada)"}
 def{nome="Mortal lv2", tipo="torre", lv=2, familia="mortal", custo=16, evol=4, dano=26, atks=1, arq="bruto", efeito="4 dano em área / 26 no alvo (divisão de dano não automatizada)"}
 def{nome="Farm lv3", tipo="torre", lv=3, familia="farm", custo=120, evol=120, dano=0, atks=1, moeda=100, arq="suporte", efeito="+100 moedas"}
 def{nome="Farm lv4", tipo="torre", lv=4, familia="farm", custo=240, evol=280, dano=0, atks=1, moeda=250, arq="suporte", efeito="+250 moedas"}
 def{nome="Farm lv5", tipo="torre", lv=5, familia="farm", custo=480, dano=0, atks=1, moeda=500, arq="suporte", efeito="+500 moedas"}
 def{nome="Enforcer lv3", tipo="torre", lv=3, familia="enforcer", custo=28, evol=25, dano=40, atks=1, moeda=3, arq="linear", efeito="+3 moedas, H", tags={h=true}}

-- Inimigos do conjunto normal (PDF, páginas 18–19 e 25–27)
 def{nome="Normal", tipo="inimigo", hp=4, mov=2, recurso=4, efeitos={}}
 def{nome="Speed", tipo="inimigo", hp=3, mov=3, efeitos={speedy=true}}
 def{nome="Slow", tipo="inimigo", hp=16, mov=1, recurso=10, efeitos={}}
 def{nome="Boss 1", tipo="inimigo", hp=250, mov=2, recurso=25, boss=true, efeitos={}}
 def{nome="Final Wave", tipo="inimigo", hp=1, mov=1, recurso=100, final_wave=true, efeitos={}}
 def{nome="Mystery", tipo="inimigo", hp=10, mov=2, efeitos={mystery=true}}
 def{nome="Hidden", tipo="inimigo", hp=10, mov=3, hidden=true, recurso=5, efeitos={}}
 def{nome="Boss 2", tipo="inimigo", hp=1600, mov=1, recurso=120, boss=true, imune={afastar=true}, efeitos={}}
 def{nome="Lightning", tipo="inimigo", hp=120, mov=5, efeitos={}}
 def{nome="Necromancer", tipo="inimigo", hp=200, mov=2, efeitos={necromancer=true}}
 def{nome="Summon", tipo="inimigo", hp=7, mov=3, efeitos={}}
 def{nome="Boss 3", tipo="inimigo", hp=3000, mov=3, recurso=320, boss=true, efeitos={}}
 def{nome="Lava", tipo="inimigo", hp=120, mov=2, efeitos={lava=true}}
 def{nome="Petrified", tipo="inimigo", hp=60, mov=0, efeitos={}}
 def{nome="Hidden Boss", tipo="inimigo", hp=800, mov=3, hidden=true, recurso=80, boss=true, efeitos={}}
 -- Hidden 2 (p. 25) tem Evasivo 2; o PDF não o marca com H.
 def{nome="Hidden 2", tipo="inimigo", hp=20, mov=2, efeitos={evasivo=2}}
 def{nome="Boss 4", tipo="inimigo", hp=7400, mov=2, recurso=550, boss=true, efeitos={}}
 def{nome="Toxic", tipo="inimigo", hp=140, mov=2, efeitos={toxic=true}}
 def{nome="Fire Spirits", tipo="inimigo", hp=700, mov=3, efeitos={fire_spirits=true}}
 def{nome="Slime", tipo="inimigo", hp=560, mov=1, efeitos={slime=true}}
 def{nome="Goo", tipo="inimigo", hp=120, mov=2, efeitos={}}
 def{nome="Mystery 2", tipo="inimigo", hp=100, mov=2, efeitos={mystery2=true}}
 def{nome="Necromancer Boss", tipo="inimigo", hp=15000, mov=2, boss=true, efeitos={necromancer_boss=true}}
 def{nome="Guardian", tipo="inimigo", hp=60000, mov=1, efeitos={guardian=true}}
 def{nome="Void", tipo="inimigo", hp=250000, mov=1, efeitos={imune_total=true}}

function M.find_card(name) return M.CARTAS[norm(name)] end

function M.list_cards()
  local r = {}
  for _, c in pairs(M.CARTAS) do r[#r + 1] = c.nome .. " (" .. c.tipo .. ")" end
  table.sort(r)
  return r
end

-- ---------------------------------------------------------------------
-- ganchos de efeitos únicos dos inimigos
-- ---------------------------------------------------------------------
local function to_front(P, e)
  remove_by_uid(P.trilha, e.uid)
  table.insert(P.trilha, 1, e)
end

local function make_spawned_enemy(G, name, pos, wave)
  local c = M.find_card(name)
  if not c or c.tipo ~= "inimigo" then return nil end
  local e = copy(c)
  e.uid = new_uid(G)
  e.hp_max = e.hp
  e.pos = pos or 1
  e.wave = wave or 0
  e.armadura = e.armadura or 0
  e.recurso = e.recurso or 0
  e.efeitos = e.efeitos or {}
  e.imune = e.imune or {}
  e.st = {evasivo=0, barreira=0}
  e.in_pile = false
  return e
end

local function insert_track_enemy(P, e, index)
  if not e then return end
  if index and index >= 1 and index <= (#P.trilha + 1) then
    table.insert(P.trilha, index, e)
  else
    P.trilha[#P.trilha + 1] = e
  end
end

M.ON_ENTER = {
  speedy = function(G, P, e)
    to_front(P, e)
    say(G, "  " .. e.nome .. " entra como primeiro da wave")
  end,
  fire_spirits = function(G, P, e)
    remove_by_uid(P.trilha, e.uid)
    insert_track_enemy(P, e, 2)
    say(G, "  Fire Spirits entra como segundo inimigo da trilha")
  end,
}

-- Efeitos de morte usados nas waves do modo normal.
M.ON_DEATH = {
  toxic = function(G, P, e, owner)
    for _, t in ipairs(owner.campo) do
      if t.arq ~= "bruto" then t.desativada = true end
    end
    for _, t in ipairs(owner.trilha_torres or {}) do
      if t.arq ~= "bruto" then t.desativada = true end
    end
    say(G, "  Toxic: torres de " .. owner.id .. " desativadas, exceto Bruto")
  end,
  mystery = function(G, P, e, owner, was_in_pile, old_index)
    local options = {"Normal", "Speed", "Boss 1", "Slow", "Hidden"}
    local name = options[M.rng(#options)]
    local replacement = make_spawned_enemy(G, name, e.pos or 1, e.wave)
    if replacement then
      if was_in_pile then
        replacement.in_pile = true
        table.insert(P.enemy_pile, 1, replacement)
        say(G, "  Mystery se transforma em " .. name .. " no topo da pilha")
      else
        insert_track_enemy(P, replacement, old_index)
        for effect_name in pairs(replacement.efeitos or {}) do
          local enter_hook = M.ON_ENTER[effect_name]
          if enter_hook then enter_hook(G, P, replacement) end
        end
        say(G, "  Mystery se transforma em " .. name .. " na trilha")
      end
    end
  end,
  mystery2 = function(G, P, e, owner, was_in_pile, old_index)
    local options = {"Toxic", "Lightning", "Boss 2", "Boss 3", "Hidden Boss"}
    local name = options[M.rng(#options)]
    local replacement = make_spawned_enemy(G, name, e.pos or 1, e.wave)
    if replacement then
      if was_in_pile then
        replacement.in_pile = true
        table.insert(P.enemy_pile, 1, replacement)
        say(G, "  Mystery 2 se transforma em " .. name .. " no topo da pilha")
      else
        insert_track_enemy(P, replacement, old_index)
        say(G, "  Mystery 2 se transforma em " .. name .. " na trilha")
      end
    end
  end,
  lava = function(G, P, e, owner, was_in_pile)
    local spawned = make_spawned_enemy(G, "Petrified", was_in_pile and 1 or (e.pos or 1), e.wave)
    if spawned then
      insert_track_enemy(P, spawned, 1)
      say(G, "  Lava invoca Petrified na casa " .. tostring(M.casa_num(spawned.pos)))
    end
  end,
  slime = function(G, P, e, owner, was_in_pile)
    local pos = was_in_pile and 1 or (e.pos or 1)
    for i = 1, 4 do
      local spawned = make_spawned_enemy(G, "Goo", pos, e.wave)
      insert_track_enemy(P, spawned, 1)
    end
    say(G, "  Slime invoca 4 Goo na casa " .. tostring(M.casa_num(pos)))
  end,
}

-- ---------------------------------------------------------------------
-- estado do jogo
-- ---------------------------------------------------------------------
function M.new_game(opts)
  opts = opts or {}
  return {
    versao = M.VERSAO,
    trail_len = opts.trail_len or M.TRAIL_LEN_PDF,
    players = {}, ordem = {}, mods = {}, saida = {}, uid = 0,
    market = {}, map_shop = {}, terrain_shop = {}, setup = false, modo = "padrao",
    dificuldade = "medio", mapa_inicial = "Mythical Shore",
  }
end

function M.add_player(G, pid)
  if G.players[pid] then return G.players[pid] end
  local P = {
    id = pid, coins = 0, abates = 0, eliminado = false,
    trilha = {},          -- inimigos, na ordem da wave (1 = primeiro a ser atacado)
    campo = {},           -- torres lançadas neste turno
    trilha_torres = {},   -- torres posicionadas na trilha
    descarte = {},
    compras = {meio = 0, mapa = 0},
    deck = {}, hand = {}, discard = {}, used = {}, enemy_pile = {},
    turn = 0, map = nil, bank = 0, coins_generated = 0,
    selected = nil, target_uid = nil, purchase_meio = false,
    evolved = {}, moved_this_turn = false, completed_waves = 0,
    terrain_inventory = {}, terrain_slot = nil, terrain_slots = {},
    waves_total = 0, victory = false, first_wave_complete = false,
    damage_done = false, income_done = false, finance_closed = false,
  }
  G.players[pid] = P
  G.ordem[#G.ordem + 1] = pid
  return P
end

function M.spawn_enemy(G, pid, name)
  local P = G.players[pid]
  local c = M.find_card(name)
  if not c or c.tipo ~= "inimigo" then return nil, "inimigo desconhecido: " .. tostring(name) end
  local e = copy(c)
  e.uid = new_uid(G)
  e.hp_max = e.hp
  e.pos = 1
  e.armadura = e.armadura or 0
  e.recurso = e.recurso or 0
  e.efeitos = e.efeitos or {}
  e.imune = e.imune or {}
  e.st = {evasivo = 0, barreira = 0}
  P.trilha[#P.trilha + 1] = e
  say(G, "[" .. pid .. "] entra na trilha: " .. e.nome .. " (HP " .. num(e.hp) .. ", mov " .. num(e.mov or 0) .. ")")
  for nome in pairs(e.efeitos) do
    local h = M.ON_ENTER[nome]
    if h then h(G, P, e) end
  end
  return e
end

local function make_tower(G, name)
  local c = M.find_card(name)
  if not c or c.tipo ~= "torre" then return nil, "torre desconhecida: " .. tostring(name) end
  local t = copy(c)
  t.uid = new_uid(G)
  t.tags = t.tags or {}
  t.dano = t.dano or 0
  t.atks = t.atks or 1
  t.arq = t.arq or "linear"
  t.desativada = false
  return t
end

function M.play_tower(G, pid, name)
  local t, err = make_tower(G, name)
  if not t then return nil, err end
  local P = G.players[pid]
  P.campo[#P.campo + 1] = t
  say(G, "[" .. pid .. "] lança " .. t.nome .. " no campo")
  return t
end

function M.play_tower_trail(G, pid, name, casa)
  local t, err = make_tower(G, name)
  if not t then return nil, err end
  if not t.hp then return nil, t.nome .. " não tem HP, então não vai para a trilha" end
  t.hp_max = t.hp
  t.pos = casa or G.trail_len
  local P = G.players[pid]
  P.trilha_torres[#P.trilha_torres + 1] = t
  say(G, "[" .. pid .. "] posiciona " .. t.nome .. " na trilha (casa " .. num(M.casa_num(t.pos)) .. ", HP " .. num(t.hp) .. ")")
  return t
end

-- ---------------------------------------------------------------------
-- alvos e cálculo de dano
-- ---------------------------------------------------------------------
local function can_target(t, e)
  if e.hp <= 0 then return false end
  if e.hidden and not (t.tags.h or t.tags.hplus) then return false end
  if e.blindado and not t.tags.b then return false end
  return true
end

local function targets_of(P, t, only)
  local r = {}
  if only then
    if can_target(t, only) then r[1] = only end
    return r
  end
  for _, e in ipairs(P.trilha) do
    if can_target(t, e) then r[#r + 1] = e end
  end
  -- A pilha só pode ser atingida quando a trilha está realmente vazia.
  -- Não basta não haver alvos válidos: um inimigo Hidden/Blindado ainda ocupa a trilha
  -- e não autoriza a torre a ignorá-lo e acertar a carta do topo da pilha.
  if #P.trilha == 0 and t.arq ~= "area" and P.enemy_pile and P.enemy_pile[1] and can_target(t, P.enemy_pile[1]) then
    r[#r + 1] = P.enemy_pile[1]
  end
  return r
end

local function calc_pool(owner, t, vis)
  local d = (t.dano or 0) + (t.bonus_dano or 0)
  local tg = t.tags
  if tg.militar or tg.militar_plus then
    local bn = base_name(t.nome)
    for _, o in ipairs(owner.campo) do
      if o ~= t then
        if tg.militar_plus then
          d = d + (o.dano or 0)
        elseif base_name(o.nome) == bn then
          d = d + (o.dano or 0)
        end
      end
    end
  end
  if tg.combo then d = d + tg.combo * vis end
  if tg.solo then
    local outros = #owner.campo + #owner.trilha_torres - 1
    if outros > 0 then d = math.floor(d / 2) end
  end
  return d
end

local function destroy_trail_tower(G, Q, tt)
  remove_by_uid(Q.trilha_torres, tt.uid)
  Q.descarte[#Q.descarte + 1] = tt.nome -- compatibilidade com o status legado
  local original = tt._card_instance
  if original then
    Q.discard = Q.discard or {}
    Q.discard[#Q.discard + 1] = original
  end
  say(G, "  " .. tt.nome .. " de " .. Q.id .. " foi destruída e vai para o descarte")
end

local function kill_enemy(G, P, owner, t, e, ctx)
  local was_in_pile = e.in_pile and true or false
  local old_index = nil
  for i, x in ipairs(P.trilha) do if x.uid == e.uid then old_index = i break end end
  remove_by_uid(P.trilha, e.uid)
  if P.enemy_pile then remove_by_uid(P.enemy_pile, e.uid) end
  e.hp = 0
  owner.abates = owner.abates + 1
  say(G, "  x " .. e.nome .. " eliminado")
  if (e.recurso or 0) > 0 then
    local mult = 1
    if t and t.tags.cx then mult = t.tags.cx end
    local ganho = e.recurso * mult
    owner.coins = owner.coins + ganho
    owner.coins_generated = (owner.coins_generated or 0) + ganho
    local extra = ""
    if mult > 1 then extra = " (CX" .. num(mult) .. ")" end
    say(G, "    +" .. num(ganho) .. " moedas para " .. owner.id .. extra)
  end
  for nome in pairs(e.efeitos) do
    local h = M.ON_DEATH[nome]
    if h then h(G, P, e, owner, was_in_pile, old_index) end
  end
  if e.boss then
    say(G, "  ** BOSS derrotado: renovar a loja de mapas **")
    if M.refresh_map_shop then M.refresh_map_shop(G) end
  end
  if e.final_wave then
    owner.completed_waves = math.max(owner.completed_waves or 0, e.wave or 0)
    owner.first_wave_complete = (owner.completed_waves >= 1)
    say(G, "  === WAVE " .. tostring(e.wave or owner.completed_waves) .. " concluída ===")
  end
  if ctx then
    ctx.kills = ctx.kills + 1
    if t and t.tags.adrenalina then ctx.attacks = ctx.attacks + 1 end
  end
end

-- aplica um ataque (com "pool" de dano) em um inimigo; devolve a sobra do dano
local function hit(G, P, owner, t, e, pool, ctx)
  local ef = e.efeitos
  local tg = t.tags

  -- ataques ignorados
  if (ef.evasivo or 0) > e.st.evasivo then
    e.st.evasivo = e.st.evasivo + 1
    say(G, "  " .. e.nome .. " ignorou o ataque (Evasivo)")
    return 0
  end
  if (ef.barreira or 0) > e.st.barreira then
    e.st.barreira = e.st.barreira + 1
    say(G, "  " .. e.nome .. " ignorou o ataque (Barreira)")
    return 0
  end
  if ef.evasao and M.rng(6) <= ef.evasao then
    say(G, "  " .. e.nome .. " desviou do ataque (Evasão)")
    return 0
  end

  e.st.congelado = nil -- recebeu 1 ataque: descongela

  -- multiplicadores
  local m = 1
  local sem_recurso = (e.recurso or 0) == 0
  local crit = false
  if tg.critico_plus then
    crit = sem_recurso or e.boss
  elseif tg.critico then
    crit = sem_recurso and not e.boss
  end
  if crit then m = m * 2 end
  if not ef.imune_total then
    if e.st.dobro_prox then m = m * 2; e.st.dobro_prox = nil end
    if e.st.dobro_turno then m = m * 2 end
  end
  if ef.resist_linear and t.arq == "linear" then m = m * 0.5 end
  if ef.resist_area and (t.arq == "area" or tg.area_plus) then m = m * 0.5 end

  local dealt = pool * m
  local need = e.hp
  if not tg.perfurar then need = need + e.armadura end

  if dealt >= need then
    ctx.dealt = ctx.dealt + need
    local consumido = math.ceil(need / m)
    local sobra = pool - consumido
    if sobra < 0 then sobra = 0 end
    say(G, "  " .. t.nome .. " -> " .. e.nome .. ": " .. num(dealt) .. " de dano (x" .. num(m) .. ")")
    local era_h = e.hidden
    kill_enemy(G, P, owner, t, e, ctx)
    if tg.hplus and era_h then sobra = ctx.pool0 end
    return sobra
  end

  if tg.perfurar then
    e.hp = e.hp - dealt
  else
    local a = math.min(e.armadura, dealt)
    e.armadura = e.armadura - a
    e.hp = e.hp - (dealt - a)
  end
  ctx.dealt = ctx.dealt + dealt
  if e.in_pile then
    remove_by_uid(P.enemy_pile, e.uid)
    e.in_pile = nil
    e.pos = 1
    table.insert(P.trilha, 1, e)
    say(G, "  " .. e.nome .. " desceu da pilha para a trilha")
    for effect_name in pairs(e.efeitos or {}) do
      local enter_hook = M.ON_ENTER[effect_name]
      if enter_hook then enter_hook(G, P, e) end
    end
  end
  say(G, "  " .. t.nome .. " -> " .. e.nome .. ": " .. num(dealt) .. " de dano (x" .. num(m) .. ") | HP "
    .. num(e.hp) .. "/" .. num(e.hp_max) .. (e.armadura > 0 and (" armadura " .. num(e.armadura)) or ""))

  t.ult_alvo_uid = e.uid
  if not ef.imune_total then
    if tg.lentidao then e.st.lentidao = math.max(e.st.lentidao or 0, tg.lentidao) end
    if tg.enfraquecer then
    e.efeitos = {}
      e.recurso = 0
      say(G, "    " .. e.nome .. " foi enfraquecido (sem efeito e sem moedas)")
    end
    if ef.teleporte then
    to_front(P, e)
      say(G, "    " .. e.nome .. " teleportou para o primeiro da wave")
    end
  end
  return 0
end

local function pick_elite(P, t, list)
  local e = t.alvo_idx and P.trilha[t.alvo_idx]
  if e and can_target(t, e) then return e end
  return list[1]
end

-- executa todos os ataques de uma torre. "only" = atacar só esse inimigo (combate por contato)
local function run_tower(G, P, owner, t, only)
  if t.desativada then
    say(G, "  " .. t.nome .. " está desativada e não ataca")
    return 0
  end
  local vis = #targets_of(P, t, only)
  local pool0 = calc_pool(owner, t, vis)
  local ctx = {attacks = t.atks or 1, kills = 0, dealt = 0, pool0 = pool0}
  if t.arq == "elite" then ctx.attacks = 1 end
  say(G, t.nome .. " (" .. owner.id .. ") ataca: " .. num(pool0) .. " de dano x " .. num(ctx.attacks) .. " ataque(s)")

  local i = 1
  while i <= ctx.attacks and i <= 500 do
    i = i + 1
    if t.tags.area_plus then
      -- atinge todos os inimigos de todos os jogadores e as torres adversárias na trilha
      for _, qid in ipairs(G.ordem) do
        local Q = G.players[qid]
        local snap = {}
        for _, e in ipairs(Q.trilha) do snap[#snap + 1] = e end
        for _, e in ipairs(snap) do
          if can_target(t, e) then hit(G, Q, owner, t, e, pool0, ctx) end
        end
        if Q ~= owner then
          local snapt = {}
          for _, tt in ipairs(Q.trilha_torres) do snapt[#snapt + 1] = tt end
          for _, tt in ipairs(snapt) do
            tt.hp = tt.hp - pool0
            say(G, "  " .. t.nome .. " -> " .. tt.nome .. " de " .. Q.id .. ": " .. num(pool0) .. " de dano (HP " .. num(tt.hp) .. ")")
            if tt.hp <= 0 then destroy_trail_tower(G, Q, tt) end
          end
        end
      end
    else
      local list = targets_of(P, t, only)
      if #list == 0 then
        say(G, "  (sem alvo válido)")
        break
      end
      if t.arq == "area" then
        for _, e in ipairs(list) do hit(G, P, owner, t, e, pool0, ctx) end
      elseif t.arq == "elite" then
        hit(G, P, owner, t, pick_elite(P, t, list), pool0, ctx)
      elseif t.arq == "bruto" then
        local chosen = only
        if not chosen and P.target_uid then
          for _, e in ipairs(list) do if e.uid == P.target_uid then chosen = e break end end
        end
        chosen = chosen or list[1]
        if chosen then
          local is_front = (#P.trilha == 0) or (P.trilha[1] == chosen)
          local raw = is_front and (t.dano or 0) or (t.dano_distancia or t.dano or 0)
          hit(G, P, owner, t, chosen, raw, ctx)
        end
      else
        local pool = pool0
        for _, e in ipairs(list) do
          if pool <= 0 then break end
          pool = hit(G, P, owner, t, e, pool, ctx)
        end
        -- Se o último inimigo da trilha morrer, a sobra continua no topo da pilha.
        -- Um inimigo da pilha que sobreviva desce à trilha em hit() e encerra a sobra.
        local spill_guard = 0
        while pool > 0 and #P.trilha == 0 and P.enemy_pile and #P.enemy_pile > 0 and spill_guard < 100 do
          spill_guard = spill_guard + 1
          local top = P.enemy_pile[1]
          if not can_target(t, top) then break end
          local old_count = #P.enemy_pile
          pool = hit(G, P, owner, t, top, pool, ctx)
          if #P.enemy_pile == old_count and top.in_pile then break end
        end
      end
    end
  end
  return ctx.dealt
end

-- ---------------------------------------------------------------------
-- FASES DO TURNO
-- ---------------------------------------------------------------------
-- Fase 3: dano de todas as torres do campo contra a fila do jogador
function M.resolve_damage(G, pid)
  local P = G.players[pid]
  if P.damage_done then return nil, "a Fase 3 já foi resolvida neste turno" end
  say(G, "== Fase 3 (dano) de " .. pid .. " ==")
  local snap = {}
  for _, t in ipairs(P.campo) do snap[#snap + 1] = t end
  for _, t in ipairs(snap) do run_tower(G, P, P, t) end
  if #P.trilha == 0 then say(G, "  A trilha de " .. pid .. " está vazia!") end
  P.damage_done = true
  return true
end

-- Fase 4: gera as moedas das torres em campo
function M.generate_coins(G, pid)
  local P = G.players[pid]
  if P.income_done then return nil, "a Fase 4 já gerou as moedas neste turno" end
  local tower_income, terrain_income = 0, 0
  for _, t in ipairs(P.campo or {}) do
    if not t.desativada and (t.moeda or 0) > 0 then tower_income = tower_income + t.moeda end
  end
  -- Renda de terrenos é opcional e configurada pelo administrador na loja.
  local terrain = P.terrain_slot
  if terrain and (terrain.renda or 0) > 0 then terrain_income = terrain_income + terrain.renda end
  local total = tower_income + terrain_income
  P.coins = (P.coins or 0) + total
  P.coins_generated = (P.coins_generated or 0) + total
  say(G, "== Fase 4 (financeiro) de " .. pid .. ": torres +" .. num(tower_income)
    .. " | terrenos +" .. num(terrain_income) .. " | total +" .. num(total)
    .. " moedas | saldo " .. num(P.coins) .. " ==")
  P.income_done = true
  return total
end

-- fim da Fase 4: o saldo zera
function M.close_finance(G, pid)
  local P = G.players[pid]
  if not P then return nil, "jogador não registrado" end
  if P.finance_closed then return nil, "o financeiro já foi fechado neste turno" end
  local closed = P.coins or 0
  P.coins = 0
  P.finance_closed = true
  say(G, "[" .. pid .. "] financeiro fechado; " .. num(closed) .. " moedas restantes foram zeradas")
  return true
end

-- Fase 5: movimentação, bloqueio/contato com torres na trilha
function M.move_phase(G, pid)
  local P = G.players[pid]
  if P.moved_this_turn then return nil, "a Fase 5 já foi resolvida neste turno" end
  say(G, "== Fase 5 (movimentação) de " .. pid .. " ==")

  -- Regra padrão: o primeiro inimigo da pilha também se move no fim do turno.
  if P.enemy_pile and #P.enemy_pile > 0 then
    local incoming = table.remove(P.enemy_pile, 1)
    incoming.in_pile = nil
    incoming.pos = 1
    table.insert(P.trilha, 1, incoming)
    say(G, "  " .. incoming.nome .. " desce da pilha e entra na trilha")
    for nome in pairs(incoming.efeitos or {}) do
      local hook = M.ON_ENTER[nome]
      if hook then hook(G, P, incoming) end
    end
  end

  -- Necromancers summon only once, when they become the first card in the trail.
  local leader = P.trilha[1]
  if leader and leader.efeitos then
    local summon_name, summon_count
    if leader.efeitos.necromancer and not leader.summoned_once then
      summon_name, summon_count = "Summon", 2
    elseif leader.efeitos.necromancer_boss and not leader.summoned_once then
      summon_name, summon_count = "Fire Spirits", 3
    end
    if summon_name then
      leader.summoned_once = true
      for i = 1, summon_count do
        local spawned = make_spawned_enemy(G, summon_name, leader.pos or 1, leader.wave)
        if spawned then
          insert_track_enemy(P, spawned, 1)
          for effect_name in pairs(spawned.efeitos or {}) do
            local hook = M.ON_ENTER[effect_name]
            if hook then hook(G, P, spawned) end
          end
        end
      end
      say(G, "  " .. leader.nome .. " invoca " .. tostring(summon_count) .. " " .. summon_name)
    end
  end

  local aura_total = 0
  for _, e in ipairs(P.trilha) do aura_total = aura_total + (e.efeitos.aura or 0) end

  local movs = {}
  for _, e in ipairs(P.trilha) do
    local mov = e.mov or 0
    if e.st.medo or e.st.congelado then
      mov = 0
    else
      local ef = e.efeitos
      if ef.furia and e.hp * 2 <= e.hp_max then mov = mov + ef.furia end
      if ef.enraivecido then
        local frente = 0
        for _, o in ipairs(P.trilha) do
          if o ~= e and o.pos > e.pos then frente = frente + 1 end
        end
        mov = mov + ef.enraivecido * frente
      end
      mov = mov + (aura_total - (ef.aura or 0))
      if e.st.lentidao then
        local reduzido = mov - e.st.lentidao
        local minimo = math.min(1, mov)
        if reduzido < minimo then reduzido = minimo end
        mov = reduzido
      end
    end
    movs[e.uid] = mov
  end

  local snap = {}
  local occupied_at_start = {}
  for _, e in ipairs(P.trilha) do
    snap[#snap + 1] = e
    if e.hp > 0 then occupied_at_start[e.pos] = true end
  end
  local contatos = {}
  for _, e in ipairs(snap) do
    local mov = movs[e.uid] or 0
    local house = e.pos
    local left = mov
    local bloqueio = nil
    local guard = 0
    while left > 0 and guard < 200 do
      guard = guard + 1
      local next_house = house + 1
      local tower_block = nil
      if not e.efeitos.voar then
        for _, tt in ipairs(P.trilha_torres) do
          if tt.pos == next_house and (not tower_block or tt.pos < tower_block.pos) then tower_block = tt end
        end
      end
      if tower_block then
        bloqueio = tower_block
        house = next_house
        break
      end
      local occupied = occupied_at_start[next_house] and next_house ~= e.pos
      house = next_house
      if not occupied then left = left - 1 end -- ultrapassagem: casa ocupada não consome movimento
    end
    e.pos = house
    if bloqueio then
      contatos[#contatos + 1] = {e = e, tt = bloqueio}
      say(G, "  " .. e.nome .. " foi bloqueado por " .. bloqueio.nome .. " na casa " .. num(M.casa_num(e.pos)))
    else
      if mov > 0 then say(G, "  " .. e.nome .. " avança " .. num(mov) .. " (casa " .. num(M.casa_num(e.pos)) .. ")") end
      if e.pos >= G.trail_len and not P.eliminado then
        P.eliminado = true
        say(G, "  !!! " .. e.nome .. " chegou ao fim da trilha: " .. pid .. " está ELIMINADO !!!")
      end
    end
  end

  -- combate por contato
  local em_contato = {}
  for _, c in ipairs(contatos) do
    local e, tt = c.e, c.tt
    if e.hp > 0 and tt.hp > 0 then
      em_contato[tt.uid] = true
      local old_damage = tt.dano
      tt.dano = tt.hp -- HP atual da torre é o dano de contato
      local dealt = run_tower(G, P, P, tt, e)
      tt.dano = old_damage
      if e.hp > 0 then
        local alive = false
        for _, x in ipairs(P.trilha) do if x == e then alive = true end end
        if alive then
          local dano_e = e.hp -- HP atual do inimigo é o dano de contato
          tt.hp = tt.hp - dano_e
          say(G, "  " .. e.nome .. " ataca " .. tt.nome .. ": " .. num(dano_e) .. " (HP " .. num(tt.hp) .. "/" .. num(tt.hp_max) .. ")")
          if e.efeitos.revidar and dealt > 0 then
            tt.hp = tt.hp - dealt
            say(G, "  " .. e.nome .. " revida " .. num(dealt) .. " de dano (HP de " .. tt.nome .. ": " .. num(tt.hp) .. ")")
          end
          if tt.hp <= 0 then
            destroy_trail_tower(G, P, tt)
            if e.efeitos.infectar then
              local clone = copy(e)
              clone.uid = new_uid(G)
              clone.hp = clone.hp_max
              clone.st = {evasivo = 0, barreira = 0}
              P.trilha[#P.trilha + 1] = clone
              say(G, "  " .. e.nome .. " infectou: surgiu uma cópia na casa " .. num(M.casa_num(clone.pos)))
            end
          end
        end
      end
    end
  end

  -- torres na trilha andam 1 casa em direção à entrada
  for _, tt in ipairs(P.trilha_torres) do
    if not em_contato[tt.uid] and not (tt.tags.fortaleza and tt.fica) then
      tt.pos = math.max(1, tt.pos - 1)
    end
  end

  for _, e in ipairs(P.trilha) do
    e.st.lentidao = nil
    e.st.medo = nil
  end
  table.sort(P.trilha, function(a, b)
    if (a.pos or 1) == (b.pos or 1) then return (a.uid or 0) < (b.uid or 0) end
    return (a.pos or 1) > (b.pos or 1)
  end)
  P.moved_this_turn = true
  if #P.enemy_pile == 0 and #P.trilha == 0 and not P.eliminado then
    P.victory = true
    say(G, "  === VITÓRIA: a pilha de inimigos foi eliminada ===")
  end
  return true
end

-- Fase 6: descarta o campo (menos Permanecer e Hunter com alvo vivo) e reinicia efeitos do turno
function M.end_turn(G, pid)
  local P = G.players[pid]
  say(G, "== Fase 6 (finalização) de " .. pid .. " ==")
  local mantidas = {}
  for _, t in ipairs(P.campo) do
    local fica = t.tags.permanecer
    if not fica and t.tags.hunter and t.ult_alvo_uid then
      for _, e in ipairs(P.trilha) do
        if e.uid == t.ult_alvo_uid and e.hp > 0 then fica = true end
      end
    end
    if fica then
      t.desativada = false
      t.ult_alvo_uid = nil
      t.manual_used = {}
      mantidas[#mantidas + 1] = t
      say(G, "  " .. t.nome .. " permanece em campo")
    else
      P.descarte[#P.descarte + 1] = t.nome
    end
  end
  P.campo = mantidas
  for _, e in ipairs(P.trilha) do
    local r = e.efeitos.regenerar
    if r then
      e.hp = math.min(e.hp_max, e.hp + r)
      say(G, "  " .. e.nome .. " regenera " .. num(r) .. " (HP " .. num(e.hp) .. "/" .. num(e.hp_max) .. ")")
    end
    e.st.evasivo = 0
    e.st.barreira = 0
    e.st.dobro_turno = nil
  end
  P.compras = {meio = 0, mapa = 0}
end

-- ---------------------------------------------------------------------
-- loja e modificadores de custo
-- ---------------------------------------------------------------------
function M.cost_of(G, card)
  local c = card.custo or 0
  for _, mod in ipairs(G.mods) do
    local ok = true
    if mod.tipo and card.tipo ~= mod.tipo then ok = false end
    if mod.tag and not (card.tags and card.tags[mod.tag]) then ok = false end
    if ok then c = c + mod.delta end
  end
  if c < 0 then c = 0 end
  return c
end

function M.activate_map(G, name)
  local c = M.find_card(name)
  if not c or c.tipo ~= "mapa" then return nil, "mapa desconhecido: " .. tostring(name) end
  for _, mod in ipairs(c.mods or {}) do
    local m = copy(mod)
    m.fonte = c.nome
    G.mods[#G.mods + 1] = m
  end
  say(G, "Mapa ativo: " .. c.nome)
  return true
end

function M.buy(G, pid, name)
  local P = G.players[pid]
  local c = M.find_card(name)
  if not c or c.tipo == "inimigo" then return nil, "carta desconhecida: " .. tostring(name) end
  local kind = "meio"
  if c.tipo == "mapa" then kind = "mapa" end
  if P.compras[kind] >= 1 then
    return nil, "limite de compras do turno atingido (1 carta do meio e 1 de mapa)"
  end
  local custo = M.cost_of(G, c)
  if P.coins < custo then
    return nil, "moedas insuficientes: custa " .. num(custo) .. " e " .. pid .. " tem " .. num(P.coins)
  end
  P.coins = P.coins - custo
  P.compras[kind] = P.compras[kind] + 1
  P.descarte[#P.descarte + 1] = c.nome
  say(G, "[" .. pid .. "] comprou " .. c.nome .. " por " .. num(custo) .. " (saldo " .. num(P.coins) .. ")")
  return true
end

-- ---------------------------------------------------------------------
-- efeitos escolhidos pelo jogador (por enquanto via comando)
-- ---------------------------------------------------------------------
local function enemy_at(G, pid, idx)
  local e = G.players[pid].trilha[idx]
  if not e then return nil, "não existe inimigo nessa posição da trilha" end
  return e
end

function M.afastar(G, pid, idx)
  local e, err = enemy_at(G, pid, idx)
  if not e then return nil, err end
  if e.imune.afastar or (e.efeitos and e.efeitos.imune_total) then
    say(G, "  " .. e.nome .. " é imune a Afastar")
    return nil, e.nome .. " é imune a Afastar"
  end
  e.pos = 1
  table.sort(G.players[pid].trilha, function(a,b)
    if (a.pos or 1)==(b.pos or 1) then return (a.uid or 0)<(b.uid or 0) end
    return (a.pos or 1)>(b.pos or 1)
  end)
  say(G, "  " .. e.nome .. " foi afastado para a entrada da trilha (casa 36)")
  return true
end

function M.medo(G, pid, idx)
  local e, err = enemy_at(G, pid, idx)
  if not e then return nil, err end
  if e.efeitos and e.efeitos.imune_total then return nil, e.nome .. " é imune a efeitos" end
  e.st.medo = true
  say(G, "  " .. e.nome .. " está com medo e não se move neste turno")
  return true
end

function M.congelar(G, pid, idx)
  local e, err = enemy_at(G, pid, idx)
  if not e then return nil, err end
  if e.efeitos and e.efeitos.imune_total then return nil, e.nome .. " é imune a efeitos" end
  e.st.congelado = true
  say(G, "  " .. e.nome .. " está congelado até receber 1 ataque")
  return true
end

-- Queimar/Eletrocutar: dobro do próximo ataque. plus=true (Queimar+): dobro até o fim do turno
function M.mark_double(G, pid, idx, plus)
  local e, err = enemy_at(G, pid, idx)
  if not e then return nil, err end
  if e.efeitos and e.efeitos.imune_total then return nil, e.nome .. " é imune a efeitos" end
  if plus then e.st.dobro_turno = true else e.st.dobro_prox = true end
  say(G, "  " .. e.nome .. " receberá dano em dobro" .. (plus and " até o fim do turno" or " no próximo ataque"))
  return true
end

-- ---------------------------------------------------------------------
-- texto de status
-- ---------------------------------------------------------------------
function M.status(G, pid)
  local P = G.players[pid]
  local out = {}
  out[#out + 1] = "[" .. pid .. "] moedas: " .. num(P.coins) .. " | abates: " .. num(P.abates)
    .. (P.eliminado and " | ELIMINADO" or "")
  if #P.trilha == 0 then
    out[#out + 1] = "  trilha: vazia"
  else
    for i, e in ipairs(P.trilha) do
      out[#out + 1] = "  " .. i .. ". " .. e.nome .. "  HP " .. num(e.hp) .. "/" .. num(e.hp_max)
        .. (e.armadura > 0 and ("  arm " .. num(e.armadura)) or "")
        .. "  casa " .. num(e.pos) .. "  mov " .. num(e.mov or 0)
    end
  end
  for _, t in ipairs(P.trilha_torres) do
    out[#out + 1] = "  [trilha] " .. t.nome .. "  HP " .. num(t.hp) .. "/" .. num(t.hp_max) .. "  casa " .. num(t.pos)
  end
  local campo = {}
  for _, t in ipairs(P.campo) do campo[#campo + 1] = t.nome .. (t.desativada and " (desativada)" or "") end
  out[#out + 1] = "  campo: " .. (#campo > 0 and table.concat(campo, ", ") or "vazio")
  return out
end


-- =====================================================================
-- CAMADA DE DECKBUILDING / MODO PADRÃO (PDF)
-- =====================================================================
-- Cartas de mapa herdadas do primeiro protótipo Global.lua.
-- ATENÇÃO: estes dois registros não aparecem na transcrição do PDF enviada;
-- custos e modificadores ficam marcados como provisórios até conferência com as cartas físicas.
def{nome="Verdun", tipo="mapa", custo=26, mods={{delta=-30, tag="militar"}},
    efeito="LEGADO / PROVISÓRIO: -30 no custo de torres Militar."}
def{nome="Shrangi La", tipo="mapa", custo=40, mods={{delta=50, tipo="torre"}},
    efeito="LEGADO / PROVISÓRIO: +50 no custo de torres."}
M.MAP_CARD_POOL = {"Verdun", "Shrangi La"}

M.MAPAS = {
  ["mythical shore"] = {
    nome="Mythical Shore", deck={{"Sniper lv1",5},{"Carta de caveira",5},{"Carta de moeda",10}},
    efeito="Se não comprar carta do meio neste turno, cartas lançadas permanecem e moedas não zeram.", id="mythical"
  },
  ["military base"] = {
    nome="Military Base", deck={{"Commander lv1",1},{"Sniper lv1",1},{"Soldier lv1",1},{"Carta de moeda",7},{"Carta de caveira",10}},
    efeito="Torres lineares custam +5. Carta de moeda também pode causar 2 de dano bruto.", id="military"
  },
  ["grassy islands"] = {
    nome="Grassy islands", deck={{"Market lv1",1},{"Scolt lv1",4},{"Carta de caveira",5},{"Carta de moeda",10}},
    efeito="Escolha uma torre: custa -10 na loja até vencer a primeira wave.", id="grassy"
  },
  ["western"] = {
    nome="Western", deck={{"Masckman lv1",2},{"Carta de moeda",12},{"Carta de caveira",6}},
    efeito="Guarde metade das moedas geradas no turno em um banco.", id="western"
  },
  ["chaos"] = {
    nome="Chaos", deck={{"Anarquista lv1",1},{"Soldier lv1",6},{"Carta de caveira",6},{"Carta de moeda",7}},
    efeito="Pague 50 moedas para enviar inimigo derrotado aleatório a um adversário (ação competitiva não automatizada).", id="chaos"
  },
  ["bordelands"] = {
    nome="Bordelands", deck={{"Scolt lv1",5},{"Carta de moeda",10},{"Carta de caveira",5}},
    efeito="Comece cada turno com +10 moedas.", id="bordelands"
  },
  ["midnigth road"] = {
    nome="Midnigth road", deck={{"Patrol lv1",1},{"Farm lv1",1},{"Carta de moeda",12},{"Carta de caveira",6}},
    efeito="Cartas invocadas entram direto no campo, não no descarte (invocações ainda parciais).", id="midnight"
  },
}

M.WAVES = {
  leve = {
    {"Normal","Normal","Normal","Normal","Speed","Speed","Speed","Speed","Slow","Slow","Slow","Boss 1","Final Wave"},
    {"Mystery","Mystery","Mystery","Mystery","Hidden","Hidden","Hidden","Hidden","Boss 2"},
  },
  medio = {
    {"Normal","Normal","Normal","Normal","Speed","Speed","Speed","Speed","Slow","Slow","Slow","Boss 1","Final Wave"},
    {"Mystery","Mystery","Mystery","Mystery","Hidden","Hidden","Hidden","Hidden","Boss 2","Final Wave"},
    {"Lightning","Lightning","Lightning","Lightning","Lightning","Necromancer","Boss 3","Final Wave"},
    {"Lava","Lava","Lava","Lava","Hidden Boss","Boss 4"},
  },
  dificil = {
    {"Normal","Normal","Normal","Normal","Speed","Speed","Speed","Speed","Slow","Slow","Slow","Boss 1","Final Wave"},
    {"Mystery","Mystery","Mystery","Mystery","Hidden","Hidden","Hidden","Hidden","Toxic","Toxic","Toxic","Toxic","Boss 2","Final Wave"},
    {"Lava","Lava","Lava","Lava","Lightning","Lightning","Lightning","Lightning","Lightning","Necromancer","Boss 3","Final Wave"},
    {"Hidden Boss","Fire Spirits","Fire Spirits","Fire Spirits","Fire Spirits","Fire Spirits","Fire Spirits","Slime","Slime","Slime","Slime","Slime","Slime","Boss 4","Final Wave"},
    {"Mystery 2","Mystery 2","Mystery 2","Mystery 2","Necromancer Boss","Guardian","Final Wave"},
    {"Void"},
  },
}

M.SHOP_POOL = {
  "Scolt lv1","Scolt lv2","Scolt lv3","Scolt lv4","Scolt lv5",
  "Sniper lv1","Sniper lv2","Sniper lv3","Sniper lv4","Sniper lv5",
  "Soldier lv1","Soldier lv2","Soldier lv3","Soldier lv4","Soldier lv5",
  "Shotgun lv1","Shotgun lv2","Shotgun lv3","Enforcer lv1","Enforcer lv2","Enforcer lv3",
  "Commando lv1","Commando lv2","Fragger lv1","Fragger lv2","Fragger lv3","Fragger lv4",
  "Tuber lv1","Tuber lv2","Scarecrow",
  "Cryogunner lv1","Cryogunner lv2","Cryogunner lv3","Cryogunner lv4","Cryogunner lv5",
  "Farm lv1","Farm lv2","Farm lv3","Farm lv4",
  "Masckman lv1","Masckman lv2","Masckman lv3","Masckman lv4","Masckman lv5",
  "Anarquista lv1","Patrol lv1","Patrol lv2","Commander lv1","Commander lv2","Commander lv3",
  "Market lv1","Barraca lv1","Barraca lv2","Mercenary lv1","Mercenary lv2","Mercenary lv3",
  "Snowballer lv1","Snowballer lv2","Mortal lv1","Mortal lv2","Farm lv5",
}

local function shuffle(list)
  for i = #list, 2, -1 do
    local j = M.rng(i)
    list[i], list[j] = list[j], list[i]
  end
  return list
end
M.shuffle = shuffle

function M.make_card_instance(G, name)
  local defn = M.find_card(name)
  if not defn then return nil, "carta não cadastrada: " .. tostring(name) end
  local inst = copy(defn)
  inst.uid = new_uid(G)
  return inst
end

local function make_enemy_instance(G, name, wave)
  local defn = M.find_card(name)
  if not defn or defn.tipo ~= "inimigo" then return nil end
  local e = copy(defn)
  e.uid = new_uid(G)
  e.hp_max = e.hp
  e.pos = 1
  e.wave = wave
  e.armadura = e.armadura or 0
  e.recurso = e.recurso or 0
  e.efeitos = e.efeitos or {}
  e.imune = e.imune or {}
  e.st = {evasivo=0, barreira=0}
  e.in_pile = true
  if e.hidden then e.efeitos = e.efeitos or {} end
  return e
end

local function expand_deck(G, entries)
  local deck = {}
  for _, entry in ipairs(entries or {}) do
    local name, count = entry[1], entry[2]
    for i = 1, count do
      local card, err = M.make_card_instance(G, name)
      if not card then return nil, err end
      deck[#deck + 1] = card
    end
  end
  return shuffle(deck)
end

local function build_enemy_pile(G, difficulty)
  local waves = M.WAVES[difficulty]
  local pile = {}
  for wave_no, wave_list in ipairs(waves or {}) do
    local regular, final = {}, {}
    for _, name in ipairs(wave_list) do
      if name == "Final Wave" then final[#final + 1] = name else regular[#regular + 1] = name end
    end
    shuffle(regular)
    for _, name in ipairs(regular) do pile[#pile + 1] = make_enemy_instance(G, name, wave_no) end
    for _, name in ipairs(final) do pile[#pile + 1] = make_enemy_instance(G, name, wave_no) end
  end
  return pile
end

local function market_candidates(G, max_cost)
  local list = {}
  for _, name in ipairs(M.SHOP_POOL) do
    local c = M.find_card(name)
    if c and (max_cost == nil or (c.custo or 0) <= max_cost) then list[#list + 1] = name end
  end
  return list
end

function M.roll_market(G, count)
  local pool = market_candidates(G, 20)
  shuffle(pool)
  local market = {}
  for i = 1, math.min(count or M.MARKET_SIZE, #pool) do
    local card = M.make_card_instance(G, pool[i])
    if card then market[#market + 1] = card end
  end
  return market
end

function M.setup_normal(G, player_colors, map_name, difficulty, discount_name)
  if type(player_colors) ~= "table" or #player_colors == 0 then player_colors = {"White"} end
  local selected_maps = {}
  for _, pid in ipairs(player_colors) do
    local requested = type(map_name) == "table" and (map_name[pid] or map_name[string.lower(pid)]) or map_name
    requested = requested or "Mythical Shore"
    local map = M.MAPAS[norm(requested)]
    if not map then return nil, "mapa inicial desconhecido para " .. tostring(pid) .. ": " .. tostring(requested) end
    selected_maps[pid] = map
  end

  difficulty = norm(difficulty or "medio")
  if difficulty == "médio" then difficulty = "medio" end
  if difficulty == "difícil" then difficulty = "dificil" end
  if not M.WAVES[difficulty] then return nil, "dificuldade inválida: " .. tostring(difficulty) end

  G.players, G.ordem, G.mods, G.saida = {}, {}, {}, {}
  G.market = M.roll_market(G, M.MARKET_SIZE)
  G.map_shop = M.roll_map_shop and M.roll_map_shop(G, 3, 20) or {}
  G.terrain_shop = G.terrain_shop or {} -- catálogo configurável pelo administrador; o PDF não define terrenos.
  G.map_shop_catalog_note = "O PDF não contém o catálogo de mapas/preços. Verdun e Shrangi La são registros provisórios herdados do primeiro Global."
  G.setup = true
  G.modo = "padrao"
  G.dificuldade = difficulty
  G.mapa_inicial = (#player_colors == 1) and selected_maps[player_colors[1]].nome or "Escolha individual por jogador"
  G.mapas_iniciais = {}
  G.trail_len = G.trail_len or M.TRAIL_LEN_PDF

  for _, pid in ipairs(player_colors) do
    local map = selected_maps[pid]
    G.mapas_iniciais[pid] = map.nome
    local P = M.add_player(G, pid)
    P.map = map.id
    P.map_name = map.nome
    P.map_slots = {
      [1] = {nome=map.nome, tipo="mapa_inicial", id=map.id, efeito=map.efeito},
      [2] = nil,
    }
    P.map_inventory = {}
    P.terrain_inventory = P.terrain_inventory or {}
    P.terrain_slot = P.terrain_slot or nil
    P.terrain_slots = P.terrain_slots or {}
    P.selected_map_uid = nil
    P.discount_name = type(discount_name) == "table" and (discount_name[pid] or "Scolt lv1") or (discount_name or "Scolt lv1")
    P.deck = expand_deck(G, map.deck)
    P.hand, P.discard, P.used = {}, {}, {}
    P.enemy_pile = build_enemy_pile(G, difficulty)
    P.waves_total = #M.WAVES[difficulty]
    P.turn = 1
    P.coins = 0
    P.bank = 0
    P.coins_generated = 0
    P.purchase_meio = false
    P.evolved = {}
    P.moved_this_turn = false
    P.damage_done = false
    P.income_done = false
    P.finance_closed = false
    P.completed_waves = 0
    P.victory = false
    P.trilha, P.campo, P.trilha_torres = {}, {}, {}
    P.descarte = {}
    P.compras = {meio=0,mapa=0}
    M.draw_hand(G, pid, 5, true)
    if map.id == "bordelands" then
      P.coins = P.coins + 10
      P.coins_generated = P.coins_generated + 10
    end
  end
  say(G, "Modo padrão iniciado | dificuldade " .. difficulty .. " | trilha " .. tostring(G.trail_len) .. " casas")
  say(G, "Cada jogador escolhe seu mapa, começa com 20 cartas e compra 5 para a mão inicial.")
  return true
end

function M.draw_hand(G, pid, amount, allow_reshuffle)
  local P = G.players[pid]
  if not P then return nil, "jogador não registrado" end
  amount = amount or 5
  local drawn = 0
  for i = 1, amount do
    if #P.deck == 0 and allow_reshuffle and #P.discard > 0 then
      P.deck = P.discard
      P.discard = {}
      shuffle(P.deck)
      say(G, "[" .. pid .. "] descarte embaralhado e convertido em deck")
    end
    if #P.deck == 0 then break end
    P.hand[#P.hand + 1] = table.remove(P.deck)
    drawn = drawn + 1
  end
  say(G, "[" .. pid .. "] comprou " .. tostring(drawn) .. " carta(s); mão " .. tostring(#P.hand))
  return drawn
end

local function find_card_index(list, uid)
  for i, c in ipairs(list or {}) do if c.uid == uid then return i, c end end
  return nil, nil
end

local function selected_card(P, zone)
  if not P.selected then return nil end
  if zone and P.selected.zone ~= zone then return nil end
  local list = P.selected.zone == "hand" and P.hand or (P.selected.zone == "market" and nil or nil)
  if list then
    local idx, c = find_card_index(list, P.selected.uid)
    return c, idx
  end
  return nil
end

function M.select_hand_card(G, pid, uid)
  local P = G.players[pid]
  local idx, card = find_card_index(P and P.hand, uid)
  if not card then return nil, "carta não está na mão" end
  P.selected = {zone="hand", uid=uid}
  return true
end

function M.select_market_card(G, pid, uid)
  local P = G.players[pid]
  local idx, card = find_card_index(G.market, uid)
  if not card then return nil, "carta não está mais no meio" end
  P.selected = {zone="market", uid=uid}
  return true
end

function M.select_enemy_target(G, pid, uid)
  local P = G.players[pid]
  for _, e in ipairs(P.trilha or {}) do
    if e.uid == uid then P.target_uid = uid; P.target_zone = "trilha"; return true end
  end
  if P.enemy_pile and P.enemy_pile[1] and P.enemy_pile[1].uid == uid then
    P.target_uid = uid
    P.target_zone = "pilha"
    return true
  end
  return nil, "alvo não está na trilha nem no topo da pilha"
end

function M.play_selected(G, pid)
  local P = G.players[pid]
  local card, idx = selected_card(P, "hand")
  if not card then return nil, "selecione uma carta da mão primeiro" end
  if card.tipo == "recurso" then return nil, "esta é uma carta de recurso; use uma das ações de recurso" end
  if card.tipo ~= "torre" then return nil, "tipo de carta ainda não jogável" end
  table.remove(P.hand, idx)
  local tower, err = M.play_tower(G, pid, card.nome)
  if not tower then
    table.insert(P.hand, idx, card)
    return nil, err
  end
  tower.source_uid = card.uid
  tower._card_instance = card
  P.selected = nil
  return true
end

function M.play_selected_trail(G, pid, house)
  local P = G.players[pid]
  local card, idx = selected_card(P, "hand")
  if not card then return nil, "arraste uma torre da mão para uma casa da trilha" end
  if card.tipo ~= "torre" then return nil, "somente torres podem ser posicionadas na trilha" end
  if not card.hp then return nil, card.nome .. " não possui HP e não pode ser posicionada na trilha" end
  local original = card
  table.remove(P.hand, idx)
  local tower, err = M.play_tower_trail(G, pid, card.nome, house)
  if not tower then
    table.insert(P.hand, idx, original)
    return nil, err
  end
  tower.source_uid = original.uid
  tower._card_instance = original
  P.selected = nil
  return true
end

function M.use_resource(G, pid, option)
  local P = G.players[pid]
  local card, idx = selected_card(P, "hand")
  if not card then return nil, "selecione uma carta de recurso na mão" end
  if card.tipo ~= "recurso" then return nil, "a carta selecionada não é um recurso" end
  local action = card.acao
  if option == "coin" then
    if action == "caveira" then return nil, "caveira não gera moeda" end
    P.coins = P.coins + 1
    P.coins_generated = (P.coins_generated or 0) + 1
    say(G, "[" .. pid .. "] usou " .. card.nome .. ": +1 moeda")
  elseif option == "draw" then
    if action ~= "moeda" then return nil, "somente Carta de moeda permite comprar 1 carta" end
    if #P.deck == 0 then return nil, "deck vazio: efeitos de compra não podem reutilizar o descarte" end
    local got = M.draw_hand(G, pid, 1, false)
    if got == 0 then return nil, "deck vazio" end
    say(G, "[" .. pid .. "] usou " .. card.nome .. ": comprou 1 carta")
  elseif option == "military_damage" then
    if P.map ~= "military" or action ~= "moeda" then return nil, "somente Carta de moeda pode causar 2 de dano bruto no Military Base" end
    local target = nil
    for _, enemy in ipairs(P.trilha or {}) do
      if not target or (enemy.pos or 0) > (target.pos or 0) then target = enemy end
    end
    if not target then return nil, "não há inimigo na trilha para receber dano" end
    local damage = 2
    local absorbed = math.min(target.armadura or 0, damage)
    target.armadura = math.max(0, (target.armadura or 0) - absorbed)
    damage = damage - absorbed
    target.hp = target.hp - damage
    say(G, "[" .. pid .. "] usou carta de moeda: 2 de dano bruto em " .. target.nome .. (absorbed > 0 and (" (" .. tostring(absorbed) .. " absorvido pela armadura)") or ""))
    if target.hp <= 0 then kill_enemy(G, P, P, nil, target, nil) end
  elseif option == "skull" then
    if action ~= "coringa" then return nil, "somente Carta de Recursos pode ser usada como caveira" end
    say(G, "[" .. pid .. "] usou Carta de Recursos como caveira")
  else
    return nil, "opção de recurso desconhecida"
  end
  table.remove(P.hand, idx)
  P.used[#P.used + 1] = card
  P.selected = nil
  return true
end

function M.discard_selected(G, pid)
  local P = G.players[pid]
  local card, idx = selected_card(P, "hand")
  if not card then return nil, "selecione uma carta da mão" end
  table.remove(P.hand, idx)
  P.discard[#P.discard + 1] = card
  P.selected = nil
  say(G, "[" .. pid .. "] descartou " .. card.nome)
  return true
end

local function cost_for_player(P, card)
  local cost = card.custo or 0
  if P.map == "military" and card.arq == "linear" then cost = cost + 5 end
  if P.map == "grassy" and not P.first_wave_complete and norm(card.nome) == norm(P.discount_name or "") then cost = cost - 10 end
  -- Modificadores de mapas adicionais equipados: aplicados somente ao dono.
  for _, equipped in pairs(P.map_slots or {}) do
    for _, mod in ipairs((equipped and equipped.mods) or {}) do
      local applies = true
      if mod.tipo and card.tipo ~= mod.tipo then applies = false end
      if mod.tag and not (card.tags and card.tags[mod.tag]) then applies = false end
      if applies then cost = cost + (mod.delta or 0) end
    end
  end
  if cost < 0 then cost = 0 end
  return cost
end
M.cost_for_player = cost_for_player

local can_pay, pay -- forward declarations used by the map purchase functions

local function map_shop_candidates(max_cost)
  local names = {}
  for _, name in ipairs(M.MAP_CARD_POOL or {}) do
    local c = M.find_card(name)
    if c and c.tipo == "mapa" and (max_cost == nil or (c.custo or 0) <= max_cost) then
      names[#names + 1] = name
    end
  end
  return names
end

function M.roll_map_shop(G, count, max_cost)
  local pool = map_shop_candidates(max_cost)
  shuffle(pool)
  local shop = {}
  for i = 1, math.min(count or 3, #pool) do
    local card = M.make_card_instance(G, pool[i])
    if card then shop[#shop + 1] = card end
  end
  return shop
end

function M.refresh_map_shop(G)
  G.map_shop = M.roll_map_shop(G, 3, nil)
  G.map_shop_refreshes = (G.map_shop_refreshes or 0) + 1
  say(G, "Loja de mapas renovada após Boss: " .. tostring(#(G.map_shop or {})) .. " carta(s) disponíveis.")
  return #G.map_shop
end

function M.select_map_shop_card(G, pid, uid)
  local P = G.players[pid]
  local _, card = find_card_index(G.map_shop, uid)
  if not P or not card then return nil, "carta não está na loja de mapas" end
  P.selected = {zone="map_shop", uid=uid}
  return true
end

local function replace_map_shop_slot(G, index)
  local pool = map_shop_candidates(nil)
  local existing = {}
  for i, c in ipairs(G.map_shop or {}) do
    if i ~= index then existing[norm(c.nome)] = true end
  end
  local available = {}
  for _, name in ipairs(pool) do
    if not existing[norm(name)] then available[#available + 1] = name end
  end
  if #available == 0 then G.map_shop[index] = nil; return end
  local name = available[M.rng(#available)]
  G.map_shop[index] = M.make_card_instance(G, name)
end

function M.buy_selected_map(G, pid)
  local P = G.players[pid]
  if not P or not P.selected or P.selected.zone ~= "map_shop" then return nil, "selecione um mapa na loja" end
  if (P.compras.mapa or 0) >= 1 then return nil, "limite de 1 compra de mapa neste turno atingido" end
  local idx, card = find_card_index(G.map_shop, P.selected.uid)
  if not card then return nil, "este mapa não está mais na loja" end
  local cost = cost_for_player(P, card)
  if not can_pay(P, cost) then return nil, "moedas insuficientes: mapa custa " .. tostring(cost) end
  pay(P, cost)
  local owned = M.make_card_instance(G, card.nome)
  P.map_inventory = P.map_inventory or {}
  P.map_inventory[#P.map_inventory + 1] = owned
  P.compras.mapa = (P.compras.mapa or 0) + 1
  say(G, "[" .. pid .. "] comprou mapa " .. card.nome .. " por " .. tostring(cost) .. "; enviado ao inventário de mapas")
  replace_map_shop_slot(G, idx)
  P.selected = nil
  return true
end

function M.remove_selected_map_shop(G, pid)
  local P = G.players[pid]
  if not P or not P.selected or P.selected.zone ~= "map_shop" then return nil, "selecione um mapa para remover" end
  local idx, card = find_card_index(G.map_shop, P.selected.uid)
  if not card then return nil, "mapa não está mais na loja" end
  local cost = cost_for_player(P, card)
  if not can_pay(P, cost) then return nil, "moedas insuficientes para remover o mapa: custo " .. tostring(cost) end
  pay(P, cost)
  say(G, "[" .. pid .. "] removeu " .. card.nome .. " da loja de mapas por " .. tostring(cost) .. " moedas")
  replace_map_shop_slot(G, idx)
  P.selected = nil
  return true
end

function M.equip_selected_map(G, pid, uid)
  local P = G.players[pid]
  if not P then return nil, "jogador não registrado" end
  local idx, card = find_card_index(P.map_inventory or {}, uid)
  if not card then return nil, "mapa não está no inventário" end
  if P.map_slots and P.map_slots[2] then return nil, "o segundo espaço de mapa já está ocupado; remova-o antes" end
  table.remove(P.map_inventory, idx)
  P.map_slots = P.map_slots or {}
  P.map_slots[2] = card
  say(G, "[" .. pid .. "] equipou " .. card.nome .. " no segundo espaço de mapa")
  return true
end

function M.unequip_map_slot(G, pid, slot)
  local P = G.players[pid]
  slot = tonumber(slot) or 2
  if slot == 1 then return nil, "o mapa inicial não pode ser removido deste espaço" end
  local card = P and P.map_slots and P.map_slots[slot]
  if not card then return nil, "espaço de mapa vazio" end
  P.map_slots[slot] = nil
  P.map_inventory = P.map_inventory or {}
  P.map_inventory[#P.map_inventory + 1] = card
  say(G, "[" .. pid .. "] devolveu " .. card.nome .. " ao inventário de mapas")
  return true
end

can_pay = function(P, cost)
  return (P.coins or 0) + (P.bank or 0) >= cost
end

pay = function(P, cost)
  local from_coins = math.min(P.coins or 0, cost)
  P.coins = (P.coins or 0) - from_coins
  local rest = cost - from_coins
  if rest > 0 then P.bank = (P.bank or 0) - rest end
end

-- ---------------------------------------------------------------------
-- TERRENOS: mercado central com três ofertas compartilhadas e um terreno equipado por jogador.
-- O PDF consultado não especifica nomes/preços/rendas; o administrador cadastra as três ofertas.
-- ---------------------------------------------------------------------
function M.add_terrain_offer(G, name, cost, income, effect)
  name = tostring(name or "")
  name = string.gsub(name, "^%s+", "")
  name = string.gsub(name, "%s+$", "")
  if name == "" then return nil, "informe um nome para o terreno" end
  cost, income = tonumber(cost), tonumber(income or 0)
  if not cost or cost < 0 then return nil, "preço inválido; use um número igual ou maior que zero" end
  if not income or income < 0 then return nil, "renda inválida; use um número igual ou maior que zero" end
  G.terrain_shop = G.terrain_shop or {}
  if #G.terrain_shop >= 3 then return nil, "a loja central já tem três terrenos; compre um antes de cadastrar outra oferta" end
  local card = {
    uid=new_uid(G), nome=name, tipo="terreno", custo=cost, renda=income,
    efeito=tostring(effect or "Propriedade. Sem efeito adicional cadastrado."),
  }
  G.terrain_shop[#G.terrain_shop + 1] = card
  say(G, "Terreno anunciado: " .. name .. " | preço " .. num(cost) .. " | renda/turno " .. num(income) .. ".")
  return card
end

function M.select_terrain_shop_card(G, pid, uid)
  local P = G.players[pid]
  local _, card = find_card_index(G.terrain_shop, uid)
  if not P or not card then return nil, "terreno não está mais na loja" end
  P.selected = {zone="terrain_shop", uid=uid}
  return true
end

function M.buy_selected_terrain(G, pid)
  local P = G.players[pid]
  if not P or not P.selected or P.selected.zone ~= "terrain_shop" then
    return nil, "selecione um terreno na loja primeiro"
  end
  local idx, card = find_card_index(G.terrain_shop, P.selected.uid)
  if not card then return nil, "essa oferta de terreno não existe mais" end
  local cost = tonumber(card.custo) or 0
  if not can_pay(P, cost) then return nil, "moedas insuficientes: terreno custa " .. num(cost) end
  pay(P, cost)
  local owned = copy(card)
  owned.uid = new_uid(G)
  P.terrain_inventory = P.terrain_inventory or {}
  P.terrain_inventory[#P.terrain_inventory + 1] = owned
  table.remove(G.terrain_shop, idx)
  P.selected = nil
  say(G, "[" .. pid .. "] comprou " .. owned.nome .. " por " .. num(cost) .. "; enviado ao inventário de terrenos.")
  return true
end

function M.select_terrain_inventory(G, pid, uid)
  local P = G.players[pid]
  local _, card = find_card_index(P and P.terrain_inventory, uid)
  if not P or not card then return nil, "terreno não está no inventário" end
  P.selected = {zone="terrain_inventory", uid=uid}
  return true
end

function M.equip_selected_terrain(G, pid)
  local P = G.players[pid]
  if not P or not P.selected or P.selected.zone ~= "terrain_inventory" then
    return nil, "selecione um terreno do inventário primeiro"
  end
  local idx, card = find_card_index(P.terrain_inventory or {}, P.selected.uid)
  if not card then return nil, "terreno não está no inventário" end
  P.terrain_inventory = P.terrain_inventory or {}
  -- Cada jogador possui somente um terreno equipado. A troca devolve o anterior
  -- ao inventário em vez de substituir ou destruir a carta antiga.
  if P.terrain_slot then P.terrain_inventory[#P.terrain_inventory + 1] = P.terrain_slot end
  table.remove(P.terrain_inventory, idx)
  P.terrain_slot = card
  P.terrain_slots = P.terrain_slots or {}
  P.terrain_slots = {[1]=card} -- legado compatível para saves/diagnóstico antigos
  P.selected = nil
  say(G, "[" .. pid .. "] instalou " .. card.nome .. " como seu terreno ativo.")
  return true
end

function M.unequip_terrain_slot(G, pid, _slot)
  local P = G.players[pid]
  if not P then return nil, "jogador não registrado" end
  local card = P.terrain_slot
  if not card and P.terrain_slots then card = P.terrain_slots[1] end
  if not card then return nil, "você não possui terreno equipado" end
  P.terrain_slot = nil
  P.terrain_slots = {}
  P.terrain_inventory = P.terrain_inventory or {}
  P.terrain_inventory[#P.terrain_inventory + 1] = card
  say(G, "[" .. pid .. "] devolveu " .. card.nome .. " ao inventário de terrenos.")
  return true
end

local function can_buy_any_market_card(G, P)
  for _, card in ipairs(G.market or {}) do
    if can_pay(P, cost_for_player(P, card)) then return true end
  end
  return false
end

local function replace_market_slot(G, index)
  local pool = market_candidates(G)
  local name = pool[M.rng(#pool)]
  local card = M.make_card_instance(G, name)
  G.market[index] = card
end

function M.buy_selected(G, pid)
  local P = G.players[pid]
  if not P.selected or P.selected.zone ~= "market" then return nil, "selecione uma carta da loja" end
  if P.compras.meio >= 1 then return nil, "limite de 1 compra do meio neste turno atingido" end
  local idx, card = find_card_index(G.market, P.selected.uid)
  if not card then return nil, "esta carta não está mais na loja" end
  local cost = cost_for_player(P, card)
  if not can_pay(P, cost) then return nil, "moedas insuficientes: custo " .. tostring(cost) end
  pay(P, cost)
  local bought = M.make_card_instance(G, card.nome)
  P.discard[#P.discard + 1] = bought
  P.compras.meio = P.compras.meio + 1
  P.purchase_meio = true
  say(G, "[" .. pid .. "] comprou " .. card.nome .. " por " .. tostring(cost) .. "; entrou no descarte")
  replace_market_slot(G, idx)
  P.selected = nil
  return true
end

function M.remove_selected_market(G, pid)
  local P = G.players[pid]
  if not P.selected or P.selected.zone ~= "market" then return nil, "selecione uma carta da loja para remover" end
  local idx, card = find_card_index(G.market, P.selected.uid)
  if not card then return nil, "esta carta não está mais na loja" end
  local cost = cost_for_player(P, card)
  if not can_pay(P, cost) then return nil, "moedas insuficientes para remover a carta: custo " .. tostring(cost) end
  pay(P, cost)
  say(G, "[" .. pid .. "] removeu " .. card.nome .. " do meio por " .. tostring(cost) .. " moedas")
  replace_market_slot(G, idx)
  P.selected = nil
  return true
end

function M.evolve_selected(G, pid)
  local P = G.players[pid]
  local card, idx = selected_card(P, "hand")
  if not card or card.tipo ~= "torre" or not card.familia or not card.lv then
    return nil, "selecione uma torre com nível e evolução na mão"
  end
  if P.evolved[card.familia] then return nil, "esta família já evoluiu neste turno" end
  if not card.evol then return nil, "esta torre não possui evolução cadastrada" end
  local next_name = card.familia .. " lv" .. tostring(card.lv + 1)
  local next_card = M.find_card(next_name)
  if not next_card then return nil, "próximo nível não está cadastrado: " .. next_name end
  local cost = card.evol + ((P.map == "military" and card.arq == "linear") and 5 or 0)
  if not can_pay(P, cost) then return nil, "moedas insuficientes para evoluir: custo " .. tostring(cost) end
  pay(P, cost)
  table.remove(P.hand, idx)
  P.discard[#P.discard + 1] = card
  local upgraded = M.make_card_instance(G, next_name)
  P.discard[#P.discard + 1] = upgraded
  P.evolved[card.familia] = true
  P.selected = nil
  say(G, "[" .. pid .. "] evoluiu " .. card.nome .. " para " .. next_name .. " por " .. tostring(cost) .. "; a versão nova entrou no descarte")
  return true
end

function M.end_turn_deck(G, pid)
  local P = G.players[pid]
  if not P then return nil, "jogador não registrado" end
  if not P.moved_this_turn then M.move_phase(G, pid) end

  local mythical_keep = (P.map == "mythical" and not P.purchase_meio and not can_buy_any_market_card(G, P))
  local old_permanence = {}
  if mythical_keep then
    for _, t in ipairs(P.campo) do
      old_permanence[t.uid] = t.tags.permanecer
      t.tags.permanecer = true
    end
    say(G, "[Mythical Shore] nenhuma carta do meio podia ser comprada: campo e moedas permanecem")
  end

  local before = {}
  for _, t in ipairs(P.campo) do before[#before + 1] = t end
  M.end_turn(G, pid)

  local kept = {}
  for _, t in ipairs(P.campo) do kept[t.uid] = true end
  for _, t in ipairs(before) do
    if kept[t.uid] then
      if mythical_keep then t.tags.permanecer = old_permanence[t.uid] end
    else
      local card = t._card_instance or M.make_card_instance(G, t.nome)
      if card then P.discard[#P.discard + 1] = card end
    end
  end
  for _, c in ipairs(P.used) do P.discard[#P.discard + 1] = c end
  for _, c in ipairs(P.hand) do P.discard[#P.discard + 1] = c end
  P.used, P.hand = {}, {}

  if P.map == "western" then
    local saved = math.floor((P.coins_generated or 0) / 2)
    P.bank = (P.bank or 0) + saved
    say(G, "[Western] banco recebe +" .. tostring(saved) .. " moedas")
  end
  if not mythical_keep then P.coins = 0 end
  P.coins_generated = 0
  P.purchase_meio = false
  P.evolved = {}
  P.selected = nil
  P.target_uid = nil
  P.target_zone = nil
  P.turn = (P.turn or 1) + 1
  P.moved_this_turn = false
  P.damage_done = false
  P.income_done = false
  P.finance_closed = false
  P.compras = {meio=0,mapa=0}

  M.draw_hand(G, pid, 5, true)
  if P.map == "bordelands" then
    P.coins = P.coins + 10
    P.coins_generated = P.coins_generated + 10
    say(G, "[Bordelands] +10 moedas no início do turno")
  end
  return true
end

function M.full_status(G, pid)
  local P = G.players[pid]
  if not P then return {"Jogador ainda não iniciou a partida."} end
  local lines = {
    "[" .. pid .. "] " .. (P.map_name or "sem mapa") .. " | turno " .. tostring(P.turn or 1),
    "Moedas: " .. tostring(P.coins or 0) .. " | Banco: " .. tostring(P.bank or 0) .. " | Abates: " .. tostring(P.abates or 0),
    "Deck: " .. tostring(#P.deck) .. " | Mão: " .. tostring(#P.hand) .. " | Descarte: " .. tostring(#P.discard) .. " | Pilha inimiga: " .. tostring(#P.enemy_pile),
    "Trilha: " .. tostring(#P.trilha) .. " inimigos | Campo: " .. tostring(#P.campo) .. " torres | Wave concluída: " .. tostring(P.completed_waves or 0) .. "/" .. tostring(P.waves_total or 0),
    "Mapas: " .. tostring(P.map_slots and P.map_slots[1] and P.map_slots[1].nome or P.map_name or "—") .. " / " .. tostring(P.map_slots and P.map_slots[2] and P.map_slots[2].nome or "vazio") .. " | Inventário: " .. tostring(#(P.map_inventory or {})) .. " | Loja: " .. tostring(#(G.map_shop or {})),
    "Terreno: " .. tostring((P.terrain_slot and P.terrain_slot.nome) or (P.terrain_slots and P.terrain_slots[1] and P.terrain_slots[1].nome) or "vazio") .. " | Inventário: " .. tostring(#(P.terrain_inventory or {})) .. " | Loja: " .. tostring(#(G.terrain_shop or {})) .. "/3",
  }
  if P.selected then lines[#lines+1] = "Selecionado: " .. P.selected.zone .. " #" .. tostring(P.selected.uid) end
  if P.victory then lines[#lines+1] = "VITÓRIA" end
  if P.eliminado then lines[#lines+1] = "ELIMINADO" end
  return lines
end

end

-- =====================================================================
-- TBDb v0.5.11 — ícones ASCII industriais em todas as zonas e HUD.
-- As cartas mantém a folha visual v0.5.7; marcadores e unidades usam ASCII Art.
-- =====================================================================

local TBDB_UI = {}
local VISUAL_TAG = "tbdb_v056_visual" -- Mantido para migrar/remover objetos das versões 0.5.6 e anteriores.
local pending_spawns = {}

local CARD_SCALE = {2.05, 0.12, 2.82}
local MARKET_SCALE = {1.82, 0.11, 2.52}
local ENEMY_SCALE = {0.78, 0.09, 0.94}
local TRACK_SCALE = {0.75, 0.05, 0.92}
local TOKEN_SCALE = {1.55, 0.10, 2.12}
local ZONE_SCALE = {1.80, 0.035, 1.12}
local CARD_Y = 1.42
local TRACK_Y = 1.28
local TRACK_FIRST_X = -9.1
local TRACK_STEP_X = 0.96

local UI_XML = [[
<Panel id="tbdb_root">
<Panel id="tbdb_setup_panel" rectAlignment="UpperLeft" width="430" height="505" offsetXY="12 -12" color="#101923EE" padding="12 12 12 12">
  <VerticalLayout spacing="6" childForceExpandWidth="true" childForceExpandHeight="false">
    <Text preferredHeight="34" fontSize="24" fontStyle="Bold" color="#F4F6F8">TBDb | MODO PADRÃO</Text>
    <Text preferredHeight="40" fontSize="13" color="#CAD4DF">Cada jogador registra seu mapa inicial. A dificuldade vale para todos.</Text>
    <HorizontalLayout preferredHeight="32" spacing="5">
      <Text preferredWidth="112" fontSize="14" color="#FFFFFF">Seu mapa inicial</Text>
      <Dropdown id="tbdb_map" onValueChanged="TBDB_UI_SetupChanged" itemHeight="28" dropdownHeight="230" textColor="#FFFFFF" dropdownBackgroundColor="#263342" itemTextColor="#FFFFFF" itemBackgroundColors="#263342">
        <Option selected="true">Mythical Shore</Option><Option>Military Base</Option><Option>Grassy islands</Option><Option>Western</Option><Option>Chaos</Option><Option>Bordelands</Option><Option>Midnigth road</Option>
      </Dropdown>
    </HorizontalLayout>
    <HorizontalLayout preferredHeight="32" spacing="5">
      <Text preferredWidth="112" fontSize="14" color="#FFFFFF">Dificuldade</Text>
      <Dropdown id="tbdb_difficulty" onValueChanged="TBDB_UI_SetupChanged" itemHeight="28" dropdownHeight="120" textColor="#FFFFFF" dropdownBackgroundColor="#263342" itemTextColor="#FFFFFF" itemBackgroundColors="#263342">
        <Option>Leve</Option><Option selected="true">Médio</Option><Option>Difícil</Option>
      </Dropdown>
    </HorizontalLayout>
    <HorizontalLayout preferredHeight="32" spacing="5">
      <Text preferredWidth="112" fontSize="14" color="#FFFFFF">Desconto</Text>
      <InputField id="tbdb_discount" onEndEdit="TBDB_UI_DiscountChanged" placeholder="Torre do desconto Grassy" textColor="#FFFFFF">Scolt lv1</InputField>
    </HorizontalLayout>
    <Button id="tbdb_confirm_map" onClick="TBDB_UI_ConfirmMap" preferredHeight="31" fontSize="13" colors="#315E83|#3D759F|#23435F|#4B4B4B" textColor="#FFFFFF">REGISTRAR MAPA DESTE ASSENTO</Button>
    <Text id="tbdb_setup_status" preferredHeight="36" fontSize="11" color="#C7D2DC">Cada jogador registra uma escolha. Com um único jogador, o mapa selecionado é usado automaticamente.</Text>
    <Text preferredHeight="26" fontSize="13" fontStyle="Bold" color="#F1D995">TEXTURAS DAS CARTAS</Text>
    <InputField id="tbdb_face_url" onEndEdit="TBDB_UI_AssetChanged" preferredHeight="30" placeholder="URL da folha de faces (100 cartas)" textColor="#FFFFFF"></InputField>
    <InputField id="tbdb_back_url" onEndEdit="TBDB_UI_AssetChanged" preferredHeight="30" placeholder="URL do verso das cartas" textColor="#FFFFFF"></InputField>
    <Text preferredHeight="36" fontSize="10" color="#CAD4DF">Use as duas imagens da pasta Assets do projeto e cole as URLs do Cloud Manager.</Text>
    <Button id="tbdb_start" onClick="TBDB_UI_Button" preferredHeight="36" fontSize="16" colors="#286044|#347A56|#1D4832|#4B4B4B" textColor="#FFFFFF">INICIAR / APLICAR VISUAIS</Button>
  </VerticalLayout>
</Panel>

<Panel id="tbdb_hud_panel" active="false" rectAlignment="UpperLeft" width="390" height="330" offsetXY="12 -12" color="#101923F2" padding="10 10 10 10">
  <VerticalLayout spacing="6" childForceExpandWidth="true" childForceExpandHeight="false">
    <HorizontalLayout preferredHeight="30" spacing="5">
      <Text id="tbdb_title" fontSize="20" fontStyle="Bold" color="#F4F6F8">TBDb | MESA</Text>
      <Button id="tbdb_open_assets" onClick="TBDB_UI_Button" preferredWidth="72" fontSize="10" colors="#45596B|#5B7186|#30404F|#444444">VISUAIS</Button>
      <Button id="tbdb_open_terrain" onClick="TBDB_UI_Button" preferredWidth="82" fontSize="10" colors="#745328|#906B38|#513B1C|#444444">ADMIN</Button>
    </HorizontalLayout>
    <Text id="tbdb_phase" preferredHeight="20" fontSize="13" color="#B8CFDF">Turno 1 | Fase de preparação</Text>
    <Text id="tbdb_coins" preferredHeight="34" fontSize="26" fontStyle="Bold" color="#F2D78C">MOEDAS: 0</Text>
    <Text id="tbdb_economy" preferredHeight="20" fontSize="12" color="#E4D6A6">Banco 0 | Abates 0</Text>
    <Text id="tbdb_status" preferredHeight="83" fontSize="12" alignment="UpperLeft" color="#E2E8EE">Aguardando partida.</Text>
    <Text id="tbdb_selected" preferredHeight="22" fontSize="12" fontStyle="Bold" color="#F3D88A">Selecionado: nenhum</Text>
    <Text preferredHeight="18" fontSize="11" fontStyle="Bold" color="#B8CFDF">FASES DO TURNO</Text>
    <GridLayout constraint="FixedColumnCount" constraintCount="2" cellSize="176 38" spacing="6 4">
      <Button id="tbdb_damage" onClick="TBDB_UI_Button" fontSize="13" colors="#A75C25|#C77B3C|#804319|#444444">01 [!!!] RESOLVER DANO</Button>
      <Button id="tbdb_income" onClick="TBDB_UI_Button" fontSize="13" colors="#8B7A20|#AC972C|#655817|#444444">02 [$$] GERAR MOEDAS</Button>
      <Button id="tbdb_close_finance" onClick="TBDB_UI_Button" fontSize="12" colors="#76612C|#927A39|#53431F|#444444">03 [OK] FECHAR CAIXA</Button>
      <Button id="tbdb_move" onClick="TBDB_UI_Button" fontSize="13" colors="#555E6B|#707B8A|#3D444F|#444444">04 [>>>] MOVER INIMIGOS</Button>
      <Button id="tbdb_end" onClick="TBDB_UI_Button" fontSize="13" colors="#286044|#347A56|#1D4832|#444444">05 [END] FINALIZAR TURNO</Button>
    </GridLayout>
    <Text id="tbdb_hint" preferredHeight="32" fontSize="10" color="#AAB6C2">Arraste cartas para CAMPO, TRILHA, RECURSOS, LOJA ou INVENTÁRIO. Clique em DECK/DESCARTE para ver a ordem completa.</Text>
  </VerticalLayout>
</Panel>

<Panel id="tbdb_terrain_panel" active="false" rectAlignment="UpperLeft" width="470" height="565" offsetXY="12 -12" color="#171610F4" padding="10 10 10 10">
  <VerticalLayout spacing="5" childForceExpandWidth="true" childForceExpandHeight="false">
    <HorizontalLayout preferredHeight="32" spacing="5">
      <Text fontSize="21" fontStyle="Bold" color="#F0D49A">TERRENOS | PROPRIEDADES</Text>
      <Button id="tbdb_terrain_back" onClick="TBDB_UI_Button" preferredWidth="100" fontSize="12" colors="#555E6B|#707B8A|#3D444F|#444444">VOLTAR</Button>
    </HorizontalLayout>
    <Text id="tbdb_terrain_summary" preferredHeight="70" fontSize="12" color="#E5DCCB">Loja central: três ofertas compartilhadas. Cada jogador pode equipar um terreno e manter os outros no inventário.</Text>
    <Text preferredHeight="18" fontSize="11" fontStyle="Bold" color="#E5C98E">CADASTRAR OFERTA (ADMINISTRADOR)</Text>
    <InputField id="tbdb_terrain_name" onEndEdit="TBDB_UI_TerrainFieldChanged" preferredHeight="30" placeholder="Nome do terreno" textColor="#FFFFFF"></InputField>
    <GridLayout constraint="FixedColumnCount" constraintCount="2" cellSize="218 30" spacing="5 3">
      <InputField id="tbdb_terrain_cost" onEndEdit="TBDB_UI_TerrainFieldChanged" placeholder="Preço em moedas" textColor="#FFFFFF">10</InputField>
      <InputField id="tbdb_terrain_income" onEndEdit="TBDB_UI_TerrainFieldChanged" placeholder="Renda por turno (opcional)" textColor="#FFFFFF">0</InputField>
    </GridLayout>
    <InputField id="tbdb_terrain_effect" onEndEdit="TBDB_UI_TerrainFieldChanged" preferredHeight="30" placeholder="Descrição / efeito" textColor="#FFFFFF"></InputField>
    <Button id="tbdb_terrain_add" onClick="TBDB_UI_AddTerrain" preferredHeight="34" fontSize="13" colors="#745328|#906B38|#513B1C|#444444">ADICIONAR À LOJA</Button>
    <Text preferredHeight="48" fontSize="11" color="#E5DCCB">A compra e instalação são feitas arrastando as cartas: loja central → inventário pessoal → terreno ativo. Arraste o terreno ativo de volta ao inventário para retirar.</Text>
    <Text preferredHeight="54" fontSize="10" color="#B7AE9E">O catálogo e os preços de terrenos não aparecem no PDF de regras. O administrador define as ofertas. Renda configurada entra na Fase de Moedas. Sem renda, o terreno é apenas propriedade/equipamento visual.</Text>
  </VerticalLayout>
</Panel>

<Panel id="tbdb_deck_panel" active="false" rectAlignment="UpperLeft" width="620" height="780" offsetXY="500 -12" color="#101923F4" padding="12 12 12 12">
  <VerticalLayout spacing="6" childForceExpandWidth="true" childForceExpandHeight="false">
    <HorizontalLayout preferredHeight="34" spacing="6">
      <Text id="tbdb_deck_title" fontSize="19" fontStyle="Bold" color="#F4F6F8">DECK DO JOGADOR</Text>
      <Button id="tbdb_deck_close" onClick="TBDB_UI_DeckClose" preferredWidth="84" fontSize="11" colors="#555E6B|#707B8A|#3D444F|#444444">FECHAR</Button>
    </HorizontalLayout>
    <VerticalScrollView id="tbdb_deck_scroll" preferredHeight="690" vertical="true" horizontal="false" movementType="Clamped" scrollSensitivity="28" verticalScrollbarVisibility="Permanent">
      <VerticalLayout childForceExpandWidth="true" childForceExpandHeight="false" spacing="2">
        <Text id="tbdb_deck_content" preferredHeight="900" fontSize="13" alignment="UpperLeft" color="#E2E8EE">Clique no deck de qualquer jogador para ver a rotação completa, a mão, a trilha e os inventários.</Text>
      </VerticalLayout>
    </VerticalScrollView>
  </VerticalLayout>
</Panel>

<Panel id="tbdb_guide_panel" active="false" rectAlignment="UpperRight" width="405" height="760" offsetXY="-12 -12" color="#111B25F4" padding="12 12 12 12">
  <VerticalLayout spacing="6" childForceExpandWidth="true" childForceExpandHeight="false">
    <Text preferredHeight="58" fontSize="20" fontStyle="Bold" color="#F2D89D">+----------------+\n|  TBDb FIELD HQ  |\n+----------------+\nAUXÍLIO DA MESA</Text>
    <Text id="tbdb_guide_player" preferredHeight="24" fontSize="12" color="#BBD2E2">Aguardando partida.</Text>
    <Text id="tbdb_guide_dynamic" preferredHeight="115" fontSize="13" color="#F6E8C6">Selecione uma carta para ver onde ela deve ser colocada.</Text>
    <Text preferredHeight="16" fontSize="10" color="#627485">------------------------------------------</Text>
    <VerticalScrollView preferredHeight="560" vertical="true" horizontal="false" movementType="Clamped" scrollSensitivity="24" verticalScrollbarVisibility="Permanent">
      <VerticalLayout childForceExpandWidth="true" childForceExpandHeight="false" spacing="4">
        <Text preferredHeight="24" fontSize="15" fontStyle="Bold" color="#F2D89D">ZONAS FÍSICAS</Text>
        <Text preferredHeight="76" fontSize="12" color="#E2E8EE">+--------+\n|########|\n+--------+\nDECK PRINCIPAL: pilha de compra. A carta do topo é a próxima a ser comprada. Clique para abrir a rotação.</Text>
        <Text preferredHeight="92" fontSize="12" color="#E2E8EE"> .------.\n |  RIP |\n |######|\n '------'\nCEMITÉRIO / DESCARTE: arraste qualquer carta da mão para cá. O topo mostra a última carta descartada; clique para consultar toda a pilha.</Text>
        <Text preferredHeight="112" fontSize="12" color="#E2E8EE">.----. .----.\n|\   | |   /|\n| \__|_|__/ |\n+------------+\nDECK DE INOVAÇÃO: almanaque de cartas por efeitos. DECK DE INVOCACAO: cartas-fonte. EXTRAS: cartas separadas para clonar.</Text>
        <Text preferredHeight="92" fontSize="12" color="#E2E8EE">.-----.\n|\   /|\n| \_/ |\n+-----+\nMAPAS: dois espaços equipados. Inventário ao lado; arraste para o espaço 2.</Text>
        <Text preferredHeight="92" fontSize="12" color="#E2E8EE">   /\\   \n  /__\\  \n  |[]|  \n  |__|\nTERRENO: um espaço ativo por jogador. Inventário ao lado; arraste para equipar ou devolver.</Text>
        <Text preferredHeight="108" fontSize="12" color="#E2E8EE">   /\\   \n  /##\\  \n  |##|\n  |__|\nCAMPO: grade fixa de 30 espaços numerados (3×10). Cada torre ocupa um espaço; recursos usados ficam aqui até a finalização.</Text>
        <Text preferredHeight="82" fontSize="12" color="#E2E8EE">o----&gt;o----&gt;o\n   PATH\nTRILHA: 36 casas numeradas no caminho do PDF (entrada na casa 1, seguindo as setas). Arraste apenas torres com HP que devam ser posicionadas na trilha.</Text>
        <Text preferredHeight="32" fontSize="15" fontStyle="Bold" color="#F2D89D">+----------+\n|  ACTION  |\n+----------+  BARRA DE AÇÕES</Text>
        <Text preferredHeight="128" fontSize="12" color="#E2E8EE"> /UP\\  EVOLUIR: torre subindo de nível.\n( $$ )  +1 MOEDA: usar recurso como moeda.\n+----&gt; COMPRAR 1: comprar carta do próprio deck.\n(X_X)  CAVEIRA: usar recurso como caveira.\n/!!!\\  2 DANO: Carta de moeda em Military Base.</Text>
        <Text preferredHeight="110" fontSize="12" color="#E2E8EE"> .--------.\n | []  [] |\n |________|\n    ||||\nLOJA CENTRAL: seis torres, três mapas e três terrenos compartilhados. Arraste uma torre para o CAMPO para comprar; para queimar uma oferta pagando o custo, arraste-a ao DESCARTE DA LOJA.</Text>
        <Text preferredHeight="72" fontSize="11" color="#AFC0CC">DECK DE INOVAÇÃO, DECK DE INVocAÇÃO e EXTRAS são zonas de referência física. A automação de clonar/invocar ainda não está implementada; elas não alteram o deck principal.</Text>
      </VerticalLayout>
    </VerticalScrollView>
  </VerticalLayout>
</Panel>
</Panel>
]]
-- O XML fica em [[ ]]: ali "\n" e so duas letras. Troca por quebra de linha de verdade nos textos.
UI_XML = (string.gsub(UI_XML, "\\n", "\n"))

local function vec_num(v, key, idx, fallback)
  if type(v) ~= "table" then return fallback end
  local x = v[key]
  if x == nil then x = v[idx] end
  if x == nil then return fallback end
  return tonumber(x) or fallback
end

-- ASSENTOS FIXOS EM CRUZ. A posicao do tapete NAO depende mais so da zona de mao do
-- TTS (cada mesa/save tem zonas em lugares diferentes e os quatro tapetes acabavam
-- empilhados). Modo "auto" (padrao): usa a zona de mao se ela estiver no lado certo, virada
-- para o centro e longe o bastante; senao usa a ancora fixa abaixo. TBDB_Assentos("fixo"|"mao"|"auto").
local SEAT_YAW = {White=0, Brown=180, Red=90, Blue=270}
local function seat_axis_ns(pid) return pid=="White" or pid=="Brown" end
local function seat_need(pid)
  -- distancia minima do centro (mundo), igual ao calculo do TBDB_SeatReport
  local L = TBDB.player_layout and TBDB.player_layout(pid) or {mat_z_max=9.5}
  local shop = TBDB.SHOP_LAYOUT or {mat_w=7.8, mat_d=5.6}
  local half = seat_axis_ns(pid) and (shop.mat_d or 5.6)/2 or (shop.mat_w or 7.8)/2
  local S = tonumber(TBDB_G and TBDB_G.layout_scale) or TBDB.ESCALA_PADRAO or 2
  return ((L.mat_z_max or 9.5) + half + 0.30) * S
end
local function seat_anchor(pid)
  local yaw = SEAT_YAW[pid]
  local D = math.ceil(math.max(seat_need("White"), seat_need("Red")) + 0.5)
  local a = math.rad(yaw)
  local fx, fz = math.sin(a), math.cos(a)
  local rx, rz = math.cos(a), -math.sin(a)
  return {
    position={x=-fx*D, y=0, z=-fz*D},
    rotation={x=0,y=yaw,z=0},
    right={x=rx,y=0,z=rz},
    forward={x=fx,y=0,z=fz},
    up={x=0,y=1,z=0},
  }
end
local function seat_hand_acceptable(pid, f)
  local yaw = SEAT_YAW[pid]
  if not yaw then return true end
  local a = math.rad(yaw)
  local ex, ez = math.sin(a), math.cos(a)
  if f.forward.x*ex + f.forward.z*ez < 0.95 then return false end       -- nao esta virada como a cruz pede
  local px, pz = f.position.x, f.position.z
  local ahead = -(px*f.forward.x + pz*f.forward.z)                      -- ate o centro, andando para a frente
  local lateral = math.abs(px*f.right.x + pz*f.right.z)
  return ahead >= seat_need(pid) - 0.5 and lateral <= 3
end

local function seat_frame(pid)
  local f = TBDB.seat_frame_raw(pid)
  local mode = TBDB_G and TBDB_G.seat_mode or "auto"
  if SEAT_YAW[pid] and mode ~= "mao" then
    if mode == "fixo" or not seat_hand_acceptable(pid, f) then return seat_anchor(pid) end
  end
  return f
end

function TBDB.seat_frame_raw(pid)
  local fallback = {
    position={x=0,y=0,z=9},
    rotation={x=0,y=0,z=0},
    right={x=1,y=0,z=0},
    forward={x=0,y=0,z=-1},
    up={x=0,y=1,z=0},
  }
  local ok, tf = pcall(function()
    local p = Player[pid]
    if not p then return nil end
    return p.getHandTransform()
  end)
  if not ok or type(tf) ~= "table" or type(tf.position) ~= "table" then return fallback end
  local f = {
    position={
      x=vec_num(tf.position,"x",1,0),
      y=vec_num(tf.position,"y",2,0),
      z=vec_num(tf.position,"z",3,9),
    },
    rotation={
      x=vec_num(tf.rotation,"x",1,0),
      y=vec_num(tf.rotation,"y",2,0),
      z=vec_num(tf.rotation,"z",3,0),
    },
    right={
      x=vec_num(tf.right,"x",1,1),
      y=vec_num(tf.right,"y",2,0),
      z=vec_num(tf.right,"z",3,0),
    },
    forward={
      x=vec_num(tf.forward,"x",1,0),
      y=vec_num(tf.forward,"y",2,0),
      z=vec_num(tf.forward,"z",3,-1),
    },
    up={
      x=vec_num(tf.up,"x",1,0),
      y=vec_num(tf.up,"y",2,1),
      z=vec_num(tf.up,"z",3,0),
    },
  }
  return f
end

-- ESCALA DO LAYOUT. Toda a geometria (player_layout, SHOP, trilha) e escrita em
-- "unidades de projeto" (a escala 1 era miuda: celulas de 0.54). A escala multiplica
-- posicoes e tamanhos no mundo; alturas (y) nao mudam. Padrao 2.0 (mesa grande, pecas legiveis).
TBDB.ESCALA_PADRAO = 2.0
local function layout_scale()
  local s = tonumber(TBDB_G and TBDB_G.layout_scale) or TBDB.ESCALA_PADRAO
  if s < 0.25 then s = 0.25 elseif s > 6 then s = 6 end
  return s
end
TBDB.layout_scale = layout_scale

local function local_to_world(pid, dx, dz, y)
  local f = seat_frame(pid)
  local p, r, fw = f.position, f.right, f.forward
  local S = layout_scale()
  dx, dz = dx*S, dz*S
  return {
    x=p.x + r.x*dx + fw.x*dz,
    y=(y or CARD_Y),
    z=p.z + r.z*dx + fw.z*dz,
  }
end

local function table_world(x,z,y)
  local S = layout_scale()
  return {x=(tonumber(x) or 0)*S,y=tonumber(y) or CARD_Y,z=(tonumber(z) or 0)*S}
end

-- Casas da trilha de inimigos, extraídas do PDF (regras.pdf p.4; tools/trilha_pdf.json).
-- Grade de 7 linhas x 11 colunas; linha 0 = topo (longe do jogador), coluna 0 = esquerda.
-- Casa 1 = entrada dos inimigos (canto inferior esquerdo); casa 36 = fim (desclassifica).
local TRAIL_PDF = {
  {5,0},{5,1},{5,2},{5,3},{4,3},{4,4},{4,5},{5,5},{6,5},{6,6},{6,7},{5,7},
  {5,8},{5,9},{4,9},{3,9},{3,10},{2,10},{1,10},{1,9},{1,8},{1,7},{0,7},{0,6},
  {0,5},{1,5},{2,5},{2,4},{2,3},{1,3},{0,3},{0,2},{0,1},{1,1},{2,1},{2,0},
}
TBDB.TRAIL_PDF = TRAIL_PDF

local function player_layout(pid)
  -- LAYOUT REFEITO (v0.5.12, grade unica). Unidades de projeto; a escala do jogo (2.0) multiplica x e z.
  -- Eixo local do assento: x = direita de quem senta; z = 0 na borda do jogador, cresce ate o centro.
  -- Grade de 5 colunas (passo 1.62, zonas de 1.30) usada por pilhas, acoes e mapas/terrenos.
  -- Folgas minimas entre zonas: 0.32. Nada sobrepoe outra zona de outra faixa.
  local L = {
    board_x=0,
    header_dz=0.20, header_scale={6.00,0.04,0.20},
    -- faixa 1: mao (tapete proprio)
    hand_tile_z1=0.40, hand_tile_z2=2.20,
    hand_dx=0, hand_dz=1.25, hand_step=0.95, hand_scale={0.82,0.10,1.15},
    -- faixa 2: acoes (5 colunas)
    action_dz=2.75, action_scale={8.00,0.045,0.80},
    action_slots={evolve=-3.24,coin=-1.62,draw=0,skull=1.62,military_damage=3.24},
    -- faixa 3: pilhas (5 colunas)
    deck_dx=-3.24, discard_dx=-1.62, innovation_dx=0.00, invocation_dx=1.62, extras_dx=3.24,
    piles_dz=3.95, pile_scale={1.30,0.055,1.00},
    -- faixa 4: mapas (2 slots + inventario), terreno (1 slot + inventario)
    map_slot_dx={-3.24,-1.62}, map_slot_dz=5.45,
    map_inventory_dx=0.00, map_inventory_dz=5.45,
    map_scale={1.30,0.065,0.90},
    terrain_x=1.62, terrain_slot_dz=5.45, terrain_scale={1.30,0.06,0.90},
    terrain_inventory_x=3.24, terrain_inventory_dz=5.45,
    inventory_scale={0.38,0.045,0.34}, inv_zone={1.30,0.05,0.90}, inv_pitch_x=0.42, inv_pitch_z=0.40,
    -- faixa 5: campo 3 linhas x 10 colunas
    field_dx=0, field_rows={6.55,7.30,8.05},
    field_x_start=-3.60, field_x_step=0.80,
    field_scale={0.66,0.06,0.62},
    field_board_scale={8.00,0.045,2.60},
    enemy_scale={0.45,0.075,0.51},
    track_card_scale={0.44,0.07,0.50},
    -- tapete base: da faixa 2 ao fim do campo
    base_tile_z1=2.30, mat_x_min=-4.00, mat_x_max=4.00, mat_z_min=0.40, mat_z_max=9.00,
    -- trilha: peca propria ao lado direito do tapete base, alinhada a ele
    track_cols=11, track_rows=7, track_x_step=0.62, track_z_step=0.65,
    track_gap=0.50, track_tile_w=7.20, track_tile_d=5.10,
    track_scale={7.20,0.045,5.10}, track_cell_scale={0.56,0.04,0.58},
  }
  L.track_dx=L.mat_x_max+L.track_gap+L.track_tile_w/2
  L.track_dz=L.base_tile_z1+L.track_tile_d/2
  L.track_x_start=L.track_dx-(L.track_cols-1)*L.track_x_step/2
  return L
end

-- Geometria: TRAIL_PDF[i] é a i-ésima casa NO DESENHO DO PDF (i=1 embaixo à esquerda, i=36 em
-- cima à esquerda). Os inimigos entram na casa 36 do desenho e terminam na 1 (pedido do usuário),
-- então a casa de jogo n (pos=1 entrada) fica na célula 37-n do desenho e exibe o número 37-n.
local function track_geo_index(n)
  return #TRAIL_PDF+1-math.max(1,math.min(#TRAIL_PDF,tonumber(n) or 1))
end
-- Centro (dx,dz locais ao assento) da casa de jogo n (pos), 1..36.
local function track_cell_xz(L,n)
  local cell=TRAIL_PDF[track_geo_index(n)]
  local x=L.track_dx+(cell[2]-(L.track_cols-1)/2)*L.track_x_step
  local z=L.track_dz+((L.track_rows-1)/2-cell[1])*L.track_z_step
  if TBDB_G and TBDB_G.track_rotate180==true then x,z=2*L.track_dx-x,2*L.track_dz-z end
  return x,z
end
TBDB.track_cell_xz = track_cell_xz
TBDB.track_geo_index = track_geo_index
-- Direção da seta (frente = longe do jogador) da casa de jogo n para a n+1 (n+1 = célula anterior do desenho).
local function track_arrow(n,total)
  if n>=(total or #TRAIL_PDF) then return "X" end
  local a,b=TRAIL_PDF[track_geo_index(n)],TRAIL_PDF[track_geo_index(n+1)]
  local g
  if b[2]>a[2] then g=">" elseif b[2]<a[2] then g="<" elseif b[1]<a[1] then g="^" else g="v" end
  if TBDB_G and TBDB_G.track_rotate180==true then
    g=({[">"]="<",["<"]=">",["^"]="v",["v"]="^"})[g]
  end
  return g
end
TBDB.track_arrow = track_arrow

-- Loja central (coordenadas do mundo; centro da mesa = 0,0). Seis torres,
-- três mapas, três terrenos e uma zona de descarte onde se paga para queimar.
local SHOP = {
  tower_x_step=1.30, tower_z=-1.75, tower_scale={1.12,0.08,1.45},
  offer_z=0.35, offer_scale={1.12,0.06,1.45},
  map_x={-3.25,-1.95,-0.65}, terrain_x={0.65,1.95,3.25},
  burn_z=2.55, burn_w=7.80, burn_d=0.80,
  tower_bar_z=-2.80, offer_bar_z=-0.62,
  mat_w=8.40, mat_d=6.40,
}
SHOP.tower_x={}
for i=1,6 do SHOP.tower_x[i]=(i-3.5)*SHOP.tower_x_step end
TBDB.SHOP_LAYOUT = SHOP

TBDB.player_layout = player_layout

local function in_rect(x,z,cx,cz,hw,hd)
  return math.abs(x-cx)<=hw and math.abs(z-cz)<=hd
end

local function seat_rotation(pid)
  local r = seat_frame(pid).rotation or {}
  -- A card lies flat on the table. Preserve only the seat's yaw so all cards
  -- face the seated player; discard pitch/roll inherited from hand transforms.
  return {x=0, y=vec_num(r,"y",2,0), z=0}
end

local function world_to_seat(pid, pos)
  local f = seat_frame(pid)
  local dx = pos.x - f.position.x
  local dz = pos.z - f.position.z
  local S = layout_scale()
  return (dx*f.right.x + dz*f.right.z)/S, (dx*f.forward.x + dz*f.forward.z)/S
end

local function house_x(pos)
  return TRACK_FIRST_X + ((pos or 1) - 1) * TRACK_STEP_X
end

local function get_tagged()
  local ok, list = pcall(function() return getObjectsWithTag(VISUAL_TAG) end)
  if ok and type(list) == "table" then return list end
  return {}
end

local function destroy_visuals()
  pending_spawns = {}
  for _, obj in ipairs(get_tagged()) do pcall(function() destroyObject(obj) end) end
end

local function set_memo(obj, memo)
  pcall(function() obj.memo = memo end)
  pcall(function() obj.setGMNotes(memo) end)
end

local function get_memo(obj)
  local ok, v = pcall(function() return obj.memo end)
  if ok and v and v ~= "" then return v end
  local ok2, v2 = pcall(function() return obj.getGMNotes() end)
  if ok2 then return v2 or "" end
  return ""
end

local function find_visuals()
  local found = {}
  for _, obj in ipairs(get_tagged()) do
    local memo = get_memo(obj)
    if memo ~= "" then found[memo] = obj end
  end
  return found
end

local function card_color(card, zone)
  if zone == "enemy" then return {r=0.58,g=0.15,b=0.14} end
  if zone == "track" then return {r=0.22,g=0.26,b=0.30} end
  if zone == "shop" then return {r=0.25,g=0.32,b=0.47} end
  if zone == "field" then return {r=0.13,g=0.36,b=0.52} end
  if card and card.tipo == "recurso" then
    if card.acao == "caveira" then return {r=0.34,g=0.36,b=0.39} end
    if card.acao == "coringa" then return {r=0.50,g=0.40,b=0.17} end
    return {r=0.67,g=0.51,b=0.14}
  end
  if card and card.tipo == "mapa" then return {r=0.43,g=0.27,b=0.55} end
  return {r=0.15,g=0.32,b=0.52}
end

local function trim_text(s, max_len)
  s = tostring(s or "—")
  if #s > max_len then return string.sub(s,1,max_len-1) .. "…" end
  return s
end

local function card_ascii_art(card, zone)
  local name = string.lower(tostring(card.nome or ""))
  if zone == "enemy" then
    if card.boss or string.find(name, "boss", 1, true) then
      return "  .-====-.\n / BOSS  \\\n |  XX  |\n  '----'"
    elseif card.hidden or string.find(name, "hidden", 1, true) then
      return "  .----.\n | ???? |\n | .--. |\n  '----'"
    elseif string.find(name, "toxic", 1, true) or string.find(name, "slime", 1, true) or string.find(name, "goo", 1, true) then
      return "  .-~~-.\n ( o  o )\n  \\ -- /\n   '---'"
    else
      return "  .----.\n | x  x |\n |  ^^ |\n  '----'"
    end
  end
  if card.tipo == "terreno" then
    return [=[+----------+
|  /\  /\  |
| /__\/__\ |
|  LOTE    |
+----------+]=]
  end
  if card.tipo == "mapa" then
    return "  /\\  /\\\n /  \\/  \\\n | _    _ |\n |_|__|__|"
  end
  if card.tipo == "recurso" then
    if card.acao == "moeda" then
      return "  .-----.\n /  $$$  \\\n | MOEDA |\n  '-----'"
    elseif card.acao == "caveira" then
      return "  .-----.\n | .-. |\n | (o) |\n  '-----'"
    else
      return "  .-----.\n | $ ? |\n |  *  |\n  '-----'"
    end
  end
  local family = string.lower(tostring(card.familia or ""))
  local archetype = string.lower(tostring(card.arq or ""))
  if family == "farm" or family == "market" then
    return "   ____\n _/[]  \\_\n |  __  |\n |_|__|_|"
  elseif family == "sniper" or family == "masckman" or family == "enforcer" or family == "commando" then
    return "    __\n __/ /|\n|___ ||==>\n   |_|/"
  elseif family == "commander" or family == "patrol" or family == "barraca" or archetype == "invocacao" then
    return "  ____\n | [] |\n | || |\n |_||_|"
  elseif archetype == "bruto" then
    return " .----.\n | [] |\n_|____|_\n /    \\"
  elseif archetype == "area" then
    return " .  *  .\n* .--. *\n (BOOM)\n* '--' *"
  elseif archetype == "suporte" then
    return " .----.\n | ++ |\n |____|\n |____|"
  end
  return "   /\\\n _/==\\_\n | [] |\n |_|__|"
end

local function card_label(card, zone)
  if zone == "enemy" then
    local lines = {
      card_ascii_art(card,zone),
      string.upper(tostring(card.nome)),
      "HP " .. tostring(card.hp or 0) .. "/" .. tostring(card.hp_max or card.hp or 0) .. "  MOV " .. tostring(card.mov or 0),
    }
    if (card.armadura or 0) > 0 then lines[#lines+1] = "ARM " .. tostring(card.armadura) end
    if card.hidden then lines[#lines+1] = "HIDDEN" end
    if card.boss then lines[#lines+1] = "BOSS" end
    if (card.recurso or 0) > 0 then lines[#lines+1] = "+" .. tostring(card.recurso) .. " MOEDAS" end
    local effects = {}
    for k,v in pairs(card.efeitos or {}) do
      if v == true then effects[#effects+1] = string.upper(k) elseif type(v)=="number" then effects[#effects+1] = string.upper(k) .. " " .. tostring(v) end
    end
    table.sort(effects)
    if #effects > 0 then lines[#lines+1] = table.concat(effects," / ") end
    return table.concat(lines,"\n")
  end
  local art = card_ascii_art(card,zone)
  if card.tipo == "terreno" then
    return art .. "\n" .. string.upper(tostring(card.nome)) .. "\nPREÇO " .. tostring(card.custo or 0)
      .. " | RENDA " .. tostring(card.renda or 0) .. "/TURNO\n" .. trim_text(card.efeito or "Propriedade", 48)
  end
  if card.tipo == "mapa" then
    return art .. "\n" .. string.upper(tostring(card.nome)) .. "\nMAPA  |  " .. tostring(card.custo or "—") .. " MOEDAS\n" .. trim_text(card.efeito or "Efeito não cadastrado", 48)
  end
  if card.tipo == "recurso" then
    local choice = card.efeito or "RECURSO"
    if card.acao == "moeda" then choice = "+1 MOEDA  OU  COMPRAR 1 CARTA" end
    if card.acao == "coringa" then choice = "+1 MOEDA  OU  CAVEIRA" end
    if card.acao == "caveira" then choice = "SUJEIRA DE DECK" end
    return art .. "\n" .. string.upper(tostring(card.nome)) .. "\nRECURSO  |  CUSTO " .. tostring(card.custo or 0) .. "\n" .. trim_text(choice, 44)
  end
  local title = string.upper(tostring(card.nome))
  local stats = "DANO " .. tostring(card.dano or 0) .. " x " .. tostring(card.atks or 1)
  if card.dano_distancia then stats = "DANO " .. tostring(card.dano or 0) .. " / " .. tostring(card.dano_distancia) .. " DIST." end
  if card.hp then stats = stats .. "  HP " .. tostring(card.hp) end
  local cost = "CUSTO " .. tostring(card.custo or 0)
  if card.evol then cost = cost .. "  |  EVO " .. tostring(card.evol) end
  local effect = trim_text(card.efeito or card.effect_text or "SEM HABILIDADE", 44)
  return art .. "\n" .. title .. "\n" .. string.upper(tostring(card.arq or "TORRE")) .. "  LV " .. tostring(card.lv or 1) .. "\n" .. cost .. "\n" .. stats .. "\n" .. effect
end

local function clear_object_buttons(obj)
  pcall(function() obj.clearButtons() end)
end

-- =====================================================================
-- RENDERIZADOR v0.5.7
-- Cartas: objetos Card reais, usando CustomDeck com FaceURL e BackURL.
-- Marcadores de zona: botões visíveis com dimensões reais (nunca 0 x 0).
-- =====================================================================
-- BEGIN ATLAS800 (gerado por tools/gerar_atlas800.py; nao editar a mao)
local CARD_ATLAS = {
  ["carta de moeda"] = {sheet=8, slot=38, rows=7, status="confirmado"},
  ["carta de caveira"] = {sheet=8, slot=12, rows=7, status="confirmado"},
  ["carta de recursos"] = {sheet=10, slot=36, rows=7, status="confirmado"},
  ["scolt lv1"] = {sheet=12, slot=16, rows=3, status="confirmado"},
  ["scolt lv2"] = {sheet=8, slot=63, rows=7, status="confirmado"},
  ["scolt lv3"] = {sheet=1, slot=30, rows=7, status="confirmado"},
  ["scolt lv4"] = {sheet=10, slot=8, rows=7, status="confirmado"},
  ["scolt lv5"] = {sheet=11, slot=50, rows=7, status="confirmado"},
  ["sniper lv1"] = {sheet=7, slot=5, rows=7, status="corrigido_visual"},
  ["sniper lv2"] = {sheet=2, slot=40, rows=7, status="confirmado"},
  ["sniper lv3"] = {sheet=5, slot=35, rows=7, status="confirmado"},
  ["sniper lv4"] = {missing=true},
  ["sniper lv5"] = {sheet=5, slot=26, rows=7, status="confirmado"},
  ["soldier lv1"] = {sheet=9, slot=49, rows=7, status="confirmado"},
  ["soldier lv2"] = {sheet=11, slot=58, rows=7, status="confirmado"},
  ["soldier lv3"] = {sheet=4, slot=46, rows=7, status="confirmado"},
  ["soldier lv4"] = {sheet=6, slot=10, rows=7, status="confirmado"},
  ["soldier lv5"] = {sheet=8, slot=45, rows=7, status="confirmado"},
  ["commander lv1"] = {sheet=9, slot=48, rows=7, status="confirmado"},
  ["commander lv2"] = {sheet=11, slot=64, rows=7, status="confirmado"},
  ["commander lv3"] = {sheet=12, slot=11, rows=3, status="confirmado"},
  ["commander lv4"] = {sheet=6, slot=65, rows=7, status="confirmado"},
  ["commander lv5"] = {sheet=1, slot=2, rows=7, status="confirmado"},
  ["masckman lv1"] = {sheet=6, slot=18, rows=7, status="candidato"},
  ["masckman lv2"] = {sheet=11, slot=31, rows=7, status="confirmado"},
  ["masckman lv3"] = {sheet=4, slot=30, rows=7, status="confirmado"},
  ["masckman lv4"] = {sheet=10, slot=21, rows=7, status="candidato"},
  ["masckman lv5"] = {sheet=10, slot=46, rows=7, status="candidato"},
  ["anarquista lv1"] = {sheet=1, slot=29, rows=7, status="confirmado"},
  ["patrol lv1"] = {sheet=7, slot=66, rows=7, status="confirmado"},
  ["farm lv1"] = {sheet=1, slot=26, rows=7, status="confirmado"},
  ["farm lv2"] = {sheet=3, slot=16, rows=7, status="confirmado"},
  ["market lv1"] = {sheet=11, slot=30, rows=7, status="candidato"},
  ["shotgun lv1"] = {sheet=11, slot=61, rows=7, status="confirmado"},
  ["shotgun lv2"] = {sheet=8, slot=67, rows=7, status="candidato"},
  ["enforcer lv1"] = {sheet=7, slot=62, rows=7, status="confirmado"},
  ["enforcer lv2"] = {sheet=9, slot=26, rows=7, status="confirmado"},
  ["commando lv1"] = {sheet=10, slot=67, rows=7, status="confirmado"},
  ["commando lv2"] = {sheet=6, slot=66, rows=7, status="confirmado"},
  ["fragger lv1"] = {sheet=8, slot=66, rows=7, status="confirmado"},
  ["fragger lv2"] = {sheet=2, slot=67, rows=7, status="candidato"},
  ["tuber lv1"] = {sheet=3, slot=34, rows=7, status="confirmado"},
  ["scarecrow"] = {sheet=5, slot=24, rows=7, status="confirmado"},
  ["cryogunner lv1"] = {sheet=9, slot=51, rows=7, status="confirmado"},
  ["cryogunner lv2"] = {sheet=1, slot=54, rows=7, status="candidato"},
  ["cryogunner lv3"] = {sheet=7, slot=12, rows=7, status="candidato"},
  ["cryogunner lv4"] = {sheet=7, slot=21, rows=7, status="candidato"},
  ["cryogunner lv5"] = {missing=true},
  ["shotgun lv3"] = {missing=true},
  ["fragger lv3"] = {sheet=11, slot=33, rows=7, status="confirmado"},
  ["fragger lv4"] = {missing=true},
  ["tuber lv2"] = {sheet=8, slot=9, rows=7, status="confirmado"},
  ["patrol lv2"] = {sheet=7, slot=47, rows=7, status="confirmado"},
  ["barraca lv1"] = {sheet=5, slot=69, rows=7, status="confirmado"},
  ["barraca lv2"] = {sheet=6, slot=41, rows=7, status="confirmado"},
  ["mercenary lv1"] = {sheet=2, slot=53, rows=7, status="confirmado"},
  ["mercenary lv2"] = {sheet=11, slot=40, rows=7, status="confirmado"},
  ["mercenary lv3"] = {sheet=1, slot=18, rows=7, status="confirmado"},
  ["snowballer lv1"] = {sheet=3, slot=14, rows=7, status="confirmado"},
  ["snowballer lv2"] = {missing=true},
  ["mortal lv1"] = {sheet=3, slot=44, rows=7, status="confirmado"},
  ["mortal lv2"] = {sheet=6, slot=15, rows=7, status="candidato"},
  ["farm lv3"] = {sheet=5, slot=54, rows=7, status="confirmado"},
  ["farm lv4"] = {missing=true},
  ["farm lv5"] = {missing=true},
  ["enforcer lv3"] = {sheet=12, slot=8, rows=3, status="confirmado"},
  ["normal"] = {sheet=3, slot=61, rows=7, status="candidato"},
  ["speed"] = {sheet=9, slot=45, rows=7, status="candidato"},
  ["slow"] = {sheet=11, slot=8, rows=7, status="confirmado"},
  ["boss 1"] = {sheet=1, slot=3, rows=7, status="candidato"},
  ["final wave"] = {sheet=1, slot=51, rows=7, status="confirmado"},
  ["mystery"] = {sheet=6, slot=59, rows=7, status="candidato"},
  ["hidden"] = {sheet=8, slot=48, rows=7, status="candidato"},
  ["boss 2"] = {sheet=11, slot=36, rows=7, status="candidato"},
  ["lightning"] = {sheet=7, slot=50, rows=7, status="confirmado"},
  ["necromancer"] = {sheet=6, slot=35, rows=7, status="confirmado"},
  ["summon"] = {sheet=3, slot=36, rows=7, status="confirmado"},
  ["boss 3"] = {sheet=7, slot=2, rows=7, status="candidato"},
  ["lava"] = {sheet=6, slot=4, rows=7, status="confirmado"},
  ["petrified"] = {sheet=6, slot=3, rows=7, status="candidato"},
  ["hidden boss"] = {sheet=1, slot=53, rows=7, status="confirmado"},
  ["hidden 2"] = {missing=true},
  ["boss 4"] = {sheet=3, slot=39, rows=7, status="candidato"},
  ["toxic"] = {sheet=6, slot=60, rows=7, status="confirmado"},
  ["fire spirits"] = {sheet=1, slot=48, rows=7, status="candidato"},
  ["slime"] = {sheet=10, slot=47, rows=7, status="confirmado"},
  ["goo"] = {missing=true},
  ["mystery 2"] = {missing=true},
  ["necromancer boss"] = {missing=true},
  ["guardian"] = {sheet=11, slot=9, rows=7, status="candidato"},
  ["void"] = {sheet=6, slot=70, rows=7, status="confirmado"},
  ["verdun"] = {sheet=8, slot=29, rows=7, status="confirmado"},
  ["shrangi la"] = {sheet=5, slot=5, rows=7, status="confirmado"},
  ["mythical shore"] = {sheet=7, slot=7, rows=7, status="confirmado"},
  ["military base"] = {sheet=4, slot=58, rows=7, status="confirmado"},
  ["grassy islands"] = {sheet=2, slot=24, rows=7, status="confirmado"},
  ["western"] = {sheet=6, slot=22, rows=7, status="confirmado"},
  ["chaos"] = {sheet=4, slot=64, rows=7, status="candidato"},
  ["bordelands"] = {sheet=2, slot=52, rows=7, status="candidato"},
  ["midnigth road"] = {sheet=6, slot=25, rows=7, status="confirmado"},
}
TBDB.CARD_ATLAS = CARD_ATLAS
-- END ATLAS800

-- Atlas800: 12 folhas (1..11 com 10x7, 12 com 10x3). Cada carta aponta para a sua folha e casa.
-- O TTS usa CardID = folha*100 + (casa-1) e uma entrada de CustomDeck por folha.
local CARD_SHEET_COLUMNS = 10
local CARD_SHEET_COUNT = 12
local CARD_BASE_WIDTH = 2.50
local CARD_BASE_HEIGHT = 3.50

local function clear_object_buttons(obj)
  pcall(function() obj.clearButtons() end)
end

local function is_http_url(v)
  return string.match(tostring(v or ""),"^https?://%S+$") ~= nil
end

local function card_atlas_for(name)
  local e = TBDB.CARD_ATLAS and TBDB.CARD_ATLAS[string.lower(tostring(name or ""))]
  if not e or e.missing then return nil end
  return e
end

-- Uma carta so vira textura se a SUA folha e o verso existem; senao vira bloco com o nome.
local function card_textured_for(name)
  local e = card_atlas_for(name)
  if not e then return false end
  local sheets = TBDB_G and TBDB_G.card_sheets or {}
  local back = TBDB_G and TBDB_G.card_assets and TBDB_G.card_assets.back or ""
  return is_http_url(sheets[e.sheet]) and is_http_url(back)
end
TBDB.card_textured_for = card_textured_for
TBDB.card_atlas_for = card_atlas_for

local function custom_card_scale(scale)
  local sx = vec_num(scale, 1, 1, 2.05)
  local sz = vec_num(scale, 3, 3, 2.82)
  return {x=sx / CARD_BASE_WIDTH, y=1.0, z=sz / CARD_BASE_HEIGHT}
end

local function add_flat_click(obj, fn, tooltip)
  -- sobre o tapete: um botao transparente do tamanho do bloco (unidades de mundo)
  local sx,sy,sz
  sx,sy,sz = 1,1,1
  pcall(function() local sc=obj.getScale(); sx=tonumber(sc.x) or 1; sy=tonumber(sc.y) or 1; sz=tonumber(sc.z) or 1 end)
  local oy = 0.78
  pcall(function() oy = tonumber(obj.getPosition().y) or 0.78 end)
  pcall(function()
    obj.createButton({click_function=fn, function_owner=Global, label="",
      position={0,(0.8575+0.03-oy)/math.max(sy,0.001),0},
      scale={1/math.max(sx,0.001),1/math.max(sy,0.001),1/math.max(sz,0.001)},
      width=math.max(10,math.floor(sx*0.96*1000)), height=math.max(10,math.floor(sz*0.96*1000)),
      font_size=1, color={r=0,g=0,b=0,a=0.02}, font_color={r=1,g=1,b=1,a=0}, tooltip=tooltip or ""})
  end)
end

local function add_click_overlay(obj, width, height, tooltip)
  pcall(function()
    obj.createButton({
      click_function="TBDB_UI_CardClick", function_owner=Global,
      label="", position={0,0.055,0}, width=width or 1250, height=height or 1700,
      font_size=1, color={r=0,g=0,b=0,a=0.01}, font_color={r=1,g=1,b=1,a=0},
      tooltip=tooltip or "Clique para selecionar",
    })
  end)
end

local function add_enemy_click(obj,status)
  pcall(function()
    obj.createButton({
      click_function="TBDB_UI_CardClick", function_owner=Global,
      label="", position={0,0.058,0}, width=1450, height=2050, font_size=1,
      color={r=0,g=0,b=0,a=0.015}, font_color={r=1,g=1,b=1,a=0},
      tooltip="Clique para selecionar este inimigo como alvo",
    })
  end)
  pcall(function()
    obj.createButton({
      click_function="TBDB_UI_CardClick", function_owner=Global,
      label=tostring(status or "HP —"), position={0,0.066,0.34},
      width=780,height=190,font_size=38,
      color={r=0.22,g=0.025,b=0.035,a=0.96},
      font_color={r=1,g=0.95,b=0.92,a=1},
      tooltip="HP atual / máximo · armadura · posição na fila",
    })
  end)
end

-- Menu do clique direito numa carta da mão (menu nativo do TTS). Usa as MESMAS ações dos
-- botões da tela, então o que aparece aqui é exatamente o que a regra permite agora.
local function hand_card_actions(pid, card)
  local P = TBDB_G.players and TBDB_G.players[pid]
  local items = {}
  if not P or not card then return items end
  if card.tipo == "recurso" then
    if card.acao ~= "caveira" then items[#items+1] = {label="Gerar +1 moeda", run=function() return TBDB.use_resource(TBDB_G,pid,"coin") end} end
    if card.acao == "moeda" then
      items[#items+1] = {label="Comprar 1 carta do deck", run=function() return TBDB.use_resource(TBDB_G,pid,"draw") end}
      if P.map == "military" then items[#items+1] = {label="Causar 2 de dano bruto (Military)", run=function() return TBDB.use_resource(TBDB_G,pid,"military_damage") end} end
    end
    if card.acao == "coringa" then items[#items+1] = {label="Usar como caveira", run=function() return TBDB.use_resource(TBDB_G,pid,"skull") end} end
  elseif card.tipo == "torre" then
    items[#items+1] = {label="Jogar no campo", run=function() return TBDB.play_selected(TBDB_G,pid) end}
  end
  items[#items+1] = {label="Descartar", run=function() return TBDB.discard_selected(TBDB_G,pid) end}
  return items
end

local function add_hand_card_menu(obj, pid, uid, card)
  pcall(function() obj.clearContextMenu() end)
  for _,item in ipairs(hand_card_actions(pid, card)) do
    pcall(function()
      obj.addContextMenuItem(item.label, function(player_color)
        if player_color ~= pid then return end
        -- seleciona esta carta e roda a ação; erro aparece no chat do jogador
        local function show_err(msg)
          if TBDB.message_error then TBDB.message_error(msg, pid) else printToAll(tostring(msg), {1,0.55,0.30}) end
        end
        local sel_ok, sel_err = TBDB.select_hand_card(TBDB_G, pid, uid)
        if not sel_ok then show_err(sel_err or "carta não está mais na mão"); return end
        local ok, err = item.run()
        if not ok then show_err(err or "ação não permitida agora") end
        if TBDB.flush_log and TBDB_G and TBDB_G.saida then TBDB.flush_log() end
        TBDB_UI_Sync(pid)
      end)
    end)
  end
end

local function apply_card_properties(obj,key,name,description,pos,scale,rotation,opts)
  opts = opts or {}
  set_memo(obj,key)
  pcall(function() obj.setName(name) end)
  pcall(function() obj.setDescription(description or "") end)
  pcall(function() obj.setPosition(pos) end)
  pcall(function() obj.setRotation(rotation or {0,0,0}) end)
  pcall(function() obj.setScale(custom_card_scale(scale)) end)
  pcall(function() obj.setColorTint({r=1,g=1,b=1}) end)
  pcall(function() obj.use_gravity = false end)
  pcall(function() obj.auto_raise = true end)
  pcall(function() obj.locked = opts.locked == true end)
  pcall(function() obj.interactable = opts.interactable ~= false end)
  clear_object_buttons(obj)
  if opts.hand_card and opts.hand_owner then add_hand_card_menu(obj, opts.hand_owner, opts.hand_uid, opts.hand_card)
  else pcall(function() obj.clearContextMenu() end) end
  if opts.enemy_click then add_enemy_click(obj,opts.enemy_status)
  elseif opts.deck_view then add_click_overlay(obj, 1450, 2050, "Clique para abrir o inventário e a rotação completa")
  elseif opts.selectable then add_click_overlay(obj, opts.click_width or 1450, opts.click_height or 2050, opts.click_tooltip or "Clique para selecionar esta carta") end
end

local function ensure_card_object(found,used,key,name,description,pos,scale,rotation,opts)
  used[key] = true
  opts = opts or {}
  local entry = card_atlas_for(opts.card_name or name)
  if entry == nil then
    printToAll("TBDb: a carta '"..tostring(opts.card_name or name).."' não tem arte no Atlas800.",{1,0.45,0.25})
    return nil
  end
  local sheets = TBDB_G and TBDB_G.card_sheets or {}
  local face_url = tostring(sheets[entry.sheet] or "")
  local back_url = tostring(TBDB_G.card_assets and TBDB_G.card_assets.back or "")
  if not is_http_url(face_url) or not is_http_url(back_url) then return nil end

  local obj = found[key]
  if obj then
    local tag = ""
    pcall(function() tag = tostring(obj.tag or "") end)
    local is_card = (tag == "Card" or tag == "CardCustom")
    if not is_card then
      pcall(function() destroyObject(obj) end)
      found[key] = nil
      obj = nil
    end
  end

  if obj then
    local held = false
    pcall(function() held = obj.held_by_color ~= nil and obj.held_by_color ~= "" end)
    if not held then apply_card_properties(obj,key,name,description,pos,scale,rotation,opts) end
    return obj
  end
  if pending_spawns[key] then return nil end
  pending_spawns[key] = true

  local card_scale = custom_card_scale(scale)
  local custom_deck = {
    [tostring(entry.sheet)] = {
      FaceURL=face_url,
      BackURL=back_url,
      NumWidth=CARD_SHEET_COLUMNS,
      NumHeight=entry.rows,
      BackIsHidden=true,
      UniqueBack=false,
      Sideways=false,
    }
  }
  local card_id = entry.sheet*100 + (entry.slot - 1)
  local data = {
    Name="Card",
    Nickname=tostring(name),
    Description=tostring(description or ""),
    Memo=key,
    GMNotes=key,
    CardID=card_id,
    CustomDeck=custom_deck,
    Transform={
      posX=pos.x, posY=pos.y, posZ=pos.z,
      rotX=(rotation and (rotation.x or rotation[1])) or 0,
      rotY=(rotation and (rotation.y or rotation[2])) or 0,
      rotZ=(rotation and (rotation.z or rotation[3])) or 0,
      scaleX=card_scale.x, scaleY=card_scale.y, scaleZ=card_scale.z,
    },
  }
  local ok,err = pcall(function()
    spawnObjectData({
      data=data, position=pos, rotation=rotation or {0,0,0}, scale=card_scale,
      callback_function=function(spawned)
        pending_spawns[key] = nil
        if not spawned then return end
        pcall(function() spawned.addTag(VISUAL_TAG) end)
        apply_card_properties(spawned,key,name,description,pos,scale,rotation,opts)
      end,
    })
  end)
  if not ok then
    pending_spawns[key] = nil
    printToAll("TBDb: falha ao criar carta 3D '"..tostring(name).."': "..tostring(err),{1,0.4,0.25})
  end
  return nil
end

-- =====================================================================
-- ICONOGRAFIA ASCII — ESTILO MANUAL DE CAMPO / INDUSTRIAL
-- Todos os glifos são texto ASCII puro: sem imagens externas, emojis ou fontes.
-- O mesmo desenho é reutilizado no tabuleiro físico e na HUD auxiliar.
-- =====================================================================
local ASCII_ZONE_ICONS = {
  deck = {
    "+--------+",
    "|########|",
    "+--------+",
  },
  cemetery = {
    ".----.",
    "|RIP |",
    "|####|",
  },
  innovation = {
    "+----+----+",
    "|####|####|",
    "+----+----+",
  },
  invocation = {
    ".------.",
    "| (oo) |",
    "+--||--+",
  },
  extras = {
    "+----+ +----+",
    "|####| |####|",
    "+----+ +----+",
  },
  field = {
    "   ^   ",
    "  /T|  ",
    "  |#|  ",
  },
  track = {
    "o---->o---->o",
    "[36 HOUSES]",
  },
  map = {
    ".----.",
    "|/__/|",
    "+----+",
  },
  terrain = {
    "+----+",
    "| [] |",
    "|_[]_|",
  },
  shop = {
    ".------.",
    "|[][][]|",
    "+------+",
  },
  coin = {
    " .--. ",
    "( $$ )",
    " '---' ",
  },
  skull = {
    " .--. ",
    "|o  o|",
    "|_--_|",
  },
  evolve = {
    "+----+",
    "| UP |",
    "+----+",
  },
  buy = {
    "+------>",
    "| $$$ |",
    "+------+",
  },
  damage = {
    " [!!!] ",
    "  !!!  ",
    "  ||   ",
  },
  hand = {
    ".----. .----.",
    "|####| |####|",
    "'----' '----'",
  },
  enemy = {
    ".----.",
    "|X  X|",
    "| -- |",
  },
  action = {
    "+----------+",
    "|  ACTION  |",
    "+----------+",
  },
}

local function ascii_art(kind)
  local lines=ASCII_ZONE_ICONS[kind] or ASCII_ZONE_ICONS.action
  return table.concat(lines,"\n")
end

local function ascii_zone_label(kind,title,detail,extra)
  local parts={}
  for _,line in ipairs(ASCII_ZONE_ICONS[kind] or ASCII_ZONE_ICONS.action) do
    parts[#parts+1]=line
  end
  if title and title~="" then parts[#parts+1]=title end
  if detail and detail~="" then parts[#parts+1]=detail end
  if extra and extra~="" then parts[#parts+1]=extra end
  return table.concat(parts,"\n")
end

-- ======================================================================
-- BOTOES-ROTULO EM UNIDADES DE MUNDO
-- A documentacao do TTS diz que position/width/height/font_size do botao sao "relativos ao
-- Objeto": multiplicam pela escala dele. Nos blocos finos e largos do jogo (escala y ~0.04) o
-- botao ficava DENTRO do bloco (invisivel) e esticado. Aqui o botao recebe scale = 1/escala do
-- objeto e a posicao dividida por ela: tudo passa a ser em unidades de mundo
-- (1000 px de botao = 1 unidade; fonte em px = altura da letra em unidades x 1000).
-- Ajuste fino da fonte no jogo: lua TBDB_Texto(1.3)
-- ======================================================================
local BTN_PX = 1000
-- A letra do TTS sai ~1.5x mais alta que o "em" nominal (visto no jogo: linhas se sobrepunham).
local BTN_FONT_K = 0.62
local function text_scale()
  local k = tonumber(TBDB_G and TBDB_G.text_scale) or 1
  if k < 0.4 then k = 0.4 elseif k > 3 then k = 3 end
  return k
end

local function obj_scale(obj)
  local sx,sy,sz = 1,1,1
  pcall(function()
    local sc = obj.getScale()
    if sc then sx=tonumber(sc.x) or 1; sy=tonumber(sc.y) or 1; sz=tonumber(sc.z) or 1 end
  end)
  if sx < 0.001 then sx = 0.001 end
  if sy < 0.001 then sy = 0.001 end
  if sz < 0.001 then sz = 0.001 end
  return sx,sy,sz
end

-- Blocos decorativos "planos" ficam ABAIXO do tapete (o PNG e o que se ve) e so o texto
-- flutua por cima dele. FLAT_Y/TILE_TOP: alturas do mundo (tapete: centro 0.84, face 0.8575).
local FLAT_Y = 0.78
local TILE_TOP = 0.8575
local LABEL_FLAT = false -- ligado por apply_block_properties enquanto cria os botoes de um bloco plano
local function label_y(obj,sy)
  if LABEL_FLAT then
    local oy = FLAT_Y
    pcall(function() oy = tonumber(obj.getPosition().y) or FLAT_Y end)
    return TILE_TOP + 0.035 - oy
  end
  return sy*0.5+0.02
end

-- p: label, x,y,z (mundo, a partir do centro do objeto), w,h (mundo), em (altura da letra, mundo),
--    color, font_color, tooltip, click
local function world_button(obj,p)
  local sx,sy,sz = obj_scale(obj)
  local ok = pcall(function()
    obj.createButton({
      click_function=p.click or "TBDB_UI_NoOp", function_owner=Global,
      label=p.label or "",
      position={(p.x or 0)/sx,(p.y or 0)/sy,(p.z or 0)/sz},
      scale={1/sx,1/sy,1/sz},
      width=math.max(10,math.floor((p.w or 1)*BTN_PX)),
      height=math.max(10,math.floor((p.h or 0.3)*BTN_PX)),
      font_size=math.max(8,math.floor((p.em or 0.2)*BTN_PX*BTN_FONT_K*text_scale())),
      color=p.color or {r=0,g=0,b=0,a=0},
      font_color=p.font_color or {r=1,g=1,b=1,a=1},
      tooltip=p.tooltip or "",
    })
  end)
  return ok
end

local function utf8_len(str)
  local n = 0
  for _ in string.gmatch(tostring(str or ""),"[%z\1-\127\194-\244][\128-\191]*") do n = n + 1 end
  return n
end

local function add_text_label(obj,label,font_size,font_color,card_face)
  if card_face then return end
  local lines = {}
  for line in string.gmatch(tostring(label or ""),"[^"..string.char(10).."]+") do
    line = string.gsub(line,"\r","")
    if string.match(line,"%S") then lines[#lines+1] = line end
  end
  if #lines == 0 then return end
  local sx,sy,sz = obj_scale(obj)
  local W,H = sx*0.94, sz*0.92
  -- Letra minima legivel: em 0.15 (altura da letra em unidades de mundo). Linhas longas sao cortadas,
  -- e o que nao cabe sai: primeiro as linhas do pictograma ASCII (sem letra/numero), depois o fim do texto.
  local em_floor = 0.15
  local function is_art(line) return not string.find(line,"[%w\128-\255]") end
  local char_cap = math.max(6,math.floor(W/(em_floor*0.60)))
  for i,line in ipairs(lines) do
    if utf8_len(line) > char_cap then
      local cut,count = {},0
      for ch in string.gmatch(line,"[%z\1-\127\194-\244][\128-\191]*") do
        count = count + 1
        if count > char_cap-1 then break end
        cut[#cut+1] = ch
      end
      lines[i] = table.concat(cut).."…"
    end
  end
  local max_lines = math.max(1,math.min(9,math.floor(H/(em_floor*1.30))))
  while #lines > max_lines do
    local drop
    for i=#lines,1,-1 do if is_art(lines[i]) then drop = i break end end
    table.remove(lines,drop or #lines)
  end
  local n = #lines
  local maxlen = 4
  local hint = (tonumber(font_size) or 24)/24
  for _,line in ipairs(lines) do maxlen = math.max(maxlen,utf8_len(line)) end
  local em = math.min(0.30*hint, (H/n)/1.30, W/(maxlen*0.60))
  if em < em_floor then em = em_floor end
  local step = math.min(H/n, em*1.30)
  local top = (n-1)*step*0.5
  for i,line in ipairs(lines) do
    -- 1a linha em cima (para quem esta no assento, a frente e +z local)
    world_button(obj,{label=line,x=0,y=label_y(obj,sy),z=top-(i-1)*step,w=W,h=em*1.25,em=em,
      color={r=0.025,g=0.04,b=0.06,a=0.55},font_color=font_color or {r=1,g=1,b=1,a=1}})
  end
end

-- Titulo decorativo (nao usado hoje; mantido por compatibilidade). t.x,t.z,t.w,t.h em mundo.
local function add_title_button(obj,t)
  local sx,sy,sz = obj_scale(obj)
  world_button(obj,{label=t.label,x=t.x or 0,y=label_y(obj,sy),z=t.z or 0,w=t.w or sx*0.9,h=t.h or 0.4,em=t.em or 0.25,
    color={r=0.07,g=0.12,b=0.10,a=0.96},font_color={r=0.88,g=0.97,b=0.88,a=1},tooltip=t.tooltip})
end

-- Rotulo de uma casa (Campo ou Trilha): UM botao no CENTRO do bloco da propria casa.
local function add_cell_label(obj,label,font_size,font_color)
  local sx,sy,sz = obj_scale(obj)
  local nlines = 1
  for _ in string.gmatch(tostring(label or ""),string.char(10)) do nlines = nlines + 1 end
  local em = math.min(0.30*((tonumber(font_size) or 24)/24), sx*0.34, sz*0.80/(nlines*1.25))
  world_button(obj,{label=tostring(label or ""),x=0,y=label_y(obj,sy),z=0,w=sx*0.92,h=em*1.25*nlines,em=em,
    color={r=0,g=0,b=0,a=0},font_color=font_color or {r=0.98,g=0.88,b=0.68,a=1}})
end

local function add_action_bar_buttons(obj)
  local sx,sy,sz = obj_scale(obj)
  local actions={
    {icon=ascii_art("evolve"),label="EVOLUIR"},
    {icon=ascii_art("coin"),label="+1 MOEDA"},
    {icon=ascii_art("buy"),label="COMPRAR 1"},
    {icon=ascii_art("skull"),label="CAVEIRA"},
    {icon=ascii_art("damage"),label="2 DANO"},
  }
  local cw = sx/#actions
  for i,action in ipairs(actions) do
    local x=(i-(#actions+1)/2)*cw
    world_button(obj,{label=action.icon.."\n"..action.label,x=x,y=label_y(obj,sy),z=0,w=cw*0.92,h=sz*0.9,em=math.min(0.22,cw*0.12),
      color={r=0.12,g=0.17,b=0.22,a=0.96},font_color={r=0.97,g=0.94,b=0.86,a=1},tooltip="Arraste a carta selecionada para esta ação"})
  end
end

local function apply_block_properties(obj,key,name,description,color,pos,scale,rotation,opts)
  opts=opts or {}
  set_memo(obj,key)
  pcall(function() obj.setName(name) end)
  pcall(function() obj.setDescription(description or "") end)
  pcall(function() obj.setColorTint(color or {r=1,g=1,b=1}) end)
  pcall(function() obj.setPosition(pos) end)
  pcall(function() obj.setRotation(rotation or {0,0,0}) end)
  pcall(function() obj.setScale(scale) end)
  pcall(function() obj.use_gravity=false end)
  pcall(function() obj.auto_raise=true end)
  pcall(function() obj.locked=opts.locked==true end)
  pcall(function() obj.interactable=opts.interactable~=false end)
  clear_object_buttons(obj)
  LABEL_FLAT = opts.flat == true
  if opts.cell_label then
    add_cell_label(obj,opts.cell_label,opts.font_size,opts.font_color)
  elseif opts.title then
    add_title_button(obj,opts.title)
  elseif opts.action_bar then
    add_action_bar_buttons(obj)
  else
    add_text_label(obj,opts.label or name,opts.font_size,opts.font_color,false)
  end
  LABEL_FLAT = false
  if opts.flat and opts.deck_view then add_flat_click(obj,"TBDB_UI_DeckClick","Clique para inspecionar a ordem completa do deck")
  elseif opts.flat and opts.selectable then add_flat_click(obj,"TBDB_UI_CardClick",opts.click_tooltip or "Clique para selecionar")
  elseif opts.enemy_click then add_enemy_click(obj,opts.enemy_status)
  elseif opts.deck_view then
    pcall(function() obj.createButton({click_function="TBDB_UI_DeckClick",function_owner=Global,label="",position={0,0.055,0},width=1300,height=1750,font_size=1,color={r=0,g=0,b=0,a=0.02},font_color={r=1,g=1,b=1,a=0},tooltip="Clique para inspecionar a ordem completa do deck"}) end)
  elseif opts.selectable then add_click_overlay(obj, opts.click_width or 900, opts.click_height or 1200, opts.click_tooltip or "Clique para selecionar") end
end

-- Sem a folha de faces e o verso, as cartas viram blocos com o nome escrito
-- (modo sem texturas): da para testar posicoes, loja, trilha e regras sem as imagens.
local function cards_textured()
  -- pelo menos uma folha do Atlas800 e o verso; cada carta ainda confere a sua folha
  local sheets = TBDB_G and TBDB_G.card_sheets or {}
  local any = false
  for i=1,CARD_SHEET_COUNT do if is_http_url(sheets[i]) then any = true break end end
  return any and is_http_url(TBDB_G and TBDB_G.card_assets and TBDB_G.card_assets.back or "")
end

TBDB.FLAT_PREFIXES = {"TRACKBOARD|","TRACKCELL|","TRACKTITLE|","FIELDBOARD|","FIELDTITLE|","FIELDCELL|","ACTIONBAR|",
  "PLAYERHEADER|","PILE|","MAPINVZONE|","TERRAININVZONE|","SHARED|CENTRAL_TOWER","SHARED|CENTRAL_MAP","SHARED|CENTRAL_TERRAIN","SHARED|SHOP_BURN"}
TBDB.FLAT_IF_EMPTY = {"MAPSLOT|","TERRAINSLOT|","MAPSHOP|","TERRAINSHOP|","MARKET|"}

local function ensure_block(found, used, key, name, description, color, pos, scale, rotation, opts)
  opts = opts or {}
  if not opts.scaled then
    local S = layout_scale()
    local o3 = {}
    for k,v in pairs(opts) do o3[k]=v end
    o3.scaled = true
    opts = o3
    scale = {vec_num(scale,"x",1,1)*S, vec_num(scale,"y",2,0.05), vec_num(scale,"z",3,1)*S}
  end
  if opts.card_face then
    if card_textured_for(opts.card_name or name) then
      return ensure_card_object(found,used,key,name,description,pos,scale,rotation,opts)
    end
    -- modo sem texturas: bloco com o nome da carta
    used[key] = true
    local stale = found[key]
    if stale then
      local tag = ""
      pcall(function() tag = tostring(stale.tag or "") end)
      if tag == "Card" or tag == "CardCustom" then
        pcall(function() destroyObject(stale) end)
        found[key] = nil
      end
    end
    local o2 = {}
    for k,v in pairs(opts) do o2[k]=v end
    o2.card_face = nil
    o2.fallback_card = true
    o2.label = opts.label or name
    o2.font_size = opts.font_size and math.min(opts.font_size,28) or 22
    o2.font_color = {r=0.97,g=0.97,b=0.9}
    if not o2.selectable and not o2.enemy_click and not o2.deck_view then o2.selectable = false end
    return ensure_block(found,used,key,name,description,{r=0.16,g=0.19,b=0.25},pos,scale,rotation,o2)
  end
  -- zonas planas (molduras, titulos, contadores, espacos vazios): ficam sob o tapete
  if not opts.fallback_card and not opts.flat then
    local flat = false
    for _,pre in ipairs(TBDB.FLAT_PREFIXES) do if string.sub(key,1,#pre) == pre then flat = true break end end
    if not flat then
      for _,pre in ipairs(TBDB.FLAT_IF_EMPTY) do if string.sub(key,1,#pre) == pre then flat = true break end end
    end
    if flat then
      local o4 = {}
      for k,v in pairs(opts) do o4[k]=v end
      o4.flat = true
      opts = o4
      pos = {x=pos.x, y=FLAT_Y, z=pos.z}
      local thick = math.min(vec_num(scale,"y",2,0.04),0.045)
      scale = {vec_num(scale,"x",1,1), thick, vec_num(scale,"z",3,1)}
    end
  end
  used[key] = true
  local obj = found[key]
  if obj then
    local held = false
    pcall(function() held = obj.held_by_color ~= nil and obj.held_by_color ~= "" end)
    if not held then apply_block_properties(obj,key,name,description,color,pos,scale,rotation,opts) end
    return obj
  end
  if pending_spawns[key] then return nil end
  pending_spawns[key] = true
  spawnObject({
    type="BlockRectangle", position=pos, rotation=rotation or {0,0,0}, scale=scale,
    sound=false, snap_to_grid=false, callback_function=function(spawned)
      pending_spawns[key] = nil
      if not spawned then return end
      spawned.addTag(VISUAL_TAG)
      apply_block_properties(spawned,key,name,description,color,pos,scale,rotation,opts)
    end,
  })
  return nil
end

-- =====================================================================
-- TAPETES VISUAIS (v0.5.12)
-- O tapete é só uma camada visual: um Custom_Tile travado, não interativo,
-- ABAIXO de todos os objetos nativos. Posição e tamanho saem das mesmas
-- funções (local_to_world / player_layout) que posicionam as cartas.
-- Sem URL válida, o jogo volta ao bloco liso da v0.5.11 (comportamento antigo).
-- Como no jogo físico (regras.pdf), as peças são SEPARADAS: por assento há três
-- (MÃO/AÇÕES, BASE, TRILHA) com folga entre elas, e a LOJA é uma peça central.
--   TBDB_G.mat_assets = {hand="https://...", base="https://...", track="https://...",
--                        shop="https://...", enabled=true, yaw=0}  (yaw: 0, 90, 180 ou 270)
-- =====================================================================
local MAT_BASE_URL = "https://raw.githubusercontent.com/llltrylll/TTD/teste-1/Assets/"
local MAT_FILES = {
  hand="TBDb_Tapete_Mao_v0.5.12.png", base="TBDb_Tapete_Base_v0.5.12.png",
  track="TBDb_Tapete_Trilha_v0.5.12.png", shop="TBDb_Tapete_Loja_v0.5.12.png",
}
local MAT_TILE_GAP = 0.09 -- folga visível entre as peças de um mesmo assento
local MAT_TAG = "tbdb_mat_tile"
local MAT_THICKNESS = 0.035
local MAT_Y = 0.84 -- centro do bloco liso antigo; face superior em 0.8575

local function mat_url_ok(value)
  return string.match(tostring(value or ""),"^https?://%S+$")~=nil
end

local function mat_config()
  TBDB_G.mat_assets = type(TBDB_G.mat_assets)=="table" and TBDB_G.mat_assets or {}
  return TBDB_G.mat_assets
end

local function mat_url(kind)
  if not TBDB_G then return nil end
  local cfg = mat_config()
  if cfg.enabled == false then return nil end
  local explicit = tostring(cfg[kind] or "")
  if explicit ~= "" then
    if mat_url_ok(explicit) then return explicit end
    return nil
  end
  local auto = TBDB_G.auto_assets and TBDB_G.auto_assets[kind]
  if type(auto) == "string" and auto ~= "" then return auto end
  return MAT_BASE_URL .. MAT_FILES[kind]
end

-- O yaw do tapete sai do vetor "frente" do assento, o mesmo que local_to_world
-- usa para posicionar tudo. Assim imagem e objetos nunca divergem, mesmo que a
-- rotação reportada pelo hand zone use outra convenção.
local function mat_seat_rotation(pid)
  local fw = seat_frame(pid).forward or {}
  local fx, fz = vec_num(fw,"x",1,0), vec_num(fw,"z",3,0)
  if math.abs(fx) + math.abs(fz) < 0.001 then return seat_rotation(pid) end
  local atan2 = math.atan2 or function(y,x) return math.atan(y,x) end
  local deg = math.deg(atan2(fx,fz))
  deg = math.floor(deg/90 + 0.5) * 90  -- assentos são sempre múltiplos de 90 graus
  return {x=0, y=deg % 360, z=0}
end

local function mat_yaw()
  local yaw = tonumber(mat_config().yaw) or 0
  yaw = math.floor(yaw/90 + 0.5) * 90
  return yaw % 360
end

local function mat_is_tile(obj)
  if not obj then return false end
  local has = false
  pcall(function() has = obj.hasTag(MAT_TAG) == true end)
  if has then return true end
  local tag = ""
  pcall(function() tag = tostring(obj.tag or "") end)
  return tag == "Custom_Tile" or tag == "Tile"
end

-- O tamanho base de um Custom_Tile em escala 1 não é documentado. Em vez de
-- supor um valor, mede-se o objeto criado e corrige-se a escala até o tamanho
-- no mundo ser exatamente o pedido. Idempotente: pode rodar a cada refresh.
local function mat_fit(obj, target, tries)
  tries = tries or 0
  if not obj then return end
  local ok, bounds = pcall(function() return obj.getBoundsNormalized() end)
  local swap = false
  if not ok or type(bounds) ~= "table" then
    -- Alternativa: getBounds() é alinhado ao mundo; com yaw de 90/270 graus
    -- largura e profundidade chegam trocadas.
    ok, bounds = pcall(function() return obj.getBounds() end)
    local rot = {}
    pcall(function() rot = obj.getRotation() end)
    swap = math.floor(vec_num(rot,"y",2,0)/90 + 0.5) % 2 == 1
  end
  local size = ok and type(bounds)=="table" and bounds.size or nil
  local sx = vec_num(size,"x",1,0)
  local sy = vec_num(size,"y",2,0)
  local sz = vec_num(size,"z",3,0)
  if swap then sx, sz = sz, sx end
  if sx < 0.001 or sy < 0.0001 or sz < 0.001 then
    if ok and tries >= 6 then return end
    if not ok then return end -- API indisponível: mantém a escala nominal
    pcall(function() Wait.time(function() mat_fit(obj,target,tries+1) end,0.3) end)
    return
  end
  local rx, ry, rz = target.x/sx, target.y/sy, target.z/sz
  if math.abs(rx-1) < 0.01 and math.abs(ry-1) < 0.01 and math.abs(rz-1) < 0.01 then return end
  local function clamp(r) return math.max(0.05, math.min(20, r)) end
  local cur = {x=1,y=1,z=1}
  pcall(function() cur = obj.getScale() end)
  pcall(function()
    obj.setScale({
      x=vec_num(cur,"x",1,1)*clamp(rx),
      y=vec_num(cur,"y",2,1)*clamp(ry),
      z=vec_num(cur,"z",3,1)*clamp(rz),
    })
  end)
end

local function mat_apply(obj, key, name, pos, rotation, target)
  set_memo(obj,key)
  pcall(function() obj.setName(name) end)
  pcall(function() obj.setDescription("Tapete visual. Não interativo: as zonas funcionais são objetos nativos.") end)
  pcall(function() obj.setPosition(pos) end)
  pcall(function() obj.setRotation(rotation) end)
  pcall(function() obj.use_gravity=false end)
  pcall(function() obj.locked=true end)
  pcall(function() obj.interactable=false end)
  clear_object_buttons(obj)
  mat_fit(obj,target)
end

-- size_x / size_z: tamanho final desejado, em unidades do mundo, no sistema do
-- assento (x = à direita do jogador, z = à frente dele).
local function ensure_mat(found, used, key, name, url, pos, size_x, size_z, rotation)
  used[key] = true
  local yaw = mat_yaw()
  local rot = {x=rotation.x or 0, y=((rotation.y or 0)+yaw)%360, z=rotation.z or 0}
  local S = layout_scale()
  local wx, wz = size_x*S, size_z*S
  if yaw % 180 == 90 then wx, wz = size_z, size_x end
  local target = {x=wx, y=MAT_THICKNESS, z=wz}

  local obj = found[key]
  if obj and not mat_is_tile(obj) then
    pcall(function() destroyObject(obj) end)
    found[key] = nil
    obj = nil
  end
  if obj then
    mat_apply(obj,key,name,pos,rot,target)
    return obj
  end
  if pending_spawns[key] then return nil end
  pending_spawns[key] = true

  local data = {
    Name="Custom_Tile",
    Nickname=name,
    Memo=key,
    GMNotes=key,
    Locked=true,
    Transform={
      posX=pos.x, posY=pos.y, posZ=pos.z,
      rotX=rot.x, rotY=rot.y, rotZ=rot.z,
      scaleX=wx, scaleY=MAT_THICKNESS, scaleZ=wz,
    },
    CustomImage={
      ImageURL=url, ImageSecondaryURL=url,
      ImageScalar=1.0, WidthScale=0.0,
      CustomTile={Type=0, Thickness=0.1, Stackable=false, Stretch=true},
    },
  }
  local ok, err = pcall(function()
    spawnObjectData({
      data=data, position=pos, rotation=rot, scale={wx,MAT_THICKNESS,wz},
      callback_function=function(spawned)
        pending_spawns[key] = nil
        if not spawned then return end
        pcall(function() spawned.addTag(VISUAL_TAG) end)
        pcall(function() spawned.addTag(MAT_TAG) end)
        mat_apply(spawned,key,name,pos,rot,target)
      end,
    })
  end)
  if not ok then
    pending_spawns[key] = nil
    printToAll("TBDb: falha ao criar o tapete '"..tostring(name).."': "..tostring(err),{1,0.4,0.25})
  end
  return nil
end

-- Descarta um tapete texturizado quando o jogo volta ao bloco liso.
local function mat_drop_tile(found, key)
  local obj = found[key]
  if obj and mat_is_tile(obj) then
    pcall(function() destroyObject(obj) end)
    found[key] = nil
  end
end

local function marker(found,used,pid,key,label,dx,dz,scale,tint,font_size)
  local memo="ZONE|"..pid.."|"..key
  ensure_block(found,used,memo,key,label,tint or {r=0.20,g=0.24,b=0.29},
    local_to_world(pid,dx,dz,0.98),scale or ZONE_SCALE,seat_rotation(pid),
    {locked=true,interactable=false,label=label,font_size=font_size or 25,font_color={r=0.96,g=0.97,b=0.99}})
end

local function shared_marker(found,used,key,label,x,z,scale,tint,font_size)
  local memo="SHARED|"..key
  ensure_block(found,used,memo,key,label,tint or {r=0.20,g=0.24,b=0.29},
    table_world(x,z,0.98),scale or {4.5,0.035,0.28},{0,0,0},
    {locked=true,interactable=false,label=label,font_size=font_size or 22,font_color={r=0.96,g=0.97,b=0.99}})
end

-- Peças do assento, em coordenadas locais (z à frente). Os cortes ficam no meio
-- das folgas reais entre as faixas: nenhuma peça cobre o bloco de outra faixa.
-- A trilha é uma peça independente, ao lado direito do tabuleiro.
local function mat_tile_spans(L)
  return {
    {id="hand", key="PLAYERMAT_HAND|", name="TAPETE MÃO ", x1=L.mat_x_min, x2=L.mat_x_max, z1=L.hand_tile_z1, z2=L.hand_tile_z2},
    {id="base", key="PLAYERMAT|",      name="TAPETE BASE ", x1=L.mat_x_min, x2=L.mat_x_max, z1=L.base_tile_z1, z2=L.mat_z_max},
    {id="track",key="PLAYERMAT_TRACK|",name="TAPETE TRILHA ",
      x1=L.track_dx-L.track_tile_w/2, x2=L.track_dx+L.track_tile_w/2,
      z1=L.track_dz-L.track_tile_d/2, z2=L.track_dz+L.track_tile_d/2},
  }
end
TBDB.mat_tile_spans = mat_tile_spans

local function marker_set(found,used,pid,P)
  local L=player_layout(pid)
  local mat_key="PLAYERMAT|"..pid
  local mat_w=L.mat_x_max-L.mat_x_min
  local rotation=mat_seat_rotation(pid)
  if mat_url("base") then
    for _,tile in ipairs(mat_tile_spans(L)) do
      local url=mat_url(tile.id)
      local key=tile.key..pid
      if url then
        ensure_mat(found,used,key,tile.name..pid,url,
          local_to_world(pid,(tile.x1+tile.x2)*0.5,(tile.z1+tile.z2)*0.5,MAT_Y),tile.x2-tile.x1,tile.z2-tile.z1,rotation)
      else
        mat_drop_tile(found,key)
      end
    end
  else
    mat_drop_tile(found,mat_key)
    ensure_block(found,used,mat_key,"TABULEIRO DE "..pid,
      "Área individual de "..pid..". Lojas no centro da mesa.",
      {r=0.13,g=0.17,b=0.17},local_to_world(pid,L.board_x,(L.mat_z_min+L.mat_z_max)*0.5,MAT_Y),
      {mat_w,0.035,L.mat_z_max-L.mat_z_min},seat_rotation(pid),
      {locked=true,interactable=false,label="",font_size=10})
  end
  ensure_block(found,used,"PLAYERHEADER|"..pid,"JOGADOR "..pid,
    "JOGADOR "..string.upper(pid).."  |  TABULEIRO INDIVIDUAL",
    {r=0.11,g=0.20,b=0.27},local_to_world(pid,L.board_x,L.header_dz,0.96),
    L.header_scale,seat_rotation(pid),
    {locked=true,interactable=false,label="JOGADOR "..string.upper(pid).."  |  SEU TABULEIRO",font_size=22})
  ensure_block(found,used,"ACTIONBAR|"..pid,"AÇÕES DE CARTA",
    "EVOLUIR | +1 MOEDA | COMPRAR 1 | CAVEIRA | 2 DANO",
    {r=0.10,g=0.17,b=0.23},local_to_world(pid,L.board_x,L.action_dz,0.98),
    L.action_scale,seat_rotation(pid),{locked=true,interactable=false,action_bar=true})
end

local function field_slot_coords(L,slot)
  local index=math.max(1,math.min(30,tonumber(slot) or 1))
  local row=math.floor((index-1)/10)+1
  local col=(index-1)%10+1
  local x=L.field_x_start+(col-1)*L.field_x_step
  local z=L.field_rows[row]
  return x,z
end

local function field_slot_from_coords(lx,lz,L)
  local best,best_d=nil,nil
  for row,z in ipairs(L.field_rows) do
    for col=1,10 do
      local x=L.field_x_start+(col-1)*L.field_x_step
      local dx,dz=math.abs(lx-x),math.abs(lz-z)
      if dx<=0.31 and dz<=0.36 then
        local d=dx*dx+dz*dz
        if not best_d or d<best_d then best=(row-1)*10+col; best_d=d end
      end
    end
  end
  return best
end

local function first_free_field_slot(P)
  local occupied={}
  for _,group in ipairs({P.campo or {},P.used or {}}) do
    for i,item in ipairs(group) do
      local slot=tonumber(item._field_slot)
      if slot and slot>=1 and slot<=30 then occupied[slot]=true
      else
        for candidate=1,30 do if not occupied[candidate] then occupied[candidate]=true; item._field_slot=candidate; break end end
      end
    end
  end
  for slot=1,30 do if not occupied[slot] then return slot end end
  return nil
end

local function set_field_slot(P,group,slot)
  local entry=group and group[#group]
  if not entry then return nil end
  local chosen=slot
  if not chosen then chosen=first_free_field_slot(P) end
  if not chosen then return nil end
  entry._field_slot=chosen
  return true
end

-- Gira a trilha 180° em torno do seu centro (se, no TTS, ela aparecer de ponta-cabeça).
-- Console do TTS:  lua TBDB_TrilhaInverter()
local function track_flipped() return TBDB_G and TBDB_G.track_rotate180==true end

local function add_player_track(found,used,pid,P)
  local L=player_layout(pid)
  local total=math.max(1,math.min(#TRAIL_PDF,tonumber(TBDB_G.trail_len) or TBDB.TRAIL_LEN_PDF))
  local rot=seat_rotation(pid)
  ensure_block(found,used,"TRACKBOARD|"..pid,"TRILHA DOS INIMIGOS DE "..pid,
    tostring(total).." casas no caminho do PDF. Arraste torres com HP para as casas numeradas.",
    {r=0.16,g=0.14,b=0.12},local_to_world(pid,L.track_dx,L.track_dz,1.00),
    L.track_scale,rot,{locked=true,interactable=false,label=""})
  -- uma peça nativa por casa, na mesma posição em que inimigos e torres são colocados
  for n=1,total do
    local cx,cz=track_cell_xz(L,n)
    local arrow=track_arrow(n,total)
    local tint=(n==1) and {r=0.10,g=0.30,b=0.17} or ((n==total) and {r=0.38,g=0.12,b=0.12} or {r=0.24,g=0.19,b=0.14})
    local tip=(n==1) and "ENTRADA dos inimigos" or ((n==total) and "FIM da trilha: um inimigo aqui desclassifica o jogador" or "casa da trilha")
    ensure_block(found,used,"TRACKCELL|"..pid.."|"..n,"CASA "..TBDB.casa_num(n).." DA TRILHA",
      "Casa "..TBDB.casa_num(n).." | "..tip,tint,local_to_world(pid,cx,cz,1.03),
      L.track_cell_scale,rot,{locked=true,interactable=false,cell_label=string.format("%02d\n%s",TBDB.casa_num(n),arrow),font_size=24})
  end
  do -- título na área vazia da grade (linha 3), longe das casas de cantos
    local tx,tz=L.track_dx+(4-(L.track_cols-1)/2)*L.track_x_step,L.track_dz
    if track_flipped() then tx,tz=2*L.track_dx-tx,2*L.track_dz-tz end
    ensure_block(found,used,"TRACKTITLE|"..pid,"TRILHA","TRILHA DE INIMIGOS",
      {r=0.10,g=0.12,b=0.15},local_to_world(pid,tx,tz,1.03),{4.20,0.035,0.62},rot,
      {locked=true,interactable=false,label=ascii_art("track").."\nTRILHA DE INIMIGOS  |  "..total.." CASAS",font_size=17})
  end
  local per_cell={}
  for _,e in ipairs(P.trilha or {}) do
    local house=math.max(1,math.min(total,tonumber(e.pos) or 1))
    per_cell[house]=(per_cell[house] or 0)+1
    local x,z=track_cell_xz(L,house)
    z=z+(per_cell[house]-1)*0.06
    local key="ENEMY|"..pid.."|"..tostring(e.uid)
    local status="HP "..tostring(e.hp or 0).."/"..tostring(e.hp_max or e.hp or 0)
      .." | ARM "..tostring(e.armadura or 0).." | CASA "..tostring(TBDB.casa_num(house))
    local selected=(P.target_uid==e.uid)
    ensure_block(found,used,key,e.nome,"INIMIGO | "..e.nome.."\n"..status,
      {r=1,g=1,b=1},local_to_world(pid,x,z,1.26),L.enemy_scale,seat_rotation(pid),
      {locked=true,interactable=true,card_face=true,card_name=e.nome,enemy_click=true,
       enemy_status=(selected and "> " or "")..status})
  end
  for i,t in ipairs(P.trilha_torres or {}) do
    local uid=(t._card_instance and t._card_instance.uid) or t.source_uid or t.uid or i
    local house=math.max(1,math.min(total,tonumber(t.pos) or i))
    local cx,cz=track_cell_xz(L,house)
    local x,z=cx+0.18,cz-0.16
    local label="DEFESA | "..tostring(t.nome).." | HP "..tostring(t.hp).."/"..tostring(t.hp_max)
    ensure_block(found,used,"TRAILTOWER|"..pid.."|"..tostring(uid),t.nome,label,{r=0.70,g=0.50,b=0.16},
      local_to_world(pid,x,z,1.29),{0.22,0.045,0.28},seat_rotation(pid),
      {locked=true,interactable=false,label=label,font_size=14})
  end
end

local function add_hand(found,used,pid,P)
  local L=player_layout(pid)
  local cards=P.hand or {}
  local count=#cards
  -- A mão não tem limite: 5 é só a compra inicial/de fim de turno. Até 7 cartas ficam
  -- lado a lado; acima disso o leque se comprime para caber sempre na moldura da mão
  -- (passo = 5,8/(n-1)), e cada carta fica um pouco mais alta que a anterior para a
  -- sobreposição ser estável (a última carta fica por cima).
  local step=L.hand_step
  if count>1 then step=math.min(step,5.8/(count-1)) end
  for i,card in ipairs(cards) do
    local key="CARD|"..pid.."|"..tostring(card.uid)
    local x=L.hand_dx+(i-(count+1)/2)*step
    ensure_block(found,used,key,card.nome,"MÃO DE "..pid.." | "..card.nome.." | "..tostring(card.tipo),
      {r=1,g=1,b=1},local_to_world(pid,x,L.hand_dz,1.34+(i-1)*0.012),L.hand_scale,seat_rotation(pid),
      {locked=false,interactable=true,label=card_label(card),font_size=68,card_face=true,selectable=true,
       hand_card=card,hand_owner=pid,hand_uid=card.uid})
  end
end

local function add_field(found,used,pid,P)
  local L=player_layout(pid)
  ensure_block(found,used,"FIELDBOARD|"..pid,"CAMPO DE "..pid,
    "Campo original: 30 espaços em 3 linhas de 10.",{r=0.13,g=0.25,b=0.18},
    local_to_world(pid,L.field_dx,(L.field_rows[1]+L.field_rows[3])*0.5,1.00),
    L.field_board_scale,seat_rotation(pid),
    {locked=true,interactable=false,label=""})
  -- título nativo logo além da borda do campo (longe do jogador)
  ensure_block(found,used,"FIELDTITLE|"..pid,"CAMPO","Local para as cartas utilizadas durante o turno",
    {r=0.10,g=0.14,b=0.12},local_to_world(pid,L.field_dx,L.field_rows[3]+0.375+0.06+0.40,1.03),
    {3.90,0.035,0.80},seat_rotation(pid),
    {locked=true,interactable=false,label=ascii_art("field").."\nCAMPO  |  30 ESPAÇOS  |  3 x 10",font_size=17})
  -- uma peça nativa por espaço, na mesma posição onde a carta daquele espaço é colocada
  for slot=1,30 do
    local cx,cz=field_slot_coords(L,slot)
    ensure_block(found,used,"FIELDCELL|"..pid.."|"..slot,"ESPAÇO "..slot.." DO CAMPO",
      "Espaço "..slot.." de 30 do campo (3 linhas de 10)",{r=0.10,g=0.20,b=0.15},
      local_to_world(pid,cx,cz,1.03),L.field_scale,seat_rotation(pid),
      {locked=true,interactable=false,cell_label=string.format("%02d",slot),font_size=22,font_color={r=0.70,g=0.85,b=0.75,a=1}})
  end
  local entries={}
  for _,t in ipairs(P.campo or {}) do entries[#entries+1]={kind="tower",card=t._card_instance or t,source=t,group=P.campo} end
  for _,card in ipairs(P.used or {}) do entries[#entries+1]={kind="resource",card=card,source=card,group=P.used} end
  local occupied={}
  for _,entry in ipairs(entries) do
    local slot=tonumber(entry.source._field_slot)
    if not slot or slot<1 or slot>30 or occupied[slot] then
      slot=nil
      for candidate=1,30 do if not occupied[candidate] then slot=candidate; break end end
      if slot then entry.source._field_slot=slot end
    end
    if slot then
      occupied[slot]=true
      local source,card=entry.source,entry.card
      local physical_uid=(source._card_instance and source._card_instance.uid) or source.source_uid or card.uid
      local key=physical_uid and ("CARD|"..pid.."|"..tostring(physical_uid)) or ("FIELD|"..pid.."|"..tostring(source.uid or slot))
      local x,z=field_slot_coords(L,slot)
      local desc=entry.kind=="resource" and "RECURSO USADO" or "TORRE EM CAMPO"
      local label=card_label(card)
      if entry.kind=="tower" and source.desativada then label=label.."\nDESATIVADA" end
      if entry.kind=="resource" then label="USADA\n"..label end
      ensure_block(found,used,key,card.nome,desc.." | ESPAÇO "..slot.." | "..card.nome,{r=1,g=1,b=1},
        local_to_world(pid,x,z,1.36),L.field_scale,seat_rotation(pid),
        {locked=true,interactable=false,label=label,font_size=36,card_face=true})
    end
  end
end

local function add_piles(found,used,pid,P)
  local L=player_layout(pid)
  local defs={
    {kind="DECK",name="DECK PRINCIPAL",label=ascii_zone_label("deck","DECK PRINCIPAL",tostring(#(P.deck or {})).." CARTAS","TOPO = PRÓXIMA"),dx=L.deck_dx,color={r=0.12,g=0.24,b=0.36},tooltip="Clique para consultar a ordem de compra"},
    {kind="DISCARD",name="CEMITÉRIO / DESCARTE",label=ascii_zone_label("cemetery","CEMITÉRIO",tostring(#(P.discard or {})).." CARTAS","SOLTE AQUI"),dx=L.discard_dx,color={r=0.25,g=0.28,b=0.31},tooltip="Solte aqui qualquer carta da mão para descartá-la"},
    {kind="INNOVATION",name="DECK DE INOVAÇÃO",label=ascii_zone_label("innovation","INOVAÇÃO","ALMANAQUE","CARTAS DE EFEITO"),dx=L.innovation_dx,color={r=0.22,g=0.25,b=0.31},tooltip="Almanaque de cartas que podem ser recebidas por efeitos"},
    {kind="INVOCATION",name="DECK DE INVOCACAO",label=ascii_zone_label("invocation","INVOCACAO","CARTAS-FONTE","PARA INVOCAR"),dx=L.invocation_dx,color={r=0.29,g=0.22,b=0.32},tooltip="Pilha de referência para cartas invocadas"},
    {kind="EXTRAS",name="EXTRAS",label=ascii_zone_label("extras","EXTRAS","CARTAS SEPARADAS","PARA CLONAR"),dx=L.extras_dx,color={r=0.31,g=0.27,b=0.17},tooltip="Cartas do deck de invocação que são clonadas frequentemente"},
  }
  for _,item in ipairs(defs) do
    local key="PILE|"..pid.."|"..item.kind
    ensure_block(found,used,key,item.name,item.label,item.color,
      local_to_world(pid,item.dx,L.piles_dz,1.00),L.pile_scale,seat_rotation(pid),
      {locked=true,interactable=true,label=item.label,font_size=17,deck_view=(item.kind=="DECK" or item.kind=="DISCARD"),click_tooltip=item.tooltip})
  end
  local next_card=P.deck and P.deck[#P.deck]
  if next_card then
    local key="DECKTOP|"..pid.."|"..tostring(next_card.uid or #P.deck)
    ensure_block(found,used,key,next_card.nome,"PRÓXIMA CARTA DO DECK",{r=1,g=1,b=1},
      local_to_world(pid,L.deck_dx,L.piles_dz,1.24),{0.48,0.06,0.66},seat_rotation(pid),
      {locked=true,interactable=true,card_face=true,card_name=next_card.nome,deck_view=true})
  end
  local top=P.discard and P.discard[#P.discard]
  if top then
    local key="DISCARDTOP|"..pid.."|"..tostring(top.uid or #P.discard)
    ensure_block(found,used,key,top.nome,"ÚLTIMA CARTA NO CEMITÉRIO",{r=1,g=1,b=1},
      local_to_world(pid,L.discard_dx,L.piles_dz,1.24),{0.48,0.06,0.66},seat_rotation(pid),
      {locked=true,interactable=true,card_face=true,card_name=top.nome,deck_view=true})
  end
end

local function add_market_physical(found,used)
  local market=TBDB_G.market or {}
  -- Seis ofertas centrais de torres (PDF p.7). São compartilhadas por todos os assentos.
  for i=1,TBDB.MARKET_SIZE do
    local card=market[i]
    local x=SHOP.tower_x[i]
    local key=card and ("MARKET|"..tostring(card.uid)) or ("MARKET|EMPTY|"..tostring(i))
    if card then
      ensure_block(found,used,key,card.nome,"LOJA CENTRAL DE TORRES | "..card.nome.." | PREÇO "..tostring(card.custo or 0),
        {r=1,g=1,b=1},table_world(x,SHOP.tower_z,CARD_Y),SHOP.tower_scale,{0,0,0},
        {locked=false,interactable=true,label=card_label(card,"shop"),font_size=65,card_face=true,selectable=true})
    else
      local label=ascii_zone_label("field","TORRE","SEM OFERTA",tostring(i))
      ensure_block(found,used,key,"Espaço vazio da loja",label,{r=0.20,g=0.26,b=0.33},
        table_world(x,SHOP.tower_z,CARD_Y),{SHOP.tower_scale[1],0.05,SHOP.tower_scale[3]},{0,0,0},
        {locked=true,interactable=false,label=label,font_size=23})
    end
  end
  shared_marker(found,used,"CENTRAL_TOWER_MARKET","[SHOP]  LOJA CENTRAL DE TORRES  |  6 OFERTAS PARA TODOS",0,SHOP.tower_bar_z,{6.70,0.035,0.18},{r=0.12,g=0.30,b=0.45},22)
end

-- Zona de descarte da loja: pagar o custo e queimar uma oferta (PDF p.7). Entra uma
-- carta nova no lugar. Funciona para torres e mapas; o terreno não tem regra de remoção.
local function add_shop_burn_zone(found,used)
  local label=ascii_zone_label("cemetery","DESCARTE DA LOJA  |  QUEIMAR","SOLTE UMA OFERTA AQUI","PAGA O CUSTO DA CARTA E ELA SAI")
  ensure_block(found,used,"SHARED|SHOP_BURN","DESCARTE DA LOJA",
    "Solte aqui uma torre ou mapa da loja para queimá-la: o jogador paga o custo da carta e uma nova oferta entra.",
    {r=0.30,g=0.14,b=0.14},table_world(0,SHOP.burn_z,0.98),{SHOP.burn_w,0.045,SHOP.burn_d},{0,0,0},
    {locked=true,interactable=false,label=label,font_size=20})
end

local function add_map_zones(found,used,pid,P)
  local L=player_layout(pid)
  local slots=P.map_slots or {}
  for slot=1,2 do
    local x=L.map_slot_dx[slot]
    local z=L.map_slot_dz
    local key="MAPSLOT|"..pid.."|"..tostring(slot)
    if slots[slot] then
      local card=slots[slot]
      ensure_block(found,used,key,card.nome,"MAPA EQUIPADO "..slot.." | "..card.nome.." | "..tostring(card.efeito or ""),
        {r=1,g=1,b=1},local_to_world(pid,x,z,CARD_Y),L.map_scale,seat_rotation(pid),
        {locked=(slot==1),interactable=(slot==2),label=card_label(card,"map"),font_size=25,card_face=true,card_name=card.nome})
    else
      local label=ascii_zone_label("map","MAPA "..slot,"VAZIO","SOLTE AQUI")
      ensure_block(found,used,key,"ESPAÇO DE MAPA "..slot,label,{r=0.24,g=0.20,b=0.31},
        local_to_world(pid,x,z,CARD_Y),L.map_scale,seat_rotation(pid),
        {locked=true,interactable=false,label=label,font_size=20})
    end
  end
  local inventory=P.map_inventory or {}
  local map_inv_label=ascii_zone_label("map","INVENTÁRIO DE MAPAS",tostring(#inventory).." CARTAS","CLIQUE PARA LISTA COMPLETA")
  ensure_block(found,used,"MAPINVZONE|"..pid,"INVENTÁRIO DE MAPAS",map_inv_label,{r=0.19,g=0.22,b=0.33},
    local_to_world(pid,L.map_inventory_dx,L.map_inventory_dz,1.00),L.inv_zone,seat_rotation(pid),
    {locked=true,interactable=false,label=map_inv_label,font_size=16})
  for i,card in ipairs(inventory) do
    local cell=(i-1)%6
    local col=cell%3
    local row=math.floor(cell/3)
    local x=L.map_inventory_dx+(col-1)*L.inv_pitch_x
    local z=L.map_inventory_dz+(row-0.5)*L.inv_pitch_z
    local key="MAPINV|"..pid.."|"..tostring(card.uid)
    ensure_block(found,used,key,card.nome,"INVENTÁRIO DE MAPAS | "..card.nome,
      {r=1,g=1,b=1},local_to_world(pid,x,z,1.18),L.inventory_scale,seat_rotation(pid),
      {locked=false,interactable=true,label=card_label(card,"map"),font_size=15,card_face=true,card_name=card.nome,selectable=true})
  end
end

local function terrain_ascii(card,slot)
  local name=string.upper(tostring(card and card.nome or "TERRENO"))
  return ascii_zone_label("terrain","TERRENO "..tostring(slot or "-"),trim_text(name,14),
    "$"..tostring(card and card.custo or 0).."  +"..tostring(card and card.renda or 0).."/T")
end

local function add_terrain_zones(found,used,pid,P)
  local L=player_layout(pid)
  local card=P.terrain_slot or (P.terrain_slots and P.terrain_slots[1])
  local key="TERRAINSLOT|"..pid
  local label=card and terrain_ascii(card,1) or ascii_zone_label("terrain","TERRENO ATIVO","VAZIO","1 POR JOGADOR")
  ensure_block(found,used,key,card and card.nome or "TERRENO ATIVO","TERRENO DE "..pid.." | arraste para o inventário para retirar",{r=0.40,g=0.29,b=0.16},
    local_to_world(pid,L.terrain_x,L.terrain_slot_dz,CARD_Y),L.terrain_scale,seat_rotation(pid),
    {locked=not card,interactable=true,label=label,font_size=18})
  local inv=P.terrain_inventory or {}
  local inv_label=ascii_zone_label("terrain","INVENTÁRIO DE TERRENOS",tostring(#inv).." CARTAS","CLIQUE PARA LISTA COMPLETA")
  ensure_block(found,used,"TERRAININVZONE|"..pid,"INVENTÁRIO DE TERRENOS",inv_label,{r=0.38,g=0.28,b=0.14},
    local_to_world(pid,L.terrain_inventory_x,L.terrain_inventory_dz,1.00),L.inv_zone,seat_rotation(pid),
    {locked=true,interactable=false,label=inv_label,font_size=15})
  for i,item in ipairs(inv) do
    local cell=(i-1)%6
    local col=cell%3
    local row=math.floor(cell/3)
    local x=L.terrain_inventory_x+(col-1)*L.inv_pitch_x
    local z=L.terrain_inventory_dz+(row-0.5)*L.inv_pitch_z
    local ikey="TERRAININV|"..pid.."|"..tostring(item.uid)
    ensure_block(found,used,ikey,item.nome,"INVENTÁRIO DE TERRENOS | "..item.nome.." | ARRASTE PARA TERRENO ATIVO",
      {r=0.55,g=0.39,b=0.19},local_to_world(pid,x,z,1.18),L.inventory_scale,seat_rotation(pid),
      {locked=false,interactable=true,label=terrain_ascii(item,"INV"),font_size=15,selectable=true})
  end
end

local function add_map_shop_physical(found,used)
  local shop=TBDB_G.map_shop or {}
  for i=1,3 do
    local card=shop[i]
    local x=SHOP.map_x[i]
    local key=card and ("MAPSHOP|"..tostring(card.uid)) or ("MAPSHOP|EMPTY|"..tostring(i))
    if card then
      ensure_block(found,used,key,card.nome,"LOJA CENTRAL DE MAPAS | "..card.nome,
        {r=1,g=1,b=1},table_world(x,SHOP.offer_z,CARD_Y),SHOP.offer_scale,{0,0,0},
        {locked=false,interactable=true,label=card_label(card,"map"),font_size=28,card_face=true,card_name=card.nome,selectable=true})
    else
      local label=ascii_zone_label("map","MAPA "..i,"SEM OFERTA")
      ensure_block(found,used,key,"Espaço de mapa vazio",label,{r=0.26,g=0.22,b=0.32},
        table_world(x,SHOP.offer_z,CARD_Y),{SHOP.offer_scale[1],0.05,SHOP.offer_scale[3]},{0,0,0},{locked=true,interactable=false,label=label,font_size=22})
    end
  end
  shared_marker(found,used,"CENTRAL_MAP_MARKET","[MAP]  MAPAS  |  3 OFERTAS",-1.68,SHOP.offer_bar_z,{3.20,0.03,0.16},{r=0.32,g=0.22,b=0.42},18)
end

local function add_terrain_shop_physical(found,used)
  local offers=TBDB_G.terrain_shop or {}
  -- Exactly three public terrain cards, visible to all four seats in the central market.
  for i=1,3 do
    local card=offers[i]
    local x=SHOP.terrain_x[i]
    local key=card and ("TERRAINSHOP|"..tostring(card.uid)) or ("TERRAINSHOP|EMPTY|"..tostring(i))
    if card then
      local label=terrain_ascii(card,i)
      ensure_block(found,used,key,card.nome,"LOJA CENTRAL DE TERRENOS | "..card.nome.." | PREÇO "..tostring(card.custo),
        {r=0.58,g=0.43,b=0.22},table_world(x,SHOP.offer_z,CARD_Y),SHOP.offer_scale,{0,0,0},
        {locked=false,interactable=true,label=label,font_size=23,selectable=true})
    else
      local label=ascii_zone_label("terrain","TERRENO "..i,"VAZIO","AGUARDANDO OFERTA")
      ensure_block(found,used,key,"Terreno "..i.." vazio",label,{r=0.32,g=0.25,b=0.17},
        table_world(x,SHOP.offer_z,CARD_Y),{SHOP.offer_scale[1],0.05,SHOP.offer_scale[3]},{0,0,0},{locked=true,interactable=false,label=label,font_size=22})
    end
  end
  shared_marker(found,used,"CENTRAL_TERRAIN_MARKET","[PROP]  TERRENOS  |  3 OFERTAS",1.68,SHOP.offer_bar_z,{3.20,0.03,0.16},{r=0.48,g=0.33,b=0.16},18)
end

-- Chao do jogo: um bloco escuro e liso que cobre a area toda (a mesa padrao do TTS e menor que
-- quatro jogadores com pecas legiveis). Cartas soltas entre os tapetes ficam sobre ele, nao caem.
--   lua TBDB_G.ground=false   desliga          lua TBDB_G.ground_size=100   muda o tamanho
local function add_ground(found,used)
  if TBDB_G.ground==false then return end
  local size=tonumber(TBDB_G.ground_size) or 90
  ensure_block(found,used,"SHARED|GROUND","CHAO DO JOGO","Area de jogo (visual).",
    {r=0.055,g=0.07,b=0.09},{x=0,y=0.79,z=0},{size,0.06,size},{0,0,0},
    {locked=true,interactable=false,label="",font_size=10,scaled=true})
end

function TBDB_UI_Refresh()
  if not TBDB_G then return end
  local found=find_visuals()
  local used={}
  add_ground(found,used)
  for _,pid in ipairs(TBDB_G.ordem or {}) do
    local P=TBDB_G.players[pid]
    if P then
      marker_set(found,used,pid,P)
      add_player_track(found,used,pid,P)
      add_piles(found,used,pid,P)
      add_field(found,used,pid,P)
      add_hand(found,used,pid,P)
      add_map_zones(found,used,pid,P)
      add_terrain_zones(found,used,pid,P)
    end
  end
  add_market_physical(found,used)
  add_map_shop_physical(found,used)
  add_terrain_shop_physical(found,used)
  add_shop_burn_zone(found,used)
  local shop_url=mat_url("shop")
  if shop_url then
    ensure_mat(found,used,"SHARED|CENTRAL_MAT","TAPETE DA LOJA",shop_url,
      table_world(0,0,MAT_Y),SHOP.mat_w,SHOP.mat_d,{x=0,y=0,z=0})
  end
  for key,obj in pairs(found) do
    if not used[key] then
      local held=false
      pcall(function() held=obj.held_by_color~=nil and obj.held_by_color~="" end)
      if not held then pcall(function() destroyObject(obj) end) end
    end
  end
end

-- Relatório da mesa real: no console do TTS digite  lua TBDB_SeatReport()
-- Mostra, por assento, onde está a zona de mão, para onde ela aponta e a que
-- distância do centro fica. É o dado que define quanto espaço há para a trilha e a loja.
-- Tamanho das pecas: lua TBDB_Escala(2)  (1 = miudo, 2 = padrao, 3 = bem grande).
-- Escala maior pede assentos mais longe do centro: rode lua TBDB_SeatReport() depois.
-- Tamanho das letras dos rotulos: lua TBDB_Texto(1.5)  (0.4 a 3; 1 = padrao)
function TBDB_Texto(valor)
  local v=tonumber(valor)
  if not v or v<0.4 or v>3 then
    printToAll("TBDb: texto atual = "..tostring(text_scale()).."  (use lua TBDB_Texto(1.5), valores de 0.4 a 3)",{0.7,0.9,1})
    return
  end
  TBDB_G.text_scale=v
  destroy_visuals()
  TBDB_UI_Refresh()
  printToAll("TBDb: tamanho do texto = "..tostring(v),{0.55,1,0.65})
end

function TBDB_Escala(valor)
  local v=tonumber(valor)
  if not v or v<0.5 or v>4 then
    printToAll("TBDb: escala atual = "..tostring(TBDB.layout_scale()).."  (use lua TBDB_Escala(2), valores de 0.5 a 4)",{0.7,0.9,1})
    return
  end
  TBDB_G.layout_scale=v
  destroy_visuals()
  TBDB_UI_Refresh()
  printToAll("TBDb: escala do layout = "..tostring(v)..". Rode lua TBDB_SeatReport() para conferir o espaco.",{0.55,1,0.65})
end

function TBDB_TrilhaInverter()
  TBDB_G.track_rotate180=not (TBDB_G.track_rotate180==true)
  printToAll("TBDb: trilha de inimigos girada 180 graus = "..tostring(TBDB_G.track_rotate180==true).." (rode de novo para voltar).",{0.5,0.9,1})
  if TBDB_UI_Refresh then TBDB_UI_Refresh() end
end

-- Teste dos 4 lados com uma pessoa so: no console  lua TBDB_Teste4()
-- Inicia a partida com White, Brown, Red e Blue ao mesmo tempo (mapas diferentes),
-- mesmo que so voce esteja sentado. Sem imagens de cartas elas aparecem como blocos com o nome.
function TBDB_Teste4()
  local colors={"White","Brown","Red","Blue"}
  local maps={White="Mythical Shore",Brown="Military Base",Red="Grassy islands",Blue="Western"}
  local discounts={White="Scolt lv1",Brown="Scolt lv1",Red="Scolt lv1",Blue="Scolt lv1"}
  local ok,err=TBDB.setup_normal(TBDB_G,colors,maps,TBDB_G.setup_difficulty or "medio",discounts)
  if not ok then printToAll("TBDb: TBDB_Teste4 falhou: "..tostring(err),{1,0.4,0.3}); return end
  destroy_visuals()
  TBDB_UI_Refresh()
  pcall(function() UI.hide("tbdb_setup_panel") end)
  pcall(function() UI.show("tbdb_hud_panel") end)
  pcall(function() UI.show("tbdb_guide_panel") end)
  pcall(function() UI.hide("tbdb_terrain_panel") end)
  printToAll("TBDb: teste com 4 assentos iniciado (White sul, Brown norte, Red oeste, Blue leste).",{0.55,1,0.65})
end

-- Assentos: lua TBDB_Assentos("fixo")  ancoras em cruz (ignora as zonas de mao do TTS)
--           lua TBDB_Assentos("mao")   so usa as zonas de mao       lua TBDB_Assentos("auto") padrao
function TBDB_Assentos(modo)
  if modo~="fixo" and modo~="mao" and modo~="auto" then
    printToAll("TBDb: modo dos assentos = "..tostring(TBDB_G.seat_mode or "auto").."  (use lua TBDB_Assentos(\"fixo\"), \"mao\" ou \"auto\")",{0.7,0.9,1})
    return
  end
  TBDB_G.seat_mode=modo
  destroy_visuals()
  TBDB_UI_Refresh()
  printToAll("TBDb: assentos = "..modo..". Rode lua TBDB_SeatReport() para conferir.",{0.55,1,0.65})
end

function TBDB_SeatReport()
  printToAll("TBDb: relatório dos assentos (x, z em unidades do TTS)",{0.7,0.9,1})
  for _,pid in ipairs({"White","Brown","Red","Blue"}) do
    local ok,err=pcall(function()
      local f=seat_frame(pid)
      local px,pz=vec_num(f.position,"x",1,0),vec_num(f.position,"z",3,0)
      local fx,fz=vec_num(f.forward,"x",1,0),vec_num(f.forward,"z",3,0)
      local rx,rz=vec_num(f.right,"x",1,0),vec_num(f.right,"z",3,0)
      local dist=math.sqrt(px*px+pz*pz)
      -- ponto do assento visto do centro: quanto resta até o centro andando para a frente
      local ahead=-(px*fx+pz*fz)
      local L=player_layout(pid)
      local corner=local_to_world(pid,L.mat_x_max,L.mat_z_max,0)
      local raw=TBDB.seat_frame_raw(pid)
      local usa_mao=(f.position.x==raw.position.x and f.position.z==raw.position.z)
      printToAll("  "..pid..": origem = "..(usa_mao and "zona de mao do TTS" or "ancora fixa em cruz (zona de mao ignorada: fora de lugar)"))
      printToAll(string.format(
        "  %s: mao(%.1f, %.1f) dist_centro=%.1f  frente(%.0f,%.0f) direita(%.0f,%.0f)  ate_o_centro_a_frente=%.1f  canto_do_tapete(%.1f, %.1f)",
        pid,px,pz,dist,fx,fz,rx,rz,ahead,vec_num(corner,"x",1,0),vec_num(corner,"z",3,0)))
      -- Espaço livre: o tabuleiro avança mat_z_max à frente do assento; o centro
      -- pertence à loja (meia-largura em x, meia-profundidade em z).
      local shop_half=(math.abs(fx)>math.abs(fz)) and SHOP.mat_w/2 or SHOP.mat_d/2
      local need=(L.mat_z_max+shop_half+0.30)*layout_scale()
      printToAll(string.format("    espaco: precisa de ate_o_centro >= %.1f; tem %.1f -> %s",need,ahead,
        ahead>=need and "OK" or "APERTADO (tabuleiro invade a loja)"),ahead>=need and {0.5,1,0.6} or {1,0.5,0.3})
    end)
    if not ok then printToAll("  "..pid..": erro "..tostring(err),{1,0.5,0.3}) end
  end
end

-- Diagnóstico dos tapetes: no console do TTS digite  lua TBDB_MatDiagnostic()
-- Mostra, para cada peça, onde ela deveria estar, onde está, o desvio e o tamanho.
function TBDB_MatDiagnostic()
  local by_memo={}
  pcall(function()
    for _,o in ipairs(getObjects()) do
      local m=""
      pcall(function() m=o.getGMNotes() or "" end)
      if m=="" then pcall(function() m=o.memo or "" end) end
      if string.match(m,"^PLAYERMAT") or m=="SHARED|CENTRAL_MAT" then by_memo[m]=o end
    end
  end)
  local function report(key,expected)
    local o=by_memo[key]
    if not o then printToAll("TBDb tapete "..key..": NÃO ENCONTRADO",{1,0.5,0.3}); return end
    local p=o.getPosition()
    local dist=math.sqrt((p.x-expected.x)^2+(p.z-expected.z)^2)
    local size="?"
    pcall(function() local b=o.getBoundsNormalized().size; size=string.format("%.2fx%.2f",b.x,b.z) end)
    local yaw=0
    pcall(function() yaw=o.getRotation().y end)
    local ok=dist<0.02
    printToAll(string.format("TBDb tapete %s: pos(%.2f, %.2f) esperado(%.2f, %.2f) desvio=%.3f tam=%s yaw=%.0f %s",
      key,p.x,p.z,expected.x,expected.z,dist,size,yaw,ok and "OK" or "FORA DO LUGAR"),
      ok and {0.5,1,0.6} or {1,0.5,0.3})
  end
  report("SHARED|CENTRAL_MAT",table_world(0,0,MAT_Y))
  for _,pid in ipairs({"White","Brown","Red","Blue"}) do
    if TBDB_G.players and TBDB_G.players[pid] then
      local L=player_layout(pid)
      for _,tile in ipairs(mat_tile_spans(L)) do
        report(tile.key..pid,local_to_world(pid,(tile.x1+tile.x2)*0.5,(tile.z1+tile.z2)*0.5,MAT_Y))
      end
    end
  end
end

local function status_text(pid)
  local P=TBDB_G.players[pid]
  if not P then return "Aguardando partida." end
  local status=TBDB.full_status(TBDB_G,pid)
  local phase="Fases 1–3 | Recursos, torres e dano"
  if P.moved_this_turn then phase="Fase 6 | Finalização"
  elseif P.income_done then phase="Fase 5 | Movimentação"
  elseif P.damage_done then phase="Fase 4 | Financeiro e loja" end
  local lines={
    ""..pid.." · "..tostring(P.map_name).." · "..string.upper(tostring(TBDB_G.dificuldade or "medio")),
    "Turno "..tostring(P.turn).." | Moedas "..tostring(P.coins).." | Banco "..tostring(P.bank or 0),
    "Mão "..#(P.hand or {}).." | Deck "..#(P.deck or {}).." | Descarte "..#(P.discard or {}),
    "Trilha "..#(P.trilha or {}).." | Campo "..#(P.campo or {}).." | Pilha "..#(P.enemy_pile or {}),
    "Terreno equipado: "..tostring((P.terrain_slot and P.terrain_slot.nome) or "vazio").." | Inventário: "..#(P.terrain_inventory or {}).." | Loja: "..#(TBDB_G.terrain_shop or {}).."/3",
  }
  if P.selected then
    local chosen=nil
    local lists={hand=P.hand,market=TBDB_G.market,map_shop=TBDB_G.map_shop,terrain_shop=TBDB_G.terrain_shop,terrain_inventory=P.terrain_inventory}
    for _,item in ipairs(lists[P.selected.zone] or {}) do if item.uid==P.selected.uid then chosen=item break end end
    lines[#lines+1]="Selecionado: "..(chosen and chosen.nome or P.selected.zone)
  else
    lines[#lines+1]="Selecionado: nenhum (clique em carta/terreno)"
  end
  if P.victory then lines[#lines+1]="VITÓRIA"
  elseif P.eliminado then lines[#lines+1]="ELIMINADO" end
  return table.concat(lines,"\n"),phase
end

local function guide_dynamic_text(pid)
  local P=TBDB_G and TBDB_G.players and TBDB_G.players[pid]
  if not P then return "Aguardando partida." end
  local lines={"[HQ] JOGADOR "..pid.." | TURNO "..tostring(P.turn or 0),
    "[##] MÃO "..#(P.hand or {}).." | CAMPO "..(#(P.campo or {})+#(P.used or {})).."/30",
    "[=] DECK "..#(P.deck or {}).." | [RIP] CEMITÉRIO "..#(P.discard or {}),
    "[MAP] MAPAS "..#(P.map_inventory or {}).." | [PROP] TERRENOS "..#(P.terrain_inventory or {})}
  if P.selected then
    local selected=nil
    local lists={hand=P.hand,market=TBDB_G.market,map_shop=TBDB_G.map_shop,terrain_shop=TBDB_G.terrain_shop,terrain_inventory=P.terrain_inventory,map_inventory=P.map_inventory}
    for _,item in ipairs(lists[P.selected.zone] or {}) do if item.uid==P.selected.uid then selected=item break end end
    lines[#lines+1]="SELECIONADA: "..tostring(selected and selected.nome or P.selected.zone)
    if P.selected.zone=="market" then
      lines[#lines+1]="LOJA: solte no CAMPO para comprar. A carta comprada vai ao CEMITÉRIO. Solte no CEMITÉRIO para remover a oferta."
    elseif P.selected.zone=="map_shop" then
      lines[#lines+1]="MAPA DA LOJA: solte no INVENTÁRIO DE MAPAS para comprar. Depois, leve ao ESPAÇO DE MAPA 2."
    elseif P.selected.zone=="terrain_shop" then
      lines[#lines+1]="TERRENO DA LOJA: solte no INVENTÁRIO DE TERRENOS do seu quadrante."
    elseif P.selected.zone=="terrain_inventory" then
      lines[#lines+1]="TERRENO: solte no TERRENO ATIVO. O anterior volta ao inventário."
    elseif P.selected.zone=="map_inventory" then
      lines[#lines+1]="MAPA: solte no ESPAÇO DE MAPA 2. O MAPA 1 é o mapa inicial."
    elseif selected and selected.tipo=="torre" then
      lines[#lines+1]="TORRE: solte em um dos 30 espaços do CAMPO. Se tiver HP e for torre de trilha, use uma casa numerada da TRILHA."
    elseif selected and selected.tipo=="recurso" then
      lines[#lines+1]="RECURSO: solte em +1 MOEDA, COMPRAR 1, CAVEIRA ou 2 DANO (quando válido)."
    else
      lines[#lines+1]="CARTA: solte no CEMITÉRIO para descartar."
    end
  else
    lines[#lines+1]="ARRASTE: TORRE → CAMPO | TORRE DE TRILHA COM HP → TRILHA | QUALQUER CARTA DA MÃO → CEMITÉRIO."
    lines[#lines+1]="CAMPO = 30 espaços (3×10). TRILHA = 36 casas (PDF). A loja é compartilhada no centro."
  end
  return table.concat(lines,"\n")
end

function TBDB_UI_Sync(pid)
  if not TBDB_G then return end
  TBDB_UI_Refresh()
  local target=pid or (TBDB_G.ordem and TBDB_G.ordem[1])
  if target and TBDB_G.players[target] then
    local status,phase=status_text(target)
    pcall(function() UI.setValue("tbdb_status",status) end)
    pcall(function() UI.setValue("tbdb_phase",phase) end)
    pcall(function() UI.setValue("tbdb_title","TBDb | "..tostring(TBDB_G.players[target].map_name or "MODO PADRÃO")) end)
    local P=TBDB_G.players[target]
    pcall(function() UI.setValue("tbdb_coins","MOEDAS: "..tostring(P.coins or 0)) end)
    pcall(function() UI.setValue("tbdb_economy","Banco "..tostring(P.bank or 0).." | Abates "..tostring(P.abates or 0)) end)
    local selected="nenhum"
    if P.selected then
      local lists={hand=P.hand,market=TBDB_G.market,map_shop=TBDB_G.map_shop,terrain_shop=TBDB_G.terrain_shop,terrain_inventory=P.terrain_inventory}
      for _,item in ipairs(lists[P.selected.zone] or {}) do if item.uid==P.selected.uid then selected=item.nome break end end
    end
    pcall(function() UI.setValue("tbdb_selected","Selecionado: "..selected) end)
    pcall(function() UI.setValue("tbdb_guide_player",pid.." | TABULEIRO INDIVIDUAL") end)
    pcall(function() UI.setValue("tbdb_guide_dynamic",guide_dynamic_text(pid)) end)
    local terrain_lines={"LOJA CENTRAL: "..#(TBDB_G.terrain_shop or {}).."/3","INVENTARIO PESSOAL: "..#(P.terrain_inventory or {}),"TERRENO EQUIPADO: "..(P.terrain_slot and P.terrain_slot.nome or "vazio") }
    pcall(function() UI.setValue("tbdb_terrain_summary",table.concat(terrain_lines,"\n")) end)
  end
end

local function deck_inspector_text(pid)
  local P=TBDB_G and TBDB_G.players and TBDB_G.players[pid]
  if not P then return "Jogador sem partida ativa." end
  local lines={
    "JOGADOR: "..tostring(pid).."  |  TURNO: "..tostring(P.turn or 0),
    "MOEDAS: "..tostring(P.coins or 0).."  |  BANCO: "..tostring(P.bank or 0),
    "==================================================",
    "DECK / ORDEM DE COMPRA (PRÓXIMA CARTA PRIMEIRO)",
  }
  if #(P.deck or {})==0 then lines[#lines+1]="  (deck vazio)" end
  for i=#(P.deck or {}),1,-1 do
    local card=P.deck[i]
    local suffix=(i==#P.deck) and "  << PRÓXIMA" or ""
    lines[#lines+1]=string.format("  %02d. %s%s",#P.deck-i+1,tostring(card.nome or "Carta"),suffix)
  end
  lines[#lines+1]="--------------------------------------------------"
  lines[#lines+1]="MÃO ("..#(P.hand or {})..")"
  for i,card in ipairs(P.hand or {}) do lines[#lines+1]=string.format("  %02d. %s",i,tostring(card.nome or "Carta")) end
  lines[#lines+1]="--------------------------------------------------"
  lines[#lines+1]="CAMPO / RECURSOS USADOS"
  for i,card in ipairs(P.campo or {}) do lines[#lines+1]=string.format("  T%02d. %s%s",i,tostring(card.nome or "Carta"),card.desativada and " [DESATIVADA]" or "") end
  for i,card in ipairs(P.used or {}) do lines[#lines+1]=string.format("  R%02d. %s",i,tostring(card.nome or "Recurso")) end
  lines[#lines+1]="--------------------------------------------------"
  lines[#lines+1]="DESCARTE (TOPO PRIMEIRO)"
  if #(P.discard or {})==0 then lines[#lines+1]="  (vazio)" end
  for i=#(P.discard or {}),1,-1 do
    local card=P.discard[i]
    lines[#lines+1]=string.format("  %02d. %s",#P.discard-i+1,tostring(card.nome or "Carta"))
  end
  lines[#lines+1]="--------------------------------------------------"
  lines[#lines+1]="INIMIGOS / PRÓXIMA WAVE"
  for i,e in ipairs(P.enemy_pile or {}) do
    lines[#lines+1]=string.format("  %02d. %s | HP %s | MOV %s%s",i,tostring(e.nome or "Inimigo"),tostring(e.hp or 0),tostring(e.mov or 0),i==1 and "  << PRÓXIMO" or "")
  end
  if #(P.enemy_pile or {})==0 then lines[#lines+1]="  (pilha vazia)" end
  lines[#lines+1]="TRILHA ATUAL"
  for i,e in ipairs(P.trilha or {}) do
    lines[#lines+1]=string.format("  F%02d. %s | HP %s/%s | ARM %s | CASA %s",i,tostring(e.nome or "Inimigo"),tostring(e.hp or 0),tostring(e.hp_max or e.hp or 0),tostring(e.armadura or 0),tostring(e.pos or 1))
  end
  if #(P.trilha or {})==0 then lines[#lines+1]="  (trilha vazia)" end
  lines[#lines+1]="TORRES NA TRILHA"
  for i,t in ipairs(P.trilha_torres or {}) do
    lines[#lines+1]=string.format("  D%02d. %s | HP %s/%s | CASA %s",i,tostring(t.nome or "Torre"),tostring(t.hp or 0),tostring(t.hp_max or t.hp or 0),tostring(t.pos or "—"))
  end
  lines[#lines+1]="--------------------------------------------------"
  lines[#lines+1]="MAPAS"
  for slot=1,2 do
    local card=P.map_slots and P.map_slots[slot]
    lines[#lines+1]=string.format("  ESPAÇO %d: %s",slot,card and tostring(card.nome) or "vazio")
  end
  for i,card in ipairs(P.map_inventory or {}) do lines[#lines+1]=string.format("  MAPA INV %02d: %s",i,tostring(card.nome or "Mapa")) end
  if #(P.map_inventory or {})==0 then lines[#lines+1]="  Inventário de mapas vazio" end
  lines[#lines+1]="TERRENOS"
  lines[#lines+1]="  ATIVO: "..tostring(P.terrain_slot and P.terrain_slot.nome or "vazio")
  for i,card in ipairs(P.terrain_inventory or {}) do lines[#lines+1]=string.format("  TERRENO INV %02d: %s | RENDA %s",i,tostring(card.nome or "Terreno"),tostring(card.renda or 0)) end
  if #(P.terrain_inventory or {})==0 then lines[#lines+1]="  Inventário de terrenos vazio" end
  return table.concat(lines,"\n")
end

function TBDB_UI_DeckClick(obj,player_color,alt_click)
  local pid=player_color or "White"
  local memo=get_memo(obj)
  local owner,zone=string.match(memo,"^PILE|([^|]+)|(%w+)$")
  if not owner or (zone~="DECK" and zone~="DISCARD") then return end
  -- Everyone may inspect another player's deck. Keep owner, not the viewer, as the source.
  pid=owner
  local content=deck_inspector_text(pid)
  pcall(function() UI.setValue("tbdb_deck_title",pid.." | INVENTÁRIO COMPLETO DO JOGADOR") end)
  pcall(function() UI.setValue("tbdb_deck_content",content) end)
  local lines=1
  for _ in string.gmatch(content,"\n") do lines=lines+1 end
  pcall(function() UI.setAttribute("tbdb_deck_content","preferredHeight",tostring(math.max(900,lines*17))) end)
  pcall(function() UI.show("tbdb_deck_panel") end)
end

function TBDB_UI_DeckClose(player,value,id)
  pcall(function() UI.hide("tbdb_deck_panel") end)
end

local function valid_asset_url(value)
  value=tostring(value or "")
  return string.match(value,"^https?://%S+$")~=nil
end

function TBDB_UI_Init()
  UI.setXml(UI_XML)
  Wait.time(function()
    local assets=TBDB_G.card_assets or {}
    pcall(function() UI.setValue("tbdb_face_url",assets.face or "") end)
    pcall(function() UI.setValue("tbdb_back_url",assets.back or "") end)
    local active=TBDB_G.setup and #(TBDB_G.ordem or {})>0 and next(TBDB_G.players or {})~=nil
    local assets_ready=cards_textured() and valid_asset_url(assets.back)
    if active then
      pcall(function() UI.hide("tbdb_setup_panel") end)
      pcall(function() UI.show("tbdb_hud_panel") end)
      pcall(function() UI.show("tbdb_guide_panel") end)
      pcall(function() UI.hide("tbdb_terrain_panel") end)
      TBDB_UI_Sync(TBDB_G.ordem[1])
    else
      pcall(function() UI.hide("tbdb_hud_panel") end)
      pcall(function() UI.hide("tbdb_guide_panel") end)
      pcall(function() UI.show("tbdb_setup_panel") end)
      if active then
        pcall(function() UI.setValue("tbdb_setup_status","Partida existente carregada. Configure as duas URLs e clique em INICIAR / APLICAR VISUAIS. O estado atual será preservado.") end)
        pcall(function() UI.setValue("tbdb_start","APLICAR VISUAIS À PARTIDA") end)
      end
    end
  end,1)
end

function TBDB_UI_SetupChanged(player,value,id)
  local pid=(player and player.color) or "White"
  if id=="tbdb_map" then
    TBDB_G.setup_current_map=TBDB_G.setup_current_map or {}
    TBDB_G.setup_current_map[pid]=value
  end
  if id=="tbdb_difficulty" then
    local v=string.lower(value or "Médio")
    if v=="médio" then v="medio" end
    if v=="difícil" then v="dificil" end
    TBDB_G.setup_difficulty=v
  end
end

function TBDB_UI_DiscountChanged(player,value,id)
  local pid=(player and player.color) or "White"
  TBDB_G.setup_current_discount=TBDB_G.setup_current_discount or {}
  TBDB_G.setup_current_discount[pid]=value
end

function TBDB_UI_AssetChanged(player,value,id)
  TBDB_G.card_assets=TBDB_G.card_assets or {face="",back=""}
  if id=="tbdb_face_url" then TBDB_G.card_assets.face=tostring(value or "")
  elseif id=="tbdb_back_url" then TBDB_G.card_assets.back=tostring(value or "") end
end

local seated_colors

local function ui_value(id,fallback)
  local ok,value=pcall(function() return UI.getValue(id) end)
  if ok and value~=nil and value~="" then return value end
  return fallback
end

function TBDB_UI_ConfirmMap(player,value,id)
  local pid=(player and player.color) or "White"
  local map=(TBDB_G.setup_current_map and TBDB_G.setup_current_map[pid]) or ui_value("tbdb_map","Mythical Shore")
  local discount=(TBDB_G.setup_current_discount and TBDB_G.setup_current_discount[pid]) or ui_value("tbdb_discount","Scolt lv1")
  TBDB_G.setup_map_by_player=TBDB_G.setup_map_by_player or {}
  TBDB_G.setup_discount_by_player=TBDB_G.setup_discount_by_player or {}
  TBDB_G.setup_confirmed=TBDB_G.setup_confirmed or {}
  TBDB_G.setup_map_by_player[pid]=map
  TBDB_G.setup_discount_by_player[pid]=discount
  TBDB_G.setup_confirmed[pid]=true
  local lines={"Mapas registrados:"}
  for _,color in ipairs(seated_colors()) do
    local chosen=TBDB_G.setup_map_by_player[color]
    lines[#lines+1]=color..": "..(chosen or "aguardando escolha")
  end
  pcall(function() UI.setValue("tbdb_setup_status",table.concat(lines,"\n")) end)
  printToColor("Mapa inicial registrado: "..tostring(map),pid)
end

function TBDB_UI_NoOp(obj,player_color,alt_click) end

local function message_error(msg,pid)
  if pid then printToColor(tostring(msg),pid,{1,0.55,0.30})
  else printToAll(tostring(msg),{1,0.55,0.30}) end
end

local function flush_log()
  for _,line in ipairs(TBDB_G.saida or {}) do printToAll(line,{0.90,0.92,0.94}) end
  TBDB_G.saida={}
end
-- expostas para o menu de clique direito das cartas (definido antes destas funcoes)
TBDB.message_error = message_error
TBDB.flush_log = flush_log

seated_colors=function()
  local colors=getSeatedPlayers()
  if type(colors)~="table" or #colors==0 then return {"White"} end
  return colors
end

local function copy_setup_table(source)
  local result={}
  for key,value in pairs(source or {}) do result[key]=value end
  return result
end

local function use_selected_card_effect(pid,action)
  local P=TBDB_G.players[pid]
  if not P then return nil,"jogador não registrado" end
  if not P.target_uid then return nil,"clique primeiro em um inimigo da trilha para selecionar o alvo" end
  local target_index=nil
  for i,e in ipairs(P.trilha or {}) do
    if e.uid==P.target_uid then target_index=i break end
  end
  if not target_index then return nil,"o alvo selecionado não está mais na trilha" end

  local required={
    afastar={"afastar"}, medo={"medo"}, congelar={"congelar"},
    queimar={"queimar","eletrocutar"}, queimar_plus={"queimar_plus","eletrocutar_plus"},
  }
  local available=nil
  for _,tower in ipairs(P.campo or {}) do
    if not tower.desativada then
      for _,tag in ipairs(required[action] or {}) do
        if tower.tags and tower.tags[tag] then
          tower.manual_used=tower.manual_used or {}
          if not tower.manual_used[action] then available=tower break end
        end
      end
    end
    if available then break end
  end
  if not available then return nil,"nenhuma torre disponível no campo possui esta habilidade (ou ela já foi usada neste turno)" end

  local ok,err
  if action=="afastar" then ok,err=TBDB.afastar(TBDB_G,pid,target_index)
  elseif action=="medo" then ok,err=TBDB.medo(TBDB_G,pid,target_index)
  elseif action=="congelar" then ok,err=TBDB.congelar(TBDB_G,pid,target_index)
  elseif action=="queimar" then ok,err=TBDB.mark_double(TBDB_G,pid,target_index,false)
  elseif action=="queimar_plus" then ok,err=TBDB.mark_double(TBDB_G,pid,target_index,true)
  else return nil,"habilidade desconhecida" end
  if ok then available.manual_used[action]=true end
  return ok,err
end

local function run_ui_action(pid,id,player)
  local P=TBDB_G.players[pid]
  if id=="tbdb_afastar" then return use_selected_card_effect(pid,"afastar")
  elseif id=="tbdb_medo" then return use_selected_card_effect(pid,"medo")
  elseif id=="tbdb_congelar" then return use_selected_card_effect(pid,"congelar")
  elseif id=="tbdb_queimar" then return use_selected_card_effect(pid,"queimar")
  elseif id=="tbdb_queimar_plus" then return use_selected_card_effect(pid,"queimar_plus")
  elseif id=="tbdb_play" then return TBDB.play_selected(TBDB_G,pid)
  elseif id=="tbdb_discard" then return TBDB.discard_selected(TBDB_G,pid)
  elseif id=="tbdb_evolve" then return TBDB.evolve_selected(TBDB_G,pid)
  elseif id=="tbdb_coin" then return TBDB.use_resource(TBDB_G,pid,"coin")
  elseif id=="tbdb_draw" then return TBDB.use_resource(TBDB_G,pid,"draw")
  elseif id=="tbdb_skull" then return TBDB.use_resource(TBDB_G,pid,"skull")
  elseif id=="tbdb_military_damage" then return TBDB.use_resource(TBDB_G,pid,"military_damage")
  elseif id=="tbdb_buy" then return TBDB.buy_selected(TBDB_G,pid)
  elseif id=="tbdb_remove" then return TBDB.remove_selected_market(TBDB_G,pid)
  elseif id=="tbdb_map_buy" then return TBDB.buy_selected_map(TBDB_G,pid)
  elseif id=="tbdb_map_remove" then return TBDB.remove_selected_map_shop(TBDB_G,pid)
  elseif id=="tbdb_map_equip" then
    if not P or not P.selected or P.selected.zone~="map_inventory" then return nil,"clique em um mapa do inventário para selecioná-lo" end
    return TBDB.equip_selected_map(TBDB_G,pid,P.selected.uid)
  elseif id=="tbdb_map_unequip" then return TBDB.unequip_map_slot(TBDB_G,pid,2)
  elseif id=="tbdb_terrain_buy" then return TBDB.buy_selected_terrain(TBDB_G,pid)
  elseif id=="tbdb_terrain_equip" then return TBDB.equip_selected_terrain(TBDB_G,pid)
  elseif id=="tbdb_terrain_unequip1" then return TBDB.unequip_terrain_slot(TBDB_G,pid)
  elseif id=="tbdb_open_terrain" then
    if not player or player.admin~=true then return nil,"somente o administrador pode editar as três ofertas de terreno" end
    pcall(function() UI.hide("tbdb_hud_panel") end)
    pcall(function() UI.hide("tbdb_guide_panel") end)
    pcall(function() UI.show("tbdb_terrain_panel") end)
    return true
  elseif id=="tbdb_open_assets" then
    TBDB_G.card_assets=TBDB_G.card_assets or {face="",back=""}
    pcall(function() UI.setValue("tbdb_face_url",TBDB_G.card_assets.face or "") end)
    pcall(function() UI.setValue("tbdb_back_url",TBDB_G.card_assets.back or "") end)
    pcall(function() UI.hide("tbdb_hud_panel") end)
    pcall(function() UI.hide("tbdb_guide_panel") end)
    pcall(function() UI.hide("tbdb_terrain_panel") end)
    pcall(function() UI.show("tbdb_setup_panel") end)
    pcall(function() UI.setValue("tbdb_setup_status","Partida preservada. Atualize a URL da folha se necessário e clique em APLICAR VISUAIS À PARTIDA.") end)
    pcall(function() UI.setValue("tbdb_start","APLICAR VISUAIS À PARTIDA") end)
    return true
  elseif id=="tbdb_terrain_back" then
    pcall(function() UI.hide("tbdb_terrain_panel") end)
    pcall(function() UI.show("tbdb_hud_panel") end)
    pcall(function() UI.show("tbdb_guide_panel") end)
    return true
  elseif id=="tbdb_start" then
    TBDB_G.card_assets=TBDB_G.card_assets or {face="",back=""}
    -- InputField values are captured in TBDB_UI_AssetChanged (onEndEdit).
    -- Do not depend on UI.getValue for InputField contents.
    TBDB_G.card_assets.face=tostring(TBDB_G.card_assets.face or "")
    TBDB_G.card_assets.back=tostring(TBDB_G.card_assets.back or "")
    if not cards_textured() then
      printToAll("TBDb: faltam folhas do Atlas800 ou o verso -> MODO SEM TEXTURAS (cartas viram blocos com o nome). Envie TBDb_Atlas800_01..12 e TBDb_CardBack para Assets/ ou use TBDB_Atlas(\"url1 ... url12 urlVerso\") no console, depois clique em APLICAR VISUAIS.",{1,0.85,0.3})
    end
    local active_game=TBDB_G.setup and #(TBDB_G.ordem or {})>0 and next(TBDB_G.players or {})~=nil
    if active_game then
      -- Card CustomDeck textures are immutable after spawn. Recreate only the
      -- presentation objects so a changed sheet URL is actually applied;
      -- TBDB_G (coins, turn, decks, hand, enemies, terrain) remains untouched.
      destroy_visuals()
      TBDB_UI_Refresh()
      pcall(function() UI.hide("tbdb_setup_panel") end)
      pcall(function() UI.show("tbdb_hud_panel") end)
      pcall(function() UI.show("tbdb_guide_panel") end)
      return true
    end
    local colors=seated_colors()
    local maps=copy_setup_table(TBDB_G.setup_map_by_player or {})
    local discounts=copy_setup_table(TBDB_G.setup_discount_by_player or {})
    if #colors==1 and not maps[colors[1]] then
      maps[colors[1]]=ui_value("tbdb_map","Mythical Shore")
      discounts[colors[1]]=ui_value("tbdb_discount","Scolt lv1")
    end
    local missing={}
    for _,color in ipairs(colors) do if not maps[color] then missing[#missing+1]=color end end
    if #missing>0 then return nil,"Cada jogador precisa registrar seu mapa inicial. Falta: "..table.concat(missing,",") end
    local diff=TBDB_G.setup_difficulty or "medio"
    local ok,err=TBDB.setup_normal(TBDB_G,colors,maps,diff,discounts)
    if not ok then return nil,err end
    destroy_visuals()
    pcall(function() UI.hide("tbdb_setup_panel") end)
    pcall(function() UI.show("tbdb_hud_panel") end)
    pcall(function() UI.show("tbdb_guide_panel") end)
    pcall(function() UI.hide("tbdb_terrain_panel") end)
    return true
  elseif id=="tbdb_damage" then return TBDB.resolve_damage(TBDB_G,pid)
  elseif id=="tbdb_income" then return TBDB.generate_coins(TBDB_G,pid)
  elseif id=="tbdb_close_finance" then return TBDB.close_finance(TBDB_G,pid)
  elseif id=="tbdb_move" then return TBDB.move_phase(TBDB_G,pid)
  elseif id=="tbdb_end" then return TBDB.end_turn_deck(TBDB_G,pid)
  end
  return nil,"Ação desconhecida: "..tostring(id)
end

function TBDB_UI_TerrainFieldChanged(player,value,id)
  TBDB_G.terrain_form=TBDB_G.terrain_form or {}
  TBDB_G.terrain_form[id]=tostring(value or "")
end

function TBDB_UI_AddTerrain(player,value,id)
  local pid=player and player.color or "White"
  if not player or player.admin~=true then
    message_error("Somente o administrador da mesa pode cadastrar ofertas de terreno.",pid)
    return
  end
  -- InputField values must be captured by their onEndEdit callbacks; UI.getValue
  -- does not retrieve their typed contents at button-click time.
  local form=TBDB_G.terrain_form or {}
  local name=form.tbdb_terrain_name or ""
  local cost=form.tbdb_terrain_cost or "10"
  local income=form.tbdb_terrain_income or "0"
  local effect=form.tbdb_terrain_effect or "Propriedade sem efeito adicional."
  local ok,err=TBDB.add_terrain_offer(TBDB_G,name,cost,income,effect)
  if not ok then message_error(err,pid) end
  flush_log()
  TBDB_UI_Sync(pid)
end

function TBDB_UI_Button(player,value,id)
  local pid=player and player.color or "White"
  local ok,result,err=pcall(function() return run_ui_action(pid,id,player) end)
  if not ok then message_error("Erro TBDb: "..tostring(result),pid)
  elseif result==nil and err then message_error(err,pid) end
  if TBDB_G and TBDB_G.saida then flush_log() end
  TBDB_UI_Sync(pid)
end

function TBDB_UI_CardClick(obj,player_color,alt_click)
  local pid=player_color or "White"
  local memo=get_memo(obj)
  local discard_owner=string.match(memo,"^DISCARDTOP|([^|]+)|")
  local deck_owner=string.match(memo,"^DECKTOP|([^|]+)|")
  if discard_owner or deck_owner then
    local owner=discard_owner or deck_owner
    local content=deck_inspector_text(owner)
    local zone=discard_owner and "CEMITÉRIO / DESCARTE" or "DECK PRINCIPAL"
    pcall(function() UI.setValue("tbdb_deck_title",owner.." | "..zone.." / INVENTÁRIO") end)
    pcall(function() UI.setValue("tbdb_deck_content",content) end)
    local lines=1; for _ in string.gmatch(content,"\n") do lines=lines+1 end
    pcall(function() UI.setAttribute("tbdb_deck_content","preferredHeight",tostring(math.max(900,lines*17))) end)
    pcall(function() UI.show("tbdb_deck_panel") end)
    return
  end
  local kind,owner,uid=string.match(memo,"^(%w+)|([^|]+)|(%d+)$")
  if not kind then
    kind,uid=string.match(memo,"^(%w+)|(%d+)$")
  end
  if not kind or not TBDB_G.players[pid] then return end
  if owner and owner~=pid then return end
  uid=tonumber(uid)
  local ok,err
  if kind=="ENEMY" or kind=="PILEENEMY" then
    ok,err=TBDB.select_enemy_target(TBDB_G,pid,uid)
  elseif kind=="CARD" then
    ok,err=TBDB.select_hand_card(TBDB_G,pid,uid)
  elseif kind=="MARKET" then
    ok,err=TBDB.select_market_card(TBDB_G,pid,uid)
  elseif kind=="MAPSHOP" then
    ok,err=TBDB.select_map_shop_card(TBDB_G,pid,uid)
  elseif kind=="MAPINV" then
    local P=TBDB_G.players[pid]
    local card=nil
    for _,entry in ipairs(P.map_inventory or {}) do
      if entry.uid==uid then card=entry break end
    end
    if card then P.selected={zone="map_inventory",uid=uid}; ok=true
    else ok=nil; err="mapa não está no inventário" end
  elseif kind=="TERRAINSHOP" then
    ok,err=TBDB.select_terrain_shop_card(TBDB_G,pid,uid)
  elseif kind=="TERRAININV" then
    ok,err=TBDB.select_terrain_inventory(TBDB_G,pid,uid)
  end
  if not ok and err and err~="" then message_error(err,pid) end
  -- Refresh target tint + the selected-item HUD immediately on selection.
  TBDB_UI_Sync(pid)
end

local function selected_hand(P,uid)
  for _,card in ipairs(P.hand or {}) do
    if card.uid==uid then return card end
  end
  return nil
end

local function action_for_drop(pid,memo,obj)
  local kind,owner,uid=string.match(memo,"^(%w+)|([^|]+)|(%d+)$")
  if not kind then
    uid=string.match(memo,"^MARKET|(%d+)$")
    if uid then kind="MARKET" end
  end
  if not kind then return nil,"objeto não gerenciado" end
  local P=TBDB_G.players[pid]
  if not P then return nil,"jogador não iniciou a partida" end
  if owner and owner~=pid then return nil,"esta carta pertence a "..owner end
  local pos=obj.getPosition()
  local lx,lz=world_to_seat(pid,pos)
  local L=player_layout(pid)
  local function action_slot(name)
    return in_rect(lx,lz,L.action_slots[name],L.action_dz,0.56,0.34)
  end
  local discard=in_rect(lx,lz,L.discard_dx,L.piles_dz,0.72,0.70)
  local field_slot=field_slot_from_coords(lx,lz,L)
  local function set_last_field_slot(group,slot)
    return set_field_slot(P,group,slot)
  end
  if kind=="CARD" then
    local card=selected_hand(P,tonumber(uid))
    if not card then return nil,"carta não está mais na mão" end
    TBDB.select_hand_card(TBDB_G,pid,tonumber(uid))
    if discard then return TBDB.discard_selected(TBDB_G,pid)
    elseif action_slot("evolve") then return TBDB.evolve_selected(TBDB_G,pid)
    elseif action_slot("coin") then
      if #P.campo+#P.used>=30 then return nil,"Campo cheio: os 30 espaços estão ocupados." end
      local ok,err=TBDB.use_resource(TBDB_G,pid,"coin")
      if ok then set_last_field_slot(P,P.used) end
      return ok,err
    elseif action_slot("draw") then
      if #P.campo+#P.used>=30 then return nil,"Campo cheio: os 30 espaços estão ocupados." end
      local ok,err=TBDB.use_resource(TBDB_G,pid,"draw")
      if ok then set_last_field_slot(P,P.used) end
      return ok,err
    elseif action_slot("skull") then
      if #P.campo+#P.used>=30 then return nil,"Campo cheio: os 30 espaços estão ocupados." end
      local ok,err=TBDB.use_resource(TBDB_G,pid,"skull")
      if ok then set_last_field_slot(P,P.used) end
      return ok,err
    elseif action_slot("military_damage") then
      if #P.campo+#P.used>=30 then return nil,"Campo cheio: os 30 espaços estão ocupados." end
      local ok,err=TBDB.use_resource(TBDB_G,pid,"military_damage")
      if ok then set_last_field_slot(P,P.used) end
      return ok,err
    elseif field_slot then
      if #P.campo+#P.used>=30 then return nil,"Campo cheio: os 30 espaços estão ocupados." end
      local ok,err=TBDB.play_selected(TBDB_G,pid)
      if ok then set_field_slot(P,P.campo,field_slot) end
      return ok,err
    else
      local index,best=nil,nil
      for n=1,math.min(#TRAIL_PDF,tonumber(TBDB_G.trail_len) or TBDB.TRAIL_LEN_PDF) do
        local cx,cz=track_cell_xz(L,n)
        local ddx,ddz=math.abs(lx-cx),math.abs(lz-cz)
        if ddx<=L.track_x_step/2 and ddz<=L.track_z_step/2 then
          local d=ddx*ddx+ddz*ddz
          if not best or d<best then index=n; best=d end
        end
      end
      if index then return TBDB.play_selected_trail(TBDB_G,pid,index) end
    end
    P.selected=nil
    return nil,"Use os espaços 01–30 do CAMPO, a TRILHA, o CEMITÉRIO ou a barra de ações."
  elseif kind=="MARKET" then
    TBDB.select_market_card(TBDB_G,pid,tonumber(uid))
    if field_slot then return TBDB.buy_selected(TBDB_G,pid)
    elseif discard then return TBDB.remove_selected_market(TBDB_G,pid) end
    P.selected=nil
    return nil,"Loja: solte a oferta no CAMPO para comprar (ela vai ao cemitério) ou no DESCARTE DA LOJA (centro da mesa) para queimá-la pagando o custo."
  end
  return nil,"Esta carta deve ser solta na zona indicada do seu tabuleiro."
end

function onObjectDrop(player_color,obj)
  if not obj or not TBDB_G or not TBDB_G.players then return end
  local memo=get_memo(obj)
  if memo=="" then return end
  local kind=string.match(memo,"^(%w+)|")
  local allowed={CARD=true,HAND=true,MARKET=true,MAPSHOP=true,MAPINV=true,MAPSLOT=true,TERRAINSHOP=true,TERRAININV=true,TERRAINSLOT=true}
  if not allowed[kind] then return end
  local pid=player_color or "White"
  local P=TBDB_G.players[pid]
  if not P then return end
  local pos=obj.getPosition()
  local lx,lz=world_to_seat(pid,pos)
  local L=player_layout(pid)
  local ok,err
  local in_burn=in_rect(pos.x/layout_scale(),pos.z/layout_scale(),0,SHOP.burn_z,SHOP.burn_w/2+0.15,SHOP.burn_d/2+0.20)
  if kind=="MARKET" and in_burn then
    local uid=tonumber(string.match(memo,"^MARKET|(%d+)$"))
    if uid then
      TBDB.select_market_card(TBDB_G,pid,uid)
      ok,err=TBDB.remove_selected_market(TBDB_G,pid)
    end
  elseif kind=="MAPSHOP" then
    local uid=tonumber(string.match(memo,"^MAPSHOP|(%d+)$"))
    if uid then
      TBDB.select_map_shop_card(TBDB_G,pid,uid)
      if in_burn then ok,err=TBDB.remove_selected_map_shop(TBDB_G,pid)
      elseif in_rect(lx,lz,L.map_inventory_dx,L.map_inventory_dz,0.55,0.55) then ok,err=TBDB.buy_selected_map(TBDB_G,pid)
      else ok=nil; err="Arraste o mapa da loja para o seu INVENTÁRIO DE MAPAS (comprar) ou para o DESCARTE DA LOJA (queimar pagando o custo)." end
    end
  elseif kind=="MAPINV" then
    local owner,uid=string.match(memo,"^MAPINV|([^|]+)|(%d+)$")
    if owner~=pid then ok=nil; err="Este mapa pertence a "..tostring(owner)
    else
      local target=nil
      for i=1,2 do
        if in_rect(lx,lz,L.map_slot_dx[i],L.map_slot_dz,0.48,0.62) then target=i break end
      end
      if target then
        local uidn=tonumber(uid)
        if target==2 and P.map_slots and P.map_slots[2] then ok=nil; err="O espaço 2 já está ocupado; arraste o mapa de volta ao inventário."
        else ok,err=TBDB.equip_selected_map(TBDB_G,pid,uidn) end
      else ok=nil; err="Solte o mapa em um dos dois espaços de mapa do seu tabuleiro." end
    end
  elseif kind=="MAPSLOT" then
    local owner,slot=string.match(memo,"^MAPSLOT|([^|]+)|(%d+)$")
    if owner~=pid then ok=nil; err="Este mapa pertence a "..tostring(owner)
    elseif tonumber(slot)==2 and in_rect(lx,lz,L.map_inventory_dx,L.map_inventory_dz,0.55,0.55) then ok,err=TBDB.unequip_map_slot(TBDB_G,pid,2)
    else ok=nil; err="Arraste apenas o mapa do espaço 2 ao inventário. O mapa inicial permanece equipado." end
  elseif kind=="TERRAINSHOP" then
    local uid=tonumber(string.match(memo,"^TERRAINSHOP|(%d+)$"))
    if uid then
      TBDB.select_terrain_shop_card(TBDB_G,pid,uid)
      if in_rect(lx,lz,L.terrain_inventory_x,L.terrain_inventory_dz,0.55,0.55) then ok,err=TBDB.buy_selected_terrain(TBDB_G,pid)
      else ok=nil; err="Arraste um dos três terrenos centrais para seu INVENTÁRIO DE TERRENOS para comprar." end
    end
  elseif kind=="TERRAININV" then
    local owner,uid=string.match(memo,"^TERRAININV|([^|]+)|(%d+)$")
    if owner~=pid then ok=nil; err="Este terreno pertence a "..tostring(owner)
    elseif in_rect(lx,lz,L.terrain_x,L.terrain_slot_dz,0.48,0.62) then
      TBDB.select_terrain_inventory(TBDB_G,pid,tonumber(uid))
      ok,err=TBDB.equip_selected_terrain(TBDB_G,pid)
    else ok=nil; err="Solte o terreno no espaço TERRENO ATIVO para equipar." end
  elseif kind=="TERRAINSLOT" then
    local owner=string.match(memo,"^TERRAINSLOT|([^|]+)$")
    if owner~=pid then ok=nil; err="Este terreno pertence a "..tostring(owner)
    elseif in_rect(lx,lz,L.terrain_inventory_x,L.terrain_inventory_dz,0.55,0.55) then ok,err=TBDB.unequip_terrain_slot(TBDB_G,pid)
    else ok=nil; err="Arraste o terreno ativo para seu inventário para retirar." end
  else
    local ok2,result,err2=pcall(function() return action_for_drop(pid,memo,obj) end)
    if not ok2 then ok=nil; err=tostring(result) else ok,err=result,err2 end
  end
  if ok==nil and err then message_error(err,pid) end
  flush_log()
  TBDB_UI_Sync(pid)
end

function onObjectPickUp(player_color,obj)
  if not obj or not TBDB_G then return end
  local memo=get_memo(obj)
  if string.sub(memo,1,5)=="CARD|" or string.sub(memo,1,5)=="HAND|"
    or string.sub(memo,1,7)=="MARKET|" or string.sub(memo,1,8)=="MAPSHOP|"
    or string.sub(memo,1,7)=="MAPINV|" or string.sub(memo,1,8)=="MAPSLOT|"
    or string.sub(memo,1,12)=="TERRAINSHOP|" or string.sub(memo,1,11)=="TERRAININV|"
    or string.sub(memo,1,12)=="TERRAINSLOT|" then
    return
  end
end


-- =====================================================================
-- CICLO DE VIDA DO TABLETOP SIMULATOR
-- v0.5.2 estava sem onLoad/onSave: o XML nunca era carregado e TBDB_G
-- permanecia nil. Esta seção inicializa estado, HUD e persistência.
-- =====================================================================

TBDB_G = TBDB.new_game()
TBDB_G.card_assets = TBDB_G.card_assets or {face="",back=""}

local function tbdb_prepare_state(state)
  if type(state) ~= "table" or type(state.players) ~= "table" or type(state.ordem) ~= "table" then
    state = TBDB.new_game()
  end
  state.versao = TBDB.VERSAO
  state.trail_len = tonumber(state.trail_len) or TBDB.TRAIL_LEN_PDF
  state.layout_scale = tonumber(state.layout_scale) or TBDB.ESCALA_PADRAO
  state.players = state.players or {}
  state.ordem = state.ordem or {}
  state.mods = state.mods or {}
  state.saida = state.saida or {}
  state.uid = tonumber(state.uid) or 0
  state.market = state.market or {}
  state.map_shop = state.map_shop or {}
  state.terrain_shop = state.terrain_shop or {}
  state.terrain_form = state.terrain_form or {}
  for _,P in pairs(state.players) do
    P.map_inventory = P.map_inventory or {}
    P.terrain_inventory = P.terrain_inventory or {}
    P.terrain_slots = P.terrain_slots or {}
    if not P.terrain_slot then
      for i=1,3 do
        local legacy=P.terrain_slots[i]
        if legacy then
          if not P.terrain_slot then P.terrain_slot=legacy
          else P.terrain_inventory[#P.terrain_inventory+1]=legacy end
        end
      end
    end
    P.terrain_slots=P.terrain_slot and {[1]=P.terrain_slot} or {}
  end
  state.setup = state.setup == true
  state.modo = state.modo or "padrao"
  state.dificuldade = state.dificuldade or "medio"
  state.setup_map_by_player = state.setup_map_by_player or {}
  state.setup_discount_by_player = state.setup_discount_by_player or {}
  state.setup_current_map = state.setup_current_map or {}
  state.setup_current_discount = state.setup_current_discount or {}
  state.setup_confirmed = state.setup_confirmed or {}
  state.card_assets = state.card_assets or {face="", back=""}
  state.card_assets.face = tostring(state.card_assets.face or "")
  state.card_assets.back = tostring(state.card_assets.back or "")
  state.card_sheets = type(state.card_sheets) == "table" and state.card_sheets or {}
  state.mat_assets = type(state.mat_assets) == "table" and state.mat_assets or {}
  state.auto_assets = type(state.auto_assets) == "table" and state.auto_assets or {}
  return state
end

-- ======================================================================
-- ASSETS AUTOMÁTICOS (v0.5.12)
-- Ao carregar, o script lista a pasta Assets/ do repositório (API pública do GitHub) e
-- aplica sozinho: tapetes (Mao, Base, Trilha, Loja), folha de faces e verso das cartas.
-- Nenhuma URL precisa ser colada. Para trocar uma imagem, basta enviar o arquivo novo para
-- a pasta Assets/ da branch: a URL leva ?v=<sha do arquivo>, então o TTS baixa a versão nova.
-- Nomes reconhecidos (qualquer versão no nome): CardFaces, CardBack, Tapete_Mao, Tapete_Base,
-- Tapete_Trilha, Tapete_Loja. Se o GitHub não responder, valem os endereços padrão dos
-- tapetes e os campos manuais de URL das cartas.
-- ======================================================================
local ASSET_REPO = {owner="llltrylll", repo="TTD", branch="teste-1", dir="Assets"}
local ASSET_ROLES = {
  {role="face",  pattern="cardfaces"},
  {role="back",  pattern="cardback"},
  {role="hand",  pattern="tapete_mao"},
  {role="base",  pattern="tapete_base"},
  {role="track", pattern="tapete_trilha"},
  {role="shop",  pattern="tapete_loja"},
}

-- listing: lista de {name,type,download_url,sha} como devolve a API do GitHub.
function TBDB.auto_assets_from_listing(listing)
  local best, found = {}, {}
  found.sheets = {}
  for _,item in ipairs(type(listing)=="table" and listing or {}) do
    local name = string.lower(tostring(item.name or ""))
    local url = tostring(item.download_url or "")
    if item.type=="file" and url~="" and (string.match(name,"%.png$") or string.match(name,"%.jpe?g$")) then
      local n = tonumber(string.match(name,"^tbdb_atlas800_(%d+)_"))
      if n then
        local v=string.sub(tostring(item.sha or ""),1,8)
        found.sheets[n] = (v~="") and (url.."?v="..v) or url
      end
      for _,r in ipairs(ASSET_ROLES) do
        if string.find(name,r.pattern,1,true) and (not best[r.role] or name>best[r.role]) then
          best[r.role]=name
          local v=tostring(item.sha or ""); v=string.sub(v,1,8)
          found[r.role]=(v~="") and (url.."?v="..v) or url
        end
      end
    end
  end
  return found
end

-- Aplica o resultado. Devolve true se algo mudou e as peças visuais precisam ser refeitas.
function TBDB.auto_assets_apply(found)
  TBDB_G.auto_assets = type(TBDB_G.auto_assets)=="table" and TBDB_G.auto_assets or {}
  TBDB_G.card_assets = TBDB_G.card_assets or {face="",back=""}
  local changed=false
  for _,role in ipairs({"hand","base","track","shop"}) do
    if found[role] and TBDB_G.auto_assets[role]~=found[role] then TBDB_G.auto_assets[role]=found[role]; changed=true end
  end
  -- Folhas do Atlas800: so troca a que esta vazia ou que foi preenchida automaticamente antes.
  local sheets = found.sheets or {}
  TBDB_G.card_sheets = type(TBDB_G.card_sheets)=="table" and TBDB_G.card_sheets or {}
  TBDB_G.auto_assets.sheets = type(TBDB_G.auto_assets.sheets)=="table" and TBDB_G.auto_assets.sheets or {}
  for i=1,CARD_SHEET_COUNT do
    local current = tostring(TBDB_G.card_sheets[i] or "")
    local previous = tostring(TBDB_G.auto_assets.sheets[i] or "")
    if sheets[i] then
      if (current=="" or current==previous) and current~=sheets[i] then TBDB_G.card_sheets[i]=sheets[i]; changed=true end
      TBDB_G.auto_assets.sheets[i]=sheets[i]
    end
  end
  for _,role in ipairs({"back"}) do
    local current=tostring(TBDB_G.card_assets[role] or "")
    local previous=tostring(TBDB_G.auto_assets[role] or "")
    -- só substitui o que está vazio ou o que foi preenchido por este mesmo mecanismo
    if found[role] and (current=="" or current==previous) and current~=found[role] then
      TBDB_G.card_assets[role]=found[role]; changed=true
    end
    if found[role] then TBDB_G.auto_assets[role]=found[role] end
  end
  return changed
end

-- Atlas800 sem GitHub: lua TBDB_Atlas("url1 url2 ... url12 urlVerso")  (12 folhas, na ordem 01..12, e o verso)
function TBDB_Atlas(texto)
  local urls = {}
  for u in string.gmatch(tostring(texto or ""), "%S+") do urls[#urls+1] = (string.gsub(u, ",$", "")) end
  if #urls < CARD_SHEET_COUNT then
    printToAll("TBDb: informe as 12 URLs das folhas (na ordem 01..12) e, opcionalmente, a do verso no fim.",{1,0.75,0.3})
    return
  end
  TBDB_G.card_sheets = {}
  for i=1,CARD_SHEET_COUNT do TBDB_G.card_sheets[i] = urls[i] end
  if urls[CARD_SHEET_COUNT+1] then TBDB_G.card_assets.back = urls[CARD_SHEET_COUNT+1] end
  destroy_visuals()
  TBDB_UI_Refresh()
  printToAll("TBDb: Atlas800 configurado ("..CARD_SHEET_COUNT.." folhas"..(urls[CARD_SHEET_COUNT+1] and " + verso" or "")..").",{0.55,1,0.65})
end

function TBDB_AutoAssets()
  if not (WebRequest and WebRequest.get) then return end
  local url=string.format("https://api.github.com/repos/%s/%s/contents/%s?ref=%s",
    ASSET_REPO.owner,ASSET_REPO.repo,ASSET_REPO.dir,ASSET_REPO.branch)
  WebRequest.get(url,function(req)
    local ok,listing=false,nil
    if req and not req.is_error and type(req.text)=="string" then ok,listing=pcall(function() return JSON.decode(req.text) end) end
    if not ok or type(listing)~="table" then
      printToAll("TBDb: não consegui listar os assets no GitHub; usando os endereços padrão (cartas: cole as URLs na tela inicial).",{1,0.75,0.3})
      return
    end
    local found=TBDB.auto_assets_from_listing(listing)
    local n=0; for _ in pairs(found) do n=n+1 end
    local changed=TBDB.auto_assets_apply(found)
    local assets=TBDB_G.card_assets or {}
    pcall(function() UI.setValue("tbdb_face_url",assets.face or "") end)
    pcall(function() UI.setValue("tbdb_back_url",assets.back or "") end)
    local missing={}
    local nsheets=0; for i=1,CARD_SHEET_COUNT do if found.sheets and found.sheets[i] then nsheets=nsheets+1 end end
    if nsheets<CARD_SHEET_COUNT then missing[#missing+1]="TBDb_Atlas800_01..12 ("..nsheets.."/12 encontradas)" end
    if not found.back then missing[#missing+1]="TBDb_CardBack.png" end
    if #missing>0 then
      printToAll("TBDb: assets automáticos: "..n.." arquivo(s). Faltam em Assets/: "..table.concat(missing,", ").." (ou cole as URLs na tela inicial).",{1,0.75,0.3})
    else
      printToAll("TBDb: assets automáticos aplicados ("..n.." arquivos do GitHub). Nenhuma URL manual necessária.",{0.55,1,0.65})
      pcall(function() UI.setValue("tbdb_setup_status","Assets carregados automaticamente. Escolha o mapa e inicie.") end)
    end
    local active_game=TBDB_G.setup and #(TBDB_G.ordem or {})>0 and next(TBDB_G.players or {})~=nil
    if changed and active_game then
      destroy_visuals()
      TBDB_UI_Refresh()
    end
  end)
end

function onLoad(saved_data)
  local restored = nil
  if type(saved_data) == "string" and saved_data ~= "" then
    local ok, decoded = pcall(function() return JSON.decode(saved_data) end)
    if ok and type(decoded) == "table" then
      restored = decoded
    else
      printToAll("TBDb: salvamento inválido; iniciando uma configuração nova.", {1, 0.65, 0.25})
    end
  end

  TBDB_G = tbdb_prepare_state(restored or TBDB.new_game())

  local ok, err = pcall(function() TBDB_UI_Init() end)
  if not ok then
    printToAll("TBDb: falha ao carregar o HUD: " .. tostring(err), {1, 0.35, 0.25})
  else
    printToAll("TBDb v" .. TBDB.VERSAO .. " carregado. Painel de configuração inicializado.", {0.55, 1, 0.65})
  end
  pcall(TBDB_AutoAssets)
end

function onSave()
  local ok, encoded = pcall(function() return JSON.encode(TBDB_G or TBDB.new_game()) end)
  if ok and type(encoded) == "string" then return encoded end
  printToAll("TBDb: não foi possível salvar o estado: " .. tostring(encoded), {1, 0.35, 0.25})
  return ""
end

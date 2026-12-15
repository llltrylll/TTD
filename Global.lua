-- =====================================================================
-- TBDb - motor de regras e modo normal (v0.5.8 interface/terrenos)
-- Lógica pura: não usa nada do Tabletop Simulator, por isso dá para testar fora dele.
-- Escrito para Lua 5.2 (é o que o Tabletop Simulator usa): sem //, goto, operadores de bit.
-- =====================================================================
TBDB = {}

do
local M = TBDB
M.VERSAO = "0.5.8"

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
      say(G, "  Lava invoca Petrified na casa " .. tostring(spawned.pos))
    end
  end,
  slime = function(G, P, e, owner, was_in_pile)
    local pos = was_in_pile and 1 or (e.pos or 1)
    for i = 1, 4 do
      local spawned = make_spawned_enemy(G, "Goo", pos, e.wave)
      insert_track_enemy(P, spawned, 1)
    end
    say(G, "  Slime invoca 4 Goo na casa " .. tostring(pos))
  end,
}

-- ---------------------------------------------------------------------
-- estado do jogo
-- ---------------------------------------------------------------------
function M.new_game(opts)
  opts = opts or {}
  return {
    versao = M.VERSAO,
    trail_len = opts.trail_len or 20,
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
    terrain_inventory = {}, terrain_slots = {},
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
  say(G, "[" .. pid .. "] posiciona " .. t.nome .. " na trilha (casa " .. num(t.pos) .. ", HP " .. num(t.hp) .. ")")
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
  for _, terrain in pairs(P.terrain_slots or {}) do
    if terrain and (terrain.renda or 0) > 0 then terrain_income = terrain_income + terrain.renda end
  end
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
      say(G, "  " .. e.nome .. " foi bloqueado por " .. bloqueio.nome .. " na casa " .. num(e.pos))
    else
      if mov > 0 then say(G, "  " .. e.nome .. " avança " .. num(mov) .. " (casa " .. num(e.pos) .. ")") end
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
              say(G, "  " .. e.nome .. " infectou: surgiu uma cópia na casa " .. num(clone.pos))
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
  say(G, "  " .. e.nome .. " foi afastado para a primeira casa da trilha")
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
  for i = 1, math.min(count or 5, #pool) do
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
  G.market = M.roll_market(G, 5)
  G.map_shop = M.roll_map_shop and M.roll_map_shop(G, 3, 20) or {}
  G.terrain_shop = G.terrain_shop or {} -- catálogo configurável pelo administrador; o PDF não define terrenos.
  G.map_shop_catalog_note = "O PDF não contém o catálogo de mapas/preços. Verdun e Shrangi La são registros provisórios herdados do primeiro Global."
  G.setup = true
  G.modo = "padrao"
  G.dificuldade = difficulty
  G.mapa_inicial = (#player_colors == 1) and selected_maps[player_colors[1]].nome or "Escolha individual por jogador"
  G.mapas_iniciais = {}
  G.trail_len = G.trail_len or 20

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
  say(G, "[" .. pid .. "] comprou " .. tostring(drawn) .. " carta(s); mão " .. tostring(#P.hand) .. "/5")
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
-- TERRENOS: mercado configurável, inventário pessoal e até 3 lotes ativos.
-- O PDF não especifica catálogo, preços ou rendas; por isso o host cadastra
-- cada oferta na aba TERRENOS em vez de recebermos valores fictícios.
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

function M.equip_selected_terrain(G, pid, slot)
  local P = G.players[pid]
  if not P or not P.selected or P.selected.zone ~= "terrain_inventory" then
    return nil, "selecione um terreno do inventário primeiro"
  end
  local idx, card = find_card_index(P.terrain_inventory or {}, P.selected.uid)
  if not card then return nil, "terreno não está no inventário" end
  P.terrain_slots = P.terrain_slots or {}
  slot = tonumber(slot)
  if not slot then
    for i=1,3 do if not P.terrain_slots[i] then slot=i break end end
  end
  if not slot or slot < 1 or slot > 3 then return nil, "os 3 espaços de terreno estão ocupados" end
  if P.terrain_slots[slot] then return nil, "o espaço de terreno " .. tostring(slot) .. " já está ocupado" end
  table.remove(P.terrain_inventory, idx)
  P.terrain_slots[slot] = card
  P.selected = nil
  say(G, "[" .. pid .. "] instalou " .. card.nome .. " no espaço de terreno " .. tostring(slot) .. ".")
  return true
end

function M.unequip_terrain_slot(G, pid, slot)
  local P = G.players[pid]
  if not P then return nil, "jogador não registrado" end
  slot = tonumber(slot) or 1
  if slot < 1 or slot > 3 then return nil, "espaço inválido" end
  P.terrain_slots = P.terrain_slots or {}
  local card = P.terrain_slots[slot]
  if not card then return nil, "espaço de terreno vazio" end
  P.terrain_slots[slot] = nil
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
    "Terrenos: ativos " .. tostring((P.terrain_slots and ((P.terrain_slots[1] and 1 or 0)+(P.terrain_slots[2] and 1 or 0)+(P.terrain_slots[3] and 1 or 0))) or 0) .. "/3 | Inventário: " .. tostring(#(P.terrain_inventory or {})) .. " | Loja: " .. tostring(#(G.terrain_shop or {})),
  }
  if P.selected then lines[#lines+1] = "Selecionado: " .. P.selected.zone .. " #" .. tostring(P.selected.uid) end
  if P.victory then lines[#lines+1] = "VITÓRIA" end
  if P.eliminado then lines[#lines+1] = "ELIMINADO" end
  return lines
end

end

-- =====================================================================
-- TBDb v0.5.8 — combate com HP visível, trilha espaçada, HUD completo e terrenos.
-- As cartas mantém a folha visual v0.5.7; marcadores e unidades usam ASCII Art.
-- =====================================================================

local TBDB_UI = {}
local VISUAL_TAG = "tbdb_v056_visual" -- Mantido para migrar/remover objetos das versões 0.5.6 e anteriores.
local pending_spawns = {}

local CARD_SCALE = {2.05, 0.12, 2.82}
local MARKET_SCALE = {1.82, 0.11, 2.52}
local ENEMY_SCALE = {0.82, 0.09, 1.10}
local TRACK_SCALE = {0.78, 0.07, 0.78}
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

<Panel id="tbdb_hud_panel" active="false" rectAlignment="UpperLeft" width="470" height="565" offsetXY="12 -12" color="#101923F2" padding="10 10 10 10">
  <VerticalLayout spacing="4" childForceExpandWidth="true" childForceExpandHeight="false">
    <HorizontalLayout preferredHeight="30" spacing="5">
      <Text id="tbdb_title" fontSize="21" fontStyle="Bold" color="#F4F6F8">TBDb | CONTROLE DE MESA</Text>
      <Button id="tbdb_open_assets" onClick="TBDB_UI_Button" preferredWidth="92" fontSize="11" colors="#45596B|#5B7186|#30404F|#444444">VISUAIS</Button>
    </HorizontalLayout>
    <Text id="tbdb_phase" preferredHeight="19" fontSize="13" color="#B8CFDF">Turno 1 | Fase 1</Text>
    <HorizontalLayout preferredHeight="36" spacing="8">
      <Text id="tbdb_coins" fontSize="27" fontStyle="Bold" color="#F2D78C">MOEDAS: 0</Text>
      <Text id="tbdb_economy" fontSize="12" color="#E4D6A6">Banco 0 | Abates 0</Text>
    </HorizontalLayout>
    <Text id="tbdb_status" preferredHeight="67" fontSize="12" alignment="UpperLeft" color="#E2E8EE">Aguardando partida.</Text>
    <Text id="tbdb_selected" preferredHeight="23" fontSize="12" fontStyle="Bold" color="#F3D88A">Selecionado: nenhum</Text>
    <Text preferredHeight="18" fontSize="11" fontStyle="Bold" color="#B8CFDF">FASES DO TURNO</Text>
    <GridLayout constraint="FixedColumnCount" constraintCount="4" cellSize="108 34" spacing="4 3">
      <Button id="tbdb_damage" onClick="TBDB_UI_Button" fontSize="12" colors="#A75C25|#C77B3C|#804319|#444444">DANO</Button>
      <Button id="tbdb_income" onClick="TBDB_UI_Button" fontSize="12" colors="#8B7A20|#AC972C|#655817|#444444">MOEDAS</Button>
      <Button id="tbdb_close_finance" onClick="TBDB_UI_Button" fontSize="11" colors="#76612C|#927A39|#53431F|#444444">FECHAR CAIXA</Button>
      <Button id="tbdb_move" onClick="TBDB_UI_Button" fontSize="12" colors="#555E6B|#707B8A|#3D444F|#444444">MOVER</Button>
      <Button id="tbdb_end" onClick="TBDB_UI_Button" fontSize="12" colors="#286044|#347A56|#1D4832|#444444">FINALIZAR</Button>
    </GridLayout>
    <Text preferredHeight="18" fontSize="11" fontStyle="Bold" color="#B8CFDF">CARTA SELECIONADA / LOJA</Text>
    <GridLayout constraint="FixedColumnCount" constraintCount="3" cellSize="144 32" spacing="4 3">
      <Button id="tbdb_play" onClick="TBDB_UI_Button" fontSize="12" colors="#286044|#347A56|#1D4832|#444444">JOGAR TORRE</Button>
      <Button id="tbdb_discard" onClick="TBDB_UI_Button" fontSize="12" colors="#555E6B|#707B8A|#3D444F|#444444">DESCARTAR</Button>
      <Button id="tbdb_evolve" onClick="TBDB_UI_Button" fontSize="12" colors="#8B6A28|#AC8233|#655017|#444444">EVOLUIR</Button>
      <Button id="tbdb_buy" onClick="TBDB_UI_Button" fontSize="12" colors="#286044|#347A56|#1D4832|#444444">COMPRAR MEIO</Button>
      <Button id="tbdb_remove" onClick="TBDB_UI_Button" fontSize="12" colors="#8A3434|#A54444|#632626|#444444">REMOVER MEIO</Button>
      <Button id="tbdb_open_terrain" onClick="TBDB_UI_Button" fontSize="12" colors="#745328|#906B38|#513B1C|#444444">TERRENOS</Button>
    </GridLayout>
    <Text preferredHeight="18" fontSize="11" fontStyle="Bold" color="#B8CFDF">RECURSOS</Text>
    <GridLayout constraint="FixedColumnCount" constraintCount="4" cellSize="108 31" spacing="4 3">
      <Button id="tbdb_coin" onClick="TBDB_UI_Button" fontSize="11" colors="#8B7A20|#AC972C|#655817|#444444">+1 MOEDA</Button>
      <Button id="tbdb_draw" onClick="TBDB_UI_Button" fontSize="11" colors="#286A60|#348276|#1D4B45|#444444">COMPRAR 1</Button>
      <Button id="tbdb_skull" onClick="TBDB_UI_Button" fontSize="11" colors="#555E6B|#707B8A|#3D444F|#444444">CAVEIRA</Button>
      <Button id="tbdb_military_damage" onClick="TBDB_UI_Button" fontSize="11" colors="#A75C25|#C77B3C|#804319|#444444">2 DANO MB</Button>
    </GridLayout>
    <Text preferredHeight="18" fontSize="11" fontStyle="Bold" color="#B8CFDF">MAPAS</Text>
    <GridLayout constraint="FixedColumnCount" constraintCount="4" cellSize="108 30" spacing="4 3">
      <Button id="tbdb_map_buy" onClick="TBDB_UI_Button" fontSize="10" colors="#574365|#735B87|#3E304B|#444444">COMPRAR MAPA</Button>
      <Button id="tbdb_map_remove" onClick="TBDB_UI_Button" fontSize="10" colors="#574365|#735B87|#3E304B|#444444">REMOVER MAPA</Button>
      <Button id="tbdb_map_equip" onClick="TBDB_UI_Button" fontSize="10" colors="#574365|#735B87|#3E304B|#444444">EQUIPAR MAPA</Button>
      <Button id="tbdb_map_unequip" onClick="TBDB_UI_Button" fontSize="10" colors="#574365|#735B87|#3E304B|#444444">DEVOLVER MAPA</Button>
    </GridLayout>
    <Text preferredHeight="18" fontSize="11" fontStyle="Bold" color="#B8CFDF">HABILIDADES DA TORRE / ALVO</Text>
    <GridLayout constraint="FixedColumnCount" constraintCount="5" cellSize="84 29" spacing="3 2">
      <Button id="tbdb_afastar" onClick="TBDB_UI_Button" fontSize="10" colors="#315E83|#3D759F|#23435F|#444444">Afastar</Button>
      <Button id="tbdb_medo" onClick="TBDB_UI_Button" fontSize="10" colors="#6D4A78|#80598B|#50375A|#444444">Medo</Button>
      <Button id="tbdb_congelar" onClick="TBDB_UI_Button" fontSize="10" colors="#39718A|#4A8AA6|#285367|#444444">Congelar</Button>
      <Button id="tbdb_queimar" onClick="TBDB_UI_Button" fontSize="10" colors="#A85A2B|#C46F38|#804220|#444444">Queimar</Button>
      <Button id="tbdb_queimar_plus" onClick="TBDB_UI_Button" fontSize="10" colors="#A23F36|#C45146|#77302A|#444444">Queimar+</Button>
    </GridLayout>
    <Text id="tbdb_hint" preferredHeight="32" fontSize="10" color="#AAB6C2">Clique nas cartas para selecioná-las. A vida dos inimigos é atualizada nos marcadores vermelhos da trilha.</Text>
  </VerticalLayout>
</Panel>

<Panel id="tbdb_terrain_panel" active="false" rectAlignment="UpperLeft" width="470" height="565" offsetXY="12 -12" color="#171610F4" padding="10 10 10 10">
  <VerticalLayout spacing="5" childForceExpandWidth="true" childForceExpandHeight="false">
    <HorizontalLayout preferredHeight="32" spacing="5">
      <Text fontSize="21" fontStyle="Bold" color="#F0D49A">TERRENOS | PROPRIEDADES</Text>
      <Button id="tbdb_terrain_back" onClick="TBDB_UI_Button" preferredWidth="100" fontSize="12" colors="#555E6B|#707B8A|#3D444F|#444444">VOLTAR</Button>
    </HorizontalLayout>
    <Text id="tbdb_terrain_summary" preferredHeight="70" fontSize="12" color="#E5DCCB">Loja vazia. Inventário vazio. Três espaços livres.</Text>
    <Text preferredHeight="18" fontSize="11" fontStyle="Bold" color="#E5C98E">CADASTRAR OFERTA (ADMINISTRADOR)</Text>
    <InputField id="tbdb_terrain_name" onEndEdit="TBDB_UI_TerrainFieldChanged" preferredHeight="30" placeholder="Nome do terreno" textColor="#FFFFFF"></InputField>
    <GridLayout constraint="FixedColumnCount" constraintCount="2" cellSize="218 30" spacing="5 3">
      <InputField id="tbdb_terrain_cost" onEndEdit="TBDB_UI_TerrainFieldChanged" placeholder="Preço em moedas" textColor="#FFFFFF">10</InputField>
      <InputField id="tbdb_terrain_income" onEndEdit="TBDB_UI_TerrainFieldChanged" placeholder="Renda por turno (opcional)" textColor="#FFFFFF">0</InputField>
    </GridLayout>
    <InputField id="tbdb_terrain_effect" onEndEdit="TBDB_UI_TerrainFieldChanged" preferredHeight="30" placeholder="Descrição / efeito" textColor="#FFFFFF"></InputField>
    <Button id="tbdb_terrain_add" onClick="TBDB_UI_AddTerrain" preferredHeight="34" fontSize="13" colors="#745328|#906B38|#513B1C|#444444">ADICIONAR À LOJA</Button>
    <Text preferredHeight="18" fontSize="11" fontStyle="Bold" color="#E5C98E">AÇÕES SOBRE TERRENO SELECIONADO</Text>
    <GridLayout constraint="FixedColumnCount" constraintCount="2" cellSize="218 34" spacing="5 3">
      <Button id="tbdb_terrain_buy" onClick="TBDB_UI_Button" fontSize="12" colors="#286044|#347A56|#1D4832|#444444">COMPRAR TERRENO</Button>
      <Button id="tbdb_terrain_equip" onClick="TBDB_UI_Button" fontSize="12" colors="#315E83|#3D759F|#23435F|#444444">INSTALAR EM ESPAÇO LIVRE</Button>
      <Button id="tbdb_terrain_unequip1" onClick="TBDB_UI_Button" fontSize="11" colors="#555E6B|#707B8A|#3D444F|#444444">DEVOLVER ESPAÇO 1</Button>
      <Button id="tbdb_terrain_unequip2" onClick="TBDB_UI_Button" fontSize="11" colors="#555E6B|#707B8A|#3D444F|#444444">DEVOLVER ESPAÇO 2</Button>
      <Button id="tbdb_terrain_unequip3" onClick="TBDB_UI_Button" fontSize="11" colors="#555E6B|#707B8A|#3D444F|#444444">DEVOLVER ESPAÇO 3</Button>
    </GridLayout>
    <Text preferredHeight="54" fontSize="10" color="#B7AE9E">O catálogo e os preços de terrenos não aparecem no PDF de regras. O administrador define as ofertas. Renda configurada entra na Fase de Moedas. Sem renda, o terreno é apenas propriedade/equipamento visual.</Text>
  </VerticalLayout>
</Panel>
</Panel>
]]

local function vec_num(v, key, idx, fallback)
  if type(v) ~= "table" then return fallback end
  local x = v[key]
  if x == nil then x = v[idx] end
  if x == nil then return fallback end
  return tonumber(x) or fallback
end

local function seat_frame(pid)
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

local function local_to_world(pid, dx, dz, y)
  local f = seat_frame(pid)
  local p, r, fw = f.position, f.right, f.forward
  return {
    x=p.x + r.x*dx + fw.x*dz,
    y=(y or CARD_Y),
    z=p.z + r.z*dx + fw.z*dz,
  }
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
  return dx*f.right.x + dz*f.right.z, dx*f.forward.x + dz*f.forward.z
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
local CARD_FACE_INDEX = {
  ["carta de moeda"] = 0,
  ["carta de caveira"] = 1,
  ["carta de recursos"] = 2,
  ["scolt lv1"] = 3,
  ["scolt lv2"] = 4,
  ["scolt lv3"] = 5,
  ["scolt lv4"] = 6,
  ["scolt lv5"] = 7,
  ["sniper lv1"] = 8,
  ["sniper lv2"] = 9,
  ["sniper lv3"] = 10,
  ["sniper lv4"] = 11,
  ["sniper lv5"] = 12,
  ["soldier lv1"] = 13,
  ["soldier lv2"] = 14,
  ["soldier lv3"] = 15,
  ["soldier lv4"] = 16,
  ["soldier lv5"] = 17,
  ["commander lv1"] = 18,
  ["commander lv2"] = 19,
  ["commander lv3"] = 20,
  ["commander lv4"] = 21,
  ["commander lv5"] = 22,
  ["masckman lv1"] = 23,
  ["masckman lv2"] = 24,
  ["masckman lv3"] = 25,
  ["masckman lv4"] = 26,
  ["masckman lv5"] = 27,
  ["anarquista lv1"] = 28,
  ["patrol lv1"] = 29,
  ["farm lv1"] = 30,
  ["farm lv2"] = 31,
  ["market lv1"] = 32,
  ["shotgun lv1"] = 33,
  ["shotgun lv2"] = 34,
  ["enforcer lv1"] = 35,
  ["enforcer lv2"] = 36,
  ["commando lv1"] = 37,
  ["commando lv2"] = 38,
  ["fragger lv1"] = 39,
  ["fragger lv2"] = 40,
  ["tuber lv1"] = 41,
  ["scarecrow"] = 42,
  ["cryogunner lv1"] = 43,
  ["cryogunner lv2"] = 44,
  ["cryogunner lv3"] = 45,
  ["cryogunner lv4"] = 46,
  ["cryogunner lv5"] = 47,
  ["shotgun lv3"] = 48,
  ["fragger lv3"] = 49,
  ["fragger lv4"] = 50,
  ["tuber lv2"] = 51,
  ["patrol lv2"] = 52,
  ["barraca lv1"] = 53,
  ["barraca lv2"] = 54,
  ["mercenary lv1"] = 55,
  ["mercenary lv2"] = 56,
  ["mercenary lv3"] = 57,
  ["snowballer lv1"] = 58,
  ["snowballer lv2"] = 59,
  ["mortal lv1"] = 60,
  ["mortal lv2"] = 61,
  ["farm lv3"] = 62,
  ["farm lv4"] = 63,
  ["farm lv5"] = 64,
  ["enforcer lv3"] = 65,
  ["normal"] = 66,
  ["speed"] = 67,
  ["slow"] = 68,
  ["boss 1"] = 69,
  ["final wave"] = 70,
  ["mystery"] = 71,
  ["hidden"] = 72,
  ["boss 2"] = 73,
  ["lightning"] = 74,
  ["necromancer"] = 75,
  ["summon"] = 76,
  ["boss 3"] = 77,
  ["lava"] = 78,
  ["petrified"] = 79,
  ["hidden boss"] = 80,
  ["hidden 2"] = 81,
  ["boss 4"] = 82,
  ["toxic"] = 83,
  ["fire spirits"] = 84,
  ["slime"] = 85,
  ["goo"] = 86,
  ["mystery 2"] = 87,
  ["necromancer boss"] = 88,
  ["guardian"] = 89,
  ["void"] = 90,
  ["verdun"] = 91,
  ["shrangi la"] = 92,
  ["mythical shore"] = 93,
  ["military base"] = 94,
  ["grassy islands"] = 95,
  ["western"] = 96,
  ["chaos"] = 97,
  ["bordelands"] = 98,
  ["midnigth road"] = 99,
}

local CARD_SHEET_COLUMNS = 10
local CARD_SHEET_ROWS = 10
local CARD_BASE_WIDTH = 2.50
local CARD_BASE_HEIGHT = 3.50

local function clear_object_buttons(obj)
  pcall(function() obj.clearButtons() end)
end

local function card_index_for(name)
  return CARD_FACE_INDEX[string.lower(tostring(name or ""))]
end

local function custom_card_scale(scale)
  local sx = vec_num(scale, 1, 1, 2.05)
  local sz = vec_num(scale, 3, 3, 2.82)
  return {x=sx / CARD_BASE_WIDTH, y=1.0, z=sz / CARD_BASE_HEIGHT}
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

local function add_enemy_click(obj)
  -- apply_block_properties already cleared stale buttons and drew the live
  -- ASCII panel. Add only the transparent click surface, never clear again.
  add_click_overlay(obj, 820, 1100, "Clique para selecionar este inimigo como alvo")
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
  if opts.enemy_click then add_enemy_click(obj)
  elseif opts.selectable then add_click_overlay(obj, opts.click_width or 1450, opts.click_height or 2050, opts.click_tooltip or "Clique para selecionar esta carta") end
end

local function ensure_card_object(found,used,key,name,description,pos,scale,rotation,opts)
  used[key] = true
  opts = opts or {}
  local index = card_index_for(opts.card_name or name)
  if index == nil then
    printToAll("TBDb: não há face cadastrada para a carta '"..tostring(opts.card_name or name).."'.",{1,0.45,0.25})
    return nil
  end
  local assets = TBDB_G and TBDB_G.card_assets or {}
  local face_url = tostring(assets.face or "")
  local back_url = tostring(assets.back or "")
  if face_url == "" or back_url == "" then return nil end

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
    ["1"] = {
      FaceURL=face_url,
      BackURL=back_url,
      NumWidth=CARD_SHEET_COLUMNS,
      NumHeight=CARD_SHEET_ROWS,
      BackIsHidden=true,
      UniqueBack=false,
      Sideways=false,
    }
  }
  local card_id = 100 + index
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

local function add_text_label(obj,label,font_size,font_color,card_face)
  if card_face then return end
  local lines = {}
  for line in string.gmatch(tostring(label or ""),"[^"..string.char(10).."]+") do
    line = string.gsub(line,"\r","")
    if string.match(line,"%S") then lines[#lines+1] = line end
  end
  if #lines == 0 then return end
  local sx,sz = 1.0,1.0
  pcall(function()
    local sc=obj.getScale()
    if sc then sx=tonumber(sc.x) or sx; sz=tonumber(sc.z) or sz end
  end)
  local top_y = 0.04
  pcall(function() top_y = (tonumber(obj.getScale().y) or 0.04)*0.5+0.012 end)
  local width = math.max(420,math.min(1200,math.floor(sx*430)))
  local height = math.max(150,math.min(300,math.floor(sz*130)))
  local step = math.min(0.22,sz/math.max(3,#lines+1))
  local first_z = -step*(#lines-1)*0.5
  local base = math.min(34,math.max(22,tonumber(font_size) or 30))
  for i,line in ipairs(lines) do
    local size=base
    if #line>18 then size=math.max(18,base-5) end
    pcall(function()
      obj.createButton({
        click_function="TBDB_UI_NoOp", function_owner=Global,
        label=line, position={0,top_y,first_z+(i-1)*step},
        width=width,height=height,font_size=size,
        color={r=0.025,g=0.04,b=0.06,a=0.42},
        font_color=font_color or {r=1,g=1,b=1,a=1},
        tooltip="",
      })
    end)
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
  add_text_label(obj,opts.label or name,opts.font_size,opts.font_color,false)
  if opts.enemy_click then add_enemy_click(obj)
  elseif opts.selectable then add_click_overlay(obj, opts.click_width or 900, opts.click_height or 1200, opts.click_tooltip or "Clique para selecionar") end
end

local function ensure_block(found, used, key, name, description, color, pos, scale, rotation, opts)
  opts = opts or {}
  if opts.card_face then
    return ensure_card_object(found,used,key,name,description,pos,scale,rotation,opts)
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

local function marker(found,used,pid,key,label,dx,dz,scale,tint)
  local memo = "ZONE|" .. pid .. "|" .. key
  ensure_block(found,used,memo,label,label,tint or {r=0.23,g=0.27,b=0.31},
    local_to_world(pid,dx,dz,0.98),scale or ZONE_SCALE,seat_rotation(pid),
    {locked=true,interactable=false,label=label,font_size=34,font_color={r=0.95,g=0.96,b=0.98}})
end

local function marker_set(found,used,pid)
  marker(found,used,pid,"FIELD","+------------------+\n|       CAMPO      |\n|   [ TORRES ]     |\n+------------------+",0,4.15,{4.9,0.04,0.42},{r=0.14,g=0.31,b=0.43})
  marker(found,used,pid,"COIN","+---------+\n| +1 $   |\n| MOEDA  |\n+---------+",-8.25,3.45,{1.65,0.04,1.02},{r=0.48,g=0.36,b=0.12})
  marker(found,used,pid,"DRAW","+---------+\n|  DRAW   |\n| +1 CARTA|\n+---------+",-8.25,5.10,{1.65,0.04,1.02},{r=0.18,g=0.39,b=0.36})
  marker(found,used,pid,"EVOLVE","+---------+\n|  EVO    |\n| EVOLUIR |\n+---------+",-8.25,0.90,{1.65,0.04,1.02},{r=0.43,g=0.32,b=0.14})
  marker(found,used,pid,"DISCARD","+---------+\n|  LIXO   |\n| DESCART.|\n+---------+",8.25,0.90,{1.65,0.04,1.02},{r=0.32,g=0.34,b=0.37})
  marker(found,used,pid,"SKULL","+---------+\n|  SKULL  |\n| CAVEIRA |\n+---------+",8.25,3.45,{1.65,0.04,1.02},{r=0.39,g=0.39,b=0.42})
  marker(found,used,pid,"MILITARY","+---------+\n|  MB     |\n| 2 DANO  |\n+---------+",8.25,5.10,{1.65,0.04,1.02},{r=0.49,g=0.25,b=0.16})
  marker(found,used,pid,"BUY","COMPRAR",8.25,13.05,{1.65,0.04,1.02},{r=0.16,g=0.40,b=0.26})
  marker(found,used,pid,"REMOVE","REMOVER DO MEIO",8.25,15.05,{1.65,0.04,1.02},{r=0.45,g=0.21,b=0.20})
  marker(found,used,pid,"TRACK","+--------------------------+\n|      TRILHA / FILA       |\n|   [CASAS 01 A 20]        |\n+--------------------------+",0,11.35,{4.3,0.04,0.45},{r=0.28,g=0.25,b=0.19})
  if pid == ((TBDB_G.ordem and TBDB_G.ordem[1]) or pid) then
    marker(found,used,pid,"MAP_BUY","COMPRAR MAPA",8.25,16.00,{1.85,0.04,1.05},{r=0.18,g=0.40,b=0.29})
    marker(found,used,pid,"MAP_REMOVE","REMOVER MAPA",8.25,18.05,{1.85,0.04,1.05},{r=0.44,g=0.23,b=0.22})
  end
end

local function add_player_track(found,used,pid,P)
  local total = TBDB_G.trail_len or 20
  for house=1,total do
    local tint={r=0.20,g=0.23,b=0.27}
    if house==1 then tint={r=0.14,g=0.34,b=0.22} end
    if house==total then tint={r=0.43,g=0.16,b=0.16} end
    local key="TRACK|"..pid.."|"..tostring(house)
    local label=string.format("%02d",house)
    ensure_block(found,used,key,"Casa "..label,"Trilha de "..pid.." | casa "..label,tint,
      local_to_world(pid,house_x(house),9.18,TRACK_Y),TRACK_SCALE,seat_rotation(pid),
      {locked=true,interactable=false,label=label,font_size=30})
  end

  -- A fila física é ordenada pela prioridade de ataque, uma carta por casa
  -- visual. A posição lógica real continua impressa no marcador da carta.
  -- Isso evita que 5–15 inimigos que compartilham pos=1 ocupem o mesmo ponto.
  for i,e in ipairs(P.trilha or {}) do
    local key="ENEMY|"..pid.."|"..tostring(e.uid)
    local lane=math.floor((i-1)/total)
    local slot=((i-1)%total)+1
    local z = lane==0 and 8.05 or (lane==1 and 10.42 or (lane==2 and 6.67 or 11.72))
    local label=card_label(e,"enemy")
      .."\nFILA "..tostring(i).." | CASA "..tostring(e.pos or 1)
    local selected=(P.target_uid==e.uid)
    local tint=selected and {r=0.94,g=0.74,b=0.22} or {r=0.62,g=0.16,b=0.15}
    ensure_block(found,used,key,e.nome.." | HP "..tostring(e.hp),"INIMIGO NA FILA\n"..label,tint,
      local_to_world(pid,house_x(slot),z,CARD_Y),ENEMY_SCALE,seat_rotation(pid),
      {locked=true,interactable=true,enemy_click=true,label=label,font_size=34,
       font_color={r=1,g=0.95,b=0.90}})
  end
  for i,t in ipairs(P.trilha_torres or {}) do
    local physical_uid=(t._card_instance and t._card_instance.uid) or t.source_uid
    local key=physical_uid and ("CARD|"..pid.."|"..tostring(physical_uid)) or ("TRAILTOWER|"..pid.."|"..tostring(t.uid))
    local label="+---------+\n| DEFESA  |\n| HP "..tostring(t.hp).."/"..tostring(t.hp_max).." |\n+---------+"
    ensure_block(found,used,key,t.nome,"Torre defensiva na trilha",{r=0.70,g=0.49,b=0.13},
      local_to_world(pid,house_x(t.pos),9.88+(i%2)*0.42,CARD_Y),{0.82,0.09,1.10},seat_rotation(pid),
      {locked=true,interactable=false,label=label,font_size=30})
  end
  local top=P.enemy_pile and P.enemy_pile[1]
  if top then
    local key="PILEENEMY|"..pid.."|"..tostring(top.uid)
    local label="PILHA\n"..card_label(top,"enemy")
    ensure_block(found,used,key,"Próximo inimigo: "..top.nome,"TOPO DA PILHA\n"..label,
      {r=0.47,g=0.14,b=0.14},local_to_world(pid,10.45,9.12,CARD_Y),{1.22,0.10,1.64},seat_rotation(pid),
      {locked=true,interactable=true,enemy_click=true,label=label,font_size=42})
  end
end

local function add_hand(found,used,pid,P)
  local cards=P.hand or {}
  local count=#cards
  local step=2.18
  if count>1 then step=math.min(step,12.0/(count-1)) end
  for i,card in ipairs(cards) do
    local key="CARD|"..pid.."|"..tostring(card.uid)
    local label=card_label(card)
    local tint={r=1,g=1,b=1}
    local x=(i-(count+1)/2)*step
    local card_rotation=seat_rotation(pid)
    ensure_block(found,used,key,card.nome,"TBDb | "..pid.." | "..card.nome.." | "..tostring(card.tipo).."\n"..tostring(card.efeito or ""),tint,
      local_to_world(pid,x,1.35,CARD_Y),CARD_SCALE,card_rotation,
      {locked=false,interactable=true,label=label,font_size=72,card_face=true,selectable=true})
  end
end

local function add_field(found,used,pid,P)
  local entries={}
  for _,t in ipairs(P.campo or {}) do
    entries[#entries+1]={kind="tower",card=t._card_instance or t,source=t}
  end
  for _,card in ipairs(P.used or {}) do
    entries[#entries+1]={kind="resource",card=card,source=card}
  end
  local count=#entries
  local step=count>1 and math.min(2.26,12.0/(count-1)) or 0
  for i,entry in ipairs(entries) do
    local source,card=entry.source,entry.card
    local physical_uid=(source._card_instance and source._card_instance.uid) or source.source_uid or card.uid
    local key=physical_uid and ("CARD|"..pid.."|"..tostring(physical_uid)) or ("FIELD|"..pid.."|"..tostring(source.uid or i))
    local label=card_label(card)
    if entry.kind=="tower" and source.desativada then label=label.."\nDESATIVADA" end
    if entry.kind=="resource" then label="USADA\n"..label end
    local x=(i-(count+1)/2)*step
    local tint=(entry.kind=="tower" and source.desativada) and {r=0.30,g=0.32,b=0.34} or card_color(card,"field")
    local caption=entry.kind=="resource" and "RECURSO USADO" or "TORRE JOGADA"
    ensure_block(found,used,key,card.nome,"TBDb | "..caption.." | "..card.nome.."",tint,
      local_to_world(pid,x,5.85,CARD_Y),CARD_SCALE,seat_rotation(pid),
      {locked=true,interactable=false,label=label,font_size=72,card_face=true})
  end
end

local function add_piles(found,used,pid,P)
  local top_discard=P.discard and P.discard[#P.discard]
  local pile_defs={
    {key="DECK",name="DECK",count=#(P.deck or {}),label="+-----------+\n|  [|||]    |\n|   DECK    |\n| "..tostring(#(P.deck or {})).." CARTAS |\n+-----------+",dx=-10.5,dz=0.95,color={r=0.17,g=0.25,b=0.36},scale=TOKEN_SCALE},
    {key="DISCARD",name="DESCARTE",count=#(P.discard or {}),label="+-----------+\n|  [ X ]    |\n| DESCARTE  |\n| "..tostring(#(P.discard or {})).." CARTAS |\n+-----------+",dx=10.5,dz=0.95,color={r=0.31,g=0.34,b=0.37},scale=TOKEN_SCALE},
    {key="COINS",name="MOEDAS",count=P.coins or 0,label="+----------------+\n|    $$$  "..tostring(P.coins or 0).." |\n| BANCO "..tostring(P.bank or 0).."       |\n+----------------+",dx=0,dz=3.20,color={r=0.55,g=0.42,b=0.13},scale={1.85,0.08,0.72}},
  }
  for _,p in ipairs(pile_defs) do
    local key="PILE|"..pid.."|"..p.key
    ensure_block(found,used,key,p.name.." | "..tostring(p.count),p.label,p.color,
      local_to_world(pid,p.dx,p.dz,CARD_Y),p.scale or TOKEN_SCALE,seat_rotation(pid),
      {locked=true,interactable=false,label=p.label,font_size=32})
  end
  -- Mapa atual já aparece no espaço físico de mapas e no HUD; não duplicar peça aqui.
  local enemy_pile_label="PILHA\n"..tostring(#(P.enemy_pile or {})).." cartas"
  ensure_block(found,used,"PILE|"..pid.."|ENEMYPILE","INIMIGOS | "..tostring(#(P.enemy_pile or {})),enemy_pile_label,
    {r=0.45,g=0.17,b=0.16},local_to_world(pid,10.45,11.25,CARD_Y),{1.50,0.10,2.05},seat_rotation(pid),
    {locked=true,interactable=false,label=enemy_pile_label,font_size=32})
end

local function add_market_physical(found,used)
  local anchor_pid=(TBDB_G.ordem and TBDB_G.ordem[1]) or "White"
  local market_count=math.min(#(TBDB_G.market or {}),5)
  for i,card in ipairs(TBDB_G.market or {}) do
    local key="MARKET|"..tostring(card.uid)
    local prices={}
    for _,pid in ipairs(TBDB_G.ordem or {}) do
      local P=TBDB_G.players[pid]
      local cost=(P and TBDB.cost_for_player and TBDB.cost_for_player(P,card)) or (card.custo or 0)
      prices[#prices+1]=pid.." "..tostring(cost)
    end
    local price_line=(#prices>0) and table.concat(prices," | ") or ("Base "..tostring(card.custo or 0))
    local label=card_label(card,"shop").."\nPREÇO: "..price_line
    local x=-4.9+(i-1)*2.45
    ensure_block(found,used,key,card.nome,"LOJA DO MEIO | "..card.nome.." | "..tostring(card.efeito or ""),{r=1,g=1,b=1},
      local_to_world(anchor_pid,x,13.05,CARD_Y),MARKET_SCALE,seat_rotation(anchor_pid),
      {locked=false,interactable=true,label=label,font_size=70,card_face=true,selectable=true})
  end
end

local function add_map_zones(found, used, pid, P)
  local slots = P.map_slots or {}
  for slot=1,2 do
    local card = slots[slot]
    local dx = slot == 1 and -5.85 or -3.55
    local key = "MAPSLOT|" .. pid .. "|" .. tostring(slot)
    if card then
      local desc = tostring(card.efeito or "Efeito do mapa")
      local deck_text = ""
      if type(card.deck)=="table" then
        local parts={}
        for _,entry in ipairs(card.deck) do parts[#parts+1]=tostring(entry[2] or 1).."x "..tostring(entry[1] or "carta") end
        deck_text=table.concat(parts,", ")
      end
      if deck_text=="" and card.tipo=="mapa_inicial" then
        local base=TBDB.MAPAS and TBDB.MAPAS[string.lower(card.nome or "")]
        if base and type(base.deck)=="table" then
          local parts={}
          for _,entry in ipairs(base.deck) do parts[#parts+1]=tostring(entry[2] or 1).."x "..tostring(entry[1] or "carta") end
          deck_text=table.concat(parts,", ")
        end
      end
      local note=desc .. (deck_text~="" and ("\nDeck: "..deck_text) or "")
      ensure_block(found,used,key,card.nome,"MAPA EQUIPADO | "..card.nome.."\n"..note,
        {r=1,g=1,b=1},local_to_world(pid,dx,-2.10,CARD_Y),{1.45,0.10,2.00},seat_rotation(pid),
        {locked=true,interactable=false,card_face=true,card_name=card.nome})
    else
      ensure_block(found,used,key,"Espaço de mapa "..tostring(slot),"MAPA "..tostring(slot).." | VAZIO",
        {r=0.22,g=0.19,b=0.29},local_to_world(pid,dx,-2.10,CARD_Y),{1.45,0.10,2.00},seat_rotation(pid),
        {locked=true,interactable=false,label="MAPA "..tostring(slot).."\nVAZIO",font_size=28})
    end
  end
  local inventory = P.map_inventory or {}
  for i, card in ipairs(inventory) do
    local key = "MAPINV|" .. pid .. "|" .. tostring(card.uid)
    local x = -5.0 + ((i-1)%5)*1.75
    local z = -4.75 + math.floor((i-1)/5)*0.35
    ensure_block(found,used,key,card.nome,"INVENTÁRIO DE MAPAS | "..card.nome.." | "..tostring(card.efeito or ""),
      {r=1,g=1,b=1},local_to_world(pid,x,z,CARD_Y),{1.35,0.10,1.88},seat_rotation(pid),
      {locked=false,interactable=true,card_face=true,card_name=card.nome,selectable=true})
  end
end

local function add_map_shop_physical(found,used)
  local anchor_pid=(TBDB_G.ordem and TBDB_G.ordem[1]) or "White"
  for i=1,3 do
    local card=(TBDB_G.map_shop or {})[i]
    local x=-2.70+(i-1)*2.70
    if card then
      local key="MAPSHOP|"..tostring(card.uid)
      local label=card_label(card,"map_shop")
      ensure_block(found,used,key,card.nome,"LOJA DE MAPAS | "..card.nome.." | "..tostring(card.efeito or ""),{r=1,g=1,b=1},
        local_to_world(anchor_pid,x,16.15,CARD_Y),{1.70,0.10,2.35},seat_rotation(anchor_pid),
        {locked=false,interactable=true,label=label,font_size=70,card_face=true,selectable=true})
    else
      local note="MAPA "..tostring(i).."\nESPAÇO VAZIO\nAguardar reposição"
      ensure_block(found,used,"MAPSHOP|EMPTY|"..tostring(i),"Espaço de mapa vazio",note,
        {r=0.30,g=0.27,b=0.37},local_to_world(anchor_pid,x,16.15,CARD_Y),{1.70,0.10,2.35},seat_rotation(anchor_pid),
        {locked=true,interactable=false,label=note,font_size=28})
    end
  end
end

local function terrain_ascii(card, slot)
  local art = [=[+----------------+
| TERRENO        |
|  /\  /\   /\ |
| /__\/__\_/__\|
| PRECO          |
| RENDA          |
+----------------+]=]
  art = string.gsub(art, "TERRENO", "TERRENO " .. tostring(slot or "-"), 1)
  art = string.gsub(art, "PRECO", "PRECO " .. tostring(card.custo or 0), 1)
  art = string.gsub(art, "RENDA", "RENDA " .. tostring(card.renda or 0) .. "/T", 1)
  return art .. "\n" .. trim_text(card.nome or "LOTE",22)
end

local function add_terrain_zones(found,used,pid,P)
  P.terrain_slots=P.terrain_slots or {}
  for slot=1,3 do
    local card=P.terrain_slots[slot]
    local dx=-1.8+(slot-1)*2.0
    local key="TERRAINSLOT|"..pid.."|"..tostring(slot)
    local label=card and terrain_ascii(card,slot) or ("+------------+\n| TERRENO "..slot.." |\n|   VAZIO    |\n+------------+")
    ensure_block(found,used,key,card and card.nome or ("Terreno "..slot),"PROPRIEDADE ATIVA | espaço "..slot.."\n"..label,
      {r=0.36,g=0.28,b=0.16},local_to_world(pid,dx,-2.10,CARD_Y),{1.48,0.09,1.96},seat_rotation(pid),
      {locked=true,interactable=false,label=label,font_size=30})
  end
  for i,card in ipairs(P.terrain_inventory or {}) do
    local key="TERRAININV|"..pid.."|"..tostring(card.uid)
    local x=4.2+((i-1)%3)*1.80
    local row=math.floor((i-1)/3)
    local z=-4.65-row*2.0
    local label=terrain_ascii(card,"INV")
    ensure_block(found,used,key,card.nome,"INVENTARIO DE TERRENOS | "..card.nome,
      {r=0.54,g=0.39,b=0.19},local_to_world(pid,x,z,CARD_Y),{1.38,0.09,1.84},seat_rotation(pid),
      {locked=false,interactable=true,label=label,font_size=30,selectable=true,click_width=1100,click_height=1500})
  end
end

local function add_terrain_shop_physical(found,used)
  local anchor_pid=(TBDB_G.ordem and TBDB_G.ordem[1]) or "White"
  local offers=TBDB_G.terrain_shop or {}
  for i,card in ipairs(offers) do
    local key="TERRAINSHOP|"..tostring(card.uid)
    local col=((i-1)%4)+1
    local row=math.floor((i-1)/4)
    local x=-3.75+(col-1)*2.50
    local z=19.05+row*2.10
    local label=terrain_ascii(card,i)
    ensure_block(found,used,key,card.nome,"LOJA DE TERRENOS | "..card.nome.." | PRECO "..tostring(card.custo),
      {r=0.55,g=0.39,b=0.18},local_to_world(anchor_pid,x,z,CARD_Y),{1.42,0.09,1.92},seat_rotation(anchor_pid),
      {locked=false,interactable=true,label=label,font_size=30,selectable=true,click_width=1150,click_height=1550})
  end
  if #offers==0 then
    ensure_block(found,used,"TERRAINSHOP|EMPTY","Loja de terrenos vazia",
      "O administrador ainda nao cadastrou ofertas de terreno.",
      {r=0.30,g=0.25,b=0.18},local_to_world(anchor_pid,0,19.05,CARD_Y),{3.0,0.08,1.25},seat_rotation(anchor_pid),
      {locked=true,interactable=false,label="+--------------------------+\n|   LOJA DE TERRENOS       |\n|   SEM OFERTAS            |\n+--------------------------+",font_size=34})
  end
end

function TBDB_UI_Refresh()
  if not TBDB_G then return end
  local found=find_visuals()
  local used={}
  for _,pid in ipairs(TBDB_G.ordem or {}) do
    local P=TBDB_G.players[pid]
    if P then
      marker_set(found,used,pid)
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
  for key,obj in pairs(found) do
    if not used[key] then
      local held=false
      pcall(function() held=obj.held_by_color~=nil and obj.held_by_color~="" end)
      if not held then pcall(function() destroyObject(obj) end) end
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
    "Terrenos ativos "..tostring(((P.terrain_slots and P.terrain_slots[1]) and 1 or 0)+((P.terrain_slots and P.terrain_slots[2]) and 1 or 0)+((P.terrain_slots and P.terrain_slots[3]) and 1 or 0)).."/3 | Inventário "..#(P.terrain_inventory or {}).." | Loja "..#(TBDB_G.terrain_shop or {}),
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
    local active=0
    for i=1,3 do if P.terrain_slots and P.terrain_slots[i] then active=active+1 end end
    local terrain_lines={"LOJA: "..#(TBDB_G.terrain_shop or {}),"INVENTARIO: "..#(P.terrain_inventory or {}),"ESPAÇOS ATIVOS: "..active.."/3"}
    for i=1,3 do terrain_lines[#terrain_lines+1]=i..": "..(P.terrain_slots and P.terrain_slots[i] and P.terrain_slots[i].nome or "vazio") end
    pcall(function() UI.setValue("tbdb_terrain_summary",table.concat(terrain_lines,"\n")) end)
  end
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
    local assets_ready=valid_asset_url(assets.face) and valid_asset_url(assets.back)
    if active and assets_ready then
      pcall(function() UI.hide("tbdb_setup_panel") end)
      pcall(function() UI.show("tbdb_hud_panel") end)
      pcall(function() UI.hide("tbdb_terrain_panel") end)
      TBDB_UI_Sync(TBDB_G.ordem[1])
    else
      pcall(function() UI.hide("tbdb_hud_panel") end)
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
  elseif id=="tbdb_terrain_unequip1" then return TBDB.unequip_terrain_slot(TBDB_G,pid,1)
  elseif id=="tbdb_terrain_unequip2" then return TBDB.unequip_terrain_slot(TBDB_G,pid,2)
  elseif id=="tbdb_terrain_unequip3" then return TBDB.unequip_terrain_slot(TBDB_G,pid,3)
  elseif id=="tbdb_open_terrain" then
    pcall(function() UI.hide("tbdb_hud_panel") end)
    pcall(function() UI.show("tbdb_terrain_panel") end)
    return true
  elseif id=="tbdb_open_assets" then
    TBDB_G.card_assets=TBDB_G.card_assets or {face="",back=""}
    pcall(function() UI.setValue("tbdb_face_url",TBDB_G.card_assets.face or "") end)
    pcall(function() UI.setValue("tbdb_back_url",TBDB_G.card_assets.back or "") end)
    pcall(function() UI.hide("tbdb_hud_panel") end)
    pcall(function() UI.hide("tbdb_terrain_panel") end)
    pcall(function() UI.show("tbdb_setup_panel") end)
    pcall(function() UI.setValue("tbdb_setup_status","Partida preservada. Atualize a URL da folha se necessário e clique em APLICAR VISUAIS À PARTIDA.") end)
    pcall(function() UI.setValue("tbdb_start","APLICAR VISUAIS À PARTIDA") end)
    return true
  elseif id=="tbdb_terrain_back" then
    pcall(function() UI.hide("tbdb_terrain_panel") end)
    pcall(function() UI.show("tbdb_hud_panel") end)
    return true
  elseif id=="tbdb_start" then
    TBDB_G.card_assets=TBDB_G.card_assets or {face="",back=""}
    -- InputField values are captured in TBDB_UI_AssetChanged (onEndEdit).
    -- Do not depend on UI.getValue for InputField contents.
    TBDB_G.card_assets.face=tostring(TBDB_G.card_assets.face or "")
    TBDB_G.card_assets.back=tostring(TBDB_G.card_assets.back or "")
    if not valid_asset_url(TBDB_G.card_assets.face) then
      return nil,"Falta a URL da folha de faces. Importe TBDb_CardFaces_10x10.png e cole a URL no campo correspondente."
    end
    if not valid_asset_url(TBDB_G.card_assets.back) then
      return nil,"Falta a URL do verso. Importe TBDb_CardBack.png e cole a URL no campo correspondente."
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
  local position=obj.getPosition()
  local lx,lz=world_to_seat(pid,position)

  if kind=="CARD" then
    local card=selected_hand(P,tonumber(uid))
    if not card then return nil,"carta não está mais na mão" end
    TBDB.select_hand_card(TBDB_G,pid,tonumber(uid))

    -- Zonas específicas de recursos e deckbuilding.
    if lx>=7.15 and lz>=0.0 and lz<=2.45 then
      return TBDB.discard_selected(TBDB_G,pid)
    elseif lx<=-7.15 and lz>=0.0 and lz<=2.45 then
      return TBDB.evolve_selected(TBDB_G,pid)
    elseif lx<=-7.15 and lz>=2.70 and lz<=4.25 then
      return TBDB.use_resource(TBDB_G,pid,"coin")
    elseif lx<=-7.15 and lz>=4.45 and lz<=6.10 then
      return TBDB.use_resource(TBDB_G,pid,"draw")
    elseif lx>=7.15 and lz>=2.70 and lz<=4.25 then
      return TBDB.use_resource(TBDB_G,pid,"skull")
    elseif lx>=7.15 and lz>=4.45 and lz<=6.10 then
      return TBDB.use_resource(TBDB_G,pid,"military_damage")
    elseif math.abs(lx)<=10.0 and lz>=8.25 and lz<=10.20 then
      local house=math.floor((lx-TRACK_FIRST_X)/TRACK_STEP_X+0.5)+1
      if house<1 then house=1 end
      if house>(TBDB_G.trail_len or 20) then house=TBDB_G.trail_len or 20 end
      return TBDB.play_selected_trail(TBDB_G,pid,house)
    elseif math.abs(lx)<=6.95 and lz>=3.85 and lz<=7.55 then
      return TBDB.play_selected(TBDB_G,pid)
    end
    P.selected=nil
    return nil,"Solte a carta em Campo, Descartar, Evoluir, uma zona de Recurso ou numa casa da Trilha."
  elseif kind=="MARKET" then
    TBDB.select_market_card(TBDB_G,pid,tonumber(uid))
    if lx>=7.15 and lz>=11.70 and lz<=14.00 then
      return TBDB.buy_selected(TBDB_G,pid)
    elseif lx>=7.15 and lz>=14.10 and lz<=16.60 then
      return TBDB.remove_selected_market(TBDB_G,pid)
    end
    P.selected=nil
    return nil,"Solte a carta da loja em Comprar ou Remover do meio."
  end
  return nil,"Esta peça não aceita arraste." 
end

function onObjectDrop(player_color,obj)
  if not obj or not TBDB_G or not TBDB_G.players then return end
  local memo=get_memo(obj)
  if memo=="" then return end
  local kind=string.match(memo,"^(%w+)|")
  if kind~="CARD" and kind~="HAND" and kind~="MARKET" and kind~="MAPSHOP" and kind~="MAPINV" then return end
  local pid=player_color or "White"
  local P=TBDB_G.players[pid]
  if not P then return end
  local position=obj.getPosition()
  local lx,lz=world_to_seat(pid,position)
  local ok,err
  if kind=="MAPSHOP" then
    local uid=tonumber(string.match(memo,"^MAPSHOP|(%d+)$"))
    if uid then
      TBDB.select_map_shop_card(TBDB_G,pid,uid)
      if lx>=7.0 and lz>=15.0 and lz<=17.2 then ok,err=TBDB.buy_selected_map(TBDB_G,pid)
      elseif lx>=7.0 and lz>17.2 and lz<=19.2 then ok,err=TBDB.remove_selected_map_shop(TBDB_G,pid)
      else ok=nil; err="Solte o mapa em COMPRAR MAPA ou REMOVER MAPA." end
    end
  elseif kind=="MAPINV" then
    local owner,uid=string.match(memo,"^MAPINV|([^|]+)|(%d+)$")
    if owner~=pid then ok=nil; err="Este mapa pertence a "..tostring(owner)
    else
      local uidn=tonumber(uid)
      if lx>=-4.55 and lx<=-2.55 and lz>=-3.35 and lz<=-0.90 then ok,err=TBDB.equip_selected_map(TBDB_G,pid,uidn)
      else ok=nil; err="Solte o mapa no ESPAÇO DE MAPA 2." end
    end
  else
    local ok2,result,err2=pcall(function() return action_for_drop(pid,memo,obj) end)
    if not ok2 then ok=nil; err=tostring(result)
    else ok,err=result,err2 end
  end
  if ok==nil and err then message_error(err,pid) end
  flush_log()
  TBDB_UI_Sync(pid)
end

function onObjectPickUp(player_color,obj)
  if not obj or not TBDB_G then return end
  local memo=get_memo(obj)
  if string.sub(memo,1,5)=="CARD|" or string.sub(memo,1,5)=="HAND|" or string.sub(memo,1,7)=="MARKET|" or string.sub(memo,1,8)=="MAPSHOP|" or string.sub(memo,1,7)=="MAPINV|" then
    -- A carta continua sendo objeto 3D; sua zona é resolvida somente ao soltar.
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
  state.trail_len = tonumber(state.trail_len) or 20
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
  return state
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
end

function onSave()
  local ok, encoded = pcall(function() return JSON.encode(TBDB_G or TBDB.new_game()) end)
  if ok and type(encoded) == "string" then return encoded end
  printToAll("TBDb: não foi possível salvar o estado: " .. tostring(encoded), {1, 0.35, 0.25})
  return ""
end

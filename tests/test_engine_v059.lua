dofile('/mnt/data/tbdb_review/Global_TBDb_normal_v0.5.8.lua')

local function assert_eq(a,b,msg)
  if a ~= b then error((msg or 'assert failed') .. ': expected ' .. tostring(b) .. ', got ' .. tostring(a)) end
end

local G=TBDB.new_game()
TBDB.add_player(G,'White')
local P=G.players.White
local soldier=assert(TBDB.play_tower(G,'White','Soldier lv1'))
local speed=assert(TBDB.spawn_enemy(G,'White','Speed'))
assert_eq(speed.hp,3,'Speed initial HP')
assert(TBDB.resolve_damage(G,'White'))
assert_eq(speed.hp,0,'Soldier must kill Speed (4 damage > 3 HP)')
assert_eq(#P.trilha,0,'dead Speed removed from track')
assert_eq(P.abates,1,'kill count')
local saw_kill=false
for _,line in ipairs(G.saida) do if string.find(line,'Speed eliminado',1,true) then saw_kill=true end end
assert(saw_kill,'combat log should report Speed eliminated')

-- Non-lethal damage updates HP in the authoritative game state.
local G2=TBDB.new_game()
TBDB.add_player(G2,'White')
local P2=G2.players.White
assert(TBDB.play_tower(G2,'White','Soldier lv1'))
local slow=assert(TBDB.spawn_enemy(G2,'White','Slow'))
assert_eq(slow.hp,16,'Slow initial HP')
assert(TBDB.resolve_damage(G2,'White'))
assert_eq(slow.hp,4,'Slow should retain 4 HP after three 4-damage attacks')
assert_eq(#P2.trilha,1,'surviving Slow remains on track')

-- Terrain listing, purchase, inventory, equipment, passive income, return.
local G3=TBDB.new_game()
TBDB.add_player(G3,'White')
local P3=G3.players.White
P3.coins=50
local offer=assert(TBDB.add_terrain_offer(G3,'Lote Central',20,3,'Renda administrativa de 3 moedas.'))
assert(TBDB.select_terrain_shop_card(G3,'White',offer.uid))
assert(TBDB.buy_selected_terrain(G3,'White'))
assert_eq(P3.coins,30,'terrain purchase balance')
assert_eq(#P3.terrain_inventory,1,'terrain inventory count')
local owned=P3.terrain_inventory[1]
assert(TBDB.select_terrain_inventory(G3,'White',owned.uid))
assert(TBDB.equip_selected_terrain(G3,'White'))
assert_eq(P3.terrain_slots[1].nome,'Lote Central','first free terrain slot')
assert_eq(#P3.terrain_inventory,0,'terrain removed from inventory when equipped')
assert_eq(TBDB.generate_coins(G3,'White'),3,'terrain passive income')
assert_eq(P3.coins,33,'terrain passive income balance')
assert(TBDB.close_finance(G3,'White'))
assert_eq(P3.coins,0,'finance close resets unspent coins')
assert(not TBDB.close_finance(G3,'White'),'second finance close must be rejected')
assert(TBDB.unequip_terrain_slot(G3,'White',1))
assert_eq(#P3.terrain_inventory,1,'unequipped terrain returns to inventory')
assert_eq(P3.terrain_slots[1],nil,'terrain slot cleared')

print('ENGINE PASS')
print('Soldier lv1 vs Speed: 4 damage kills 3 HP in one hit; this is correct, not a missing HP subtraction.')
print('Soldier lv1 vs Slow: 16 HP -> 4 HP; damage persists.')
print('Terrain: add, select, purchase, inventory, equip, income, finance close, unequip PASS.')
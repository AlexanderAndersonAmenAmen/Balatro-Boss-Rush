JH = JH or {}
assert(SMODS.load_file('lib/config.lua'))()
assert(SMODS.load_file('lib/cardarea_safety.lua'))()
assert(SMODS.load_file('lib/selection.lua'))()
assert(SMODS.load_file('lib/modded_bosses.lua'))()
assert(SMODS.load_file('lib/collection_order.lua'))()
assert(SMODS.load_file('lib/boss_config.lua'))()
assert(SMODS.load_file('lib/blind_slots.lua'))()
assert(SMODS.load_file('lib/components.lua'))()
assert(SMODS.load_file('lib/serpent.lua'))()
assert(SMODS.load_file('lib/crimson.lua'))()
assert(SMODS.load_file('lib/stack.lua'))()
assert(SMODS.load_file('lib/tooltip.lua'))()
assert(SMODS.load_file('lib/run_setup.lua'))()
assert(SMODS.load_file('lib/multiplayer.lua'))()
assert(SMODS.load_file('lib/rerolls.lua'))()

SMODS.current_mod.calculate = function(self, context)
    if context then JH.calculate_modded(context) end
    if context and context.drawing_cards then
        return JH.calculate_draw(context)
    end
end

-- Steamodded checks this even when a native boss calls Card:set_debuff(false).
-- This composes with Crimson Heart, Perishable and other mods' debuff sources.
SMODS.current_mod.set_debuff = function(card)
    if JH.crimson_debuff(card) then return true end
    if JH.modded_card_debuff(G and G.GAME and G.GAME.blind, card) then return true end
end

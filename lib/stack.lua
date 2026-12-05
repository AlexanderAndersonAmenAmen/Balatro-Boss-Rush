JH = JH or {}

local VANILLA_COMPONENT = {
    bl_hook = 'bl_hook_the_hook', bl_ox = 'bl_hook_the_ox',
    bl_house = 'bl_hook_the_house', bl_wall = 'bl_hook_the_wall',
    bl_wheel = 'bl_hook_the_wheel', bl_arm = 'bl_hook_the_arm',
    bl_club = 'bl_hook_the_club', bl_fish = 'bl_hook_the_fish',
    bl_psychic = 'bl_hook_the_psychic', bl_goad = 'bl_hook_the_goad',
    bl_window = 'bl_hook_the_window', bl_manacle = 'bl_hook_the_manacle',
    bl_eye = 'bl_hook_the_eye', bl_mouth = 'bl_hook_the_mouth',
    bl_plant = 'bl_hook_the_plant', bl_serpent = 'bl_hook_the_serpent',
    bl_pillar = 'bl_hook_the_pillar', bl_needle = 'bl_hook_the_needle',
    bl_head = 'bl_hook_the_head', bl_mark = 'bl_hook_the_mark',
    bl_flint = 'bl_hook_the_flint', bl_water = 'bl_hook_the_water',
    bl_tooth = 'bl_hook_the_tooth',
}

local function current_stack(blind)
    if not (G and G.GAME and G.GAME.blind == blind and blind
        and blind.jh_active and (not blind.disabled or blind.jh_base_disabled)
        and JH.is_stacking_blind(blind)) then return nil end
    return blind.jh_active
end

local function contains(blind, key)
    local stack = current_stack(blind)
    if not stack then return false end
    for _, value in ipairs(stack) do
        if value == key then return true end
    end
    return false
end

local function for_components(blind, fn)
    local stack = current_stack(blind)
    if not stack then return end
    for _, key in ipairs(stack) do
        local component = JH.DEVIL_BOSSES[VANILLA_COMPONENT[key]]
        if component then fn(component, key) end
    end
end

local function component_debuff(component, blind, card)
    if not (component and card) then return false end
    local debuff = component.debuff
    if debuff then
        if debuff.suit and card.is_suit and card:is_suit(debuff.suit, true) then return true end
        if debuff.is_face and card.is_face and card:is_face(true) then return true end
        if debuff.value and card.base and card.base.value == debuff.value then return true end
        if debuff.nominal and card.base and card.base.nominal == debuff.nominal then return true end
    end
    if component.calculate then
        local output = component:calculate(blind, {debuff_card = card, debuff_source = blind})
        return output == true or (type(output) == 'table' and output.debuff == true)
    end
    return false
end

local function refresh_cards(blind)
    if not (G and blind and G.playing_cards) then return end
    for _, card in ipairs(G.playing_cards) do blind:debuff_card(card) end
    for _, card in ipairs(G.jokers and G.jokers.cards or {}) do blind:debuff_card(card) end
end

local function cleanup(blind, defeated)
    local stack = blind and blind.jh_active
    if not stack then return end
    if JH.clear_live_boss_tooltip then JH.clear_live_boss_tooltip(blind) end
    blind.jh_active = nil
    blind.jh_virtual_boss = nil
    local state = blind.jh_effects or {}
    for _, key in ipairs(stack) do
        local component = JH.DEVIL_BOSSES[VANILLA_COMPONENT[key]]
        if component and component.calculate and key ~= 'bl_wall' then
            component:calculate(blind, defeated and {blind_defeated = true} or {blind_disabled = true})
        end
        if component and component.disable then component:disable() end
    end
    if state.score_multiplier and state.score_multiplier ~= 1 and not defeated then
        blind.chips = blind.chips / state.score_multiplier
        blind.chip_text = number_format(blind.chips)
    end
    if state.acorn and G and G.jokers then
        for _, joker in ipairs(G.jokers.cards or {}) do
            if joker.facing == 'back' then joker:flip() end
        end
    end
    if state.bell and G and G.playing_cards then
        for _, card in ipairs(G.playing_cards) do
            if card.ability then card.ability.forced_selection = nil end
        end
    end
    if state.crimson and G and G.jokers then
        JH.clear_crimson(blind)
    end
    if G and G.GAME and state.modified_draw_key and SMODS and SMODS.Blinds
        and SMODS.Blinds.modifies_draw then
        SMODS.Blinds.modifies_draw[state.modified_draw_key] = state.previous_modifies_draw
    end
    blind.jh_effects = nil
    blind.jh_stack_ante = nil
    blind.jh_stack_slot = nil
    blind.jh_base_disabled = nil
    JH.finish_modded(blind)
end

local function start(blind, already_loaded, saved_state)
    if not (G and G.GAME and JH.is_stacking_blind(blind)
        and blind.config and blind.config.blind and blind.config.blind.key) then return end
    local ante = saved_state and saved_state.encounter_ante or JH.ante()
    local base = blind.config.blind.key
    if blind.jh_active and blind.jh_stack_ante == ante and blind.jh_base == base then return end
    if blind.jh_active then cleanup(blind, true) end
    local current_key, virtual = JH.encounter_current_effect(blind)
    if saved_state and JH.is_boss_choice(saved_state.virtual_boss) and virtual then
        current_key = saved_state.virtual_boss
        G.GAME.jh_mp_boss_by_ante = G.GAME.jh_mp_boss_by_ante or {}
        local slot = saved_state.encounter_slot or G.GAME.blind_on_deck
        local cache_key = tostring(ante) .. (JH.option('all_blinds_are_bosses')
            and slot ~= 'Boss' and ':' .. tostring(slot) or '')
        G.GAME.jh_mp_boss_by_ante[cache_key] = current_key
    end
    local stack = JH.stacked_keys_for_boss(current_key or base)
    if virtual and JH.is_boss_choice(current_key) then
        -- Nemesis has no native boss ability, so include the current Ante's
        -- chosen effect among the components, without making it permanent.
        stack[#stack + 1] = current_key
    end
    blind.jh_virtual_boss = virtual and current_key or nil
    blind.jh_active = stack
    blind.jh_stack_ante = ante
    blind.jh_stack_slot = saved_state and saved_state.encounter_slot or G.GAME.blind_on_deck
    blind.jh_base = base
    blind.jh_base_disabled = saved_state and saved_state.base_disabled == true or false
    blind.jh_effects = {score_multiplier = 1}
    local state = blind.jh_effects
    saved_state = type(saved_state) == 'table' and saved_state or {}
    JH.start_modded(blind, saved_state.modded_state, already_loaded)
    if #stack == 0 or (blind.disabled and not blind.jh_base_disabled) then return end

    for _, key in ipairs(stack) do
        local component = JH.DEVIL_BOSSES[VANILLA_COMPONENT[key]]
        if component then
            if not already_loaded and component.set_blind then component:set_blind() end
            if not already_loaded and component.calculate then
                component:calculate(blind, {setting_blind = true})
            end
        end
        if key == 'bl_wall' then state.score_multiplier = state.score_multiplier * 4 end
        if key == 'bl_final_vessel' then state.score_multiplier = state.score_multiplier * 6 end
        if key == 'bl_final_leaf' then
            state.leaf = true
            state.leaf_disabled = saved_state.leaf_disabled == true
                or G.GAME.jh_leaf_sold_encounter == tostring(ante) .. ':' .. tostring(blind.jh_stack_slot)
                or (not JH.option('all_blinds_are_bosses') and G.GAME.jh_leaf_sold_ante == ante)
        end
        if key == 'bl_final_bell' then state.bell = true end
        if key == 'bl_final_heart' then
            state.crimson = true
            state.crimson_ready = saved_state.crimson_ready ~= false
        end
        if key == 'bl_final_acorn' then state.acorn = true end
    end
    if already_loaded then
        JH.restore_crimson(blind, saved_state)
        -- Steamodded serializes the physical Blind, not arbitrary state on the
        -- components from Handsome Devils. Restore these explicitly: without
        -- this, The Eye could attempt to index an uninitialized hand table.
        for _, key in ipairs(stack) do
            local component = JH.DEVIL_BOSSES[VANILLA_COMPONENT[key]]
            if component then
                if key == 'bl_eye' then
                    component.hands = type(saved_state.eye_hands) == 'table'
                        and saved_state.eye_hands or {}
                elseif key == 'bl_mouth' then
                    component.only_hand = saved_state.mouth_only
                elseif key == 'bl_fish' then
                    component.prepped = saved_state.fish_prepped == true
                    component.cards_to_flip = tonumber(saved_state.fish_cards_to_flip) or 0
                elseif key == 'bl_manacle' then
                    -- Hand size already contains the original penalty on load.
                    component.handsize_penalty_applied = true
                elseif key == 'bl_water' then
                    component.discards_sub = tonumber(saved_state.discards_sub)
                        or ((G.GAME.round_resets and G.GAME.round_resets.discards) or 0)
                elseif key == 'bl_needle' then
                    component.hands_sub = tonumber(saved_state.hands_sub)
                        or math.max(0, ((G.GAME.round_resets and G.GAME.round_resets.hands) or 1) - 1)
                    component.hands_restored = saved_state.hands_restored == true
                end
            end
        end
    end
    if not already_loaded and state.score_multiplier ~= 1 then
        blind.chips = blind.chips * state.score_multiplier
        blind.chip_text = number_format(blind.chips)
    end
    if not already_loaded and state.acorn and G.jokers and #G.jokers.cards > 0 then
        G.jokers:unhighlight_all()
        for _, card in ipairs(G.jokers.cards) do card:flip() end
        if #G.jokers.cards > 1 then G.jokers:shuffle('jh_acorn_' .. ante) end
    end
    local needs_draw = contains(blind, 'bl_fish') or contains(blind, 'bl_serpent')
    if needs_draw and SMODS and SMODS.Blinds and SMODS.Blinds.modifies_draw then
        state.modified_draw_key = base
        state.previous_modifies_draw = SMODS.Blinds.modifies_draw[base]
        SMODS.Blinds.modifies_draw[base] = true
    end
    -- Cards and area limits were serialized together. Recalculating Joker
    -- debuffs while rebuilding the blind replays add/remove-to-deck bonuses.
    if not already_loaded then refresh_cards(blind) end
end


local old_set_blind = Blind.set_blind
function Blind:set_blind(blind, reset, silent, ...)
    if blind and self.jh_active then cleanup(self, true) end
    local result = old_set_blind(self, blind, reset, silent, ...)
    if blind then
        self.jh_encounter_ante = JH.ante()
        self.jh_encounter_slot = G.GAME.blind_on_deck
    end
    if blind then start(self, false) end
    if blind and not reset then JH.record_encounter(self) end
    if blind and self.jh_active and G and G.HUD_blind and G.HUD_blind.recalculate then
        G.HUD_blind:recalculate(false)
    end
    if blind and JH.attach_live_boss_tooltip then JH.attach_live_boss_tooltip(self) end
    return result
end

local old_debuff_card = Blind.debuff_card
function Blind:debuff_card(card, from_blind, ...)
    local result = old_debuff_card(self, card, from_blind, ...)
    if JH.crimson_debuff(card) then card:set_debuff(true) end
    if card and JH.modded_card_debuff(self, card) then card:set_debuff(true) end
    if not current_stack(self) or not card then return result end
    if G and G.jokers and card.area == G.jokers then return result end
    if self.jh_effects and self.jh_effects.leaf and not self.jh_effects.leaf_disabled then
        card:set_debuff(true)
        return result
    end
    for_components(self, function(component)
        if component_debuff(component, self, card) then card:set_debuff(true) end
    end)
    return result
end

local old_debuff_hand = Blind.debuff_hand
function Blind:debuff_hand(cards, hand, handname, check, ...)
    local vanilla = old_debuff_hand(self, cards, hand, handname, check, ...)
    if JH.modded_debuff_hand(self, cards, check) then
        self.triggered = true
        vanilla = true
    end
    if not current_stack(self) then return vanilla end
    local additional = false
    for_components(self, function(component)
        if component.debuff then
            local d = component.debuff
            if (d.hand and hand and hand[d.hand] and next(hand[d.hand]))
                or (d.h_size_ge and #cards < d.h_size_ge)
                or (d.h_size_le and #cards > d.h_size_le) then additional = true end
        end
        if component.calculate then
            local value = component:calculate(self, {
                debuff_hand = true, full_hand = cards, poker_hands = hand,
                scoring_name = handname, check = check
            })
            if value == true or (type(value) == 'table' and value.debuff) then
                additional = true
            end
        end
    end)
    if additional then self.triggered = true end
    return vanilla or additional
end

local old_modify_hand = Blind.modify_hand
function Blind:modify_hand(cards, poker_hands, text, mult, chips, ...)
    local changed_mult, changed_chips, modified = old_modify_hand(self, cards, poker_hands, text, mult, chips, ...)
    if contains(self, 'bl_flint') then
        changed_mult = math.max(math.floor(changed_mult * 0.5 + 0.5), 1)
        changed_chips = math.max(math.floor(changed_chips * 0.5 + 0.5), 0)
        self.triggered = true
        modified = true
    end
    return changed_mult, changed_chips, modified
end

local old_press_play = Blind.press_play
function Blind:press_play(...)
    local result = old_press_play(self, ...)
    JH.modded_press_play(self)
    for_components(self, function(component)
        if component.calculate then component:calculate(self, {press_play = true}) end
    end)
    local state = self.jh_effects
    if current_stack(self) and state and state.crimson then state.crimson_ready = true end
    return result
end

local old_stay_flipped = Blind.stay_flipped
function Blind:stay_flipped(area, card, ...)
    if old_stay_flipped(self, area, card, ...) then return true end
    if not current_stack(self) then return false end
    local result = false
    for_components(self, function(component)
        if component.calculate then
            local value = component:calculate(self, {stay_flipped = true, to_area = area, other_card = card})
            if value == true or (type(value) == 'table' and value.stay_flipped) then
                result = true
            end
        end
    end)
    return result
end

function JH.calculate_draw(context)
    local blind = G and G.GAME and G.GAME.blind
    if not current_stack(blind) then return nil end
    local amount, fish_component = nil, nil
    for_components(blind, function(component, key)
        if key == 'bl_fish' then
            fish_component = component
        elseif component.calculate then
            local result = component:calculate(blind, context)
            if type(result) == 'table' and type(result.cards_to_draw) == 'number' then
                amount = result.cards_to_draw
            end
        end
    end)
    -- The Fish must count the cards ACTUALLY dealt. In a Fish + Serpent
    -- stack, The Serpent changes the draw count before the Fish flips it.
    if fish_component and fish_component.calculate then
        local effective = amount or context.amount or 0
        if blind.config and blind.config.blind
            and (blind.config.blind.key == 'bl_serpent' or blind.jh_virtual_boss == 'bl_serpent')
            and G.GAME.current_round
            and ((G.GAME.current_round.hands_played or 0) ~= 0
                or (G.GAME.current_round.discards_used or 0) ~= 0) then
            effective = JH.serpent_hand_space(3)
        end
        fish_component:calculate(blind, {drawing_cards = true, amount = effective})
    end
    return amount and {cards_to_draw = amount} or nil
end

local old_drawn_to_hand = Blind.drawn_to_hand
function Blind:drawn_to_hand(...)
    local result = old_drawn_to_hand(self, ...)
    JH.modded_drawn_to_hand(self)
    local state = self.jh_effects
    if not (current_stack(self) and state and G and G.hand) then return result end
    if state.bell then
        local has_forced = false
        for _, card in ipairs(G.hand.cards) do
            if card.ability and card.ability.forced_selection then has_forced = true break end
        end
        if not has_forced and #G.hand.cards > 0 then
            local forced = pseudorandom_element(G.hand.cards, pseudoseed('jh_bell'))
            if forced then
                forced.ability.forced_selection = true
                G.hand:unhighlight_all()
                G.hand:add_to_highlighted(forced)
            end
        end
    end
    JH.rotate_crimson(self)
    if state.crimson then state.crimson_ready = false end
    return result
end

local old_disable = Blind.disable
function Blind:disable(...)
    -- Vanilla Luchador calls :disable() synchronously from selling_self.
    -- Keep the Blind marked disabled so its native boss no longer executes,
    -- but preserve and operate our independent permanent effects.
    if self.jh_active and JH.luchador_selling and not self.jh_base_disabled then
        local state = self.jh_effects
        self.jh_base_disabled = true
        local result = old_disable(self, ...)
        -- Disabling a native boss can reset playing-card debuffs: put back the
        -- inherited ones, as well as all stacked special state.
        if state and self.jh_effects == state then refresh_cards(self) end
        return result
    end
    -- A subsequent native disable (e.g. Verdant Leaf's own automatic sale
    -- reaction) must not erase a stack kept alive by Luchador.
    if self.jh_active and self.jh_base_disabled then return end
    if self.jh_active then cleanup(self, false) end
    return old_disable(self, ...)
end

local old_defeat = Blind.defeat
function Blind:defeat(...)
    JH.record_defeated_boss(self)
    if self.jh_active then cleanup(self, true) end
    return old_defeat(self, ...)
end

local old_save = Blind.save
if old_save then
    function Blind:save(...)
        local data = old_save(self, ...)
        if type(data) ~= 'table' then return data end
        -- A disabled boss still counts as defeated, including after reload.
        data.jh_encounter_ante = self.jh_encounter_ante
        data.jh_encounter_slot = self.jh_encounter_slot
        if not self.jh_active then return data end
        local state = self.jh_effects or {}
        local eye = JH.DEVIL_BOSSES.bl_hook_the_eye
        local mouth = JH.DEVIL_BOSSES.bl_hook_the_mouth
        local fish = JH.DEVIL_BOSSES.bl_hook_the_fish
        local needle = JH.DEVIL_BOSSES.bl_hook_the_needle
        local water = JH.DEVIL_BOSSES.bl_hook_the_water
        local crimson_chosen = {}
        for i, card in ipairs(G.jokers and G.jokers.cards or {}) do
            crimson_chosen[i] = card.ability and card.ability.jh_crimson_chosen == true or false
        end
        data.jh_stack_state = {
            crimson_chosen = crimson_chosen,
            modded_state = self.jh_modded_state,
            encounter_ante = self.jh_stack_ante,
            encounter_slot = self.jh_stack_slot,
            base_disabled = self.jh_base_disabled == true,
            virtual_boss = self.jh_virtual_boss,
            leaf_disabled = state.leaf_disabled or false,
            crimson_ready = state.crimson_ready,
            eye_hands = eye and eye.hands,
            mouth_only = mouth and mouth.only_hand,
            fish_prepped = fish and fish.prepped,
            fish_cards_to_flip = fish and fish.cards_to_flip,
            hands_sub = needle and needle.hands_sub,
            hands_restored = needle and needle.hands_restored,
            discards_sub = water and water.discards_sub,
        }
        return data
    end
end

local old_load = Blind.load
function Blind:load(data, ...)
    local result = old_load(self, data, ...)
    self.jh_encounter_ante = data and data.jh_encounter_ante or JH.ante()
    self.jh_encounter_slot = data and data.jh_encounter_slot or G.GAME.blind_on_deck
    if JH.is_stacking_blind(self) then
        start(self, true, data and data.jh_stack_state)
        JH.record_encounter(self)
        if JH.attach_live_boss_tooltip then JH.attach_live_boss_tooltip(self) end
    end
    return result
end

-- Distinguish a sold Luchador from an ordinary Boss disable. The real
-- Joker calls Blind:disable from Card:calculate_joker(selling_self), before
-- Card:sell_card returns, so a synchronous flag accurately scopes it.
if Card and Card.calculate_joker then
    local old_calculate_joker = Card.calculate_joker
    function Card:calculate_joker(context, ...)
        if not (context and context.selling_self
            and self.ability
            and (self.ability.name == 'Luchador'
                or (self.config and self.config.center and self.config.center.key == 'j_luchador')))
        then
            return old_calculate_joker(self, context, ...)
        end
        local prior = JH.luchador_selling
        JH.luchador_selling = true
        local result = old_calculate_joker(self, context, ...)
        JH.luchador_selling = prior
        return result
    end
end

if Card and Card.sell_card then
    local old_sell_card = Card.sell_card
    function Card:sell_card(...)
        local blind = G and G.GAME and G.GAME.blind
        local was_stacked_leaf = blind and current_stack(blind) and
            blind.jh_effects and blind.jh_effects.leaf and not blind.jh_effects.leaf_disabled
            and G and G.jokers and self.area == G.jokers
        local result = old_sell_card(self, ...)
        if was_stacked_leaf and blind and blind.jh_effects
            and (not blind.disabled or blind.jh_base_disabled) then
            blind.jh_effects.leaf_disabled = true
            G.GAME.jh_leaf_sold_ante = JH.ante()
            G.GAME.jh_leaf_sold_encounter = tostring(blind.jh_stack_ante)
                .. ':' .. tostring(blind.jh_stack_slot)
            refresh_cards(blind)
        end
        return result
    end
end

function JH.preview_score(blind_type, amount)
    if not (G and G.GAME) or (blind_type ~= 'Boss'
        and not JH.option('all_blinds_are_bosses') and not JH.option('stack_on_all_blinds')
        and not JH.pvp_slot(blind_type)) then return amount end
    local choices = G.GAME.round_resets and G.GAME.round_resets.blind_choices
    local base = choices and choices[blind_type]
    for _, key in ipairs(JH.stacked_keys_for_boss(base)) do
        if key == 'bl_wall' then amount = amount * 4 end
        if key == 'bl_final_vessel' then amount = amount * 6 end
    end
    return amount
end

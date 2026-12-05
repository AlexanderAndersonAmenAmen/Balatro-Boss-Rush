-- Independent stack-aware implementations of the credited boss concepts.
-- Ten upstream animated sprites are bundled; see CREDITS.md and third_party/.
JH = JH or {}
JH.MODDED_BOSSES = {}
JH.MODDED_BOSS_KEYS = {}

-- A finite no-repeat pool must have an honest terminal state.
-- This center contributes no new permanent effect.
SMODS.Blind({
    key = 'exhausted', name = 'Void', discovered = true,
    boss = {min = 1}, mult = 2, dollars = 5, pos = {x=0,y=10},
    prefix_config = {atlas = false}, atlas = 'jh_bosses',
    boss_colour = HEX('374244'),
    loc_txt = {name='Void', text={
        'No Boss Blinds left'}},
    in_pool = function() return false end,
})

local definitions = {
    {key = 'cadaver', name = 'The Cadaver', min = 2, colour = 'a132d5', source = 'Bunco',
        text = {'Played hand must', 'include a face card'}},
    {key = 'box', name = 'The Box', min = 2, colour = '883a3b', source = 'Cryptid',
        text = {'Common Jokers', 'are debuffed'}},
    {key = 'windmill', name = 'The Windmill', min = 4, colour = 'f70000', source = 'Cryptid',
        text = {'Uncommon Jokers', 'are debuffed'}},
    {key = 'striker', name = 'The Striker', min = 4, colour = '505e5c', source = 'Cryptid',
        text = {'Rare Jokers', 'are debuffed'}},
    {key = 'shackle', name = 'The Shackle', min = 1, colour = '010466', source = 'Cryptid',
        text = {'Negative Jokers', 'are debuffed'}},
    {key = 'paling', name = 'The Paling', min = 3, colour = '45d368', source = 'Bunco',
        text = {'Pay $1 for each', 'card discarded'}},
    {key = 'tine', name = 'The Tine', min = 2, colour = 'e36cbe', source = 'Bunco',
        text = {'Cards ranked #1#', 'are debuffed'}},
    {key = 'wind', name = 'The Wind', min = 6, colour = 'a6cdef', source = 'Bunco',
        text = {'Debuffs the Joker', 'in the leftmost slot'}},
    {key = 'knoll', name = 'The Knoll', min = 4, colour = '6d8f2d', source = 'Bunco',
        text = {'With more than $5,', 'the opening draw is debuffed'}},
    {key = 'bulwark', name = 'The Bulwark', min = 2, colour = '672f69', source = 'Bunco',
        text = {'Playing #1# discards', 'all cards left in hand'}},
}

local function current_blind()
    return G and G.GAME and G.GAME.blind
end

function JH.modded_effect_active(blind, short_key)
    if not (blind and G and G.GAME and JH.option('modded_bosses') and JH.boss_enabled(short_key))
        or blind.jh_modded_finished then return false end
    local key = 'bl_jh_' .. short_key
    local base = blind.config and blind.config.blind and blind.config.blind.key
    if base == key and not blind.disabled and not blind.jh_base_disabled then return true end
    if blind.disabled and not blind.jh_base_disabled then return false end
    for _, stacked in ipairs(blind.jh_active or {}) do
        if stacked == key then return true end
    end
    return false
end

local function non_stone(card)
    return card and not (card.ability and card.ability.effect == 'Stone Card')
        and not (SMODS.has_no_rank and SMODS.has_no_rank(card))
end

-- Scoring-card ranks are counted once per hand, never once per retrigger.
function JH.most_played_rank()
    local counts = G and G.GAME and G.GAME.jh_played_ranks or {}
    local ranks = SMODS.Rank and SMODS.Rank.obj_buffer
        or {'2','3','4','5','6','7','8','9','10','Jack','Queen','King','Ace'}
    local selected, best = '2', 0
    for _, rank in ipairs(ranks) do
        local count = counts[rank] or 0
        if count > 0 and count >= best then selected, best = rank, count end
    end
    return selected
end

function JH.modded_boss_in_pool(short_key)
    if not (G and G.GAME and JH.option('modded_bosses') and JH.boss_enabled(short_key)) then return false end
    if short_key == 'cadaver' then
        for _, card in ipairs(G.playing_cards or {}) do
            if card.is_face and card:is_face(true) then return true end
        end
        return false
    elseif short_key == 'shackle' then
        for _, joker in ipairs(G.jokers and G.jokers.cards or {}) do
            if joker.edition and joker.edition.negative then return true end
        end
        return false
    end
    return true
end

SMODS.Atlas({
    key = 'bosses', path = 'jh_bosses.png', px = 34, py = 34,
    frames = 21, atlas_table = 'ANIMATION_ATLAS',
})
for index, def in ipairs(definitions) do
    local key, short_key = 'bl_jh_' .. def.key, def.key
    JH.MODDED_BOSSES[key] = def
    JH.MODDED_BOSS_KEYS[#JH.MODDED_BOSS_KEYS + 1] = key
    SMODS.Blind({
        key = short_key, name = def.name, discovered = true,
        boss = {min = def.min}, dollars = 5, mult = 2,
        boss_colour = HEX(def.colour), atlas = 'jh_bosses', pos = {x = 0, y = index - 1},
        loc_txt = {name = def.name, text = def.text},
        in_pool = function(self) return JH.modded_boss_in_pool(short_key) end,
        loc_vars = function(self)
            local blind = current_blind()
            local state = JH.modded_effect_active(blind, short_key) and blind.jh_modded_state or {}
            if short_key == 'tine' then
                return {vars = {localize(state.tine_rank or JH.most_played_rank(), 'ranks')}}
            elseif short_key == 'bulwark' then
                local round = G and G.GAME and G.GAME.current_round or {}
                return {vars = {localize(state.bulwark_hand or round.most_played_poker_hand or 'High Card', 'poker_hands')}}
            end
            return {vars = {}}
        end,
        collection_loc_vars = function(self)
            return {vars = {short_key == 'tine' and '(most played rank)' or '(most played hand)'}}
        end,
    })
end

function JH.modded_card_debuff(blind, card)
    if not (blind and card) then return false end
    if G.jokers and card.area == G.jokers then
        local rarity = card.config and card.config.center and card.config.center.rarity
        return (rarity == 1 and JH.modded_effect_active(blind, 'box'))
            or (rarity == 2 and JH.modded_effect_active(blind, 'windmill'))
            or (rarity == 3 and JH.modded_effect_active(blind, 'striker'))
            or (card.edition and card.edition.negative and JH.modded_effect_active(blind, 'shackle'))
            or (G.jokers.cards[1] == card and JH.modded_effect_active(blind, 'wind')) or false
    end
    local state = blind.jh_modded_state
    if not state then return false end
    if JH.modded_effect_active(blind, 'tine') and non_stone(card)
        and card.base and card.base.value == state.tine_rank then return true end
    local id = card.playing_card
    return JH.modded_effect_active(blind, 'knoll') and id ~= nil
        and state.knoll_cards and state.knoll_cards[tostring(id)] == true or false
end

function JH.refresh_modded_cards(blind, release)
    if not (G and blind) then return end
    for _, area in ipairs({G.playing_cards or {}, G.jokers and G.jokers.cards or {}}) do
        for _, card in ipairs(area) do
            if release then
                -- Re-run native and other mod debuffs; never blindly clear them.
                blind:debuff_card(card)
            else
                card:set_debuff(card.debuff or JH.modded_card_debuff(blind, card))
            end
        end
    end
end

function JH.start_modded(blind, saved, already_loaded)
    blind.jh_modded_finished = false
    local state = type(saved) == 'table' and saved or {
        tine_rank = JH.most_played_rank(),
        bulwark_hand = G.GAME.current_round and G.GAME.current_round.most_played_poker_hand or 'High Card',
        knoll_rich = (G.GAME.dollars or 0) > 5,
        knoll_captured = false,
        knoll_cards = {},
    }
    -- New field on pre-1.3 saved encounters, including removed-boss migration.
    state.bulwark_hand = state.bulwark_hand or
        (G.GAME.current_round and G.GAME.current_round.most_played_poker_hand) or 'High Card'
    blind.jh_modded_state = state
    -- References are not serialized; only the card IDs in state are saved.
    blind.jh_wind_leftmost = G.jokers and G.jokers.cards[1]
    if not already_loaded and JH.option('modded_bosses') then JH.refresh_modded_cards(blind) end
end

function JH.finish_modded(blind)
    if not blind then return end
    blind.jh_modded_finished = true
    blind.jh_modded_state = nil
    blind.jh_wind_leftmost = nil
    if JH.option('modded_bosses') then JH.refresh_modded_cards(blind, true) end
end

function JH.modded_debuff_hand(blind, cards, check)
    if not JH.modded_effect_active(blind, 'cadaver') then return false end
    for _, card in ipairs(cards or {}) do
        if card.is_face and card:is_face() and (not check or card.facing ~= 'back') then
            return false
        end
    end
    return true
end

function JH.modded_drawn_to_hand(blind)
    local state = blind and blind.jh_modded_state
    if not state then return end
    if JH.modded_effect_active(blind, 'knoll') and not state.knoll_captured then
        state.knoll_captured = true
        if state.knoll_rich then
            for _, card in ipairs(G.hand and G.hand.cards or {}) do
                if card.playing_card ~= nil then state.knoll_cards[tostring(card.playing_card)] = true end
            end
        end
    end
    JH.refresh_modded_cards(blind)
end

function JH.modded_press_play(blind)
    if not JH.modded_effect_active(blind, 'bulwark') then return end
    local state = blind.jh_modded_state
    if not (state and G.FUNCS.get_poker_hand_info) then return end
    -- press_play runs before the queued moves complete: capture the submitted
    -- hand now, then discard only the cards remaining after those moves.
    local submitted = G.hand and G.hand.highlighted
    if not submitted or #submitted == 0 then submitted = G.play and G.play.cards or {} end
    if #submitted == 0 or G.FUNCS.get_poker_hand_info(submitted) ~= state.bulwark_hand then return end
    G.E_MANAGER:add_event(Event({func = function()
        if not JH.modded_effect_active(blind, 'bulwark') or not G.hand then return true end
        local hand, chosen = G.hand, {}
        for _, card in ipairs(hand.cards or {}) do
            chosen[#chosen + 1] = card
        end
        if #chosen == 0 then return true end
        local old_limit = hand.config.highlighted_limit
        for _, card in ipairs(hand.highlighted or {}) do
            if card.ability then card.ability.forced_selection = nil end
        end
        hand:unhighlight_all()
        hand.config.highlighted_limit = math.max(old_limit or 5, #chosen)
        for _, card in ipairs(chosen) do hand:add_to_highlighted(card, true) end
        hand.config.highlighted_limit = old_limit
        if #hand.highlighted > 0 then G.FUNCS.discard_cards_from_highlighted(nil, true) end
        return true
    end}))
    blind.triggered = true
end

-- Track movement without periodically clearing Crimson Heart's own choice.
-- Native/other permanent sources are reapplied by Blind:debuff_card.
function JH.refresh_wind_position(blind)
    if not (blind and JH.modded_effect_active(blind, 'wind') and G.jokers) then return end
    local leftmost = G.jokers.cards[1]
    if leftmost ~= blind.jh_wind_leftmost then
        local old = blind.jh_wind_leftmost
        blind.jh_wind_leftmost = leftmost
        if old then
            blind:debuff_card(old)
            if blind.jh_effects and blind.jh_effects.crimson_card == old then old:set_debuff(true) end
        end
        if leftmost then blind:debuff_card(leftmost) end
    end
end

function JH.calculate_modded(context)
    if not (G and G.GAME) then return end
    local blind = current_blind()
    if context.before and JH.option('modded_bosses') then
        G.GAME.jh_played_ranks = G.GAME.jh_played_ranks or {}
        for _, card in ipairs(context.scoring_hand or {}) do
            local rank = card.base and card.base.value
            if rank and non_stone(card) then
                G.GAME.jh_played_ranks[rank] = (G.GAME.jh_played_ranks[rank] or 0) + 1
            end
        end
    end
    if context.discard and not context.repetition and not context.retrigger_joker
        and JH.modded_effect_active(blind, 'paling') then
        ease_dollars(-1)
        blind.triggered = true
    end
end

if Game and Game.update then
    local old_update = Game.update
    function Game:update(...)
        local result = old_update(self, ...)
        local blind = current_blind()
        JH.refresh_wind_position(blind)
        return result
    end
end

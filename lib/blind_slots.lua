JH = JH or {}

function JH.reserved_side_bosses()
    local round = G and G.GAME and G.GAME.round_resets
    if not (round and JH.option('all_blinds_are_bosses')
        and G.GAME.jh_side_blinds_ante == JH.ante()) then return {} end
    local out = {}
    for _, slot in ipairs({'Small', 'Big'}) do
        local key = round.blind_choices and round.blind_choices[slot]
        if JH.is_supported_boss(key) then out[#out + 1] = key end
    end
    return out
end

function JH.refresh_side_blinds()
    if not (G and G.GAME and G.GAME.round_resets
        and JH.option('all_blinds_are_bosses')) then return end
    if G.GAME.jh_side_blinds_ante == JH.ante() then return end
    local choices = G.GAME.round_resets.blind_choices
    if not choices then return end
    local reserved = {}
    if JH.is_supported_boss(choices.Boss) then reserved[1] = choices.Boss end
    for _, slot in ipairs({'Small', 'Big'}) do
        -- Multiplayer owns PvP/Nemesis slots, never overwrite those.
        if not JH.pvp_slot(slot) then
            choices[slot] = JH.select_boss(slot, reserved)
            reserved[#reserved + 1] = choices[slot]
        end
    end
    G.GAME.jh_side_blinds_ante = JH.ante()
end

if reset_blinds then
    local old_reset_blinds = reset_blinds
    function reset_blinds(...)
        local result = old_reset_blinds(...)
        JH.refresh_side_blinds()
        JH.validate_upcoming_blinds()
        return result
    end
end

-- Newer Steamodded goes straight through get_new_blind/reset_blind_choices
-- instead of the beta-1620a get_new_boss hook.
if SMODS.get_new_blind then
    local old_get_new_blind = SMODS.get_new_blind
    function SMODS.get_new_blind(blind_type, ...)
        if (not blind_type or blind_type == 'boss') and G and G.GAME then
            return JH.select_boss('Boss', JH.reserved_side_bosses())
        end
        return old_get_new_blind(blind_type, ...)
    end
end

-- Repair stale advertised bosses on old saves and prevent future slots from
-- retaining a boss that was just encountered earlier in this Ante.
function JH.validate_upcoming_blinds()
    if not (G and G.GAME and G.GAME.round_resets) then return end
    local r = G.GAME.round_resets
    local reserved = {}
    for _, slot in ipairs({'Boss','Small','Big'}) do
        local state = r.blind_states and r.blind_states[slot]
        if (slot == 'Boss' or JH.option('all_blinds_are_bosses')) and not JH.pvp_slot(slot)
            and state ~= 'Current' and state ~= 'Defeated' and state ~= 'Skipped' and state ~= 'Hide' then
            local key = r.blind_choices and r.blind_choices[slot]
            if key then
                local candidates = JH.boss_candidates(slot, JH.ante(), reserved)
                local valid = false
                for _, candidate in ipairs(candidates) do if candidate == key then valid = true end end
                if not valid then r.blind_choices[slot] = JH.select_boss(slot, reserved) end
                reserved[#reserved + 1] = r.blind_choices[slot]
            end
        end
    end
end

if SMODS.reset_blind_choices then
    local old_reset_choices = SMODS.reset_blind_choices
    function SMODS.reset_blind_choices(...)
        if G and G.GAME then G.GAME.jh_side_blinds_ante = nil end
        local result = old_reset_choices(...)
        JH.refresh_side_blinds()
        JH.validate_upcoming_blinds()
        return result
    end
end

function JH.is_round_slot(slot)
    if not (G and G.GAME and G.GAME.round_resets) then return false end
    if JH.option('all_blinds_are_bosses') then
        return G.GAME.blind_on_deck == slot
    end
    return G.GAME.round_resets.blind == G.P_BLINDS[slot == 'Small' and 'bl_small' or 'bl_big']
end

-- A native boss ability must not make a Small/Big encounter end the Ante.
local old_get_type = Blind.get_type
function Blind:get_type(...)
    if G and G.GAME and G.GAME.blind == self and JH.option('all_blinds_are_bosses')
        and (G.GAME.blind_on_deck == 'Small' or G.GAME.blind_on_deck == 'Big') then
        return G.GAME.blind_on_deck
    end
    return old_get_type(self, ...)
end

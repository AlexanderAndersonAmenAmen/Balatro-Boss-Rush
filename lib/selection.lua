JH = JH or {}

JH.POOLS = {
    [1] = {'bl_hook', 'bl_wheel'},
    [2] = {'bl_house', 'bl_fish', 'bl_mark'},
    [3] = {'bl_club', 'bl_goad', 'bl_window', 'bl_head', 'bl_plant', 'bl_pillar'},
    [4] = {'bl_eye', 'bl_mouth'},
    [5] = {'bl_flint', 'bl_manacle'},
    [6] = {'bl_arm', 'bl_ox', 'bl_tooth', 'bl_serpent'},
    [7] = {'bl_needle', 'bl_wall', 'bl_water'},
    [8] = {'bl_final_acorn', 'bl_final_leaf', 'bl_final_vessel', 'bl_final_heart', 'bl_final_bell'},
}

JH.ALL_BOSSES = {
    'bl_hook', 'bl_wheel', 'bl_house', 'bl_fish', 'bl_mark',
    'bl_club', 'bl_goad', 'bl_window', 'bl_head', 'bl_plant', 'bl_pillar',
    'bl_eye', 'bl_mouth', 'bl_flint', 'bl_manacle', 'bl_arm', 'bl_ox',
    'bl_tooth', 'bl_serpent', 'bl_needle', 'bl_wall', 'bl_water', 'bl_psychic',
    'bl_final_acorn', 'bl_final_leaf', 'bl_final_vessel', 'bl_final_heart', 'bl_final_bell'
}

function JH.ante()
    return G and G.GAME and G.GAME.round_resets and
        (tonumber(G.GAME.round_resets.ante) or 1) or 1
end

-- Multiplayer 0.5.5 can turn either a real Boss or a Nemesis into a PvP
-- encounter. The dedicated Nemesis can also occupy Small/Big slots.
function JH.multiplayer_active()
    return MP and type(MP.is_mp_or_ghost) == 'function' and MP.is_mp_or_ghost()
end

function JH.pvp_slot(slot)
    if not (JH.multiplayer_active() and G and G.GAME and G.GAME.round_resets) then return false end
    local r = G.GAME.round_resets
    return slot and ((r.blind_choices and r.blind_choices[slot] == 'bl_mp_nemesis')
        or (r.pvp_blind_choices and r.pvp_blind_choices[slot] == true)) or false
end

function JH.is_stacking_blind(blind)
    if not (G and G.GAME and blind and blind.config and blind.config.blind) then return false end
    local slot = G.GAME.blind_on_deck
    return ((slot == 'Boss' or JH.option('all_blinds_are_bosses')) and blind.boss)
        or (JH.option('stack_on_all_blinds') and (slot == 'Small' or slot == 'Big'))
        or JH.pvp_slot(slot)
end

-- Pick the same virtual boss for everyone in a lobby, even when Multiplayer's
-- 'different seeds' option is enabled. Use only shared lobby data and the
-- ante: this never consumes the game's RNG or requires packet timing.
local function stable_index(seed, count)
    local hash = 5381
    for i = 1, #seed do hash = (hash * 33 + seed:byte(i)) % 2147483647 end
    return (hash % count) + 1
end

function JH.pvp_virtual_boss(ante, slot)
    if not (G and G.GAME) then return nil end
    ante = tonumber(ante) or JH.ante()
    G.GAME.jh_mp_boss_by_ante = G.GAME.jh_mp_boss_by_ante or {}
    slot = JH.option('all_blinds_are_bosses') and slot or 'Boss'
    slot = slot or 'Boss'
    local key = tostring(ante) .. (slot == 'Boss' and '' or ':' .. slot)
    local existing = G.GAME.jh_mp_boss_by_ante[key]
    if JH.is_boss_choice(existing) then return existing end
    local options = JH.boss_candidates(slot, ante)
    if #options == 0 then return nil end
    local lobby = MP and MP.LOBBY or {}
    local common_seed = (lobby and lobby.code) or
        (G.GAME.pseudorandom and G.GAME.pseudorandom.seed) or 'offline'
    local mode = lobby and lobby.config and lobby.config.gamemode or ''
    local picked = options[stable_index(tostring(common_seed) .. ':' .. tostring(mode)
        .. ':jh-pvp-' .. key, #options)]
    G.GAME.jh_mp_boss_by_ante[key] = picked
    return picked
end

function JH.encounter_current_effect(blind)
    local key = blind and blind.config and blind.config.blind and blind.config.blind.key
    if key == 'bl_mp_nemesis' or (JH.pvp_slot(G.GAME.blind_on_deck)
        and not JH.is_boss_choice(key)) then
        return JH.pvp_virtual_boss(JH.ante(), G.GAME.blind_on_deck), true
    end
    return key, false
end

function JH.history()
    if not (G and G.GAME) then return {} end
    if type(G.GAME.jh_permanent_bosses) ~= 'table' then
        G.GAME.jh_permanent_bosses = {}
    end
    return G.GAME.jh_permanent_bosses
end

-- Actual encounters are separate from the capped list of permanent effects.
-- Rerolls/advertised/skipped blinds are NOT encounters.
function JH.encountered()
    if not (G and G.GAME) then return {} end
    if type(G.GAME.jh_encountered_bosses) ~= 'table' then
        G.GAME.jh_encountered_bosses = {}
        for _, key in ipairs(JH.history()) do G.GAME.jh_encountered_bosses[key] = true end
        for key, value in pairs(G.GAME.defeated_blinds or {}) do
            if value and JH.is_supported_boss(key) then G.GAME.jh_encountered_bosses[key] = true end
        end
    end
    return G.GAME.jh_encountered_bosses
end

function JH.encountered_keys()
    local keys = {}
    for key, value in pairs(JH.encountered()) do if value then keys[#keys + 1] = key end end
    return keys
end

function JH.record_encounter(blind)
    local key = blind and (blind.jh_virtual_boss or (blind.config and blind.config.blind and blind.config.blind.key))
    if JH.is_supported_boss(key) then JH.encountered()[key] = true end
end

-- Wall is a 4x blind and Violet Vessel is a 6x blind. Do not allow
-- them in the same encounter, regardless of which one is permanent.
function JH.boss_combo_allowed(key, previous)
    if not key then return false end
    local other = ({bl_wall='bl_final_vessel', bl_final_vessel='bl_wall',
        bl_eye='bl_mouth', bl_mouth='bl_eye', bl_plant='bl_jh_cadaver',
        bl_jh_cadaver='bl_plant'})[key]
    if not other then return true end
    for _, stacked in ipairs(previous or {}) do
        if stacked == other then return false end
    end
    return true
end

function JH.is_boss_choice(key)
    return key and G and G.P_BLINDS and G.P_BLINDS[key] and G.P_BLINDS[key].boss
end

function JH.is_supported_boss(key)
    if JH.MODDED_BOSSES and JH.MODDED_BOSSES[key] then return JH.is_boss_choice(key) end
    for _, supported in ipairs(JH.ALL_BOSSES) do
        if key == supported then return JH.is_boss_choice(key) end
    end
    return false
end

function JH.available_bosses()
    local pool = {}
    for _, key in ipairs(JH.ALL_BOSSES) do pool[#pool + 1] = key end
    if JH.option('modded_bosses') then
        for _, key in ipairs(JH.MODDED_BOSS_KEYS or {}) do
            if JH.boss_enabled(JH.MODDED_BOSSES[key].key) then pool[#pool + 1] = key end
        end
    end
    return pool
end

function JH.is_showdown_ante(ante)
    return ante >= 8 and ante % 8 == 0
end

function JH.boss_eligible(key, slot, ante, fixed_pool)
    if not JH.is_supported_boss(key) then return false end
    if JH.MODDED_BOSSES and JH.MODDED_BOSSES[key] and not JH.option('modded_bosses') then return false end
    if G.GAME.banned_keys and G.GAME.banned_keys[key] then return false end
    local center = G.P_BLINDS[key]
    local showdown = slot == 'Boss' and JH.is_showdown_ante(ante)
    if (not not center.boss.showdown) ~= showdown then return false end
    -- Original ordered pools deliberately include Wheel on Ante 1 and Plant
    -- on Ante 3. Keep that legacy behavior only outside All-Boss mode.
    if not showdown and (not fixed_pool or JH.option('all_blinds_are_bosses'))
        and (tonumber(center.boss.min) or 1) > math.max(1, ante) then
        return false
    end
    if type(center.in_pool) == 'function' and not center:in_pool() then return false end
    return true
end

function JH.boss_candidates(slot, ante, reserved)
    slot, ante = slot or 'Boss', tonumber(ante) or JH.ante()
    local previous, existing = JH.encountered_keys(), {}
    for _, key in ipairs(previous) do existing[key] = true end
    for _, key in ipairs(reserved or {}) do existing[key] = true end
    local fixed = JH.option('ordered_bosses') and JH.POOLS[ante] or nil
    local pool = JH.available_bosses()
    -- An Ante-8 fixed pool contains only showdowns, never use it for sides.
    if slot ~= 'Boss' and JH.is_showdown_ante(ante) then fixed = nil end
    local function collect(pool, fixed_pool)
        local choices = {}
        for _, key in ipairs(pool) do
            if JH.boss_eligible(key, slot, ante, fixed_pool)
                and not existing[key]
                and JH.boss_combo_allowed(key, previous)
                and JH.boss_combo_allowed(key, reserved) then
                choices[#choices + 1] = key
            end
        end
        return choices
    end
    local choices = collect(fixed or pool, fixed ~= nil)
    if #choices == 0 then
        choices = collect(pool, false)
    end
    return choices
end

local function used_table()
    G.GAME.bosses_used = G.GAME.bosses_used or {}
    -- Newer Steamodded stores usage by blind type; beta-1620a uses a flat map.
    return type(G.GAME.bosses_used.boss) == 'table' and G.GAME.bosses_used.boss
        or G.GAME.bosses_used
end

function JH.select_boss(slot, reserved, no_fallback, exclude_key)
    local ante = JH.ante()
    local choices = JH.boss_candidates(slot, ante, reserved)
    if exclude_key then
        local filtered = {}
        for _, key in ipairs(choices) do if key ~= exclude_key then filtered[#filtered + 1] = key end end
        choices = filtered
    end
    if #choices == 0 then
        -- Never relax no-repeat, minimum-Ante, showdown or conflict rules.
        return not no_fallback and 'bl_jh_exhausted' or nil
    end
    local usage = used_table()
    if not JH.option('ordered_bosses') then
        local least, filtered = math.huge, {}
        for _, key in ipairs(choices) do least = math.min(least, usage[key] or 0) end
        for _, key in ipairs(choices) do
            if (usage[key] or 0) == least then filtered[#filtered + 1] = key end
        end
        choices = filtered
    end
    if G.GAME.jh_boss_roll_ante ~= ante then
        G.GAME.jh_boss_roll_ante = ante
        G.GAME.jh_boss_roll_count = 0
    end
    local roll = (G.GAME.jh_boss_roll_count or 0) + 1
    G.GAME.jh_boss_roll_count = roll
    local selected = pseudorandom_element(choices,
        pseudoseed('jh_boss_for_ante_' .. tostring(ante) .. '_' .. tostring(roll)
            .. (slot == 'Boss' and '' or '_' .. slot)))
    usage[selected] = (usage[selected] or 0) + 1
    return selected
end

local vanilla_get_new_boss = get_new_boss
function get_new_boss(...)
    if not (G and G.GAME and G.GAME.round_resets and G.P_BLINDS) then
        return vanilla_get_new_boss(...)
    end
    -- Explicit challenge/debug encounters must still obey the run's schedule,
    -- no-repeat policy and exclusions. Multiplayer owns its PvP slots.
    local forced = G.FORCE_BOSS or (G.GAME.perscribed_bosses and G.GAME.perscribed_bosses[JH.ante()])
    if forced and JH.boss_eligible(forced, 'Boss', JH.ante(), false)
        and not JH.encountered()[forced] and JH.boss_combo_allowed(forced, JH.encountered_keys())
        and JH.boss_combo_allowed(forced, JH.reserved_side_bosses and JH.reserved_side_bosses()) then
        if G.GAME.perscribed_bosses then G.GAME.perscribed_bosses[JH.ante()] = nil end
        return forced
    end
    return JH.select_boss('Boss', JH.reserved_side_bosses and JH.reserved_side_bosses())
end

function JH.record_defeated_boss(blind)
    if not (G and G.GAME and blind and JH.is_stacking_blind(blind)) then return end
    local slot = blind.jh_encounter_slot or blind.jh_stack_slot or G.GAME.blind_on_deck
    if slot ~= 'Boss' and not JH.option('all_blinds_are_bosses') then return end
    JH.record_encounter(blind)
    -- ease_ante() runs BEFORE Blind:defeat(); use the encounter's original Ante.
    local ante = blind.jh_encounter_ante or blind.jh_stack_ante or JH.ante()
    local encounter = tostring(ante) .. ':' .. tostring(slot)
    G.GAME.jh_defeated_boss_slots = G.GAME.jh_defeated_boss_slots or {}
    if G.GAME.jh_defeated_boss_slots[encounter] then return end
    local key = blind.jh_virtual_boss or (blind.config and blind.config.blind and blind.config.blind.key)
    if not JH.is_supported_boss(key) then return end
    local history = JH.history()
    if JH.option('cap_boss_stack') and #history >= 8 then return end
    for _, used in ipairs(history) do
        if used == key then return end
    end
    if not JH.boss_combo_allowed(key, history) then return end
    history[#history + 1] = key
    G.GAME.jh_defeated_boss_slots[encounter] = true
end

function JH.stacked_keys_for_boss(base_key)
    local out = {}
    local history = JH.history()
    local count = JH.option('cap_boss_stack') and math.min(8, #history) or #history
    for i = 1, count do
        if history[i] ~= base_key then out[#out + 1] = history[i] end
    end
    return out
end

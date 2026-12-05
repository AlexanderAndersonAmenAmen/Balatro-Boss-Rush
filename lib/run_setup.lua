-- Snapshot rules before the first Boss and shop voucher are rolled.
JH = JH or {}

local function replace_removed_key(key)
    return (key == 'bl_jh_can' or key == 'bl_jh_wings') and 'bl_jh_bulwark' or key
end

function JH.migrate_boss_roster(save)
    local game = save and save.GAME
    if not game or (game.jh_rules_version or 0) >= 3 then return end
    local history, seen = {}, {}
    for _, key in ipairs(game.jh_permanent_bosses or {}) do
        key = replace_removed_key(key)
        if not seen[key] then history[#history + 1] = key; seen[key] = true end
    end
    game.jh_permanent_bosses = history
    local round = game.round_resets or {}
    for slot, key in pairs(round.blind_choices or {}) do
        round.blind_choices[slot] = replace_removed_key(key)
    end
    if round.blind and replace_removed_key(round.blind.key) ~= round.blind.key then
        round.blind = G.P_BLINDS.bl_jh_bulwark
    end
    for _, name in ipairs({'jh_mp_boss_by_ante', 'perscribed_bosses'}) do
        for id, key in pairs(game[name] or {}) do game[name][id] = replace_removed_key(key) end
    end
    local function migrate_usage(usage)
        if type(usage) ~= 'table' then return end
        for _, key in ipairs({'bl_jh_can', 'bl_jh_wings'}) do
            if type(usage[key]) == 'number' then
                usage.bl_jh_bulwark = (usage.bl_jh_bulwark or 0) + usage[key]
                usage[key] = nil
            end
        end
    end
    migrate_usage(game.bosses_used)
    if game.bosses_used then migrate_usage(game.bosses_used.boss) end
    local blind = save.BLIND
    if blind then
        local key = replace_removed_key(blind.config_blind)
        if key ~= blind.config_blind then
            local center = G.P_BLINDS[key]
            blind.config_blind, blind.name, blind.pos = key, center.name, center.pos
            blind.mult, blind.dollars = center.mult, center.dollars
        end
        local state = blind.jh_stack_state
        if state then
            state.virtual_boss = replace_removed_key(state.virtual_boss)
            if state.modded_state then state.modded_state.wings_suit = nil end
        end
    end
end

function JH.apply_run_defaults(game, new_run)
    game = game or (G and G.GAME)
    if not game then return end
    game.jh_options = game.jh_options or JH.copy_options(JH.mod.config)
    game.jh_rules_version = 3
    game.used_vouchers = game.used_vouchers or {}
    if new_run and game.jh_options.starting_directors_cut then
        game.used_vouchers.v_directors_cut = true
    end
    game.banned_keys = game.banned_keys or {}
    game.banned_keys.j_chicot = true
end

if Game and Game.init_game_object then
    local old_init_game_object = Game.init_game_object
    function Game:init_game_object(...)
        local game = old_init_game_object(self, ...)
        JH.apply_run_defaults(game, true)
        return game
    end
end

if Game and Game.start_run then
    local old_start_run = Game.start_run
    function Game:start_run(args, ...)
        local saved_game = args and args.savetext and args.savetext.GAME
        if saved_game then
            JH.migrate_boss_roster(args.savetext)
            -- Older builds only stored eight effects and did not record every
            -- encounter. Conservatively exclude previously rolled bosses on
            -- migration, rather than allowing a fought boss to reappear.
            if type(saved_game.jh_encountered_bosses) ~= 'table' then
                local seen = {}
                for _, key in ipairs(saved_game.jh_permanent_bosses or {}) do seen[key] = true end
                local usage = saved_game.bosses_used or {}
                usage = type(usage.boss) == 'table' and usage.boss or usage
                for key, count in pairs(usage) do
                    if type(count) == 'number' and count > 0 and JH.is_supported_boss(key) then seen[key] = true end
                end
                saved_game.jh_encountered_bosses = seen
            end
            -- In 1.1 this switch was inert. Do not introduce new bosses into
            -- an existing run merely because its placeholder was checked.
            if not saved_game.jh_rules_version and saved_game.jh_options then
                saved_game.jh_options.modded_bosses = false
            end
            -- Pre-config saves retain the original mod's rules, rather than
            -- changing underneath a loaded Blind's serialized stack.
            saved_game.jh_options = JH.copy_options(saved_game.jh_options or JH.defaults)
            JH.apply_run_defaults(saved_game, false)
        end
        local result = old_start_run(self, args, ...)
        JH.apply_run_defaults(nil, not saved_game)
        if not saved_game then JH.refresh_side_blinds() end
        JH.encountered()
        JH.validate_upcoming_blinds()
        return result
    end
end

-- The Soul uses the Legendary rarity pool; this also excludes Chicot when
-- Steamodded re-evaluates the pool rather than reading banned_keys.
if SMODS and SMODS.Joker and SMODS.Joker.take_ownership then
    SMODS.Joker:take_ownership('chicot', {
        in_pool = function(self, args) return false end,
    }, true)
end

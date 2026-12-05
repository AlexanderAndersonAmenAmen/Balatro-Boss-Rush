-- Upcoming-slot targeting and bankable Boss Tag rerolls inspired by the
-- supplied Handsome Devils 3.0.5 (lib/boss_rerolls.lua, lib/tag_tweaks.lua).
JH = JH or {}

function JH.free_boss_rerolls()
    local n = G and G.GAME and tonumber(G.GAME.jh_free_boss_rerolls) or 0
    return n == n and n < math.huge and math.max(0, math.floor(n)) or 0
end

local function open_slot(slot)
    local r = G.GAME.round_resets
    local state = r.blind_states and r.blind_states[slot]
    return state ~= 'Current' and state ~= 'Defeated' and state ~= 'Skipped' and state ~= 'Hide'
end

function JH.boss_reroll_target()
    local game = G and G.GAME
    if not (game and game.round_resets and game.round_resets.blind_choices) or game.facing_blind then return end
    if not JH.option('all_blinds_are_bosses') then
        if open_slot('Boss') and not JH.pvp_slot('Boss') then return 'Boss' end
        return
    end
    for _, slot in ipairs({'Small','Big','Boss'}) do
        if open_slot(slot) then
            if JH.pvp_slot(slot) then return end -- never silently reroll past PvP
            return slot
        end
    end
end

function JH.reroll_candidates(slot)
    local choices = G.GAME.round_resets.blind_choices
    local reserved = {}
    for _, other in ipairs({'Small','Big','Boss'}) do
        if other ~= slot and choices[other] then reserved[#reserved + 1] = choices[other] end
    end
    local candidates = {}
    for _, key in ipairs(JH.boss_candidates(slot, JH.ante(), reserved)) do
        if key ~= choices[slot] then candidates[#candidates + 1] = key end
    end
    return candidates, reserved
end

function JH.can_reroll_boss(from_tag)
    if not (G and G.GAME and G.STATES and G.STATE == G.STATES.BLIND_SELECT)
        or G.OVERLAY_MENU or G.GAME.PACK_INTERRUPT or G.GAME.facing_blind then return false end
    for key, locked in pairs(G.CONTROLLER and G.CONTROLLER.locks or {}) do
        if locked and (not from_tag or key == 'boss_reroll') then return false end
    end
    local slot = JH.boss_reroll_target()
    if not slot or #JH.reroll_candidates(slot) == 0 then return false end
    if from_tag or JH.free_boss_rerolls() > 0 then return true end
    local vouchers = G.GAME.used_vouchers or {}
    return (vouchers.v_retcon or (vouchers.v_directors_cut and not G.GAME.round_resets.boss_rerolled))
        and (G.GAME.dollars or 0) - (G.GAME.bankrupt_at or 0) >= 10 or false
end

function JH.rebuild_blind_option(slot, animate)
    local opts = G.blind_select_opts
    local old = opts and opts[slot:lower()]
    local parent = old and old.parent
    if not (parent and parent.config and G.blind_select) then return end
    local center = G.P_BLINDS[G.GAME.round_resets.blind_choices[slot]]
    local colour = center and center.boss_colour or G.C.RED
    local replacement = UIBox({
        T = {parent.T.x, 0, 0, 0},
        definition = {n=G.UIT.ROOT, config={align='cm',colour=G.C.CLEAR}, nodes={
            UIBox_dyn_container({create_UIBox_blind_choice(slot)},false,colour,
                mix_colours(G.C.BLACK,colour,0.8)),
        }},
        config = {align='bmi',offset={x=0,y=animate and ((G.ROOM and G.ROOM.T.y or 0) + 9) or 0},
            major=parent,xy_bond='Weak'},
    })
    old:remove()
    opts[slot:lower()] = replacement
    parent.config.object = replacement
    replacement.parent = parent
    replacement:recalculate()
    -- Match vanilla: construct below the screen, then let the weak XY bond
    -- ease the panel back to its normal alignment rather than teleporting it.
    if animate then replacement.alignment.offset.y = 0 end
    return replacement
end

function JH.perform_boss_reroll(from_tag)
    if not JH.can_reroll_boss(from_tag) then return false end
    local game, slot = G.GAME, JH.boss_reroll_target()
    local _, reserved = JH.reroll_candidates(slot)
    local key = JH.select_boss(slot, reserved, true, game.round_resets.blind_choices[slot])
    if not key then return false end
    local locks = G.CONTROLLER and G.CONTROLLER.locks or {}
    locks.boss_reroll = true
    local free = JH.free_boss_rerolls()
    if not from_tag then
        if free > 0 then game.jh_free_boss_rerolls = free - 1
        else
            game.round_resets.boss_rerolled = true
            ease_dollars(-10, true)
        end
    end
    game.round_resets.blind_choices[slot] = key
    if stop_use then stop_use() end
    if save_run then save_run() end
    local selection, options = G.blind_select, G.blind_select_opts
    local option = options and options[slot:lower()]
    local original_y = option and option.alignment and option.alignment.offset.y
    local released = false
    local function release()
        if not released then locks.boss_reroll = nil; released = true end
        return true
    end
    local function same_selection(expected)
        return G.GAME == game and G.STATE == G.STATES.BLIND_SELECT and not game.facing_blind
            and selection and G.blind_select == selection and options and G.blind_select_opts == options
            and expected and options[slot:lower()] == expected and not expected.REMOVED
    end
    local function finish()
        release()
        if G.GAME == game and not from_tag then
            for _, tag in ipairs(game.tags or {}) do
                if tag:apply_to_run({type='new_blind_choice'}) then break end
            end
        end
        if G.GAME == game and save_run then save_run() end
        return true
    end
    local function guarded(action)
        return function()
            if released then return true end
            if G.GAME ~= game then return release() end
            local ok, err = pcall(action)
            if not ok then
                -- If construction failed, do not leave the surviving old
                -- option permanently below the screen or the input locked.
                if same_selection(option) and option.alignment then
                    option.alignment.offset.y = original_y or 0
                end
                release()
                error(err, 0)
            end
            return true
        end
    end
    if not (G.E_MANAGER and Event) then
        local ok, err = pcall(function()
            if same_selection(option) then JH.rebuild_blind_option(slot, false) end
        end)
        release()
        if not ok then error(err, 0) end
        finish()
        return true
    end
    G.E_MANAGER:add_event(Event({
        trigger='immediate',
        func=guarded(function()
            if same_selection(option) then
                play_sound('other1')
                option:set_role({xy_bond='Weak'})
                option.alignment.offset.y = 20
            end
        end),
    }))
    G.E_MANAGER:add_event(Event({
        trigger='after', delay=0.3,
        func=guarded(function()
            if not same_selection(option) then finish(); return end
            local replacement = JH.rebuild_blind_option(slot, true)
            if not replacement then finish(); return end
            G.E_MANAGER:add_event(Event({
                trigger='after', delay=0.5, blocking=false,
                func=guarded(finish),
            }))
        end),
    }))
    return true
end

if G and G.FUNCS then
    G.FUNCS.reroll_boss = function()
        local from_tag = G.from_boss_tag == true
        G.from_boss_tag = nil
        return JH.perform_boss_reroll(from_tag)
    end
    G.FUNCS.reroll_boss_button = function(e)
        local vouchers = G.GAME.used_vouchers or {}
        local free = JH.free_boss_rerolls()
        local visible = free > 0 or vouchers.v_directors_cut or vouchers.v_retcon
        local active = visible and JH.can_reroll_boss(false)
        if e.states then e.states.visible = not not visible end
        e.config.colour = active and G.C.RED or G.C.UI.BACKGROUND_INACTIVE
        e.config.button = active and 'reroll_boss' or nil
        local slot = JH.boss_reroll_target()
        local labels = {
            'Reroll ' .. (slot or 'Boss'),
            free > 0 and ('$0 (' .. free .. ' free)') or '$10',
        }
        for i, row in ipairs(e.children or {}) do
            local text = row.children and row.children[1]
            if text and text.config then
                local label = labels[i] or ''
                if text.config.text ~= label then
                    text.config.text = label
                    if text.config.text_drawable then text.config.text_drawable:set(label) end
                end
                text.config.shadow = active
            end
        end
    end
end

function JH.create_boss_reroll_control()
    return UIBox_button({label={'Reroll Boss','$10'},button='reroll_boss',
        func='reroll_boss_button',minw=2.7,minh=0.8,scale=0.4})
end

if Tag and Tag.apply_to_run then
    local old_apply = Tag.apply_to_run
    function Tag:apply_to_run(context, ...)
        if self.key ~= 'tag_boss' then return old_apply(self, context, ...) end
        if self.triggered then return end
        if JH.option('boss_tag_tweak') then
            if context.type ~= 'immediate' and context.type ~= 'new_blind_choice' then return end
            self.ability = self.ability or {}
            if not self.ability.jh_reroll_claimed then
                self.ability.jh_reroll_claimed = true
                G.GAME.jh_free_boss_rerolls = JH.free_boss_rerolls() + 1
            end
            self.triggered = true
            self:yep('+1', G.C.GREEN, function() return true end)
            if save_run then save_run() end
            return true
        end
        if context.type ~= 'new_blind_choice' or not JH.can_reroll_boss(true) then return end
        -- Untweaked tag still rerolls immediately, now the correct next slot.
        if not JH.perform_boss_reroll(true) then return end
        self.triggered = true
        self:yep('+', G.C.GREEN, function() return true end)
        if save_run then save_run() end
        return true
    end
end

if SMODS and SMODS.Tag and SMODS.Tag.take_ownership then
    SMODS.Tag:take_ownership('boss', {
        loc_txt={name='Boss Tag',text={'#1#','#2#'}},
        loc_vars=function()
            return {vars=JH.option('boss_tag_tweak')
                and {'Gain {C:attention}1{} free', '{C:attention}Boss{} {C:green}Reroll{}'}
                or {'Rerolls the upcoming','Boss Blind'}}
        end,
        collection_loc_vars=function()
            return {vars=JH.option('boss_tag_tweak')
                and {'Gain {C:attention}1{} free', '{C:attention}Boss{} {C:green}Reroll{}'}
                or {'Rerolls the upcoming','Boss Blind'}}
        end,
    }, true)
end

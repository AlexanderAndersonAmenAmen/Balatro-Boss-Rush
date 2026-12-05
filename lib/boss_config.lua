-- Per-boss settings are independent of the master switch, so turning the
-- feature off/on preserves the player's selected roster.
JH = JH or {}

-- Menu previews describe this boss alone, using collection placeholders rather
-- than an active run's target rank/hand or permanent stack.
function JH.boss_config_tooltip(center)
    local target = {key = center.key, set = 'Blind', vars = {}}
    if type(center.collection_loc_vars) == 'function' then
        local info = center:collection_loc_vars() or {}
        target.key, target.set = info.key or target.key, info.set or target.set
        target.vars = info.vars or target.vars
    end
    local panel = JH.create_boss_effect_panel(center.key, target)
    if not panel then return nil end
    -- Identical single-column shell to the stacked-boss effects tooltip.
    return {
        n = G.UIT.ROOT,
        config = {align = 'cm', colour = G.C.CLEAR, padding = 0.025},
        nodes = {{
            n = G.UIT.R,
            config = {align = 'cm', padding = 0.015},
            nodes = {{
                n = G.UIT.C,
                config = {align = 'cm', padding = 0.012},
                nodes = {panel},
            }},
        }},
    }
end

function JH.boss_config_badge(def)
    local center = assert(G.P_BLINDS['bl_jh_' .. def.key])
    local atlas = assert(G.ANIMATION_ATLAS[center.atlas or 'jh_bosses'])
    local badge = AnimatedSprite(0, 0, 0.6, 0.6, atlas, center.pos)
    badge:define_draw_steps({{shader = 'dissolve', shadow_height = 0.05}, {shader = 'dissolve'}})
    badge.float = true
    badge.states.hover.can = true
    badge.states.collide.can = true
    badge.states.drag.can = false
    badge.config = {blind = center, force_focus = true, jh_config_badge = true}
    badge.hover = function(self)
        if self.jh_config_removed or self.hovering or not self.states.visible then return end
        local controller = G.CONTROLLER
        if controller and controller.dragging and controller.dragging.target
            and not controller.using_touch then return end
        local room = G.ROOM and G.ROOM.T
        local right_half = room and self.T.x + self.T.w / 2 > room.x + room.w / 2
        self.config.h_popup = JH.boss_config_tooltip(center)
        self.config.h_popup_config = {
            align = right_half and 'cl' or 'cr',
            offset = {x = right_half and -0.1 or 0.1, y = 0}, parent = self,
        }
        self.hovering = true
        self.hover_tilt = 3
        self:juice_up(0.05, 0.02)
        play_sound('chips1', 0.6, 0.12)
        Node.hover(self)
    end
    badge.stop_hover = function(self)
        self.hovering = false
        self.hover_tilt = 0
        Node.stop_hover(self)
        self.config.h_popup = nil
        self.config.h_popup_config = nil
    end
    badge.remove = function(self)
        if self.jh_config_removed then return end
        self.jh_config_removed = true
        self:stop_hover()
        -- Sprite.remove already unregisters this exact object from both lists.
        -- Base AnimatedSprite.remove uses an unbound index before delegating,
        -- which can remove another animation when a filter destroys this row.
        Sprite.remove(self)
    end
    return badge
end

function JH.boss_config_groups(filter)
    local groups = {}
    for _, source in ipairs({'Bunco', 'Cryptid'}) do
        if not filter or filter == 'All Mods' or filter == source then
            local group = {source = source, bosses = {}}
            for _, key in ipairs(JH.MODDED_BOSS_KEYS) do
                local def = JH.MODDED_BOSSES[key]
                if def.source == source then group.bosses[#group.bosses + 1] = def end
            end
            table.sort(group.bosses, function(a, b) return a.name < b.name end)
            groups[#groups + 1] = group
        end
    end
    return groups
end

local function group_panel(group)
    local nodes = {JH.ui_text(group.source, 0.4)}
    for _, def in ipairs(group.bosses) do
        local short_key = def.key
        local toggle = JH.left_toggle({
            label = def.name, ref_table = JH.mod.config.enabled_bosses,
            ref_value = short_key, active_colour = G.C.RED,
            scale = 0.7, label_scale = 0.32, w = 2.75,
            callback = JH.save_config,
        })
        nodes[#nodes + 1] = {n = G.UIT.R, config = {align = 'cl', padding = 0.04}, nodes = {
            {n = G.UIT.C, config = {align = 'cm', padding = 0.04}, nodes = {
                {n = G.UIT.O, config = {object = JH.boss_config_badge(def), focus_with_object = true}},
            }},
            {n = G.UIT.C, config = {align = 'cl'}, nodes = {toggle}},
        }}
    end
    return {n = G.UIT.C, config = {align = 'tl', padding = 0.1, minw = 4.8, minh = 4.8}, nodes = nodes}
end

function JH.boss_config_page(filter)
    JH.boss_config_filter = filter or 'All Mods'
    local columns = {}
    for _, group in ipairs(JH.boss_config_groups(filter)) do
        columns[#columns + 1] = group_panel(group)
    end
    return {n = G.UIT.ROOT, config = {align = 'tl', padding = 0.08, colour = G.C.BLACK},
        nodes = {{n = G.UIT.R, config = {align = 'tl', padding = 0.08}, nodes = columns}}}
end

function JH.boss_config_tab()
    local tabs = {}
    for _, source in ipairs({'All Mods', 'Bunco', 'Cryptid'}) do
        local filter = source
        tabs[#tabs + 1] = {
            label = filter,
            chosen = (JH.boss_config_filter or 'All Mods') == filter,
            tab_definition_function = function() return JH.boss_config_page(filter) end,
        }
    end
    return {n = G.UIT.ROOT, config = {align = 'tl', padding = 0.15, r = 0.1, colour = G.C.BLACK},
        nodes = {
            JH.left_toggle({label = 'Enable Modded Bosses', ref_table = JH.mod.config,
                ref_value = 'modded_bosses', active_colour = G.C.RED,
                w = 5.5, scale = 0.8, label_scale = 0.35,
                callback = function() JH.toggle_rule('modded_bosses') end}),
            JH.ui_text('New runs use the checked bosses. Turning this on disables Order.'),
            JH.ui_text('Hover a floating badge to read its effect. Use the switch to enable it.'),
            {n = G.UIT.R, config = {align = 'tl'}, nodes = {create_tabs({
                tabs = tabs, snap_to_nav = true, no_shoulders = true,
                tab_alignment = 'tl', colour = G.C.BOOSTER,
            })}},
        }}
end

JH.mod.extra_tabs = function()
    return {{label = 'Modded Bosses', tab_definition_function = JH.boss_config_tab}}
end

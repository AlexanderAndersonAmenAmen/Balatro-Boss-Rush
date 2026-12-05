-- Standalone hover panels adapted from the Handsome Devils 3.0.0 boss
-- stacking tooltip. Show the actual localized Blind names and descriptions,
-- rather than appending an "Also: ..." list to the current Blind's text.
JH = JH or {}

local function boss_on_select(slot)
    local round = G and G.GAME and G.GAME.round_resets
    return round and round.blind_choices and round.blind_choices[slot or 'Boss']
end

local function tooltip_variables(key, center)
    if key == 'bl_wheel' and SMODS and SMODS.get_probability_vars then
        local n, d = SMODS.get_probability_vars(center, 1, 7, 'jh_wheel_tooltip')
        return { n, d }
    end
    if key == 'bl_ox' then
        local round = G and G.GAME and G.GAME.current_round
        local hand = round and round.most_played_poker_hand
        return { hand and localize(hand, 'poker_hands') or '?' }
    end
    if center and type(center.loc_vars) == 'function' then
        local ok, result = pcall(center.loc_vars, center)
        if ok and type(result) == 'table' and type(result.vars) == 'table' then
            return result.vars
        end
    end
    return {}
end

-- Keep boss names and descriptions at exactly the native Joker-tooltip
-- localization scale and reserve the usual full description width.
local EFFECT_PANEL_WIDTH = 3.45
local EFFECT_INNER_WIDTH = 3.30
local EFFECT_COLUMN_SPACING = 0.035

-- Shared visual panel for stacked encounters and the modded-boss settings tab.
-- A collection target supplies generic preview variables without reading a run.
function JH.create_boss_effect_panel(key, target)
    local center = G and G.P_BLINDS and G.P_BLINDS[key]
    if not center then return nil end
    target = target or {key = key, set = 'Blind', vars = tooltip_variables(key, center)}
    -- A stack may be measured and rebuilt to fit the viewport. Animated name
    -- objects can remain popped out or lose dimensions during that rebuild.
    -- Keep titles as stable localized text, independently of effect rendering.
    local name = localize { type = 'name_text', key = target.key, set = target.set }
    if type(name) ~= 'string' or name == '' or name == 'ERROR' then
        name = center.name or key
    end
    local name_row = {
        n = G.UIT.R,
        config = {align = 'cm', padding = 0.05, maxw = EFFECT_INNER_WIDTH - 0.16},
        nodes = {{n = G.UIT.T, config = {
            text = name, scale = 0.4, colour = G.C.UI.TEXT_LIGHT, shadow = true,
        }}},
    }
    local desc_nodes = {}
    localize {
        type = 'descriptions', key = target.key, set = target.set,
        nodes = desc_nodes, vars = target.vars, scale = 1,
    }
    local colour = center.boss_colour or G.C.RED
    return {
        n = G.UIT.R,
        config = {align = 'cm', padding = 0.025},
        nodes = {{
            n = G.UIT.R,
            config = {
                align = 'cm', minw = EFFECT_PANEL_WIDTH, maxw = EFFECT_PANEL_WIDTH,
                padding = 0.055, r = 0.1,
                colour = lighten(G.C.JOKER_GREY, 0.5), emboss = 0.05,
            },
            nodes = {{
                n = G.UIT.C,
                config = {
                    align = 'cm', minw = EFFECT_INNER_WIDTH, maxw = EFFECT_INNER_WIDTH,
                    padding = 0.07, r = 0.08,
                    colour = adjust_alpha(darken(colour, 0.2), 0.96),
                },
                nodes = { name_row, desc_from_rows(desc_nodes) },
            }},
        }},
    }
end

function JH.create_boss_tooltip(base_key, include_single, available_width)
    if not (G and G.GAME and G.P_BLINDS and base_key and G.P_BLINDS[base_key]) then
        return nil
    end
    local effects = {}
    local known = {}
    local function add(key)
        if not known[key] and G.P_BLINDS[key] then
            known[key] = true
            effects[#effects + 1] = key
        end
    end
    if G.P_BLINDS[base_key].boss and base_key ~= 'bl_jh_exhausted' then add(base_key) end
    for _, key in ipairs(JH.stacked_keys_for_boss(base_key)) do add(key) end
    if #effects < (include_single and 1 or 2) then return nil end

    local cards = {}
    for _, key in ipairs(effects) do
        local card = JH.create_boss_effect_panel(key)
        if card then cards[#cards + 1] = card end
    end
    if #cards < (include_single and 1 or 2) then return nil end
    -- A multi-effect preview is a grid, not a narrow edge sidebar. Four or
    -- more effects use the viewport budget before measurement/scaling.
    local room = G.ROOM and G.ROOM.T
    local width = available_width
    if #cards >= 4 and room then width = room.w - 0.3 end
    local columns = math.max(1, math.ceil(#cards / 3))
    if #cards > 9 and room then
        columns = math.max(1, math.ceil(math.sqrt(#cards * room.w / math.max(1, room.h) / 2)))
    end
    if type(width) == 'number' and width > 0 then
        local maximum = math.max(1, math.floor(
            (width + EFFECT_COLUMN_SPACING) /
            (EFFECT_PANEL_WIDTH + EFFECT_COLUMN_SPACING)
        ))
        columns = math.min(columns, maximum)
    end
    local col_nodes = {}
    local rows = math.ceil(#cards / columns)
    for c = 1, columns do
        local panel_nodes = {}
        for j = (c - 1) * rows + 1, math.min(c * rows, #cards) do
            panel_nodes[#panel_nodes + 1] = cards[j]
        end
        col_nodes[#col_nodes + 1] = {
            n = G.UIT.C,
            config = {align = 'tm', padding = 0.012},
            nodes = panel_nodes,
        }
    end
    local definition = {
        n = G.UIT.ROOT,
        config = {align = 'cm', colour = G.C.CLEAR, padding = 0.025},
        nodes = {{
            n = G.UIT.R,
            config = {align = 'tm', padding = 0.015},
            nodes = col_nodes,
        }},
    }
    definition.jh_effect_count = #cards
    return definition
end

-- Fit every effect, not only the first nine. Measure the real UIBox, then
-- rebuild from a fresh definition at the required scale so text and panels
-- shrink together. No global UI scale or gameplay stack cap is changed.
local function scale_definition(node, factor)
    if type(node) ~= 'table' then return end
    for key, value in pairs(node.config or {}) do
        if type(value) == 'number' and ({scale=true,minw=true,maxw=true,minh=true,maxh=true,
            w=true,h=true,padding=true,r=true})[key] then node.config[key] = value * factor end
    end
    local object = node.config and node.config.object
    if object and object.config and type(object.config.scale) == 'number' then
        object.config.scale = object.config.scale * factor
        if type(object.scale) == 'number' then object.scale = object.scale * factor end
        if type(object.config.maxw) == 'number' then object.config.maxw = object.config.maxw * factor end
        if object.update_text then object:update_text(true) end
    end
    for _, child in ipairs(node.nodes or {}) do scale_definition(child, factor) end
end

function JH.fit_effect_tooltip(box, builder, config)
    local room = G.ROOM and G.ROOM.T
    if not (box and room and box.T) then return box end
    local factor = 1
    for _ = 1, 4 do
        local fit = math.min(1, (room.w - 0.35) / math.max(0.1, box.T.w),
            (room.h - 0.35) / math.max(0.1, box.T.h))
        if fit >= 0.999 then break end
        factor = factor * fit * 0.97
        box:remove()
        local definition = builder()
        scale_definition(definition, factor)
        box = UIBox({definition=definition, config=config})
    end
    return box
end

-- In combat, UI tooltips must not be children of the animated Blind badge.
-- Such children inherit its rotation/jiggle and are painted under the Joker row.
-- Keep a single independent screen-anchored UIBox and draw it in the final
-- Game:draw pass. The normal Blind Selection popups remain unchanged.
JH.live_tooltip_overlay = nil
JH.live_tooltip_owner = nil
JH.live_tooltip_blind = nil

function JH.close_live_tooltip_overlay(owner)
    if owner and JH.live_tooltip_owner ~= owner then return end
    local popup = JH.live_tooltip_overlay
    JH.live_tooltip_overlay = nil
    JH.live_tooltip_owner = nil
    JH.live_tooltip_blind = nil
    if popup and not popup.REMOVED and type(popup.remove) == 'function' then
        popup:remove()
    end
end

-- Snapshot the badge's unrotated game-space transform at the instant hover
-- begins. Do not parent to that badge: its animations would move/tilt the UI.
-- Return an independent room-attached overlay, positioned as close as possible
-- to the badge, while keeping the ENTIRE popup inside the screen bounds.
function JH.open_live_tooltip_overlay(owner, blind, definition, place_left, anchor, builder)
    if not (owner and blind and definition and G and G.ROOM_ATTACH and UIBox) then
        return false
    end
    JH.close_live_tooltip_overlay()

    local room_attach = G.ROOM_ATTACH.T
    local room = G.ROOM and G.ROOM.T or room_attach
    local badge = anchor and anchor.T
    local gap, inset = 0.14, 0.09
    -- Using tli means alignment.offset is relative to the room attach's
    -- top-left, not the room's corner on the opposite side of the badge.
    local start_x = badge and badge.x + (badge.w or 0) + gap or room.x + inset
    local start_y = badge and badge.y or room.y + inset
    local popup = UIBox({
        definition = definition,
        config = {
            align = 'tli',
            offset = {x = start_x - room_attach.x, y = start_y - room_attach.y},
            major = G.ROOM_ATTACH,
            bond = 'Strong', xy_bond = 'Strong',
            can_collide = false,
        },
    })
    if not popup then return false end
    if builder then popup = JH.fit_effect_tooltip(popup, builder, popup.config) end

    if badge and room and type(room.w) == 'number' and type(room.h) == 'number' then
        local pw, ph = popup.T.w or 0, popup.T.h or 0
        local screen_left, screen_top = room.x + inset, room.y + inset
        local screen_right = room.x + room.w - inset
        local screen_bottom = room.y + room.h - inset
        local left_space = badge.x - gap - screen_left
        local right_space = screen_right - (badge.x + (badge.w or 0) + gap)
        -- Prefer the side selected by the hovered badge's position, but
        -- change sides if only the other side accommodates the full panel.
        if place_left and pw > left_space and right_space > left_space then
            place_left = false
        elseif not place_left and pw > right_space and left_space > right_space then
            place_left = true
        end
        local x = place_left and (badge.x - gap - pw)
            or (badge.x + (badge.w or 0) + gap)
        local y = badge.y - 0.08
        x = math.max(screen_left, math.min(x, math.max(screen_left, screen_right - pw)))
        y = math.max(screen_top, math.min(y, math.max(screen_top, screen_bottom - ph)))
        popup.alignment.offset.x = x - room_attach.x
        popup.alignment.offset.y = y - room_attach.y
        popup:align_to_major()
        -- Skip spring interpolation on initial popup placement. Thereafter
        -- the offset remains unchanged and cannot follow badge animations.
        if type(popup.hard_set_T) == 'function' then
            popup:hard_set_T(popup.T.x, popup.T.y, pw, ph)
        end
    end

    JH.live_tooltip_owner = owner
    JH.live_tooltip_blind = blind
    JH.live_tooltip_overlay = popup

    -- Retain the final draw pass so tooltip panels stay above Joker slots.
    if type(popup.draw) == 'function' then
        local native_draw = popup.draw
        popup.draw = function(self, ...)
            if not JH.drawing_live_tooltip_overlay then return end
            return native_draw(self, ...)
        end
    end
    return true
end

if Game and type(Game.draw) == 'function' then
    local previous_game_draw = Game.draw
    function Game:draw(...)
        local result = previous_game_draw(self, ...)
        local box = JH.live_tooltip_overlay
        local blind = JH.live_tooltip_blind
        local owner = JH.live_tooltip_owner
        if box then
            if not (G and G.GAME and G.GAME.blind == blind
                and owner and owner.jh_boss_tooltip_attached
                and owner.hovering and not box.REMOVED
                and not G.OVERLAY_MENU and not (G.SETTINGS and G.SETTINGS.paused))
            then
                JH.close_live_tooltip_overlay()
            elseif type(box.draw) == 'function' then
                JH.drawing_live_tooltip_overlay = true
                box:draw()
                JH.drawing_live_tooltip_overlay = false
            end
        end
        return result
    end
end

function JH.clear_boss_tooltip(sprite)
    if not sprite or not sprite.jh_boss_tooltip_attached then return end
    -- The Blind and its animated chip may both receive hover events. Only
    -- one owns the live popup at a time; free that ownership on teardown.
    local blind = G and G.GAME and G.GAME.blind
    if blind and blind.jh_live_hover_owner == sprite then
        blind.jh_live_hover_owner = nil
    end
    JH.close_live_tooltip_overlay(sprite)
    -- The popup belongs to the node that was hovered. Remove it BEFORE
    -- restoring the original hover methods or dropping the config fields:
    -- otherwise UIBox descendants can keep receiving move() in the old HUD.
    if sprite.children and sprite.children.h_popup then
        Node.stop_hover(sprite)
    end
    sprite.hover = sprite.jh_original_hover
    sprite.stop_hover = sprite.jh_original_stop_hover
    sprite.jh_original_hover = nil
    sprite.jh_original_stop_hover = nil
    sprite.jh_boss_tooltip_attached = nil
    if sprite.states and sprite.jh_original_states then
        sprite.states.hover.can = sprite.jh_original_states.hover
        sprite.states.drag.can = sprite.jh_original_states.drag
        sprite.states.collide.can = sprite.jh_original_states.collide
    end
    sprite.jh_original_states = nil
    sprite.hovering = false
    sprite.hover_tilt = 0
    if sprite.config then
        sprite.config.force_focus = sprite.jh_original_force_focus
        sprite.config.jh_tooltip_ante = nil
        sprite.config.jh_tooltip_key = nil
        sprite.config.jh_tooltip_mode = nil
        sprite.config.jh_tooltip_slot = nil
        sprite.config.h_popup = sprite.jh_original_h_popup
        sprite.config.h_popup_config = sprite.jh_original_h_popup_config
    end
    sprite.jh_original_force_focus = nil
    sprite.jh_original_h_popup = nil
    sprite.jh_original_h_popup_config = nil
end

local function is_current(sprite)
    if not (sprite and sprite.config and G and G.GAME) then return false end
    if sprite.config.jh_tooltip_ante ~= JH.ante() then return false end
    if #JH.history() == 0 and sprite.config.jh_tooltip_mode ~= 'pvp_selection'
        and not (G.GAME.blind and G.GAME.blind.jh_virtual_boss) then return false end
    local key = sprite.config.jh_tooltip_key
    if sprite.config.jh_tooltip_mode == 'pvp_selection' then
        local slot = sprite.config.jh_tooltip_slot
        if not JH.pvp_slot(slot) then return false end
        local choices = G.GAME.round_resets.blind_choices or {}
        local actual = choices[slot]
        local shown = JH.is_boss_choice(actual) and actual ~= 'bl_mp_nemesis'
            and actual or JH.pvp_virtual_boss(JH.ante(), slot)
        return key == shown
    end
    if sprite.config.jh_tooltip_mode == 'live' then
        local blind = G.GAME.blind
        return blind and (not blind.disabled or blind.jh_base_disabled) and blind.jh_active
            and blind.config and blind.config.blind
            and (blind.config.blind.key == key or blind.jh_virtual_boss == key)
            and JH.is_stacking_blind(blind)
    end
    return key == boss_on_select(sprite.config.jh_tooltip_slot)
end

function JH.attach_boss_tooltip(sprite, center, mode, slot)
    if not (sprite and center and center.key and G and G.GAME
        and (#JH.history() > 0 or mode == 'pvp_selection'
            or (mode == 'live' and G.GAME.blind and G.GAME.blind.jh_virtual_boss))
        and G.P_BLINDS and G.P_BLINDS[center.key]) then
        return
    end
    mode = (mode == 'live' or mode == 'pvp_selection') and mode or 'selection'
    if mode == 'selection' then
        slot = slot or 'Boss'
        if slot ~= 'Boss' and not JH.option('all_blinds_are_bosses') and not JH.option('stack_on_all_blinds') then return end
        if (not center.boss and not JH.option('stack_on_all_blinds')) or center.key ~= boss_on_select(slot) then return end
    end
    if mode == 'pvp_selection' and not (slot and JH.pvp_slot(slot)) then return end
    if mode == 'live' then
        local blind = G.GAME.blind
        if not (blind and blind.jh_active and (not blind.disabled or blind.jh_base_disabled)
            and blind.config and blind.config.blind
            and (blind.config.blind.key == center.key or blind.jh_virtual_boss == center.key)) then return end
    end

    if not sprite.jh_boss_tooltip_attached then
        sprite.jh_original_hover = sprite.hover
        sprite.jh_original_stop_hover = sprite.stop_hover
        sprite.jh_original_force_focus = sprite.config and sprite.config.force_focus
        sprite.jh_original_h_popup = sprite.config and sprite.config.h_popup
        sprite.jh_original_h_popup_config = sprite.config and sprite.config.h_popup_config
        sprite.jh_original_states = {
            hover = sprite.states and sprite.states.hover and sprite.states.hover.can,
            drag = sprite.states and sprite.states.drag and sprite.states.drag.can,
            collide = sprite.states and sprite.states.collide and sprite.states.collide.can,
        }
        sprite.jh_boss_tooltip_attached = true
    end
    sprite.states = sprite.states or {}
    sprite.states.hover = sprite.states.hover or {}
    sprite.states.drag = sprite.states.drag or {}
    sprite.states.collide = sprite.states.collide or {}
    sprite.states.hover.can = true
    sprite.states.drag.can = false
    sprite.states.collide.can = true
    sprite.config = sprite.config or {}
    sprite.config.force_focus = true
    sprite.config.jh_tooltip_ante = JH.ante()
    sprite.config.jh_tooltip_key = center.key
    sprite.config.jh_tooltip_mode = mode
    sprite.config.jh_tooltip_slot = slot

    sprite.hover = function(self)
        if not is_current(self) then
            JH.clear_boss_tooltip(self)
            return
        end
        if (not G.CONTROLLER.dragging.target or G.CONTROLLER.using_touch)
            and not self.hovering and self.states.visible
        then
            -- The engine may hover either the Blind node or its animated
            -- badge during the fight. Prevent both paths making popups.
            local live_blind = mode == 'live' and G.GAME and G.GAME.blind
            if live_blind and live_blind.jh_live_hover_owner
                and live_blind.jh_live_hover_owner ~= self then return end
            -- Check badge position only once, to choose which side of the
            -- screen gets the independent tooltip. It is NEVER the anchor.
            local anchor = (mode == 'live' and live_blind and live_blind.children
                and live_blind.children.animatedSprite) or self
            local right_half = false
            if G.ROOM and G.ROOM.T and anchor.T
                and type(anchor.T.x) == 'number' then
                right_half = anchor.T.x + (anchor.T.w or 0) / 2 > (G.ROOM.T.x + G.ROOM.T.w * 0.5)
            end
            local available_width
            if G.ROOM and G.ROOM.T and anchor.T and type(anchor.T.x) == 'number' then
                local room = G.ROOM.T
                if right_half then
                    available_width = anchor.T.x - room.x - 0.25
                else
                    available_width = room.x + room.w - anchor.T.x - (anchor.T.w or 0) - 0.25
                end
            end
            if live_blind and G.ROOM and G.ROOM.T and anchor.T then
                -- Choose columns from the *actual* space beside the badge,
                -- not the entire room width. This prevents oversized panels
                -- from being pushed to a distant screen corner.
                local room = G.ROOM.T
                local gap, inset = 0.14, 0.09
                local left_space = anchor.T.x - room.x - gap - inset
                local right_space = room.x + room.w
                    - anchor.T.x - (anchor.T.w or 0) - gap - inset
                local minimum_panel_width = EFFECT_PANEL_WIDTH + 0.15
                if right_half and left_space < minimum_panel_width
                    and right_space > left_space then
                    right_half = false
                elseif not right_half and right_space < minimum_panel_width
                    and left_space > right_space then
                    right_half = true
                end
                available_width = math.max(minimum_panel_width,
                    right_half and left_space or right_space)
            end
            local function builder() return JH.create_boss_tooltip(self.config.jh_tooltip_key,
                self.config.jh_tooltip_mode == 'pvp_selection' or
                (self.config.jh_tooltip_mode == 'live' and G.GAME.blind.jh_virtual_boss ~= nil)
                or JH.option('stack_on_all_blinds'), available_width) end
            local popup = builder()
            if not popup then return end
            if live_blind then
                -- No Node.hover, hover_tilt or juice_up here: those used to
                -- make the popup tilt/float with its animated badge.
                if not JH.open_live_tooltip_overlay(self, live_blind, popup, right_half, anchor, builder) then
                    return
                end
                self.hovering = true
                live_blind.jh_live_hover_owner = self
            else
                -- Blind selection keeps the existing native hover behavior.
                self.hovering = true
                -- Keep the multi-panel preview steady rather than inheriting
                -- a hover tilt from its Small/Big/Boss badge.
                self.hover_tilt = 0
                play_sound('chips1', math.random() * 0.1 + 0.55, 0.12)
                self.config.h_popup = popup
                self.config.h_popup_config = {
                    align = right_half and 'cl' or 'cr',
                    offset = {x = right_half and -0.1 or 0.1, y = 0},
                    parent = anchor,
                }
                Node.hover(self)
                local box = self.children.h_popup
                if box then
                    box = JH.fit_effect_tooltip(box, builder, self.config.h_popup_config)
                    if box.states and box.states.collide then box.states.collide.can = false end
                    self.children.h_popup = box
                    local room = G.ROOM and G.ROOM.T
                    if room and box.T and box.alignment then
                        -- A full-width grid is anchored above/below the badge
                        -- rather than forced into a sliver beside the edge.
                        if (popup.jh_effect_count or 0) >= 4 then
                            box.alignment.type = anchor.T.y > room.y + room.h / 2 and 'tm' or 'bm'
                            box.alignment.offset.x = 0
                            box.alignment.offset.y = anchor.T.y > room.y + room.h / 2 and -0.12 or 0.12
                            box:align_to_major()
                        end
                        local x = math.max(room.x+0.1, math.min(box.T.x, room.x+room.w-box.T.w-0.1))
                        local y = math.max(room.y+0.1, math.min(box.T.y, room.y+room.h-box.T.h-0.1))
                        box.alignment.offset.x = box.alignment.offset.x + x - box.T.x
                        box.alignment.offset.y = box.alignment.offset.y + y - box.T.y
                        box:align_to_major()
                        if box.hard_set_T then box:hard_set_T(box.T.x, box.T.y, box.T.w, box.T.h) end
                    end
                end
            end
        end
    end
    sprite.stop_hover = function(self)
        local blind = mode == 'live' and G and G.GAME and G.GAME.blind
        if blind and blind.jh_live_hover_owner == self then
            blind.jh_live_hover_owner = nil
        end
        self.hovering = false
        self.hover_tilt = 0
        if mode == 'live' then
            JH.close_live_tooltip_overlay(self)
        else
            Node.stop_hover(self)
        end
    end
end

function JH.clear_live_boss_tooltip(blind)
    if not blind then return end
    if JH.live_tooltip_blind == blind then JH.close_live_tooltip_overlay() end
    JH.clear_boss_tooltip(blind)
    if blind.children then
        JH.clear_boss_tooltip(blind.children.animatedSprite)
    end
    blind.jh_live_hover_owner = nil
end

function JH.attach_live_boss_tooltip(blind)
    if not (G and G.GAME and G.GAME.blind == blind
        and blind and blind.jh_active and #blind.jh_active > 0
        and blind.config and blind.config.blind) then return end
    local center = blind.jh_virtual_boss and G.P_BLINDS[blind.jh_virtual_boss]
        or blind.config.blind
    local function attach()
        if not (G and G.GAME and G.GAME.blind == blind
            and blind.jh_active and (not blind.disabled or blind.jh_base_disabled)) then return end
        -- Balatro dispatches live-blind hover either to the Blind itself or
        -- to its animated sprite, depending on HUD/input state. Register both
        -- targets but give them one shared popup owner (see hover callback).
        -- This restores in-fight badge tooltips without overlapping popups.
        JH.attach_boss_tooltip(blind, center, 'live')
        if blind.children then
            JH.attach_boss_tooltip(blind.children.animatedSprite, center, 'live')
        end
    end
    attach()
    if G.E_MANAGER and Event then
        G.E_MANAGER:add_event(Event({
            trigger = 'after', delay = 0.2,
            blockable = false, blocking = false,
            func = function()
                attach()
                return true
            end,
        }))
    end
end

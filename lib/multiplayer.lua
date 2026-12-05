-- Balatro Multiplayer PvP 0.5.5 integration. No edits to Multiplayer itself.
-- This module is loaded after Multiplayer by our priority in metadata.json.
JH = JH or {}

if MP and create_UIBox_blind_choice then
    local previous = create_UIBox_blind_choice
    local function find_blind_badge(node)
        if type(node) ~= 'table' then return nil end
        local c = node.config
        local obj = c and c.object
        if obj and type(obj.define_draw_steps) == 'function' and obj.states then
            return obj
        end
        if type(node.nodes) == 'table' then
            for _, child in ipairs(node.nodes) do
                local found = find_blind_badge(child)
                if found then return found end
            end
        end
        return nil
    end

    function create_UIBox_blind_choice(slot, run_info, ...)
        local result = previous(slot, run_info, ...)
        slot = slot or 'Small'
        if JH.pvp_slot(slot) then
            local r = G.GAME.round_resets
            local key = r.blind_choices and r.blind_choices[slot]
            local current = key == 'bl_mp_nemesis' and JH.pvp_virtual_boss(JH.ante(), slot)
                or (not JH.is_boss_choice(key) and JH.pvp_virtual_boss(JH.ante(), slot) or key)
            if JH.is_boss_choice(current) then
                local sprite = find_blind_badge(result)
                if sprite then
                    -- The sprite may display a Nemesis chip. The hover panels
                    -- show the actual active boss effects instead.
                    JH.attach_boss_tooltip(sprite, G.P_BLINDS[current],
                        'pvp_selection', slot)
                end
            end
        end
        return result
    end
end

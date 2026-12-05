JH = JH or {}

function JH.crimson_debuff(card)
    local blind = G and G.GAME and G.GAME.blind
    return blind and blind.jh_active and blind.jh_effects and blind.jh_effects.crimson
        and (not blind.disabled or blind.jh_base_disabled)
        and card and card.area == G.jokers and card.ability and card.ability.jh_crimson_chosen
end

function JH.clear_crimson(blind)
    for _, card in ipairs(G.jokers and G.jokers.cards or {}) do
        if card.ability and card.ability.jh_crimson_chosen then
            card.ability.jh_crimson_chosen = nil
            blind:debuff_card(card)
        end
    end
end

function JH.restore_crimson(blind, saved)
    local state = blind.jh_effects
    if not (state and state.crimson) then return end
    local marked = false
    for index, card in ipairs(G.jokers and G.jokers.cards or {}) do
        card.ability = card.ability or {}
        if saved and saved.crimson_chosen then
            card.ability.jh_crimson_chosen = saved.crimson_chosen[index] == true or nil
        end
        if card.ability.jh_crimson_chosen then
            state.crimson_card = card
            marked = true
        end
    end
    -- Pre-fix saves did not record our source. Preserve the serialized debuff
    -- instead of toggling it off/on and reapplying hand-size/discard modifiers.
    if not marked and not (saved and saved.crimson_chosen) then
        for _, card in ipairs(G.jokers and G.jokers.cards or {}) do
            if card.debuff and not (card.ability.crimson_heart_chosen
                or (card.ability.perishable and (card.ability.perish_tally or 0) <= 0))
                and not JH.modded_card_debuff(blind, card) then
                card.ability.jh_crimson_chosen = true
                state.crimson_card = card
                break
            end
        end
    end
    if state.crimson_card then state.crimson_ready = saved and saved.crimson_ready == true or false end
end

function JH.rotate_crimson(blind)
    local state = blind.jh_effects
    if not (state and state.crimson and state.crimson_ready and G.jokers) then return end
    local prior = state.crimson_card
    JH.clear_crimson(blind)
    local choices, fallback = {}, {}
    for _, card in ipairs(G.jokers.cards) do
        -- Re-evaluate other debuff sources; never clear them directly.
        blind:debuff_card(card)
        if not card.debuff then
            fallback[#fallback + 1] = card
            if card ~= prior then choices[#choices + 1] = card end
        end
    end
    if #choices == 0 then choices = fallback end
    local chosen = #choices > 0 and pseudorandom_element(choices, pseudoseed('jh_crimson')) or nil
    state.crimson_card = chosen
    if chosen then
        chosen.ability.jh_crimson_chosen = true
        blind:debuff_card(chosen)
    end
    state.crimson_ready = false
end

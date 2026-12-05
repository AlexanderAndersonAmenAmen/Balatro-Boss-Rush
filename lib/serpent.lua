-- Optional Handsome Devils-style hand-size cap. Disabled: vanilla's three
-- cards after a play/discard, even when the hand is already full.
JH = JH or {}

function JH.serpent_hand_space(requested)
    local amount = math.max(0, math.floor(tonumber(requested) or 0))
    if not JH.option('serpent_tweak') then return amount end
    if not (G and G.hand and G.hand.config) then return amount end
    local limit = tonumber(G.hand.config.card_limit)
    if not limit then return amount end
    local in_hand = G.hand.cards and #G.hand.cards or 0
    return math.min(amount, math.max(0, limit - in_hand))
end

-- The vanilla Serpent is still the base boss on its own Ante and on
-- rerolls. Override that blind as well as the copy inside the stack.
SMODS.Blind:take_ownership('serpent', {
    modifies_draw = true,
    loc_txt = {
        name = 'The Serpent',
        text = {'After Play or Discard,', '#1#'},
    },
    loc_vars = function(self)
        return {vars = {JH.option('serpent_tweak') and 'draw up to 3 cards' or 'always draw 3 cards'}}
    end,
    collection_loc_vars = function(self)
        return {vars = {JH.option('serpent_tweak') and 'draw up to 3 cards' or 'always draw 3 cards'}}
    end,
    calculate = function(self, blind, context)
        if context and context.drawing_cards and G and G.GAME and G.GAME.current_round
            and ((G.GAME.current_round.hands_played or 0) ~= 0
                or (G.GAME.current_round.discards_used or 0) ~= 0) then
            return { cards_to_draw = JH.serpent_hand_space(3) }
        end
    end,
}, true)

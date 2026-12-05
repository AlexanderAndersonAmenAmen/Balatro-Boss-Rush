-- Balatro can still try to move a CardArea through an existing UIElement
-- during the same frame that UIBox:remove() has destroyed that area.
-- CardArea:remove() intentionally sets .cards = nil; calling the original
-- :move() afterwards leads to CardArea:align_cards() iterating nil.
-- Ignore ONLY card areas that have actually lost their card list. Do not
-- recreate it: doing so would revive removed areas and leak UI objects.
JH = JH or {}

if CardArea then
    local previous_move = CardArea.move
    if previous_move then
        function CardArea:move(dt, ...)
            if type(self.cards) ~= 'table' then return end
            return previous_move(self, dt, ...)
        end
    end

    -- Some UI refresh paths can call align_cards directly after detaching
    -- an area. Keep both entry points safe, including on the removal frame.
    local previous_align_cards = CardArea.align_cards
    if previous_align_cards then
        function CardArea:align_cards(...)
            if type(self.cards) ~= 'table' then return end
            return previous_align_cards(self, ...)
        end
    end
end

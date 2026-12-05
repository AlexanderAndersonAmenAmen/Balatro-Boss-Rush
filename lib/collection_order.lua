-- Steamodded replaces the vanilla Blind collection and uses this pool both
-- when opening it and when switching pages. Reorder BEFORE pagination.
-- Leave source objects, their order fields, filters and other collections alone.
local collection_pool = assert(SMODS.collection_pool,
    "Jimbo's Home: Steamodded collection_pool is unavailable")

function SMODS.collection_pool(base_pool, ...)
    local pool = collection_pool(base_pool, ...)
    if not (G and base_pool == G.P_BLINDS and type(pool) == 'table') then return pool end
    for i, blind in ipairs(pool) do
        if blind.key == 'bl_jh_exhausted' or blind == G.P_BLINDS.bl_jh_exhausted then
            if i ~= #pool then
                local ordered = {}
                for j, other in ipairs(pool) do
                    if j ~= i then ordered[#ordered + 1] = other end
                end
                ordered[#ordered + 1] = blind
                return ordered
            end
            break
        end
    end
    return pool
end

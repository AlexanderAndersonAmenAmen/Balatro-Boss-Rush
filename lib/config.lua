JH = JH or {}
JH.mod = SMODS.current_mod
JH.defaults = assert(SMODS.load_file('config.lua'))()
JH.mod.config = JH.mod.config or {}
local function copy_defaults(defaults, source)
    local out = {}
    source = type(source) == 'table' and source or {}
    for key, default in pairs(defaults) do
        if type(default) == 'table' then
            out[key] = copy_defaults(default, source[key])
        elseif type(source[key]) == 'boolean' then
            out[key] = source[key]
        else
            out[key] = default
        end
    end
    return out
end
for key, value in pairs(copy_defaults(JH.defaults, JH.mod.config)) do
    JH.mod.config[key] = value
end

JH.mod.credits_tab = function()
    local nodes = {}
    local lines = {
        "Jimbo's Home: Kars",
        'Bunco bosses: Firch and the Bunco team',
        'Firch, RENREN, Peas, minichibis, J.D.,',
        'Guwahavel, Ciirulean, ejwu',
        'Cryptid bosses: MathIsFun_ and',
        'the Cryptid / Balatro Discord communities',
    }
    for _, line in ipairs(lines) do
        nodes[#nodes + 1] = {n = G.UIT.R, config = {align = 'cm', padding = 0.045},
            nodes = {{n = G.UIT.T, config = {text = line, scale = 0.31, colour = G.C.UI.TEXT_LIGHT}}}}
    end
    return {n = G.UIT.ROOT, config = {align = 'cm', padding = 0.15, colour = G.C.BLACK}, nodes = nodes}
end
-- Modded Bosses wins when an old/hand-edited config contains both options.
if JH.mod.config.modded_bosses then JH.mod.config.ordered_bosses = false end
if JH.mod.config.all_blinds_are_bosses then
    JH.mod.config.stack_on_all_blinds = false
    JH.mod.config.ordered_bosses = false
end

function JH.copy_options(source)
    local options = copy_defaults(JH.defaults, source)
    if options.modded_bosses then options.ordered_bosses = false end
    if options.all_blinds_are_bosses then
        options.stack_on_all_blinds = false
        options.ordered_bosses = false
    end
    return options
end

function JH.boss_enabled(short_key)
    local options = G and G.GAME and G.GAME.jh_options or JH.mod.config
    local enabled = options.enabled_bosses
    return JH.defaults.enabled_bosses[short_key] ~= nil
        and not (type(enabled) == 'table' and enabled[short_key] == false)
end

function JH.save_config()
    if SMODS.save_mod_config then SMODS.save_mod_config(JH.mod) end
end

function JH.toggle_rule(key)
    if JH.mod.config[key] then
        if key == 'modded_bosses' then JH.mod.config.ordered_bosses = false end
        if key == 'ordered_bosses' then
            JH.mod.config.modded_bosses = false
            JH.mod.config.all_blinds_are_bosses = false
        end
        if key == 'all_blinds_are_bosses' then
            JH.mod.config.stack_on_all_blinds = false
            JH.mod.config.ordered_bosses = false
        end
        if key == 'stack_on_all_blinds' then JH.mod.config.all_blinds_are_bosses = false end
    end
    JH.save_config()
end

-- Vanilla create_toggle right-aligns its label independently of the row.
-- Keep its input/controller behavior, but align both containers to the left.
function JH.left_toggle(args)
    local node = create_toggle(args)
    node.config.align = 'cl'
    if node.nodes and node.nodes[1] and node.nodes[1].config then
        node.nodes[1].config.align = 'cl'
    end
    return node
end

function JH.ui_text(value, scale)
    return {n = G.UIT.R, config = {align = 'cl', padding = 0.04},
        nodes = {{n = G.UIT.T, config = {
            text = value, scale = scale or 0.3, colour = G.C.UI.TEXT_LIGHT,
        }}}}
end

function JH.option(key)
    local options = G and G.GAME and G.GAME.jh_options or JH.mod.config
    if key == 'ordered_bosses' and (options.modded_bosses or options.all_blinds_are_bosses) then return false end
    if key == 'stack_on_all_blinds' and options.all_blinds_are_bosses then return false end
    if type(options[key]) == 'boolean' then return options[key] end
    return JH.defaults[key]
end

JH.mod.config_tab = function()
    local nodes = {}
    local function text(value)
        nodes[#nodes + 1] = JH.ui_text(value)
    end
    local function toggle(label, key)
        nodes[#nodes + 1] = JH.left_toggle({
            label = label, ref_table = JH.mod.config, ref_value = key,
            active_colour = G.C.RED, scale = 0.8, label_scale = 0.35, w = 5.5,
            callback = function() JH.toggle_rule(key) end,
        })
    end
    text('Changes apply to new runs; saved runs keep their rules.')
    toggle("Start with Director's Cut", 'starting_directors_cut')
    toggle('Cap maximum Boss stack at 8', 'cap_boss_stack')
    toggle('All Blinds are Boss Blinds', 'all_blinds_are_bosses')
    toggle('Boss stack affects Small/Big Blinds', 'stack_on_all_blinds')
    toggle('Order (fixed Ante Boss pools)', 'ordered_bosses')
    toggle('Modded Bosses (10 additional bosses)', 'modded_bosses')
    toggle('Serpent tweak (respect hand size)', 'serpent_tweak')
    toggle('Boss Tag tweak (bank a free reroll)', 'boss_tag_tweak')
    text('Choose individual Bosses in the Modded Bosses tab.')
    text('Order and All Blinds are Boss Blinds exclude each other.')
    return {
        n = G.UIT.ROOT,
        config = {align = 'cl', padding = 0.15, r = 0.1, colour = G.C.BLACK},
        nodes = nodes,
    }
end

-- TTAC - Trade, Track and Contact Dashboard
-- Sweep, interrogate, triangulate and align manually or automated
-- UI dashboard with Overview, Contacts list, Event log and Settings tabs
-- Swipe the space, look at the possible contacts, auto-track the target and interrogate it
-- Included is a management dashboard for gas/liquid input/output Landingpad devices
-- Updated to latest gases update / March 19th 2026

-- ==================== SURFACE / UI SETUP ====================
local s = ss.ui.surface("main")
local view = "overview"
local W, H = 480, 272

local size = s:size()
if size then
    W = size.w or W
    H = size.h or H
end

local elapsed = 0

-- ==================== CONSTANTS ====================
local LT              = ic.enums.LogicType
local LST             = ic.enums.LogicSlotType
local LBM             = ic.enums.LogicBatchMethod
local hash            = ic.hash
local batch_read      = ic.batch_read
local batch_write     = ic.batch_write
local batch_read_name      = ic.batch_read_name
local batch_write_name     = ic.batch_write_name
local batch_read_slot_name = ic.batch_read_slot_name

-- ==================== CONFIG ====================
local DISH             = 439026183   -- satellite dish prefab hash fallback
local SWEEP_POWER      = 7000
local MIN_POWER        = 500
local MAX_POWER        = 7500
local DEFAULT_VERTICAL = 80
local POWER_EPSILON    = 0.1
local UI_RENDER_INTERVAL = 4
local MAX_CONTACT_SLOTS  = 32
local CONTACTS_PER_PAGE  = 10
local MAX_LOG_ENTRIES    = 50
local LOG_VIEW_ROWS      = 25
local CONTACT_RETENTION_SECONDS = 30 * 60
local CLEAR_CONTACT_SUPPRESS_TICKS = 12
local PRESSURE_TARGET_MAX = 50000

local OVERVIEW_GAS_BUTTONS = { "O2", "N", "CO2", "VOL", "POL", "H2O", "N2O", "CH4", "H2", "N2H4", "He", "Sil", "O3", "HCl" }
local OVERVIEW_LIQUID_BUTTONS = { "H2O", "O2", "CO2", "N", "NO2", "CH4", "H2", "N2H4", "ALC", "NaCl", "Sil", "HCl", "O3" }
local SETTINGS_MEDIUMS_6 = {
    { key = "h2o", label = "H2O" },
    { key = "o2", label = "O2" },
    { key = "co2", label = "CO2" },
    { key = "n", label = "N" },
    { key = "no2", label = "NO2" },
    { key = "ch4", label = "CH4" },
    { key = "h2", label = "H2" },
    { key = "n2h4", label = "N2H4" },
    { key = "alc", label = "ALC" },
    { key = "nacl", label = "NaCl" },
    { key = "sil", label = "Sil" },
    { key = "hcl", label = "HCl" },
    { key = "o3", label = "O3" },
    { key = "vol", label = "VOL" },
}
local SETTINGS_MEDIUMS_7 = {
    { key = "o2", label = "O2" },
    { key = "n", label = "N" },
    { key = "co2", label = "CO2" },
    { key = "vol", label = "VOL" },
    { key = "pol", label = "POL" },
    { key = "h2o", label = "H2O" },
    { key = "no2", label = "NO2" },
    { key = "ch4", label = "CH4" },
    { key = "h2", label = "H2" },
    { key = "n2h4", label = "N2H4" },
    { key = "he", label = "He" },
    { key = "sil", label = "Sil" },
    { key = "o3", label = "O3" },
    { key = "hcl", label = "HCl" },
}

local SETTINGS_DEVICE_FILTERS = {
    dish = {
        [-2138748650] = true,
        [439026183] = true,
        [1913391845] = true,
    },
    gas_input = {
        [817945707] = true,
    },
    gas_output = {
        [-1100218307] = true,
    },
    liquid_input = {
        [-1216167727] = true,
    },
    liquid_output = {
        [-1788929869] = true,
    },
    pump_liquid = {
        [-1051805505] = true,
        [-771864690] = true,
        [-454028979] = true,
    },
    pump_gas = {
        [1310794736] = true,
        [-444554524] = true,
        [-321403609] = true,
    },
    pressure_regulator = {
        [-1803339184] = true,
        [209854039] = true,
    },
    volume_regulator = {
        [482248766] = true,
        [-999845230] = true,
    },
}

local MEM_PREFAB_DISH = 300
local MEM_NAMEHASH_DISH = 301
local MEM_PREFAB_GAS_INPUT = 302
local MEM_NAMEHASH_GAS_INPUT = 303
local MEM_PREFAB_GAS_OUTPUT = 304
local MEM_NAMEHASH_GAS_OUTPUT = 305
local MEM_PREFAB_LIQUID_INPUT = 306
local MEM_NAMEHASH_LIQUID_INPUT = 307
local MEM_PREFAB_LIQUID_OUTPUT = 308
local MEM_NAMEHASH_LIQUID_OUTPUT = 309
local MEM_BASE_PUMP_LIQUID = 310
local MEM_BASE_VOLUME_REGULATOR = MEM_BASE_PUMP_LIQUID + (#SETTINGS_MEDIUMS_6 * 2)
local MEM_BASE_PUMP_GAS = MEM_BASE_VOLUME_REGULATOR + (#SETTINGS_MEDIUMS_6 * 2)
local MEM_BASE_PRESSURE_REGULATOR = MEM_BASE_PUMP_GAS + (#SETTINGS_MEDIUMS_7 * 2)
local MEM_BASE_CONTACT_TIMESTAMP = 192
local MEM_ACTIVE_MEDIUM_GROUP = MEM_BASE_PRESSURE_REGULATOR + (#SETTINGS_MEDIUMS_7 * 2)
local MEM_ACTIVE_MEDIUM_INDEX = MEM_ACTIVE_MEDIUM_GROUP + 1
local MEM_GAS_PRESSURE_SETTING = MEM_ACTIVE_MEDIUM_INDEX + 1
local MEM_VOLUME_REGULATOR_PERCENT = MEM_GAS_PRESSURE_SETTING + 1
local MEM_AUTO_MODE = MEM_VOLUME_REGULATOR_PERCENT + 1

-- Backward-compatible aliases (default to first medium row).
MEM_PREFAB_PUMP_LIQUID = MEM_BASE_PUMP_LIQUID
MEM_NAMEHASH_PUMP_LIQUID = MEM_BASE_PUMP_LIQUID + 1
MEM_PREFAB_VOLUME_REGULATOR = MEM_BASE_VOLUME_REGULATOR
MEM_NAMEHASH_VOLUME_REGULATOR = MEM_BASE_VOLUME_REGULATOR + 1
MEM_PREFAB_PUMP_GAS = MEM_BASE_PUMP_GAS
MEM_NAMEHASH_PUMP_GAS = MEM_BASE_PUMP_GAS + 1
MEM_PREFAB_PRESSURE_REGULATOR = MEM_BASE_PRESSURE_REGULATOR
MEM_NAMEHASH_PRESSURE_REGULATOR = MEM_BASE_PRESSURE_REGULATOR + 1

local TRADER_TYPES = {
    { ids = { 649254485, 497640517 }, label = "Rare Items" },
    { id = -188927486,  label = "Genetics" },
    { ids = { -1374574351, 1733932539 }, label = "Ore" },
    { id = -1538064956, label = "Ice" },
    { ids = { 54412100, -1697182113 }, label = "Alloy" },
    { ids = { -82964957, 454209312 }, label = "Food" },
    { ids = { -1077922067, -1449290915 },label = "Hydroponics" },
    { ids = { -470575659, 716933343, 1533460045 }, label = "Gas" },
    { id = 175935584, label = "Construction" },
    { ids = { 135244511, -2097968514 }, label = "Liquid" },
    { ids = { -835711604, -1216778455 }, label = "Pipes" },
    { ids = { 1325142661, 2123902913, 1406185663, 1183920685 }, label = "Hardware" },
    { id = -1650376125, label = "Consumables" },
    { ids = { -1590718013, 2030058793, 907458993 }, label = "Appliance" },
    { id = 880259096, label = "Science" },
    { ids = { -392661769, 195473554, 1120581674}, label = "Tools and Suits" },
}

local CONTACT_TYPE_NAME_BY_ID = {
    [649254485]   = "RareItemsTrader",
    [-188927486]  = "GeneticsTrader",
    [-1374574351] = "OreTrader",
    [54412100]    = "AlloyTrader",
    [-82964957]   = "FoodTrader",
    [-1077922067] = "HydroponicsTrader",
    [-470575659]  = "GasTrader",
    [175935584]   = "ConstructionTrader",
    [135244511]   = "LiquidTrader",
    [1325142661]  = "HardwareTrader",
    [-1650376125] = "ConsumablesTrader",
    [-1590718013] = "ApplianceTrader",
    [1733932539] = "[MOD] Ore",
    [454209312] = "[MOD] Food",
    [880259096] = "[MOD] Science",
    [2123902913] = "[MOD] Machines",
    [-392661769] = "[MOD] Security",
    [1533460045] = "[MOD] Pollutant",
    [195473554] = "[MOD] Tools",
    [1120581674] = "[MOD] Suits",
    [-1697182113] = "[MOD] Alloy/Ingots",
    [-1449290915] = "[MOD] Hydroponics/Plants",
    [716933343] = "[MOD] Gas",
    [-835711604] = "[MOD] Liquid Pipes",
    [-1216778455] = "[MOD] Gas Pipes",
    [2030058793] = "[MOD] Parts",
    [907458993] = "[MOD] Furniture",
    [1183920685] = "[MOD] Logics",
    [-2097968514] = "[MOD] Liquids",
    [497640517] = "[MOD] Exotic/Rare",
    [-1538064956] = "[MOD] Ice",
    [1406185663] = "[MOD] Bulk",
}

local CONTACT_SHIP_NAMES_BY_ID = {
    [649254485]   = "Cosmic Curiosities",
    [-188927486]  = "Genetic Engineering",
    [-1374574351] = "More Ore Less / Asteroid Assayers / Cosmic Crush / Galactic Gravels / Nebula Nuggets / Orbit Ore Oasis / Stellar Stone Supply / Interstellar Excavators / Void Vein Vendors / Planetary Pebbles",
    [54412100]    = "All Alloys / Metal Mavens / AstroAlloy Emporium / Cosmic Forge / Galactic Metallurgy / OrbitOre Outfitters / Stellar Smelter / Interstellar Ingots / Nebula Nucleus / Space Alloy Specialists / Star Smelter",
    [-82964957]   = "Starlight Suppers / Galactic Groceries / Orbiting Organics / Cosmic Cuisine / Asteroid Eats / Nebula Nibbles / Stellar Snacks / Interstellar Ingredients / Space Spices / Void Vegetables / Planetary Produce",
    [-1077922067] = "Green Futures / AstroAgronomics / Stellar Sprouts / HydroHarvest Haven / Orbiting Orchards / Galactic Growers / CosmoCrop Connect / Space Sprout Suppliers / Nebula Nurturers / Star Seedlings / EcoSphere Essentials / Interstellar Irrigation",
    [-470575659]  = "GasForLess / AstroAether / Cosmic Clouds / Nebula Nectars / Orbiting Oxygens / Galactic Gases / Stellar Steam / Interstellar Inhalants / Void Vapors / Space Gas Station",
    [175935584]   = "Build INC",
    [135244511]   = "Payless Liquids / Frosty Barrels / Cosmic Concoctions / Galactic Gush / Nebula Nectars / Orbital Oceans / Stellar Streams / Interstellar Icicles / Void Vessels / Space Springs / Star Sippers",
    [1325142661]  = "Cosmic Tools and More / Galactic Gearworks / Stellar Supplies / OrbitOps Hardware / Interstellar Implements / Void Ventures / Asteroid Artisans / Space Spanners / Meteor Mechanics",
    [-1650376125] = "AstroMart / Cosmo's Convenience / StarStop / Nebula Necessities / Interstellar Essentials / Void Vending / Meteor Munchies",
    [-1590718013] = "Galactic Gadgets / Orbitron Appliances / Stellar Systems Store / Space Savvy Solutions / Interstellar Innovations / Void Visions / Asteroid Appliances / Meteor Mechanics",
    [1733932539]  = "(M) More Ores",
    [454209312] = "(M) Taste Like Chicken",
    [880259096] = "(M) To Infinity N Beyond",
    [2123902913] = "(M) Machine Head",
    [-392661769] = "(M) Taser Face",
    [1533460045] = "(M) Smoggers",
    [195473554] = "(M) Tool Shop",
    [1120581674] = "(M) Best Suited",
    [-1697182113] = "(M) Alloys N Ingots",
    [-1449290915] = "(M) Plants R Us",
    [716933343] = "(M) I Have Gas",
    [-835711604] = "(M) A to Z Liquids",
    [-1216778455] = "(M) Pressurized Pipes",
    [2030058793] = "(M) Time to Build",
    [907458993] = "(M) Home Furnishings",
    [1183920685] = "(M) Logical IKEA",
    [-2097968514] = "(M) Spill on Isle 5",
    [497640517] = "(M) Isn't it Exotic",
    [-1538064956] = "(M) I'm Melting",
    [1406185663] = "(M) Bulking Up",
}

-- ==================== STATE ====================
local status_text            = "RESET"
local last_sweep_horizontal  = 0
local sweep_vertical         = DEFAULT_VERTICAL
local initialized            = false
local samples                = {}
local tick_count             = 0
local banner_message         = "Idle"
local last_error_message     = ""
local runtime_error_count    = 0
local contacts_scroll_index  = 1
local event_log              = {}
local log_scroll_index       = 1
local track_slot_index       = -1
local active_track_slot      = -1
local clear_slot_index       = -1
local reset_requested        = false
local force_sweep_requested  = false
local manual_target_type_ids = nil
local manual_target_signal_id = nil
local manual_target_slot      = -1
local manual_target_label     = "none"
local selected_contact_slot  = -1
local cleared_contact_suppression_until = {}
local dish_render
local medium_control_visible = {}
local active_medium_button = "none"
last_applied_gas_pressure = nil
last_applied_volume_percent = nil
local settings_dropdown_selected = {
    dish = 0,
    gas_input = 0,
    gas_output = 0,
    liquid_input = 0,
    liquid_output = 0,
}
local settings_dropdown_open = {
    dish = "false",
    gas_input = "false",
    gas_output = "false",
    liquid_input = "false",
    liquid_output = "false",
}
local cached_settings_dropdowns = {}

for _, medium in ipairs(SETTINGS_MEDIUMS_6) do
    settings_dropdown_selected["pump_liquid_" .. medium.key] = 0
    settings_dropdown_selected["volume_regulator_" .. medium.key] = 0
    settings_dropdown_open["pump_liquid_" .. medium.key] = "false"
    settings_dropdown_open["volume_regulator_" .. medium.key] = "false"
end
for _, medium in ipairs(SETTINGS_MEDIUMS_7) do
    settings_dropdown_selected["pump_gas_" .. medium.key] = 0
    settings_dropdown_selected["pressure_regulator_" .. medium.key] = 0
    settings_dropdown_open["pump_gas_" .. medium.key] = "false"
    settings_dropdown_open["pressure_regulator_" .. medium.key] = "false"
end

local settings_sub = "main"

local ui_snapshot = {
    idle                    = 0,
    power                   = 0,
    horizontal              = 0,
    vertical                = 0,
    signal_id               = -1,
    slot_index              = -1,
    contact_type_id         = -1,
    signal_strength         = -1,
    interrogation_progress  = 0,
    minimum_watts           = 0,
    watts_reaching          = 0,
    best_filter             = -1,
}

local ui_handles = {}
local ui_needs_rebuild = true
local last_rendered_view = nil
local last_rendered_settings_sub = nil
local last_contacts_signature = ""
local last_log_signature = ""
local last_overview_pressure_fill_w = -1

local function reset_ui_handles()
    ui_handles = {}
end

local function remember_ui_handle(id, handle)
    if id == nil or handle == nil then
        return handle
    end
    ui_handles[id] = handle
    return handle
end

local function set_ui_props(id, props)
    local handle = ui_handles[id]
    if handle ~= nil and props ~= nil then
        handle:set_props(props)
    end
end

local function set_ui_style(id, style)
    local handle = ui_handles[id]
    if handle ~= nil and style ~= nil then
        handle:set_style(style)
    end
end

local function mark_ui_dirty()
    ui_needs_rebuild = true
end

-- ==================== COLOR PALETTE ====================
local C = {
    bg           = "#0B1020",
    panel        = "#151B31",
    panel_alt    = "#10172B",
    header       = "#1A1F38",
    accent       = "#1CF2B5",
    cyan         = "#38BDF8",
    blue         = "#60A5FA",
    text         = "#E2E8F0",
    muted        = "#94A3B8",
    dim          = "#64748B",
    green        = "#33ff66",
    yellow       = "#ffd166",
    orange       = "#f97316",
    red          = "#ff5d73",
    button       = "#26314F",
    button_active = "#335B91",
    button_danger = "#6D2637",
}

-- ==================== VERTICAL CALIBRATION LUT ====================
-- Block 60-285: raw vertical scan angle -> corrected sample angle
-- Block 286-511: corrected angle -> actuator angle
local VERTICAL_LUT = {
    [60] = 0.00144625,      [61] = 0.16805455,      [62] = 0.33810336,
    [63] = 0.51181754,      [64] = 0.68915302,      [65] = 0.8701779,
    [66] = 1.05486749,      [67] = 1.24335429,      [68] = 1.43563901,
    [69] = 1.63174665,      [70] = 1.83169499,      [71] = 2.03557004,
    [72] = 2.24335249,      [73] = 2.45510943,      [74] = 2.67090335,
    [75] = 2.89075666,      [76] = 3.11467762,      [77] = 3.34273975,
    [78] = 3.57495939,      [79] = 3.81132475,      [80] = 4.05195384,
    [81] = 4.29684493,      [82] = 4.54605722,      [83] = 4.79954103,
    [84] = 5.05740871,      [85] = 5.31965548,      [86] = 5.58632793,
    [87] = 5.85741912,      [88] = 6.13304859,      [89] = 6.41312092,
    [90] = 6.69774901,      [91] = 6.98695529,      [92] = 7.28075202,
    [93] = 7.57913967,      [94] = 7.8821245,       [95] = 8.18986755,
    [96] = 8.50215627,      [97] = 8.81921621,      [98] = 9.14098098,
    [99] = 9.46748137,      [100] = 9.79874477,     [101] = 10.13474282,
    [102] = 10.47550295,    [103] = 10.82637283,    [104] = 11.17148433,
    [105] = 11.5266221,     [106] = 11.88664317,    [107] = 12.25147556,
    [108] = 12.62109645,    [109] = 12.9955551,     [110] = 13.37483251,
    [111] = 13.75894071,    [112] = 14.14788655,    [113] = 14.5416363,
    [114] = 14.94016977,    [115] = 15.34350078,    [116] = 15.75164451,
    [117] = 16.16450012,    [118] = 16.58214897,    [119] = 17.0045332,
    [120] = 17.43160555,    [121] = 17.86337229,    [122] = 18.29982595,
    [123] = 18.74084021,    [124] = 19.1865012,     [125] = 19.63674399,
    [126] = 20.09146599,    [127] = 20.55072925,    [128] = 21.01443346,
    [129] = 21.48250472,    [130] = 21.95496963,    [131] = 22.43171837,
    [132] = 22.91270778,    [133] = 23.39792976,    [134] = 23.88727332,
    [135] = 24.38072386,    [136] = 24.87812965,    [137] = 25.37955964,
    [138] = 25.88481416,    [139] = 26.39392546,    [140] = 26.90676043,
    [141] = 27.42322417,    [142] = 27.94333243,    [143] = 28.46688169,
    [144] = 28.99387881,    [145] = 29.52416203,    [146] = 30.05770308,
    [147] = 30.59436798,    [148] = 31.13412566,    [149] = 31.67677326,
    [150] = 32.22227705,    [151] = 32.77054427,    [152] = 33.32152736,
    [153] = 33.87486179,    [154] = 34.43076394,    [155] = 34.9889414,
    [156] = 35.54929444,    [157] = 36.11175048,    [158] = 36.67617159,
    [159] = 37.24242884,    [160] = 37.81048595,    [161] = 38.38003336,
    [162] = 38.95112616,    [163] = 39.52356575,    [164] = 40.09731445,
    [165] = 40.6723552,     [166] = 41.24784899,    [167] = 41.82443184,
    [168] = 42.40175869,    [169] = 42.97971991,    [170] = 43.55809242,
    [171] = 44.13679314,    [172] = 44.7157351,     [173] = 45.29473238,
    [174] = 45.87361675,    [175] = 46.45231957,    [176] = 47.03069102,
    [177] = 47.60858072,    [178] = 48.18593408,    [179] = 48.76255617,
    [180] = 49.3383049,     [181] = 49.91304384,    [182] = 50.48672696,
    [183] = 51.05915337,    [184] = 51.6302142,     [185] = 52.19978296,
    [186] = 52.76778902,    [187] = 53.33401667,    [188] = 53.8983854,
    [189] = 54.46082878,    [190] = 55.02115154,    [191] = 55.57926603,
    [192] = 56.13508755,    [193] = 56.6885244,     [194] = 57.23886983,
    [195] = 57.78757371,    [196] = 58.33304168,    [197] = 58.87565793,
    [198] = 59.41529847,    [199] = 59.95201945,    [200] = 60.48544685,
    [201] = 61.01567352,    [202] = 61.54256594,    [203] = 62.06608245,
    [204] = 62.58604948,    [205] = 63.10251055,    [206] = 63.6152783,
    [207] = 64.12433167,    [208] = 64.62947173,    [209] = 65.13079862,
    [210] = 65.62822372,    [211] = 66.12155598,    [212] = 66.6108386,
    [213] = 67.0960263,     [214] = 67.57693764,    [215] = 68.05356918,
    [216] = 68.52595777,    [217] = 68.99397374,    [218] = 69.45759971,
    [219] = 69.9167197,     [220] = 70.37141299,    [221] = 70.82154841,
    [222] = 71.2671238,     [223] = 71.70806561,    [224] = 72.14440483,
    [225] = 72.57611078,    [226] = 73.00309846,    [227] = 73.42536391,
    [228] = 73.84296839,    [229] = 74.25573591,    [230] = 74.663783,
    [231] = 75.06703165,    [232] = 75.46555475,    [233] = 75.85916865,
    [234] = 76.24801872,    [235] = 76.63201308,    [236] = 77.0112402,
    [237] = 77.38561106,    [238] = 77.75518649,    [239] = 78.11986623,
    [240] = 78.47980767,    [241] = 78.83489475,    [242] = 79.18519724,
    [243] = 79.53067839,    [244] = 79.87136551,    [245] = 80.20728992,
    [246] = 80.53846228,    [247] = 80.86485947,    [248] = 81.18653565,
    [249] = 81.50350328,    [250] = 81.81578083,    [251] = 82.12336109,
    [252] = 82.42635526,    [253] = 82.72461813,    [254] = 83.01831692,
    [255] = 83.30740095,    [256] = 83.59198923,    [257] = 83.87201193,
    [258] = 84.14749349,    [259] = 84.41853789,    [260] = 84.68512939,
    [261] = 84.94730442,    [262] = 85.20505233,    [263] = 85.45848386,
    [264] = 85.70760071,    [265] = 85.95243902,    [266] = 86.19298452,
    [267] = 86.4293003,     [268] = 86.66141166,    [269] = 86.88935725,
    [270] = 87.11321596,    [271] = 87.33299867,    [272] = 87.54874246,
    [273] = 87.76042432,    [274] = 87.96818546,    [275] = 88.17192507,
    [276] = 88.37184145,    [277] = 88.56786099,    [278] = 88.76009121,
    [279] = 88.94846184,    [280] = 89.13311628,    [281] = 89.31409568,
    [282] = 89.49133603,    [283] = 89.66495025,    [284] = 89.83501193,
    [285] = 89.99843891,
    [286] = -0.003490346156599853,  [287] = 0.9432580007092084,
    [288] = 1.8457982887890414,     [289] = 2.7084486033196105,
    [290] = 3.5356037040817454,     [291] = 4.330587014278166,
    [292] = 5.096394286611643,      [293] = 5.83568979810123,
    [294] = 6.550341927268244,      [295] = 7.242598460505393,
    [296] = 7.914030218318265,      [297] = 8.566294478422801,
    [298] = 9.200720735339774,      [299] = 9.818318002813578,
    [300] = 10.420313448899934,     [301] = 11.007746780181826,
    [302] = 11.581339727844698,     [303] = 12.141992819355533,
    [304] = 12.690511156463092,     [305] = 13.227694793198166,
    [306] = 13.753848475129992,     [307] = 14.269711554824184,
    [308] = 14.775855617751679,     [309] = 15.272589749127018,
    [310] = 15.760597182938579,     [311] = 16.24018854546869,
    [312] = 16.711703292809,        [313] = 16.999397639929843,
    [314] = 17.632259529441793,     [315] = 18.0818040039295,
    [316] = 18.52469645920547,      [317] = 18.961269395391184,
    [318] = 19.391700072988634,     [319] = 19.816201266658172,
    [320] = 20.235025334387615,     [321] = 20.648398732504774,
    [322] = 21.05656203558826,      [323] = 21.459775075164558,
    [324] = 21.858116514531794,     [325] = 22.251852193563234,
    [326] = 22.64112363526067,      [327] = 23.026034773783927,
    [328] = 23.406866632272504,     [329] = 23.783569713749102,
    [330] = 24.156417359671853,     [331] = 24.525582436506294,
    [332] = 24.89112100184184,      [333] = 25.253260654239508,
    [334] = 25.612058712277275,     [335] = 25.967446416627368,
    [336] = 26.319753249527043,     [337] = 26.669049745051353,
    [338] = 27.01551434991424,      [339] = 27.358959716878623,
    [340] = 27.69972377743342,      [341] = 28.037877916598834,
    [342] = 28.373435208343817,     [343] = 28.7064917315155,
    [344] = 29.037212297694385,     [345] = 29.365535869819233,
    [346] = 29.691585562235993,     [347] = 30.01556242660541,
    [348] = 30.337303473065244,     [349] = 30.657064538913133,
    [350] = 30.974845290052162,     [351] = 31.290682059379726,
    [352] = 31.6047633551083,       [353] = 31.916879339870956,
    [354] = 32.22741165566691,      [355] = 32.536176437485345,
    [356] = 32.84338564541639,      [357] = 33.14899236515583,
    [358] = 33.45308031909164,      [359] = 33.75573184909718,
    [360] = 34.05695049601035,      [361] = 34.35680437230449,
    [362] = 34.65533154474653,      [363] = 34.95258730025749,
    [364] = 35.248633586486335,     [365] = 35.54348720845127,
    [366] = 35.83723739160299,      [367] = 36.12981823825416,
    [368] = 36.42142543988622,      [369] = 36.711892811514154,
    [370] = 37.001544609830894,     [371] = 37.290146248524856,
    [372] = 37.577888926470024,     [373] = 37.86477069713526,
    [374] = 38.15081774159063,      [375] = 38.43610492321319,
    [376] = 38.72060178513104,      [377] = 39.004481585018546,
    [378] = 39.28755242732316,      [379] = 39.570055648262695,
    [380] = 39.85189886717954,      [381] = 40.13318781634345,
    [382] = 40.41400448053829,      [383] = 40.69422147242177,
    [384] = 40.97397723746555,      [385] = 41.25331993493705,
    [386] = 41.53218722095075,      [387] = 41.81073281320008,
    [388] = 42.08879244019582,      [389] = 42.36677297155833,
    [390] = 42.64435727436118,      [391] = 42.92166480076892,
    [392] = 43.1987817069954,       [393] = 43.475640008863735,
    [394] = 43.752382889713545,     [395] = 44.028970224906885,
    [396] = 44.30545438371346,      [397] = 44.581849199554114,
    [398] = 44.85822255649319,      [399] = 45.13456404659199,
    [400] = 45.410940233050106,     [401] = 45.687349221701595,
    [402] = 45.963834111135384,     [403] = 46.24041905153621,
    [404] = 46.517150863731544,     [405] = 46.794058538178724,
    [406] = 47.071143094515016,     [407] = 47.348442754846715,
    [408] = 47.626000095081224,     [409] = 47.90387728790802,
    [410] = 48.182050468680636,     [411] = 48.46059391692669,
    [412] = 48.73949634393975,      [413] = 49.01880448626535,
    [414] = 49.2985851818767,       [415] = 49.57882137939805,
    [416] = 49.85959336100251,      [417] = 50.14088819575109,
    [418] = 50.4227264852613,       [419] = 50.70524384895657,
    [420] = 50.98836204445157,      [421] = 51.27219605802772,
    [422] = 51.556698545498776,     [423] = 51.841958036532326,
    [424] = 52.12804651200119,      [425] = 52.41489352939917,
    [426] = 52.702666113026524,     [427] = 52.991269816862655,
    [428] = 53.280856045946905,     [429] = 53.57168957888827,
    [430] = 53.86298071000334,      [431] = 54.15557438426407,
    [432] = 54.44927841469739,      [433] = 54.74415124565868,
    [434] = 55.04015934055121,      [435] = 55.33747596706469,
    [436] = 55.63590484731094,      [437] = 55.93583605106076,
    [438] = 56.23704425132733,      [439] = 56.53969900725377,
    [440] = 56.84380029742093,      [441] = 57.14942334763065,
    [442] = 57.456599869202186,     [443] = 57.76540389488884,
    [444] = 58.0758868873579,       [445] = 58.38805759764563,
    [446] = 58.70211868411206,      [447] = 59.0179326068863,
    [448] = 59.33576282047123,      [449] = 59.65551384708634,
    [450] = 59.97725559335143,      [451] = 60.30121296064418,
    [452] = 60.62724231686983,      [453] = 60.95562057417487,
    [454] = 61.2862846734891,       [455] = 61.619276091674394,
    [456] = 61.95493083924015,      [457] = 62.29308483212465,
    [458] = 62.63382631828036,      [459] = 62.97730700862465,
    [460] = 63.323731353393995,     [461] = 63.6730668030675,
    [462] = 64.02530030093128,      [463] = 64.3807975127483,
    [464] = 64.73956916407786,      [465] = 65.10167935326189,
    [466] = 65.46723062292608,      [467] = 65.83631323861755,
    [468] = 66.20918388970404,      [469] = 66.585952561578,
    [470] = 66.96679790815699,      [471] = 67.35171186987895,
    [472] = 67.74099241898453,      [473] = 68.13462040452713,
    [474] = 68.5330434669504,       [475] = 68.936192768491,
    [476] = 69.34441596455908,      [477] = 69.757808148546,
    [478] = 70.17664853456202,      [479] = 70.6010374936493,
    [480] = 71.03146741844913,      [481] = 71.46807995885142,
    [482] = 71.91099645199805,      [483] = 72.36054597732249,
    [484] = 72.81704560587573,      [485] = 73.28108397112129,
    [486] = 73.75264799356532,      [487] = 74.2320956217022,
    [488] = 74.72021830999103,      [489] = 75.2168833293886,
    [490] = 75.72311442199845,      [491] = 76.23891423144933,
    [492] = 76.76506345438943,      [493] = 77.30226334423905,
    [494] = 77.85072004559126,      [495] = 78.41134411761897,
    [496] = 78.98514479574695,      [497] = 79.57252104170686,
    [498] = 80.1744951231131,       [499] = 80.79212564808063,
    [500] = 81.42643675750327,      [501] = 82.07872859876424,
    [502] = 82.7501753484615,       [503] = 83.44244504481667,
    [504] = 84.15717900643779,      [505] = 84.89637094871541,
    [506] = 85.66210934127007,      [507] = 86.45712699813426,
    [508] = 87.28426880832612,      [509] = 88.14699126221187,
    [510] = 89.04950151028244,      [511] = 90.00392019307642,
}

-- ==================== LOGGING and TIME ====================
local function game_time_parts()
    local gt = util.game_time()
    local gtH = math.floor(gt / 3600)
    local gtM = math.floor((gt % 3600) / 60)
    local gtS = math.floor((gt % 3600) % 60)
    return gtH, gtM, gtS
end

local function log_action(message)
    local gtH, gtM, gtS = game_time_parts()
    print("[DishCtrl] H" .. gtH .. " : M" .. gtM .. " : S" .. gtS .. " | " .. tostring(message))
    local entry = "[T" .. tostring(tick_count) .. "] " .. tostring(message)
    event_log[#event_log + 1] = entry
    if #event_log > MAX_LOG_ENTRIES then
        table.remove(event_log, 1)
    end
end

local function report_runtime_error(where, err)
    local msg = tostring(where) .. ": " .. tostring(err)
    if msg == last_error_message then return end
    last_error_message = msg
    runtime_error_count = runtime_error_count + 1
    banner_message = "ERR " .. tostring(runtime_error_count) .. ": " .. tostring(where)
    log_action("Runtime error in " .. tostring(where) .. " -> " .. tostring(err))
end

-- ==================== UTILITY FUNCTIONS ====================
local function clamp(value, min_value, max_value)
    if value < min_value then return min_value end
    if value > max_value then return max_value end
    return value
end

local function rad(degrees_value)
    return degrees_value * math.pi / 180
end

local function deg(radians_value)
    return radians_value * 180 / math.pi
end

local function approx(a, b, epsilon)
    return math.abs((a or 0) - (b or 0)) <= (epsilon or POWER_EPSILON)
end

local function fmt(value, decimals)
    if value == nil then return "--" end
    decimals = decimals or 1
    return string.format("%." .. decimals .. "f", value)
end

local function fmt_int(value)
    if value == nil then return "--" end
    return tostring(math.floor((value or 0) + 0.5))
end

local function ellipsize(text, max_chars)
    local s_text = tostring(text or "")
    if string.len(s_text) <= max_chars then return s_text end
    if max_chars <= 3 then return string.sub(s_text, 1, max_chars) end
    return string.sub(s_text, 1, max_chars - 3) .. "..."
end

local function wrap_ship_names(contact_type_id, max_chars)
    local ship_names = CONTACT_SHIP_NAMES_BY_ID[contact_type_id] or "Unknown ship names"
    local lines = {}
    local current = "Shipnames:"

    for name in string.gmatch(ship_names, "[^/]+") do
        local clean = string.gsub(name, "^%s+", "")
        clean = string.gsub(clean, "%s+$", "")
        if clean ~= "" then
            local candidate = current == "Shipnames:" and (current .. " " .. clean) or (current .. " / " .. clean)
            if string.len(candidate) <= max_chars then
                current = candidate
            else
                lines[#lines + 1] = current
                current = clean
            end
        end
    end

    if current ~= "" then
        lines[#lines + 1] = current
    end

    if #lines == 0 then
        lines[1] = "Shipnames: Unknown ship names"
    end
    return lines
end

local function status_color(text)
    if text == "ALIGN"  then return C.green  end
    if text == "TRACK"  then return C.green  end
    if text == "INTRGT" or text == "TRIANGULATE" then return C.yellow end
    if text == "SWEEP"  then return C.cyan   end
    return C.text
end

local function contact_type_name(contact_type_id)
    return CONTACT_TYPE_NAME_BY_ID[contact_type_id] or "UnknownContactType"
end

local function contact_type_label(contact_type_id)
    if contact_type_id == nil then
        return "UnknownContactType (--)"
    end
    return contact_type_name(contact_type_id) .. " (" .. tostring(contact_type_id) .. ")"
end

local function contact_type_label_compact(contact_type_id)
    if contact_type_id == nil then
        return "Unknown:--"
    end
    local name = contact_type_name(contact_type_id)
    local compact_name = name
    if string.len(compact_name) > 10 then
        compact_name = string.sub(compact_name, 1, 10)
    end
    return compact_name .. ":" .. tostring(contact_type_id)
end

local function contact_ship_names_str(contact_type_id)
    return CONTACT_SHIP_NAMES_BY_ID[contact_type_id] or "Unknown ship names"
end

local function device_list_safe()
    local ok, devices = pcall(device_list)
    if not ok or type(devices) ~= "table" then return {} end
    return devices
end

local function get_trader_type_ids(trader)
    if type(trader.ids) == "table" and #trader.ids > 0 then
        return trader.ids
    end
    return { trader.id }
end

local function list_has_value(values, needle)
    if type(values) ~= "table" then return false end
    for _, value in ipairs(values) do
        if value == needle then return true end
    end
    return false
end

local function ids_to_string(ids)
    if type(ids) ~= "table" then return "" end
    local parts = {}
    for i, id in ipairs(ids) do
        parts[i] = tostring(id)
    end
    return table.concat(parts, "/")
end

local function find_button_label_index(labels, target_label)
    for index, label in ipairs(labels or {}) do
        if label == target_label then
            return index
        end
    end
    return 0
end

local function active_medium_state()
    local group_value = math.floor(tonumber(mem_read(MEM_ACTIVE_MEDIUM_GROUP) or 0) or 0)
    local index = math.floor(tonumber(mem_read(MEM_ACTIVE_MEDIUM_INDEX) or 0) or 0)
    local group_name = group_value == 1 and "Gas" or (group_value == 2 and "Liquid" or "None")
    local labels = nil
    if group_name == "Gas" then
        labels = OVERVIEW_GAS_BUTTONS
    elseif group_name == "Liquid" then
        labels = OVERVIEW_LIQUID_BUTTONS
    end
    if labels == nil or index < 1 or index > #labels then
        return "None", "None"
    end
    return group_name, labels[index]
end

local function is_active_medium(group_name, label)
    local active_group, active_label = active_medium_state()
    return active_group == group_name and active_label == label
end

local function has_active_medium()
    local active_group = active_medium_state()
    return active_group ~= "None"
end

local function write_active_medium(group_name, index)
    local group_value = group_name == "Gas" and 1 or (group_name == "Liquid" and 2 or 0)
    write_mem(MEM_ACTIVE_MEDIUM_GROUP, group_value)
    write_mem(MEM_ACTIVE_MEDIUM_INDEX, index or 0)
end

local function clear_active_medium()
    write_mem(MEM_ACTIVE_MEDIUM_GROUP, 0)
    write_mem(MEM_ACTIVE_MEDIUM_INDEX, 0)
end

local function selected_medium_text()
    local active_group, active_label = active_medium_state()
    if active_group == "None" then
        return "None"
    end
    return active_group .. ": " .. active_label
end

local function medium_group_text(group_name)
    local active_group, active_label = active_medium_state()
    if active_group == group_name then
        return active_label
    end
    if active_group == "None" then
        return "None"
    end
    return "Locked by " .. active_group
end

local function medium_device_configured(base_address, medium_index)
    if medium_index == nil then return false end
    local mem_prefab, mem_namehash = medium_mem_pair(base_address, medium_index)
    local prefab = tonumber(mem_read(mem_prefab) or 0) or 0
    local namehash = tonumber(mem_read(mem_namehash) or 0) or 0
    return prefab ~= 0 and namehash ~= 0
end

local function medium_button_configured(group_name, label, op)
    local medium_index = medium_index_from_button(group_name, label)
    if medium_index == nil then return false end

    if group_name == "Gas" then
        if op == "minus" then
            return medium_device_configured(MEM_BASE_PUMP_GAS, medium_index)
        end
        return medium_device_configured(MEM_BASE_PRESSURE_REGULATOR, medium_index)
    end

    if op == "minus" then
        return medium_device_configured(MEM_BASE_PUMP_LIQUID, medium_index)
    end
    return medium_device_configured(MEM_BASE_VOLUME_REGULATOR, medium_index)
end

local function medium_button_colors(group_name, label)
    local minus_configured = medium_button_configured(group_name, label, "minus")
    local plus_configured = medium_button_configured(group_name, label, "plus")

    local minus_idle = minus_configured and "#4d1f2a" or "#130c10"
    local plus_idle = plus_configured and "#1a4f33" or "#0c1912"
    local minus_locked = minus_configured and "#231017" or "#100a0d"
    local plus_locked = plus_configured and "#10281b" or "#0a130d"
    local minus_active = minus_configured and "#b44659" or "#2f1a21"
    local plus_active = plus_configured and "#3ba86c" or "#1a3a2a"

    local active = is_active_medium(group_name, label)
    local any_active = has_active_medium()
    if active then
        if active_medium_button == "minus" then
            return minus_active, plus_locked
        end
        if active_medium_button == "plus" then
            return minus_locked, plus_active
        end
        return minus_locked, plus_locked
    end
    if any_active then
        return minus_locked, plus_locked
    end
    return minus_idle, plus_idle
end

local function medium_group_label_color(group_name)
    local active_group = active_medium_state()
    if active_group == "None" or active_group == group_name then
        return C.accent
    end
    return C.dim
end

local function medium_visibility_key(group_name, label, op)
    return tostring(group_name) .. "_" .. tostring(label) .. "_" .. tostring(op)
end

local function set_medium_visibility(group_name, label, visible)
    medium_control_visible[medium_visibility_key(group_name, label, "minus")] = visible
    medium_control_visible[medium_visibility_key(group_name, label, "plus")] = visible
end

local function update_medium_control_visibility()
    local active_group, active_label = active_medium_state()

    if active_group == "None" then
        for _, label in ipairs(OVERVIEW_GAS_BUTTONS) do
            set_medium_visibility("Gas", label, true)
        end
        for _, label in ipairs(OVERVIEW_LIQUID_BUTTONS) do
            set_medium_visibility("Liquid", label, true)
        end
        return
    end

    for _, label in ipairs(OVERVIEW_GAS_BUTTONS) do
        set_medium_visibility("Gas", label, active_group == "Gas" and active_label == label)
    end
    for _, label in ipairs(OVERVIEW_LIQUID_BUTTONS) do
        set_medium_visibility("Liquid", label, active_group == "Liquid" and active_label == label)
    end
end

local function medium_button_is_visible(group_name, label, op)
    local key = medium_visibility_key(group_name, label, op)
    local value = medium_control_visible[key]
    if value == nil then
        return true
    end
    return value
end

function medium_mem_pair(base_address, medium_index)
    local prefab_slot = base_address + ((medium_index - 1) * 2)
    return prefab_slot, prefab_slot + 1
end

function medium_key_from_label(label)
    local key = string.lower(tostring(label or ""))
    if key == "n2o" then key = "no2" end
    return key
end

function find_medium_index_by_key(mediums, key)
    for index, medium in ipairs(mediums or {}) do
        if medium.key == key then
            return index
        end
    end
    return nil
end

function medium_index_from_button(group_name, label)
    local key = medium_key_from_label(label)
    local mediums = group_name == "Gas" and SETTINGS_MEDIUMS_7 or SETTINGS_MEDIUMS_6
    for index, medium in ipairs(mediums or {}) do
        if medium.key == key then
            return index, key
        end
    end
    return nil, key
end

-- ==================== DEVICE I/O ====================
local function selected_device_hashes(mem_prefab, mem_namehash, fallback_prefab)
    local prefab = tonumber(mem_read(mem_prefab) or 0) or 0
    local namehash = tonumber(mem_read(mem_namehash) or 0) or 0
    if prefab ~= 0 and namehash ~= 0 then
        return prefab, namehash
    end
    if fallback_prefab ~= nil and fallback_prefab ~= 0 then
        return fallback_prefab, 0
    end
    return 0, 0
end

local function selected_device_read(mem_prefab, mem_namehash, logic, default_value)
    local prefab, namehash = selected_device_hashes(mem_prefab, mem_namehash, 0)
    if prefab == 0 then return default_value end

    local ok, value
    if namehash ~= 0 then
        ok, value = pcall(batch_read_name, prefab, namehash, logic, LBM.Sum)
    else
        ok, value = pcall(batch_read, prefab, logic, LBM.Sum)
    end
    if ok then return value end
    return default_value
end

function selected_device_write(mem_prefab, mem_namehash, logic, value)
    local prefab, namehash = selected_device_hashes(mem_prefab, mem_namehash, 0)
    if prefab == 0 then return false end

    local ok
    if namehash ~= 0 then
        ok = pcall(batch_write_name, prefab, namehash, logic, value)
    else
        ok = pcall(batch_write, prefab, logic, value)
    end
    return ok
end

function read_device_on(mem_prefab, mem_namehash)
    return (selected_device_read(mem_prefab, mem_namehash, LT.On, 0) or 0) >= 0.5
end

function write_device_on(mem_prefab, mem_namehash, state)
    return selected_device_write(mem_prefab, mem_namehash, LT.On, state and 1 or 0)
end

function toggle_device_on(mem_prefab, mem_namehash)
    local new_state = not read_device_on(mem_prefab, mem_namehash)
    write_device_on(mem_prefab, mem_namehash, new_state)
    return new_state
end

function write_medium_device_on(base_address, medium_index, state)
    local mem_prefab, mem_namehash = medium_mem_pair(base_address, medium_index)
    return write_device_on(mem_prefab, mem_namehash, state)
end

function toggle_medium_device_on(base_address, medium_index)
    local mem_prefab, mem_namehash = medium_mem_pair(base_address, medium_index)
    return toggle_device_on(mem_prefab, mem_namehash)
end

function clamp_gas_pressure_setting(value)
    return clamp(math.floor((tonumber(value) or 0) + 0.5), 1, PRESSURE_TARGET_MAX)
end

function clamp_volume_percent_setting(value)
    return clamp(math.floor((tonumber(value) or 0) + 0.5), 1, 100)
end

function gas_pressure_setting_value()
    local value = tonumber(read_mem(MEM_GAS_PRESSURE_SETTING)) or 0
    if value < 1 then
        value = 2000
        write_mem(MEM_GAS_PRESSURE_SETTING, value)
    end
    return clamp_gas_pressure_setting(value)
end

function volume_percent_setting_value()
    local value = tonumber(read_mem(MEM_VOLUME_REGULATOR_PERCENT)) or 0
    if value < 1 then
        value = 50
        write_mem(MEM_VOLUME_REGULATOR_PERCENT, value)
    end
    return clamp_volume_percent_setting(value)
end

function apply_regulator_setpoints_if_needed(force)
    local gas_pressure = gas_pressure_setting_value()
    local volume_percent = volume_percent_setting_value()
    if force ~= true and gas_pressure == last_applied_gas_pressure and volume_percent == last_applied_volume_percent then
        return
    end

    for index = 1, #SETTINGS_MEDIUMS_7 do
        local mem_prefab, mem_namehash = medium_mem_pair(MEM_BASE_PRESSURE_REGULATOR, index)
        selected_device_write(mem_prefab, mem_namehash, LT.Setting, gas_pressure)
    end
    for index = 1, #SETTINGS_MEDIUMS_6 do
        local mem_prefab, mem_namehash = medium_mem_pair(MEM_BASE_VOLUME_REGULATOR, index)
        selected_device_write(mem_prefab, mem_namehash, LT.Setting, volume_percent)
    end

    last_applied_gas_pressure = gas_pressure
    last_applied_volume_percent = volume_percent
end

local function safe_read(side, logic)
    if side == DISH then
        local prefab, namehash = selected_device_hashes(MEM_PREFAB_DISH, MEM_NAMEHASH_DISH, DISH)
        local ok, value
        if namehash ~= 0 then
            ok, value = pcall(batch_read_name, prefab, namehash, logic, LBM.Sum)
        else
            ok, value = pcall(batch_read, prefab, logic, LBM.Sum)
        end
        if ok then return value end
        return nil
    end
    local ok, value = pcall(batch_read, side, logic, LBM.Sum)
    if ok then return value end
    return nil
end

local function safe_write(side, logic, value)
    if side == DISH then
        local prefab, namehash = selected_device_hashes(MEM_PREFAB_DISH, MEM_NAMEHASH_DISH, DISH)
        local ok
        if namehash ~= 0 then
            ok = pcall(batch_write_name, prefab, namehash, logic, value)
        else
            ok = pcall(batch_write, prefab, logic, value)
        end
        return ok
    end
    local ok = pcall(batch_write, side, logic, value)
    return ok
end

local function yield_ticks(count)
    for _ = 1, count or 1 do
        elapsed = elapsed + 1
        tick_count = tick_count + 1
        if type(dish_render) == "function" and tick_count % UI_RENDER_INTERVAL == 0 then
            local ok_render, err_render = pcall(dish_render)
            if not ok_render then
                report_runtime_error("yield_ticks:render", err_render)
            end
        end
        ic.yield()
    end
end

-- ==================== STATUS / BANNER ====================
local function set_status(text)
    if text ~= status_text then
        log_action("State " .. tostring(status_text) .. " -> " .. tostring(text))
    end
    status_text = text
end

local function set_banner(text)
    banner_message = text
end

local function auto_mode_enabled()
    return (tonumber(read_mem(MEM_AUTO_MODE)) or 0) == 1
end

local function set_auto_mode(enabled)
    write_mem(MEM_AUTO_MODE, enabled and 1 or 0)
end

-- ==================== DISH CONTROL ====================
local function set_dish_power(power)
    safe_write(DISH, LT.Setting, clamp(power, MIN_POWER, MAX_POWER))
end

function read_mem(address)
    return mem_read(address) or 0
end

function write_mem(address, value)
    mem_write(address, value)
end

local LEGACY_MEM = {
    base_pump_liquid = 310,
    base_volume_regulator = 322,
    base_pump_gas = 334,
    base_pressure_regulator = 348,
    active_medium_group = 364,
    active_medium_index = 365,
    gas_pressure_setting = 366,
    volume_regulator_percent = 367,
    auto_mode = 368,
}

local function migrate_legacy_medium_layout_if_needed()
    if MEM_AUTO_MODE <= LEGACY_MEM.auto_mode then
        return
    end
    local function memory_range_has_nonzero(start_address, end_address)
        if start_address > end_address then return false end
        for address = start_address, end_address do
            if (tonumber(mem_read(address) or 0) or 0) ~= 0 then
                return true
            end
        end
        return false
    end

    local legacy_has_data = memory_range_has_nonzero(LEGACY_MEM.base_pump_liquid, LEGACY_MEM.auto_mode)
    if not legacy_has_data then
        return
    end
    local new_extension_has_data = memory_range_has_nonzero(LEGACY_MEM.auto_mode + 1, MEM_AUTO_MODE)
    if new_extension_has_data then
        return
    end

    local function copy_medium_pairs(old_base, old_count, new_base)
        for index = 1, old_count do
            local old_prefab, old_namehash = medium_mem_pair(old_base, index)
            local new_prefab, new_namehash = medium_mem_pair(new_base, index)
            write_mem(new_prefab, read_mem(old_prefab))
            write_mem(new_namehash, read_mem(old_namehash))
        end
    end

    copy_medium_pairs(LEGACY_MEM.base_pump_liquid, 6, MEM_BASE_PUMP_LIQUID)
    copy_medium_pairs(LEGACY_MEM.base_volume_regulator, 6, MEM_BASE_VOLUME_REGULATOR)
    copy_medium_pairs(LEGACY_MEM.base_pump_gas, 7, MEM_BASE_PUMP_GAS)
    copy_medium_pairs(LEGACY_MEM.base_pressure_regulator, 7, MEM_BASE_PRESSURE_REGULATOR)

    write_mem(MEM_ACTIVE_MEDIUM_GROUP, read_mem(LEGACY_MEM.active_medium_group))
    write_mem(MEM_ACTIVE_MEDIUM_INDEX, read_mem(LEGACY_MEM.active_medium_index))
    write_mem(MEM_GAS_PRESSURE_SETTING, read_mem(LEGACY_MEM.gas_pressure_setting))
    write_mem(MEM_VOLUME_REGULATOR_PERCENT, read_mem(LEGACY_MEM.volume_regulator_percent))
    write_mem(MEM_AUTO_MODE, read_mem(LEGACY_MEM.auto_mode))

    log_action("Migrated legacy medium memory layout to expanded table")
end

local function contact_base(slot_index)
    return math.max(0, math.floor(slot_index or 0)) * 6
end

local function contact_timestamp_address(slot_index)
    return MEM_BASE_CONTACT_TIMESTAMP + math.max(0, math.floor(slot_index or 0))
end

local function save_contact(slot_index, signal_id, contact_type_id, progress, minimum_watts, horizontal, vertical)
    local base = contact_base(slot_index)
    write_mem(base + 0, signal_id or -1)
    write_mem(base + 1, contact_type_id or -1)
    write_mem(base + 2, progress or 0)
    write_mem(base + 3, minimum_watts or 0)
    write_mem(base + 4, horizontal or 0)
    write_mem(base + 5, vertical or 0)
    write_mem(contact_timestamp_address(slot_index), util.game_time() or 0)
end

local function clear_contact(slot_index)
    local base = contact_base(slot_index)
    for i = 0, 5 do write_mem(base + i, 0) end
    write_mem(contact_timestamp_address(slot_index), 0)
end

local function suppress_cleared_contact(slot_index)
    local slot = math.floor(tonumber(slot_index) or -1)
    if slot < 0 then return end
    cleared_contact_suppression_until[slot] = tick_count + CLEAR_CONTACT_SUPPRESS_TICKS
end

local function contact_clear_suppressed(slot_index)
    local slot = math.floor(tonumber(slot_index) or -1)
    local expires_at = cleared_contact_suppression_until[slot]
    if expires_at == nil then
        return false
    end
    if tick_count > expires_at then
        cleared_contact_suppression_until[slot] = nil
        return false
    end
    return true
end

local function load_contact(slot_index)
    local base = contact_base(slot_index)
    return {
        signal_id       = read_mem(base + 0),
        contact_type_id = read_mem(base + 1),
        progress        = read_mem(base + 2),
        minimum_watts   = read_mem(base + 3),
        horizontal      = read_mem(base + 4),
        vertical        = read_mem(base + 5),
        saved_at        = tonumber(read_mem(contact_timestamp_address(slot_index))) or 0,
    }
end

local function list_saved_contacts()
    local contacts = {}
    for slot = 0, MAX_CONTACT_SLOTS - 1 do
        local record = load_contact(slot)
        if record.signal_id ~= 0 and record.signal_id ~= -1 then
            contacts[#contacts + 1] = {
                slot            = slot,
                signal_id       = record.signal_id,
                contact_type_id = record.contact_type_id,
                progress        = record.progress,
                minimum_watts   = record.minimum_watts,
                horizontal      = record.horizontal,
                vertical        = record.vertical,
            }
        end
    end
    return contacts
end

local function clear_all_saved_contacts()
    for slot = 0, MAX_CONTACT_SLOTS - 1 do
        clear_contact(slot)
    end
    cleared_contact_suppression_until = {}
end

local function purge_expired_contacts()
    local now = util.game_time() or 0
    for slot = 0, MAX_CONTACT_SLOTS - 1 do
        local record = load_contact(slot)
        if record.signal_id ~= 0 and record.signal_id ~= -1 then
            if record.saved_at <= 0 then
                write_mem(contact_timestamp_address(slot), now)
            elseif now - record.saved_at >= CONTACT_RETENTION_SECONDS then
                clear_contact(slot)
                if active_track_slot == slot then
                    active_track_slot = -1
                end
                if selected_contact_slot == slot then
                    selected_contact_slot = -1
                end
                log_action("Expired contact slot " .. tostring(slot) .. " after 30 minutes")
            end
        end
    end
end

-- ==================== TELEMETRY SNAPSHOT ====================
local function refresh_snapshot()
    ui_snapshot.idle                   = safe_read(DISH, LT.Idle) or 0
    ui_snapshot.power                  = safe_read(DISH, LT.Setting) or 0
    ui_snapshot.horizontal             = safe_read(DISH, LT.Horizontal) or 0
    ui_snapshot.vertical               = safe_read(DISH, LT.Vertical) or 0
    ui_snapshot.signal_id              = safe_read(DISH, LT.SignalID) or -1
    ui_snapshot.slot_index             = safe_read(DISH, LT.ContactSlotIndex) or -1
    ui_snapshot.contact_type_id        = safe_read(DISH, LT.ContactTypeId) or -1
    ui_snapshot.signal_strength        = safe_read(DISH, LT.SignalStrength) or -1
    ui_snapshot.interrogation_progress = safe_read(DISH, LT.InterrogationProgress) or 0
    ui_snapshot.minimum_watts          = safe_read(DISH, LT.MinimumWattsToContact) or 0
    ui_snapshot.watts_reaching         = safe_read(DISH, LT.WattsReachingContact) or 0
    ui_snapshot.best_filter            = safe_read(DISH, LT.BestContactFilter) or -1
end

-- ==================== CALIBRATION LUT HELPERS ====================
local function interpolate_vertical(base_address, raw_vertical)
    local raw_index = clamp(raw_vertical or 0, 0, 90) / 0.4
    local whole     = math.floor(raw_index)
    local frac      = raw_index - whole
    local address   = clamp(base_address + whole, base_address, base_address + 225)
    local a = VERTICAL_LUT[address] or 0
    local b = VERTICAL_LUT[math.min(address + 1, base_address + 225)] or a
    return a + ((b - a) * frac)
end

local function corrected_sample_vertical(raw_vertical)
    return interpolate_vertical(60, raw_vertical)
end

local function actuator_vertical(corrected_vertical)
    return interpolate_vertical(286, corrected_vertical)
end

-- ==================== TRIANGULATION ====================
local function reset_samples()
    samples = {}
end

local function angle_from_ratio(ratio)
    ratio = clamp(ratio or 0, 0, 1)
    if ratio >= 0.9  then return 32 - (ratio * 30) end
    if ratio >= 0.1  then return 24.6875 - (ratio * 21.875) end
    if ratio >= 0.05 then return 67.5 - (ratio * 450) end
    if ratio >= 0.01 then return 101.25 - (ratio * 1125) end
    return 190 - (ratio * 10000)
end

local function sample_unit_vector(horizontal, vertical)
    local corrected_vertical = corrected_sample_vertical(vertical)
    local h = rad(horizontal)
    local v = rad(corrected_vertical)
    local x = -math.cos(h) * math.sin(v)
    local y =  math.cos(v)
    local z =  math.sin(h) * math.sin(v)
    return x, y, z
end

local function push_sample(alpha_degrees, horizontal, vertical)
    if alpha_degrees <= 2 then return false end
    samples[#samples + 1] = {
        cos_alpha  = math.cos(rad(alpha_degrees)),
        horizontal = horizontal,
        vertical   = vertical,
    }
    return true
end

local function triangulate_and_align()
    if #samples < 3 then return false end
    local a = samples[1]
    local b = samples[2]
    local c = samples[3]
    local ax, ay, az = sample_unit_vector(a.horizontal, a.vertical)
    local bx, by, bz = sample_unit_vector(b.horizontal, b.vertical)
    local cx, cy, cz = sample_unit_vector(c.horizontal, c.vertical)
    local det = (ay * ((bx * cz) - (bz * cx))) - (az * ((bx * cy) - (by * cx))) + (ax * ((by * cz) - (bz * cy)))
    if approx(det, 0, 1e-9) then
        log_action("Triangulation failed: singular matrix")
        return false
    end
    local x_num = (((by * cz) - (bz * cy)) * c.cos_alpha) - (((ay * cz) - (az * cy)) * b.cos_alpha) + (((ay * bz) - (az * by)) * a.cos_alpha)
    local y_num = (((ax * bz) - (az * bx)) * a.cos_alpha) - (((ax * cz) - (az * cx)) * b.cos_alpha) - (((bx * cz) - (bz * cx)) * c.cos_alpha)
    local z_num = (((bx * cy) - (by * cx)) * c.cos_alpha) - (((ax * cy) - (ay * cx)) * b.cos_alpha) + (((ax * by) - (ay * bx)) * a.cos_alpha)
    local x = x_num / det
    local y = y_num / det
    local z = z_num / det
    local solved_horizontal = deg(math.atan(z, -x))
    local solved_vertical   = deg(math.atan(math.sqrt((x * x) + (z * z)), y))
    if solved_vertical < 0 or solved_vertical > 90 then return false end
    safe_write(DISH, LT.Horizontal, solved_horizontal)
    safe_write(DISH, LT.Vertical, actuator_vertical(solved_vertical))
    set_status("ALIGN")
    set_banner("Triangulation complete")
    log_action("Triangulated H=" .. fmt(solved_horizontal, 1) .. " V=" .. fmt(solved_vertical, 1))
    reset_samples()
    return true
end

-- ==================== CONTROLLER LOGIC ====================
local function binary_search_minimum_watts(expected_signal_id)
    local low  = MIN_POWER
    local high = MAX_POWER
    local best = MAX_POWER
    while low <= high do
        local mid = math.floor((low + high) / 2)
        set_dish_power(mid)
        yield_ticks(1)
        local current_signal_id = safe_read(DISH, LT.SignalID)
        if current_signal_id == expected_signal_id then
            best = mid
            high = mid - 1
        else
            low = mid + 1
        end
    end
    set_dish_power(MAX_POWER)
    return best
end

local function collect_samples(signal_id)
    local vertical        = safe_read(DISH, LT.Vertical) or DEFAULT_VERTICAL
    local horizontal_step = 0.8
    local vertical_step   = vertical < 45 and 0.4 or -0.4
    reset_samples()
    for _ = 1, 3 do
        local current_horizontal = safe_read(DISH, LT.Horizontal) or 0
        local current_vertical   = safe_read(DISH, LT.Vertical) or vertical
        safe_write(DISH, LT.Horizontal, current_horizontal + horizontal_step)
        safe_write(DISH, LT.Vertical,   current_vertical   + vertical_step)
        yield_ticks(1)
        if (safe_read(DISH, LT.SignalID) or -1) ~= signal_id then
            horizontal_step = horizontal_step * -0.5
        else
            local minimum_watts  = binary_search_minimum_watts(signal_id)
            local watts_reaching = safe_read(DISH, LT.WattsReachingContact) or 0
            local denominator    = math.max(minimum_watts, 1)
            local ratio          = clamp(watts_reaching / denominator, 0, 1)
            local alpha          = angle_from_ratio(ratio)
            push_sample(alpha,
                safe_read(DISH, LT.Horizontal) or current_horizontal,
                safe_read(DISH, LT.Vertical)   or current_vertical)
            horizontal_step = horizontal_step * -0.5
        end
    end
    return #samples >= 3
end

local function wait_for_interrogation(max_ticks)
    for _ = 1, max_ticks or 50 do
        local progress = math.abs(safe_read(DISH, LT.InterrogationProgress) or 0)
        if progress > 0 then return progress end
        yield_ticks(1)
    end
    return math.abs(safe_read(DISH, LT.InterrogationProgress) or 0)
end

local function ensure_interrogation_reset()
    safe_write(DISH, LT.Activate, 0)
    set_dish_power(MAX_POWER)
    local horizontal = safe_read(DISH, LT.Horizontal) or 0
    local vertical   = math.max(safe_read(DISH, LT.Vertical) or 0, 10)
    yield_ticks(1)
    safe_write(DISH, LT.Horizontal, horizontal)
    safe_write(DISH, LT.Vertical,   vertical)
    yield_ticks(1)
end

local function interrogate_contact(slot_index, signal_id)
    log_action("Interrogating slot " .. tostring(slot_index) .. " sig=" .. tostring(signal_id))
    set_status("MEASR")
    safe_write(DISH, LT.BestContactFilter, -1)
    set_dish_power(MAX_POWER)
    local progress_before = math.abs(safe_read(DISH, LT.InterrogationProgress) or 0)
    if progress_before < 1 then
        set_status("INTRGT")
        safe_write(DISH, LT.Activate, 0)
        yield_ticks(1)
        safe_write(DISH, LT.Activate, 1)
        yield_ticks(1)
        local started_progress = wait_for_interrogation(50)
        if started_progress <= 0 then
            safe_write(DISH, LT.Activate, 0)
            safe_write(DISH, LT.BestContactFilter, -1)
            set_banner("Interrogation did not start for slot " .. tostring(slot_index))
            log_action("Interrogation failed to start for slot " .. tostring(slot_index) .. " sig=" .. tostring(signal_id))
            return false
        end
    end
    local minimum_watts   = safe_read(DISH, LT.MinimumWattsToContact) or binary_search_minimum_watts(signal_id)
    local progress        = math.abs(safe_read(DISH, LT.InterrogationProgress) or 0)
    local contact_type_id = safe_read(DISH, LT.ContactTypeId) or -1
    local horizontal      = safe_read(DISH, LT.Horizontal) or 0
    local vertical        = safe_read(DISH, LT.Vertical) or DEFAULT_VERTICAL
    log_action("Detected contact type " .. contact_type_label(contact_type_id) .. " | Shipnames: " .. contact_ship_names_str(contact_type_id))
    if collect_samples(signal_id) then
        triangulate_and_align()
        horizontal = safe_read(DISH, LT.Horizontal) or horizontal
        vertical   = safe_read(DISH, LT.Vertical)   or vertical
    end
    save_contact(slot_index, signal_id, contact_type_id, progress, minimum_watts, horizontal, vertical)
    log_action(
        "Saved slot " .. tostring(slot_index) ..
        " type=" .. contact_type_label(contact_type_id) ..
        " prog=" .. fmt(progress, 2) ..
        " minW=" .. fmt_int(minimum_watts)
    )
    ensure_interrogation_reset()
    safe_write(DISH, LT.BestContactFilter, -1)
    set_banner("Saved contact in slot " .. tostring(slot_index))
    return true
end

local function handle_current_contact(force_refresh)
    local slot_index = safe_read(DISH, LT.ContactSlotIndex) or -1
    local signal_id  = safe_read(DISH, LT.SignalID) or -1
    if slot_index < 0 or signal_id < 0 then return false end
    if contact_clear_suppressed(slot_index) then return false end
    local record = load_contact(slot_index)
    if not force_refresh and record.signal_id == signal_id and record.progress >= 1 then
        return true
    end
    interrogate_contact(slot_index, signal_id)
    return true
end

local function capture_detected_contact()
    local slot_index       = safe_read(DISH, LT.ContactSlotIndex) or -1
    local signal_id        = safe_read(DISH, LT.SignalID) or -1
    local contact_type_id  = safe_read(DISH, LT.ContactTypeId) or -1
    local progress         = math.abs(safe_read(DISH, LT.InterrogationProgress) or 0)
    local minimum_watts    = safe_read(DISH, LT.MinimumWattsToContact) or 0
    local horizontal       = safe_read(DISH, LT.Horizontal) or 0
    local vertical         = safe_read(DISH, LT.Vertical) or DEFAULT_VERTICAL

    if slot_index < 0 or signal_id < 0 then
        return false
    end
    if contact_clear_suppressed(slot_index) then
        return false
    end

    local record = load_contact(slot_index)
    if record.signal_id == signal_id and record.contact_type_id == contact_type_id then
        return false
    end

    save_contact(slot_index, signal_id, contact_type_id, progress, minimum_watts, horizontal, vertical)
    log_action("Discovered slot " .. tostring(slot_index) .. " sig=" .. tostring(signal_id) .. " type=" .. contact_type_label(contact_type_id))
    return true
end

local function sweep_step()
    local current_horizontal = safe_read(DISH, LT.Horizontal) or 0
    safe_write(DISH, LT.Horizontal, current_horizontal + 90)
    if current_horizontal < last_sweep_horizontal then
        sweep_vertical = (sweep_vertical + 30) % 90
        if approx(sweep_vertical, 80, 0.1) then
            sweep_vertical = 80
        end
        safe_write(DISH, LT.Vertical, sweep_vertical)
    end
    last_sweep_horizontal = current_horizontal
end

local function initialize()
    if initialized then return end
    sweep_vertical        = DEFAULT_VERTICAL
    last_sweep_horizontal = safe_read(DISH, LT.Horizontal) or 0
    safe_write(DISH, LT.BestContactFilter, -1)
    safe_write(DISH, LT.Horizontal, last_sweep_horizontal)
    safe_write(DISH, LT.Vertical,   sweep_vertical)
    set_dish_power(SWEEP_POWER)
    set_status("RESET")
    set_banner("Controller initialized")
    log_action("Initialized V=" .. tostring(sweep_vertical) .. " H=" .. tostring(last_sweep_horizontal))
    apply_regulator_setpoints_if_needed(true)
    yield_ticks(1)
    initialized = true
end

local function process_requested_actions()
    if track_slot_index >= 0 then
        local slot = track_slot_index
        track_slot_index = -1
        active_track_slot = slot
        local record = load_contact(slot)
        safe_write(DISH, LT.Horizontal, record.horizontal)
        safe_write(DISH, LT.Vertical,   record.vertical)
        set_banner("Tracking slot " .. tostring(slot) .. " enabled")
        log_action("Tracking enabled for slot " .. tostring(slot) .. " H=" .. fmt(record.horizontal, 1) .. " V=" .. fmt(record.vertical, 1))
        return true
    end
    if clear_slot_index >= 0 then
        local slot = clear_slot_index
        clear_slot_index = -1
        clear_contact(slot)
        suppress_cleared_contact(slot)
        if active_track_slot == slot then
            active_track_slot = -1
            set_banner("Tracking stopped (cleared tracked slot)")
            log_action("Tracking stopped because slot " .. tostring(slot) .. " was cleared")
        end
        if selected_contact_slot == slot then
            selected_contact_slot = -1
        end
        contacts_scroll_index = 1
        set_banner("Cleared slot " .. tostring(slot))
        log_action("Cleared contact slot " .. tostring(slot))
        return true
    end
    if reset_requested then
        reset_requested = false
        clear_all_saved_contacts()
        initialized = false
        active_track_slot = -1
        selected_contact_slot = -1
        contacts_scroll_index = 1
        clear_slot_index = -1
        track_slot_index = -1
        manual_target_type_ids = nil
        manual_target_signal_id = nil
        manual_target_slot = -1
        manual_target_label = "none"
        active_medium_button = "none"
        medium_control_visible = {}
        cleared_contact_suppression_until = {}
        last_applied_gas_pressure = nil
        last_applied_volume_percent = nil
        safe_write(DISH, LT.BestContactFilter, -1)
        safe_write(DISH, LT.Activate, 0)
        reset_samples()
        set_banner("Controller reset (settings kept)")
        log_action("Controller reset + contact memory clear")
        return true
    end
    if force_sweep_requested then
        force_sweep_requested = false
        safe_write(DISH, LT.BestContactFilter, -1)
        set_status("SWEEP")
        sweep_step()
        set_banner("Forced sweep step")
        log_action("Forced sweep step")
        return true
    end
    return false
end

local function controller_tick()
    initialize()
    purge_expired_contacts()
    apply_regulator_setpoints_if_needed(false)
    process_requested_actions()

    if manual_target_signal_id ~= nil then
        local slot       = manual_target_slot
        local target_sig = manual_target_signal_id
        manual_target_signal_id = nil
        manual_target_slot      = -1

        local record = slot >= 0 and load_contact(slot) or nil
        if not record or record.signal_id == 0 or record.signal_id == -1 then
            set_banner("Slot " .. tostring(slot) .. " is empty - cannot interrogate")
            log_action("Manual interrogation aborted: slot " .. tostring(slot) .. " empty")
            return
        end

        set_status("INTRGT")
        set_banner("Aligning dish to slot " .. tostring(slot) .. "...")
        log_action("Aligning dish to slot " .. tostring(slot) .. " H=" .. fmt(record.horizontal,1) .. " V=" .. fmt(record.vertical,1))
        safe_write(DISH, LT.BestContactFilter, -1)
        safe_write(DISH, LT.Horizontal, record.horizontal)
        safe_write(DISH, LT.Vertical,   record.vertical)
        local align_timeout = 0
        repeat
            yield_ticks(1)
            align_timeout = align_timeout + 1
            local cur_h = safe_read(DISH, LT.Horizontal) or 0
            local cur_v = safe_read(DISH, LT.Vertical)   or 0
            local diff_h = math.abs(cur_h - record.horizontal)
            if diff_h > 180 then diff_h = 360 - diff_h end
            local diff_v = math.abs(cur_v - record.vertical)
            if diff_h < 0.5 and diff_v < 0.5 then break end
        until align_timeout >= 120 

        interrogate_contact(slot, target_sig)
        safe_write(DISH, LT.BestContactFilter, -1)
        set_banner("Re-interrogation complete for slot " .. tostring(slot))
        return
    end

    if manual_target_type_ids ~= nil then
        safe_write(DISH, LT.BestContactFilter, -1)
        local idle      = safe_read(DISH, LT.Idle) or 0
        local signal_id = safe_read(DISH, LT.SignalID) or -1
        if idle ~= 0 or signal_id < 0 then
            set_status("SWEEP")
            sweep_step()
            return
        end

        local contact_type_id = safe_read(DISH, LT.ContactTypeId) or -1
        if not list_has_value(manual_target_type_ids, contact_type_id) then
            set_status("SWEEP")
            sweep_step()
            return
        end

        local slot_index = safe_read(DISH, LT.ContactSlotIndex) or -1
        if slot_index < 0 then
            set_status("SWEEP")
            sweep_step()
            return
        end

        log_action("Manual interrogate match type=" .. contact_type_label(contact_type_id) .. " sig=" .. tostring(signal_id))
        interrogate_contact(slot_index, signal_id)
        manual_target_type_ids = nil
        manual_target_label = "none"
        safe_write(DISH, LT.BestContactFilter, -1)
        set_banner("Manual interrogation complete")
        return
    end

    if active_track_slot >= 0 then
        local record = load_contact(active_track_slot)
        if not record or record.signal_id == 0 or record.signal_id == -1 then
            log_action("Tracked slot " .. tostring(active_track_slot) .. " is empty; tracking stopped")
            active_track_slot = -1
        else
            safe_write(DISH, LT.BestContactFilter, -1)
            safe_write(DISH, LT.Horizontal, record.horizontal)
            safe_write(DISH, LT.Vertical,   record.vertical)

            local live_signal_id = safe_read(DISH, LT.SignalID) or -1
            local live_slot      = safe_read(DISH, LT.ContactSlotIndex) or -1
            if live_signal_id == record.signal_id and live_slot == active_track_slot then
                local live_type_id  = safe_read(DISH, LT.ContactTypeId) or record.contact_type_id
                local live_progress = math.abs(safe_read(DISH, LT.InterrogationProgress) or record.progress)
                local live_min_w    = safe_read(DISH, LT.MinimumWattsToContact) or record.minimum_watts
                local live_h        = safe_read(DISH, LT.Horizontal) or record.horizontal
                local live_v        = safe_read(DISH, LT.Vertical) or record.vertical
                save_contact(active_track_slot, record.signal_id, live_type_id, live_progress, live_min_w, live_h, live_v)
            end

            set_status("TRACK")
            return
        end
    end

    local idle      = safe_read(DISH, LT.Idle) or 0
    local signal_id = safe_read(DISH, LT.SignalID) or -1
    if idle ~= 0 or signal_id < 0 then
        set_status("SWEEP")
        sweep_step()
    else
        set_status("SWEEP")
        if auto_mode_enabled() then
            handle_current_contact(false)
        else
            capture_detected_contact()
        end
        sweep_step()
    end
end

-- ==================== UI HELPER ELEMENTS ====================
function render_button(id, x, y, w, h, text, color, on_click, visible, use_gradient)
    local apply_gradient = use_gradient == true or view == "contacts"
    local button_style = { bg = color, text = "#FFFFFF", font_size = 8 }
    if apply_gradient then
        button_style.gradient = "#222020"
        button_style.gradient_dir = "vertical"
    end

    remember_ui_handle(id, s:element({
        id = id,
        type = "button",
        rect = { unit = "px", x = x, y = y, w = w, h = h },
        props = { text = text, visible = visible == false and "false" or "true" },
        style = button_style,
        on_click = function()
            local ok, err = pcall(on_click)
            if not ok then
                report_runtime_error("click:" .. tostring(id), err)
            end
            mark_ui_dirty()
            if type(dish_render) == "function" then
                local ok_render, err_render = pcall(dish_render)
                if not ok_render then
                    report_runtime_error("render-after-click", err_render)
                end
            end
        end,
    }))
end

function render_panel(x, y, w, h, title, title_align)
    remember_ui_handle("panel_bg_" .. tostring(title), s:element({
        id = "panel_bg_" .. tostring(title),
        type = "panel",
        rect = { unit = "px", x = x, y = y, w = w, h = h },
        style = { bg = C.panel }
    }))
    remember_ui_handle("panel_title_" .. tostring(title), s:element({
        id = "panel_title_" .. tostring(title),
        type = "label",
        rect = { unit = "px", x = x + 10, y = y + 6, w = w - 20, h = 16 },
        props = { text = title },
        style = { font_size = 11, color = C.accent, align = title_align or "left" }
    }))
end

function render_label_value(x, y, label, value, value_color)
    remember_ui_handle("lbl_" .. tostring(label), s:element({
        id = "lbl_" .. tostring(label),
        type = "label",
        rect = { unit = "px", x = x, y = y, w = 110, h = 14 },
        props = { text = label },
        style = { font_size = 8, color = C.muted, align = "left" }
    }))
    remember_ui_handle("val_" .. tostring(label), s:element({
        id = "val_" .. tostring(label),
        type = "label",
        rect = { unit = "px", x = x + 112, y = y, w = 90, h = 14 },
        props = { text = value },
        style = { font_size = 8, color = value_color or C.text, align = "right" }
    }))
end

-- ==================== VIEW NAVIGATION ====================
function show_overview()
    view = "overview"
    contacts_scroll_index = 1
end

function show_contacts()
    view = "contacts"
end

function show_log()
    view = "log"
    log_scroll_index = 1
end

function show_settings()
    view = "settings"
    settings_sub = "main"
end

function show_settings_sub(sub)
    settings_sub = sub
end

function scroll_contacts_up()
    contacts_scroll_index = math.max(1, contacts_scroll_index - 1)
end

function scroll_contacts_down()
    local contacts  = list_saved_contacts()
    local max_start = math.max(1, (#contacts - CONTACTS_PER_PAGE) + 1)
    contacts_scroll_index = math.min(max_start, contacts_scroll_index + 1)
end

function scroll_log_up()
    log_scroll_index = math.max(1, log_scroll_index - 1)
end

function scroll_log_down()
    local max_start = math.max(1, (#event_log - LOG_VIEW_ROWS) + 1)
    log_scroll_index = math.min(max_start, log_scroll_index + 1)
end

function request_reset()         reset_requested = true;         set_banner("Reset requested")          end
function request_force_sweep()   force_sweep_requested = true;   set_banner("Forced sweep requested")   end
function request_toggle_auto_mode()
    local enabled = not auto_mode_enabled()
    set_auto_mode(enabled)
    set_banner("Auto mode " .. (enabled and "enabled" or "disabled"))
    log_action("Auto mode set to " .. (enabled and "ON" or "OFF"))
end
function request_reinterrogate()
    manual_target_type_ids = nil
    manual_target_signal_id = nil
    manual_target_slot = -1
    manual_target_label = "none"
    safe_write(DISH, LT.Activate, 0)
    safe_write(DISH, LT.BestContactFilter, -1)
    set_status("SWEEP")
    set_banner("Manual target canceled")
    log_action("Manual target canceled")
end
function request_stop_tracking()
    track_slot_index = -1
    if active_track_slot >= 0 then
        log_action("Tracking canceled for slot " .. tostring(active_track_slot))
    end
    active_track_slot = -1
    safe_write(DISH, LT.BestContactFilter, -1)
    set_status("SWEEP")
    set_banner("Tracking canceled; returned to sweep")
end

function request_toggle_io_device(label, mem_prefab, mem_namehash)
    local prefab, _ = selected_device_hashes(mem_prefab, mem_namehash, 0)
    if prefab == 0 then
        set_banner(tostring(label) .. " not configured")
        log_action(tostring(label) .. " toggle ignored (device not configured)")
        return
    end

    local new_state = toggle_device_on(mem_prefab, mem_namehash)
    set_banner(tostring(label) .. " -> " .. (new_state and "ON" or "OFF"))
    log_action(tostring(label) .. " set to " .. (new_state and "ON" or "OFF"))
end

function request_medium_adjust(group_name, label, delta)
    local labels = group_name == "Gas" and OVERVIEW_GAS_BUTTONS or OVERVIEW_LIQUID_BUTTONS
    local button_index = find_button_label_index(labels, label)
    local medium_index, medium_key = medium_index_from_button(group_name, label)
    if button_index <= 0 or medium_index == nil then
        set_banner("No mapped medium for " .. tostring(group_name) .. " " .. tostring(label))
        log_action("Overview mapping missing for " .. tostring(group_name) .. " label=" .. tostring(label) .. " key=" .. tostring(medium_key))
        return
    end

    local op = delta > 0 and "plus" or "minus"
    if not medium_button_configured(group_name, label, op) then
        clear_active_medium()
        active_medium_button = "none"
        update_medium_control_visibility()
        set_banner(tostring(group_name) .. " " .. tostring(label) .. " not configured")
        log_action("Overview control ignored (not configured) " .. tostring(group_name) .. " key=" .. tostring(medium_key) .. " op=" .. tostring(op))
        return
    end

    write_active_medium(group_name, button_index)

    local action = delta > 0 and "+" or "-"
    local turned_on = false

    if group_name == "Gas" then
        write_medium_device_on(MEM_BASE_PUMP_GAS, medium_index, false)
        write_medium_device_on(MEM_BASE_PRESSURE_REGULATOR, medium_index, false)
        if delta > 0 then
            turned_on = toggle_medium_device_on(MEM_BASE_PRESSURE_REGULATOR, medium_index)
        else
            turned_on = toggle_medium_device_on(MEM_BASE_PUMP_GAS, medium_index)
        end
    else
        write_medium_device_on(MEM_BASE_PUMP_LIQUID, medium_index, false)
        write_medium_device_on(MEM_BASE_VOLUME_REGULATOR, medium_index, false)
        if delta > 0 then
            turned_on = toggle_medium_device_on(MEM_BASE_VOLUME_REGULATOR, medium_index)
        else
            turned_on = toggle_medium_device_on(MEM_BASE_PUMP_LIQUID, medium_index)
        end
    end

    if not turned_on then
        clear_active_medium()
        active_medium_button = "none"
    else
        active_medium_button = delta > 0 and "plus" or "minus"
    end

    update_medium_control_visibility()

    set_banner(
        tostring(group_name) .. " " .. tostring(label) .. action .. " -> " ..
        (turned_on and "ON" or "OFF")
    )
    log_action(
        "Overview control " .. tostring(group_name) .. " key=" .. tostring(medium_key) ..
        " action=" .. action .. " state=" .. (turned_on and "ON" or "OFF")
    )
end

function request_select_contact(slot)
    selected_contact_slot = slot
    local record = load_contact(slot)
    set_banner("Selected slot " .. tostring(slot) .. " sig=" .. tostring(record.signal_id))
end

function request_manual_interrogate(trader)
    local target_ids = get_trader_type_ids(trader)
    manual_target_signal_id = nil
    manual_target_type_ids = target_ids
    manual_target_label = tostring(trader.label) .. " (" .. ids_to_string(target_ids) .. ")"
    safe_write(DISH, LT.BestContactFilter, -1)
    set_status("INTRGT")
    set_banner("Manual target: " .. tostring(trader.label))
    log_action("Manual interrogation requested for " .. tostring(trader.label) .. " (" .. ids_to_string(target_ids) .. ")")
end

function request_manual_interrogate_signal(signal_id, slot)
    manual_target_type_ids = nil
    manual_target_signal_id = signal_id
    manual_target_slot = slot
    manual_target_label = "none"
    safe_write(DISH, LT.BestContactFilter, -1)

    local record = load_contact(slot)
    if record then
        safe_write(DISH, LT.Horizontal, record.horizontal)
        safe_write(DISH, LT.Vertical,   record.vertical)
    end

    set_status("INTRGT")
    set_banner("Manual signal target: " .. tostring(signal_id))
    log_action("Manual interrogation requested for signal " .. tostring(signal_id) .. " (slot " .. tostring(slot) .. ")")
end

function request_interrogate_selected()
    if selected_contact_slot < 0 then
        set_banner("No selected contact")
        return
    end
    local record = load_contact(selected_contact_slot)
    if not record or record.signal_id == 0 or record.signal_id == -1 then
        set_banner("Selected slot is empty")
        return
    end
    request_manual_interrogate_signal(record.signal_id, selected_contact_slot)
end

-- ==================== UI RENDER SECTIONS ====================
function render_header()
    remember_ui_handle("hdr_panel", s:element({
        id = "hdr_panel",
        type = "panel",
        rect = { unit = "px", x = 8, y = 8, w = W - 16, h = 44 },
        style = { bg = C.header }
    }))
    remember_ui_handle("hdr_title", s:element({
        id = "hdr_title",
        type = "label",
        rect = { unit = "px", x = 18, y = 16, w = 350, h = 18 },
         props = { text = "TTAC - Trade, Track and Contact" },
        style = { font_size = 15, color = C.accent, align = "left" }
    }))
    remember_ui_handle("hdr_subtitle", s:element({
        id = "hdr_subtitle",
        type = "label",
        rect = { unit = "px", x = 18, y = 33, w = 240, h = 12 },
        props = { text = "Search  /  Triangulate  /  Interrogate" },
        style = { font_size = 7, color = C.dim, align = "left" }
    }))
    remember_ui_handle("hdr_state_label", s:element({
        id = "hdr_state_label",
        type = "label",
        rect = { unit = "px", x = W - 120, y = 10, w = 60, h = 14 },
        props = { text = "State" },
        style = { font_size = 8, color = C.muted, align = "left" }
    }))
    remember_ui_handle("hdr_state_value", s:element({
        id = "hdr_state_value",
        type = "label",
        rect = { unit = "px", x = W - 120, y = 20, w = 100, h = 18 },
        props = { text = status_text },
        style = { font_size = 13, color = status_color(status_text), align = "left" }
    }))
end

function render_tabs()
    render_button("tab_overview",  8,   58, 80, 18, "Overview",
        view == "overview"  and C.button_active or C.button, show_overview)
    render_button("tab_contacts",  92,  58, 80, 18, "Contacts",
        view == "contacts"  and C.button_active or C.button, show_contacts)
    render_button("tab_log",       176, 58, 80, 18, "Log",
        view == "log"       and C.button_active or C.button, show_log)
    render_button("tab_settings",  260, 58, 80, 18, "Settings",
        view == "settings"  and C.button_active or C.button, show_settings)
end

function render_actions(y, include_stop_tracking)
    local button_widths = { 70, 70, 70, 70, 80 }
    local gap = 10
    local total_w = 0
    for i, w in ipairs(button_widths) do
        total_w = total_w + w
        if i < #button_widths then
            total_w = total_w + gap
        end
    end
    local start_x = math.floor((W - total_w) / 2)
    local x1 = start_x
    local x2 = x1 + button_widths[1] + gap
    local x3 = x2 + button_widths[2] + gap
    local x4 = x3 + button_widths[3] + gap
    local x5 = x4 + button_widths[4] + gap
    local auto_enabled = auto_mode_enabled()

    if include_stop_tracking then
        render_button("btn_reset",     x1, y, 70, 18, "Reset",         C.button,        request_reset, nil, true)
        render_button("btn_auto",      x2, y, 70, 18, auto_enabled and "Auto ON" or "Auto OFF", auto_enabled and C.button_active or C.button, request_toggle_auto_mode, nil, true)
        render_button("btn_sweep",     x3, y, 70, 18, "Force Sweep",   C.button,        request_force_sweep, nil, true)
        render_button("btn_stoptrack", x4, y, 70, 18, "Stop Track",    C.button_danger, request_stop_tracking, nil, true)
        render_button("btn_retry",     x5, y, 80, 18, "Cancel Manual", C.button,        request_reinterrogate, nil, true)
    else
        render_button("btn_reset",     x1, y, 70, 18, "Reset",         C.button,        request_reset, nil, true)
        render_button("btn_auto",      x2, y, 70, 18, auto_enabled and "Auto ON" or "Auto OFF", auto_enabled and C.button_active or C.button, request_toggle_auto_mode, nil, true)
        render_button("btn_sweep",     x3, y, 70, 18, "Force Sweep",   C.button,        request_force_sweep, nil, true)
        render_button("btn_stoptrack", x4, y, 70, 18, "Stop Track",    C.button_danger, request_stop_tracking, nil, true)
        render_button("btn_retry",     x5, y, 80, 18, "Cancel Manual", C.button,        request_reinterrogate, nil, true)
    end
end

function overview_render_top_sections(panel_w)
    render_panel(8,            84, panel_w, 85, "Dish")
    render_panel(20 + panel_w, 84, panel_w, 85, "Live Contact")
    render_panel(8,           175, panel_w, 85, "Tracking")
    render_panel(20 + panel_w,175, panel_w, 85, "Controller")

    render_label_value(18, 108, "Idle",
        ui_snapshot.idle ~= 0 and "Yes" or "No",
        ui_snapshot.idle ~= 0 and C.green or C.yellow)
    render_label_value(18, 122, "Power",      fmt_int(ui_snapshot.power) .. " W", C.text)
    render_label_value(18, 136, "Horizontal", fmt(ui_snapshot.horizontal, 1) .. " deg", C.text)
    render_label_value(18, 150, "Vertical",   fmt(ui_snapshot.vertical, 1) .. " deg", C.text)

    render_label_value(30 + panel_w, 108, "Slot",
        ui_snapshot.slot_index >= 0 and tostring(ui_snapshot.slot_index) or "--", C.text)
    render_label_value(30 + panel_w, 118, "Signal ID",
        ui_snapshot.signal_id >= 0 and tostring(ui_snapshot.signal_id) or "None",
        ui_snapshot.signal_id >= 0 and C.green or C.dim)
    render_label_value(30 + panel_w, 146, "Type",
        contact_type_label(ui_snapshot.contact_type_id), C.text)
    render_label_value(30 + panel_w, 128, "Progress",
        fmt(math.abs(ui_snapshot.interrogation_progress), 2), C.text)

    local signal_strength = ui_snapshot.signal_strength
    render_label_value(18, 199, "Signal Strength", fmt(signal_strength, 2),
        signal_strength >= 2 and C.green or (signal_strength >= 0 and C.yellow or C.dim))
    render_label_value(18, 213, "Min Watts",   fmt_int(ui_snapshot.minimum_watts), C.text)
    render_label_value(18, 227, "Watt to Reach", fmt_int(ui_snapshot.watts_reaching), C.text)
    render_label_value(18, 241, "Samples",     tostring(#samples),
        #samples >= 3 and C.green or C.cyan)

    render_label_value(30 + panel_w, 199, "Filter",       tostring(ui_snapshot.best_filter), C.text)
    render_label_value(30 + panel_w, 213, "Sweep Vert",   fmt(sweep_vertical, 1) .. " deg", C.text)
    render_label_value(30 + panel_w, 227, "Last Sweep H", fmt(last_sweep_horizontal, 1) .. " deg", C.text)
    render_label_value(30 + panel_w, 241, "Tick",         tostring(tick_count), C.dim)
end

function overview_regulator_layout()
    local gas_rows = math.ceil(#OVERVIEW_GAS_BUTTONS / 3)
    local liquid_rows = math.ceil(#OVERVIEW_LIQUID_BUTTONS / 3)
    local control_rows = math.max(gas_rows, liquid_rows)
    local controls_top = 80
    local controls_row_step = 16
    local min_regulator_h = controls_top + ((control_rows - 1) * controls_row_step) + 22
    local regulator_bottom = H - 24
    local regulator_y = math.min(266, regulator_bottom - min_regulator_h)
    return {
        y = regulator_y,
        h = regulator_bottom - regulator_y,
        controls_top = controls_top,
        controls_row_step = controls_row_step,
    }
end

function overview_collect_metrics()
    local pressure_target = selected_device_read(MEM_PREFAB_PRESSURE_REGULATOR, MEM_NAMEHASH_PRESSURE_REGULATOR, LT.Setting, 0) or 0
    local pressure_current = selected_device_read(MEM_PREFAB_GAS_OUTPUT, MEM_NAMEHASH_GAS_OUTPUT, LT.Pressure, nil)
    if pressure_current == nil then
        pressure_current = selected_device_read(MEM_PREFAB_GAS_INPUT, MEM_NAMEHASH_GAS_INPUT, LT.Pressure, nil)
    end
    if pressure_current == nil then
        pressure_current = selected_device_read(MEM_PREFAB_VOLUME_REGULATOR, MEM_NAMEHASH_VOLUME_REGULATOR, LT.Pressure, 0)
    end

    local total_moles = selected_device_read(MEM_PREFAB_GAS_OUTPUT, MEM_NAMEHASH_GAS_OUTPUT, LT.TotalMoles, nil)
    if total_moles == nil then
        total_moles = selected_device_read(MEM_PREFAB_GAS_INPUT, MEM_NAMEHASH_GAS_INPUT, LT.TotalMoles, nil)
    end
    if total_moles == nil then
        total_moles = selected_device_read(MEM_PREFAB_VOLUME_REGULATOR, MEM_NAMEHASH_VOLUME_REGULATOR, LT.TotalMoles, 0)
    end

    local pressure_progress_pct = pressure_target > 0 and clamp((pressure_current / pressure_target) * 100, 0, 100) or 0
    local pressure_bar_w = W - 44
    local io_btn_w = 98
    local io_btn_gap = 8
    local io_total_w = (io_btn_w * 4) + (io_btn_gap * 3)

    return {
        pressure_target = pressure_target,
        pressure_current = pressure_current,
        total_moles = total_moles,
        pressure_progress_pct = pressure_progress_pct,
        pressure_bar_w = pressure_bar_w,
        pressure_fill_w = math.floor((pressure_bar_w * pressure_progress_pct) / 100),
        io_btn_w = io_btn_w,
        io_btn_gap = io_btn_gap,
        io_start_x = math.floor((W - io_total_w) / 2),
        gas_in_on = read_device_on(MEM_PREFAB_GAS_INPUT, MEM_NAMEHASH_GAS_INPUT),
        gas_out_on = read_device_on(MEM_PREFAB_GAS_OUTPUT, MEM_NAMEHASH_GAS_OUTPUT),
        liquid_in_on = read_device_on(MEM_PREFAB_LIQUID_INPUT, MEM_NAMEHASH_LIQUID_INPUT),
        liquid_out_on = read_device_on(MEM_PREFAB_LIQUID_OUTPUT, MEM_NAMEHASH_LIQUID_OUTPUT),
    }
end

function overview_render_adjust_pair(id_prefix, x, y, label, group_name)
    local minus_color, plus_color = medium_button_colors(group_name, label)
    render_button(id_prefix .. "_minus", x, y, 32, 14, label .. "-", minus_color, function()
        request_medium_adjust(group_name, label, -1)
    end, medium_button_is_visible(group_name, label, "minus"), true)
    render_button(id_prefix .. "_plus", x + 34, y, 32, 14, label .. "+", plus_color, function()
        request_medium_adjust(group_name, label, 1)
    end, medium_button_is_visible(group_name, label, "plus"), true)
end

function overview_render_regulator_panel(layout, metrics)
    update_medium_control_visibility()

    render_panel(8, layout.y, W - 16, layout.h, "Gas/Liquid In/Out", "center")
    remember_ui_handle("overview_pressure_label", s:element({
        id = "overview_pressure_label",
        type = "label",
        rect = { unit = "px", x = 18, y = layout.y + 42, w = 170, h = 12 },
        props = { text = "Pressure" },
        style = { font_size = 9, color = C.muted, align = "left" }
    }))
    remember_ui_handle("overview_pressure_value", s:element({
        id = "overview_pressure_value",
        type = "label",
        rect = { unit = "px", x = W - 170, y = layout.y + 42, w = 150, h = 12 },
        props = { text = fmt(metrics.pressure_progress_pct, 0) .. "%  " .. fmt(metrics.pressure_current, 1) .. "/" .. fmt(metrics.pressure_target, 1) .. " kPa" },
        style = { font_size = 9, color = C.text, align = "right" }
    }))
    render_button("overview_gas_in_toggle", metrics.io_start_x, layout.y + 26, metrics.io_btn_w, 12,
        "Gas In " .. (metrics.gas_in_on and "ON" or "OFF"),
        metrics.gas_in_on and "#2e6f47" or C.button,
        function() request_toggle_io_device("Gas Input", MEM_PREFAB_GAS_INPUT, MEM_NAMEHASH_GAS_INPUT) end,
        nil,
        true)
    render_button("overview_gas_out_toggle", metrics.io_start_x + (metrics.io_btn_w + metrics.io_btn_gap), layout.y + 26, metrics.io_btn_w, 12,
        "Gas Out " .. (metrics.gas_out_on and "ON" or "OFF"),
        metrics.gas_out_on and "#2e6f47" or C.button,
        function() request_toggle_io_device("Gas Output", MEM_PREFAB_GAS_OUTPUT, MEM_NAMEHASH_GAS_OUTPUT) end,
        nil,
        true)
    render_button("overview_liquid_in_toggle", metrics.io_start_x + ((metrics.io_btn_w + metrics.io_btn_gap) * 2), layout.y + 26, metrics.io_btn_w, 12,
        "Liq In " .. (metrics.liquid_in_on and "ON" or "OFF"),
        metrics.liquid_in_on and "#2e6f47" or C.button,
        function() request_toggle_io_device("Liquid Input", MEM_PREFAB_LIQUID_INPUT, MEM_NAMEHASH_LIQUID_INPUT) end,
        nil,
        true)
    render_button("overview_liquid_out_toggle", metrics.io_start_x + ((metrics.io_btn_w + metrics.io_btn_gap) * 3), layout.y + 26, metrics.io_btn_w, 12,
        "Liq Out " .. (metrics.liquid_out_on and "ON" or "OFF"),
        metrics.liquid_out_on and "#2e6f47" or C.button,
        function() request_toggle_io_device("Liquid Output", MEM_PREFAB_LIQUID_OUTPUT, MEM_NAMEHASH_LIQUID_OUTPUT) end,
        nil,
        true)
    remember_ui_handle("overview_pressure_bar_bg", s:element({
        id = "overview_pressure_bar_bg",
        type = "panel",
        rect = { unit = "px", x = 18, y = layout.y + 54, w = metrics.pressure_bar_w, h = 10 },
        style = { bg = C.header }
    }))
    remember_ui_handle("overview_pressure_bar_fill", s:element({
        id = "overview_pressure_bar_fill",
        type = "panel",
        rect = { unit = "px", x = 18, y = layout.y + 54, w = metrics.pressure_fill_w, h = 10 },
        style = { bg = metrics.pressure_progress_pct >= 90 and C.green or (metrics.pressure_progress_pct >= 50 and C.yellow or C.red) }
    }))
    remember_ui_handle("overview_gas_controls_label", s:element({
        id = "overview_gas_controls_label",
        type = "label",
        rect = { unit = "px", x = 18, y = layout.y + 70, w = 120, h = 10 },
        props = { text = "Gas Controls" },
        style = { font_size = 8, color = medium_group_label_color("Gas"), align = "left" }
    }))
    remember_ui_handle("overview_gas_total_moles_label", s:element({
        id = "overview_gas_total_moles_label",
        type = "label",
        rect = { unit = "px", x = 310, y = layout.y + 68, w = 116, h = 10 },
        props = { text = "TotalMoles " .. fmt(metrics.total_moles, 1) .. " mol" },
        style = { font_size = 8, color = C.muted, align = "right" }
    }))
    remember_ui_handle("overview_liquid_controls_label", s:element({
        id = "overview_liquid_controls_label",
        type = "label",
        rect = { unit = "px", x = 235, y = layout.y + 70, w = 120, h = 10 },
        props = { text = "Liquid Controls" },
        style = { font_size = 8, color = medium_group_label_color("Liquid"), align = "left" }
    }))

    local gas_visible_index = 0
    for index, label in ipairs(OVERVIEW_GAS_BUTTONS) do
        if medium_key_from_label(label) ~= "vol" then
            gas_visible_index = gas_visible_index + 1
            overview_render_adjust_pair("overview_gas_" .. tostring(index), 18 + (((gas_visible_index - 1) % 3) * 70), layout.y + layout.controls_top + (math.floor((gas_visible_index - 1) / 3) * layout.controls_row_step), label, "Gas")
        end
    end
    for index, label in ipairs(OVERVIEW_LIQUID_BUTTONS) do
        if medium_key_from_label(label) ~= "vol" then
            overview_render_adjust_pair("overview_liquid_" .. tostring(index), 235 + (((index - 1) % 3) * 70), layout.y + layout.controls_top + (math.floor((index - 1) / 3) * layout.controls_row_step), label, "Liquid")
        end
    end
end

function render_overview()
    local panel_w = math.floor((W - 28) / 2)
    overview_render_top_sections(panel_w)
    overview_render_regulator_panel(overview_regulator_layout(), overview_collect_metrics())
end

function contacts_compact_type_for_table(contact_type_id)
    local name = contact_type_name(contact_type_id)
    name = string.gsub(name, "Trader", "")
    name = string.gsub(name, "%[MOD%] ", "[M] ")
    return name
end

function contacts_table_layout()
    return {
        col_slot = 18,
        col_sig = 40,
        col_id = 80,
        col_type = 140,
        col_prog = 260,
        col_minw = 285,
        col_h = 315,
        col_v = 343,
    }
end

function contacts_render_manual_section()
    render_panel(8, 84, W - 16, 240)
    remember_ui_handle("manual_title", s:element({
        id = "manual_title",
        type = "label",
        rect = { unit = "px", x = 18, y = 84, w = W - 120, h = 12 },
        props = { text = "Manual Interrogate Target (press a trader button):" },
        style = { font_size = 8, color = C.accent, align = "left" }
    }))

    local btn_w = 66
    local btn_h = 10
    local gap_x = 4
    local gap_y = 2
    local start_x = 18
    local start_y = 96
    for idx, trader in ipairs(TRADER_TYPES) do
        local col = (idx - 1) % 6
        local row = math.floor((idx - 1) / 6)
        local x = start_x + (col * (btn_w + gap_x))
        local y = start_y + (row * (btn_h + gap_y))
        local trader_selected = false
        for _, trader_id in ipairs(get_trader_type_ids(trader)) do
            if list_has_value(manual_target_type_ids, trader_id) then
                trader_selected = true
                break
            end
        end
        render_button(
            "btn_trader_" .. tostring(idx),
            x,
            y,
            btn_w,
            btn_h,
            trader.label,
            trader_selected and C.button_active or C.button,
            function() request_manual_interrogate(trader) end
        )
    end

    remember_ui_handle("manual_current", s:element({
        id = "manual_current",
        type = "label",
        rect = { unit = "px", x = 18, y = 140, w = W - 120, h = 12 },
        props = { text = "Current target: " .. manual_target_label },
        style = { font_size = 8, color = C.muted, align = "left" }
    }))
end

function contacts_render_table_header(layout)
    s:element({
        id = "contacts_col_slot",
        type = "label",
        rect = { unit = "px", x = layout.col_slot, y = 156, w = 36, h = 12 },
        props = { text = "#" },
        style = { font_size = 8, color = C.muted, align = "left" }
    })
    s:element({
        id = "contacts_col_sig",
        type = "label",
        rect = { unit = "px", x = layout.col_sig, y = 156, w = 56, h = 12 },
        props = { text = "Signal" },
        style = { font_size = 8, color = C.muted, align = "left" }
    })
    s:element({
        id = "contacts_col_id",
        type = "label",
        rect = { unit = "px", x = layout.col_id, y = 156, w = 120, h = 12 },
        props = { text = "ID" },
        style = { font_size = 8, color = C.muted, align = "left" }
    })
    s:element({
        id = "contacts_col_type",
        type = "label",
        rect = { unit = "px", x = layout.col_type, y = 156, w = 118, h = 12 },
        props = { text = "Type" },
        style = { font_size = 8, color = C.muted, align = "left" }
    })
    s:element({
        id = "contacts_col_prog",
        type = "label",
        rect = { unit = "px", x = layout.col_prog, y = 156, w = 36, h = 12 },
        props = { text = "Prog" },
        style = { font_size = 8, color = C.muted, align = "left" }
    })
    s:element({
        id = "contacts_col_minw",
        type = "label",
        rect = { unit = "px", x = layout.col_minw, y = 156, w = 25, h = 12 },
        props = { text = "MinW" },
        style = { font_size = 8, color = C.muted, align = "center" }
    })
    s:element({
        id = "contacts_col_h",
        type = "label",
        rect = { unit = "px", x = layout.col_h, y = 156, w = 20, h = 12 },
        props = { text = "H" },
        style = { font_size = 8, color = C.muted, align = "center" }
    })
    s:element({
        id = "contacts_col_v",
        type = "label",
        rect = { unit = "px", x = layout.col_v, y = 156, w = 20, h = 12 },
        props = { text = "V" },
        style = { font_size = 8, color = C.muted, align = "center" }
    })
    s:element({
        id = "contacts_btn_header",
        type = "label",
        rect = { unit = "px", x = W - 82, y = 156, w = 92, h = 12 },
        props = { text = "Clr       Go         Sel" },
        style = { font_size = 8, color = C.muted, align = "left" }
    })
end

function contacts_render_rows(contacts, layout)
    for row = 1, CONTACTS_PER_PAGE do
        local index = contacts_scroll_index + row - 1
        local contact = contacts[index]
        local y = 170 + ((row - 1) * 12)
        local row_color = index % 2 == 0 and C.text or C.blue
        local slot = contact and contact.slot or -1

        remember_ui_handle("contacts_row_slot_" .. tostring(row), s:element({
            id = "contacts_row_slot_" .. tostring(row),
            type = "label",
            rect = { unit = "px", x = layout.col_slot, y = y, w = 36, h = 12 },
            props = { text = contact and ("#" .. tostring(slot)) or "", visible = contact and "true" or "false" },
            style = { font_size = 8, color = row_color, align = "left" }
        }))
        remember_ui_handle("contacts_row_sig_" .. tostring(row), s:element({
            id = "contacts_row_sig_" .. tostring(row),
            type = "label",
            rect = { unit = "px", x = layout.col_sig, y = y, w = 56, h = 12 },
            props = { text = contact and tostring(contact.signal_id) or "", visible = contact and "true" or "false" },
            style = { font_size = 8, color = row_color, align = "left" }
        }))
        remember_ui_handle("contacts_row_id_" .. tostring(row), s:element({
            id = "contacts_row_id_" .. tostring(row),
            type = "label",
            rect = { unit = "px", x = layout.col_id, y = y, w = 57, h = 12 },
            props = { text = contact and tostring(contact.contact_type_id) or "", visible = contact and "true" or "false" },
            style = { font_size = 8, color = row_color, align = "left" }
        }))
        remember_ui_handle("contacts_row_type_" .. tostring(row), s:element({
            id = "contacts_row_type_" .. tostring(row),
            type = "label",
            rect = { unit = "px", x = layout.col_type, y = y, w = 118, h = 12 },
            props = { text = contact and contacts_compact_type_for_table(contact.contact_type_id) or "", visible = contact and "true" or "false" },
            style = { font_size = 8, color = row_color, align = "left" }
        }))
        remember_ui_handle("contacts_row_prog_" .. tostring(row), s:element({
            id = "contacts_row_prog_" .. tostring(row),
            type = "label",
            rect = { unit = "px", x = layout.col_prog, y = y, w = 34, h = 12 },
            props = { text = contact and fmt(contact.progress, 2) or "", visible = contact and "true" or "false" },
            style = { font_size = 8, color = row_color, align = "left" }
        }))
        remember_ui_handle("contacts_row_minw_" .. tostring(row), s:element({
            id = "contacts_row_minw_" .. tostring(row),
            type = "label",
            rect = { unit = "px", x = layout.col_minw, y = y, w = 34, h = 12 },
            props = { text = contact and fmt_int(contact.minimum_watts) or "", visible = contact and "true" or "false" },
            style = { font_size = 8, color = row_color, align = "center" }
        }))
        remember_ui_handle("contacts_row_h_" .. tostring(row), s:element({
            id = "contacts_row_h_" .. tostring(row),
            type = "label",
            rect = { unit = "px", x = layout.col_h, y = y, w = 34, h = 12 },
            props = { text = contact and fmt(contact.horizontal, 1) or "", visible = contact and "true" or "false" },
            style = { font_size = 8, color = row_color, align = "left" }
        }))
        remember_ui_handle("contacts_row_v_" .. tostring(row), s:element({
            id = "contacts_row_v_" .. tostring(row),
            type = "label",
            rect = { unit = "px", x = layout.col_v, y = y, w = 34, h = 12 },
            props = { text = contact and fmt(contact.vertical, 1) or "", visible = contact and "true" or "false" },
            style = { font_size = 8, color = row_color, align = "left" }
        }))

        render_button("contacts_row_clr_" .. tostring(row), W - 90, y + 1, 24, 10, "Clr", C.button_danger, function()
            if slot >= 0 then
                clear_slot_index = slot
            end
        end, contact ~= nil)
        render_button("contacts_row_go_" .. tostring(row), W - 64, y + 1, 24, 10, "Go", C.button_active, function()
            if slot >= 0 then
                track_slot_index = slot
            end
        end, contact ~= nil)
        render_button("contacts_row_sel_" .. tostring(row), W - 38, y + 1, 24, 10, "Sel", C.button, function()
            if slot >= 0 then
                request_select_contact(slot)
            end
        end, contact ~= nil)
    end

    remember_ui_handle("contacts_empty", s:element({
        id = "contacts_empty",
        type = "label",
        rect = { unit = "px", x = 18, y = 168, w = W - 36, h = 16 },
        props = { text = "No saved contacts in chip memory.", visible = #contacts == 0 and "true" or "false" },
        style = { font_size = 9, color = C.dim, align = "left" }
    }))
end

function contacts_render_footer(contacts)
    remember_ui_handle("contacts_footer", s:element({
        id = "contacts_footer",
        type = "label",
        rect = { unit = "px", x = 18, y = 305, w = 200, h = 12 },
        props = { text = "Showing " .. contacts_scroll_index .. "-" .. math.min(#contacts, contacts_scroll_index + CONTACTS_PER_PAGE - 1) .. " of " .. #contacts },
        style = { font_size = 8, color = C.dim, align = "left" }
    }))
    render_button("btn_up",   W - 112, 300, 48, 18, "Up",   C.button, scroll_contacts_up)
    render_button("btn_down", W -  60, 300, 48, 18, "Down", C.button, scroll_contacts_down)
end

function contacts_render_selected_panel()
    local selected = selected_contact_slot >= 0 and load_contact(selected_contact_slot) or nil
    local selected_valid = selected and selected.signal_id ~= 0 and selected.signal_id ~= -1
    local ship_lines = selected_valid and wrap_ship_names(selected.contact_type_id, 76) or {}
    local selected_panel_y = 330
    local selected_panel_h = 75
    if selected_valid then
        selected_panel_h = math.max(75, 40 + (#ship_lines * 10))
        selected_panel_y = math.max(84, (H - 44) - selected_panel_h - 8)
    end

    render_panel(8, selected_panel_y, W - 16, selected_panel_h, "Selected Contact")
    if selected_valid then
        remember_ui_handle("selected_contact_info_1", s:element({
            id = "selected_contact_info_1",
            type = "label",
            rect = { unit = "px", x = 18, y = selected_panel_y + 25, w = W - 156, h = 12 },
            props = { text = ellipsize("Slot #" .. tostring(selected_contact_slot) .. "  Signal " .. tostring(selected.signal_id) .. "  " .. contact_type_label(selected.contact_type_id), 60) },
            style = { font_size = 8, color = C.text, align = "left" }
        }))
        for i, line in ipairs(ship_lines) do
            remember_ui_handle("selected_contact_info_2_" .. tostring(i), s:element({
                id = "selected_contact_info_2_" .. tostring(i),
                type = "label",
                rect = { unit = "px", x = 18, y = selected_panel_y + 37 + ((i - 1) * 10), w = W - 156, h = 10 },
                props = { text = line },
                style = { font_size = 7, color = C.dim, align = "left" }
            }))
        end
        render_button("selected_interrogate", W - 146, selected_panel_y + 5, 132, 26, "Interrogate Selected", C.button_active, request_interrogate_selected)
        return
    end

    remember_ui_handle("selected_contact_empty", s:element({
        id = "selected_contact_empty",
        type = "label",
        rect = { unit = "px", x = 18, y = selected_panel_y + 32, w = W - 36, h = 14 },
        props = { text = "No contact selected. Press Sel in the contacts table." },
        style = { font_size = 8, color = C.dim, align = "left" }
    }))
end

function render_contacts()
    local contacts  = list_saved_contacts()
    local max_start = math.max(1, (#contacts - CONTACTS_PER_PAGE) + 1)
    contacts_scroll_index = clamp(contacts_scroll_index, 1, max_start)

    local layout = contacts_table_layout()
    contacts_render_manual_section()
    contacts_render_table_header(layout)
    contacts_render_rows(contacts, layout)
    contacts_render_footer(contacts)
    contacts_render_selected_panel()

    render_actions(H - 44, true)
end

function render_log()
    local total     = #event_log
    local max_start = math.max(1, (total - LOG_VIEW_ROWS) + 1)
    log_scroll_index = clamp(log_scroll_index, 1, math.max(1, max_start))

    render_panel(8, 84, W - 16, 350, "Event Log")

    remember_ui_handle("log_empty", s:element({
        id = "log_empty",
        type = "label",
        rect = { unit = "px", x = 18, y = 138, w = W - 36, h = 16 },
        props = { text = "No events logged yet.", visible = total == 0 and "true" or "false" },
        style = { font_size = 9, color = C.dim, align = "left" }
    }))

    for row = 1, LOG_VIEW_ROWS do
        local idx   = total - (log_scroll_index + row - 2)
        local entry = event_log[idx]
        local y         = 108 + ((row - 1) * 12)
        local row_color = idx % 2 == 0 and C.text or C.muted
        remember_ui_handle("log_row_" .. tostring(row), s:element({
            id = "log_row_" .. tostring(row),
            type = "label",
            rect = { unit = "px", x = 18, y = y, w = W - 36, h = 12 },
            props = { text = entry or "", visible = entry and "true" or "false" },
            style = { font_size = 8, color = row_color, align = "left" }
        }))
    end

    local newest_index = total > 0 and total - (log_scroll_index - 1) or 0
    local oldest_index = math.max(1, total - (log_scroll_index + LOG_VIEW_ROWS - 2))
    remember_ui_handle("log_footer", s:element({
        id = "log_footer",
        type = "label",
        rect = { unit = "px", x = 18, y = 415, w = 200, h = 12 },
        props = { text = total > 0 and ("Showing latest " .. newest_index .. "-" .. oldest_index .. " of " .. total) or "Showing 0 of 0" },
        style = { font_size = 8, color = C.dim, align = "left" }
    }))
    render_button("log_up",   W - 112, 415, 48, 16, "Up",   C.button, scroll_log_up)
    render_button("log_down", W -  60, 415, 48, 16, "Down", C.button, scroll_log_down)
end

function settings_build_device_options(devices, filter_key)
    local filter_set = SETTINGS_DEVICE_FILTERS[filter_key]
    local options = { "Select" }
    local candidates = {}
    for i, dev in ipairs(devices) do
        local prefab_hash = tonumber(dev and dev.prefab_hash) or 0
        if filter_set ~= nil and filter_set[prefab_hash] == true then
            local label = tostring((dev and dev.display_name) or ("Device " .. tostring(i)))
            label = label:gsub("|", "/")
            options[#options + 1] = label
            candidates[#candidates + 1] = dev
        end
    end
    if #options == 1 then
        options[#options + 1] = "No devices found"
    end
    return options, candidates
end

function settings_write_selected_device(index, candidates, mem_prefab, mem_namehash)
    if index == 0 then
        write_mem(mem_prefab, 0)
        write_mem(mem_namehash, 0)
        return
    end
    local picked = candidates[index]
    if picked ~= nil then
        write_mem(mem_prefab, tonumber(picked.prefab_hash) or 0)
        write_mem(mem_namehash, tonumber(picked.name_hash) or 0)
    end
end

function settings_selected_index_from_saved_hashes(candidates, mem_prefab, mem_namehash)
    local saved_prefab = tonumber(read_mem(mem_prefab)) or 0
    local saved_namehash = tonumber(read_mem(mem_namehash)) or 0
    if saved_prefab == 0 or saved_namehash == 0 then
        return 0, saved_prefab, saved_namehash
    end
    for i, dev in ipairs(candidates) do
        local ph = tonumber(dev and dev.prefab_hash) or 0
        local nh = tonumber(dev and dev.name_hash) or 0
        if ph == saved_prefab and nh == saved_namehash then
            return i, saved_prefab, saved_namehash
        end
    end
    return -1, saved_prefab, saved_namehash
end

function settings_make_dropdown_row(panel_x, panel_w, row_y, row_h, id_prefix, filter_key, state_key, label, mem_prefab, mem_namehash)
    local cache = cached_settings_dropdowns[state_key]
    local options, candidates, selected_index
    if cache then
        options = cache.opts
        candidates = cache.cands
        selected_index = cache.sel
    else
        local saved_prefab   = tonumber(read_mem(mem_prefab))   or 0
        local saved_namehash = tonumber(read_mem(mem_namehash)) or 0
        options = { "Select" }
        candidates = {}
        selected_index = 0
        if saved_prefab ~= 0 and saved_namehash ~= 0 then
            local saved_label = "Saved (" .. tostring(saved_prefab) .. "/" .. tostring(saved_namehash) .. ")"
            options[#options + 1] = saved_label
            candidates[#candidates + 1] = { prefab_hash = saved_prefab, name_hash = saved_namehash, display_name = saved_label }
            selected_index = 1
        end
    end
    settings_dropdown_selected[state_key] = selected_index

    s:element({
        id = id_prefix .. "_label",
        type = "label",
        rect = { unit = "px", x = panel_x + 10, y = row_y, w = 130, h = row_h },
        props = { text = label },
        style = { font_size = 9, color = C.muted, align = "left" }
    })
    s:element({
        id = id_prefix .. "_dropdown",
        type = "select",
        rect = { unit = "px", x = panel_x + 142, y = row_y + math.floor(row_h * 0.05), w = math.floor((panel_w - 152) * 0.81), h = math.floor(row_h * 0.9) },
        props = {
            options = table.concat(options, "|"),
            selected = settings_dropdown_selected[state_key],
            open = settings_dropdown_open[state_key],
        },
        on_toggle = function()
            local devs = device_list_safe()
            local opts, cands = settings_build_device_options(devs, filter_key)
            local idx, sp, sn = settings_selected_index_from_saved_hashes(cands, mem_prefab, mem_namehash)
            if idx == -1 then
                local saved_label = "Saved (" .. tostring(sp) .. "/" .. tostring(sn) .. ")"
                opts[#opts + 1] = saved_label
                cands[#cands + 1] = { prefab_hash = sp, name_hash = sn, display_name = saved_label }
                idx = #cands
            end
            cached_settings_dropdowns[state_key] = { opts = opts, cands = cands, sel = idx }
            settings_dropdown_selected[state_key] = idx
            settings_dropdown_open[state_key] = settings_dropdown_open[state_key] == "true" and "false" or "true"
            mark_ui_dirty()
            dish_render(true)
        end,
        on_change = function(option_index)
            local sel = tonumber(option_index) or 0
            settings_dropdown_selected[state_key] = sel
            if cached_settings_dropdowns[state_key] then
                cached_settings_dropdowns[state_key].sel = sel
            end
            local cands = cached_settings_dropdowns[state_key] and cached_settings_dropdowns[state_key].cands or {}
            settings_write_selected_device(sel, cands, mem_prefab, mem_namehash)
            settings_dropdown_open[state_key] = "false"
            mark_ui_dirty()
            dish_render(true)
        end,
    })
    return row_y + row_h + 2
end

function settings_make_section_title(panel_x, panel_w, row_y, id, text)
    s:element({
        id = id,
        type = "label",
        rect = { unit = "px", x = panel_x + 10, y = row_y - 2, w = panel_w - 20, h = 16 },
        props = { text = text },
        style = { font_size = 11, color = C.accent, align = "left" }
    })
    return row_y + 20
end

function settings_render_devices_tab(panel_x, panel_w, row_y, row_h)
    row_y = settings_make_section_title(panel_x, panel_w, row_y, "stitle_main", "Dish and I/O Devices")
    row_y = settings_make_dropdown_row(panel_x, panel_w, row_y, row_h, "cfg_dish", "dish", "dish", "Dish", MEM_PREFAB_DISH, MEM_NAMEHASH_DISH)
    row_y = settings_make_dropdown_row(panel_x, panel_w, row_y, row_h, "cfg_gas_input", "gas_input", "gas_input", "Gas Input", MEM_PREFAB_GAS_INPUT, MEM_NAMEHASH_GAS_INPUT)
    row_y = settings_make_dropdown_row(panel_x, panel_w, row_y, row_h, "cfg_gas_output", "gas_output", "gas_output", "Gas Output", MEM_PREFAB_GAS_OUTPUT, MEM_NAMEHASH_GAS_OUTPUT)
    row_y = settings_make_dropdown_row(panel_x, panel_w, row_y, row_h, "cfg_liquid_input", "liquid_input", "liquid_input", "Liquid Input", MEM_PREFAB_LIQUID_INPUT, MEM_NAMEHASH_LIQUID_INPUT)
    row_y = settings_make_dropdown_row(panel_x, panel_w, row_y, row_h, "cfg_liquid_output", "liquid_output", "liquid_output", "Liquid Output", MEM_PREFAB_LIQUID_OUTPUT, MEM_NAMEHASH_LIQUID_OUTPUT)
    return row_y
end

function settings_render_medium_tab(panel_x, panel_w, row_y, row_h, title_id, title_text, mediums, state_prefix, filter_key, base_address)
    row_y = settings_make_section_title(panel_x, panel_w, row_y, title_id, title_text)
    for index, medium in ipairs(mediums) do
        if medium.key ~= "vol" then
            local state_key = state_prefix .. medium.key
            local mem_prefab, mem_namehash = medium_mem_pair(base_address, index)
            row_y = settings_make_dropdown_row(panel_x, panel_w, row_y, row_h, "cfg_" .. state_key, filter_key, state_key, medium.label, mem_prefab, mem_namehash)
        end
    end
    return row_y
end

function settings_render_global_tab(panel_x, panel_w, row_y, row_h, gas_pressure_value, volume_percent_value)
    row_y = settings_make_section_title(panel_x, panel_w, row_y, "stitle_global", "Regulator Global Settings")

    s:element({
        id = "settings_gas_pressure_label",
        type = "label",
        rect = { unit = "px", x = panel_x + 10, y = row_y, w = 160, h = row_h },
        props = { text = "Gas Pressure (kPa)" },
        style = { font_size = 10, color = C.muted, align = "left" }
    })
    s:element({
        id = "settings_gas_pressure_input",
        type = "textinput",
        rect = { unit = "px", x = panel_x + 175, y = row_y, w = 140, h = row_h },
        props = { value = tostring(gas_pressure_value), placeholder = "1-" .. tostring(PRESSURE_TARGET_MAX), title = "Gas Pressure" },
        style = { bg = C.header, text = C.text, placeholder_color = C.dim, font_size = 9 },
        on_change = function(new_value)
            local parsed = tonumber(new_value)
            if parsed == nil then set_banner("Invalid gas pressure input") return end
            local clamped_value = clamp_gas_pressure_setting(parsed)
            write_mem(MEM_GAS_PRESSURE_SETTING, clamped_value)
            apply_regulator_setpoints_if_needed(true)
            set_banner("Gas pressure set to " .. tostring(clamped_value) .. " kPa")
            log_action("Gas pressure setting updated to " .. tostring(clamped_value) .. " kPa")
            mark_ui_dirty()
            dish_render(true)
        end
    })
    row_y = row_y + row_h + 8

    s:element({
        id = "settings_volume_slider_label",
        type = "label",
        rect = { unit = "px", x = panel_x + 10, y = row_y, w = 160, h = row_h },
        props = { text = "Volume Regulator (%)" },
        style = { font_size = 10, color = C.muted, align = "left" }
    })
    s:element({
        id = "settings_volume_slider_value",
        type = "label",
        rect = { unit = "px", x = panel_w - 50, y = row_y, w = 50, h = row_h },
        props = { text = tostring(volume_percent_value) .. "%" },
        style = { font_size = 10, color = C.text, align = "right" }
    })
    row_y = row_y + row_h
    s:element({
        id = "settings_volume_slider",
        type = "slider",
        rect = { unit = "px", x = panel_x + 10, y = row_y, w = panel_w - 30, h = 20 },
        props = { min = 1, max = 100, value = volume_percent_value, step = 1 },
        on_change = function(new_value)
            local clamped_value = clamp_volume_percent_setting(new_value)
            write_mem(MEM_VOLUME_REGULATOR_PERCENT, clamped_value)
            apply_regulator_setpoints_if_needed(true)
            set_banner("Volume regulator set to " .. tostring(clamped_value) .. "%")
            log_action("Volume regulator setting updated to " .. tostring(clamped_value) .. "%")
            mark_ui_dirty()
            dish_render(true)
        end
    })
    return row_y
end


function render_settings()
    local gas_pressure_value = gas_pressure_setting_value()
    local volume_percent_value = volume_percent_setting_value()

    local sub_tabs = {
        { key = "main",         label = "Devices" },
        { key = "pump_liquid",  label = "Pump Liq" },
        { key = "vol_reg",      label = "Vol Reg" },
        { key = "pump_gas",     label = "Pump Gas" },
        { key = "pres_reg",     label = "Pres Reg" },
        { key = "global",       label = "Global" },
    }
    local sub_tab_w = math.floor((W - 16) / #sub_tabs)
    for i, tab in ipairs(sub_tabs) do
        local tx = 8 + (i - 1) * sub_tab_w
        local active = settings_sub == tab.key
        s:element({
            id = "stab_" .. tab.key,
            type = "button",
            rect = { unit = "px", x = tx, y = 84, w = sub_tab_w, h = 16 },
            props = { text = tab.label },
            style = { bg = active and C.button_active or C.button, text = active and "#FFFFFF" or C.muted, font_size = 7 },
            on_click = function()
                show_settings_sub(tab.key)
                mark_ui_dirty()
                dish_render(true)
            end,
        })
    end

    local content_y = 102
    local content_h = H - content_y - 24
    local panel_x = 8
    local panel_w = W - 16

    s:element({
        id = "settings_content_bg",
        type = "panel",
        rect = { unit = "px", x = panel_x, y = content_y, w = panel_w, h = content_h },
        style = { bg = C.panel_alt }
    })

    local row_y = content_y + 10
    local row_h = 22


    if settings_sub == "main" then
        row_y = settings_render_devices_tab(panel_x, panel_w, row_y, row_h)


    elseif settings_sub == "pump_liquid" then
        row_y = settings_render_medium_tab(panel_x, panel_w, row_y, row_h, "stitle_pump_liquid", "Pump Liquid (per medium)", SETTINGS_MEDIUMS_6, "pump_liquid_", "pump_liquid", MEM_BASE_PUMP_LIQUID)


    elseif settings_sub == "vol_reg" then
        row_y = settings_render_medium_tab(panel_x, panel_w, row_y, row_h, "stitle_vol_reg", "Volume Regulator (per medium)", SETTINGS_MEDIUMS_6, "volume_regulator_", "volume_regulator", MEM_BASE_VOLUME_REGULATOR)


    elseif settings_sub == "pump_gas" then
        row_y = settings_render_medium_tab(panel_x, panel_w, row_y, row_h, "stitle_pump_gas", "Pump Gas (per medium)", SETTINGS_MEDIUMS_7, "pump_gas_", "pump_gas", MEM_BASE_PUMP_GAS)


    elseif settings_sub == "pres_reg" then
        row_y = settings_render_medium_tab(panel_x, panel_w, row_y, row_h, "stitle_pres_reg", "Pressure Regulator (per medium)", SETTINGS_MEDIUMS_7, "pressure_regulator_", "pressure_regulator", MEM_BASE_PRESSURE_REGULATOR)


    elseif settings_sub == "global" then
        row_y = settings_render_global_tab(panel_x, panel_w, row_y, row_h, gas_pressure_value, volume_percent_value)
    end
end

function render_footer()
    local clock = util.clock_time()
    remember_ui_handle("footer_panel", s:element({
        id = "footer_panel",
        type = "panel",
        rect = { unit = "px", x = 0, y = H - 20, w = W, h = 20 },
        style = { bg = "#1A1A2E" }
    }))
    remember_ui_handle("footer_left", s:element({
        id = "footer_left",
        type = "label",
        rect = { unit = "px", x = 8, y = H - 17, w = 280, h = 14 },
        props = { text = banner_message },
        style = { font_size = 8, color = C.muted, align = "left" }
    }))
    remember_ui_handle("footer_right", s:element({
        id = "footer_right",
        type = "label",
        rect = { unit = "px", x = W - 170, y = H - 17, w = 165, h = 14 },
        props = { text = "Time: " .. clock .. " / Tick: " .. tostring(elapsed) },
        style = { font_size = 8, color = C.muted, align = "right" }
    }))
end

local function contacts_render_signature()
    local contacts = list_saved_contacts()
    local max_start = math.max(1, (#contacts - CONTACTS_PER_PAGE) + 1)
    local start_index = clamp(contacts_scroll_index, 1, max_start)
    local selected = selected_contact_slot >= 0 and load_contact(selected_contact_slot) or nil
    local selected_valid = selected and selected.signal_id ~= 0 and selected.signal_id ~= -1
    local ship_lines_count = selected_valid and #wrap_ship_names(selected.contact_type_id, 76) or 0
    local sig = {
        tostring(#contacts),
        tostring(start_index),
        tostring(selected_contact_slot),
        tostring(manual_target_label),
        tostring(active_track_slot),
        tostring(ship_lines_count),
    }
    local limit = math.min(CONTACTS_PER_PAGE, (#contacts - start_index) + 1)
    for row = 1, limit do
        local c = contacts[start_index + row - 1]
        if c ~= nil then
            sig[#sig + 1] = tostring(c.slot)
        end
    end
    return table.concat(sig, "|")
end

local function log_render_signature()
    return "stable"
end

local function update_header_ui()
    set_ui_props("hdr_state_value", { text = status_text })
    set_ui_style("hdr_state_value", { font_size = 13, color = status_color(status_text), align = "left" })
end

local function update_footer_ui()
    local clock = util.clock_time()
    set_ui_props("footer_left", { text = banner_message })
    set_ui_props("footer_right", { text = "Time: " .. clock .. " / Tick: " .. tostring(elapsed) })
end

local function set_overview_adjust_pair_state(id_prefix, label, group_name)
    local minus_color, plus_color = medium_button_colors(group_name, label)
    set_ui_props(id_prefix .. "_minus", { text = label .. "-", visible = medium_button_is_visible(group_name, label, "minus") and "true" or "false" })
    set_ui_style(id_prefix .. "_minus", { bg = minus_color, text = "#FFFFFF", font_size = 8, gradient = "#222020", gradient_dir = "vertical" })
    set_ui_props(id_prefix .. "_plus", { text = label .. "+", visible = medium_button_is_visible(group_name, label, "plus") and "true" or "false" })
    set_ui_style(id_prefix .. "_plus", { bg = plus_color, text = "#FFFFFF", font_size = 8, gradient = "#222020", gradient_dir = "vertical" })
end

local function update_overview_ui(metrics)
    local signal_strength = ui_snapshot.signal_strength
    metrics = metrics or overview_collect_metrics()

    if metrics.pressure_fill_w ~= last_overview_pressure_fill_w then
        mark_ui_dirty()
        return
    end

    update_medium_control_visibility()

    set_ui_props("val_Idle", { text = ui_snapshot.idle ~= 0 and "Yes" or "No" })
    set_ui_style("val_Idle", { font_size = 8, color = ui_snapshot.idle ~= 0 and C.green or C.yellow, align = "right" })
    set_ui_props("val_Power", { text = fmt_int(ui_snapshot.power) .. " W" })
    set_ui_props("val_Horizontal", { text = fmt(ui_snapshot.horizontal, 1) .. " deg" })
    set_ui_props("val_Vertical", { text = fmt(ui_snapshot.vertical, 1) .. " deg" })

    set_ui_props("val_Slot", { text = ui_snapshot.slot_index >= 0 and tostring(ui_snapshot.slot_index) or "--" })
    set_ui_props("val_Signal ID", { text = ui_snapshot.signal_id >= 0 and tostring(ui_snapshot.signal_id) or "None" })
    set_ui_style("val_Signal ID", { font_size = 8, color = ui_snapshot.signal_id >= 0 and C.green or C.dim, align = "right" })
    set_ui_props("val_Type", { text = contact_type_label(ui_snapshot.contact_type_id) })
    set_ui_props("val_Progress", { text = fmt(math.abs(ui_snapshot.interrogation_progress), 2) })

    set_ui_props("val_Signal Strength", { text = fmt(signal_strength, 2) })
    set_ui_style("val_Signal Strength", { font_size = 8, color = signal_strength >= 2 and C.green or (signal_strength >= 0 and C.yellow or C.dim), align = "right" })
    set_ui_props("val_Min Watts", { text = fmt_int(ui_snapshot.minimum_watts) })
    set_ui_props("val_Watt to Reach", { text = fmt_int(ui_snapshot.watts_reaching) })
    set_ui_props("val_Samples", { text = tostring(#samples) })
    set_ui_style("val_Samples", { font_size = 8, color = #samples >= 3 and C.green or C.cyan, align = "right" })

    set_ui_props("val_Filter", { text = tostring(ui_snapshot.best_filter) })
    set_ui_props("val_Sweep Vert", { text = fmt(sweep_vertical, 1) .. " deg" })
    set_ui_props("val_Last Sweep H", { text = fmt(last_sweep_horizontal, 1) .. " deg" })
    set_ui_props("val_Tick", { text = tostring(tick_count) })

    set_ui_props("overview_pressure_value", { text = fmt(metrics.pressure_progress_pct, 0) .. "%  " .. fmt(metrics.pressure_current, 1) .. "/" .. fmt(metrics.pressure_target, 1) .. " kPa" })
    set_ui_style("overview_pressure_bar_fill", { bg = metrics.pressure_progress_pct >= 90 and C.green or (metrics.pressure_progress_pct >= 50 and C.yellow or C.red) })
    set_ui_props("overview_gas_total_moles_label", { text = "TotalMoles " .. fmt(metrics.total_moles, 1) .. " mol" })
    set_ui_style("overview_gas_controls_label", { font_size = 8, color = medium_group_label_color("Gas"), align = "left" })
    set_ui_style("overview_liquid_controls_label", { font_size = 8, color = medium_group_label_color("Liquid"), align = "left" })

    set_ui_props("overview_gas_in_toggle", { text = "Gas In " .. (metrics.gas_in_on and "ON" or "OFF"), visible = "true" })
    set_ui_style("overview_gas_in_toggle", { bg = metrics.gas_in_on and "#2e6f47" or C.button, text = "#FFFFFF", font_size = 8, gradient = "#222020", gradient_dir = "vertical" })
    set_ui_props("overview_gas_out_toggle", { text = "Gas Out " .. (metrics.gas_out_on and "ON" or "OFF"), visible = "true" })
    set_ui_style("overview_gas_out_toggle", { bg = metrics.gas_out_on and "#2e6f47" or C.button, text = "#FFFFFF", font_size = 8, gradient = "#222020", gradient_dir = "vertical" })
    set_ui_props("overview_liquid_in_toggle", { text = "Liq In " .. (metrics.liquid_in_on and "ON" or "OFF"), visible = "true" })
    set_ui_style("overview_liquid_in_toggle", { bg = metrics.liquid_in_on and "#2e6f47" or C.button, text = "#FFFFFF", font_size = 8, gradient = "#222020", gradient_dir = "vertical" })
    set_ui_props("overview_liquid_out_toggle", { text = "Liq Out " .. (metrics.liquid_out_on and "ON" or "OFF"), visible = "true" })
    set_ui_style("overview_liquid_out_toggle", { bg = metrics.liquid_out_on and "#2e6f47" or C.button, text = "#FFFFFF", font_size = 8, gradient = "#222020", gradient_dir = "vertical" })

    for index, label in ipairs(OVERVIEW_GAS_BUTTONS) do
        if medium_key_from_label(label) ~= "vol" then
            set_overview_adjust_pair_state("overview_gas_" .. tostring(index), label, "Gas")
        end
    end
    for index, label in ipairs(OVERVIEW_LIQUID_BUTTONS) do
        if medium_key_from_label(label) ~= "vol" then
            set_overview_adjust_pair_state("overview_liquid_" .. tostring(index), label, "Liquid")
        end
    end

end

local function update_contacts_ui()
    local contacts = list_saved_contacts()
    local max_start = math.max(1, (#contacts - CONTACTS_PER_PAGE) + 1)
    contacts_scroll_index = clamp(contacts_scroll_index, 1, max_start)
    local layout = contacts_table_layout()

    set_ui_props("manual_current", { text = "Current target: " .. manual_target_label })

    for idx, trader in ipairs(TRADER_TYPES) do
        local trader_selected = false
        for _, trader_id in ipairs(get_trader_type_ids(trader)) do
            if list_has_value(manual_target_type_ids, trader_id) then
                trader_selected = true
                break
            end
        end
        set_ui_style("btn_trader_" .. tostring(idx), {
            bg = trader_selected and C.button_active or C.button,
            text = "#FFFFFF",
            font_size = 8,
            gradient = "#222020",
            gradient_dir = "vertical",
        })
    end

    for row = 1, CONTACTS_PER_PAGE do
        local index = contacts_scroll_index + row - 1
        local contact = contacts[index]
        local row_color = index % 2 == 0 and C.text or C.blue
        local has_contact = contact ~= nil

        set_ui_props("contacts_row_slot_" .. tostring(row), { text = has_contact and ("#" .. tostring(contact.slot)) or "", visible = has_contact and "true" or "false" })
        set_ui_style("contacts_row_slot_" .. tostring(row), { font_size = 8, color = row_color, align = "left" })
        set_ui_props("contacts_row_sig_" .. tostring(row), { text = has_contact and tostring(contact.signal_id) or "", visible = has_contact and "true" or "false" })
        set_ui_style("contacts_row_sig_" .. tostring(row), { font_size = 8, color = row_color, align = "left" })
        set_ui_props("contacts_row_id_" .. tostring(row), { text = has_contact and tostring(contact.contact_type_id) or "", visible = has_contact and "true" or "false" })
        set_ui_style("contacts_row_id_" .. tostring(row), { font_size = 8, color = row_color, align = "left" })
        set_ui_props("contacts_row_type_" .. tostring(row), { text = has_contact and contacts_compact_type_for_table(contact.contact_type_id) or "", visible = has_contact and "true" or "false" })
        set_ui_style("contacts_row_type_" .. tostring(row), { font_size = 8, color = row_color, align = "left" })
        set_ui_props("contacts_row_prog_" .. tostring(row), { text = has_contact and fmt(contact.progress, 2) or "", visible = has_contact and "true" or "false" })
        set_ui_style("contacts_row_prog_" .. tostring(row), { font_size = 8, color = row_color, align = "left" })
        set_ui_props("contacts_row_minw_" .. tostring(row), { text = has_contact and fmt_int(contact.minimum_watts) or "", visible = has_contact and "true" or "false" })
        set_ui_style("contacts_row_minw_" .. tostring(row), { font_size = 8, color = row_color, align = "center" })
        set_ui_props("contacts_row_h_" .. tostring(row), { text = has_contact and fmt(contact.horizontal, 1) or "", visible = has_contact and "true" or "false" })
        set_ui_style("contacts_row_h_" .. tostring(row), { font_size = 8, color = row_color, align = "left" })
        set_ui_props("contacts_row_v_" .. tostring(row), { text = has_contact and fmt(contact.vertical, 1) or "", visible = has_contact and "true" or "false" })
        set_ui_style("contacts_row_v_" .. tostring(row), { font_size = 8, color = row_color, align = "left" })

        set_ui_props("contacts_row_clr_" .. tostring(row), { visible = has_contact and "true" or "false" })
        set_ui_props("contacts_row_go_" .. tostring(row), { visible = has_contact and "true" or "false" })
        set_ui_props("contacts_row_sel_" .. tostring(row), { visible = has_contact and "true" or "false" })
    end

    set_ui_props("contacts_empty", { visible = #contacts == 0 and "true" or "false" })
    set_ui_props("contacts_footer", {
        text = "Showing " .. contacts_scroll_index .. "-" .. math.min(#contacts, contacts_scroll_index + CONTACTS_PER_PAGE - 1) .. " of " .. #contacts
    })

    local selected = selected_contact_slot >= 0 and load_contact(selected_contact_slot) or nil
    local selected_valid = selected and selected.signal_id ~= 0 and selected.signal_id ~= -1
    local ship_lines = selected_valid and wrap_ship_names(selected.contact_type_id, 76) or {}

    set_ui_props("selected_interrogate", { visible = selected_valid and "true" or "false" })
    set_ui_props("selected_contact_empty", { visible = selected_valid and "false" or "true" })
    if selected_valid then
        set_ui_props("selected_contact_info_1", {
            text = ellipsize("Slot #" .. tostring(selected_contact_slot) .. "  Signal " .. tostring(selected.signal_id) .. "  " .. contact_type_label(selected.contact_type_id), 60),
            visible = "true",
        })
        for i = 1, #ship_lines do
            set_ui_props("selected_contact_info_2_" .. tostring(i), { text = ship_lines[i], visible = "true" })
        end
    else
        set_ui_props("selected_contact_info_1", { visible = "false" })
    end
end

local function update_log_ui()
    local total = #event_log
    local max_start = math.max(1, (total - LOG_VIEW_ROWS) + 1)
    log_scroll_index = clamp(log_scroll_index, 1, math.max(1, max_start))

    set_ui_props("log_empty", { visible = total == 0 and "true" or "false" })

    for row = 1, LOG_VIEW_ROWS do
        local idx = total - (log_scroll_index + row - 2)
        local entry = event_log[idx]
        local row_color = idx % 2 == 0 and C.text or C.muted
        set_ui_props("log_row_" .. tostring(row), { text = entry or "", visible = entry and "true" or "false" })
        set_ui_style("log_row_" .. tostring(row), { font_size = 8, color = row_color, align = "left" })
    end

    local newest_index = total > 0 and total - (log_scroll_index - 1) or 0
    local oldest_index = math.max(1, total - (log_scroll_index + LOG_VIEW_ROWS - 2))
    set_ui_props("log_footer", {
        text = total > 0 and ("Showing latest " .. newest_index .. "-" .. oldest_index .. " of " .. total) or "Showing 0 of 0"
    })
end

-- ==================== MAIN RENDER FUNCTION ====================
dish_render = function(force_rebuild)
    refresh_snapshot()
    local precomputed_metrics = nil

    local needs_rebuild = force_rebuild == true or ui_needs_rebuild or last_rendered_view ~= view
    if not needs_rebuild and view == "settings" and last_rendered_settings_sub ~= settings_sub then
        needs_rebuild = true
    end
    if not needs_rebuild and view == "contacts" then
        local signature = contacts_render_signature()
        needs_rebuild = signature ~= last_contacts_signature
    elseif not needs_rebuild and view == "log" then
        local signature = log_render_signature()
        needs_rebuild = signature ~= last_log_signature
    elseif not needs_rebuild and view == "overview" then
        precomputed_metrics = overview_collect_metrics()
        needs_rebuild = precomputed_metrics.pressure_fill_w ~= last_overview_pressure_fill_w
    end

    if needs_rebuild then
        reset_ui_handles()
        s:clear()

        remember_ui_handle("background", s:element({
            id = "background",
            type = "panel",
            rect = { unit = "px", x = 0, y = 0, w = W, h = H },
            style = { bg = C.bg }
        }))

        render_header()
        render_tabs()

        if view == "contacts" then
            render_contacts()
        elseif view == "log" then
            render_log()
        elseif view == "settings" then
            render_settings()
        else
            render_overview()
        end

        render_footer()
        ss.ui.activate("main")
        s:commit()

        last_rendered_view = view
        last_rendered_settings_sub = settings_sub
        last_contacts_signature = contacts_render_signature()
        last_log_signature = log_render_signature()
        if view == "overview" then
            local metrics = overview_collect_metrics()
            last_overview_pressure_fill_w = metrics.pressure_fill_w
        end
        ui_needs_rebuild = false
        return
    end

    update_header_ui()
    if view == "overview" then
        update_overview_ui(precomputed_metrics)
    elseif view == "contacts" then
        update_contacts_ui()
    elseif view == "log" then
        update_log_ui()
    end
    update_footer_ui()
    ss.ui.activate("main")
    s:commit()
end

-- ==================== STATE PERSISTENCE ====================
function serialize()
    local state = { view = view }
    local ok, json = pcall(util.json.encode, state)
    if not ok then return nil end
    return json
end

function deserialize(blob)
    if type(blob) ~= "string" or blob == "" then return end
    local ok, decoded = pcall(util.json.decode, blob)
    if not ok or type(decoded) ~= "table" then return end
    if type(decoded.view) == "string" then view = decoded.view end
end

-- ==================== STARTUP ====================
migrate_legacy_medium_layout_if_needed()

do
    local boot_devices = device_list_safe()
    local function try_prepopulate_dropdown(state_key, mem_prefab_addr, mem_namehash_addr)
        local saved_prefab = tonumber(read_mem(mem_prefab_addr))   or 0
        local saved_hash   = tonumber(read_mem(mem_namehash_addr)) or 0
        if saved_prefab == 0 or saved_hash == 0 then return end
        for _, dev in ipairs(boot_devices) do
            if (tonumber(dev and dev.prefab_hash) or 0) == saved_prefab and
               (tonumber(dev and dev.name_hash)   or 0) == saved_hash then
                local label = tostring(dev.display_name or ""):gsub("|", "/")
                cached_settings_dropdowns[state_key] = { opts = { "Select", label }, cands = { dev }, sel = 1 }
                return
            end
        end
        local saved_label = "Saved (" .. tostring(saved_prefab) .. "/" .. tostring(saved_hash) .. ")"
        cached_settings_dropdowns[state_key] = {
            opts  = { "Select", saved_label },
            cands = { { prefab_hash = saved_prefab, name_hash = saved_hash, display_name = saved_label } },
            sel   = 1,
        }
    end
    try_prepopulate_dropdown("dish",          MEM_PREFAB_DISH,          MEM_NAMEHASH_DISH)
    try_prepopulate_dropdown("gas_input",     MEM_PREFAB_GAS_INPUT,     MEM_NAMEHASH_GAS_INPUT)
    try_prepopulate_dropdown("gas_output",    MEM_PREFAB_GAS_OUTPUT,    MEM_NAMEHASH_GAS_OUTPUT)
    try_prepopulate_dropdown("liquid_input",  MEM_PREFAB_LIQUID_INPUT,  MEM_NAMEHASH_LIQUID_INPUT)
    try_prepopulate_dropdown("liquid_output", MEM_PREFAB_LIQUID_OUTPUT, MEM_NAMEHASH_LIQUID_OUTPUT)
    for index, medium in ipairs(SETTINGS_MEDIUMS_6) do
        local mp1, mn1 = medium_mem_pair(MEM_BASE_PUMP_LIQUID,      index)
        local mp2, mn2 = medium_mem_pair(MEM_BASE_VOLUME_REGULATOR, index)
        try_prepopulate_dropdown("pump_liquid_"      .. medium.key, mp1, mn1)
        try_prepopulate_dropdown("volume_regulator_" .. medium.key, mp2, mn2)
    end
    for index, medium in ipairs(SETTINGS_MEDIUMS_7) do
        local mp1, mn1 = medium_mem_pair(MEM_BASE_PUMP_GAS,           index)
        local mp2, mn2 = medium_mem_pair(MEM_BASE_PRESSURE_REGULATOR, index)
        try_prepopulate_dropdown("pump_gas_"           .. medium.key, mp1, mn1)
        try_prepopulate_dropdown("pressure_regulator_" .. medium.key, mp2, mn2)
    end
end

dish_render()
log_action("TTAC started")

-- ==================== MAIN LOOP ====================
local tick = 0
while true do
    tick       = tick + 1
    tick_count = tick_count + 1
    elapsed    = elapsed + 1

    local ok_tick, err_tick = pcall(controller_tick)
    if not ok_tick then
        report_runtime_error("controller_tick", err_tick)
    end

    if tick % UI_RENDER_INTERVAL == 0 then
        local ok_render, err_render = pcall(dish_render)
        if not ok_render then
            report_runtime_error("dish_render", err_render)
        end
    end

    ic.yield()
end

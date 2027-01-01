-- Run from the repository root: lua tests/cache_paths.lua
local Q = {}
local function loadAddon(file) assert(loadfile("QFXMinimapTools/" .. file))("QFXMinimapTools", Q) end
GetLocale = function() return "enUS" end
loadAddon("Locale.lua")
loadAddon("Core/Utils.lua")
loadAddon("Core/Defaults.lua")
loadAddon("Modules/Minimap.lua")
Q.InvalidateExcludeCache = function() end
Q.ApplyAll = function() end
local function checkIndicatorDefaults()
    local map = Q.db.minimap
    assert(map.indicatorColorMode == "CLASS" and map.indicatorAnchor == "Q" and map.indicatorDirection == "UP")
end
Q:LoadDB()
checkIndicatorDefaults()
local map = Q.db.minimap
assert(map.borderOpacity == 75)
for _, pair in ipairs({{-1, 0}, {0, 0}, {10.8, 11}, {73, 73}, {101, 100}}) do
    map.borderOpacity = pair[1]
    Q:LoadDB()
    assert(Q.db.minimap.borderOpacity == pair[2])
end
map.indicatorColorMode, map.indicatorAnchor, map.indicatorDirection = "CUSTOM", "TOPLEFT", "DOWN"
Q:LoadDB()
assert(Q.db.minimap.indicatorColorMode == "CUSTOM" and Q.db.minimap.indicatorAnchor == "TOPLEFT"
    and Q.db.minimap.indicatorDirection == "DOWN")
map.indicatorColorMode, map.indicatorAnchor, map.indicatorDirection = "bad", "bad", "bad"
Q:LoadDB()
checkIndicatorDefaults()
assert(Q.db.minimap.borderEnabled == false and Q.db.minimap.borderSize == 1)
assert(Q.db.minimap.indicatorSize == 16 and not Q.db.minimap.topBar)
assert(Q.db.bag.mainButtonColorMode == "CLASS")
Q.db.bag.mainButtonColorMode, Q.db.bag.mainButtonColor = "CUSTOM", {.2, .3, .4}
Q:LoadDB()
assert(Q.db.bag.mainButtonColorMode == "CUSTOM" and Q.db.bag.mainButtonColor[3] == .4)
assert(Q.db.minimap.indicatorColor[3] == 1)
for _, enabled in ipairs({true, false}) do
    QFXMinimapToolsDB = { minimap = {
        square = false, enabled = enabled, scale = 1.45,
        borderEnabled = enabled, borderSize = 5, borderPreset = "CLASS",
        indicatorSize = 21, topBar = true, topBarDivider = false,
        topBarOpacity = 0, topBarStyle = "SOLID",
    } }
    Q:LoadDB()
    assert(Q.db.minimap.square == true and Q.db.bag.mainButtonColorMode == "CLASS")
    Q:LoadDB()
    local map = Q.db.minimap
    assert(map.square == true and map.enabled == enabled and map.scale == 1.45)
    assert(map.borderEnabled == enabled and map.borderSize == 5 and map.borderPreset == "CLASS")
    assert(map.indicatorSize == 21 and map.topBar and not map.topBarDivider)
    assert(map.topBarOpacity == 0 and map.topBarStyle == "SOLID")
end
-- Each missing border preference inherits the default independently.
QFXMinimapToolsDB = { minimap = { borderEnabled = true } }
Q:LoadDB()
assert(Q.db.minimap.borderEnabled == true and Q.db.minimap.borderSize == 1 and Q.db.minimap.borderOpacity == 75)
QFXMinimapToolsDB = { minimap = { borderSize = 4 } }
Q:LoadDB()
assert(Q.db.minimap.borderEnabled == false and Q.db.minimap.borderSize == 4)
QFXMinimapToolsDB = { minimap = { square = false } }
Q:LoadDB()
checkIndicatorDefaults()
assert(Q.db.minimap.enabled and Q.db.minimap.square)
assert(Q.db.minimap.borderEnabled == false and Q.db.minimap.borderSize == 1 and Q.db.minimap.indicatorSize == 18)
assert(Q.db.minimap.topBarStyle == "GRADIENT" and Q.db.minimap.topBarOpacity == 75 and Q.db.minimap.topBarDivider)

-- Nested DB tables must be owned by SavedVariables, not shared with defaults.
assert(type(Q.db.minimap) == "table" and type(Q.db.bag.pinnedButtons) == "table")
assert(Q.db.minimap ~= Q.db.bag.pinnedButtons)
Q.db.minimap.borderColor[1] = 0.123
Q.db.minimap.indicatorColorMode, Q.db.minimap.indicatorAnchor, Q.db.minimap.indicatorDirection = "CUSTOM", "LEFT", "RIGHT"
Q:ResetDefaults()
checkIndicatorDefaults()
assert(not Q.db.minimap.borderEnabled and Q.db.minimap.borderSize == 1)
assert(Q.db.minimap.borderColor[1] ~= 0.123, "reset must restore the default border colour")

-- Native frame lists must be cached, but rebuild when a source reference changes.
local q1, q2 = {}, {}
_G.QueueStatusMinimapButton, _G.QueueStatusButton = q1, nil
MinimapCluster = {QueueStatusMinimapButton = q2}
local first = Q:GetNativeQueueFrames()
assert(first == Q:GetNativeQueueFrames() and #first == 2, "queue list should be cached")
_G.QueueStatusMinimapButton = nil
local second = Q:GetNativeQueueFrames()
assert(second ~= first and #second == 1 and second[1] == q2, "changed source must rebuild the list")

print("PASS: default DB isolation and native frame list cache")

-- Run from repository root: lua tests/indicator_weights.lua
local Q, textureCount = {}, 0
local noop = function() end
local methods = {}
local function object()
    return setmetatable({ scripts = {}, width = 0, height = 0 }, { __index = function(_, key)
        return methods[key] or (key:match("^Set") or key:match("^Register")) and noop
    end })
end
function methods:SetSize(w, h) self.width, self.height = w, h end
function methods:SetPoint(...) self.point = { ... } end
function methods:ClearAllPoints() self.point = nil end
function methods:SetTexCoord(...) self.coords = { ... } end
function methods:SetTexture(path) self.path = path end
function methods:SetVertexColor(...) self.color = { ... } end
function methods:SetTextColor(...) self.color = { ... } end
function methods:SetText(text) self.text = text end
function methods:SetAlpha(alpha) self.alpha = alpha end
function methods:Show() self.shown = true end
function methods:Hide() self.shown = false end
function methods:SetScript(event, fn) self.scripts[event] = fn end
function methods:HookScript(event, fn)
    local old = self.scripts[event]
    self.scripts[event] = function(...) if old then old(...) end; fn(...) end
end
function methods:LockHighlight() self.highlightLocked = true end
function methods:UnlockHighlight() self.highlightLocked = false end
function methods:CreateTexture()
    textureCount = textureCount + 1
    local tex = object()
    tex.parent = self
    return tex
end
function methods:CreateFontString() return object() end
function CreateFrame() return object() end
UIParent = object()
GetLocale = function() return "enUS" end
local function loadAddon(file) assert(loadfile("QFXMinimapTools/" .. file))("QFXMinimapTools", Q) end
loadAddon("Locale.lua"); loadAddon("Core/Utils.lua")
Q.InvalidateExcludeCache = noop
loadAddon("Core/Defaults.lua"); Q:LoadDB()
loadAddon("Modules/Minimap.lua")
local layoutIndicators = Q.LayoutIndicatorColumn
Q.LayoutIndicatorColumn = noop
STANDARD_TEXT_FONT = "Fonts/FRIZQT__.TTF"
function methods:SetFont(path, size)
    self.fontPath, self.fontSize = path, size
    return true
end
function methods:GetStringWidth()
    self.measurements = (self.measurements or 0) + 1
    return #self.text * self.fontSize * (self.fontPath == "wide.ttf" and 0.69 or 0.61)
end
UnitClass = function() return "Mage", "MAGE" end
RAID_CLASS_COLORS = { MAGE = { r = .25, g = .8, b = 1 } }
local names = { calendar = "Calendar", mail = "Mail", crafting = "Hammer", tracking = "Magnifier" }
local function near(a, b) return math.abs(a - b) < 0.00001 end
for key, name in pairs(names) do
    local btn = Q:CreateIndicatorButton(key)
    assert(not btn.OutlineTextures, "weight must not allocate offset silhouettes")
    local atlas, path = Q:GetIndicatorArt(key)
    Q:ShowIndicatorIcon(btn, atlas, path)
    assert(btn.Icon.path:find(name .. "_Weights.blp", 1, true))
    for _, size in ipairs({ 12, 18, 24, 40 }) do
        Q:SetIndicatorSize(size)
        for weight = 0, 3 do
            Q:SetIndicatorWeight(weight)
            assert(Q.db.minimap.indicatorWeight == weight and btn.AppliedWeight == weight)
            local uv = btn.Icon.coords
            assert(uv[1] > weight / 4 and uv[2] < (weight + 1) / 4 and near(uv[2] - uv[1], 0.21875))
            assert(uv[3] == 0.0625 and uv[4] == 0.9375)
            for index = 1, 4 do assert(uv[index] == btn.HighlightIcon.coords[index]) end
            assert(btn.width == size and btn.Icon.width == size, "weight must not change layout or icon scale")
            Q:SetIndicatorHovered(btn, true)
            assert(near(btn.Icon.width, size * 1.12) and btn.AppliedWeight == weight)
            assert(btn.Icon.coords == uv, "hover must reuse the selected weight")
            Q:SetIndicatorHovered(btn, false)
            assert(btn.Icon.width == size)
        end
    end
    assert(btn.Icon.color[1] == .25 and btn.Icon.color[2] == .8 and btn.Icon.color[3] == 1)
    Q:SetIndicatorColorMode("CUSTOM")
    Q:SetIndicatorColor(0.2, 0.4, 0.6)
    assert(btn.Icon.color[1] == 0.2 and btn.HighlightIcon.color[3] == 0.6)
    Q:SetIndicatorColorMode("CLASS")
    if btn.CalendarDate then
        local dateText = btn.CalendarDate
        for _, size in ipairs({16, 12, 18, 24, 40}) do
            Q:SetIndicatorSize(size)
            for day = 1, 31 do
                Q:UpdateCalendarDate(btn, day)
                assert(dateText.shown and dateText.text == tostring(day))
                assert(dateText.height == 0 and dateText.width == 0, "let the calendar date use its natural line box")
                assert(dateText:GetStringWidth() <= size * 14 / 24, "two digits must fit between the side strokes")
                assert(dateText.point[2] == btn.Icon and near(dateText.point[5], -size * 3 / 24))
                local count = dateText.measurements
                Q:UpdateCalendarDate(btn, day)
                assert(dateText.measurements == count, "unchanged date should not trigger another measurement")
                Q:SetIndicatorHovered(btn, true)
                assert(near(dateText.point[5], -btn.Icon.width * 3 / 24))
                Q:SetIndicatorHovered(btn, false)
            end
        end
        btn.topBarScale = 0.5
        Q:SetIndicatorHovered(btn, true)
        assert(dateText.text == "31" and near(dateText.point[5], -btn.width * 3 / 24))
        Q:SetIndicatorHovered(btn, false)
        btn.topBarScale = nil
        Q.db.display.font = "wide.ttf"
        Q:UpdateCalendarDate(btn, 28)
        assert(dateText.fontPath == "wide.ttf" and dateText:GetStringWidth() <= btn.width * 14 / 24)
        Q.db.display.font = "AUTO"
        Q:UpdateCalendarDate(btn, 28)
        assert(dateText.fontPath == STANDARD_TEXT_FONT)
        local text, width, x, y = btn.CalendarDate.text, btn.CalendarDate.width, btn.CalendarDate.point[4], btn.CalendarDate.point[5]
        Q:SetIndicatorWeight(0); Q:SetIndicatorWeight(3)
        assert(btn.CalendarDate.text == text and btn.CalendarDate.width == width
            and btn.CalendarDate.point[4] == x and btn.CalendarDate.point[5] == y, "weight must leave the date geometry intact")
    end
    Q:ShowIndicatorIcon(btn, nil, "Interface\\Icons\\INV_Misc_QuestionMark")
    assert(not btn.UsesWeightStrip and btn.Icon.coords[1] == 0 and btn.Icon.coords[2] == 1)
    Q:ShowIndicatorIcon(btn, atlas, path)
    assert(btn.UsesWeightStrip and btn.AppliedWeight == 3, "restoring bundled art must restore the selected weight")
end
assert(textureCount == 8, "four icons must use only main and highlight textures")
Q:SetIndicatorWeight(-20); assert(Q:GetIndicatorWeight() == 0)
Q:SetIndicatorWeight(20); assert(Q:GetIndicatorWeight() == 3)
for _, locale in ipairs({ "enUS", "zhCN", "zhTW" }) do
    Q.SelectLocale(locale)
    for weight = 0, 3 do
        Q:SetIndicatorWeight(weight)
        local label = ({Q.L.INDICATOR_WEIGHT_THIN, Q.L.INDICATOR_WEIGHT_REGULAR,
            Q.L.INDICATOR_WEIGHT_MEDIUM, Q.L.INDICATOR_WEIGHT_BOLD})[weight + 1]
        assert(type(label) == "string" and #label > 0)
    end
end
print("PASS: four weights, four icons, UV/highlight/hover/color, days 1-31 at five sizes, labels and eight textures")

-- Both native dropdowns stay parented to the cluster, outside the scaled map.
unpack = unpack or table.unpack
GetBuildInfo = function() return "1.60.1", "71619", "", 16001 end
loadAddon("Core/Compat.lua")
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:GetScale() return self.scale or 1 end
function methods:SetScale(scale) self.scale = scale end
function methods:GetEffectiveScale() return self:GetScale() * (self.parent and self.parent:GetEffectiveScale() or 1) end
function methods:SetParent(parent) self.parent = parent end
function methods:GetFrameLevel() return self.level or 2 end
function methods:SetFrameLevel(level) self.level = level end
function methods:GetFrameStrata() return self.strata or "LOW" end
function methods:SetFrameStrata(strata) self.strata = strata end
function methods:GetAlpha() return self.alpha or 1 end
function methods:GetNumPoints() return self.point and 1 or 0 end
function methods:GetPoint() return unpack(self.point) end
function methods:EnableMouse(enabled) self.mouse, self.motion = enabled, enabled end
function methods:IsMouseClickEnabled() return self.mouse == true end
function methods:IsMouseMotionEnabled() return self.motion == true end
function methods:SetMouseClickEnabled(enabled) self.mouse = enabled end
function methods:SetMouseMotionEnabled(enabled) self.motion = enabled end
function methods:IsShown() return self.shown end
function methods:SetShown(shown) self.shown = shown end
MinimapCluster, Minimap = object(), object()
Minimap:SetParent(MinimapCluster)
Minimap:SetSize(200, 200)
Minimap:SetScale(1.2)
local tracking = object()
MinimapCluster.Tracking = tracking
tracking:SetParent(MinimapCluster)
tracking:SetScale(0.9)
tracking:SetAlpha(0.8)
tracking:SetPoint("RIGHT", MinimapCluster, "RIGHT", 1, 2)
tracking:Show()
tracking.Button = object()
tracking.Button:SetParent(tracking)
tracking.Button:SetSize(23, 23)
tracking.Button:SetScript("OnClick", noop)
local nativeEnters = 0
tracking.Button:SetScript("OnEnter", function() nativeEnters = nativeEnters + 1 end)
Q.LayoutIndicatorColumn = layoutIndicators
Q.indicatorButtons = {}
Q.RequestSmartTopRightSnap = noop
Q.topBar = object()
Q.topBar:SetParent(Minimap)
local db = Q.db.minimap
local function checkSlot()
    local slot = Q.indicatorButtons.tracking
    assert(slot:IsShown() and slot.mouse == false and slot.scripts.OnClick == nil)
    assert(tracking.parent == MinimapCluster and tracking.point[2] == slot and tracking.alpha == 0)
    assert(tracking.Button.parent == tracking and tracking.Button.scripts.OnClick == noop)
    local size = slot.Icon.width * slot.Icon:GetEffectiveScale()
    local hit = math.max(tracking.Button.width, tracking.Button.height) * tracking.Button:GetEffectiveScale()
    assert(near(size, hit), "the larger hit dimension must fit exactly in the icon")
    if db.topBar then assert(slot.parent == Q.topBar and size <= 20 * Minimap:GetEffectiveScale()) end
end
Q.bagButton = object()
Q.bagButton:SetSize(22, 22)
Q.bagButton:Show()
Q:ApplyTrackingButtonPosition()
checkSlot()
local function checkTrackingHover()
    local slot, button = Q.indicatorButtons.tracking, tracking.Button
    local width, scale, anchor, enters = slot.Icon.width, tracking.scale, slot.point, nativeEnters
    button.scripts.OnEnter(button)
    assert(nativeEnters == enters + 1 and slot.IconHovered and slot.highlightLocked)
    assert(near(slot.Icon.width, width * (db.topBar and 1 or 1.12)))
    assert(slot.HighlightIcon.alpha == .4 and slot.Icon.color[1] > .25)
    assert(slot.point == anchor and tracking.scale == scale and not slot.mouse)
    button.scripts.OnLeave(button)
    assert(not slot.IconHovered and not slot.highlightLocked and slot.Icon.width == width)
    button.scripts.OnEnter(button)
    button.scripts.OnHide(button)
    assert(not slot.IconHovered and not slot.highlightLocked)
    checkSlot()
end
checkTrackingHover()
local initialEnter = tracking.Button.scripts.OnEnter
local point = Q.indicatorButtons.tracking.point
assert(point[2] == Q.bagButton and point[4] == 0 and point[5] > 0, "default icons should grow above the expand button")
db.topBar = true
Q.topBar:Show()
Q:ApplyTrackingButtonPosition(true)
Q:SetIndicatorSize(40)
checkSlot()
assert(near(Q.indicatorButtons.tracking:GetScale(), 0.5))
checkTrackingHover()
db.square = false
Q:ApplyTrackingButtonPosition(true)
checkSlot()
local mail = Q:CreateIndicatorButton("mail")
mail:Show()
Q:LayoutIndicatorColumn()
checkSlot()
db.topBar = false
Q.topBar:Hide()
Q:ApplyTrackingButtonPosition(true)
checkSlot()
db.enabled = false
InCombatLockdown = function() return true end
Q:ApplyTrackingButtonPosition(true)
assert(Q.pendingMinimapSettings and tracking.alpha == 0)
InCombatLockdown = function() return false end
Q:ApplyTrackingButtonPosition(true)
assert(tracking.point[1] == "RIGHT" and tracking.point[2] == MinimapCluster)
assert(tracking.scale == 0.9 and tracking.alpha == 0.8 and tracking.level == 2 and tracking.strata == "LOW")
assert(not Q.indicatorButtons.tracking:IsShown() and not Q.lastSafeCallError)
print("PASS: Forever tracking placement, native click ownership, scaling, combat deferral and restore")

GetBuildInfo = function() return "12.1.7", "71586", "", 120107 end
loadAddon("Core/Compat.lua")
loadAddon("Modules/FlightMode.lua")
assert(Q:GetInterfaceNumber() == 120107 and not Q:IsForever())
local combat, flying = false, false
InCombatLockdown = function() return combat end
IsFlying = function() return flying end
db.enabled, db.square, db.flightCenter, db.flightCenterOnlyGathering = true, true, true, false
local button, slot = tracking.Button, Q.indicatorButtons.tracking
tracking.mouse, tracking.motion = false, true
button:EnableMouse(true)
button:SetSize(13, 14)
button:SetAlpha(.65)
Q:ApplyTrackingButtonPosition()
checkSlot()
db.topBar = true
Q.topBar:Show()
Q:ApplyTrackingButtonPosition(true)
checkSlot()
assert(near(button.height * button:GetEffectiveScale(), 20 * Minimap:GetEffectiveScale()))
local beforePoint, beforeScale = slot.point, tracking.scale
combat = true
checkTrackingHover()
Q:SetIndicatorSize(16)
Q:LayoutIndicatorColumn(true)
Q:ApplyTrackingButtonPosition(true)
assert(slot.point == beforePoint and tracking.scale == beforeScale and slot.width == 40)
combat = false
Q:ApplyTrackingButtonPosition(true)
assert(slot.width == 16 and slot.Icon.width == 16)
checkSlot()

-- Exercise the flight controller with only the tracking part of the HUD.
Q.ApplyMinimapMoveMode, Q.ApplySmartTopRightSnap = noop, noop
Q.CaptureNativeMinimapControls, Q.SetNativeMinimapControlsHidden = noop, noop
Q.RefreshMinimapAttachedElements = function(self)
    self.topBar:SetShown(db.topBar and not self.flightModeActive)
    self:ApplyTrackingButtonPosition()
end
for pass = 1, 2 do
    button.scripts.OnEnter(button)
    assert(slot.highlightLocked)
    flying, combat = true, true
    Q:UpdateOutdoorFlightCenterState(true)
    assert(not Q.flightModeActive and button.mouse and slot:IsShown())
    combat = false
    Q:UpdateOutdoorFlightCenterState(false)
    assert(Q.flightModeActive and not slot:IsShown() and tracking.point[1] == "RIGHT")
    button.scripts.OnEnter(button)
    assert(not slot.IconHovered and not slot.highlightLocked)
    assert(not tracking.mouse and not tracking.motion and not button.mouse and not button.motion)
    assert(tracking.alpha == 0 and button.alpha == 0)
    Q:HideOutdoorFlightMinimapControls()
    button:EnableMouse(true)
    tracking.scripts.OnShow(tracking)
    assert(not button.mouse and not button.motion, "re-suppress after a Blizzard visibility refresh")
    Q:ApplyTrackingButtonPosition(true)
    flying, combat = false, true
    Q:UpdateOutdoorFlightCenterState(false)
    Q:ApplyTrackingButtonPosition(true)
    assert(Q.flightModeActive and not button.mouse and not slot:IsShown())
    combat = false
    Q:UpdateOutdoorFlightCenterState(false)
    assert(not Q.flightModeActive and not Q.trackingSuppressed)
    assert(not tracking.mouse and tracking.motion and button.mouse and button.motion and button.alpha == .65)
    checkSlot()
end

-- A late native dropdown must take over the existing proxy with no extra click.
local opens = 0
local legacy = object()
legacy.OpenMenu = function() opens = opens + 1 end
legacy:EnableMouse(true)
tracking.Button, MiniMapTrackingButton = nil, legacy
Q:ApplyTrackingButtonPosition()
assert(slot:IsShown() and slot.mouse and slot.scripts.OnClick and not legacy.mouse)
button.scripts.OnEnter(button)
assert(not slot.IconHovered, "detached dropdown must stop driving the slot")
slot.scripts.OnClick(slot, "LeftButton")
combat = true
slot.scripts.OnClick(slot, "LeftButton")
assert(opens == 1, "block fallback calls in combat")
tracking.Button, MiniMapTrackingButton = button, nil
Q:ApplyTrackingButtonPosition()
assert(slot.mouse and not legacy.mouse)
combat = false
Q:ApplyTrackingButtonPosition()
assert(legacy.mouse and legacy.alpha == 1 and not slot.scripts.OnClick)
assert(button.scripts.OnEnter == initialEnter, "never stack hover hooks")
checkTrackingHover()
checkSlot()

-- Restore Blizzard ownership even if the player disables the addon during flight.
flying = true
Q:UpdateOutdoorFlightCenterState(true)
db.enabled = false
Q:UpdateOutdoorFlightCenterState(true)
assert(not Q.flightModeActive and not slot:IsShown() and button.mouse and button.alpha == .65)
assert(tracking.point[1] == "RIGHT" and tracking.scale == .9 and tracking.alpha == .8)
-- Unreadable anchors and forbidden frames must never trigger a partial move.
local secret = {}
issecretvalue = function(value) return value == secret end
db.enabled, flying = true, false
tracking.point[4] = secret
Q:ApplyTrackingButtonPosition(true)
assert(not slot:IsShown() and tracking.alpha == .8 and tracking.point[4] == secret)
tracking.point[4] = 1
button.IsForbidden = function() return true end
Q:ApplyTrackingButtonPosition(true)
assert(not slot:IsShown() and tracking.alpha == .8 and button.mouse)
button.IsForbidden = nil
tracking:Hide()
Q:ApplyTrackingButtonPosition(true)
assert(not slot:IsShown(), "respect the native dropdown's hidden state")
tracking:Show()
Q:ApplyTrackingButtonPosition()
checkSlot()

-- A temporary zero-size dropdown falls back, then reuses the same slot.
button.OpenMenu = legacy.OpenMenu
button:SetSize(0, 0)
Q:ApplyTrackingButtonPosition()
assert(slot.mouse and slot.scripts.OnClick and not button.mouse)
button:SetSize(13, 14)
Q:ApplyTrackingButtonPosition()
assert(button.mouse and slot == Q.indicatorButtons.tracking)
checkSlot()
assert(not Q.lastSafeCallError, Q.lastSafeCallError)
print("PASS: Retail native hit area, combat, takeoff, landing, fallback and late dropdown")

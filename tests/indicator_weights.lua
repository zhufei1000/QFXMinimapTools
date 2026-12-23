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
function methods:HookScript(event, fn) self.scripts[event] = fn end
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
Q.ApplyFontStringFont = noop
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
    Q:SetIndicatorColor(0.2, 0.4, 0.6)
    assert(btn.Icon.color[1] == 0.2 and btn.HighlightIcon.color[3] == 0.6)
    if btn.CalendarDate then
        Q:UpdateCalendarDate(btn, 28)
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
        assert(type(Q:GetIndicatorWeightLabel()) == "string" and #Q:GetIndicatorWeightLabel() > 0)
    end
end
print("PASS: four weights, four sizes, four icons, UV/highlight/hover/color/date, persisted values, labels and eight textures")

-- Forever's native dropdown is parented to the cluster, outside the scaled map.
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
function methods:EnableMouse(enabled) self.mouse = enabled end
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
    assert(near(size, tracking.Button.width * tracking.Button:GetEffectiveScale()))
    if db.topBar then assert(slot.parent == Q.topBar and size <= 20 * Minimap:GetEffectiveScale()) end
end
Q:ApplyTrackingButtonPosition()
checkSlot()
db.topBar = true
Q.topBar:Show()
Q:ApplyTrackingButtonPosition(true)
Q:SetIndicatorSize(40)
checkSlot()
assert(near(Q.indicatorButtons.tracking:GetScale(), 0.5))
db.square = false
Q:ApplyTrackingButtonPosition(true)
checkSlot()
local mail = Q:CreateIndicatorButton("mail")
mail:Show()
Q:LayoutIndicatorColumn()
checkSlot()
db.topBar = false
Q.topBar:Hide()
InCombatLockdown = function() return true end
Q:ApplyTrackingButtonPosition(true)
assert(Q.pendingMinimapSettings and tracking.alpha == 0)
InCombatLockdown = function() return false end
Q:ApplyTrackingButtonPosition(true)
assert(tracking.point[1] == "RIGHT" and tracking.point[2] == MinimapCluster)
assert(tracking.scale == 0.9 and tracking.alpha == 0.8 and tracking.level == 2 and tracking.strata == "LOW")
assert(not Q.indicatorButtons.tracking:IsShown() and not Q.lastSafeCallError)
print("PASS: Forever tracking placement, native click ownership, scaling, combat deferral and restore")

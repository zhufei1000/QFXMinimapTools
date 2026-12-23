-- lua tests/factory_options.lua <manager source root> [factory|legacy|late|failed] [locale] [forever]
local root, mode = assert(arg[1], "manager source root required"), arg[2] or "factory"
local locale, forever = arg[3] or "enUS", arg[4] == "forever"
local frames, templates, timers, methods = {}, {}, {}, {}
local noop = function() end
local function object(kind, parent, name)
    local obj = { kind = kind, parent = parent, name = name, children = {}, regions = {},
        scripts = {}, shown = true, enabled = true, width = 650, height = 500, text = "" }
    setmetatable(obj, { __index = function(_, key)
        if methods[key] then return methods[key] end
        if key:match("^Set") or key:match("^Enable") or key:match("^Register")
            or key:match("^Unregister") or key == "ClearAllPoints" or key == "AddMaskTexture"
            or key == "StartMoving" or key == "StopMovingOrSizing" then return noop end
    end })
    if parent then
        local list = (kind == "FontString" or kind == "Texture" or kind == "Line" or kind == "MaskTexture")
            and parent.regions or parent.children
        list[#list + 1] = obj
    end
    frames[#frames + 1] = obj
    return obj
end
function methods:GetName() return self.name end
function methods:GetObjectType() return self.kind end
function methods:GetParent() return self.parent end
function methods:GetChildren() return table.unpack(self.children) end
function methods:GetRegions() return table.unpack(self.regions) end
function methods:CreateTexture() return object("Texture", self) end
function methods:CreateMaskTexture() return object("MaskTexture", self) end
function methods:CreateFontString() return object("FontString", self) end
function methods:CreateLine() return object("Line", self) end
function methods:SetScript(event, fn) self.scripts[event] = fn end
function methods:GetScript(event) return self.scripts[event] end
function methods:HookScript(event, fn)
    local old = self.scripts[event]
    self.scripts[event] = function(...) if old then old(...) end; fn(...) end
end
function methods:IsShown() return self.shown end
function methods:IsVisible() return self.shown and (not self.parent or self.parent:IsVisible()) end
function methods:Show() self.shown = true; if self.scripts.OnShow then self.scripts.OnShow(self) end end
function methods:Hide() self.shown = false; if self.scripts.OnHide then self.scripts.OnHide(self) end end
function methods:SetShown(v) if v then self:Show() else self:Hide() end end
function methods:SetSize(w, h) self.width, self.height = w, h end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:SetWidth(v) self.width = v end
function methods:SetHeight(v) self.height = v end
function methods:SetAllPoints(other) self:SetSize((other or self.parent):GetWidth(), (other or self.parent):GetHeight()) end
function methods:SetPoint(...) self.point = { ... } end
function methods:GetPoint() return table.unpack(self.point or {}) end
function methods:GetFrameLevel() return self.level or 1 end
function methods:SetFrameLevel(v) self.level = v end
function methods:SetFrameStrata(v) self.strata = v end
function methods:GetFrameStrata() return self.strata or (self.parent and self.parent:GetFrameStrata()) or "MEDIUM" end
function methods:GetScale() return self.scale or 1 end
function methods:SetScale(v) self.scale = v end
function methods:GetEffectiveScale() return self:GetScale() * (self.parent and self.parent:GetEffectiveScale() or 1) end
function methods:SetAlpha(v) self.alpha = v end
function methods:GetAlpha() return self.alpha or 1 end
function methods:SetTexture(path) self.texture = path end
function methods:GetTexture() return self.texture end
function methods:SetGradient(...) self.gradient = { ... } end
function methods:SetText(v) self.text = tostring(v or "") end
function methods:GetText() return self.text end
function methods:GetFontString() self.fontString = self.fontString or self:CreateFontString(); return self.fontString end
function methods:SetFont(path, size) self.fontPath, self.fontSize = path, size; return true end
function methods:GetFont() return self.fontPath or STANDARD_TEXT_FONT, self.fontSize or 12, "" end
function methods:GetStringWidth()
    local width = 0
    for _, cp in utf8.codes(self.text) do width = width + (cp > 127 and 1 or 0.55) * (self.fontSize or 12) end
    return width
end
function methods:GetStringHeight() return self.fontSize or 12 end
function methods:SetValue(v) self.value = v; if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end end
function methods:GetValue() return self.value or 0 end
function methods:SetChecked(v) self.checked = v end
function methods:GetChecked() return self.checked end
function methods:SetEnabled(v) self.enabled = v end
function methods:Enable() self.enabled = true end
function methods:Disable() self.enabled = false end
function methods:IsEnabled() return self.enabled end
function methods:SetVerticalScroll(v) self.offset = v end
function methods:GetVerticalScroll() return self.offset or 0 end
function methods:HasFocus() return false end
function methods:Click() if self.enabled and self.scripts.OnClick then self.scripts.OnClick(self, "LeftButton") end end
function methods:IsMouseOver() return false end
UIParent = object("Frame"); UIParent:SetSize(1920, 1080)
GameTooltip = object("Frame", UIParent)
function CreateFrame(kind, name, parent, template)
    if template then templates[#templates + 1] = template end
    local frame = object(kind, parent or UIParent, name)
    if kind == "CheckButton" then frame.Text = frame:CreateFontString() end
    if name then _G[name] = frame end
    return frame
end
STANDARD_TEXT_FONT = "Fonts/FRIZQT__.TTF"
UISpecialFrames, SlashCmdList = {}, {}
unpack = table.unpack
C_Timer = { After = function(_, fn) timers[#timers + 1] = fn end }
local combat = false
InCombatLockdown = function() return combat end
CreateColor = function(r, g, b, a) return { r = r, g = g, b = b, a = a } end
GetLocale = function() return locale end
GetTime = function() return 0 end
GetPhysicalScreenSize = function() return 1920, 1080 end
GetScreenWidth = function() return 1920 end
GetScreenHeight = function() return 1080 end
local toc = assert(io.open("QFXMinimapTools/QFXMinimapTools.toc")):read("*a")
local version = assert(toc:match("## Version:%s*([^\r\n]+)"))
C_AddOns = { GetAddOnMetadata = function() return version end }
local Q = {}
local function loadAddon(file) assert(loadfile("QFXMinimapTools/" .. file))("QFXMinimapTools", Q) end
loadAddon("Locale.lua"); loadAddon("Core/Utils.lua")
Q.IsForever = function() return forever end
Q.Print = noop
loadAddon("Modules/Minimap.lua")
loadAddon("Core/Defaults.lua"); loadAddon("Modules/ButtonBag.lua"); Q:LoadDB()
local addonButtonName = "LibDBIcon10_TestAddon"
local managerButtonName = "LibDBIcon10_QFXAddonManager"
local ownButtonName = "LibDBIcon10_QFXMinimapTools"
Q.collectedButtons = {}
for _, name in ipairs({addonButtonName, managerButtonName, "QFXAddonManagerMinimapButton", "QFXMinimapToolsButton", ownButtonName}) do
    Q.collectedButtons[#Q.collectedButtons + 1] = {GetName = function() return name end, IsShown = function() return true end}
end
Q.db.bag.pinnedButtons[ownButtonName] = true
assert(not Q:IsButtonPinned(ownButtonName) and Q:GetPinnedButtonCount() == 0)
C_AddOns.GetAddOnInfo = function(name)
    if name == "QFXAddonManager" then return name, "QFX Addon Manager" end
    if name == "TestAddon" then return name, "Test Addon" end
end
local changes, routes, loads = 0, 0, 0
Q.ApplyAll = function() changes = changes + 1 end
Q.GetBorderPresetLabel = function() return "Dark" end
Q.borderPresetOrder, Q.borderPresets = { "DARK" }, { DARK = { label = "Dark" } }
Q.GetIndicatorAnchorLabel = function() return Q.L.INDICATOR_ANCHOR_Q end
Q.GetIndicatorLayerLabel = function() return Q.L.INDICATOR_LAYER_OUTSIDE end
Q.GetUtilityIconSize = function() return Q.db.minimap.indicatorSize end
Q.GetIndicatorWeight = function() return Q.db.minimap.indicatorWeight end
Q.GetIndicatorWeightLabel = function()
    return ({ Q.L.INDICATOR_WEIGHT_THIN, Q.L.INDICATOR_WEIGHT_REGULAR,
        Q.L.INDICATOR_WEIGHT_MEDIUM, Q.L.INDICATOR_WEIGHT_BOLD })[Q:GetIndicatorWeight() + 1]
end
Q.SetIndicatorWeight = function(_, weight) Q.db.minimap.indicatorWeight = weight end
Q.GetIndicatorSpacing = function() return Q.db.minimap.indicatorSpacing end
local status = "Gathering status"
Q.GetGatheringProfessionStatusText = function() return status end
local function setLanguage(key)
    local first = #timers + 1
    Q:SetUILanguage(key)
    for i = first, #timers do timers[i]() end
    assert(QFXMinimapToolsOptionsFrame == Q.optionsFrame, "Escape must target the active window")
end
ReloadUI = function() changes = changes + 1 end
loadAddon("UI/Widgets.lua"); loadAddon("UI/Options.lua"); loadAddon("UI/FactoryOptions.lua"); loadAddon("ManagerBridge.lua")
assert(#frames == 2 and not QFXWidgets, "settings must remain lazy at startup")
local function attachManager(fail)
    QFXAddonManager = { EnsureConfigLoaded = function()
        loads = loads + 1
        if fail then return false end
        assert(loadfile(root .. "/QFXAddonManager_Config/Libs/QFXWidgets.lua"))("QFXAddonManager_Config", {})
        assert(loadfile(root .. "/QFXAddonManager/Core/Widgets.lua"))("QFXAddonManager", QFXAddonManager)
        QFXAddonManager.Widgets.ApplyBrand()
        QFXWidgets:SetSkin({ toggleAnim = false })
        return true
    end }
    QFXAddonManagerAPI = { OpenAddonSettings = function() routes = routes + 1; return true end }
end
if mode == "factory" then attachManager() elseif mode == "failed" then attachManager(true) end
Q:ToggleOptions()
assert(Q.optionsFrame:IsShown(), "first toggle must open the settings")
assert(routes == 0, "native settings must not redirect into manager")
if mode == "late" then attachManager(); Q:ShowOptions() end
ColorPickerFrame = object("Frame", UIParent)
function ColorPickerFrame:GetColorRGB() return .1, .3, .5 end
function ColorPickerFrame:SetupColorPickerAndShow(cfg) self.cfg = cfg end
if mode == "legacy" or mode == "failed" then
    assert(not QFXWidgets and #templates > 0)
    assert(loads == (mode == "failed" and 1 or 0))
    local style = Q.optionsFrame.topBarControls[2]
    local opacity = Q.optionsFrame.topBarOpacityControls[1]
    assert(not style:IsEnabled() and not opacity:IsEnabled())
    Q.db.minimap.topBar = true
    Q:RefreshOptionsControlState()
    assert(style:IsEnabled() and opacity:IsEnabled())
    style:Click()
    style.qfxMenu.children[3]:Click()
    assert(Q.db.minimap.topBarStyle == "TRANSPARENT" and not opacity:IsEnabled())
    Q.db.minimap.topBar = false
    Q:RefreshOptionsControlState()
    local selector = assert(Q.optionsFrame.indicatorWeightDropdown)
    assert(selector:GetText() == Q:GetIndicatorWeightLabel())
    selector.qfxMenu.children[1]:Click()
    assert(Q.db.minimap.indicatorWeight == 0 and selector:GetText() == Q.L.INDICATOR_WEIGHT_THIN,
        "legacy selector must retain the zero-valued Thin option")
    local modeButton, choose = Q.optionsFrame.bagColorModeDropdown, Q.optionsFrame.bagColorButton
    assert(modeButton:GetText() == Q.L.INDICATOR_COLOR_CLASS and not choose:IsEnabled())
    modeButton.qfxMenu.children[2]:Click()
    assert(choose:IsEnabled() and Q.db.bag.mainButtonColorMode == "CUSTOM")
    choose:Click()
    ColorPickerFrame.cfg.swatchFunc()
    assert(Q.db.bag.mainButtonColor[2] == .3 and Q.db.minimap.indicatorColor[2] == 1)
    ColorPickerFrame.cfg.cancelFunc()
    assert(Q.db.bag.mainButtonColor[2] == 1)
    modeButton.qfxMenu.children[1]:Click()
    assert(not choose:IsEnabled())
    local picker = Q.optionsFrame.pinnedButtonsDropdown
    local position = Q.optionsFrame.pinnedPositionDropdown
    assert(position:GetText() == Q.L.BUTTON_BELOW_Q)
    picker:Click()
    assert(#picker.qfxMenu.children == 3)
    local managerItem = picker.qfxMenu.children[1]
    assert(managerItem.option.key == managerButtonName)
    managerItem:Click()
    assert(Q:IsButtonPinned(managerButtonName))
    managerItem:Click()
    local item = picker.qfxMenu.children[3]
    assert(item.option.label == "Test Addon")
    item:Click()
    assert(Q:IsButtonPinned(addonButtonName) and picker.qfxMenu:IsShown())
    item:Click()
    assert(not Q:IsButtonPinned(addonButtonName))
    position.qfxMenu.children[2]:Click()
    assert(Q.db.bag.pinnedDirection == "UP")
    local firstFrame = Q.optionsFrame
    local alternate = locale == "zhTW" and "enUS" or "zhTW"
    setLanguage(alternate)
    assert(Q.optionsFrame ~= firstFrame and not firstFrame:IsShown())
    Q.db.minimap.scale = 1.6
    setLanguage("AUTO")
    assert(Q.optionsFrame == firstFrame and firstFrame.minimapScaleSlider:GetValue() == 1.6)
    local frameCount = #frames
    setLanguage(alternate); setLanguage("AUTO")
    assert(Q.optionsFrame == firstFrame and #frames == frameCount)
    Q:ToggleOptions(); assert(not Q.optionsFrame:IsShown())
    print("PASS: " .. mode .. " " .. locale .. " fallback and first toggle")
    return
end
local W = assert(QFXWidgets)
if mode == "factory" then assert(#templates == 0, "factory settings must not create Blizzard controls") end
assert(loads == 1 and not W._refreshScope)
local function walk(node, predicate)
    if predicate(node) then return node end
    for _, child in ipairs(node.children) do
        local found = walk(child, predicate)
        if found then return found end
    end
end
local function find(page, text)
    local row = walk(page.content, function(f) return f._leftRegion and f._leftRegion._label:GetText() == text end)
    return assert(row, "missing row: " .. text)
end
local function nav(key)
    local f = Q.optionsFrame
    f.nav.buttons[key]._hit:GetScript("OnMouseDown")(f.nav.buttons[key]._hit, "LeftButton")
    assert(not W.lastNavError, W.lastNavError)
    assert(f.selectedPage == key and f.pages[key].frame:IsShown())
    Q:RefreshOptionsControlState(); assert(not W.lastRefreshError, W.lastRefreshError)
end
for _, info in ipairs(Q:GetManagerSettingsPages()) do nav(info.key) end
local f = Q.optionsFrame
find(f.pages.overview, Q.L.ENABLE_ENHANCE)
find(f.pages.minimap, Q.L.ENABLE_ENHANCE)
assert(not f.squareCheck and not Q.L.SQUARE)
local complete, missing = W:ValidateAddonWindow(f)
assert(complete, table.concat(missing, ", "))
assert(f.chrome.footer.version:GetText():find(version, 1, true))
local destinations = { "1049855225", "https://discord.gg/HVJ2y4v7k4", "https://github.com/zhufei1000/QFXMinimapTools" }
for index, value in ipairs(destinations) do
    f.chrome.footer.buttons[index]:Click()
    assert(f.chrome.copyDialog.editBox:GetText() == value)
end
local dialog = f.chrome.copyDialog
Q:ToggleOptions(); assert(not f:IsShown() and not dialog:IsShown())
local frameCount, refreshCount = #frames, #W._refresh
Q:ToggleOptions(); assert(Q.optionsFrame == f and f:IsShown() and loads == 1)
assert(#frames == frameCount and #W._refresh == refreshCount, "reopening must reuse all controls")
nav("indicators")
local barToggle = find(f.pages.indicators, Q.L.TOP_BAR)._leftRegion._control
local anchorSelector = find(f.pages.indicators, Q.L.INDICATOR_ANCHOR)._leftRegion._control
local directionSelector = find(f.pages.indicators, Q.L.INDICATOR_DIRECTION)._leftRegion._control
local style = find(f.pages.indicators, Q.L.TOP_BAR_STYLE)._leftRegion._control
local opacity = find(f.pages.indicators, Q.L.TOP_BAR_OPACITY)._leftRegion._control
local divider = find(f.pages.indicators, Q.L.TOP_BAR_DIVIDER)._leftRegion._control
assert(style:GetAlpha() == .35 and opacity:GetAlpha() == .35 and divider:GetAlpha() == .35)
assert(not Q.db.minimap.topBar)
barToggle:Click()
assert(Q.db.minimap.topBar and anchorSelector:GetAlpha() == .35 and directionSelector:GetAlpha() == .35)
Minimap = object("Frame", UIParent)
assert(Q:UpdateTopBar())
local bar = Q.topBar
assert(bar:GetHeight() == 24 and bar.padding == 6 and bar.divider:IsShown())
assert(bar.fill.gradient[2].a == .65 and bar.fill.gradient[3].a == .85)
assert(style:GetAlpha() == 1 and opacity:GetAlpha() == 1 and divider:GetAlpha() == 1)
divider:Click()
assert(not bar.divider:IsShown())
for _, key in ipairs({"TRANSPARENT", "SOLID", "GRADIENT"}) do
    style._openMenu()
    local option = assert(walk(UIParent, function(node)
        return node._key == key and node:IsVisible() and node:GetScript("OnClick")
    end))
    option:Click()
    assert(Q.db.minimap.topBarStyle == key)
    if key == "TRANSPARENT" then
        assert(opacity:GetAlpha() == .35 and bar.fill.gradient[3].a == 0)
    elseif key == "SOLID" then
        assert(opacity:GetAlpha() == 1 and bar.fill.gradient[2].a == .75 and bar.fill.gradient[3].a == .75)
    end
end
for _, percent in ipairs({0, 100}) do
    opacity:SetValue(percent)
    assert(bar.fill.gradient[2].a == percent / 100 and bar.fill.gradient[3].a == percent / 100)
end
barToggle:Click()
assert(Q:UpdateTopBar() and not bar:IsShown())
Minimap = nil
assert(not Q.db.minimap.topBar and anchorSelector:GetAlpha() == 1 and directionSelector:GetAlpha() == 1)
local weightSelector = find(f.pages.indicators, Q.L.INDICATOR_WEIGHT)._leftRegion._control
for weight = 0, 3 do
    weightSelector._openMenu()
    local option = assert(walk(UIParent, function(node)
        return node._key == weight and node:IsVisible() and node:GetScript("OnClick")
    end), "weight option is missing")
    option:Click()
    assert(Q.db.minimap.indicatorWeight == weight and weightSelector._label:GetText() == Q:GetIndicatorWeightLabel())
end
Q.db.minimap.enabled = false; Q:RefreshOptionsControlState()
assert(weightSelector:GetAlpha() == .35)
Q.db.minimap.enabled = true; Q:RefreshOptionsControlState()
nav("bag")
local colorRow = find(f.pages.bag, Q.L.BAG_BUTTON_COLOR)._leftRegion
local colorMode = colorRow._control
local resetColor, swatch = colorRow._dimTargets[1], colorRow._dimTargets[2]
assert(colorMode._label:GetText() == Q.L.INDICATOR_COLOR_CLASS and not swatch:IsShown())
colorMode._openMenu()
colorMode._menu._rows[2]:Click()
assert(Q.db.bag.mainButtonColorMode == "CUSTOM" and swatch:IsShown())
swatch:Click()
ColorPickerFrame.cfg.swatchFunc()
assert(Q.db.bag.mainButtonColor[1] == .1 and Q.db.minimap.indicatorColor[1] == 1)
ColorPickerFrame.cfg.cancelFunc()
assert(Q.db.bag.mainButtonColor[1] == 1)
resetColor:Click()
assert(Q.db.bag.mainButtonColorMode == "CLASS" and not swatch:IsShown())
local pins = find(f.pages.bag, Q.L.PINNED_BUTTONS)._leftRegion._control
local position = find(f.pages.bag, Q.L.PINNED_BUTTON_POSITION)._leftRegion._control
assert(position._label:GetText() == Q.L.BUTTON_BELOW_Q)
pins._openMenu()
assert(#pins._menu._rows == 3)
local managerPin = pins._menu._rows[1]
assert(managerPin._key == managerButtonName)
managerPin:Click()
assert(Q:IsButtonPinned(managerButtonName))
managerPin:Click()
local pin = pins._menu._rows[3]
assert(pin._label:GetText() == "Test Addon")
pin:Click()
assert(Q:IsButtonPinned(addonButtonName) and pins._menu:IsShown())
assert(pins._label:GetText() == string.format(Q.L.BUTTON_COUNT_SELECTED, 1))
position._openMenu()
position._menu._rows[2]:Click()
assert(Q.db.bag.pinnedDirection == "UP" and Q:IsButtonPinned(addonButtonName))
pins._openMenu()
assert(pins._menu._rows[1]._key == addonButtonName)
pins._menu._rows[1]:Click()
assert(not Q:IsButtonPinned(addonButtonName) and pins._label:GetText() == Q.L.BUTTON_NONE_SELECTED)
pins._closeMenu()
Q.db.bag.enabled = false; Q:RefreshOptionsControlState()
assert(pins:GetAlpha() == .35 and position:GetAlpha() == .35 and colorMode:GetAlpha() == .35)
assert(find(f.pages.bag, Q.L.BUTTON_SCALE)._leftRegion._control:GetAlpha() == .35)
assert(find(f.pages.bag, Q.L.EXCLUDE)._leftRegion._control:GetAlpha() == .35)
Q.db.bag.enabled = true; Q:RefreshOptionsControlState()
nav("minimap")
local slider = find(f.pages.minimap, Q.L.MINIMAP_SCALE)._leftRegion._control
local before = changes
slider:GetScript("OnMouseDown")(slider, "LeftButton")
slider:SetValue(1.3); slider:SetValue(1.4)
assert(changes == before, "dragging must apply only on release")
slider:GetScript("OnMouseUp")(slider)
assert(changes == before + 1 and Q.db.minimap.scale == 1.4, "slider must commit to the live DB once")
combat = true; Q:RefreshOptionsControlState()
assert(find(f.pages.minimap, Q.L.MINIMAP_SCALE)._leftRegion._control:GetAlpha() == .35)
slider:SetValue(1.6); Q:RefreshOptionsControlState()
assert(changes == before + 1 and Q.db.minimap.scale == 1.4 and slider:GetValue() == 1.4,
    "combat must reject changes and restore the displayed value")
combat = false; Q:RefreshOptionsControlState()
assert(find(f.pages.minimap, Q.L.MINIMAP_SCALE)._leftRegion._control:GetAlpha() == 1)
if not forever then
    nav("flight")
    status = "Profession changed"; Q:RefreshOptionsControlState()
    assert(walk(f.pages.flight.content, function(node) return node._qfx == "statusRow" and node._value:GetText() == status end))
end
nav("advanced")
local reload = find(f.pages.advanced, Q.L.RELOAD)._leftRegion._control
before = changes; reload:Click(); assert(changes == before + 1, "native advanced page must retain reload")
local localizedFrames = { [Q.LOCALE] = f }
for _, language in ipairs({"enUS", "zhCN", "zhTW"}) do
    setLanguage(language)
    assert(Q.optionsFrame.selectedPage == "advanced")
    assert(Q.optionsFrame == localizedFrames[language] or not localizedFrames[language])
    assert(Q.L.TITLE == ({ enUS = "QFX Minimap Tools", zhCN = "QFX 小地图工具", zhTW = "QFX 小地圖工具" })[language])
    localizedFrames[language] = Q.optionsFrame
    find(Q.optionsFrame.pages.advanced, Q.L.UI_LANGUAGE)
end
assert(not W._refreshScope and not W.lastRefreshError)
local finalFrameCount, callbackCount = #frames, #W._refresh
for _ = 1, 4 do
    for _, language in ipairs({"enUS", "zhCN", "zhTW"}) do
        setLanguage(language)
        assert(Q.optionsFrame == localizedFrames[language])
        assert(#frames == finalFrameCount and #W._refresh == callbackCount and not W.lastRefreshError,
            "language switches must reuse frames and callbacks")
    end
end
assert(#UISpecialFrames == 1)
-- Check the actual texture tint and direction through hover, click, hide and drag.
UnitClass = function() return "Mage", "MAGE" end
RAID_CLASS_COLORS = { MAGE = { r = .25, g = .8, b = 1 } }
function methods:SetVertexColor(...) self.tint = {...} end
Minimap = object("Frame", UIParent)
Minimap:SetSize(198, 198)
GameTooltip.AddLine = noop
function methods:SetTexCoord(...) self.uv = {...} end
function methods:SetHitRectInsets(...) self.insets = {...} end
Q.RescanButtons, Q.LayoutBag, Q.LayoutIndicatorColumn = noop, noop, noop
Q.db.bag.enabled, Q.db.bag.autoClose, Q.db.bag.mainButtonOffsetY = true, false, 0
Q:CreateBagFrames()
local trigger, bag = Q.bagButton, Q.bagFrame
assert(trigger:GetWidth() == 22 and trigger:GetHeight() == 22)
assert(table.concat(trigger.insets, ",") == "-8,-8,-8,-8")
assert(trigger.qfxIcon:GetTexture():find("QButton.blp", 1, true))
local function checkColor(r, g, b)
    local tint = trigger.qfxIcon.tint
    assert(tint[1] == r and tint[2] == g and tint[3] == b)
end
checkColor(.25, .8, 1)
Q:SetBagButtonColorMode("CUSTOM")
Q:SetBagButtonColor(.6, .4, .2)
Q:SetIndicatorColor(1, 0, 0)
checkColor(.6, .4, .2)
Q:SetBagButtonColorMode("CLASS")
checkColor(.25, .8, 1)
Q:SetBagButtonColorMode("CUSTOM")
checkColor(.6, .4, .2)
local function checkArt(open, shift)
    local uv = trigger.qfxIcon.uv
    assert(uv[1] == (open and 27 or 5) / 32 and uv[2] == (open and 5 or 27) / 32)
    assert(uv[3] == 5 / 32 and uv[4] == 27 / 32 and trigger.qfxIcon.point[4] == shift)
    checkColor(.6, .4, .2)
end
checkArt(false, 0)
trigger:GetScript("OnEnter")(trigger)
checkArt(false, -1)
trigger:Click()
assert(bag:IsShown())
checkArt(true, 1)
trigger:GetScript("OnLeave")(trigger)
checkArt(true, 0)
Q:CloseBag()
checkArt(false, 0)
local optionsClicked, cursorY = false, 100
Q.ToggleOptions = function() optionsClicked = true end
trigger:GetScript("OnClick")(trigger, "RightButton")
assert(optionsClicked and not bag:IsShown())
GetCursorPosition = function() return 0, cursorY end
combat = true
trigger:GetScript("OnDragStart")(trigger)
assert(not trigger:GetScript("OnUpdate"))
combat = false
trigger:GetScript("OnDragStart")(trigger)
cursorY = 75
trigger:GetScript("OnUpdate")(trigger)
trigger:GetScript("OnDragStop")(trigger)
trigger:Click()
assert(Q.db.bag.mainButtonOffsetY == -25 and not bag:IsShown() and not trigger:GetScript("OnUpdate"))
trigger:Click()
trigger:GetScript("OnDragStart")(trigger)
Q.IsOutdoorFlightCenterActive = function() return true end
Q:PlaceBagButton()
assert(not trigger:IsShown() and not bag:IsShown())
assert(not trigger.qfxDragging and not trigger:GetScript("OnUpdate"), "flight must stop an unfinished drag")
checkArt(false, 0)
print("PASS: " .. mode .. " " .. locale .. (forever and " forever" or " retail") .. ": expand button, seven pages, chrome, contacts, native entry, state, combat, locale and cleanup")

-- lua tests/factory_options.lua <manager root or -> [standalone|factory|shared|recover|upgrade|missing|late|failed] [locale] [forever]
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
UIParent = object("Frame"); UIParent:SetSize(1920, 1080); UIParent:SetScale(tonumber(arg[5]) or 1)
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
local message
Q.Print = function(text) message = text end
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
Q.GetUtilityIconSize = function() return Q.db.minimap.indicatorSize end
Q.GetIndicatorWeight = function() return Q.db.minimap.indicatorWeight end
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
local configLoads = 0
local config = "QFXMinimapTools_Config"
local function loadWidgets()
    local ns = {}
    assert(loadfile(config .. "/Libs/QFXWidgets.lua"))(config, ns)
    assert(ns.QFXWidgets == QFXWidgets)
    QFXWidgets:SetSkin({ toggleAnim = false })
end
C_AddOns.LoadAddOn = function(name)
    assert(name == config)
    configLoads = configLoads + 1
    if mode == "missing" or mode == "failed" or mode == "late" then return nil, "DISABLED" end
    loadWidgets()
    return true
end
assert(not toc:find("UI/Widgets.lua", 1, true))
loadAddon("UI/Options.lua"); loadAddon("UI/FactoryOptions.lua"); loadAddon("ManagerBridge.lua")
assert(#frames == 2 and not QFXWidgets and configLoads == 0, "settings must remain lazy at startup")
Settings = {
    RegisterCanvasLayoutCategory = function(panel, title)
        assert(panel.name == title)
        return {ID = 1}
    end,
    RegisterAddOnCategory = function(category) assert(category.ID == 1) end,
}
Q:RegisterSettingsCategory()
local launcher = Q.settingsPanel
assert((launcher == nil) == forever and configLoads == 0 and not QFXWidgets)
local startupFrames = #frames
if launcher and mode == "standalone" then
    launcher:Show()
    assert(launcher.activePage and configLoads == 1 and not Q.optionsFrame)
    launcher:Hide()
end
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
local previous
if mode == "factory" then
    attachManager()
elseif mode == "failed" or mode == "recover" then
    attachManager(true)
elseif mode == "shared" or mode == "upgrade" then
    loadWidgets()
    previous = QFXWidgets
    if mode == "upgrade" then
        previous.CLOSE_BUTTON_REVISION = 1
    else
        attachManager()
        previous:SetCircleTexture("shared-circle.blp")
    end
end
Q:ToggleOptions()
assert(routes == 0, "native settings must not redirect into manager")
if mode == "missing" or mode == "failed" or mode == "late" then
    assert(not Q.optionsFrame and not QFXWidgets and #templates == 0 and not Q.UI)
    assert(configLoads == 1 and loads == (mode == "failed" and 1 or 0))
    assert(message == Q.L.CONFIG_UNAVAILABLE and message:find(config, 1, true))
    Q:RefreshOptionsControlState()
    if mode ~= "late" then
        Q:ShowOptions()
        assert(not Q.optionsFrame and configLoads == 2 and #frames == startupFrames)
        if launcher then
            launcher:Show()
            assert(launcher.warning:GetText() == Q.L.CONFIG_UNAVAILABLE and not launcher.activePage)
        end
        print("PASS: " .. mode .. " " .. locale .. " missing factory warning and retry")
        return
    end
    attachManager()
    Q:ShowOptions()
end
assert(Q.optionsFrame:IsShown(), "settings must open with a working factory")
ColorPickerFrame = object("Frame", UIParent)
function ColorPickerFrame:GetColorRGB() return .1, .3, .5 end
function ColorPickerFrame:SetupColorPickerAndShow(cfg) self.cfg = cfg end
local W = assert(QFXWidgets)
assert(#templates == 0 and not Q.UI, "settings must use only factory controls")
local managed = mode == "factory" or mode == "late"
local managerCalls = (managed or mode == "recover") and 1 or 0
local configCalls = (mode == "factory" or mode == "shared") and 0 or 1
assert(loads == managerCalls and configLoads == configCalls and not W._refreshScope)
assert(not previous or previous == W, "the existing singleton must survive a capability upgrade")
assert(W.VERSION >= 51 and W.CLOSE_BUTTON_REVISION >= 2)
local media = "Interface\\AddOns\\" .. (managed and "QFXAddonManager" or config) .. "\\Media\\"
assert(W.CircleTexture == (mode == "shared" and "shared-circle.blp" or media .. "circle-crisp.blp"))
assert(W.PillTexture == media .. "pill-crisp.blp" and W.SliderThumbTexture == media .. "slider-thumb-crisp.blp")
assert(W.ArrowTexture == media .. "dropdown-chevron.blp" and W.CloseTexture == media .. "close-x.blp")
assert(W.Brand.logo == media .. "brand-extension-emblem.blp" and W.Brand.watermark == media .. "brand-watermark-v3.blp")
assert(W.Brand.contactRoot == media)
local function walk(node, predicate)
    if predicate(node) then return node end
    for _, child in ipairs(node.children) do
        local found = walk(child, predicate)
        if found then return found end
    end
end
if launcher then
    launcher:Show()
    local content = launcher.activePage.content
    local open = assert(walk(content, function(node)
        return node._qfx == "rowButton" and node._lbl:GetText() == Q.L.OPEN_OPTIONS
    end))
    local reset = assert(walk(content, function(node)
        return node._qfx == "rowButton" and node._lbl:GetText() == Q.L.RESET_MINIMAP_POSITION
    end))
    assert(#templates == 0 and not W._refreshScope and configLoads == configCalls)
    local firstFrame = Q.optionsFrame
    Q:ToggleOptions()
    open:Click()
    assert(Q.optionsFrame == firstFrame and firstFrame:IsShown())
    combat = true
    launcher:GetScript("OnEvent")(launcher)
    assert(reset:GetAlpha() == .35)
    combat = false
    launcher:GetScript("OnEvent")(launcher)
    assert(reset:GetAlpha() == 1)
    local count = #frames
    launcher:Hide()
    launcher:Show()
    assert(launcher.activePage.content == content and #frames == count)
    launcher:Hide()
end
local function find(page, text)
    local row = walk(page.content, function(f) return f._leftRegion and f._leftRegion._label:GetText() == text end)
    return assert(row, "missing row: " .. text)
end
local function segment(control, key)
    return assert(walk(control:GetParent(), function(child)
        return child._qfx == "segmented" and child._key == key
    end), "missing segmented choice " .. tostring(key))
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
for _, key in ipairs({"BAG_USAGE", "BAG_POSITION_TIP", "COMMAND_HINT"}) do
    assert(walk(f.pages.overview.content, function(node)
        return node._text and node._text:GetText() == Q.L[key]
    end), "missing overview instructions: " .. key)
end
local quick = find(f.pages.overview, Q.L.ENABLE_ENHANCE)
assert(quick._rightRegion._label:GetText() == Q.L.COLLECT_BUTTONS)
assert(walk(f.pages.overview.content, function(node) return node._qfx == "rowButton" end))
find(f.pages.minimap, Q.L.ENABLE_ENHANCE)
assert(not f.squareCheck and not Q.L.SQUARE)
-- Check both cells with the factory's font sizes and the test font metrics.
for _, page in pairs(f.pages) do
    for _, row in ipairs(page.content.children) do
        if row._rightRegion and row._rightRegion._label then
            for _, cell in ipairs({row._leftRegion, row._rightRegion}) do
                local usable = cell:GetWidth() - W.Theme.sidePad - W.Theme.rightPad - W.Theme.labelGap
                assert(cell._label:GetStringWidth() + cell._control:GetWidth() <= usable,
                    "dual row overflow: " .. cell._label:GetText())
            end
        end
    end
end
-- Button, segmented and dropdown text must fit its own control in every locale.
local function checkTextFits(label, width, padding, kind)
    assert(label:GetStringWidth() + padding <= width,
        kind .. " text overflow: " .. label:GetText())
end
local function checkInteractiveText(node)
    if node._qfx == "rowButton" and node._lbl then
        checkTextFits(node._lbl, node:GetWidth(), 12, "button")
    elseif node._qfx == "segmented" and node._fs then
        checkTextFits(node._fs, node:GetWidth(), 12, "segmented")
    elseif node._qfx == "resetRow" and node._buttons then
        for _, button in ipairs(node._buttons) do
            checkTextFits(button._label, button:GetWidth(), 12, "reset button")
        end
    end
    if node._openMenu and node._label then
        checkTextFits(node._label, node:GetWidth(), 28, "dropdown")
    end
    for _, child in ipairs(node.children or {}) do checkInteractiveText(child) end
end
for _, page in pairs(f.pages) do checkInteractiveText(page.content) end
if launcher and launcher.activePage then checkInteractiveText(launcher.activePage.content) end
local complete, missing = W:ValidateAddonWindow(f)
assert(complete, table.concat(missing, ", "))
assert(f.chrome.footer.version:GetText():find(version, 1, true))
local destinations = { "1049855225", "https://discord.gg/HVJ2y4v7k4", "https://github.com/zhufei1000/QFXMinimapTools" }
for index, value in ipairs(destinations) do
    assert(f.chrome.footer.buttons[index]._icon:GetTexture() == media .. f.chrome.contacts[index].icon)
    f.chrome.footer.buttons[index]:Click()
    assert(f.chrome.copyDialog.editBox:GetText() == value)
end
local dialog = f.chrome.copyDialog
Q:ToggleOptions(); assert(not f:IsShown() and not dialog:IsShown())
local frameCount, refreshCount = #frames, #W._refresh
Q:ToggleOptions(); assert(Q.optionsFrame == f and f:IsShown())
assert(loads == managerCalls and configLoads == configCalls, "reopening must not load either provider again")
assert(#frames == frameCount and #W._refresh == refreshCount, "reopening must reuse all controls")
nav("indicators")
local function checkPixelSlider(page, label, field, values)
    local cell = find(page, label .. " (px)")._leftRegion
    local box = assert(walk(cell, function(node) return node._qfx == "valueBox" end))
    local original = Q.db.minimap[field]
    for _, value in ipairs(values) do
        Q.db.minimap[field] = value
        Q:RefreshOptionsControlState()
        assert(box:GetText() == tostring(value), "slider value must be numeric: " .. label)
        assert(box:GetStringWidth() <= box:GetWidth() - 4, "slider value clipped: " .. label)
    end
    Q.db.minimap[field] = original
    Q:RefreshOptionsControlState()
end
checkPixelSlider(f.pages.indicators, Q.L.INDICATOR_SIZE, "indicatorSize", {12, 16, 40})
checkPixelSlider(f.pages.indicators, Q.L.INDICATOR_SPACING, "indicatorSpacing", {0, 4, 24})
local barToggle = find(f.pages.indicators, Q.L.TOP_BAR)._leftRegion._control
local anchorSelector = find(f.pages.indicators, Q.L.INDICATOR_ANCHOR)._leftRegion._control
local directionSelector = find(f.pages.indicators, Q.L.INDICATOR_DIRECTION)._leftRegion._control
local indicatorColor = find(f.pages.indicators, Q.L.INDICATOR_COLOR)._leftRegion._control
assert(anchorSelector._label:GetText() == Q.L.INDICATOR_ANCHOR_Q)
assert(segment(directionSelector, "UP")._active)
segment(directionSelector, "RIGHT"):Click()
assert(Q.db.minimap.indicatorDirection == "RIGHT")
segment(directionSelector, "UP"):Click()
assert(indicatorColor._label:GetText() == Q.L.INDICATOR_COLOR_CLASS)
local iconReset, iconSwatch = table.unpack(indicatorColor:GetParent()._dimTargets)
assert(not iconSwatch:IsShown() and iconReset._qfx == "reset")
indicatorColor._openMenu()
indicatorColor._menu._rows[2]:Click()
assert(iconSwatch:IsShown() and Q.db.minimap.indicatorColorMode == "CUSTOM")
iconSwatch:Click()
ColorPickerFrame.cfg.swatchFunc()
assert(Q.db.minimap.indicatorColor[2] == .3 and Q.db.bag.mainButtonColor[2] == 1)
ColorPickerFrame.cfg.cancelFunc()
iconReset:Click()
assert(not iconSwatch:IsShown() and Q.db.minimap.indicatorColorMode == "CLASS")
local style = find(f.pages.indicators, Q.L.TOP_BAR_STYLE)._leftRegion._control
local opacity = find(f.pages.indicators, Q.L.TOP_BAR_OPACITY .. " (%)")._leftRegion._control
local divider = find(f.pages.indicators, Q.L.TOP_BAR)._rightRegion._control
local edge = find(f.pages.indicators, Q.L.INDICATOR_ANCHOR)._rightRegion._control
assert(edge:GetAlpha() == .35)
anchorSelector._openMenu()
anchorSelector._menu._rows[2]:Click()
assert(Q.db.minimap.indicatorAnchor == "TOPLEFT" and edge:GetAlpha() == 1)
anchorSelector._openMenu()
anchorSelector._menu._rows[1]:Click()
assert(Q.db.minimap.indicatorAnchor == "Q" and edge:GetAlpha() == .35)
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
    segment(style, key):Click()
    assert(segment(style, key)._active)
    assert(Q.db.minimap.topBarStyle == key)
    if key == "TRANSPARENT" then
        assert(opacity:GetAlpha() == .35 and bar.fill.gradient[3].a == 0)
    elseif key == "SOLID" then
        assert(opacity:GetAlpha() == 1 and bar.fill.gradient[2].a == .75 and bar.fill.gradient[3].a == .75)
    end
end
for _, percent in ipairs({0, 100}) do
    opacity:SetValue(percent)
    local box = walk(opacity:GetParent(), function(node) return node._qfx == "valueBox" end)
    assert(box:GetText() == tostring(percent))
    assert(bar.fill.gradient[2].a == percent / 100 and bar.fill.gradient[3].a == percent / 100)
end
barToggle:Click()
assert(Q:UpdateTopBar() and not bar:IsShown())
Minimap = nil
assert(not Q.db.minimap.topBar and anchorSelector:GetAlpha() == 1 and directionSelector:GetAlpha() == 1)
local weightSelector = find(f.pages.indicators, Q.L.INDICATOR_WEIGHT)._leftRegion._control
for weight = 0, 3 do
    local option = segment(weightSelector, weight)
    option:Click()
    local label = ({Q.L.INDICATOR_WEIGHT_THIN, Q.L.INDICATOR_WEIGHT_REGULAR,
        Q.L.INDICATOR_WEIGHT_MEDIUM, Q.L.INDICATOR_WEIGHT_BOLD})[weight + 1]
    assert(Q.db.minimap.indicatorWeight == weight and option._active and option._fs:GetText() == label)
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
assert(segment(position, "DOWN")._active and segment(position, "DOWN")._fs:GetText() == Q.L.BUTTON_BELOW_Q)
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
pins._closeMenu()
segment(position, "UP"):Click()
assert(Q.db.bag.pinnedDirection == "UP" and Q:IsButtonPinned(addonButtonName))
pins._openMenu()
assert(pins._menu._rows[1]._key == addonButtonName)
pins._menu._rows[1]:Click()
assert(not Q:IsButtonPinned(addonButtonName) and pins._label:GetText() == Q.L.BUTTON_NONE_SELECTED)
pins._closeMenu()
Q.db.bag.enabled = false; Q:RefreshOptionsControlState()
assert(pins:GetAlpha() == .35 and position:GetAlpha() == .35 and colorMode:GetAlpha() == .35)
assert(find(f.pages.bag, Q.L.BUTTON_SCALE)._leftRegion._control:GetAlpha() == .35)
local exclude = find(f.pages.bag, Q.L.EXCLUDE)
assert(exclude._leftRegion._control:GetAlpha() == .35 and exclude:GetHeight() == W.Theme.rowH * 2)
Q.db.bag.enabled = true; Q:RefreshOptionsControlState()
nav("minimap")
local borderToggle = find(f.pages.minimap, Q.L.LOCK_MINIMAP)._rightRegion._control
local borderOpacity = find(f.pages.minimap, Q.L.BORDER_OPACITY .. " (%)")._leftRegion._control
local borderSize = find(f.pages.minimap, Q.L.BORDER_SIZE .. " (px)")._leftRegion._control
local opacityBox = walk(borderOpacity:GetParent(), function(node) return node._qfx == "valueBox" end)
assert(not Q.db.minimap.borderEnabled and borderSize:GetValue() == 1 and borderOpacity:GetValue() == 75)
assert(borderOpacity:GetAlpha() == .35 and borderSize:GetAlpha() == .35)
borderOpacity:SetValue(20)
assert(Q.db.minimap.borderOpacity == 75)
borderToggle:Click()
assert(Q.db.minimap.borderEnabled and borderOpacity:GetAlpha() == 1 and borderSize:GetAlpha() == 1)
Q.squareBorder = object("Frame", UIParent)
Q:ApplySquareBorderStyle()
assert(Q.squareBorder:GetAlpha() == .75 and Q.squareBorder:IsShown())
local cachedStyle, applies = Q.squareBorderStyleState, changes
for _, percent in ipairs({0, 100, 49}) do
    borderOpacity:SetValue(percent)
    assert(Q.db.minimap.borderOpacity == percent and opacityBox:GetText() == tostring(percent))
    assert(Q.squareBorder:GetAlpha() == percent / 100 and Q.squareBorderStyleState == cachedStyle)
    assert(changes == applies and Q.db.minimap.topBarOpacity == 100)
end
Q:SetBorderColor(.3, .4, .5, .6, true)
assert(Q.squareBorder:GetAlpha() == .49 and Q:GetBorderStyle().a == .6)
Q:SetBorderPreset("GOLD")
assert(Q.squareBorder:GetAlpha() == .49 and Q:GetBorderStyle().preset == "GOLD")
borderToggle:Click()
Q:ApplySquareBorderStyle()
assert(not Q.squareBorder:IsShown() and borderOpacity:GetAlpha() == .35)
Q.squareBorder = nil
local slider = find(f.pages.minimap, Q.L.MINIMAP_SCALE)._leftRegion._control
local steps = slider:GetParent()._dimTargets
assert(steps[1]._step == 1 and steps[2]._step == -1)
steps[1]:Click()
assert(math.abs(Q.db.minimap.scale - 1.21) < .0001)
local scaleBox = walk(slider:GetParent(), function(node) return node._qfx == "valueBox" end)
assert(scaleBox:GetText() == "1.21")
steps[2]:Click()
assert(math.abs(Q.db.minimap.scale - 1.20) < .0001 and scaleBox:GetText() == "1.20")
scaleBox:SetText("1.37")
scaleBox:GetScript("OnEditFocusLost")(scaleBox)
assert(math.abs(Q.db.minimap.scale - 1.37) < .0001)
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
    checkPixelSlider(f.pages.flight, Q.L.FLIGHT_POS_Y, "flightPosY", {-240, -55, 40})
    status = "Profession changed"; Q:RefreshOptionsControlState()
    assert(walk(f.pages.flight.content, function(node) return node._qfx == "statusRow" and node._value:GetText() == status end))
end
nav("advanced")
local resetRow = assert(walk(f.pages.advanced.content, function(node) return node._qfx == "resetRow" end))
local reload, reset = table.unpack(resetRow._buttons)
assert(reset._label:GetText() == Q.L.RESET and reload._label:GetText() == Q.L.RELOAD)
combat = true; Q:RefreshOptionsControlState()
assert(not reload:IsEnabled() and not reset:IsEnabled())
combat = false; Q:RefreshOptionsControlState()
reset:Click()
local confirm = assert(walk(UIParent, function(node) return node._qfxConfirmStyle == "danger" and node:IsShown() end))
assert(confirm._accept._lbl:GetText() == Q.L.RESET_ACCEPT and confirm._cancel._lbl:GetText() == Q.L.CANCEL)
confirm._cancel:Click()
assert(Q.db.minimap.scale == 1.4 and not confirm:IsShown())
before = changes; reload:Click(); assert(changes == before + 1, "native advanced page must retain reload")
local oldDB = Q.db
reset:Click()
local accepted = assert(walk(UIParent, function(node) return node._qfxConfirmStyle == "danger" and node:IsShown() end))
accepted._accept:Click()
assert(Q.db ~= oldDB and Q.db.minimap.scale == 1.2 and not accepted:IsShown())
nav("minimap")
assert(slider:GetValue() == 1.2 and borderOpacity:GetValue() == 75 and not Q.db.minimap.borderEnabled,
    "existing controls must read the replacement DB")
nav("indicators")
assert(segment(weightSelector, 2)._active and segment(directionSelector, "UP")._active)
nav("advanced")
if launcher then launcher:Show() end
local localizedFrames = { [Q.LOCALE] = f }
for _, language in ipairs({"enUS", "zhCN", "zhTW"}) do
    setLanguage(language)
    assert(Q.optionsFrame.selectedPage == "advanced")
    assert(Q.optionsFrame == localizedFrames[language] or not localizedFrames[language])
    assert(Q.L.TITLE == ({ enUS = "QFX Minimap Tools", zhCN = "QFX 小地图工具", zhTW = "QFX 小地圖工具" })[language])
    if launcher then
        assert(launcher.name == Q.L.TITLE and launcher.activePage == launcher.pages[language])
        assert(walk(launcher.activePage.content, function(node)
            return node._qfx == "rowButton" and node._lbl:GetText() == Q.L.OPEN_OPTIONS
        end))
    end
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
if launcher then launcher:Hide() end
assert(#UISpecialFrames == 1)
-- Check the actual texture tint and direction through hover, click, hide and drag.
UnitClass = function() return "Mage", "MAGE" end
RAID_CLASS_COLORS = { MAGE = { r = .25, g = .8, b = 1 } }
function methods:SetVertexColor(r, g, b, a)
    self.tint = {r, g, b, a}
    if a then self:SetAlpha(a) end
end
Minimap = object("Frame", UIParent)
Minimap:SetSize(198, 198)
function GameTooltip:SetOwner(owner) self.owner = owner end
function GameTooltip:IsOwned(owner) return self.owner == owner end
GameTooltip:SetScript("OnHide", function(self) self.owner = nil end)
function methods:SetTexCoord(...) self.uv = {...} end
function methods:SetHitRectInsets(...) self.insets = {...} end
Q.RescanButtons, Q.LayoutBag, Q.LayoutIndicatorColumn = noop, noop, noop
Q.db.bag.enabled, Q.db.bag.autoClose, Q.db.bag.mainButtonOffsetY = true, false, 0
Q:CreateBagFrames()
local trigger, bag = Q.bagButton, Q.bagFrame
assert(not trigger.qfxHighlight:IsShown(), "login must start with the highlight hidden")
Q:ApplyBagSettings()
assert(not trigger.qfxHighlight:IsShown(), "settings refresh must not light the idle arrows")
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
    local glow = trigger.qfxHighlight
    assert(trigger:GetWidth() == 22 and trigger:GetHeight() == 22)
    assert(trigger.qfxIcon:GetWidth() == (shift == 0 and 22 or 26))
    assert(glow:IsShown() == (shift ~= 0))
    if shift ~= 0 then assert(glow:GetAlpha() == .45) end
    assert(glow:GetTexture() == trigger.qfxIcon:GetTexture() and glow.uv[1] == uv[1] and glow.uv[2] == uv[2])
    assert(uv[1] == (open and 27 or 5) / 32 and uv[2] == (open and 5 or 27) / 32)
    assert(uv[3] == 5 / 32 and uv[4] == 27 / 32 and trigger.qfxIcon.point[4] == shift)
    checkColor(.6, .4, .2)
end
checkArt(false, 0)
trigger:GetScript("OnEnter")(trigger)
assert(GameTooltip:IsOwned(trigger) and GameTooltip:IsShown() and GameTooltip:GetText() == Q.L.BAG_EXPAND)
checkArt(false, -2)
Q:SetBagButtonColor(0, 0, 0)
assert(trigger.qfxHighlight.tint[1] == .4 and trigger.qfxHighlight:GetAlpha() == .45 and trigger.qfxHighlight:IsShown())
Q:SetBagButtonColor(.6, .4, .2)
trigger:Click()
assert(bag:IsShown())
assert(GameTooltip:GetText() == Q.L.BAG_COLLAPSE)
trigger:Click()
assert(not bag:IsShown() and GameTooltip:GetText() == Q.L.BAG_EXPAND)
trigger:Click()
checkArt(true, 2)
trigger:GetScript("OnLeave")(trigger)
assert(not GameTooltip:IsShown())
checkArt(true, 0)
Q:CloseBag()
Q:RefreshBagButtonColor()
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
cursorY = cursorY - 25 * Minimap:GetEffectiveScale()
trigger:GetScript("OnUpdate")(trigger)
trigger:GetScript("OnDragStop")(trigger)
trigger:Click()
assert(Q.db.bag.mainButtonOffsetY == -25 and not bag:IsShown() and not trigger:GetScript("OnUpdate"))
trigger:Click()
trigger:GetScript("OnEnter")(trigger)
assert(GameTooltip:GetText() == Q.L.BAG_COLLAPSE)
trigger:GetScript("OnDragStart")(trigger)
assert(not GameTooltip:IsShown())
Q.IsOutdoorFlightCenterActive = function() return true end
Q:PlaceBagButton()
assert(not trigger:IsShown() and not bag:IsShown())
assert(not trigger.qfxDragging and not trigger:GetScript("OnUpdate"), "flight must stop an unfinished drag")
checkArt(false, 0)
print("PASS: " .. mode .. " " .. locale .. (forever and " forever" or " retail") .. ": expand button, seven pages, chrome, contacts, native entry, state, combat, locale and cleanup")

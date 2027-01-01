local ADDON_NAME, QMT = ...
QMT = QMT or {}
_G.QFXMinimapTools = QMT

local L = setmetatable({}, { __index = function(_, key) return QMT.L and QMT.L[key] end })

local function ReloadUICompat()
    if _G.ReloadUI then
        local ok = pcall(_G.ReloadUI)
        if ok then return end
    end
    if C_UI and C_UI.Reload then
        local ok = pcall(C_UI.Reload)
        if ok then return end
    end
    if QMT.Print then QMT.Print("/reload") else print("/reload") end
end

local function RefreshStatsFromOptions()
    if QMT.RefreshStatUpdaterState then QMT:RefreshStatUpdaterState() end
    if QMT.RefreshPhaseEventRegistration then QMT:RefreshPhaseEventRegistration() end
    if QMT.PlaceAllStatFrames then QMT:PlaceAllStatFrames() end
    if QMT.UpdateAllStats then QMT:UpdateAllStats() end
    if QMT.UpdateUtilityRow then QMT:UpdateUtilityRow() end
    if QMT.ApplyDifficultyFramePosition then QMT:ApplyDifficultyFramePosition() end
    if QMT.ApplyTrackingButtonPosition then QMT:ApplyTrackingButtonPosition() end
end

function QMT:CommitOptions(applyFunc)
    if applyFunc then
        applyFunc()
    else
        self:ApplyAll()
    end
    if self.RefreshOptionsControlState then self:RefreshOptionsControlState() end
end

local function ApplyFlightOptions()
    if QMT.RefreshGatheringProfessionCache then QMT:RefreshGatheringProfessionCache() end
    QMT:ApplyAll()
    if QMT.RefreshFlightEventRegistration then QMT:RefreshFlightEventRegistration() end
    if QMT.RefreshOutdoorFlightWatcher then QMT:RefreshOutdoorFlightWatcher() end
    if QMT.UpdateOutdoorFlightCenterState then QMT:UpdateOutdoorFlightCenterState(true) end
end

local function GetPinnedButtonsSummary()
    local count = QMT:GetPinnedButtonCount()
    if count == 0 then return L.BUTTON_NONE_SELECTED end
    return string.format(L.BUTTON_COUNT_SELECTED, count)
end

function QMT:GetManagerSettingsPages()
    return {
        {key = "overview", title = L.OVERVIEW or "Overview"},
        {key = "minimap", title = L.MINIMAP},
        {key = "stats", title = L.STATS},
        {key = "indicators", title = L.MAP_COMPONENTS},
        {key = "bag", title = L.BUTTONS},
        {key = "flight", title = L.FLIGHT_SECTION},
        {key = "advanced", title = L.ADVANCED or "Advanced"},
    }
end

function QMT:ShowOptions()
    local frame = self:CreateOptionsFrame()
    if not frame then return end
    if frame:IsShown() then self:RefreshOptionsControlState() else frame:Show() end
end

function QMT:ToggleOptions()
    local f = self:CreateOptionsFrame()
    if not f then return end
    if f:IsShown() then f:Hide() else f:Show() end
end

function QMT:RegisterSettingsCategory()
    if self.settingsRegistered then return true end

    -- WoW Forever deliberately stays out of the Blizzard Settings frame; the
    -- addon is configured by right-clicking the expand button, /qfmt, or QFX Addon Manager.
    if self.IsForever and self:IsForever() then
        self.settingsRegistered = true
        return false
    end

    local panel = self:CreateSettingsPanel()
    local registered = false

    if Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory then
        local category = Settings.RegisterCanvasLayoutCategory(panel, L.TITLE)
        Settings.RegisterAddOnCategory(category)
        self.settingsCategory = category
        self.settingsCategoryID = category and category.ID
        registered = true
    elseif InterfaceOptions_AddCategory then -- ui-lint: allow qfx/foreign-options-framework -- Native fallback for clients without Settings.
        InterfaceOptions_AddCategory(panel)
        registered = true
    end

    if registered then
        self.settingsRegistered = true
        self.settingsRegisterRetryCount = 0
        return true
    end

    self.settingsRegisterRetryCount = (self.settingsRegisterRetryCount or 0) + 1
    if C_Timer and not self.settingsRegisterRetryQueued and self.settingsRegisterRetryCount <= 10 then
        self.settingsRegisterRetryQueued = true
        C_Timer.After(1, function()
            QMT.settingsRegisterRetryQueued = nil
            QMT:RegisterSettingsCategory()
        end)
    end
    return false
end

function QMT:OpenBlizzardSettingsCategory()
    self:RegisterSettingsCategory()
    if Settings and Settings.OpenToCategory and self.settingsCategoryID then
        Settings.OpenToCategory(self.settingsCategoryID)
    elseif InterfaceOptionsFrame_OpenToCategory and self.settingsPanel then
        InterfaceOptionsFrame_OpenToCategory(self.settingsPanel)
        InterfaceOptionsFrame_OpenToCategory(self.settingsPanel)
    else
        self:ShowOptions()
    end
end

-- Native settings use widget configs directly. Read through self.db on every
-- refresh, since resetting defaults replaces the entire SavedVariables table.
local function MapOff() return not QMT.db.minimap.enabled end
local function BagOff() return not QMT.db.bag.enabled end
local function BorderOff() return MapOff() or not QMT.db.minimap.borderEnabled end
local function BarOff() return MapOff() or not QMT.db.minimap.topBar end
local function ManualOff() return MapOff() or QMT.db.minimap.topBar end
local function FlightOff() return MapOff() or not QMT.db.minimap.flightCenter end

local function Setting(kind, text, group, field, disabled, apply, tip)
    return {
        type = kind, text = text, disabled = disabled, tooltip = tip,
        getValue = function() return QMT.db[group][field] end,
        setValue = function(value)
            QMT.db[group][field] = value
            QMT:CommitOptions(apply)
        end,
    }
end

local function Toggle(text, group, field, disabled, apply, tip)
    return Setting("toggle", text, group, field, disabled, apply, tip)
end

local function Slider(text, group, field, low, high, step, disabled, apply, unit, tip)
    -- Keep the narrow editable value box numeric, including negative offsets.
    if unit then text = text .. " (" .. unit .. ")" end
    local cfg = Setting("slider", text, group, field, disabled, apply, tip)
    cfg.min, cfg.max, cfg.step = low, high, step
    cfg.steppers, cfg.labelsBelow = true, true
    return cfg
end

local function Choice(kind, text, field, order, prefix, disabled, apply, tip)
    local cfg = Setting(kind, text, "minimap", field, disabled, apply, tip)
    cfg.order, cfg.values = order, {}
    for _, key in ipairs(order) do cfg.values[key] = L[prefix .. key] end
    return cfg
end

local function ColorMode(text, tip, disabled, getMode, setMode, getColor, setColor)
    return {
        type = "colorMode", text = text, tooltip = tip, disabled = disabled, width = 150,
        modes = {CLASS = L.INDICATOR_COLOR_CLASS, CUSTOM = L.INDICATOR_COLOR_CUSTOM},
        order = {"CLASS", "CUSTOM"}, customKey = "CUSTOM", defaultMode = "CLASS",
        resetTooltip = L.BAG_COLOR_RESET, getMode = getMode,
        setMode = function(mode) setMode(QMT, mode) end,
        getColor = function() return getColor(QMT) end,
        setColor = function(r, g, b) setColor(QMT, r, g, b) end,
    }
end

local function ResetPosition() QMT:ResetMinimapPosition() end
local function Rescan() QMT:RescanButtons(true); QMT:RefreshOptionsControlState() end
local function LayoutIcons() QMT:LayoutIndicatorColumn(); QMT:RequestSmartTopRightSnap() end
local function RefreshBorder() QMT:ApplySquareBorderStyle() end
local function RefreshBar() QMT:RefreshTopBarStyle() end

local function Actions(...)
    local buttons = {...}
    for _, spec in ipairs(buttons) do spec.width = 136 end
    return {type = "buttonRow", buttons = buttons}
end

local function BuildIndicators(Row)
    Row(Toggle(L.TOP_BAR, "minimap", "topBar", MapOff, nil, L.TOP_BAR_TIP),
        Toggle(L.TOP_BAR_DIVIDER, "minimap", "topBarDivider", BarOff, RefreshBar))
    Row(Choice("segmented", L.TOP_BAR_STYLE, "topBarStyle", {"GRADIENT", "SOLID", "TRANSPARENT"},
        "TOP_BAR_", BarOff, RefreshBar))
    Row(Slider(L.TOP_BAR_OPACITY, "minimap", "topBarOpacity", 0, 100, 1,
        function() return BarOff() or QMT.db.minimap.topBarStyle == "TRANSPARENT" end, RefreshBar, "%"))
    Row(Choice("dropdown", L.INDICATOR_ANCHOR, "indicatorAnchor",
            {"Q", "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT"},
            "INDICATOR_ANCHOR_", ManualOff, LayoutIcons, L.INDICATOR_ANCHOR_TIP),
        Choice("dropdown", L.INDICATOR_LAYER, "indicatorLayer", {"ON", "OUTSIDE", "INSIDE"},
            "INDICATOR_LAYER_", function() return ManualOff() or QMT.db.minimap.indicatorAnchor == "Q" end,
            LayoutIcons, L.INDICATOR_LAYER_TIP))
    Row(Choice("segmented", L.INDICATOR_DIRECTION, "indicatorDirection", {"UP", "DOWN", "LEFT", "RIGHT"},
        "INDICATOR_", ManualOff, LayoutIcons, L.INDICATOR_DIRECTION_TIP))
    local size = Slider(L.INDICATOR_SIZE, "minimap", "indicatorSize", 12, 40, 1, MapOff, nil, "px", L.INDICATOR_SIZE_TIP)
    size.setValue = function(v) QMT:SetIndicatorSize(v) end
    Row(size)
    Row({type = "segmented", text = L.INDICATOR_WEIGHT, tooltip = L.INDICATOR_WEIGHT_TIP, disabled = MapOff,
        order = {0, 1, 2, 3}, values = {[0] = L.INDICATOR_WEIGHT_THIN, L.INDICATOR_WEIGHT_REGULAR,
            L.INDICATOR_WEIGHT_MEDIUM, L.INDICATOR_WEIGHT_BOLD},
        getValue = function() return QMT:GetIndicatorWeight() end,
        setValue = function(v) QMT:SetIndicatorWeight(v) end})
    local gap = Slider(L.INDICATOR_SPACING, "minimap", "indicatorSpacing", 0, 24, 1, MapOff, nil, "px", L.INDICATOR_SPACING_TIP)
    gap.setValue = function(v) QMT:SetIndicatorSpacing(v) end
    Row(gap)
    Row(ColorMode(L.INDICATOR_COLOR, L.INDICATOR_COLOR_TIP, MapOff,
        function() return QMT.db.minimap.indicatorColorMode end, QMT.SetIndicatorColorMode,
        QMT.GetCustomIndicatorColor, QMT.SetIndicatorColor))
end

local function BuildBag(W, Row)
    Row(Toggle(L.COLLECT_BUTTONS, "bag", "enabled"), Toggle(L.AUTO_CLOSE, "bag", "autoClose", BagOff))
    Row(ColorMode(L.BAG_BUTTON_COLOR, L.BAG_BUTTON_COLOR_TIP, BagOff,
        function() return QMT.db.bag.mainButtonColorMode end, QMT.SetBagButtonColorMode,
        QMT.GetCustomBagButtonColor, QMT.SetBagButtonColor))
    local items = {}
    local pins = {type = "checkboxDropdown", text = L.PINNED_BUTTONS, tooltip = L.PINNED_BUTTONS_TIP,
        items = items, disabled = BagOff, summaryFn = GetPinnedButtonsSummary,
        getFn = function(name) return QMT:IsButtonPinned(name) end,
        setFn = function(name, checked) QMT:SetButtonPinned(name, checked) end}
    -- Rebuild only the menu rows when opened, since other addons can load late.
    local menu = Row(pins)._leftRegion._control
    local open = menu._openMenu
    menu._openMenu = function()
        if W:IsDisabled(pins) then return end
        QMT:RescanButtons(true)
        QMT:UpdatePinnableButtonItems(items)
        menu._invalidateMenu()
        open()
    end
    Row({type = "segmented", text = L.PINNED_BUTTON_POSITION, disabled = BagOff,
        values = {DOWN = L.BUTTON_BELOW_Q, UP = L.BUTTON_ABOVE_Q}, order = {"DOWN", "UP"},
        getValue = function() return QMT.db.bag.pinnedDirection end,
        setValue = function(v) QMT:SetPinnedButtonDirection(v) end})
    Row(Slider(L.BUTTON_SCALE, "bag", "buttonScale", 0.7, 1.4, 0.05, BagOff))
    Row(Slider(L.BUTTONS_PER_ROW, "bag", "buttonsPerRow", 1, 10, 1, BagOff))
    Row({type = "input", layout = "stacked", text = L.EXCLUDE, disabled = BagOff,
        getValue = function() return QMT.db.bag.exclude or "" end,
        setValue = function(v)
            QMT.db.bag.exclude = v
            QMT:InvalidateExcludeCache()
            QMT:RestoreCollectedButtons()
            QMT:CommitOptions()
        end})
    Row(Actions({text = L.RESCAN, onClick = Rescan}))
end

function QMT:BuildFactoryPage(W, page, key)
    local parent, y = page.content, -W.Theme.pad
    local function Section(title, note)
        local _, h = W:SectionHeader(parent, title, y, {note = note})
        y = y - h
    end
    local function Prepare(cfg)
        if not cfg then return end
        cfg.blockInCombat, cfg.combatTooltip = true, L.COMBAT_LOCKED
        -- Menus and color pickers can outlive the enabled state of their row.
        for _, name in ipairs({"setValue", "setMode", "setColor", "setFn"}) do
            local setter = cfg[name]
            if setter then
                cfg[name] = function(...)
                    if not W:IsDisabled(cfg) then setter(...) end
                end
            end
        end
    end
    local function Row(left, right)
        Prepare(left)
        Prepare(right)
        local row, h = W:DualRow(parent, y, left, right)
        y = y - h
        return row
    end
    local function Stat(label, field)
        return Toggle(label, "display", field, nil, RefreshStatsFromOptions)
    end
    if key == "launcher" then
        Section(L.TITLE, L.PANEL_DESC)
        Row({type = "buttonRow", buttons = {
            {text = L.OPEN_OPTIONS, width = 184, onClick = function() self:ShowOptions() end},
            {text = L.RESET_MINIMAP_POSITION, width = 152, onClick = ResetPosition, tooltip = L.RESET_POSITION_TIP},
        }})
        W:Note(parent, y, L.COMMAND_HINT)
        return
    elseif key == "overview" then
        Section(L.OVERVIEW, L.OVERVIEW_DESC)
        Row(Actions({text = L.RESET_MINIMAP_POSITION, onClick = ResetPosition, tooltip = L.RESET_POSITION_TIP},
            {text = L.RESCAN, onClick = Rescan}))
        Section(L.QUICK_SWITCHES, L.QUICK_SWITCHES_DESC)
        Row(Toggle(L.ENABLE_ENHANCE, "minimap", "enabled"), Toggle(L.COLLECT_BUTTONS, "bag", "enabled"))
        Row(Stat(L.SHOW_LOCATION, "location"), Stat(L.SHOW_COORDS, "coordinates"))
        Row(Stat(L.SHOW_SYSTEM, "system"))
        Section(L.SIMPLE_USAGE, L.SIMPLE_USAGE_DESC)
        y = W:Note(parent, y, L.BAG_USAGE)
        y = W:Note(parent, y, L.BAG_POSITION_TIP)
        y = W:Note(parent, y, L.COMMAND_HINT)
    elseif key == "minimap" then
        Section(L.MINIMAP, L.MINIMAP_DESC)
        Row(Toggle(L.ENABLE_ENHANCE, "minimap", "enabled"), Toggle(L.HIDE_COMPARTMENT, "minimap", "hideCompartment", MapOff))
        Row(Toggle(L.LOCK_MINIMAP, "minimap", "locked", MapOff, nil, L.UNLOCK_MOVE_TIP),
            Toggle(L.SHOW_BORDER, "minimap", "borderEnabled", MapOff, nil, L.BORDER_SIZE_TIP))
        local presets = {CUSTOM = L.BORDER_CUSTOM, RUNTIME = L.BORDER_CUSTOM}
        for _, id in ipairs(self.borderPresetOrder) do
            local preset = self.borderPresets[id]
            presets[id] = preset and preset.label or id
        end
        Row({type = "dropdown", text = L.BORDER_STYLE, values = presets, order = self.borderPresetOrder,
            disabled = BorderOff, getValue = function()
                return self.runtimeBorderStyle and "RUNTIME" or self.db.minimap.borderPreset
            end, setValue = function(value) self:SetBorderPreset(value) end})
        Row(Slider(L.BORDER_SIZE, "minimap", "borderSize", 1, 12, 1, BorderOff, nil, "px"))
        Row(Slider(L.BORDER_OPACITY, "minimap", "borderOpacity", 0, 100, 1, BorderOff, RefreshBorder, "%", L.BORDER_OPACITY_TIP))
        Row(Slider(L.MINIMAP_SCALE, "minimap", "scale", 0.7, 2, 0.01, MapOff))
        Row(Actions({text = L.RESET_MINIMAP_POSITION, onClick = ResetPosition, tooltip = L.RESET_POSITION_TIP}))
        y = W:Note(parent, y, L.UNLOCK_MOVE_TIP)
    elseif key == "stats" then
        Section(L.STATS, L.STATS_DESC)
        Row(Stat(L.SHOW_LOCATION, "location"), Stat(L.SHOW_COORDS, "coordinates"))
        Row(Stat(L.SHOW_TIME, "time"), Stat(L.SHOW_SYSTEM, "system"))
        Row(Stat(L.SHOW_DIFFICULTY, "difficulty"), not self:IsForever() and Stat(L.SHOW_PHASE_ID, "phaseID") or nil)
        Row(Slider(L.FONT_SIZE, "display", "fontSize", 8, 22, 1, nil, RefreshStatsFromOptions, "px"))
        Row(Slider(L.COORDS_DECIMALS, "display", "coordsDecimals", 0, 2, 1, nil, RefreshStatsFromOptions))
    elseif key == "indicators" then
        Section(L.MAP_COMPONENTS, L.MAP_COMPONENTS_DESC)
        BuildIndicators(Row)
    elseif key == "bag" then
        Section(L.BUTTONS, L.BUTTONS_DESC)
        BuildBag(W, Row)
        y = W:Note(parent, y, L.BAG_POSITION_TIP)
    elseif key == "flight" then
        Section(L.FLIGHT_SECTION, self:IsForever() and L.FOREVER_FLIGHT_UNSUPPORTED or L.FLIGHT_DESC)
        if not self:IsForever() then
            Row(Toggle(L.FLIGHT_CENTER, "minimap", "flightCenter", MapOff, ApplyFlightOptions))
            Row(Toggle(L.FLIGHT_GATHERING_ONLY, "minimap", "flightCenterOnlyGathering", FlightOff,
                ApplyFlightOptions, L.FLIGHT_GATHERING_ONLY_TIP))
            local _, h = W:StatusRow(parent, y, {wrap = true, height = W.Theme.sliderRowH,
                getText = function() return self:GetGatheringProfessionStatusText() end})
            y = y - h
            Row(Slider(L.FLIGHT_SCALE, "minimap", "flightScale", 1, 3, 0.05, FlightOff, ApplyFlightOptions))
            Row(Slider(L.FLIGHT_ALPHA, "minimap", "flightAlpha", 0.10, 1, 0.05, FlightOff, ApplyFlightOptions))
            Row(Slider(L.FLIGHT_POS_Y, "minimap", "flightPosY", -240, 40, 1, FlightOff, ApplyFlightOptions, "px"))
        end
    elseif key == "advanced" then
        Section(L.ADVANCED, L.ADVANCED_DESC)
        Row({type = "dropdown", text = L.UI_LANGUAGE, order = {"AUTO", "zhCN", "zhTW", "enUS"},
            values = {AUTO = L.LANGUAGE_AUTO, zhCN = L.LANGUAGE_ZH, zhTW = L.LANGUAGE_ZH_TW, enUS = L.LANGUAGE_EN},
            getValue = function() return self.db.ui.language end, setValue = function(v) self:SetUILanguage(v) end})
        Row({type = "toggle", text = L.SHOW_CPU_USAGE, tooltip = L.CPU_PROFILE_RELOAD,
            getValue = function() return self.IsCPUProfilerDisabled and self:IsCPUProfilerDisabled() or false end,
            setValue = function(v) if self.ApplyCPUProfilerSetting then self:ApplyCPUProfilerSetting(v, "user") end end})
        local reset, h = W:ResetRow(parent, y, {width = 136, buttons = {
            {text = L.RESET, confirm = true, danger = true, confirmText = L.RESET_CONFIRM,
                acceptText = L.RESET_ACCEPT, cancelText = L.CANCEL,
                onReset = function() if not W:InCombatLocked() then self:ResetDefaults() end end},
            {text = L.RELOAD, onReset = function() if not W:InCombatLocked() then ReloadUICompat() end end},
        }})
        W:RegisterRefresh(function()
            local enabled = not W:InCombatLocked()
            for _, button in ipairs(reset._buttons) do
                button:SetEnabled(enabled)
                button:SetAlpha(enabled and 1 or 0.35)
            end
        end)
        y = y - h
    end
    page:SetContentHeight(-y + W.Theme.pad)
end

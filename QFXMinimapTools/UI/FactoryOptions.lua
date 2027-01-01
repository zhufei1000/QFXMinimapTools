local ADDON_NAME, QMT = ...

local factoryFrames = {}
local version, mediaFactory
local CONFIG_ADDON = ADDON_NAME .. "_Config"

local function ResolveFactory()
    local W = rawget(_G, "QFXWidgets")
    if type(W) == "table" and (tonumber(W.VERSION) or 0) >= 51
        and (tonumber(W.CLOSE_BUTTON_REVISION) or 0) >= 2
        and (tonumber(W.COPY_DIALOG_REVISION) or 0) >= 2
        and (tonumber(W.CONTENT_INPUT_REVISION) or 0) >= 1
        and type(W.AddonWindow) == "function"
        and type(W.DualRow) == "function" and type(W.NavList) == "function" then
        return W
    end
end

-- Only fill missing media. A shared factory keeps its provider's skin and paths.
local function EnsureMedia(W)
    if mediaFactory == W then return end
    local root = "Interface\\AddOns\\" .. CONFIG_ADDON .. "\\Media\\"
    for key, file in pairs({
        CircleTexture = "circle-crisp.blp", PillTexture = "pill-crisp.blp",
        SliderThumbTexture = "slider-thumb-crisp.blp", ArrowTexture = "dropdown-chevron.blp",
        CloseTexture = "close-x.blp", AddonPowerTexture = "addon-power.blp",
        DefaultAddonIcon = "addon-fei.blp",
    }) do
        if W[key] == nil then W["Set" .. key](W, root .. file) end
    end
    local missing = {}
    for key, value in pairs({
        logo = root .. "brand-extension-emblem.blp", logoRatio = 2,
        watermark = root .. "brand-watermark-v3.blp", watermarkRatio = 16,
        watermarkTint = { 1, 1, 1, 0.78 }, sheenMask = root .. "brand-sheen-mask.blp",
        nameplate = false, nameplateRatio = false, nameplateTexCoord = false,
        contactRoot = root,
    }) do
        if W.Brand[key] == nil then missing[key] = value end
    end
    if next(missing) then W:SetBrand(missing) end
    mediaFactory = W
end

local function EnsureFactory()
    local W = ResolveFactory()
    local manager = rawget(_G, "QFXAddonManager")
    if not W and manager and type(manager.EnsureConfigLoaded) == "function" then
        manager.EnsureConfigLoaded()
        W = ResolveFactory()
    end
    if not W and C_AddOns and C_AddOns.LoadAddOn then
        C_AddOns.LoadAddOn(CONFIG_ADDON)
        W = ResolveFactory()
    end
    if W then EnsureMedia(W) end
    return W
end

local function SaveOffsets(frame)
    local offsets = {}
    for key, page in pairs(frame.pages or {}) do
        if page.GetOffset then offsets[key] = page:GetOffset() end
    end
    return offsets
end

local function BuildPage(W, page, key)
    W:BeginPage(page.content)
    W:ResetRows(page.content)
    local ok, err = pcall(QMT.BuildFactoryPage, QMT, W, page, key)
    W:EndPage()
    if not ok then error(err) end
end

-- Register only an empty canvas at login. Loading the factory and creating
-- the launcher are deferred until the user actually visits Blizzard Settings.
function QMT:CreateSettingsPanel()
    if self.settingsPanel then return self.settingsPanel end
    local panel = CreateFrame("Frame", "QFXMinimapToolsSettingsPanel", UIParent)
    panel:Hide()
    panel.name = self.L.TITLE
    panel.pages = {}
    panel:SetScript("OnShow", function(frame)
        frame:RegisterEvent("PLAYER_REGEN_DISABLED")
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
        QMT:RefreshSettingsPanelText()
    end)
    panel:SetScript("OnEvent", function(frame)
        if frame.activePage then frame.factory:Refresh(frame.activePage.content) end
    end)
    panel:SetScript("OnHide", panel.UnregisterAllEvents)
    self.settingsPanel = panel
    return panel
end

function QMT:RefreshSettingsPanelText()
    local panel = self.settingsPanel
    if not panel then return end
    panel.name = self.L.TITLE
    if not panel:IsVisible() then return end
    local W = EnsureFactory()
    if not W then
        if not panel.warning then
            panel.warning = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
            panel.warning:SetPoint("TOPLEFT", 16, -16)
            panel.warning:SetPoint("TOPRIGHT", -16, -16)
        end
        panel.warning:SetText(self.L.CONFIG_UNAVAILABLE)
        panel.warning:Show()
        return
    end
    if panel.warning then panel.warning:Hide() end
    local page = panel.pages[self.LOCALE]
    if not page then
        page = {content = CreateFrame("Frame", nil, panel)}
        page.content:SetAllPoints(panel)
        BuildPage(W, page, "launcher")
        panel.pages[self.LOCALE] = page
    end
    if panel.activePage and panel.activePage ~= page then panel.activePage.content:Hide() end
    panel.factory, panel.activePage = W, page
    page.content:Show()
    W:Refresh(page.content)
end

local function SelectPage(frame, key)
    if not frame.pageKeys[key] then key = "overview" end
    if not frame.pages[key] then
        local page = frame.factory:ScrollPage(frame.content, { reserveBar = true })
        frame.pages[key] = page
        BuildPage(frame.factory, page, key)
        page:ScrollTo(frame.offsets[key] or 0)
    end
    frame.selectedPage = key
    for pageKey, page in pairs(frame.pages) do
        page.frame:SetShown(pageKey == key)
    end
    frame.nav:Refresh()
    if frame:IsShown() then QMT:RefreshOptionsControlState() end
end

local function CreateFactoryFrame(W, offsets)
    local frame = CreateFrame("Frame", nil, UIParent)
    frame.factory = W
    frame.pages = {}
    frame.pageKeys = {}
    frame.offsets = offsets or {}
    frame:SetSize(880, 640)
    frame:SetPoint("CENTER")
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
    frame:Hide()
    if not version then
        version = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or ""
    end
    frame.chrome = W:AddonWindow(frame, {
        title = QMT.L.TITLE, version = version, locale = QMT.LOCALE,
        repository = "https://github.com/zhufei1000/QFXMinimapTools",
    })
    local root = frame.chrome.content
    frame.sidebar = CreateFrame("Frame", nil, root)
    frame.sidebar:SetPoint("TOPLEFT")
    frame.sidebar:SetPoint("BOTTOMLEFT")
    frame.sidebar:SetWidth(174)
    W:SkinFrame(frame.sidebar)
    W:Perimeter(frame.sidebar, { opacity = 0.72 })
    frame.content = CreateFrame("Frame", nil, root)
    frame.content:SetPoint("TOPLEFT", frame.sidebar, "TOPRIGHT", W.Theme.pad, 0)
    frame.content:SetPoint("BOTTOMRIGHT")
    local items = {}
    for _, info in ipairs(QMT:GetManagerSettingsPages()) do
        items[#items + 1] = { key = info.key, label = info.title }
        frame.pageKeys[info.key] = true
    end
    frame.nav = W:NavList(frame.sidebar, {
        mode = "fixed", x = W.Theme.pad, y = -W.Theme.pad,
        width = 174 - W.Theme.pad * 2, items = items,
        getActive = function() return frame.selectedPage end,
        onSelect = function(key) SelectPage(frame, key) end,
    })
    frame:SetScript("OnEvent", function()
        if frame:IsShown() then QMT:RefreshOptionsControlState() end
    end)
    frame:SetScript("OnShow", function(self)
        self:RegisterEvent("PLAYER_REGEN_DISABLED")
        self:RegisterEvent("PLAYER_REGEN_ENABLED")
        self:RegisterEvent("SKILL_LINES_CHANGED")
        QMT:RefreshOptionsControlState()
    end)
    frame:HookScript("OnHide", frame.UnregisterAllEvents)
    return frame
end

function QMT:RefreshOptionsControlState()
    local frame = self.optionsFrame
    if not frame then return end
    local page = frame.pages[frame.selectedPage]
    if page then frame.factory:Refresh(page.content) end
end

function QMT:CreateOptionsFrame()
    local W = EnsureFactory()
    if not W then
        self.Print(self.L.CONFIG_UNAVAILABLE)
        return
    end
    local locale = self.LOCALE
    local old, frame = self.optionsFrame, factoryFrames[locale]
    if old and old == frame then return frame end
    local selected = old and old.selectedPage or "overview"
    if old then old:Hide() end
    if not frame then
        frame = CreateFactoryFrame(W, old and SaveOffsets(old))
        factoryFrames[locale] = frame
    end
    self.optionsFrame = frame
    -- Escape resolves the currently selected locale through UISpecialFrames.
    _G.QFXMinimapToolsOptionsFrame = frame
    SelectPage(frame, selected)
    if UISpecialFrames then
        local found
        for _, name in ipairs(UISpecialFrames) do
            if name == "QFXMinimapToolsOptionsFrame" then found = true; break end
        end
        if not found then UISpecialFrames[#UISpecialFrames + 1] = "QFXMinimapToolsOptionsFrame" end
    end
    return frame
end

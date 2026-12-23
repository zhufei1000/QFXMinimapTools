local ADDON_NAME, QMT = ...
QMT = QMT or {}
_G.QFXMinimapTools = QMT

local L = setmetatable({}, { __index = function(_, key) return QMT.L and QMT.L[key] end })
local SafeCall = QMT.SafeCall
local Clamp = QMT.Clamp
local Round = QMT.Round
local AccentHex = QMT.AccentHex
local DisplayAccentHex = QMT.DisplayAccentHex
local ColorText = QMT.ColorText
local IsDescendant = QMT.IsDescendant
local Print = QMT.Print
local NormalizeLanguageChoice = QMT.NormalizeLanguageChoice
local SelectLocale = QMT.SelectLocale

local function QFXCapturePoints(frame)
    local points = {}
    if not frame or not frame.GetNumPoints or not frame.GetPoint then return points end
    local count = frame:GetNumPoints() or 0
    for i = 1, count do points[#points + 1] = {frame:GetPoint(i)} end
    return points
end

local function QFXRestorePoints(frame, points)
    if not frame or not frame.ClearAllPoints or not frame.SetPoint then return end
    frame:ClearAllPoints()
    for _, point in ipairs(points or {}) do
        if point and point[1] then SafeCall(frame.SetPoint, frame, unpack(point)) end
    end
end

local function QFXIsMouseEnabled(frame)
    if frame and frame.IsMouseEnabled then
        local enabled = SafeCall(frame.IsMouseEnabled, frame)
        if enabled ~= nil then return enabled and true or false end
    end
    return nil
end

-- Flight-center mode must hide managed controls without changing Blizzard's
-- own Show/Hide state. Only alpha and mouse interaction are temporarily
-- suppressed; the exact pre-flight values are restored on landing.
function QMT:SetFrameFlightSuppressed(frame, suppressed)
    if not frame then return end
    self.flightSuppressedFrameStates = self.flightSuppressedFrameStates or {}
    local state = self.flightSuppressedFrameStates[frame]

    if suppressed then
        if not state then
            state = {
                alpha = frame.GetAlpha and frame:GetAlpha() or 1,
                mouseEnabled = QFXIsMouseEnabled(frame),
            }
            self.flightSuppressedFrameStates[frame] = state
        end
        if frame.SetAlpha then SafeCall(frame.SetAlpha, frame, 0) end
        if frame.EnableMouse then SafeCall(frame.EnableMouse, frame, false) end
        return
    end

    if not state then return end
    if frame.SetAlpha then SafeCall(frame.SetAlpha, frame, state.alpha or 1) end
    if frame.EnableMouse and state.mouseEnabled ~= nil then
        SafeCall(frame.EnableMouse, frame, state.mouseEnabled)
    end
    self.flightSuppressedFrameStates[frame] = nil
end

function QMT:RestoreAllFlightSuppressedFrames()
    for frame, state in pairs(self.flightSuppressedFrameStates or {}) do
        if frame and state then
            if frame.SetAlpha then SafeCall(frame.SetAlpha, frame, state.alpha or 1) end
            if frame.EnableMouse and state.mouseEnabled ~= nil then
                SafeCall(frame.EnableMouse, frame, state.mouseEnabled)
            end
        end
    end
    self.flightSuppressedFrameStates = {}
end

function QMT:CaptureOriginalMinimapState()
    if self.originalMinimapState or not Minimap or not MinimapCluster then return end
    self.originalMinimapState = {
        minimap = {
            points = QFXCapturePoints(Minimap),
            scale = Minimap.GetScale and Minimap:GetScale() or 1,
            alpha = Minimap.GetAlpha and Minimap:GetAlpha() or 1,
            clamped = Minimap.IsClampedToScreen and Minimap:IsClampedToScreen() or nil,
            frameStrata = QMT.GetReadableFrameStrata(Minimap),
            frameLevel = Minimap.GetFrameLevel and Minimap:GetFrameLevel() or nil,
            maskTexture = (Minimap.GetMaskTexture and SafeCall(Minimap.GetMaskTexture, Minimap)) or "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask",
        },
        cluster = {
            points = QFXCapturePoints(MinimapCluster),
            scale = MinimapCluster.GetScale and MinimapCluster:GetScale() or 1,
            clamped = MinimapCluster.IsClampedToScreen and MinimapCluster:IsClampedToScreen() or nil,
            frameStrata = QMT.GetReadableFrameStrata(MinimapCluster),
            frameLevel = MinimapCluster.GetFrameLevel and MinimapCluster:GetFrameLevel() or nil,
        },
    }
end

function QMT:RestoreOriginalMinimapState()
    local state = self.originalMinimapState
    if not state or not Minimap or not MinimapCluster then return end
    local map = state.minimap or {}
    local cluster = state.cluster or {}
    if self.flightModeActive then self:RestoreOutdoorFlightCenterVisual() end
    QFXRestorePoints(MinimapCluster, cluster.points)
    QFXRestorePoints(Minimap, map.points)
    if MinimapCluster.SetScale then SafeCall(MinimapCluster.SetScale, MinimapCluster, cluster.scale or 1) end
    if Minimap.SetScale then SafeCall(Minimap.SetScale, Minimap, map.scale or 1) end
    if Minimap.SetAlpha then SafeCall(Minimap.SetAlpha, Minimap, map.alpha or 1) end
    if MinimapCluster.SetClampedToScreen and cluster.clamped ~= nil then SafeCall(MinimapCluster.SetClampedToScreen, MinimapCluster, cluster.clamped) end
    if Minimap.SetClampedToScreen and map.clamped ~= nil then SafeCall(Minimap.SetClampedToScreen, Minimap, map.clamped) end
    if MinimapCluster.SetFrameStrata and cluster.frameStrata then SafeCall(MinimapCluster.SetFrameStrata, MinimapCluster, cluster.frameStrata) end
    if MinimapCluster.SetFrameLevel and cluster.frameLevel then SafeCall(MinimapCluster.SetFrameLevel, MinimapCluster, cluster.frameLevel) end
    if Minimap.SetFrameStrata and map.frameStrata then SafeCall(Minimap.SetFrameStrata, Minimap, map.frameStrata) end
    if Minimap.SetFrameLevel and map.frameLevel then SafeCall(Minimap.SetFrameLevel, Minimap, map.frameLevel) end
    if Minimap.SetMaskTexture and map.maskTexture then SafeCall(Minimap.SetMaskTexture, Minimap, map.maskTexture) end
end

function QMT:ResetMinimapPosition()
    if not self.db or not self.db.minimap then return end
    local db = self.db.minimap
    db.autoSnap = true
    db.locked = true
    db.manualPoint = nil
    local inset = self:GetSnapInset()
    db.snapX = -inset
    db.snapY = -inset
    self:ApplyAll()
    self:RefreshOptionsControlState()
    Print(L.POSITION_RESET_DONE)
end

-- ############################################################
-- Minimap enhancement
-- ############################################################

local roundMinimapArtNames = {
    "MinimapBorder",
    "MinimapBorderTop",
    "MinimapBackdrop",
    "MiniMapMailBorder",
    "MiniMapBattlefieldBorder",
    "MinimapNorthTag",
}

local function LooksLikeRoundMinimapArt(region)
    if not region or not region.GetTexture then return false end
    -- Camelot's minimap frame is atlas-based (UI-HUD-Minimap-Frame and its
    -- rotated/underlay variants), so check the atlas name before the file path.
    if region.GetAtlas then
        local atlas = region:GetAtlas()
        if type(atlas) == "string" then
            atlas = atlas:lower()
            if atlas:find("minimap", 1, true)
                and (atlas:find("frame", 1, true) or atlas:find("border", 1, true)) then
                return true
            end
        end
    end
    local tex = region:GetTexture()
    if type(tex) ~= "string" then return false end
    tex = tex:lower()
    if tex:find("qfxminimaptools", 1, true) then return false end
    if tex:find("border", 1, true) or tex:find("arch", 1, true) or tex:find("minimap%-trackingborder") then
        return tex:find("minimap", 1, true) or tex:find("mini%-map", 1, true) or tex:find("trackingborder", 1, true)
    end
    return false
end

function QMT:CaptureRoundMinimapArt()
    if self.roundMinimapArtCaptured then return end
    self.roundMinimapArtCaptured = true
    self.roundMinimapArt = {}

    local function AddArt(obj)
        if not obj or obj == self.squareBorder or self.roundMinimapArt[obj] then return end
        if obj.GetObjectType and obj:GetObjectType() == "Frame" and obj.GetName and tostring(obj:GetName() or ""):find("QFXMinimapTools") then return end
        self.roundMinimapArt[obj] = {
            alpha = obj.GetAlpha and obj:GetAlpha() or 1,
            -- Do not use "and/or" boolean fallback here: a legitimate false
            -- IsShown() result would otherwise be converted to true.
            shown = not obj.IsShown or obj:IsShown(),
        }
    end

    for _, name in ipairs(roundMinimapArtNames) do AddArt(_G[name]) end
    if MinimapCluster then
        AddArt(MinimapCluster.BorderTop)
        AddArt(MinimapCluster.BorderBottom)
    end
    if Minimap then
        for _, region in ipairs({Minimap:GetRegions()}) do
            if LooksLikeRoundMinimapArt(region) then AddArt(region) end
        end
    end
    if MinimapCluster then
        for _, region in ipairs({MinimapCluster:GetRegions()}) do
            if LooksLikeRoundMinimapArt(region) then AddArt(region) end
        end
    end
end

function QMT:SetRoundMinimapArtHidden(hidden)
    self:CaptureRoundMinimapArt()
    for obj, info in pairs(self.roundMinimapArt or {}) do
        if obj and obj.SetAlpha then
            if hidden then
                obj:SetAlpha(0)
                if obj.Hide then obj:Hide() end
            else
                obj:SetAlpha(info.alpha or 1)
                if info.shown and obj.Show then obj:Show() end
            end
        end
    end
end

local nativeMinimapControlNames = {
    -- Default header / title / time / tracking / zoom / top overlay controls.
    "MinimapZoneTextButton",
    "MinimapZoneText",
    "MinimapToggleButton",
    "MinimapCompassTexture",
    "MinimapCompassTextureUnderlay",
    "MiniMapWorldMapButton",
    "MinimapZoomIn",
    "MinimapZoomOut",
    "TimeManagerClockButton",
    "GameTimeFrame",
    "AddonCompartmentFrame",
    "GarrisonLandingPageMinimapButton",
}

function QMT:ShouldCleanSquareMinimap()
    return self.db and self.db.minimap and self.db.minimap.enabled and self.db.minimap.square
end

local function QFXShouldHideNativeCalendar(frame)
    return frame == _G.GameTimeFrame and QMT:ShouldUseCustomCalendarIndicator()
end

local function ShouldHideTopBarZone(frame)
    return QMT.db and QMT.db.minimap.enabled and QMT.db.minimap.topBar
        and (frame == _G.MinimapZoneTextButton or frame == _G.MinimapZoneText
            or (MinimapCluster and frame == MinimapCluster.ZoneTextButton))
end

function QMT:CaptureNativeMinimapControls()
    if self.nativeMinimapControlsCaptured then return end
    self.nativeMinimapControlsCaptured = true
    self.nativeMinimapControls = {}

    local function AddObj(obj)
        if not obj or obj == self.bagButton or obj == self.bagFrame or obj == self.squareBorder then return end
        if self.nativeMinimapControls[obj] then return end
        self.nativeMinimapControls[obj] = {
            alpha = obj.GetAlpha and obj:GetAlpha() or 1,
            shown = obj.IsShown and obj:IsShown() or false,
        }
        if obj.HookScript and not obj.QFXMinimapToolsCleanHook then
            obj:HookScript("OnShow", function(frame)
                if QMT.IsOutdoorFlightCenterActive and QMT:IsOutdoorFlightCenterActive() then
                    SafeCall(QMT.SetFrameFlightSuppressed, QMT, frame, true)
                elseif (QMT:ShouldCleanSquareMinimap() or QFXShouldHideNativeCalendar(frame) or ShouldHideTopBarZone(frame)) and frame.Hide then
                    frame:Hide()
                end
            end)
            obj.QFXMinimapToolsCleanHook = true
        end
    end

    for _, name in ipairs(nativeMinimapControlNames) do AddObj(_G[name]) end

    if MinimapCluster then
        AddObj(MinimapCluster.ZoneTextButton)
        AddObj(MinimapCluster.BorderTop)
        AddObj(MinimapCluster.BorderBottom)
        AddObj(_G.AddonCompartmentFrame)
        AddObj(MinimapCluster.MinimapContainer and MinimapCluster.MinimapContainer.Header)
        -- Camelot-only minimap art and native coordinate text. DielFrame is the
        -- day/night ring added by Blizzard_Minimap/Camelot/Diel.lua.
        AddObj(MinimapCluster.DielFrame)
        AddObj(MinimapCluster.PlayerCoords)
        local playerCoords = MinimapCluster.MinimapContainer and MinimapCluster.MinimapContainer.PlayerCoords
        AddObj(playerCoords)
        if playerCoords then AddObj(playerCoords.CoordText) end
    end

    if Minimap then
        -- Retail 12.x exposes these as children instead of the old globals.
        -- MinimapMixin:OnEnter() explicitly shows them, so keep them in the
        -- managed set and let the OnShow hook suppress them in clean mode.
        AddObj(Minimap.ZoomIn)
        AddObj(Minimap.ZoomOut)
        for _, region in ipairs({Minimap:GetRegions()}) do
            if LooksLikeRoundMinimapArt(region) then AddObj(region) end
        end
    end
end

function QMT:SetNativeMinimapControlsHidden(hidden)
    self:CaptureNativeMinimapControls()
    for obj, info in pairs(self.nativeMinimapControls or {}) do
        if obj then
            if hidden or QFXShouldHideNativeCalendar(obj) or ShouldHideTopBarZone(obj) then
                if obj.SetAlpha then obj:SetAlpha(0) end
                if obj.Hide then obj:Hide() end
            else
                if self.IsOutdoorFlightCenterActive and self:IsOutdoorFlightCenterActive() then
                    SafeCall(self.SetFrameFlightSuppressed, self, obj, true)
                else
                    SafeCall(self.SetFrameFlightSuppressed, self, obj, false)
                    if obj.SetAlpha then obj:SetAlpha(info.alpha or 1) end
                    if info.shown and obj.Show then obj:Show() end
                end
            end
        end
    end
end

local TOP_BAR_HEIGHT, TOP_BAR_PAD = 24, 6

function QMT:GetTopBarSideWidth()
    -- Keep at least 30% of the bar for a title centered on the map.
    return math.max(1, Minimap:GetWidth() * 0.35 - 2 * TOP_BAR_PAD)
end

function QMT:RefreshTopBarStyle()
    local bar = self.topBar
    if not bar then return end
    local db = self.db.minimap
    local widgets = rawget(_G, "QFXWidgets")
    local accent = widgets and widgets.Skin and widgets.Skin.accent
    local r, g, b = 0.29, 0.61, 0.98
    if accent then r, g, b = accent[1], accent[2], accent[3] end
    if db.borderEnabled then
        local style = self:GetBorderStyle()
        r, g, b = style.r, style.g, style.b
    end

    -- Opacity applies only to the background. Keep labels and icons legible.
    local opacity = db.topBarStyle == "TRANSPARENT" and 0 or db.topBarOpacity / 100
    local gradient = db.topBarStyle == "GRADIENT"
    local red, green, blue = 0.045 + r * 0.06, 0.064 + g * 0.06, 0.095 + b * 0.06
    if bar.fill.SetGradient and CreateColor then
        local fade = gradient and math.min(0.10, opacity, 1 - opacity) or 0
        local lift = gradient and 0.045 or 0
        bar.fill:SetColorTexture(1, 1, 1, 1)
        bar.fill:SetGradient("VERTICAL",
            CreateColor(red - lift, green - lift, blue - lift, opacity - fade),
            CreateColor(red + lift, green + lift, blue + lift, opacity + fade))
    else
        bar.fill:SetColorTexture(red, green, blue, opacity)
    end
    bar.highlight:SetColorTexture(0.78, 0.89, 1, opacity * 0.16)
    bar.divider:SetColorTexture(0.25 + r * 0.45, 0.3 + g * 0.45, 0.38 + b * 0.45, 0.48)
    bar.divider:SetShown(db.topBarDivider)
end

function QMT:UpdateTopBar()
    local db = self.db and self.db.minimap
    local enabled = db ~= nil and db.enabled == true and db.topBar == true
        and Minimap ~= nil and not self.flightModeActive
    local shown = self.topBar ~= nil and self.topBar:IsShown()
    if enabled == shown then return false end
    if InCombatLockdown and InCombatLockdown() then
        self.pendingMinimapSettings = true
        return false
    end
    if not enabled then
        self.topBar:Hide()
        self:UpdateSquareBorderPosition()
        return true
    end
    if not self.topBar then
        local bar = CreateFrame("Frame", "QFXMinimapToolsTopBar", Minimap)
        bar.padding = TOP_BAR_PAD
        bar:Hide()
        bar:SetPoint("BOTTOMLEFT", Minimap, "TOPLEFT", 0, 0)
        bar:SetPoint("BOTTOMRIGHT", Minimap, "TOPRIGHT", 0, 0)
        bar:SetHeight(TOP_BAR_HEIGHT)
        bar:SetFrameStrata("HIGH")
        bar:SetFrameLevel((Minimap:GetFrameLevel() or 0) + 20)
        bar:EnableMouse(false)
        bar.fill = bar:CreateTexture(nil, "BACKGROUND")
        bar.fill:SetAllPoints()
        bar.highlight = bar:CreateTexture(nil, "BORDER")
        bar.highlight:SetPoint("TOPLEFT")
        bar.highlight:SetPoint("TOPRIGHT")
        bar.highlight:SetHeight(1)
        bar.divider = bar:CreateTexture(nil, "BORDER")
        bar.divider:SetPoint("BOTTOMLEFT")
        bar.divider:SetPoint("BOTTOMRIGHT")
        bar.divider:SetHeight(1)
        self.topBar = bar
        bar:SetScript("OnSizeChanged", function() QMT:RequestAttachedElementRefresh(true) end)
    end
    self:RefreshTopBarStyle()
    self.topBar:Show()
    self:UpdateSquareBorderPosition()
    return true
end

function QMT:UpdateTopBarTitleWidth()
    local bar = self.topBar
    local location = self.statFrames and self.statFrames.location
    if not bar or not bar:IsShown() or not location or location.topBar ~= bar then return end
    local inset = math.max(bar.iconWidth or 0, bar.badgeWidth or 0, bar.difficultyTextWidth or 0)
    local width = math.max(1, Minimap:GetWidth() - 2 * (inset + TOP_BAR_PAD * 2))
    if location.topBarTextWidth ~= width then
        location.Text:SetWidth(width)
        location.topBarTextWidth = width
    end
end

function QMT:GetSnapInset()
    local db = self.db and self.db.minimap
    local inset = 9
    if db and db.borderEnabled ~= false then
        inset = math.max((tonumber(db.borderSize) or 1) * 3, 9)
    end
    if self.GetIndicatorSnapInset then
        inset = math.max(inset, self:GetIndicatorSnapInset())
    end
    return inset
end

function QMT:CreateSnapAnchor()
    if self.snapAnchor then return self.snapAnchor end
    local anchor = CreateFrame("Frame", "QFXMinimapToolsTopRightAnchor", UIParent)
    anchor:SetSize(1, 1)
    local inset = self:GetSnapInset()
    anchor:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -inset, -inset)
    self.snapAnchor = anchor
    return anchor
end

function QMT:UpdateSquareBorderPosition(edgeSize)
    if self.squareBorder and Minimap then
        self.squareBorder:SetFrameStrata("LOW")
        if self.squareBorder.SetFrameLevel and Minimap.GetFrameLevel then
            self.squareBorder:SetFrameLevel(math.max(0, (Minimap:GetFrameLevel() or 1) - 1))
        end
        edgeSize = edgeSize or (self.runtimeBorderStyle and self.runtimeBorderStyle.edgeSize) or self.db.minimap.borderSize
        self.squareBorder:ClearAllPoints()
        local top = self.topBar and self.topBar:IsShown() and self.topBar or Minimap
        self.squareBorder:SetPoint("TOPLEFT", top, "TOPLEFT", -edgeSize, edgeSize)
        self.squareBorder:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", edgeSize, -edgeSize)
    end
end

function QMT:RefreshMinimapAttachedElements(updateStats, layoutBag, force)
    local topBarChanged = self:UpdateTopBar()
    SafeCall(self.ApplyQueueStatusButtonPosition, self, force)
    SafeCall(self.ApplyMailFramePosition, self, force)
    SafeCall(self.ApplyTrackingButtonPosition, self, force)
    SafeCall(self.ApplyDifficultyFramePosition, self, force)
    SafeCall(self.ApplyExpansionLandingPageButtonPosition, self, force)
    SafeCall(self.UpdateUtilityRow, self)
    if self.ApplyNativeControlSkin then SafeCall(self.ApplyNativeControlSkin, self) end
    SafeCall(self.PlaceBagButton, self)
    SafeCall(self.LayoutIndicatorColumn, self)
    if self.statFrames then
        if self.PlaceAllStatFrames then
            SafeCall(self.PlaceAllStatFrames, self)
        else
            for key in pairs(self.statFrames) do SafeCall(self.PlaceStatFrame, self, key) end
        end
        if updateStats or topBarChanged then SafeCall(self.UpdateAllStats, self) end
    end
    if layoutBag and self.bagFrame and (self.bagFrame:IsShown() or self.bagPinExtent) then SafeCall(self.LayoutBag, self) end
    if self.IsOutdoorFlightCenterActive and self:IsOutdoorFlightCenterActive() and self.HideOutdoorFlightMinimapControls then
        SafeCall(self.HideOutdoorFlightMinimapControls, self)
    end
end

local function QFXFlushAttachedElementRefresh()
    QMT.attachedRefreshQueued = false
    local doStats = QMT.refreshStatsQueued
    local doLayout = QMT.refreshBagLayoutQueued
    QMT.refreshStatsQueued = false
    QMT.refreshBagLayoutQueued = false
    SafeCall(QMT.RefreshMinimapAttachedElements, QMT, doStats, doLayout)
end

function QMT:RequestAttachedElementRefresh(updateStats, layoutBag)
    self.refreshStatsQueued = self.refreshStatsQueued or updateStats
    self.refreshBagLayoutQueued = self.refreshBagLayoutQueued or layoutBag
    if self.attachedRefreshQueued then return end
    self.attachedRefreshQueued = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0, QFXFlushAttachedElementRefresh)
    else
        QFXFlushAttachedElementRefresh()
    end
end


local function QFXAddUniqueFrame(list, seen, frame)
    if frame and not seen[frame] then
        seen[frame] = true
        list[#list + 1] = frame
    end
end

-- Native frame lookups are constant in practice, but the old implementations
-- allocated one or two fresh tables on every call. These lists are scanned by
-- mail/queue/difficulty refreshes during every zone change, so cache the list
-- and rebuild it only when one of its source references actually changes.
function QMT:GetNativeQueueFrames()
    local cluster = MinimapCluster
    local s1, s2 = _G.QueueStatusMinimapButton, _G.QueueStatusButton
    local s3 = cluster and cluster.QueueStatusMinimapButton
    local s4 = cluster and cluster.QueueStatusButton
    local cache = self.nativeQueueFrameCache
    if cache and cache[2] == s1 and cache[3] == s2 and cache[4] == s3 and cache[5] == s4 then
        return cache[1]
    end
    local frames, seen = {}, {}
    QFXAddUniqueFrame(frames, seen, s1)
    QFXAddUniqueFrame(frames, seen, s2)
    QFXAddUniqueFrame(frames, seen, s3)
    QFXAddUniqueFrame(frames, seen, s4)
    cache = {frames, s1, s2, s3, s4}
    self.nativeQueueFrameCache = cache
    return frames
end

function QMT:GetManagedNativeQueueFrame()
    local frames = self.GetNativeQueueFrames and self:GetNativeQueueFrames() or {}
    for _, frame in ipairs(frames) do
        if frame.IsShown and frame:IsShown() then return frame end
    end
    return frames[1]
end


function QMT:CaptureNativeQueueFrame(frame)
    if not frame then return end
    self.queueStatusOriginal = self.queueStatusOriginal or {}
    if self.queueStatusOriginal[frame] then return end
    self.queueStatusOriginal[frame] = {
        parent = frame.GetParent and frame:GetParent(),
        points = QFXCapturePoints(frame),
        scale = frame.GetScale and frame:GetScale() or 1,
        width = frame.GetWidth and frame:GetWidth(),
        height = frame.GetHeight and frame:GetHeight(),
        alpha = frame.GetAlpha and frame:GetAlpha() or 1,
        frameStrata = QMT.GetReadableFrameStrata(frame),
        frameLevel = frame.GetFrameLevel and frame:GetFrameLevel() or nil,
        mouseEnabled = QFXIsMouseEnabled(frame),
    }
end

local function QFXRestoreNativeQueueFrame(frame, original)
    if not frame or not original then return end
    SafeCall(frame.SetParent, frame, original.parent or MinimapCluster or Minimap)
    QFXRestorePoints(frame, original.points)
    if original.scale and frame.SetScale then SafeCall(frame.SetScale, frame, original.scale) end
    if original.width and original.height and frame.SetSize then
        SafeCall(frame.SetSize, frame, original.width, original.height)
    end
    if frame.SetAlpha then SafeCall(frame.SetAlpha, frame, original.alpha or 1) end
    if frame.SetFrameStrata and original.frameStrata then SafeCall(frame.SetFrameStrata, frame, original.frameStrata) end
    if frame.SetFrameLevel and original.frameLevel then SafeCall(frame.SetFrameLevel, frame, original.frameLevel) end
    if frame.EnableMouse and original.mouseEnabled ~= nil then SafeCall(frame.EnableMouse, frame, original.mouseEnabled) end
    if QMT.RestoreIconBackgroundAndBorder then QMT:RestoreIconBackgroundAndBorder(frame) end
    -- Blizzard owns current queue visibility; do not restore a stale login snapshot.
end


function QMT:ApplyQueueStatusButtonPosition(force)
    if not Minimap then return end
    local frames = self:GetNativeQueueFrames()
    if not frames or #frames == 0 then return end
    local flightActive = self.IsOutdoorFlightCenterActive and self:IsOutdoorFlightCenterActive()
    local clean = self:ShouldCleanSquareMinimap()
    local level = Minimap.GetFrameLevel and Minimap:GetFrameLevel() or 0
    local state = self.queueStatusLayoutState
    if not force and state and state.clean == clean and state.flight == flightActive
        and state.frames == frames and state.level == level then
        return
    end

    if not clean then
        for _, q in ipairs(frames) do
            SafeCall(self.SetFrameFlightSuppressed, self, q, false)
            QFXRestoreNativeQueueFrame(q, self.queueStatusOriginal and self.queueStatusOriginal[q])
            if flightActive then SafeCall(self.SetFrameFlightSuppressed, self, q, true) end
        end
        self.queueStatusLayoutState = {clean = clean, flight = flightActive, frames = frames, level = level}
        return
    end

    for _, q in ipairs(frames) do
        self:CaptureNativeQueueFrame(q)
        if not flightActive then SafeCall(self.SetFrameFlightSuppressed, self, q, false) end

        -- Relocate every known Blizzard queue-eye frame. Some Retail builds expose
        -- both names, but only one is the live visible button for the current queue.
        -- Never call Show(); Blizzard remains the owner of queue visibility.
        SafeCall(q.SetParent, q, Minimap)
        SafeCall(q.ClearAllPoints, q)
        SafeCall(q.SetPoint, q, "BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", -2, 2)
        SafeCall(q.SetSize, q, 24, 24)
        SafeCall(q.SetScale, q, 0.5)
        SafeCall(q.SetFrameStrata, q, "HIGH")
        if q.SetFrameLevel and Minimap.GetFrameLevel then
            SafeCall(q.SetFrameLevel, q, (Minimap:GetFrameLevel() or 0) + 35)
        end
        if q.SetAlpha then SafeCall(q.SetAlpha, q, 1) end
        self:StripIconBackgroundAndBorder(q)
        if flightActive then SafeCall(self.SetFrameFlightSuppressed, self, q, true) end

        if q.HookScript and not q.QFXMinimapToolsQueueHooked then
            q:HookScript("OnShow", function()
                -- Blizzard just changed the frame; force one real re-apply even
                -- though the layout inputs themselves look unchanged.
                QMT:ApplyQueueStatusButtonPosition(true)
            end)
            q.QFXMinimapToolsQueueHooked = true
        end
    end
    self.queueStatusLayoutState = {clean = clean, flight = flightActive, frames = frames, level = level}
end

function QMT:GetNativeMailFrames()
    local cluster = MinimapCluster
    local indicator = cluster and cluster.IndicatorFrame
    -- Retail 10.0.5+ keeps the native mail indicator here. Keep the older
    -- aliases as fallbacks for other client branches and compatibility UIs.
    local s1 = indicator and indicator.MailFrame
    local s2 = indicator and indicator.MailIndicator
    local s3 = cluster and cluster.MailFrame
    local s4, s5 = _G.MiniMapMailFrame, _G.MinimapMailFrame
    local cache = self.nativeMailFrameCache
    if cache and cache[2] == s1 and cache[3] == s2 and cache[4] == s3
        and cache[5] == s4 and cache[6] == s5 then
        return cache[1]
    end
    local frames, seen = {}, {}
    QFXAddUniqueFrame(frames, seen, s1)
    QFXAddUniqueFrame(frames, seen, s2)
    QFXAddUniqueFrame(frames, seen, s3)
    QFXAddUniqueFrame(frames, seen, s4)
    QFXAddUniqueFrame(frames, seen, s5)
    cache = {frames, s1, s2, s3, s4, s5}
    self.nativeMailFrameCache = cache
    return frames
end

function QMT:GetNativeMailFrame()
    local frames = self:GetNativeMailFrames()
    return frames[1]
end

local function QFXHasNewMail()
    if HasNewMail then
        local hasMail = SafeCall(HasNewMail)
        if hasMail ~= nil then return hasMail and true or false end
    end
    for _, mail in ipairs(QMT:GetNativeMailFrames()) do
        if mail.IsShown and mail:IsShown() then return true end
    end
    return false
end

function QMT:ShouldUseCustomMailIndicator()
    return self:ShouldUseUtilityRow()
end

function QMT:CaptureNativeMailFrame(mail)
    if not mail then return end
    self.mailFrameOriginal = self.mailFrameOriginal or {}
    if self.mailFrameOriginal[mail] then return end
    -- QFX only changes visibility interaction state. Do not snapshot or later
    -- overwrite Blizzard/Edit Mode anchors, size, parent, or frame layering.
    self.mailFrameOriginal[mail] = {
        alpha = mail.GetAlpha and mail:GetAlpha() or 1,
        mouseEnabled = QFXIsMouseEnabled(mail),
    }
end

function QMT:RestoreNativeMailFrame()
    for mail, original in pairs(self.mailFrameOriginal or {}) do
        if mail and original then
            if mail.SetAlpha then SafeCall(mail.SetAlpha, mail, original.alpha or 1) end
            if mail.EnableMouse and original.mouseEnabled ~= nil then
                SafeCall(mail.EnableMouse, mail, original.mouseEnabled)
            end
        end
    end
end


function QMT:ApplyMailFramePosition(force)
    local flightActive = self.IsOutdoorFlightCenterActive and self:IsOutdoorFlightCenterActive()
    local useCustom = self:ShouldUseCustomMailIndicator()
    local frames = self:GetNativeMailFrames()
    local state = self.mailFrameLayoutState
    if not force and state and state.custom == useCustom and state.flight == flightActive
        and state.frames == frames then
        -- Mail arrival/removal events still need to refresh the custom calendar
        -- row icon even when the native-frame suppression did not change.
        SafeCall(self.UpdateTimeStatusIcons, self)
        return
    end

    if useCustom or flightActive then
        -- Suppress every known Blizzard mail-frame alias. Retail moved the
        -- active icon to MinimapCluster.IndicatorFrame.MailFrame, while the
        -- old MiniMapMailFrame global may still exist as a separate object.
        -- During flight center the native indicator must stay suppressed too,
        -- otherwise it can reappear at the old top-right cluster position.
        for _, mail in ipairs(frames) do
            self:CaptureNativeMailFrame(mail)
            if flightActive then
                SafeCall(self.SetFrameFlightSuppressed, self, mail, true)
            else
                SafeCall(self.SetFrameFlightSuppressed, self, mail, false)
                if mail.SetAlpha then SafeCall(mail.SetAlpha, mail, 0) end
                if mail.EnableMouse then SafeCall(mail.EnableMouse, mail, false) end
            end
            if mail.HookScript and not mail.QFXMinimapToolsMailSuppressHooked then
                mail:HookScript("OnShow", function(frame)
                    local isFlight = QMT.IsOutdoorFlightCenterActive and QMT:IsOutdoorFlightCenterActive()
                    if isFlight then
                        SafeCall(QMT.SetFrameFlightSuppressed, QMT, frame, true)
                        SafeCall(QMT.UpdateTimeStatusIcons, QMT)
                        return
                    end
                    if not QMT:ShouldUseCustomMailIndicator() then return end
                    local function SuppressNativeMailAgain()
                        if not QMT:ShouldUseCustomMailIndicator() then return end
                        if frame.SetAlpha then SafeCall(frame.SetAlpha, frame, 0) end
                        if frame.EnableMouse then SafeCall(frame.EnableMouse, frame, false) end
                        SafeCall(QMT.UpdateTimeStatusIcons, QMT)
                    end
                    if C_Timer and C_Timer.After then
                        C_Timer.After(0, SuppressNativeMailAgain)
                    else
                        SuppressNativeMailAgain()
                    end
                end)
                mail.QFXMinimapToolsMailSuppressHooked = true
            end
        end

        SafeCall(self.UpdateTimeStatusIcons, self)
    else
        for _, mail in ipairs(frames) do
            SafeCall(self.SetFrameFlightSuppressed, self, mail, false)
        end
        self:RestoreNativeMailFrame()
        SafeCall(self.UpdateTimeStatusIcons, self)
    end
    self.mailFrameLayoutState = {custom = useCustom, flight = flightActive, frames = frames}
end


local function QFXSetTextureOrAtlas(texture, atlas, fallback)
    if not texture then return end
    if atlas and texture.SetAtlas then
        local ok = pcall(texture.SetAtlas, texture, atlas, false)
        if ok then return end
    end
    if fallback and texture.SetTexture then
        SafeCall(texture.SetTexture, texture, fallback, "CLAMP", "CLAMP", "TRILINEAR")
    end
    if texture.SetSnapToPixelGrid then texture:SetSnapToPixelGrid(false) end
    if texture.SetTexelSnappingBias then texture:SetTexelSnappingBias(0) end
end

local function QFXClickNativeFrame(frame, mouseButton)
    if not frame then return end
    mouseButton = mouseButton or "LeftButton"
    local script = frame.GetScript and frame:GetScript("OnClick")
    if script then
        SafeCall(script, frame, mouseButton, false)
    elseif frame.Click then
        SafeCall(frame.Click, frame, mouseButton)
    end
end

local function QFXDecorRegionKey(region)
    if not region then return "" end
    local name = region.GetName and region:GetName() or ""
    local texture = region.GetTexture and region:GetTexture() or ""
    local atlas = region.GetAtlas and region:GetAtlas() or ""
    return string.lower(tostring(name or "") .. " " .. tostring(texture or "") .. " " .. tostring(atlas or ""))
end

local function QFXLooksLikeDecorativeIconLayer(region)
    local key = QFXDecorRegionKey(region)
    if key == "" then return false end
    if key:find("border", 1, true) then return true end
    if key:find("background", 1, true) then return true end
    if key:find("backdrop", 1, true) then return true end
    if key:find("bg", 1, true) then return true end
    if key:find("ring", 1, true) then return true end
    if key:find("circle", 1, true) then return true end
    if key:find("round", 1, true) then return true end
    if key:find("glow", 1, true) then return true end
    if key:find("shadow", 1, true) then return true end
    if key:find("overlay", 1, true) then return true end
    if key:find("highlight", 1, true) then return true end
    if key:find("pushed", 1, true) then return true end
    return false
end

local function QFXRememberAndClearBackdrop(obj)
    if not obj then return end
    if not obj.QFXMinimapToolsBackdropOriginal then
        local original = {}
        if obj.GetBackdropColor then
            local r, g, b, a = SafeCall(obj.GetBackdropColor, obj)
            if r ~= nil then original.color = {r, g, b, a} end
        end
        if obj.GetBackdropBorderColor then
            local r, g, b, a = SafeCall(obj.GetBackdropBorderColor, obj)
            if r ~= nil then original.border = {r, g, b, a} end
        end
        obj.QFXMinimapToolsBackdropOriginal = original
    end
    local original = obj.QFXMinimapToolsBackdropOriginal
    -- Only alter backdrop channels that can be restored later.
    if original and original.color and obj.SetBackdropColor then SafeCall(obj.SetBackdropColor, obj, 0, 0, 0, 0) end
    if original and original.border and obj.SetBackdropBorderColor then SafeCall(obj.SetBackdropBorderColor, obj, 0, 0, 0, 0) end
end

local function QFXRestoreBackdrop(obj)
    local original = obj and obj.QFXMinimapToolsBackdropOriginal
    if not original then return end
    if original.color and obj.SetBackdropColor then SafeCall(obj.SetBackdropColor, obj, unpack(original.color)) end
    if original.border and obj.SetBackdropBorderColor then SafeCall(obj.SetBackdropBorderColor, obj, unpack(original.border)) end
end

function QMT:StripIconBackgroundAndBorder(frame, keepIcon)
    if not frame then return end
    local function VisitRegion(region)
        if not region or region == keepIcon then return end
        local texture = keepIcon and region.GetTexture and region:GetTexture()
        if issecretvalue and issecretvalue(texture) then return end
        -- LibDBIcon uses file IDs for the ring, background and hover overlay.
        local addonChrome = keepIcon and (region == frame.border or region == frame.background
            or texture == 136430 or texture == 136467 or texture == 136477)
        if addonChrome or QFXLooksLikeDecorativeIconLayer(region) then
            if not region.QFXMinimapToolsDecorOriginal then
                region.QFXMinimapToolsDecorOriginal = {
                    alpha = region.GetAlpha and region:GetAlpha() or 1,
                    shown = region.IsShown and region:IsShown() or false,
                }
            end
            if region.SetAlpha then SafeCall(region.SetAlpha, region, 0) end
            if region.Hide then SafeCall(region.Hide, region) end
        end
    end

    QFXRememberAndClearBackdrop(frame)
    if frame.GetRegions then
        for _, region in ipairs({frame:GetRegions()}) do VisitRegion(region) end
    end
    if not keepIcon and frame.GetChildren then
        for _, child in ipairs({frame:GetChildren()}) do
            QFXRememberAndClearBackdrop(child)
            if child.GetRegions then
                for _, region in ipairs({child:GetRegions()}) do VisitRegion(region) end
            end
        end
    end
end

function QMT:RestoreIconBackgroundAndBorder(frame, release)
    if not frame then return end
    local function RestoreRegion(region)
        local original = region and region.QFXMinimapToolsDecorOriginal
        if not original then return end
        if region.SetAlpha then SafeCall(region.SetAlpha, region, original.alpha or 1) end
        if original.shown then
            if region.Show then SafeCall(region.Show, region) end
        elseif region.Hide then
            SafeCall(region.Hide, region)
        end
        if release then region.QFXMinimapToolsDecorOriginal = nil end
    end

    QFXRestoreBackdrop(frame)
    if frame.GetRegions then
        for _, region in ipairs({frame:GetRegions()}) do RestoreRegion(region) end
    end
    if release then
        frame.QFXMinimapToolsBackdropOriginal = nil
        return
    end
    if frame.GetChildren then
        for _, child in ipairs({frame:GetChildren()}) do
            QFXRestoreBackdrop(child)
            if child.GetRegions then
                for _, region in ipairs({child:GetRegions()}) do RestoreRegion(region) end
            end
        end
    end
end


local QFX_UTILITY_ROW_HEIGHT = 22
local QFX_UTILITY_ICON_MIN = 12
local QFX_UTILITY_ICON_MAX = 40
local QFX_INDICATOR_ORDER = { "calendar", "mail", "crafting", "tracking" }
-- Each BLP stores four 128px cells, with an 8px transparent gutter per cell.
-- Crop the gutter so weight changes never alter the icon's visible scale.
local QFX_INDICATOR_WEIGHT_COUNT = 4
local QFX_INDICATOR_WEIGHT_INSET = 8 / 128
local QFX_INDICATOR_ANCHORS = {
    TOPLEFT = { -1, 1 },
    TOP = { 0, 1 },
    TOPRIGHT = { 1, 1 },
    LEFT = { -1, 0 },
    RIGHT = { 1, 0 },
    BOTTOMLEFT = { -1, -1 },
    BOTTOM = { 0, -1 },
    BOTTOMRIGHT = { 1, -1 },
}

-- Matching white outline art; the calendar adds a live date.
local QFX_INDICATOR_SPEC = {
    calendar = { fallback = "Interface\\AddOns\\QFXMinimapTools\\Media\\Calendar_Weights.blp" },
    mail = { fallback = "Interface\\AddOns\\QFXMinimapTools\\Media\\Mail_Weights.blp" },
    crafting = { fallback = "Interface\\AddOns\\QFXMinimapTools\\Media\\Hammer_Weights.blp" },
    tracking = { fallback = "Interface\\AddOns\\QFXMinimapTools\\Media\\Magnifier_Weights.blp" },
}

function QMT:GetCustomIndicatorColor()
    local c = self.db and self.db.minimap and self.db.minimap.indicatorColor or {}
    return Clamp(tonumber(c[1]) or 1, 0, 1), Clamp(tonumber(c[2]) or 1, 0, 1), Clamp(tonumber(c[3]) or 1, 0, 1)
end

local classIndicatorColorR, classIndicatorColorG, classIndicatorColorB
function QMT:ClearIndicatorClassColorCache()
    classIndicatorColorR, classIndicatorColorG, classIndicatorColorB = nil, nil, nil
end

local function GetCachedClassColor()
    if classIndicatorColorR then return classIndicatorColorR, classIndicatorColorG, classIndicatorColorB end
    local classFile = UnitClass and select(2, UnitClass("player"))
    local color = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if not color then return 1, 1, 1 end
    classIndicatorColorR, classIndicatorColorG, classIndicatorColorB = color.r, color.g, color.b
    return classIndicatorColorR, classIndicatorColorG, classIndicatorColorB
end

function QMT:GetIndicatorColor()
    local db = self.db and self.db.minimap or {}
    if db.indicatorColorMode == "CLASS" then
        return GetCachedClassColor()
    end
    return self:GetCustomIndicatorColor()
end

function QMT:ApplyIndicatorColor(btn, pressed)
    if not btn then return end
    if pressed ~= nil then btn.IconPressed = pressed end
    local r, g, b = self:GetIndicatorColor()
    local factor = btn.IconPressed and 0.75 or 1
    local glow = btn.IconHovered and not btn.IconPressed and 0.18 or 0
    local vr, vg, vb = r * factor + (1 - r) * glow, g * factor + (1 - g) * glow, b * factor + (1 - b) * glow
    if btn.Icon then btn.Icon:SetVertexColor(vr, vg, vb, 1) end
    if btn.CalendarDate then btn.CalendarDate:SetTextColor(vr, vg, vb, 1) end
    if btn.HighlightIcon then
        btn.HighlightIcon:SetVertexColor(r, g, b, 1)
        btn.HighlightIcon:SetAlpha(btn.IconHovered and 0.4 or 0.22)
    end
    btn.IconR, btn.IconG, btn.IconB = r, g, b
end

function QMT:ApplyIndicatorSize(btn)
    if not btn then return end
    local size = (btn.IconSize or self:GetUtilityIconSize()) * (btn.IconHovered and not btn.topBarScale and 1.12 or 1)
    if btn.Icon then btn.Icon:SetSize(size, size) end
    if btn.HighlightIcon then btn.HighlightIcon:SetSize(size, size) end
    self:ApplyIndicatorWeight(btn)
    if btn.CalendarDay then self:UpdateCalendarDate(btn, btn.CalendarDay) end
end

function QMT:ApplyIndicatorWeight(btn)
    if not btn or not btn.UsesWeightStrip then return end
    local weight = self:GetIndicatorWeight()
    if btn.AppliedWeight == weight then return end
    local inset = QFX_INDICATOR_WEIGHT_INSET
    local left = (weight + inset) / QFX_INDICATOR_WEIGHT_COUNT
    local right = (weight + 1 - inset) / QFX_INDICATOR_WEIGHT_COUNT
    if btn.Icon then btn.Icon:SetTexCoord(left, right, inset, 1 - inset) end
    if btn.HighlightIcon then btn.HighlightIcon:SetTexCoord(left, right, inset, 1 - inset) end
    btn.AppliedWeight = weight
end

function QMT:SetIndicatorHovered(btn, hovered)
    if not btn then return end
    btn.IconHovered = hovered and true or false
    self:ApplyIndicatorSize(btn)
    self:ApplyIndicatorColor(btn, false)
end

function QMT:SetIndicatorColor(r, g, b)
    if not self.db or not self.db.minimap then return end
    self.db.minimap.indicatorColor = {Clamp(tonumber(r) or 1, 0, 1), Clamp(tonumber(g) or 1, 0, 1), Clamp(tonumber(b) or 1, 0, 1)}
    for _, btn in pairs(self.indicatorButtons or {}) do self:ApplyIndicatorColor(btn) end
end

local function DeferTrackingLayout(self)
    -- Moving any preceding icon also moves the attached Blizzard dropdown.
    if self.trackingSlotOriginal and InCombatLockdown and InCombatLockdown() then
        self.pendingMinimapSettings = true
        return true
    end
end

function QMT:RefreshIndicatorAppearance(force)
    if DeferTrackingLayout(self) then
        self.pendingIndicatorAppearance = true
        return
    end
    self.pendingIndicatorAppearance = nil
    local size = self:GetUtilityIconSize()
    local buttonSize = self:GetIndicatorButtonSize()
    for _, btn in pairs(self.indicatorButtons or {}) do
        btn.IconSize = size
        btn:SetSize(buttonSize, buttonSize)
        self:ApplyIndicatorSize(btn)
        self:ApplyIndicatorColor(btn)
    end
    self:LayoutIndicatorColumn(force)
end

function QMT:SetIndicatorColorMode(mode)
    if not self.db or not self.db.minimap then return end
    self.db.minimap.indicatorColorMode = mode == "CLASS" and "CLASS" or "CUSTOM"
    self:RefreshIndicatorAppearance()
end

function QMT:SetIndicatorSize(size)
    if not self.db or not self.db.minimap then return end
    self.db.minimap.indicatorSize = Clamp(math.floor((tonumber(size) or 16) + 0.5), QFX_UTILITY_ICON_MIN, QFX_UTILITY_ICON_MAX)
    self:RefreshIndicatorAppearance()
    if self.RequestSmartTopRightSnap then self:RequestSmartTopRightSnap() end
end

function QMT:GetUtilityIconSize()
    local size = tonumber(self.db and self.db.minimap and self.db.minimap.indicatorSize) or 16
    return Clamp(math.floor(size + 0.5), QFX_UTILITY_ICON_MIN, QFX_UTILITY_ICON_MAX)
end

function QMT:GetIndicatorButtonSize()
    -- Match the visible icon size so a spacing of 0 really means touching
    -- icons. The hover silhouette is drawn outside the frame and does not
    -- move the column, so it must not reserve invisible padding here.
    return math.max(1, self:GetUtilityIconSize())
end

function QMT:GetIndicatorSpacing()
    local spacing = tonumber(self.db and self.db.minimap and self.db.minimap.indicatorSpacing) or 4
    return Clamp(math.floor(spacing + 0.5), 0, 24)
end

function QMT:SetIndicatorSpacing(spacing)
    if not self.db or not self.db.minimap then return end
    self.db.minimap.indicatorSpacing = Clamp(math.floor((tonumber(spacing) or 4) + 0.5), 0, 24)
    self:LayoutIndicatorColumn()
    if self.RequestSmartTopRightSnap then self:RequestSmartTopRightSnap() end
end

function QMT:GetIndicatorWeight()
    local weight = tonumber(self.db and self.db.minimap and self.db.minimap.indicatorWeight) or 2
    return Clamp(math.floor(weight + 0.5), 0, 3)
end

function QMT:GetIndicatorWeightLabel()
    local labels = { L.INDICATOR_WEIGHT_THIN, L.INDICATOR_WEIGHT_REGULAR,
        L.INDICATOR_WEIGHT_MEDIUM, L.INDICATOR_WEIGHT_BOLD }
    return labels[self:GetIndicatorWeight() + 1]
end

function QMT:SetIndicatorWeight(weight)
    if not self.db or not self.db.minimap then return end
    self.db.minimap.indicatorWeight = Clamp(math.floor((tonumber(weight) or 2) + 0.5), 0, 3)
    self:RefreshIndicatorAppearance()
end

function QMT:GetIndicatorAnchor()
    local anchor = self.db and self.db.minimap and self.db.minimap.indicatorAnchor or "Q"
    if anchor ~= "Q" and not QFX_INDICATOR_ANCHORS[anchor] then return "Q" end
    return anchor
end

function QMT:GetIndicatorLayer()
    local layer = self.db and self.db.minimap and self.db.minimap.indicatorLayer or "OUTSIDE"
    if layer ~= "ON" and layer ~= "OUTSIDE" and layer ~= "INSIDE" then return "OUTSIDE" end
    return layer
end

function QMT:GetIndicatorAnchorLabel()
    local key = self:GetIndicatorAnchor()
    local labels = {
        Q = L.INDICATOR_ANCHOR_Q,
        TOPLEFT = L.INDICATOR_ANCHOR_TOPLEFT,
        TOP = L.INDICATOR_ANCHOR_TOP,
        TOPRIGHT = L.INDICATOR_ANCHOR_TOPRIGHT,
        LEFT = L.INDICATOR_ANCHOR_LEFT,
        RIGHT = L.INDICATOR_ANCHOR_RIGHT,
        BOTTOMLEFT = L.INDICATOR_ANCHOR_BOTTOMLEFT,
        BOTTOM = L.INDICATOR_ANCHOR_BOTTOM,
        BOTTOMRIGHT = L.INDICATOR_ANCHOR_BOTTOMRIGHT,
    }
    return labels[key] or key
end

function QMT:GetIndicatorLayerLabel()
    local key = self:GetIndicatorLayer()
    if key == "ON" then return L.INDICATOR_LAYER_ON end
    if key == "INSIDE" then return L.INDICATOR_LAYER_INSIDE end
    return L.INDICATOR_LAYER_OUTSIDE
end

function QMT:GetIndicatorSnapInset()
    local db = self.db and self.db.minimap
    if not db or db.topBar then return 0 end
    local anchor = self:GetIndicatorAnchor()
    if anchor == "Q" then return 0 end
    local normal = QFX_INDICATOR_ANCHORS[anchor]
    if not normal then return 0 end
    local layer = self:GetIndicatorLayer()
    if layer ~= "OUTSIDE" and layer ~= "ON" then return 0 end
    -- Only top/right anchors can push icons past the top-right screen edge.
    if normal[1] <= 0 and normal[2] <= 0 then return 0 end
    local iconSize = self:GetUtilityIconSize()
    local border = (db.square and db.borderEnabled ~= false) and (tonumber(db.borderSize) or 1) or 0
    local extra = (layer == "OUTSIDE" and iconSize or iconSize * 0.5) + border
    local direction = db.indicatorDirection
    local count = 0
    if self.indicatorButtons then
        for _, key in ipairs(QFX_INDICATOR_ORDER) do
            local btn = self.indicatorButtons[key]
            if btn and btn:IsShown() then count = count + 1 end
        end
    end
    local extraSteps = 0
    if count > 1 then
        if normal[1] > 0 and direction == "RIGHT" then extraSteps = count - 1 end
        if normal[2] > 0 and direction == "UP" then extraSteps = math.max(extraSteps, count - 1) end
    end
    return extra + extraSteps * (iconSize + self:GetIndicatorSpacing()) + 6
end

function QMT:GetIndicatorArt(key)
    local spec = QFX_INDICATOR_SPEC[key]
    if not spec then return nil, nil end
    return spec.atlas, spec.fallback
end

function QMT:CreateIndicatorButton(key)
    self.indicatorButtons = self.indicatorButtons or {}
    if self.indicatorButtons[key] then return self.indicatorButtons[key] end

    -- Use UIParent as the real parent. Some client builds clip children that are
    -- anchored outside the Minimap texture area, which made the 1.0.44 bottom
    -- glass panels look like they were not implemented. The buttons are still
    -- positioned relative to Minimap through the utility row.
    local parent = UIParent or Minimap
    -- These buttons only ever show a texture and a font string. The old
    -- BackdropTemplate plus a fully transparent WHITE8X8 backdrop cost an extra
    -- backdrop object on every indicator for no visible pixels.
    local btn = CreateFrame("Button", "QFXMinimapToolsIndicator_" .. key, parent)
    btn.IndicatorKey = key
    local buttonSize = self:GetIndicatorButtonSize()
    btn:SetSize(buttonSize, buttonSize)
    btn:SetFrameStrata("HIGH")
    btn:SetFrameLevel(360)
    btn:SetHitRectInsets(-3, -3, -3, -3)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    -- No glass highlight texture is created for text widgets. Keeping the
    -- bottom row as plain text lowers texture count and avoids overlaying
    -- other addons with decorative frames.

    local iconSize = self:GetUtilityIconSize()
    btn.Icon = btn:CreateTexture(nil, "ARTWORK")
    btn.Icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
    btn.Icon:SetSize(iconSize, iconSize)

    if key == "calendar" then
        btn.CalendarDate = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        btn.CalendarDate:SetJustifyH("CENTER")
        btn.CalendarDate:SetJustifyV("MIDDLE")
        btn.CalendarDate:SetWordWrap(false)
        btn.CalendarDate:SetTextColor(1, 1, 1, 1)
        btn.CalendarDate:SetShadowOffset(0, 0)
    end

    -- Reuse the icon's alpha silhouette so hover never fills its transparent body.
    btn.HighlightIcon = btn:CreateTexture(nil, "HIGHLIGHT")
    btn.HighlightIcon:SetPoint("CENTER", btn, "CENTER", 0, 0)
    btn.HighlightIcon:SetSize(iconSize, iconSize)
    btn.HighlightIcon:SetBlendMode("ADD")
    btn.HighlightIcon:SetAlpha(0.22)
    btn:SetHighlightTexture(btn.HighlightIcon)

    btn:HookScript("OnMouseDown", function(self)
        QMT:ApplyIndicatorColor(self, true)
    end)
    btn:HookScript("OnMouseUp", function(self)
        QMT:ApplyIndicatorColor(self, false)
    end)
    btn:SetScript("OnLeave", function(self)
        QMT:SetIndicatorHovered(self, false)
        GameTooltip:Hide()
    end)
    btn:SetScript("OnHide", function(self)
        QMT:SetIndicatorHovered(self, false)
    end)
    -- Tooltip/click handlers only read live state, so create them once instead
    -- of allocating three closures every time the day/mail/crafting state flips.
    if key == "calendar" then
        btn:SetScript("OnEnter", function(owner)
            QMT:SetIndicatorHovered(owner, true)
            GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
            GameTooltip:AddLine(L.CALENDAR_TITLE)
            GameTooltip:AddLine(L.CALENDAR_OPEN, 1, 1, 1)
            if QMT:HasCalendarNotification() then
                GameTooltip:AddLine(L.CALENDAR_PENDING or "Pending invites", 1, 0.82, 0.1, true)
            end
            GameTooltip:Show()
        end)
        btn:SetScript("OnClick", function(_, button)
            if button == "LeftButton" and ToggleCalendar then ToggleCalendar() end
        end)
    elseif key == "mail" then
        btn:SetScript("OnEnter", function(owner)
            QMT:SetIndicatorHovered(owner, true)
            GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
            GameTooltip:AddLine(L.MAIL_PENDING)
            GameTooltip:Show()
        end)
        btn:SetScript("OnClick", function(_, button)
            QFXClickNativeFrame(QMT:GetNativeMailFrame(), button)
        end)
    elseif key == "crafting" then
        btn:SetScript("OnEnter", function(owner)
            QMT:SetIndicatorHovered(owner, true)
            GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
            GameTooltip:AddLine(L.CRAFTING_ORDERS_TITLE)
            local info = C_CraftingOrders and C_CraftingOrders.GetPersonalOrdersInfo
                and SafeCall(C_CraftingOrders.GetPersonalOrdersInfo)
            if type(info) == "table" then
                for _, order in pairs(info) do
                    local name = order.professionName or order.name
                    local count = order.numPersonalOrders or order.numOrders
                    if name and count then
                        GameTooltip:AddDoubleLine(tostring(name), tostring(count), 1, 1, 1, 1, 1, 1)
                    end
                end
            end
            GameTooltip:Show()
        end)
        btn:SetScript("OnClick", function(_, button)
            QFXClickNativeFrame(QMT:GetNativeCraftingOrderFrame(), button)
        end)
    end
    btn:Hide()
    self.indicatorButtons[key] = btn
    return btn
end

function QMT:UpdateCalendarDate(btn, day)
    if not btn or not btn.CalendarDate then return end
    btn.CalendarDay = day
    local size = (btn.IconSize or self:GetUtilityIconSize()) * (btn.IconHovered and not btn.topBarScale and 1.12 or 1)
    local d = self.db and self.db.display or {}
    local text = btn.CalendarDate

    -- Hovering an icon calls this on every enter/leave. Re-applying the font,
    -- anchors and text each time churns the client's font layout for no change.
    local fontSource = d.font
    local font = btn.__qfxCalendarFont
    if not btn.__qfxCalendarFontResolved or btn.__qfxCalendarFontSource ~= fontSource then
        btn.__qfxCalendarFontResolved = true
        btn.__qfxCalendarFontSource = fontSource
        font = self.ResolveFontPath(fontSource)
        btn.__qfxCalendarFont = font
        btn.__qfxCalendarFontSize = nil
    end
    local fontSize = math.floor(size * 0.48 + 0.5)
    if btn.__qfxCalendarFontSize ~= fontSize then
        btn.__qfxCalendarFontSize = fontSize
        self.ApplyFontStringFont(text, font, fontSize, "")
    end
    if btn.__qfxCalendarGeometrySize ~= size then
        btn.__qfxCalendarGeometrySize = size
        text:ClearAllPoints()
        -- The blank body spans y=10..20 in the original 24x24 vector.
        text:SetPoint("CENTER", btn.Icon, "CENTER", 0, -size * 3 / 24)
        text:SetSize(size * 14 / 24, size * 10 / 24)
    end
    if btn.__qfxCalendarDay ~= day then
        btn.__qfxCalendarDay = day
        text:SetText(tostring(day))
    end
    text:Show()
end

function QMT:ShowIndicatorIcon(btn, atlas, fallback)
    if not btn then return end
    local spec = QFX_INDICATOR_SPEC[btn.IndicatorKey]
    btn.UsesWeightStrip = not atlas and spec and fallback == spec.fallback or false
    btn.AppliedWeight = nil
    local size = self:GetUtilityIconSize()
    if btn.Icon then
        btn.Icon:ClearAllPoints()
        btn.Icon:SetPoint("CENTER", btn, "CENTER", 0, 0)
        btn.Icon:SetSize(size, size)
        QFXSetTextureOrAtlas(btn.Icon, atlas, fallback)
        if not atlas and not btn.UsesWeightStrip then btn.Icon:SetTexCoord(0, 1, 0, 1) end
        btn.Icon:SetSize(size, size)
        btn.Icon:Show()
    end
    if btn.HighlightIcon then
        btn.HighlightIcon:ClearAllPoints()
        btn.HighlightIcon:SetPoint("CENTER", btn, "CENTER", 0, 0)
        QFXSetTextureOrAtlas(btn.HighlightIcon, atlas, fallback)
        if not atlas and not btn.UsesWeightStrip then btn.HighlightIcon:SetTexCoord(0, 1, 0, 1) end
        btn.HighlightIcon:SetSize(size, size)
    end
    self:ApplyIndicatorColor(btn)
    btn.IconSize = size
    self:ApplyIndicatorSize(btn)
    local buttonSize = self:GetIndicatorButtonSize()
    btn:SetSize(buttonSize, buttonSize)
end

local QFX_INDICATOR_MASK = {1, 2, 4, 8}

local function TrackingUnavailable(frame)
    return frame and frame.IsForbidden and frame:IsForbidden()
end

local function TrackingGeometry(button)
    local width, height = button:GetWidth(), button:GetHeight()
    local effective = button:GetEffectiveScale()
    if issecretvalue and (issecretvalue(width) or issecretvalue(height) or issecretvalue(effective)) then return end
    if width and width > 0 and height and height > 0 and effective and effective > 0 then
        return width, height, effective
    end
end

-- Retail's dropdown is rectangular. Fit both dimensions inside the slot
-- even when the bar shrinks or the map and cluster have different scales.
local function FitTrackingButton(state, slot, level)
    local tracking, button = state.frame, state.button
    if TrackingUnavailable(tracking) or TrackingUnavailable(button) or tracking.Button ~= button then return end
    local width, height, effective = TrackingGeometry(button)
    if not width then return end
    local scale, target = tracking:GetScale(), slot:GetEffectiveScale()
    if issecretvalue and (issecretvalue(scale) or issecretvalue(target)) then return end
    if not scale or not target or target <= 0 then return end
    local ratio = math.min(slot:GetWidth() / width, slot:GetHeight() / height)
    tracking:SetScale(scale * ratio * target / effective)
    tracking:SetFrameLevel(level + 1)
end

function QMT:LayoutIndicatorColumn(force)
    if not Minimap or not self.indicatorButtons or DeferTrackingLayout(self) then return end
    local minimapDB = self.db and self.db.minimap or {}
    local direction = minimapDB.indicatorDirection
    if direction ~= "UP" and direction ~= "DOWN" and direction ~= "LEFT" and direction ~= "RIGHT" then
        direction = "DOWN"
    end
    local spacing = self:GetIndicatorSpacing()
    local bagLevel = self.bagButton and self.bagButton:GetFrameLevel() or 0
    local level = math.max((Minimap:GetFrameLevel() or 0) + 43, bagLevel + 1)
    local anchor = self:GetIndicatorAnchor()
    local layer = self:GetIndicatorLayer()
    local iconSize = self:GetUtilityIconSize()
    local q = self.bagButton and self.bagButton:IsShown() and self.bagButton or nil
    local pinTail = q and anchor == "Q" and self.bagPinTails and self.bagPinTails[direction] or nil
    local mapW = Minimap.GetWidth and Minimap:GetWidth() or 0
    local mapH = Minimap.GetHeight and Minimap:GetHeight() or 0
    local bar = self.topBar and self.topBar:IsShown() and self.topBar
    local border = 0
    if minimapDB.square and minimapDB.borderEnabled ~= false then
        border = tonumber(minimapDB.borderSize) or 1
    end
    local shownMask, sizeSum, count = 0, 0, 0
    for index, key in ipairs(QFX_INDICATOR_ORDER) do
        local btn = self.indicatorButtons[key]
        if btn and btn:IsShown() then
            count = count + 1
            shownMask = shownMask + QFX_INDICATOR_MASK[index]
            sizeSum = sizeSum + (btn.GetWidth and btn:GetWidth() or 0)
                + (btn.GetHeight and btn:GetHeight() or 0)
        end
    end

    -- Most refreshes (zone changes, mail, roster, bag visibility) do not change
    -- any layout input. Skip the anchoring work and, more importantly, the old
    -- per-icon region scan that allocated strings on every layout pass.
    local state = self.indicatorLayoutState
    if not force and state and state.bar == bar and state.direction == direction and state.spacing == spacing
        and state.level == level and state.anchor == anchor and state.layer == layer
        and state.iconSize == iconSize and state.q == q and state.pinTail == pinTail
        and state.mapW == mapW and state.mapH == mapH and state.border == border
        and state.shownMask == shownMask and state.sizeSum == sizeSum then
        return
    end
    local newState = {
        bar = bar, direction = direction, spacing = spacing, level = level, anchor = anchor,
        layer = layer, iconSize = iconSize, q = q, pinTail = pinTail,
        mapW = mapW, mapH = mapH, border = border,
        shownMask = shownMask, sizeSum = sizeSum,
    }

    local function Place(btn, relativeTo, relativePoint, x, y, point)
        btn:SetParent(bar or Minimap)
        btn:SetFrameStrata("HIGH")
        btn:SetFrameLevel(level)
        local inset = bar and 0 or -3
        btn:SetHitRectInsets(inset, inset, inset, inset)
        btn:ClearAllPoints()
        btn:SetPoint(point or "CENTER", relativeTo, relativePoint, x, y)
        if btn.IndicatorKey == "tracking" and self.trackingSlotOriginal then
            FitTrackingButton(self.trackingSlotOriginal, btn, level)
        end
    end

    if bar then
        local available = self:GetTopBarSideWidth()
        local scale = math.min(1, available / math.max(1, count * iconSize), (TOP_BAR_HEIGHT - 4) / iconSize)
        local gap = math.min(spacing, math.max(0, available - count * iconSize * scale) / math.max(1, count - 1))
        local x = TOP_BAR_PAD / scale
        for _, key in ipairs(QFX_INDICATOR_ORDER) do
            local btn = self.indicatorButtons[key]
            if btn and btn:IsShown() then
                btn:SetScale(scale)
                btn.topBarScale = scale
                Place(btn, bar, "LEFT", x, 0, "LEFT")
                x = x + iconSize + gap / scale
            end
        end
        bar.iconWidth = count * iconSize * scale + math.max(0, count - 1) * gap
        self:UpdateTopBarTitleWidth()
        self.indicatorLayoutState = newState
        return
    end

    -- Release hidden notifications too, so later events can show them in the
    -- regular layout without inheriting the header's parent or scale.
    for _, btn in pairs(self.indicatorButtons) do
        if btn.topBarScale then
            btn:SetParent(Minimap)
            btn:SetScale(1)
            btn:ClearAllPoints()
            btn.topBarScale = nil
        end
    end

    if anchor == "Q" then
        -- Existing behavior: grow away from the Q button in the chosen direction.
        local previous = q or Minimap
        local relativePoint = q and "CENTER" or "LEFT"
        local baseX = q and 0 or -1
        local previousWidth = q and q:GetWidth() or 0
        local previousHeight = q and q:GetHeight() or 0
        for _, key in ipairs(QFX_INDICATOR_ORDER) do
            local btn = self.indicatorButtons[key]
            if btn and btn:IsShown() then
                if pinTail then
                    local upward = direction == "UP"
                    Place(btn, pinTail, upward and "TOP" or "BOTTOM", 0,
                        (upward and 1 or -1) * math.max(3, spacing), upward and "BOTTOM" or "TOP")
                    pinTail = nil
                else
                    local x, y = baseX, 0
                    local gap = previous == q and iconSize or spacing
                    if direction == "UP" or direction == "DOWN" then
                        if previousHeight > 0 then
                            local offset = (previousHeight + btn:GetHeight()) * 0.5 + gap
                            y = (direction == "UP" and 1 or -1) * offset
                        end
                    elseif previousWidth > 0 then
                        local offset = (previousWidth + btn:GetWidth()) * 0.5 + gap
                        x = (direction == "RIGHT" and 1 or -1) * offset
                    end
                    Place(btn, previous, relativePoint, x, y)
                end
                previous = btn
                previousWidth = btn:GetWidth()
                previousHeight = btn:GetHeight()
                relativePoint = "CENTER"
                baseX = 0
            end
        end
        self.indicatorLayoutState = newState
        return
    end

    -- Free placement on one of the eight minimap anchors. The layer controls
    -- whether the first icon is centered on, outside, or inside the square border.
    local normal = QFX_INDICATOR_ANCHORS[anchor]
    if mapW <= 0 then mapW = 198 end
    if mapH <= 0 then mapH = 198 end
    local pad
    if layer == "OUTSIDE" then
        pad = iconSize * 0.5 + border
    elseif layer == "INSIDE" then
        pad = -(iconSize * 0.5 + border)
    else
        pad = border
    end
    local anchorX = normal[1] * (mapW * 0.5 + (normal[1] ~= 0 and pad or 0))
    local anchorY = normal[2] * (mapH * 0.5 + (normal[2] ~= 0 and pad or 0))
    local index = 0
    for _, key in ipairs(QFX_INDICATOR_ORDER) do
        local btn = self.indicatorButtons[key]
        if btn and btn:IsShown() then
            local step = (iconSize + spacing) * index
            local x, y = anchorX, anchorY
            if direction == "UP" then
                y = anchorY + step
            elseif direction == "DOWN" then
                y = anchorY - step
            elseif direction == "LEFT" then
                x = anchorX - step
            else
                x = anchorX + step
            end
            index = index + 1
            Place(btn, Minimap, "CENTER", x, y)
        end
    end
    self.indicatorLayoutState = newState
end

function QMT:ShouldUseUtilityRow()
    -- Bottom utility widgets are anchored to the real Minimap and should exist
    -- whenever the minimap enhancement is enabled. Do not require square mode:
    -- users can keep the same bottom FPS / phase glass panels if they temporarily
    -- switch the map shape. Flight center is intentionally a clean-map mode, so
    -- the whole utility row is suspended until landing.
    return self.db
        and self.db.minimap
        and self.db.minimap.enabled
        and Minimap
        and not (self.IsOutdoorFlightCenterActive and self:IsOutdoorFlightCenterActive())
end

function QMT:GetUtilityRow()
    if self.utilityRow then return self.utilityRow end
    -- Parent the row to UIParent instead of Minimap so the widgets below the
    -- square map are never clipped by the Minimap frame.
    local row = CreateFrame("Frame", "QFXMinimapToolsUtilityRow", UIParent or Minimap)
    row:SetFrameStrata("LOW")
    row:SetFrameLevel(1)
    row:SetSize(1, QFX_UTILITY_ROW_HEIGHT)
    row:Hide()
    self.utilityRow = row
    return row
end

function QMT:GetNativeCraftingOrderFrames()
    local cluster = MinimapCluster
    local indicator = cluster and cluster.IndicatorFrame
    local s1 = indicator and indicator.CraftingOrderFrame
    local s2 = indicator and indicator.CraftingOrdersFrame
    local s3 = cluster and cluster.CraftingOrderFrame
    local s4, s5 = _G.CraftingOrderFrame, _G.ProfessionsCustomerOrders_MinimapButton
    local cache = self.nativeCraftingFrameCache
    if cache and cache[2] == s1 and cache[3] == s2 and cache[4] == s3
        and cache[5] == s4 and cache[6] == s5 then
        return cache[1]
    end
    local frames, seen = {}, {}
    QFXAddUniqueFrame(frames, seen, s1)
    QFXAddUniqueFrame(frames, seen, s2)
    QFXAddUniqueFrame(frames, seen, s3)
    QFXAddUniqueFrame(frames, seen, s4)
    QFXAddUniqueFrame(frames, seen, s5)
    cache = {frames, s1, s2, s3, s4, s5}
    self.nativeCraftingFrameCache = cache
    return frames
end

function QMT:GetNativeCraftingOrderFrame()
    local frames = self:GetNativeCraftingOrderFrames()
    return frames[1]
end

function QMT:ShouldSuppressNativeCraftingOrderFrame()
    if self.IsOutdoorFlightCenterActive and self:IsOutdoorFlightCenterActive() then return true end
    return self:ShouldUseUtilityRow()
end

function QMT:CaptureNativeCraftingOrderFrame(frame)
    if not frame then return end
    self.craftingOrderFrameOriginal = self.craftingOrderFrameOriginal or {}
    if self.craftingOrderFrameOriginal[frame] then return end
    self.craftingOrderFrameOriginal[frame] = {
        alpha = frame.GetAlpha and frame:GetAlpha() or 1,
        mouseEnabled = QFXIsMouseEnabled(frame),
    }
end

function QMT:SuppressNativeCraftingOrderFrame()
    for _, frame in ipairs(self:GetNativeCraftingOrderFrames()) do
        self:CaptureNativeCraftingOrderFrame(frame)
        if frame.SetAlpha then SafeCall(frame.SetAlpha, frame, 0) end
        if frame.EnableMouse then SafeCall(frame.EnableMouse, frame, false) end
        if frame.HookScript and not frame.QFXMinimapToolsCraftingHooked then
            frame:HookScript("OnShow", function(f)
                if QMT:ShouldSuppressNativeCraftingOrderFrame() then
                    if f.SetAlpha then SafeCall(f.SetAlpha, f, 0) end
                    if f.EnableMouse then SafeCall(f.EnableMouse, f, false) end
                end
                SafeCall(QMT.UpdateTimeStatusIcons, QMT)
            end)
            frame:HookScript("OnHide", function()
                SafeCall(QMT.UpdateTimeStatusIcons, QMT)
            end)
            frame.QFXMinimapToolsCraftingHooked = true
        end
    end
end

function QMT:RestoreNativeCraftingOrderFrame()
    for frame, original in pairs(self.craftingOrderFrameOriginal or {}) do
        if frame and original then
            if frame.SetAlpha then SafeCall(frame.SetAlpha, frame, original.alpha or 1) end
            if frame.EnableMouse and original.mouseEnabled ~= nil then SafeCall(frame.EnableMouse, frame, original.mouseEnabled) end
        end
    end
end

function QMT:HasCraftingOrderIndicator(frames)
    for _, frame in ipairs(frames or self:GetNativeCraftingOrderFrames()) do
        if frame.IsShown and frame:IsShown() then return true end
    end
    return false
end


function QMT:GetUtilitySystemText()
    local fps = math.floor((GetFramerate and GetFramerate() or 0) + 0.5)
    local down, up, home, world = 0, 0, 0, 0
    if GetNetStats then down, up, home, world = GetNetStats() end
    local latency = tonumber(world) or tonumber(home) or 0
    if latency <= 0 then latency = tonumber(home) or 0 end
    return tostring(fps) .. " | " .. tostring(math.floor(latency + 0.5))
end

function QMT:GetUtilityPhaseText()
    local phaseID = self.DetectPhaseID and self:DetectPhaseID()
    return phaseID and tostring(phaseID) or "--"
end

function QMT:GetUtilityCoordinatesText()
    if not self.GetCoordinatesText then return "" end
    local text = self:GetCoordinatesText()
    return text or ""
end

function QMT:ApplyUtilityTextFont(frame)
    if not frame or not frame.Text then return end
    local d = self.db and self.db.display or {}
    local source = d.font
    local font = source
    if self.ResolveFontPath then font = self.ResolveFontPath(source) end
    local size = tonumber(d.fontSize) or 12
    local outline = d.outline or "OUTLINE"
    if self.ApplyFontStringFont then
        self.ApplyFontStringFont(frame.Text, font, size, outline)
    elseif frame.Text.SetFont and font then
        frame.Text:SetFont(font, size, outline)
    end
    if d.shadow then
        frame.Text:SetShadowColor(0, 0, 0, 1)
        frame.Text:SetShadowOffset(1, -1)
    else
        frame.Text:SetShadowOffset(0, 0)
    end
    frame.__qfxFontSource = source
    frame.__qfxFont = font
    frame.__qfxFontSize = size
    frame.__qfxOutline = outline
    frame.__qfxShadow = d.shadow and true or false
end

function QMT:CreateUtilityTextFrame(key)
    self.utilityTextFrames = self.utilityTextFrames or {}
    if self.utilityTextFrames[key] then return self.utilityTextFrames[key] end

    local parent = self:GetUtilityRow()
    local frame = CreateFrame("Frame", "QFXMinimapToolsUtilityText_" .. key, parent or UIParent or Minimap)
    frame:SetFrameStrata("LOW")
    frame:SetFrameLevel(2)
    frame:SetSize(10, QFX_UTILITY_ROW_HEIGHT)
    frame:EnableMouse(true)
    frame:SetHitRectInsets(-2, -2, -2, -2)
    frame.Text = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    frame.Text:SetPoint("CENTER", frame, "CENTER", 0, 0)
    frame.Text:SetJustifyH("CENTER")
    frame.Text:SetWordWrap(false)
    frame.Text:SetTextColor(1, 1, 1, 1)
    if key == "system" then
        -- FPS/MS has its own 5s ticker; on hover only refresh once before the tooltip.
        frame:SetScript("OnEnter", function(owner)
            SafeCall(QMT.UpdateUtilitySystemText, QMT, true)
            QMT:ShowSystemTooltip(owner)
        end)
        frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
    elseif key == "coordinates" then
        frame:SetScript("OnEnter", function(owner)
            SafeCall(QMT.StartUtilityCoordinatesHoverTicker, QMT)
            GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
            GameTooltip:AddLine(L.COPY_COORDS)
            GameTooltip:AddLine(frame.__qfxText or "", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        frame:SetScript("OnLeave", function()
            SafeCall(QMT.StopUtilityCoordinatesHoverTicker, QMT)
            GameTooltip:Hide()
        end)
        frame:SetScript("OnMouseDown", function(_, button)
            if button == "LeftButton" and QMT.ShowCopyCoordinatesPopup then QMT:ShowCopyCoordinatesPopup() end
        end)
    elseif key == "phase" then
        frame:SetScript("OnEnter", function(owner)
            GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
            GameTooltip:AddLine(L.SHARD_TITLE)
            if QMT.GetPhaseIDText then GameTooltip:AddLine(QMT:GetPhaseIDText(), 1, 1, 1, true) end
            GameTooltip:AddLine(L.SHARD_TIP, 0.75, 0.75, 0.75, true)
            GameTooltip:Show()
        end)
        frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    frame:Hide()
    self:ApplyUtilityTextFont(frame)
    self.utilityTextFrames[key] = frame
    return frame
end

function QMT:SetUtilityText(frame, text, minWidth, r, g, b)
    if not frame or not frame.Text then return false end
    text = text or ""
    local changed = false
    local d = self.db and self.db.display or {}
    local size = tonumber(d.fontSize) or 12
    local outline = d.outline or "OUTLINE"
    local shadow = d.shadow and true or false
    -- Compare the raw option values instead of building a key string on every
    -- 5s / 0.5s refresh.
    if frame.__qfxFontSource ~= d.font or frame.__qfxFontSize ~= size
        or frame.__qfxOutline ~= outline or frame.__qfxShadow ~= shadow then
        self:ApplyUtilityTextFont(frame)
        frame.__qfxLastWidth = nil
        changed = true
    end
    if frame.__qfxText ~= text then
        frame.Text:SetText(text)
        frame.__qfxText = text
        frame.__qfxLastWidth = nil
        changed = true
    end
    local cr, cg, cb = r or 1, g or 1, b or 1
    if frame.__qfxColorR ~= cr or frame.__qfxColorG ~= cg or frame.__qfxColorB ~= cb then
        frame.__qfxColorR, frame.__qfxColorG, frame.__qfxColorB = cr, cg, cb
        frame.Text:SetTextColor(cr, cg, cb, 1)
    end
    local textW = frame.__qfxLastWidth
    if not textW then
        textW = frame.Text:GetStringWidth() or 0
        frame.__qfxLastWidth = textW
    end
    local w = math.max(tonumber(minWidth) or 10, textW + 4)
    if frame.__qfxWidth ~= w or frame.__qfxHeight ~= QFX_UTILITY_ROW_HEIGHT then
        frame:SetSize(w, QFX_UTILITY_ROW_HEIGHT)
        frame.__qfxWidth = w
        frame.__qfxHeight = QFX_UTILITY_ROW_HEIGHT
        changed = true
    end
    if not frame:IsShown() then
        frame:Show()
        changed = true
    end
    return changed
end

function QMT:HideUtilityText(frame)
    if frame and frame:IsShown() then
        frame:Hide()
        return true
    end
    return false
end

local function QFXCancelUtilityTicker(owner, key)
    local ticker = owner and owner[key]
    if ticker and ticker.Cancel then SafeCall(ticker.Cancel, ticker) end
    if owner then owner[key] = nil end
end

function QMT:StartUtilityCoordinatesHoverTicker()
    if not self.db or not self.db.display or not self.db.display.coordinates then return end
    local function RefreshCoordinates()
        if QMT.ShouldUseUtilityRow and QMT:ShouldUseUtilityRow() then
            SafeCall(QMT.UpdateUtilityCoordinatesText, QMT)
        else
            -- When minimap enhancement is disabled, coordinates fall back to the
            -- in-map time frame and still need hover-driven refreshes.
            SafeCall(QMT.UpdateOneStat, QMT, "time")
        end
    end
    RefreshCoordinates()
    if not C_Timer or not C_Timer.NewTicker or self.utilityCoordsHoverTicker then return end
    self.utilityCoordsHoverTicker = C_Timer.NewTicker(0.50, function()
        if not QMT.db or not QMT.db.display or not QMT.db.display.coordinates then
            QFXCancelUtilityTicker(QMT, "utilityCoordsHoverTicker")
            return
        end
        RefreshCoordinates()
    end)
end

function QMT:StopUtilityCoordinatesHoverTicker()
    QFXCancelUtilityTicker(self, "utilityCoordsHoverTicker")
end

function QMT:SetupUtilityHoverRefresh()
    if self.utilityHoverRefreshHooked then return end
    if Minimap and Minimap.HookScript then
        Minimap:HookScript("OnEnter", function()
            if QMT.db and QMT.db.display and QMT.db.display.coordinates then
                SafeCall(QMT.StartUtilityCoordinatesHoverTicker, QMT)
            end
        end)
        Minimap:HookScript("OnLeave", function()
            SafeCall(QMT.StopUtilityCoordinatesHoverTicker, QMT)
        end)
        self.utilityHoverRefreshHooked = true
    end
end

function QMT:UpdateUtilitySystemText(skipLayout)
    local d = self.db and self.db.display or {}
    local frame = self:CreateUtilityTextFrame("system")
    local changed
    if self:ShouldUseUtilityRow() and d.system then
        changed = self:SetUtilityText(frame, self:GetUtilitySystemText(), 44, 1, 1, 1)
    else
        changed = self:HideUtilityText(frame)
    end
    if changed and not skipLayout then self:LayoutUtilityRow() end
    return changed
end

function QMT:UpdateUtilityCoordinatesText(skipLayout)
    local d = self.db and self.db.display or {}
    local frame = self:CreateUtilityTextFrame("coordinates")
    local text = self:GetUtilityCoordinatesText()
    local changed
    if self:ShouldUseUtilityRow() and d.coordinates and text and text ~= "" then
        changed = self:SetUtilityText(frame, text, 58, 1, 1, 1)
    else
        SafeCall(self.StopUtilityCoordinatesHoverTicker, self)
        changed = self:HideUtilityText(frame)
    end
    if changed and not skipLayout then self:LayoutUtilityRow() end
    return changed
end

function QMT:UpdateUtilityPhaseText(skipLayout)
    local d = self.db and self.db.display or {}
    local frame = self:CreateUtilityTextFrame("phase")
    local changed
    if (QMT.IsForever and QMT:IsForever()) or not self:ShouldUseUtilityRow() or not d.phaseID then
        changed = self:HideUtilityText(frame)
    else
        changed = self:SetUtilityText(frame, self:GetUtilityPhaseText(), 42, 1, 1, 1)
    end
    if changed and not skipLayout then self:LayoutUtilityRow() end
    return changed
end

local calendarRuleChecked, calendarRuleDisabled
local function IsCalendarDisabledByRuleset()
    if calendarRuleChecked then return calendarRuleDisabled end
    local rules = Enum and Enum.GameRule
    if not (C_GameRules and C_GameRules.IsGameRuleActive and rules and rules.IngameCalendarDisabled) then
        -- Do not cache an unavailable API during early loading; a later call
        -- after PLAYER_LOGIN should be allowed to resolve the game rule.
        return false
    end
    local ok, disabled = pcall(C_GameRules.IsGameRuleActive, rules.IngameCalendarDisabled)
    calendarRuleChecked = true
    calendarRuleDisabled = ok and disabled == true
    return calendarRuleDisabled
end

function QMT:ShouldUseCustomCalendarIndicator()
    return self:ShouldUseUtilityRow() and not IsCalendarDisabledByRuleset()
end

function QMT:UpdateTimeStatusIcons(skipLayout)
    local d = self.db and self.db.display or {}
    -- These indicators are independent of the time text. Turning off "Show
    -- time" must not hide the calendar, mail, crafting or tracking buttons.
    local indicatorsUsable = self:ShouldUseUtilityRow()
    -- Some Forever rulesets (Hardcore, self-found, etc.) disable the in-game
    -- calendar. Do not offer a dead calendar button in that case.
    local calendarUsable = self:ShouldUseCustomCalendarIndicator()
    local day = tonumber(date and date("%d")) or 1
    local hasMail = indicatorsUsable and QFXHasNewMail() or false
    local craftingFrames = self:GetNativeCraftingOrderFrames()
    local hasCrafting = indicatorsUsable and self:HasCraftingOrderIndicator(craftingFrames) or false
    local suppressNativeCrafting = self:ShouldSuppressNativeCraftingOrderFrame() and true or false

    local iconSize = self:GetUtilityIconSize()
    local font = d.font or "AUTO"
    local state = self.timeStatusIconState
    if state and state.usable == indicatorsUsable and state.calendar == calendarUsable
        and state.iconSize == iconSize and state.font == font and state.day == day
        and state.mail == hasMail and state.crafting == hasCrafting
        and state.suppressCrafting == suppressNativeCrafting and state.craftingFrames == craftingFrames then
        self:LayoutIndicatorColumn()
        return
    end
    if DeferTrackingLayout(self) then return end
    local newState = {
        usable = indicatorsUsable, calendar = calendarUsable, iconSize = iconSize,
        font = font, day = day, mail = hasMail, crafting = hasCrafting,
        suppressCrafting = suppressNativeCrafting, craftingFrames = craftingFrames,
    }

    if suppressNativeCrafting then
        self:SuppressNativeCraftingOrderFrame()
    else
        self:RestoreNativeCraftingOrderFrame()
    end

    local calendar = self:CreateIndicatorButton("calendar")
    if calendarUsable then
        local calendarAtlas, calendarFallback = self:GetIndicatorArt("calendar")
        self:ShowIndicatorIcon(calendar, calendarAtlas, calendarFallback)
        self:UpdateCalendarDate(calendar, day)
        calendar:Show()
    else
        calendar:Hide()
    end

    local mail = self:CreateIndicatorButton("mail")
    if hasMail then
        local mailAtlas, mailFallback = self:GetIndicatorArt("mail")
        self:ShowIndicatorIcon(mail, mailAtlas, mailFallback)
        mail:Show()
    else
        mail:Hide()
    end

    local crafting = self:CreateIndicatorButton("crafting")
    if hasCrafting then
        local craftingAtlas, craftingFallback = self:GetIndicatorArt("crafting")
        self:ShowIndicatorIcon(crafting, craftingAtlas, craftingFallback)
        crafting:Show()
    else
        crafting:Hide()
    end

    self.timeStatusIconState = newState
    self:LayoutIndicatorColumn()
    if self.RequestSmartTopRightSnap then self:RequestSmartTopRightSnap() end
end

function QMT:LayoutUtilityRow()
    local row = self:GetUtilityRow()
    if not self:ShouldUseUtilityRow() then
        SafeCall(self.StopUtilityCoordinatesHoverTicker, self)
        if row then row:Hide() end
        if self.utilityTextFrames then
            for _, frame in pairs(self.utilityTextFrames) do if frame and frame.Hide then frame:Hide() end end
        end
        self.utilityLayoutState = nil
        return
    end

    local d = self.db and self.db.display or {}
    local system = self.utilityTextFrames and self.utilityTextFrames.system
    local coords = self.utilityTextFrames and self.utilityTextFrames.coordinates
    local phase = self.utilityTextFrames and self.utilityTextFrames.phase
    local hasSystem = (d.system and system and system.IsShown and system:IsShown()) and true or false
    local hasCoords = (d.coordinates and coords and coords.IsShown and coords:IsShown()) and true or false
    local hasPhase = (d.phaseID and phase and phase.IsShown and phase:IsShown()) and true or false
    local rowHasAny = hasSystem or hasCoords or hasPhase

    if not rowHasAny then
        row:Hide()
        self.utilityLayoutState = nil
        return
    end

    local rowParent = row.GetParent and row:GetParent() or nil
    local rowLevel = row.GetFrameLevel and row:GetFrameLevel() or nil
    local state = self.utilityLayoutState
    if row.IsShown and row:IsShown() and state
        and state.system == hasSystem and state.coords == hasCoords and state.phase == hasPhase
        and state.parent == rowParent and state.level == rowLevel then
        return
    end
    local newState = {
        system = hasSystem, coords = hasCoords, phase = hasPhase,
        parent = rowParent, level = rowLevel,
    }

    row:SetParent(UIParent or Minimap)
    row:SetFrameStrata("LOW")
    if row.SetFrameLevel then row:SetFrameLevel(1) end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", Minimap, "BOTTOMLEFT", 0, -4)
    row:SetPoint("TOPRIGHT", Minimap, "BOTTOMRIGHT", 0, -4)
    row:SetHeight(QFX_UTILITY_ROW_HEIGHT)
    row:Show()

    local rowLevel = (row:GetFrameLevel() or 1) + 1
    if hasSystem then
        system:SetParent(row)
        system:SetFrameStrata("LOW")
        system:SetFrameLevel(rowLevel)
        system:ClearAllPoints()
        system:SetPoint("LEFT", row, "LEFT", 0, 0)
    end
    if hasCoords then
        coords:SetParent(row)
        coords:SetFrameStrata("LOW")
        coords:SetFrameLevel(rowLevel)
        coords:ClearAllPoints()
        coords:SetPoint("CENTER", row, "CENTER", 0, 0)
    end
    if hasPhase then
        phase:SetParent(row)
        phase:SetFrameStrata("LOW")
        phase:SetFrameLevel(rowLevel)
        phase:ClearAllPoints()
        phase:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    end
    self.utilityLayoutState = newState
end

function QMT:UpdateUtilityRow()
    local row = self:GetUtilityRow()
    if not self:ShouldUseUtilityRow() then
        SafeCall(self.StopUtilityCoordinatesHoverTicker, self)
        if row then row:Hide() end
        if self.utilityTextFrames then for _, frame in pairs(self.utilityTextFrames) do if frame and frame.Hide then frame:Hide() end end end
        if DeferTrackingLayout(self) then return end
        if self.indicatorButtons then for _, btn in pairs(self.indicatorButtons) do if btn and btn.Hide then btn:Hide() end end end
        -- Icons were hidden outside UpdateTimeStatusIcons, so its change-detection
        -- state must be dropped or they would stay hidden after re-enabling.
        self.timeStatusIconState = nil
        if self.IsOutdoorFlightCenterActive and self:IsOutdoorFlightCenterActive() then
            SafeCall(self.SuppressNativeCraftingOrderFrame, self)
        else
            SafeCall(self.RestoreNativeCraftingOrderFrame, self)
        end
        return
    end

    self:UpdateUtilitySystemText(true)
    self:UpdateUtilityCoordinatesText(true)
    self:UpdateUtilityPhaseText(true)
    self:UpdateTimeStatusIcons(true)
    self:LayoutUtilityRow()
    self:SetupUtilityHoverRefresh()

end

function QMT:ShouldUseNativeTrackingCorner()
    return self.db
        and self.db.minimap
        and self.db.minimap.enabled
        and (self.db.minimap.square or self.db.minimap.topBar)
        and Minimap
end

function QMT:GetNativeTrackingFrame()
    if MinimapCluster and MinimapCluster.Tracking then
        return MinimapCluster.Tracking
    end
    return _G.MiniMapTracking
end

local function QFXTrackingBorderKey(region)
    if not region then return "" end
    local name = region.GetName and region:GetName() or ""
    local texture = region.GetTexture and region:GetTexture()
    if issecretvalue and (issecretvalue(name) or issecretvalue(texture)) then return "" end
    return string.lower(tostring(name or "") .. " " .. tostring(texture or ""))
end

local function QFXLooksLikeTrackingOuterBorder(region)
    local key = QFXTrackingBorderKey(region)
    if key == "" then return false end
    if key:find("trackingborder", 1, true) then return true end
    if key:find("tracking_border", 1, true) then return true end
    if key:find("minimap-trackingborder", 1, true) then return true end
    if key:find("minimap_trackingborder", 1, true) then return true end
    if key:find("tracking", 1, true) and key:find("border", 1, true) then return true end
    return false
end

local function QFXRememberAndHideTrackingOuterBorder(region)
    if not region then return end
    if not region.QFXMinimapToolsTrackingBorderOriginal then
        local alpha, shown = 1, false
        if region.GetAlpha then alpha = region:GetAlpha() end
        if region.IsShown then shown = region:IsShown() end
        if issecretvalue and (issecretvalue(alpha) or issecretvalue(shown)) then return end
        region.QFXMinimapToolsTrackingBorderOriginal = { alpha = alpha, shown = shown }
    end
    if region.SetAlpha then SafeCall(region.SetAlpha, region, 0) end
    if region.Hide then SafeCall(region.Hide, region) end
end

local function QFXRestoreTrackingOuterBorderRegion(region)
    if not region then return end
    local original = region.QFXMinimapToolsTrackingBorderOriginal
    if not original then return end
    if region.SetAlpha then SafeCall(region.SetAlpha, region, original.alpha or 1) end
    if original.shown then
        if region.Show then SafeCall(region.Show, region) end
    else
        if region.Hide then SafeCall(region.Hide, region) end
    end
end

local function QFXWalkTrackingOuterBorderRegions(frame, callback)
    if not frame or type(callback) ~= "function" then return end
    local seen = {}
    local function Visit(region)
        if not region or seen[region] then return end
        seen[region] = true
        if QFXLooksLikeTrackingOuterBorder(region) then
            callback(region)
        end
    end

    Visit(_G.MiniMapTrackingButtonBorder)
    Visit(_G.MiniMapTrackingBorder)
    Visit(frame.Border)
    Visit(frame.border)

    if frame.GetRegions then
        for _, region in ipairs({frame:GetRegions()}) do Visit(region) end
    end
    if frame.GetChildren then
        for _, child in ipairs({frame:GetChildren()}) do
            if child and child.GetRegions then
                for _, region in ipairs({child:GetRegions()}) do Visit(region) end
            end
        end
    end
end

function QMT:HideNativeTrackingOuterBorder()
    local tracking = self:GetNativeTrackingFrame()
    if not tracking then return end
    QFXWalkTrackingOuterBorderRegions(tracking, QFXRememberAndHideTrackingOuterBorder)
end

function QMT:RestoreNativeTrackingOuterBorder(tracking)
    tracking = tracking or self:GetNativeTrackingFrame()
    if not tracking then return end
    QFXWalkTrackingOuterBorderRegions(tracking, QFXRestoreTrackingOuterBorderRegion)
end

function QMT:GetNativeTrackingButton()
    local tracking = self:GetNativeTrackingFrame()
    if TrackingUnavailable(tracking) then return end
    if tracking and tracking.Button then return tracking.Button end
    return _G.MiniMapTrackingButton or tracking
end

function QMT:OpenNativeTrackingMenu()
    -- Only the compatibility proxy calls this. Never synthesize a protected
    -- action in combat or while the native controls are suppressed for flight.
    if (InCombatLockdown and InCombatLockdown()) or self.flightModeActive then return end
    local button = self:GetNativeTrackingButton()
    if not button or TrackingUnavailable(button) then return end
    if button.OpenMenu then
        SafeCall(button.OpenMenu, button)
    else
        QFXClickNativeFrame(button, "LeftButton")
    end
end

local function TrackingProxyEnter(owner)
    QMT:SetIndicatorHovered(owner, true)
    GameTooltip:SetOwner(owner, "ANCHOR_CURSOR")
    GameTooltip:AddLine(L.TRACKING_TITLE)
    GameTooltip:AddLine(L.TRACKING_OPEN, 1, 1, 1)
    GameTooltip:Show()
end

local function TrackingProxyClick(_, button)
    if button == "LeftButton" then QMT:OpenNativeTrackingMenu() end
end

function QMT:GetTrackingIndicator(native)
    local slot = self:CreateIndicatorButton("tracking")
    if slot.nativeTracking == nil then
        self:ShowIndicatorIcon(slot, self:GetIndicatorArt("tracking"))
    end
    -- A legacy button can be replaced by a native dropdown after login.
    -- Reuse the icon, but never leave two active click handlers.
    if slot.nativeTracking ~= native then
        slot.nativeTracking = native
        slot:SetScript("OnEnter", not native and TrackingProxyEnter or nil)
        slot:SetScript("OnClick", not native and TrackingProxyClick or nil)
        slot:EnableMouse(not native)
    end
    return slot
end

local trackingVisibilityHooks = setmetatable({}, { __mode = "k" })
local function TrackingVisibilityChanged(frame)
    local state = QMT.trackingSlotOriginal or QMT.trackingSuppressed
    if state and state.frame == frame then
        SafeCall(QMT.ApplyTrackingButtonPosition, QMT, true)
    end
end

local function CanAttachTracking(tracking, button)
    return tracking and button and tracking.Button == button
        and tracking.GetScale and tracking.SetScale and tracking.GetFrameLevel and tracking.SetFrameLevel
        and tracking.GetAlpha and tracking.SetAlpha and tracking.ClearAllPoints and tracking.SetPoint
        and tracking.GetPoint and tracking.GetNumPoints and tracking.IsShown
        and button.GetWidth and button.GetHeight and button.GetEffectiveScale
        and TrackingGeometry(button) ~= nil
end

local function CaptureTrackingSlot(frame, button)
    local scale, alpha, level = frame:GetScale(), frame:GetAlpha(), frame:GetFrameLevel()
    if issecretvalue and (issecretvalue(scale) or issecretvalue(alpha) or issecretvalue(level)) then return end
    local points = QFXCapturePoints(frame)
    if issecretvalue then
        for _, point in ipairs(points) do
            for i = 1, 5 do if issecretvalue(point[i]) then return end end
        end
    end
    return {
        frame = frame, button = button, points = points,
        strata = frame.SetFrameStrata and QMT.GetReadableFrameStrata(frame),
        level = level, scale = scale, alpha = alpha,
    }
end

-- Flight and the legacy proxy both need to silence the container AND its
-- independently mouse-enabled child. Keep these snapshots separate from the
-- general flight table, so a second refresh cannot save a temporary alpha.
local function CaptureTrackingInput(frame)
    if not frame then return end
    local state = { frame = frame }
    if frame.GetAlpha and frame.SetAlpha then
        local alpha = frame:GetAlpha()
        if not issecretvalue or not issecretvalue(alpha) then state.alpha = alpha end
    end
    if frame.IsMouseClickEnabled and frame.IsMouseMotionEnabled
        and frame.SetMouseClickEnabled and frame.SetMouseMotionEnabled then
        state.click, state.motion = frame:IsMouseClickEnabled(), frame:IsMouseMotionEnabled()
    elseif frame.EnableMouse then
        state.mouse = QFXIsMouseEnabled(frame)
    end
    return state
end

local function SetTrackingSuppressed(state, suppress)
    if not state or TrackingUnavailable(state.frame) then return end
    local frame = state.frame
    if state.alpha ~= nil then frame:SetAlpha(suppress and 0 or state.alpha) end
    if state.click ~= nil then
        frame:SetMouseClickEnabled(not suppress and state.click)
        frame:SetMouseMotionEnabled(not suppress and state.motion)
    elseif state.mouse ~= nil then
        frame:EnableMouse(not suppress and state.mouse)
    end
end

function QMT:RestoreNativeTrackingFrame()
    if InCombatLockdown and InCombatLockdown() then
        self.pendingMinimapSettings = true
        return
    end
    local original = self.trackingSlotOriginal
    if original then
        local frame = original.frame
        self.trackingSlotOriginal = nil
        if not TrackingUnavailable(frame) then
            QFXRestorePoints(frame, original.points)
            frame:SetScale(original.scale)
            frame:SetAlpha(original.alpha)
            if original.strata then frame:SetFrameStrata(original.strata) end
            frame:SetFrameLevel(original.level)
        end
    end
    local hidden = self.trackingSuppressed
    if hidden then
        SetTrackingSuppressed(hidden.child, false)
        SetTrackingSuppressed(hidden.container, false)
        if hidden.border and not TrackingUnavailable(hidden.frame) then self:RestoreNativeTrackingOuterBorder(hidden.frame) end
        self.trackingSuppressed = nil
    end
end

function QMT:ApplyTrackingButtonPosition(force)
    if InCombatLockdown and InCombatLockdown() then
        self.pendingMinimapSettings = true
        return
    end
    local tracking = self:GetNativeTrackingFrame()
    local button = self:GetNativeTrackingButton()
    local flight = self.IsOutdoorFlightCenterActive and self:IsOutdoorFlightCenterActive() or false
    local managed = not flight and self:ShouldUseNativeTrackingCorner() and self:ShouldUseUtilityRow()
    local available = not TrackingUnavailable(tracking) and not TrackingUnavailable(button)
    local native = managed and available and CanAttachTracking(tracking, button)
    local proxy = managed and available and not native and button
        and (button.OpenMenu or button.Click or (button.GetScript and button:GetScript("OnClick")))
    local suppress = available and (flight or proxy)
    local original, hidden = self.trackingSlotOriginal, self.trackingSuppressed
    if (original and (not native or original.frame ~= tracking or original.button ~= button))
        or (hidden and (not suppress
            or hidden.frame ~= tracking or hidden.button ~= button or hidden.flight ~= flight)) then
        self:RestoreNativeTrackingFrame()
        original, hidden, force = nil, nil, true
    end

    if (native or suppress) and tracking and tracking.HookScript and not trackingVisibilityHooks[tracking] then
        tracking:HookScript("OnShow", TrackingVisibilityChanged)
        tracking:HookScript("OnHide", TrackingVisibilityChanged)
        trackingVisibilityHooks[tracking] = true
    end

    local indicator = self.indicatorButtons and self.indicatorButtons.tracking
    if native then
        local shown = tracking:IsShown()
        if issecretvalue and issecretvalue(shown) then
            if not original and indicator then indicator:Hide() end
            return
        end
        if not original then
            original = CaptureTrackingSlot(tracking, button)
            if not original then
                if indicator then indicator:Hide() end
                return
            end
            self.trackingSlotOriginal = original
            force = true
        end
        indicator = self:GetTrackingIndicator(true)
        if force then
            tracking:ClearAllPoints()
            tracking:SetPoint("CENTER", indicator, "CENTER")
            if original.strata then tracking:SetFrameStrata("HIGH") end
            tracking:SetAlpha(0)
        end
        indicator:SetShown(shown)
    else
        if suppress and not hidden then
            hidden = { frame = tracking, button = button, flight = flight }
            self.trackingSuppressed = hidden
            hidden.container = CaptureTrackingInput(tracking)
            if button ~= tracking then hidden.child = CaptureTrackingInput(button) end
            force = true
            if proxy and tracking and not tracking.Button then
                self:HideNativeTrackingOuterBorder()
                hidden.border = true
            end
        end
        if hidden and force then
            SetTrackingSuppressed(hidden.container, true)
            SetTrackingSuppressed(hidden.child, true)
        end
        if proxy then indicator = self:GetTrackingIndicator(false) end
        if indicator then indicator:SetShown(proxy and true or false) end
    end
    if self.pendingIndicatorAppearance then
        self:RefreshIndicatorAppearance(force)
    else
        self:LayoutIndicatorColumn(force)
    end
end

function QMT:ShouldUseNativeDifficultyFrame()
    return self.db and self.db.minimap and self.db.minimap.enabled
        and (self.db.minimap.square or self.db.minimap.topBar) and Minimap
end

function QMT:HasNativeDifficultyFrame()
    return #self:GetNativeDifficultyFrames() > 0
end

function QMT:GetNativeDifficultyFrames()
    local cluster = MinimapCluster
    local s1 = cluster and cluster.InstanceDifficulty
    local s2 = cluster and cluster.GuildInstanceDifficulty
    local s3, s4 = _G.MiniMapInstanceDifficulty, _G.GuildInstanceDifficulty
    local s5 = _G.MiniMapChallengeMode
    local cache = self.nativeDifficultyFrameCache
    if cache and cache[2] == s1 and cache[3] == s2 and cache[4] == s3
        and cache[5] == s4 and cache[6] == s5 then
        return cache[1]
    end
    local frames, seen = {}, {}
    QFXAddUniqueFrame(frames, seen, s1)
    QFXAddUniqueFrame(frames, seen, s2)
    QFXAddUniqueFrame(frames, seen, s3)
    QFXAddUniqueFrame(frames, seen, s4)
    QFXAddUniqueFrame(frames, seen, s5)
    cache = {frames, s1, s2, s3, s4, s5}
    self.nativeDifficultyFrameCache = cache
    return frames
end

function QMT:CaptureNativeDifficultyFrame(frame)
    if not frame then return end
    self.difficultyFrameOriginal = self.difficultyFrameOriginal or {}
    if self.difficultyFrameOriginal[frame] then return end
    self.difficultyFrameOriginal[frame] = {
        parent = frame.GetParent and frame:GetParent(),
        points = QFXCapturePoints(frame),
        scale = frame.GetScale and frame:GetScale() or 1,
        alpha = frame.GetAlpha and frame:GetAlpha() or 1,
        frameStrata = QMT.GetReadableFrameStrata(frame),
        frameLevel = frame.GetFrameLevel and frame:GetFrameLevel() or nil,
        mouseEnabled = QFXIsMouseEnabled(frame),
    }
end

local function QFXRestoreNativeDifficultyFrame(frame, original)
    if not frame or not original then return end
    SafeCall(frame.SetParent, frame, original.parent or MinimapCluster or Minimap)
    QFXRestorePoints(frame, original.points)
    if original.scale and frame.SetScale then SafeCall(frame.SetScale, frame, original.scale) end
    if frame.SetAlpha then SafeCall(frame.SetAlpha, frame, original.alpha or 1) end
    if frame.SetFrameStrata and original.frameStrata then SafeCall(frame.SetFrameStrata, frame, original.frameStrata) end
    if frame.SetFrameLevel and original.frameLevel then SafeCall(frame.SetFrameLevel, frame, original.frameLevel) end
    if frame.EnableMouse and original.mouseEnabled ~= nil then SafeCall(frame.EnableMouse, frame, original.mouseEnabled) end
    if QMT.RestoreIconBackgroundAndBorder then QMT:RestoreIconBackgroundAndBorder(frame) end
    -- Blizzard owns current difficulty visibility; do not restore a stale snapshot.
end

function QMT:ApplyDifficultyFramePosition(force)
    local frames = self:GetNativeDifficultyFrames()
    local bar = self.topBar and self.topBar:IsShown() and self.topBar
    if bar and (not self.db.display.difficulty or #frames == 0) then
        bar.badgeWidth = 0
        self:UpdateTopBarTitleWidth()
    end
    if #frames == 0 then return end
    if InCombatLockdown and InCombatLockdown() then
        self.pendingMinimapSettings = true
        return
    end
    local flightActive = self.IsOutdoorFlightCenterActive and self:IsOutdoorFlightCenterActive()
    local showDifficulty = self.db and self.db.display and self.db.display.difficulty == true
    local native = self:ShouldUseNativeDifficultyFrame()
    local level = Minimap and Minimap.GetFrameLevel and Minimap:GetFrameLevel() or 0
    local state = self.difficultyLayoutState
    local mapWidth = bar and Minimap:GetWidth()
    if not force and state and state.show == showDifficulty and state.native == native
        and state.bar == bar and state.mapWidth == mapWidth
        and state.flight == flightActive and state.frames == frames and state.level == level then
        return
    end

    -- Preserve Blizzard's Show/Hide ownership. When the option is disabled,
    -- restore the native layout first, then suppress only alpha and mouse input.
    -- The OnShow hook below reapplies this state if Blizzard shows the badge later.
    if not showDifficulty then
        for _, frame in ipairs(frames) do
            self:CaptureNativeDifficultyFrame(frame)
            if not flightActive then SafeCall(self.SetFrameFlightSuppressed, self, frame, false) end
            QFXRestoreNativeDifficultyFrame(frame, self.difficultyFrameOriginal and self.difficultyFrameOriginal[frame])
            if frame.SetAlpha then SafeCall(frame.SetAlpha, frame, 0) end
            if frame.EnableMouse then SafeCall(frame.EnableMouse, frame, false) end
            if flightActive then SafeCall(self.SetFrameFlightSuppressed, self, frame, true) end
            if frame.HookScript and not frame.QFXMinimapToolsDifficultyHooked then
                frame:HookScript("OnShow", function() SafeCall(QMT.ApplyDifficultyFramePosition, QMT, true) end)
                frame.QFXMinimapToolsDifficultyHooked = true
            end
        end
        self.difficultyLayoutState = {show = false, native = native, flight = flightActive, frames = frames, level = level, bar = bar, mapWidth = mapWidth}
        return
    end

    if not native then
        for _, frame in ipairs(frames) do
            if not flightActive then SafeCall(self.SetFrameFlightSuppressed, self, frame, false) end
            QFXRestoreNativeDifficultyFrame(frame, self.difficultyFrameOriginal and self.difficultyFrameOriginal[frame])
            if flightActive then SafeCall(self.SetFrameFlightSuppressed, self, frame, true) end
        end
        self.difficultyLayoutState = {show = true, native = false, flight = flightActive, frames = frames, level = level, bar = bar, mapWidth = mapWidth}
        return
    end

    local scale, rightOffset = 0.75, 0
    if bar then
        local width, height = 0, 1
        for _, frame in ipairs(frames) do
            if frame:IsShown() then
                width = width + frame:GetWidth()
                height = math.max(height, frame:GetHeight())
            end
        end
        scale = math.min(scale, (TOP_BAR_HEIGHT - 4) / height,
            self:GetTopBarSideWidth() / math.max(1, width))
    end
    for index, frame in ipairs(frames) do
        self:CaptureNativeDifficultyFrame(frame)
        if not flightActive then SafeCall(self.SetFrameFlightSuppressed, self, frame, false) end
        SafeCall(frame.SetParent, frame, Minimap)
        SafeCall(frame.ClearAllPoints, frame)
        if frame.SetScale then SafeCall(frame.SetScale, frame, scale) end
        if bar then
            SafeCall(frame.SetPoint, frame, "RIGHT", bar, "RIGHT", -TOP_BAR_PAD / scale - rightOffset, 0)
            if frame:IsShown() then rightOffset = rightOffset + frame:GetWidth() end
            if not frame.QFXTopBarHideHooked then
                frame:HookScript("OnHide", function()
                    if bar:IsShown() then
                        QMT.difficultyLayoutState = nil
                        QMT:RequestAttachedElementRefresh(true)
                    end
                end)
                frame.QFXTopBarHideHooked = true
            end
        else
            SafeCall(frame.SetPoint, frame, "TOPLEFT", Minimap, "TOPLEFT", 2 + ((index - 1) * 24), -2)
        end
        if frame.SetAlpha then SafeCall(frame.SetAlpha, frame, 1) end
        local original = self.difficultyFrameOriginal and self.difficultyFrameOriginal[frame]
        if frame.EnableMouse and original and original.mouseEnabled ~= nil then
            SafeCall(frame.EnableMouse, frame, original.mouseEnabled)
        end
        if frame.SetFrameStrata and original.frameStrata then SafeCall(frame.SetFrameStrata, frame, "HIGH") end
        if frame.SetFrameLevel and Minimap.GetFrameLevel then SafeCall(frame.SetFrameLevel, frame, (Minimap:GetFrameLevel() or 0) + 40) end
        self:StripIconBackgroundAndBorder(frame)
        if flightActive then SafeCall(self.SetFrameFlightSuppressed, self, frame, true) end
        -- Do not force Show(); Blizzard decides when a difficulty badge is relevant.
        if frame.HookScript and not frame.QFXMinimapToolsDifficultyHooked then
            frame:HookScript("OnShow", function() SafeCall(QMT.ApplyDifficultyFramePosition, QMT, true) end)
            frame.QFXMinimapToolsDifficultyHooked = true
        end
    end
    if bar then
        bar.badgeWidth = rightOffset * scale
        self:UpdateTopBarTitleWidth()
    end
    self.difficultyLayoutState = {show = true, native = native, flight = flightActive, frames = frames, level = level, bar = bar, mapWidth = mapWidth}
end

local expansionLandingOffsetHooks = setmetatable({}, {__mode = "k"})

function QMT:CaptureExpansionLandingPageButton(btn)
    if not btn or self.expansionLandingButtonOriginal then return end
    self.expansionLandingButtonOriginal = {
        parent = btn.GetParent and btn:GetParent(),
        points = QFXCapturePoints(btn),
        scale = btn.GetScale and btn:GetScale() or 1,
        alpha = btn.GetAlpha and btn:GetAlpha() or 1,
        frameStrata = QMT.GetReadableFrameStrata(btn),
        frameLevel = btn.GetFrameLevel and btn:GetFrameLevel() or nil,
        mouseEnabled = QFXIsMouseEnabled(btn),
    }
end

function QMT:RestoreExpansionLandingPageButton()
    local btn = _G.ExpansionLandingPageMinimapButton
    local original = self.expansionLandingButtonOriginal
    if not btn or not original then return end
    SafeCall(btn.SetParent, btn, original.parent or MinimapCluster or Minimap)
    QFXRestorePoints(btn, original.points)
    if btn.SetScale then SafeCall(btn.SetScale, btn, original.scale or 1) end
    if btn.SetAlpha then SafeCall(btn.SetAlpha, btn, original.alpha or 1) end
    if btn.SetFrameStrata and original.frameStrata then SafeCall(btn.SetFrameStrata, btn, original.frameStrata) end
    if btn.SetFrameLevel and original.frameLevel then SafeCall(btn.SetFrameLevel, btn, original.frameLevel) end
    if btn.EnableMouse and original.mouseEnabled ~= nil then SafeCall(btn.EnableMouse, btn, original.mouseEnabled) end
    self:RestoreIconBackgroundAndBorder(btn)
    -- Blizzard owns current feature visibility; do not restore a stale snapshot.
end

function QMT:ApplyExpansionLandingPageButtonPosition(force)
    local btn = _G.ExpansionLandingPageMinimapButton
    if not btn or not Minimap then return end
    local flightActive = self.IsOutdoorFlightCenterActive and self:IsOutdoorFlightCenterActive()
    local clean = self:ShouldCleanSquareMinimap()
    local level = Minimap.GetFrameLevel and Minimap:GetFrameLevel() or 0
    local state = self.expansionLandingLayoutState
    if not force and state and state.clean == clean and state.flight == flightActive
        and state.button == btn and state.level == level then
        return
    end
    if InCombatLockdown and InCombatLockdown() then
        self.pendingMinimapSettings = true
        return
    end
    if not clean then
        if not flightActive then SafeCall(self.SetFrameFlightSuppressed, self, btn, false) end
        self:RestoreExpansionLandingPageButton()
        if flightActive then SafeCall(self.SetFrameFlightSuppressed, self, btn, true) end
        self.expansionLandingLayoutState = {clean = false, flight = flightActive, button = btn, level = level}
        return
    end

    self:CaptureExpansionLandingPageButton(btn)
    if not flightActive then SafeCall(self.SetFrameFlightSuppressed, self, btn, false) end
    SafeCall(btn.SetParent, btn, Minimap)
    SafeCall(btn.ClearAllPoints, btn)
    -- Dock the expansion landing-page button inside the square minimap.
    SafeCall(btn.SetPoint, btn, "BOTTOMLEFT", Minimap, "BOTTOMLEFT", 2, 2)
    if btn.SetScale then SafeCall(btn.SetScale, btn, 0.75) end
    if btn.SetAlpha then SafeCall(btn.SetAlpha, btn, 1) end
    if btn.SetFrameStrata and self.expansionLandingButtonOriginal.frameStrata then
        SafeCall(btn.SetFrameStrata, btn, "HIGH")
    end
    if btn.SetFrameLevel and Minimap.GetFrameLevel then SafeCall(btn.SetFrameLevel, btn, (Minimap:GetFrameLevel() or 0) + 41) end
    self:StripIconBackgroundAndBorder(btn)
    if flightActive then SafeCall(self.SetFrameFlightSuppressed, self, btn, true) end
    -- Do not force Show(); Blizzard controls unlock/visibility for the current expansion feature.
    if btn.HookScript and not btn.QFXMinimapToolsLandingHooked then
        btn:HookScript("OnShow", function() SafeCall(QMT.ApplyExpansionLandingPageButtonPosition, QMT, true) end)
        btn.QFXMinimapToolsLandingHooked = true
    end
    if hooksecurefunc and btn.SetLandingPageIconOffset and not expansionLandingOffsetHooks[btn] then
        -- Blizzard can set its native anchor while the button is already visible.
        hooksecurefunc(btn, "SetLandingPageIconOffset", function()
            if QMT:ShouldCleanSquareMinimap() then
                SafeCall(QMT.ApplyExpansionLandingPageButtonPosition, QMT, true)
            end
        end)
        expansionLandingOffsetHooks[btn] = true
    end
    self.expansionLandingLayoutState = {clean = true, flight = flightActive, button = btn, level = level}
end

function QMT:ApplyManualMinimapPosition(leavingFlight, skipRefresh)
    if self.flightModeActive and not leavingFlight then return end
    if not Minimap or not MinimapCluster or not UIParent then return end
    local db = self.db and self.db.minimap
    if not db or db.autoSnap then return end
    if InCombatLockdown and InCombatLockdown() then
        self.pendingMinimapSettings = true
        return
    end

    MinimapCluster:SetClampedToScreen(false)
    SafeCall(Minimap.SetClampedToScreen, Minimap, false)
    MinimapCluster:ClearAllPoints()
    MinimapCluster:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", 0, 0)

    local mp = db.manualPoint
    if type(mp) ~= "table" or type(mp.x) ~= "number" or type(mp.y) ~= "number" then
        local cx, cy = Minimap:GetCenter()
        if cx and cy then
            mp = {x = cx, y = cy}
            db.manualPoint = mp
        else
            return
        end
    end

    Minimap:ClearAllPoints()
    local y = mp.y
    if db.topBar then
        local screenHeight = UIParent:GetHeight() * UIParent:GetEffectiveScale() / Minimap:GetEffectiveScale()
        local border = db.square and db.borderEnabled and db.borderSize or 0
        y = math.min(y, screenHeight - Minimap:GetHeight() / 2 - TOP_BAR_HEIGHT - border)
    end
    Minimap:SetPoint("CENTER", UIParent, "BOTTOMLEFT", mp.x, y)
    self:UpdateSquareBorderPosition()
    if not leavingFlight and not skipRefresh then self:RefreshMinimapAttachedElements(true, true) end
end

function QMT:SaveManualMinimapPosition()
    if not Minimap or not self.db or not self.db.minimap then return end
    local cx, cy = Minimap:GetCenter()
    if not cx or not cy then return end
    self.db.minimap.manualPoint = {x = cx, y = cy}
    self.db.minimap.autoSnap = false
end

function QMT:StartMoveMinimap()
    if self.flightModeActive then return end
    if InCombatLockdown and InCombatLockdown() then return end
    if not Minimap or not UIParent or not self.db or self.db.minimap.locked then return end
    local scale = UIParent:GetEffectiveScale() or 1
    local cursorX, cursorY = GetCursorPosition()
    cursorX, cursorY = cursorX / scale, cursorY / scale
    local mapX, mapY = Minimap:GetCenter()
    self.minimapDragOffsetX = (mapX or cursorX) - cursorX
    self.minimapDragOffsetY = (mapY or cursorY) - cursorY
    self.db.minimap.autoSnap = false
    local mover = self.minimapMover or self.squareBorder
    if not mover then return end
    mover:SetScript("OnUpdate", function()
        if InCombatLockdown and InCombatLockdown() then return end
        local s = UIParent:GetEffectiveScale() or 1
        local x, y = GetCursorPosition()
        x, y = x / s, y / s
        -- Attached frames are already anchored to Minimap and follow it naturally.
        -- During drag, only move the map; perform one consolidated refresh on stop.
        Minimap:ClearAllPoints()
        Minimap:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x + (QMT.minimapDragOffsetX or 0), y + (QMT.minimapDragOffsetY or 0))
    end)
end

function QMT:StopMoveMinimap()
    local mover = self.minimapMover or self.squareBorder
    if mover then mover:SetScript("OnUpdate", nil) end
    self:SaveManualMinimapPosition()
    self:ApplyManualMinimapPosition()
    self:RequestAttachedElementRefresh(true, true)
end

function QMT:EnsureMinimapMover()
    if self.minimapMover or not Minimap then return self.minimapMover end
    local mover = CreateFrame("Frame", "QFXMinimapToolsMover", Minimap)
    mover:SetAllPoints(Minimap)
    mover:SetHitRectInsets(-4, -4, -4, -4)
    -- Leave strata inherited from Minimap so the mover follows its parent.
    mover:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 50)
    mover:EnableMouse(false)
    mover:SetMovable(false)
    mover:Hide()
    self.minimapMover = mover
    return mover
end

function QMT:ApplyMinimapMoveMode()
    if not self.db or not self.db.minimap then return end
    local mover = self:EnsureMinimapMover()
    if not mover then return end
    local unlocked = self.db.minimap.enabled and not self.db.minimap.locked and not self.flightModeActive

    mover:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 50)
    mover:EnableMouse(unlocked)
    mover:SetMovable(unlocked)
    mover:SetShown(unlocked)

    if unlocked then
        mover:RegisterForDrag("LeftButton")
        mover:SetScript("OnDragStart", function() QMT:StartMoveMinimap() end)
        mover:SetScript("OnDragStop", function() QMT:StopMoveMinimap() end)
        mover:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            GameTooltip:AddLine(L.UNLOCK_MOVE_TIP)
            GameTooltip:Show()
        end)
        mover:SetScript("OnLeave", function() GameTooltip:Hide() end)
    else
        mover:RegisterForDrag()
        mover:SetScript("OnUpdate", nil)
        mover:SetScript("OnDragStart", nil)
        mover:SetScript("OnDragStop", nil)
        mover:SetScript("OnEnter", nil)
        mover:SetScript("OnLeave", nil)
    end

    -- The border is decorative only. Keeping mouse disabled prevents the low
    -- border layer from competing with the dedicated mover for drag events.
    if self.squareBorder then
        self.squareBorder:EnableMouse(false)
        self.squareBorder:SetMovable(false)
        self.squareBorder:RegisterForDrag()
        self.squareBorder:SetScript("OnUpdate", nil)
        self.squareBorder:SetScript("OnDragStart", nil)
        self.squareBorder:SetScript("OnDragStop", nil)
        self.squareBorder:SetScript("OnMouseUp", nil)
        self.squareBorder:SetScript("OnEnter", nil)
        self.squareBorder:SetScript("OnLeave", nil)
    end
end

function QMT:ApplySmartTopRightSnap(leavingFlight, skipRefresh)
    if self.flightModeActive and not leavingFlight then return end
    if not self.db or not self.db.minimap or not self.db.minimap.enabled or not self.db.minimap.autoSnap then return end
    if not Minimap or not MinimapCluster or not UIParent then return end
    if InCombatLockdown and InCombatLockdown() then
        self.pendingMinimapSettings = true
        return
    end
    local anchor = self:CreateSnapAnchor()
    local inset = self:GetSnapInset()
    -- Auto snap is fixed behavior. Always use the safe inset instead of reusing old
    -- saved offsets that may push the border off-screen.
    local x = -inset
    local y = -inset
    if self.db.minimap.topBar then
        y = y - TOP_BAR_HEIGHT * Minimap:GetEffectiveScale() / UIParent:GetEffectiveScale()
    end
    self.db.minimap.snapX = x
    self.db.minimap.snapY = y
    anchor:ClearAllPoints()
    anchor:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", x, y)

    -- The cluster frame contains large hidden header space in modern clients. Anchor the real
    -- Minimap frame itself to UIParent, but leave a border-width inset so the custom border remains visible.
    MinimapCluster:SetClampedToScreen(false)
    SafeCall(Minimap.SetClampedToScreen, Minimap, false)
    MinimapCluster:ClearAllPoints()
    MinimapCluster:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", 0, 0)
    Minimap:ClearAllPoints()
    Minimap:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", 0, 0)

    self:UpdateSquareBorderPosition()
    if not leavingFlight and not skipRefresh then self:RequestAttachedElementRefresh(true, true) end
end

local function QFXFlushSmartTopRightSnap()
    QMT.snapQueued = false
    QMT:ApplySmartTopRightSnap()
end

function QMT:RequestSmartTopRightSnap()
    if self.snapQueued then return end
    self.snapQueued = true
    if C_Timer and C_Timer.After then
        C_Timer.After(0, QFXFlushSmartTopRightSnap)
    else
        QFXFlushSmartTopRightSnap()
    end
end

local defaultSquareBorderEdge = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark"

QMT.borderPresets = QMT.borderPresets or {}
QMT.borderPresetOrder = QMT.borderPresetOrder or {"AUTO_SKIN", "ACTIONBAR", "ELVUI", "NDUI", "DARKMODE", "BLACK", "SILVER", "DARK", "GOLD", "CLASS"}

local function RegisterBuiltInBorderPresets()
    QMT.borderPresets.AUTO_SKIN = {
        label = L.BORDER_AUTO or "Auto skin",
        edgeFile = defaultSquareBorderEdge,
        color = {0.18, 0.18, 0.18, 1},
    }
    QMT.borderPresets.ACTIONBAR = {
        label = L.BORDER_ACTIONBAR or "Action button",
        edgeFile = defaultSquareBorderEdge,
        color = {0.18, 0.18, 0.18, 1},
    }
    QMT.borderPresets.ELVUI = { label = L.BORDER_ELVUI or "ElvUI", edgeFile = defaultSquareBorderEdge, color = {0.10, 0.10, 0.10, 1} }
    QMT.borderPresets.NDUI = { label = L.BORDER_NDUI or "NDui", edgeFile = defaultSquareBorderEdge, color = {0.06, 0.06, 0.06, 1} }
    QMT.borderPresets.DARKMODE = { label = L.BORDER_DARKMODE or "DarkMode", edgeFile = defaultSquareBorderEdge, color = {0.02, 0.02, 0.02, 1} }
    QMT.borderPresets.BLACK = {
        label = L.BORDER_BLACK,
        edgeFile = defaultSquareBorderEdge,
        color = {0, 0, 0, 1},
    }
    QMT.borderPresets.SILVER = {
        label = L.BORDER_SILVER,
        edgeFile = defaultSquareBorderEdge,
        -- Slightly warm silver, close to the default action-button rim.
        color = {0.78, 0.78, 0.72, 1},
    }
    QMT.borderPresets.DARK = {
        label = L.BORDER_DARK,
        edgeFile = defaultSquareBorderEdge,
        color = {0.18, 0.18, 0.18, 1},
    }
    QMT.borderPresets.GOLD = {
        label = L.BORDER_GOLD,
        edgeFile = defaultSquareBorderEdge,
        color = {0.95, 0.72, 0.28, 1},
    }
    QMT.borderPresets.CLASS = {
        label = L.BORDER_CLASS,
        edgeFile = defaultSquareBorderEdge,
        classColor = true,
        color = {0.5019608, 0.5019608, 1.00, 1},
    }
end
RegisterBuiltInBorderPresets()

function QMT:RefreshLocale()
    local choice = self.db and self.db.ui and self.db.ui.language or "AUTO"
    SelectLocale(NormalizeLanguageChoice(choice))
    RegisterBuiltInBorderPresets()
    if self.bagFrame and self.bagFrame.emptyText then self.bagFrame.emptyText:SetText(L.BAG_EMPTY) end
    if self.utilityRow then SafeCall(self.UpdateUtilityPhaseText, self) end
end

function QMT:GetLanguageLabel(key)
    key = NormalizeLanguageChoice(key)
    if key == "zhCN" then return L.LANGUAGE_ZH end
    if key == "zhTW" then return L.LANGUAGE_ZH_TW end
    if key == "enUS" then return L.LANGUAGE_EN end
    return L.LANGUAGE_AUTO
end

function QMT:RefreshSettingsPanelText()
    local panel = self.settingsPanel
    if not panel then return end
    panel.name = L.TITLE
    if panel.qfxTitle then panel.qfxTitle:SetText(L.TITLE) end
    if panel.qfxDesc then panel.qfxDesc:SetText(L.PANEL_DESC) end
    if panel.qfxOpenButton then panel.qfxOpenButton:SetText(L.OPEN_OPTIONS) end
    if panel.qfxResetPosButton then panel.qfxResetPosButton:SetText(L.RESET_MINIMAP_POSITION) end
    if panel.qfxCommandHint then panel.qfxCommandHint:SetText(L.COMMAND_HINT) end
end

function QMT:SetUILanguage(key)
    if not self.db then return end
    key = NormalizeLanguageChoice(key)
    self.db.ui = self.db.ui or {}
    if self.db.ui.language == key then return end
    self.db.ui.language = key
    self:RefreshLocale()
    self:RefreshSettingsPanelText()
    local frame = self.optionsFrame
    if frame and frame:IsShown() then
        local function RefreshWindow()
            if QMT.optionsFrame == frame and frame:IsShown() then QMT:ShowOptions() end
        end
        if C_Timer and C_Timer.After then C_Timer.After(0, RefreshWindow) else RefreshWindow() end
    end
    Print(L.LANGUAGE_CHANGED)
end

local function GetClassBorderColor()
    local classFile = select(2, UnitClass("player"))
    local c = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if c then return c.r or 1, c.g or 1, c.b or 1, c.a or 1 end
    local a = QMT.db and QMT.db.display and QMT.db.display.accent or {0.5019608, 0.5019608, 1.0}
    return a[1] or 0.5019608, a[2] or 0.5019608, a[3] or 1.0, 1
end
local function IsAddonLoadedSafe(name)
    if not name or name == "" then return false end
    if C_AddOns and C_AddOns.IsAddOnLoaded then
        local ok, loaded = pcall(C_AddOns.IsAddOnLoaded, name)
        return ok and loaded and true or false
    end
    if IsAddOnLoaded then
        local ok, loaded = pcall(IsAddOnLoaded, name)
        return ok and loaded and true or false
    end
    return false
end

local function GetElvUI()
    if not _G.ElvUI then return nil end
    local ok, E = pcall(function() return unpack(_G.ElvUI) end)
    return ok and E or nil
end

local function GetQFXExternalBorderColor(mode)
    mode = mode or "AUTO_SKIN"
    local function elv()
        local E = GetElvUI()
        local c = E and E.media and (E.media.bordercolor or E.media.rgbvaluecolor)
        if type(c) == "table" then return c.r or c[1] or 0.10, c.g or c[2] or 0.10, c.b or c[3] or 0.10, c.a or c[4] or 1 end
    end
    local function ndui()
        local nd = type(_G.NDui) == "table" and _G.NDui or type(_G.NDuiDB) == "table" and _G.NDuiDB or type(_G.NDuiConfig) == "table" and _G.NDuiConfig or nil
        local candidates = { nd and nd.media and nd.media.border_color, nd and nd.Media and nd.Media.border_color, nd and nd.db and nd.db.media and nd.db.media.border_color, _G.C and _G.C.media and _G.C.media.border_color, _G.NDuiDB and _G.NDuiDB.media and _G.NDuiDB.media.border_color }
        for _, c in ipairs(candidates) do
            if type(c) == "table" then return c.r or c[1] or 0.08, c.g or c[2] or 0.08, c.b or c[3] or 0.08, c.a or c[4] or 1 end
        end
    end
    if mode == "ELVUI" or mode == "AUTO_SKIN" then
        if GetElvUI() or IsAddonLoadedSafe("ElvUI") then local r,g,b,a = elv(); return r or 0.10, g or 0.10, b or 0.10, a or 1, "ELVUI" end
    end
    if mode == "NDUI" or mode == "AUTO_SKIN" then
        if type(_G.NDui) == "table" or type(_G.NDuiDB) == "table" or IsAddonLoadedSafe("NDui") then local r,g,b,a = ndui(); return r or 0.06, g or 0.06, b or 0.06, a or 1, "NDUI" end
    end
    if mode == "DARKMODE" or mode == "AUTO_SKIN" then
        if type(_G.DarkMode) == "table" or IsAddonLoadedSafe("DarkMode") then return 0.02, 0.02, 0.02, 1, "DARKMODE" end
    end
    return nil
end

local function RegisterQFXSkinTarget(frame, group)
    if not frame then return end
    frame.qfxSkinTarget = true
    frame.qfxSkinGroup = group or "MinimapTools"
    frame.d4border = true
    _G.QFXMinimapTools_SkinTargets = _G.QFXMinimapTools_SkinTargets or {}
    _G.QFXMinimapTools_SkinTargets[frame:GetName() or tostring(frame)] = frame
end

local ROUND_MINIMAP_BUTTON_BORDER = "Interface\\Minimap\\MiniMap-TrackingBorder"
local ROUND_MINIMAP_BUTTON_HIGHLIGHT = "Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight"



local function TexturePath(texture)
    if not texture or not texture.GetTexture then return nil end
    local ok, tex = pcall(texture.GetTexture, texture)
    if not ok then return nil end
    if type(tex) == "string" then return tex:lower() end
    return nil
end

local function LooksLikeNativeRoundButtonBorder(texture)
    local path = TexturePath(texture)
    if not path then return false end
    if path:find("qfxminimaptools", 1, true) then return false end
    if path:find("quickslot", 1, true) or path:find("buttonhilight%-square") then return false end
    if path:find("trackingborder", 1, true) then return true end
    if path:find("minimap", 1, true) and path:find("border", 1, true) then return true end
    if path:find("queue", 1, true) and path:find("border", 1, true) then return true end
    return false
end

local function FrameHasNativeRoundBorder(frame)
    if not frame then return false end
    local function CheckRegions(obj)
        if not obj or not obj.GetRegions then return false end
        for _, region in ipairs({obj:GetRegions()}) do
            if region and region.IsShown and region:IsShown() and LooksLikeNativeRoundButtonBorder(region) then
                local a = region.GetAlpha and region:GetAlpha() or 1
                if a and a > 0 then return true end
            end
        end
        return false
    end
    if CheckRegions(frame) then return true end
    if frame.GetChildren then
        for _, child in ipairs({frame:GetChildren()}) do
            if CheckRegions(child) then return true end
        end
    end
    return false
end

local function ApplyRoundMinimapButtonBorder(frame, color, show, preferNative)
    if not frame then return end
    if show == false then
        if frame.QFXRoundMinimapBorder then frame.QFXRoundMinimapBorder:Hide() end
        if frame.QFXRoundMinimapHighlight then frame.QFXRoundMinimapHighlight:Hide() end
        return
    end

    -- QueueStatusButton already owns a proper Blizzard round border on clients that
    -- expose it. In that case do not add any QFX border; just leave the native art alone.
    if preferNative and FrameHasNativeRoundBorder(frame) then
        if frame.QFXRoundMinimapBorder then frame.QFXRoundMinimapBorder:Hide() end
        if frame.QFXRoundMinimapHighlight then frame.QFXRoundMinimapHighlight:Hide() end
        return
    end

    local r, g, b, a = 0.18, 0.18, 0.18, 1
    if type(color) == "table" then r, g, b, a = color[1] or color.r or r, color[2] or color.g or g, color[3] or color.b or b, color[4] or color.a or a end

    if not frame.QFXRoundMinimapBorder then
        if InCombatLockdown and InCombatLockdown() and frame.IsProtected and frame:IsProtected() then return end
        frame.QFXRoundMinimapBorder = frame:CreateTexture(nil, "OVERLAY")
        frame.QFXRoundMinimapBorder:SetTexture(ROUND_MINIMAP_BUTTON_BORDER)
    end
    local w = frame.GetWidth and frame:GetWidth() or 24
    local h = frame.GetHeight and frame:GetHeight() or 24
    local size = math.max(42, (math.max(w or 24, h or 24) or 24) + 20)
    frame.QFXRoundMinimapBorder:ClearAllPoints()
    frame.QFXRoundMinimapBorder:SetPoint("CENTER", frame, "CENTER", -1, 0)
    frame.QFXRoundMinimapBorder:SetSize(size, size)
    frame.QFXRoundMinimapBorder:SetVertexColor(r, g, b, a)
    frame.QFXRoundMinimapBorder:Show()

    if not frame.QFXRoundMinimapHighlight then
        if InCombatLockdown and InCombatLockdown() and frame.IsProtected and frame:IsProtected() then return end
        frame.QFXRoundMinimapHighlight = frame:CreateTexture(nil, "HIGHLIGHT")
        frame.QFXRoundMinimapHighlight:SetTexture(ROUND_MINIMAP_BUTTON_HIGHLIGHT)
        frame.QFXRoundMinimapHighlight:SetBlendMode("ADD")
    end
    frame.QFXRoundMinimapHighlight:ClearAllPoints()
    frame.QFXRoundMinimapHighlight:SetPoint("CENTER", frame, "CENTER", 0, 0)
    frame.QFXRoundMinimapHighlight:SetSize(math.max(28, size - 14), math.max(28, size - 14))
end

function QMT:ApplyNativeControlSkin()
    -- Do not force action-button square borders onto native minimap controls.
    -- Queue eye: prefer Blizzard's own round frame. Difficulty badge: use the same
    -- LibDBIcon-style round minimap frame as a fallback because QFX draws the text itself.
    -- The border style is intentionally unused here: both calls hide any leftover
    -- QFX round border, so computing the external skin color first would be wasted work.
    for _, q in ipairs(self.GetNativeQueueFrames and self:GetNativeQueueFrames() or {}) do
        -- Queue eye stays as a pure eye glyph in the lower-right corner; do not add
        -- a QFX round button frame around it.
        ApplyRoundMinimapButtonBorder(q, nil, false, false)
    end

    local diff = self.statFrames and self.statFrames.difficulty
    if diff then
        ApplyRoundMinimapButtonBorder(diff, nil, false, false)
    end
end

local function NormaliseBorderStyle(style)
    if type(style) ~= "table" then return nil end
    local edgeFile = style.edgeFile or defaultSquareBorderEdge
    local edgeSize = tonumber(style.edgeSize or style.borderSize or (QMT.db and QMT.db.minimap and QMT.db.minimap.borderSize) or 1) or 1
    local r, g, b, a
    if type(style.color) == "table" then
        r, g, b, a = style.color[1], style.color[2], style.color[3], style.color[4]
    else
        r, g, b, a = style.r, style.g, style.b, style.a
    end
    r = Clamp(tonumber(r) or 0, 0, 1)
    g = Clamp(tonumber(g) or 0, 0, 1)
    b = Clamp(tonumber(b) or 0, 0, 1)
    a = Clamp(tonumber(a) or 1, 0, 1)
    return { edgeFile = edgeFile, edgeSize = edgeSize, r = r, g = g, b = b, a = a }
end

function QMT:RegisterBorderPreset(key, label, r, g, b, a, edgeFile, edgeSize)
    if type(key) ~= "string" or key == "" then return false end
    key = key:upper()
    self.borderPresets[key] = {
        label = label or key,
        edgeFile = edgeFile or defaultSquareBorderEdge,
        edgeSize = edgeSize,
        color = {Clamp(tonumber(r) or 1, 0, 1), Clamp(tonumber(g) or 1, 0, 1), Clamp(tonumber(b) or 1, 0, 1), Clamp(tonumber(a) or 1, 0, 1)},
    }
    local exists = false
    for _, v in ipairs(self.borderPresetOrder) do if v == key then exists = true break end end
    if not exists then table.insert(self.borderPresetOrder, key) end
    return true
end

function QMT:SetBorderPreset(key, noSave)
    if type(key) ~= "string" then return false end
    key = key:upper()
    if not self.borderPresets[key] then return false end
    if noSave then
        local preset = self.borderPresets[key]
        local r, g, b, a
        if preset.classColor then r, g, b, a = GetClassBorderColor() else r, g, b, a = unpack(preset.color or {0, 0, 0, 1}) end
        self.runtimeBorderStyle = { edgeFile = preset.edgeFile or defaultSquareBorderEdge, edgeSize = preset.edgeSize, r = r, g = g, b = b, a = a }
    elseif self.db and self.db.minimap then
        self.runtimeBorderStyle = nil
        self.db.minimap.borderPreset = key
        self.db.minimap.borderEdgeFile = nil
        if key ~= "CLASS" then
            local preset = self.borderPresets[key]
            self.db.minimap.borderColor = {unpack(preset.color or {0, 0, 0, 1})}
        end
    end
    self:ApplySquareBorderStyle()
    self:RefreshBorderPresetControls()
    return true
end

function QMT:SetBorderColor(r, g, b, a, noSave, edgeFile, edgeSize)
    local style = NormaliseBorderStyle({r = r, g = g, b = b, a = a, edgeFile = edgeFile, edgeSize = edgeSize})
    if not style then return false end
    if noSave then
        self.runtimeBorderStyle = style
    elseif self.db and self.db.minimap then
        self.runtimeBorderStyle = nil
        self.db.minimap.borderPreset = "CUSTOM"
        self.db.minimap.borderColor = {style.r, style.g, style.b, style.a}
        self.db.minimap.borderEdgeFile = style.edgeFile
        if edgeSize then self.db.minimap.borderSize = style.edgeSize end
    end
    self:ApplySquareBorderStyle()
    self:RefreshBorderPresetControls()
    return true
end

function QMT:SetBorderStyle(style, noSave)
    if type(style) == "string" then return self:SetBorderPreset(style, noSave) end
    if type(style) ~= "table" then return false end
    if style.preset then return self:SetBorderPreset(style.preset, noSave) end
    local color = style.color or style
    return self:SetBorderColor(color.r or color[1], color.g or color[2], color.b or color[3], color.a or color[4], noSave, style.edgeFile, style.edgeSize or style.borderSize)
end

function QMT:GetBorderStyle()
    if self.runtimeBorderStyle then
        local s = self.runtimeBorderStyle
        return { preset = "RUNTIME", edgeFile = s.edgeFile, edgeSize = s.edgeSize, r = s.r, g = s.g, b = s.b, a = s.a }
    end

    local db = self.db and self.db.minimap or {}
    local key = db.borderPreset or "DARK"
    local preset = self.borderPresets[key]
    local edgeFile = db.borderEdgeFile or (preset and preset.edgeFile) or defaultSquareBorderEdge
    local edgeSize = tonumber(db.borderSize) or 1
    local r, g, b, a

    local er, eg, eb, ea = nil
    if key == "AUTO_SKIN" or key == "ELVUI" or key == "NDUI" or key == "DARKMODE" then
        er, eg, eb, ea = GetQFXExternalBorderColor(key)
    end
    if er then
        r, g, b, a = er, eg, eb, ea
    elseif preset and preset.classColor then
        r, g, b, a = GetClassBorderColor()
    elseif preset and preset.color then
        r, g, b, a = unpack(preset.color)
    elseif type(db.borderColor) == "table" then
        r, g, b, a = db.borderColor[1], db.borderColor[2], db.borderColor[3], db.borderColor[4]
    else
        r, g, b, a = 0, 0, 0, 1
    end

    r = Clamp(tonumber(r) or 0, 0, 1)
    g = Clamp(tonumber(g) or 0, 0, 1)
    b = Clamp(tonumber(b) or 0, 0, 1)
    a = Clamp(tonumber(a) or 1, 0, 1)
    return { preset = key, edgeFile = edgeFile, edgeSize = edgeSize, r = r, g = g, b = b, a = a }
end

QMT.GetMinimapBorderStyle = QMT.GetBorderStyle
QMT.SetMinimapBorderStyle = QMT.SetBorderStyle

function QMT:EnsureSquareBorderLines()
    if not self.squareBorder then return end
    if self.squareBorderLines then return end
    self.squareBorderLines = {
        top = self.squareBorder:CreateTexture(nil, "BORDER"),
        bottom = self.squareBorder:CreateTexture(nil, "BORDER"),
        left = self.squareBorder:CreateTexture(nil, "BORDER"),
        right = self.squareBorder:CreateTexture(nil, "BORDER"),
    }
end

function QMT:ApplySquareBorderStyle()
    if not self.squareBorder or not self.db or not self.db.minimap then return end
    local db = self.db.minimap
    if db.borderEnabled == false then
        if self.topBar and self.topBar:IsShown() then self:RefreshTopBarStyle() end
        self.squareBorderStyleState = nil
        self.squareBorder:Hide()
        if self.squareBorderLines then
            for _, tex in pairs(self.squareBorderLines) do tex:Hide() end
        end
        return
    end
    local style = self:GetBorderStyle()
    local edgeSize = Clamp(tonumber(style.edgeSize or db.borderSize) or 1, 1, 12)
    local r, g, b, a = style.r or 0, style.g or 0, style.b or 0, style.a or 1
    local state = self.squareBorderStyleState
    if state and self.squareBorderLines and state.preset == style.preset
        and state.edgeFile == style.edgeFile and state.edgeSize == edgeSize
        and state.r == r and state.g == g and state.b == b and state.a == a then
        return
    end
    if self.topBar and self.topBar:IsShown() then self:RefreshTopBarStyle() end
    local newState = {
        preset = style.preset, edgeFile = style.edgeFile, edgeSize = edgeSize,
        r = r, g = g, b = b, a = a,
    }

    -- Do not rely on Backdrop edge tinting for the visible border. Some edge
    -- textures are dark/pre-colored, so SetBackdropBorderColor can appear to do
    -- nothing. Solid line textures are always tintable and refresh immediately.
    if self.squareBorder.SetBackdrop then self.squareBorder:SetBackdrop(nil) end
    self:UpdateSquareBorderPosition(edgeSize)
    self:EnsureSquareBorderLines()
    local lines = self.squareBorderLines
    if not lines then return end

    lines.top:ClearAllPoints()
    lines.top:SetPoint("TOPLEFT", self.squareBorder, "TOPLEFT", 0, 0)
    lines.top:SetPoint("TOPRIGHT", self.squareBorder, "TOPRIGHT", 0, 0)
    lines.top:SetHeight(edgeSize)

    lines.bottom:ClearAllPoints()
    lines.bottom:SetPoint("BOTTOMLEFT", self.squareBorder, "BOTTOMLEFT", 0, 0)
    lines.bottom:SetPoint("BOTTOMRIGHT", self.squareBorder, "BOTTOMRIGHT", 0, 0)
    lines.bottom:SetHeight(edgeSize)

    lines.left:ClearAllPoints()
    lines.left:SetPoint("TOPLEFT", self.squareBorder, "TOPLEFT", 0, -edgeSize)
    lines.left:SetPoint("BOTTOMLEFT", self.squareBorder, "BOTTOMLEFT", 0, edgeSize)
    lines.left:SetWidth(edgeSize)

    lines.right:ClearAllPoints()
    lines.right:SetPoint("TOPRIGHT", self.squareBorder, "TOPRIGHT", 0, -edgeSize)
    lines.right:SetPoint("BOTTOMRIGHT", self.squareBorder, "BOTTOMRIGHT", 0, edgeSize)
    lines.right:SetWidth(edgeSize)

    for _, tex in pairs(lines) do
        tex:SetColorTexture(style.r or 0, style.g or 0, style.b or 0, style.a or 1)
        tex:Show()
        if (style.preset == "DARKMODE" or style.preset == "AUTO_SKIN") and _G.DarkMode and type(_G.DarkMode.UpdateColor) == "function" then
            pcall(_G.DarkMode.UpdateColor, _G.DarkMode, tex, "ui")
        end
    end
    self.squareBorder:SetShown(db.enabled and db.square and db.borderEnabled ~= false)
    RegisterQFXSkinTarget(self.squareBorder, "MinimapBorder")
    if self.ApplyNativeControlSkin then self:ApplyNativeControlSkin() end
    self.squareBorderStyleState = newState
end

function QMT:GetBorderPresetLabel(key)
    key = key or (self.db and self.db.minimap and self.db.minimap.borderPreset) or "DARK"
    local preset = self.borderPresets and self.borderPresets[key]
    if preset and preset.label then return preset.label end
    if key == "CUSTOM" or key == "RUNTIME" then return L.BORDER_CUSTOM end
    return tostring(key or "")
end

function QMT:RefreshBorderPresetControls()
    local f = self.optionsFrame
    if not f then return end
    local key = self.db and self.db.minimap and self.db.minimap.borderPreset or "DARK"
    if self.runtimeBorderStyle then key = "RUNTIME" end
    if f.borderPresetDropdown then
        f.borderPresetDropdown:SetText(self:GetBorderPresetLabel(key))
    end
end


-- ############################################################
function QMT:ApplyMinimapSettings()
    if InCombatLockdown and InCombatLockdown() then
        self.pendingMinimapSettings = true
        return
    end
    self.pendingMinimapSettings = nil
    local db = self.db.minimap
    if not Minimap or not MinimapCluster then return end
    self:CaptureOriginalMinimapState()

    if not self.capturedMinimapShape then
        self.originalGetMinimapShape = _G.GetMinimapShape
        self.capturedMinimapShape = true
    end

    -- 自动贴近屏幕边缘：作为默认行为固定开启，不再放到设置界面里。
    db.unclamp = true

    if db.enabled then
        local scale = Clamp(db.scale, 0.50, 2.00)
        db.scale = scale
        -- Direct top-right anchoring works best when the real Minimap frame is scaled.
        -- Scaling only MinimapCluster can appear capped around 1.0 on some UI layouts.
        MinimapCluster:SetScale(1)
        if Minimap.SetScale then Minimap:SetScale(scale) end
        MinimapCluster:SetClampedToScreen(false)
        SafeCall(Minimap.SetClampedToScreen, Minimap, false)

        if db.square then
            _G.GetMinimapShape = function() return "SQUARE" end
            SafeCall(Minimap.SetMaskTexture, Minimap, "Interface\\Buttons\\WHITE8X8")
            self:SetRoundMinimapArtHidden(true)
            self:SetNativeMinimapControlsHidden(true)
        else
            _G.GetMinimapShape = self.originalGetMinimapShape or function() return "ROUND" end
            SafeCall(Minimap.SetMaskTexture, Minimap, "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
            self:SetRoundMinimapArtHidden(false)
            self:SetNativeMinimapControlsHidden(false)
        end
    else
        _G.GetMinimapShape = self.originalGetMinimapShape
        self:SetRoundMinimapArtHidden(false)
        self:SetNativeMinimapControlsHidden(false)
        self:RestoreOriginalMinimapState()
    end

    if not self.squareBorder then
        self.squareBorder = CreateFrame("Frame", "QFXMinimapToolsSquareBorder", Minimap, BackdropTemplateMixin and "BackdropTemplate")
        self:UpdateSquareBorderPosition()
        self.squareBorder:SetBackdrop({
            edgeFile = defaultSquareBorderEdge,
            edgeSize = db.borderSize or 1,
        })
        self.squareBorder:SetBackdropBorderColor(0, 0, 0, 1)
    end
    self:UpdateTopBar()
    self:ApplySquareBorderStyle()
    self.squareBorder:SetShown(db.enabled and db.square and db.borderEnabled ~= false)
    self:ApplyMinimapMoveMode()
    if db.enabled then
        if db.autoSnap then self:ApplySmartTopRightSnap(false, true) else self:ApplyManualMinimapPosition(false, true) end
    end
    -- Apply settings and repair Edit Mode's native anchors in the same pass.
    self:RefreshMinimapAttachedElements(true, true, true)

    if AddonCompartmentFrame then
        if not self.compartmentHooked then
            AddonCompartmentFrame:HookScript("OnShow", function(frame)
                local minimapDB = QMT.db and QMT.db.minimap
                if minimapDB and minimapDB.enabled and (minimapDB.hideCompartment or QMT:ShouldCleanSquareMinimap()) then frame:Hide() end
            end)
            self.compartmentHooked = true
        end
        if db.enabled then
            if db.hideCompartment or self:ShouldCleanSquareMinimap() then AddonCompartmentFrame:Hide() else AddonCompartmentFrame:Show() end
        end
    end

    -- Camelot anchors DielFrame to MinimapContainer, not Minimap, so it does not
    -- follow the per-frame minimap scale and would float inside a scaled map.
    if db.enabled and QMT.IsForever and QMT:IsForever()
        and MinimapCluster and MinimapCluster.DielFrame then
        MinimapCluster.DielFrame:Hide()
    end

    self:RefreshOutdoorFlightWatcher()
    self:UpdateOutdoorFlightCenterState(true)
end

-- ############################################################
-- Text displays
-- ############################################################

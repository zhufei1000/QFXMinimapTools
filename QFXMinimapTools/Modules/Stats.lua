local ADDON_NAME, QMT = ...
QMT = QMT or {}
_G.QFXMinimapTools = QMT

local L = setmetatable({}, { __index = function(_, key) return QMT.L and QMT.L[key] end })
local SafeCall = QMT.SafeCall
local AccentHex = QMT.AccentHex
local DisplayAccentHex = QMT.DisplayAccentHex
local ColorText = QMT.ColorText
local ResolveFontPath = QMT.ResolveFontPath
local ApplyFontStringFont = QMT.ApplyFontStringFont

local statDefaults = {
    -- Current compact layout: location stays at the top, time stays centered at
    -- the bottom, and FPS/MS, coordinates, and phase live in the outer utility row.
    location = {point = "TOP", rel = "TOP", x = 0, y = -3},
    difficulty = {point = "TOPLEFT", rel = "TOPLEFT", x = 3, y = -3},
    time = {point = "BOTTOM", rel = "BOTTOM", x = 0, y = 3},
    system = {point = "BOTTOMLEFT", rel = "BOTTOMLEFT", x = 3, y = 3},
    coordinates = {point = "BOTTOMRIGHT", rel = "BOTTOMRIGHT", x = -3, y = 3},
}

local statUpdateOrder = {"location", "difficulty", "time"}

local function JustifyFromPoint(point)
    if point and point:find("LEFT") then return "LEFT" end
    if point and point:find("RIGHT") then return "RIGHT" end
    return "CENTER"
end

function QMT:CreateStatFrame(key)
    if self.statFrames and self.statFrames[key] then return self.statFrames[key] end
    self.statFrames = self.statFrames or {}
    local info = statDefaults[key]
    local frame = CreateFrame("Frame", "QFXMinimapTools_" .. key, Minimap or UIParent)
    local locationMap = key == "location" and Minimap
    if not locationMap then
        frame:SetFrameStrata("HIGH")
        if Minimap and Minimap.GetFrameLevel and frame.SetFrameLevel then
            frame:SetFrameLevel((Minimap:GetFrameLevel() or 0) + 25)
        end
    end
    frame:SetSize(40, 14)
    frame:Hide()
    -- Native minimap indicators draw on the map itself, below child frames.
    frame.Text = (locationMap or frame):CreateFontString(nil, locationMap and "BACKGROUND" or "OVERLAY", "GameFontHighlightSmall")
    if locationMap then
        frame.Text:Hide()
        frame:SetScript("OnShow", function(owner) owner.Text:Show() end)
        frame:SetScript("OnHide", function(owner) owner.Text:Hide() end)
    end
    frame.Text:SetPoint(info.point, frame, info.point, 0, 0)
    frame.Text:SetJustifyH(JustifyFromPoint(info.point))
    frame.Text:SetWordWrap(false)
    if key == "time" then
        frame.CalendarBang = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        -- FontString must have a font before SetText(), otherwise BugSack reports
        -- "FontString:SetText(): Font not set" and the taint points at this addon.
        frame.CalendarBang:SetText("!")
        frame.CalendarBang:SetTextColor(1, 0.82, 0.1, 1)
        frame.CalendarBang:SetPoint("LEFT", frame.Text, "RIGHT", 3, 0)
        frame.CalendarBang:Hide()
    end
    frame:EnableMouse(key ~= "location")
    frame:SetScript("OnEnter", function(self)
        if key == "system" then
            QMT:ShowSystemTooltip(self)
        elseif key == "coordinates" or key == "time" then
            GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
            if key == "coordinates" then
                GameTooltip:AddLine(L.COPY_COORDS)
            elseif key == "time" then
                GameTooltip:AddLine(L.CLOCK_TITLE)
                GameTooltip:AddLine(L.CALENDAR_OPEN_RIGHT, 1, 1, 1, true)
                if QMT:HasCalendarNotification() then GameTooltip:AddLine(L.CALENDAR_PENDING, 1, 0.82, 0.1, true) end
            end
            GameTooltip:Show()
        end
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
    frame:SetScript("OnMouseDown", function(_, button)
        if key == "time" then
            if button == "RightButton" and ToggleCalendar then
                ToggleCalendar()
            end
        elseif key == "coordinates" and button == "LeftButton" then
            QMT:ShowCopyCoordinatesPopup()
        end
    end)
    self.statFrames[key] = frame
    return frame
end

function QMT:ApplyTextStyle(frame, point)
    local d = self.db.display
    local font = ResolveFontPath(d.font)
    local fontSize = tonumber(d.fontSize) or 12
    local outline = d.outline or "OUTLINE"
    local shadow = d.shadow and true or false
    if frame.__qfxTextStylePoint == point and frame.__qfxTextStyleSource == d.font
        and frame.__qfxTextStyleFont == font and frame.__qfxTextStyleSize == fontSize
        and frame.__qfxTextStyleOutline == outline and frame.__qfxTextStyleShadow == shadow then
        return
    end
    frame.__qfxTextStylePoint = point
    frame.__qfxTextStyleSource = d.font
    frame.__qfxTextStyleFont = font
    frame.__qfxTextStyleSize = fontSize
    frame.__qfxTextStyleOutline = outline
    frame.__qfxTextStyleShadow = shadow
    frame.__qfxTextW, frame.__qfxTextH = nil, nil
    frame.__qfxStatW, frame.__qfxStatH = nil, nil
    frame.__qfxTimeLayoutState = nil
    font = ApplyFontStringFont(frame.Text, font, fontSize, outline)
    frame.Text:SetTextColor(1, 1, 1, 1)
    if d.shadow then
        frame.Text:SetShadowColor(0, 0, 0, 1)
        frame.Text:SetShadowOffset(1, -1)
    else
        frame.Text:SetShadowOffset(0, 0)
    end
    frame.Text:ClearAllPoints()
    frame.Text:SetPoint(point, frame, point, 0, 0)
    frame.Text:SetJustifyH(JustifyFromPoint(point))
    if frame.CalendarBang then
        ApplyFontStringFont(frame.CalendarBang, font, fontSize, outline)
        frame.CalendarBang:SetTextColor(1, 0.82, 0.1, 1)
        if d.shadow then
            frame.CalendarBang:SetShadowColor(0, 0, 0, 1)
            frame.CalendarBang:SetShadowOffset(1, -1)
        else
            frame.CalendarBang:SetShadowOffset(0, 0)
        end
    end
end

function QMT:PlaceStatFrame(key)
    local frame = self:CreateStatFrame(key)
    local info = statDefaults[key]
    local x, y = info.x, info.y
    frame:ClearAllPoints()
    local bar = self.topBar
    if bar and bar:IsShown() and (key == "location" or key == "difficulty") then
        if key == "location" then
            if not frame.topBar then
                frame.Text:SetParent(bar)
                frame.Text:SetDrawLayer("OVERLAY")
            end
            frame.topBar = bar
            frame:SetPoint("CENTER", bar, "CENTER")
            self:ApplyTextStyle(frame, "CENTER")
            self:UpdateTopBarTitleWidth()
        else
            frame.topBar = bar
            frame:SetPoint("RIGHT", bar, "RIGHT", -bar.padding / frame:GetScale(), 0)
            self:ApplyTextStyle(frame, "CENTER")
        end
        return
    end
    if frame.topBar then
        if key == "location" then
            frame.Text:SetParent(Minimap)
            frame.Text:SetDrawLayer("BACKGROUND")
            frame.Text:SetWidth(0)
            frame.topBarTextWidth = nil
        else
            frame:SetScale(1)
        end
        frame.topBar = nil
    end
    frame:SetPoint(info.point, Minimap, info.rel, x, y)
    if key == "difficulty" then
        self:ApplyTextStyle(frame, "CENTER")
        frame.Text:ClearAllPoints()
        frame.Text:SetPoint("CENTER", frame, "CENTER", 0, 0)
        frame.Text:SetJustifyH("CENTER")
    else
        self:ApplyTextStyle(frame, info.point)
    end
end

local function ZoneColourHex()
    local pvpType = C_PvP and C_PvP.GetZonePVPInfo and C_PvP.GetZonePVPInfo()
    if pvpType == "friendly" then return "ff33dd44" end
    if pvpType == "sanctuary" then return "ff3aaee8" end
    if pvpType == "hostile" or pvpType == "arena" or pvpType == "combat" then return "ffff3333" end
    if pvpType == "contested" then return "ffffdd33" end
    return AccentHex()
end

function QMT:GetLocationText()
    local zone = ""
    if self.db.display.showSubZone and GetSubZoneText then
        zone = GetSubZoneText() or ""
    end
    if zone == "" and GetZoneText then zone = GetZoneText() or "" end
    return ColorText(zone, ZoneColourHex())
end

function QMT:GetCoordinatesText()
    if not C_Map or not C_Map.GetBestMapForUnit or not C_Map.GetPlayerMapPosition then return "" end
    local mapID = C_Map.GetBestMapForUnit("player")
    if not mapID then return "" end
    local pos = C_Map.GetPlayerMapPosition(mapID, "player")
    if not pos or not pos.GetXY then return "" end
    local x, y = pos:GetXY()
    if not x or not y then return "" end
    local decimals = tonumber(self.db.display.coordsDecimals) or 1
    local fmt = decimals == 0 and "%.0f, %.0f" or (decimals == 2 and "%.2f, %.2f" or "%.1f, %.1f")
    return ColorText(string.format(fmt, x * 100, y * 100), AccentHex())
end

function QMT:GetTimeCoordinatesText()
    local d = self.db.display
    local hasTime = d.time == true
    -- When the utility glass row is active, coordinates have their own centered
    -- glass frame below the minimap. Keep the in-map bottom text as time-only to
    -- avoid duplicated coordinate text. If the utility row is not active, keep the
    -- old combined time + coordinates fallback.
    local utilityCoords = self.ShouldUseUtilityRow and self:ShouldUseUtilityRow()
    local hasCoords = d.coordinates == true and not utilityCoords
    if not hasTime and not hasCoords then return "" end

    local time = hasTime and self:GetTimeText() or nil
    local coords = hasCoords and self:GetCoordinatesText() or nil
    if coords == "" then coords = nil end
    if time and coords then
        return time .. ColorText(" | ", DisplayAccentHex()) .. coords
    end
    return time or coords or ""
end


local calendarInviteTextureKeys = {
    "CalendarInvitesTexture",
    "CalendarInvitesGlow",
    "CalendarInviteTexture",
    "CalendarInviteGlow",
    "InvitesTexture",
    "InvitesGlow",
    "InviteTexture",
    "InviteGlow",
    "flashInviteTexture",
    "FlashInviteTexture",
    "calendarInviteTexture",
    "calendarInviteGlow",
}

local function AddCalendarSignalCandidate(list, seen, obj)
    if obj and obj.IsShown and not seen[obj] then
        seen[obj] = true
        list[#list + 1] = obj
    end
end

-- The candidate objects are Blizzard frames that live for the whole session.
-- Cache them instead of rebuilding and deduplicating the list on every clock
-- update. Rebuild only if the owning GameTime frame is replaced.
local calendarSignalCandidates, calendarSignalFrame, calendarSignalTexture
local function GetCalendarSignalCandidates()
    local frame = _G.GameTimeFrame
    local texture = _G.GameTimeCalendarInvitesTexture
    if calendarSignalCandidates and calendarSignalFrame == frame and calendarSignalTexture == texture then
        return calendarSignalCandidates
    end
    local list, seen = {}, {}
    AddCalendarSignalCandidate(list, seen, texture)
    AddCalendarSignalCandidate(list, seen, _G.GameTimeCalendarInvitesGlow)
    AddCalendarSignalCandidate(list, seen, _G.GameTimeFrameCalendarInvitesTexture)
    AddCalendarSignalCandidate(list, seen, _G.GameTimeFrameCalendarInvitesGlow)
    if frame then
        for _, key in ipairs(calendarInviteTextureKeys) do
            AddCalendarSignalCandidate(list, seen, frame[key])
        end
    end
    calendarSignalCandidates, calendarSignalFrame, calendarSignalTexture = list, frame, texture
    return list
end

function QMT:InvalidateCalendarSignalCache()
    calendarSignalCandidates, calendarSignalFrame, calendarSignalTexture = nil, nil, nil
end

function QMT:GetNativeCalendarInviteSignal()
    -- Prefer the actual pending-invite count. Texture visibility is only a
    -- presentation detail and can be cleared independently by Blizzard UI.
    if C_Calendar and C_Calendar.GetNumPendingInvites then
        local count = SafeCall(C_Calendar.GetNumPendingInvites)
        if type(count) == "number" then return count > 0, 1 end
    end

    for _, obj in ipairs(GetCalendarSignalCandidates()) do
        if SafeCall(obj.IsShown, obj) then
            local a = 1
            if obj.GetAlpha then
                local gotAlpha = SafeCall(obj.GetAlpha, obj)
                if type(gotAlpha) == "number" then a = gotAlpha end
            end
            if a > 0.02 then return true, a end
        end
    end
    return false, 1
end

function QMT:HasCalendarNotification()
    local frame = self.statFrames and self.statFrames.time
    local bang = frame and frame.CalendarBang
    return bang and bang.IsShown and bang:IsShown() or false
end

function QMT:UpdateCalendarNotificationIndicator()
    local frame = self.statFrames and self.statFrames.time
    local bang = frame and frame.CalendarBang
    if not bang then return false end

    local shown, alpha = self:GetNativeCalendarInviteSignal()
    local alphaBucket = math.floor((alpha or 1) * 10)
    if bang.__qfxBangShown ~= shown or bang.__qfxBangAlpha ~= alphaBucket then
        bang.__qfxBangShown = shown
        bang.__qfxBangAlpha = alphaBucket
        if shown then
            bang:SetText("!")
            bang:SetAlpha(alpha or 1)
            bang:Show()
        else
            bang:Hide()
        end
    end
    return shown and true or false
end

function QMT:GetTimeText()
    local h, m
    if self.db.display.useRealmTime and GetGameTime then
        h, m = GetGameTime()
    elseif date then
        h, m = tonumber(date("%H")), tonumber(date("%M"))
    else
        h, m = 0, 0
    end
    h, m = h or 0, m or 0
    if self.db.display.use12Hour then
        local suffix = h >= 12 and "PM" or "AM"
        local hh = h % 12
        if hh == 0 then hh = 12 end
        return string.format("%02d:%02d %s", hh, m, ColorText(suffix, AccentHex()))
    end
    return string.format("%02d:%02d", h, m)
end

function QMT:GetSystemText()
    local fps = math.floor((GetFramerate and GetFramerate() or 0) + 0.5)
    local down, up, home, world = 0, 0, 0, 0
    if GetNetStats then down, up, home, world = GetNetStats() end
    local accent = DisplayAccentHex()
    local text = self.db.display.systemString or "%fps | %home"
    -- The default format is used by almost everyone. Formatting it directly
    -- avoids five gsub passes and a temporary replacement table every 5s.
    if text == "%fps | %home" then
        return tostring(fps) .. ColorText(" FPS", accent)
            .. " | " .. tostring(math.floor(home or 0)) .. ColorText(" MS", accent)
    end
    text = text:gsub("%%fps", tostring(fps) .. ColorText(" FPS", accent))
    text = text:gsub("%%home", tostring(math.floor(home or 0)) .. ColorText(" MS", accent))
    text = text:gsub("%%world", tostring(math.floor(world or 0)) .. ColorText(" MS", accent))
    text = text:gsub("%%down", tostring(math.floor(down or 0)))
    text = text:gsub("%%up", tostring(math.floor(up or 0)))
    return text
end

local function QFXExtractPhaseIDFromGUID(guid)
    if issecretvalue and issecretvalue(guid) then return nil end
    if not guid or type(guid) ~= "string" or guid == "" then return nil end

    -- Retail creature-style GUID fields:
    -- Creature-0-server-instance-zoneUID-npcID-spawnUID
    local guidType, _, _, _, zoneUID = strsplit("-", guid)
    if guidType == "Creature" or guidType == "Vehicle" or guidType == "GameObject" then
        local id = tonumber(zoneUID)
        if id and id > 0 and id < 100000000 then
            return math.floor(id)
        end
    end
    return nil
end

function QMT:ClearPhaseCache()
    self.lastPhaseID = nil
    self.phaseUnitCache = nil
end

function QMT:TryCachePhaseIDFromUnit(unit)
    if not unit or not UnitExists or not UnitExists(unit) then return nil end
    -- Restricted identities cannot be parsed, compared or cached as phase IDs.
    if C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret and C_Secrets.ShouldUnitIdentityBeSecret(unit) then return nil end
    local guid = UnitGUID and UnitGUID(unit)
    if issecretvalue and issecretvalue(guid) then return nil end
    if not guid then return nil end

    local cache = self.phaseUnitCache
    if not cache then
        cache = {}
        self.phaseUnitCache = cache
    end
    local entry = cache[unit]
    if entry and entry.guid == guid then
        if entry.phaseID then
            self.lastPhaseID = entry.phaseID
            return entry.phaseID
        end
        return nil
    end

    local phaseID = QFXExtractPhaseIDFromGUID(guid)
    cache[unit] = { guid = guid, phaseID = phaseID }
    if phaseID then
        self.lastPhaseID = phaseID
        return phaseID
    end
    return nil
end

local QFX_PHASE_UNITS = {"mouseover", "target"}

function QMT:DetectPhaseID(preferredUnit)
    if preferredUnit then
        local preferredPhaseID = self:TryCachePhaseIDFromUnit(preferredUnit)
        if preferredPhaseID then return preferredPhaseID end
    end

    for i = 1, #QFX_PHASE_UNITS do
        local phaseID = self:TryCachePhaseIDFromUnit(QFX_PHASE_UNITS[i])
        if phaseID then return phaseID end
    end

    return self.lastPhaseID
end

function QMT:GetPhaseIDText()
    -- Retail shard IDs are not exposed on WoW Forever; the client uses its own
    -- layer system and the GUID server/spawn fields are obfuscated.
    if QMT.IsForever and QMT:IsForever() then return "" end
    local phaseID = self:DetectPhaseID()
    local prefix = L.SHARD_PREFIX
    if not phaseID then
        return prefix .. ColorText("--", AccentHex())
    end
    return prefix .. ColorText(tostring(phaseID), AccentHex())
end

function QMT:GetDifficultyText()
    local _, _, diffID, _, maxPlayers, _, _, _, currentPlayers = GetInstanceInfo()
    if not diffID or diffID == 0 then return "" end
    local accent = AccentHex()
    local count = currentPlayers or maxPlayers or ""
    if diffID == 1 or diffID == 3 or diffID == 4 or diffID == 9 or diffID == 14 then
        return tostring(count) .. ColorText("N", accent)
    elseif diffID == 2 or diffID == 5 or diffID == 6 or diffID == 15 then
        return tostring(count) .. ColorText("H", accent)
    elseif diffID == 16 or diffID == 23 then
        return tostring(maxPlayers or "") .. ColorText("M", accent)
    elseif diffID == 8 then
        local level = ""
        if C_ChallengeMode and C_ChallengeMode.GetActiveKeystoneInfo then
            level = select(1, C_ChallengeMode.GetActiveKeystoneInfo()) or ""
        end
        return ColorText("M+", accent) .. tostring(level)
    elseif diffID == 7 or diffID == 17 then
        return tostring(maxPlayers or "") .. ColorText("LFR", accent)
    elseif diffID == 24 or diffID == 33 then
        return tostring(maxPlayers or "") .. ColorText("TW", accent)
    elseif diffID == 205 then
        return tostring(maxPlayers or "") .. ColorText("F", accent)
    elseif diffID == 208 then
        return ColorText("T", accent)
    end
    return ColorText(tostring(diffID), accent)
end

function QMT:ShowCopyCoordinatesPopup()
    local coords = self:GetCoordinatesText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if coords == "" then return end
    StaticPopupDialogs["QFX_MINIMAP_COORDS"] = {
        text = L.CURRENT_COORDS,
        button1 = OKAY or "OK",
        hasEditBox = true,
        editBoxWidth = 220,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
        OnShow = function(self)
            self.EditBox:SetText(coords)
            self.EditBox:SetFocus()
            self.EditBox:HighlightText()
        end,
    }
    StaticPopup_Show("QFX_MINIMAP_COORDS")
end

function QMT:UpdateOneStat(key)
    if not self.statFrames then return end
    local frame = self.statFrames[key]
    if not frame then return end
    local d = self.db.display
    -- Resolve this once per stat instead of repeatedly walking the minimap /
    -- flight state for the same value.
    local utilityRow = self.ShouldUseUtilityRow and self:ShouldUseUtilityRow() or false
    local enabled = d[key] == true
    if key == "time" then
        if utilityRow then
            enabled = d.time == true
        else
            enabled = d.time == true or d.coordinates == true
        end
    end
    if key == "system" and utilityRow then
        enabled = false
    elseif key == "coordinates" and (d.time or utilityRow) then
        enabled = false
    elseif key == "difficulty" and self.HasNativeDifficultyFrame and self:HasNativeDifficultyFrame() then
        -- Only hide the text when a real native badge exists. Camelot removes
        -- MinimapCluster.InstanceDifficulty, so Forever falls through to text.
        enabled = false
    end
    if self:IsOutdoorFlightCenterActive() and key ~= "location" then
        enabled = false
    end
    local text = ""
    -- Only build text for a stat that can actually be shown. This avoids a
    -- C_Map coordinate lookup while the utility row owns coordinates, and a
    -- GetInstanceInfo call on every roster update when Blizzard's own
    -- difficulty badge is in use.
    if enabled then
        if key == "location" and d.location then text = self:GetLocationText()
        elseif key == "coordinates" and d.coordinates then text = self:GetCoordinatesText()
        elseif key == "time" and (d.time or d.coordinates) then text = self:GetTimeCoordinatesText()
        elseif key == "system" and d.system then text = self:GetSystemText()
        elseif key == "difficulty" and d.difficulty then text = self:GetDifficultyText() end
    end
    if frame.__qfxStatText ~= text then
        frame.Text:SetText(text)
        frame.__qfxStatText = text
        frame.__qfxTextW, frame.__qfxTextH = nil, nil
    end
    local textW = frame.__qfxTextW
    if not textW then
        textW = frame.Text:GetStringWidth() or 0
        frame.__qfxTextW = textW
    end
    local textH = frame.__qfxTextH
    if not textH then
        textH = frame.Text:GetStringHeight() or 0
        frame.__qfxTextH = textH
    end
    if key == "difficulty" then
        local w = math.max(24, textW + 8)
        if frame.topBar then
            local scale = math.min(1, self:GetTopBarSideWidth() / w)
            if frame:GetScale() ~= scale then
                frame:SetScale(scale)
                frame:ClearAllPoints()
                frame:SetPoint("RIGHT", frame.topBar, "RIGHT", -frame.topBar.padding / scale, 0)
            end
            frame.topBar.difficultyTextWidth = enabled and text ~= "" and w * scale or 0
            self:UpdateTopBarTitleWidth()
        end
        if frame.__qfxStatW ~= w or frame.__qfxStatH ~= 24 then
            frame:SetSize(w, 24)
            frame.__qfxStatW, frame.__qfxStatH = w, 24
        end
        if not frame.__qfxDiffAligned then
            frame.Text:ClearAllPoints()
            frame.Text:SetPoint("CENTER", frame, "CENTER", 0, 0)
            frame.Text:SetJustifyH("CENTER")
            frame.__qfxDiffAligned = true
        end
    elseif key == "time" then
        local bangVisible = self:UpdateCalendarNotificationIndicator()
        local bangW, gap = 0, 0
        if bangVisible and frame.CalendarBang then
            bangW = frame.CalendarBang:GetStringWidth() or 0
            gap = 3
        end
        local timeState = frame.__qfxTimeLayoutState
        if not timeState or timeState.visible ~= bangVisible
            or timeState.textW ~= textW or timeState.bangW ~= bangW then
            frame.__qfxTimeLayoutState = {visible = bangVisible, textW = textW, bangW = bangW}
            frame:SetSize(math.max(10, textW + bangW + gap), math.max(10, textH))
            frame.Text:ClearAllPoints()
            frame.Text:SetPoint("CENTER", frame, "CENTER", -((bangW + gap) * 0.5), 0)
            frame.Text:SetJustifyH("CENTER")
            if bangVisible and frame.CalendarBang then
                frame.CalendarBang:ClearAllPoints()
                frame.CalendarBang:SetPoint("LEFT", frame.Text, "RIGHT", gap, 0)
            end
        end
    else
        local w = math.max(10, textW)
        local h = math.max(10, textH)
        if frame.__qfxStatW ~= w or frame.__qfxStatH ~= h then
            frame:SetSize(w, h)
            frame.__qfxStatW, frame.__qfxStatH = w, h
        end
    end
    local shown = enabled and text ~= ""
    if frame.__qfxStatShown ~= shown then
        frame:SetShown(shown)
        frame.__qfxStatShown = shown
    end
end

function QMT:UpdateAllStats()
    for _, key in ipairs(statUpdateOrder) do
        local ok = pcall(self.UpdateOneStat, self, key)
        if not ok and self.statFrames and self.statFrames[key] then
            self.statFrames[key]:Hide()
        end
    end
end

function QMT:PlaceAllStatFrames()
    for _, key in ipairs(statUpdateOrder) do
        SafeCall(self.PlaceStatFrame, self, key)
    end
end

local function QFXCancelTicker(owner, key)
    local ticker = owner and owner[key]
    if ticker and ticker.Cancel then SafeCall(ticker.Cancel, ticker) end
    if owner then
        owner[key] = nil
        owner[key .. "Interval"] = nil
    end
end

function QMT:EnsureStatTicker(key, interval, callback)
    if not C_Timer or not C_Timer.NewTicker then return false end
    interval = math.max(0.1, tonumber(interval) or 1)
    local tickerKey = key .. "Ticker"
    local intervalKey = tickerKey .. "Interval"
    if self[tickerKey] and self[intervalKey] == interval then return true end
    QFXCancelTicker(self, tickerKey)
    self[tickerKey] = C_Timer.NewTicker(interval, callback)
    self[intervalKey] = interval
    return true
end

local function NeedsMinuteTicker(db)
    return db and db.display and (db.display.time or (db.minimap and db.minimap.enabled))
end

function QMT:EnsureAlignedMinuteTicker(callback)
    if not C_Timer or not C_Timer.NewTicker then return false end
    if self.timeTicker and self.timeTickerInterval == "minute-aligned" then return true end
    QFXCancelTicker(self, "timeTicker")

    if not C_Timer.NewTimer then
        return self:EnsureStatTicker("time", 60, callback)
    end

    local seconds = tonumber(date and date("%S")) or 0
    local delay = math.max(0.1, 60 - seconds + 0.05)
    self.timeTickerInterval = "minute-aligned"
    self.timeTicker = C_Timer.NewTimer(delay, function()
        callback()
        if not NeedsMinuteTicker(QMT.db) then
            QFXCancelTicker(QMT, "timeTicker")
            return
        end
        QMT.timeTicker = C_Timer.NewTicker(60, callback)
        QMT.timeTickerInterval = "minute-aligned"
    end)
    return true
end

function QMT:CancelStatTickers()
    QFXCancelTicker(self, "systemTicker")
    QFXCancelTicker(self, "timeTicker")
end

local function QFXSystemTickerCallback()
    local cfg = QMT.db and QMT.db.display
    if not cfg or not cfg.system then return end
    if QMT.ShouldUseUtilityRow and QMT:ShouldUseUtilityRow() then
        SafeCall(QMT.UpdateUtilitySystemText, QMT)
    else
        SafeCall(QMT.UpdateOneStat, QMT, "system")
    end
end

local function QFXTimeTickerCallback()
    local cfg = QMT.db and QMT.db.display
    if cfg and cfg.time then SafeCall(QMT.UpdateOneStat, QMT, "time") end
    if QMT.ShouldUseUtilityRow and QMT:ShouldUseUtilityRow() then
        SafeCall(QMT.UpdateTimeStatusIcons, QMT)
    end
end

function QMT:RefreshStatUpdaterState()
    local d = self.db and self.db.display
    if not d then return end

    -- 1.0.59 independent refresh model:
    -- * FPS / latency uses a lightweight 5s ticker. It only updates that text.
    -- * Coordinates do not use a standing ticker in the bottom utility row. They
    --   update once at layout time, then while the minimap/coordinates text is hovered.
    -- * Time has its own slow minute ticker.
    -- * Phase ID is target/mouseover-event driven only.
    if not (C_Timer and C_Timer.NewTicker) then
        self:CancelStatTickers()
        return
    end

    if d.system then
        self:EnsureStatTicker("system", math.max(5, tonumber(d.systemInterval or 5) or 5), QFXSystemTickerCallback)
    else
        QFXCancelTicker(self, "systemTicker")
    end

    if NeedsMinuteTicker(self.db) then
        self:EnsureAlignedMinuteTicker(QFXTimeTickerCallback)
    else
        QFXCancelTicker(self, "timeTicker")
    end
end

function QMT:RefreshPhaseEventRegistration()
    local eventFrame = self.eventFrame
    if not eventFrame or not eventFrame.RegisterEvent or not eventFrame.UnregisterEvent then return end
    if self.phaseNameplateEventRegistered then
        eventFrame:UnregisterEvent("NAME_PLATE_UNIT_ADDED")
        self.phaseNameplateEventRegistered = false
    end
    -- Target/mouseover are registered only while the phase display is enabled,
    -- so disabling it removes the highest-frequency event source.
    local enabled = self.db and self.db.display and self.db.display.phaseID == true
        and not (QMT.IsForever and QMT:IsForever())
    if enabled and not self.phaseEventsRegistered then
        eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
        eventFrame:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
        self.phaseEventsRegistered = true
    elseif (not enabled) and self.phaseEventsRegistered then
        eventFrame:UnregisterEvent("PLAYER_TARGET_CHANGED")
        eventFrame:UnregisterEvent("UPDATE_MOUSEOVER_UNIT")
        self.phaseEventsRegistered = false
    end
end

function QMT:CreateStats()
    self:PlaceAllStatFrames()
    -- No standing OnUpdate frame. All live text refreshes are independent tickers
    -- or events: system=5s ticker, time=minute ticker, coordinates=hover only,
    -- phase=target/mouseover events.
    self:RefreshStatUpdaterState()
    self:RefreshPhaseEventRegistration()
    self:UpdateAllStats()
    if self.UpdateUtilityRow then SafeCall(self.UpdateUtilityRow, self) end
end

-- ############################################################

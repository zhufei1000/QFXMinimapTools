-- Run from the repository root: lua tests/runtime_regressions.lua
unpack = unpack or table.unpack
local Q = {}
local function noop() end
GetBuildInfo = function() return "12.1.7", "71319", "", 120107 end
for _, file in ipairs({
    "Locale.lua", "Core/Utils.lua", "Core/Compat.lua", "Core/Defaults.lua", "Modules/Minimap.lua",
    "Modules/FlightMode.lua", "Modules/Stats.lua", "Modules/ButtonBag.lua",
}) do
    assert(loadfile("QFXMinimapTools/" .. file))("QFXMinimapTools", Q)
end
Q:LoadDB()

UIParent = {}
Minimap = {
    GetCenter = function() return 100, 100 end,
    GetEffectiveScale = function() return 2 end,
}
local nearby = {
    GetParent = function() return UIParent end,
    GetCenter = function() return 620, 210 end,
    GetEffectiveScale = function() return 1 end,
}
assert(Q:IsButtonCurrentlyOnMinimap(nearby), "nearby buttons can have a different parent and scale")
nearby.GetCenter = function() return 800, 210 end
assert(not Q:IsButtonCurrentlyOnMinimap(nearby))
local secret = {}
issecretvalue = function(value) return value == secret end
nearby.GetCenter = function() return secret, secret end
assert(not Q:IsButtonCurrentlyOnMinimap(nearby))

Minimap.GetFrameStrata = function() return secret end
Minimap.GetNumPoints = function() return 0 end
MinimapCluster = { GetFrameStrata = function() return "LOW" end, GetNumPoints = Minimap.GetNumPoints }
Q:CaptureOriginalMinimapState()
assert(Q.originalMinimapState.minimap.frameStrata == nil, "skip a secret original strata")
assert(Q.originalMinimapState.cluster.frameStrata == "LOW", "retain a readable original strata")
Q.originalMinimapState = nil

local hiddenStrataButton = { GetFrameStrata = Minimap.GetFrameStrata }
local isOnMinimap, looksLikeButton = Q.IsButtonCurrentlyOnMinimap, Q.LooksLikeMinimapButton
Q.IsButtonCurrentlyOnMinimap = function() return true end
Q.LooksLikeMinimapButton = function() return true end
Q.collectedMap = {}
assert(not Q:CollectButton(hiddenStrataButton), "leave a button in place when its strata cannot be restored")
Q.IsButtonCurrentlyOnMinimap, Q.LooksLikeMinimapButton = isOnMinimap, looksLikeButton

local small = {
    GetSize = function() return 18, 20 end,
    SetSize = function(self, width, height) self.width, self.height = width, height end,
}
Q:MakeCollectedButtonEasyToMouse(small)
assert(small.width == 30 and small.height == 30)
Q.bagFrame, Q.bagPinFrame = {}, {}
local pinned = { GetParent = function() return Q.bagPinFrame end }
GetMouseFoci = function() return { pinned } end
assert(Q:IsMouseOverBag(), "pinned buttons count as part of the bag for auto-close")
GetMouseFoci = function() return {} end
assert(not Q:IsMouseOverBag())

GetProfessions = function() return nil, 2 end
GetProfessionInfo = function(index)
    assert(index == 2)
    return "Herbalism", nil, nil, nil, nil, nil, 182
end
assert(Q:RefreshGatheringProfessionCache(), "check the second primary slot even when the first is empty")

local function mockIndicator(shown)
    local frame = { shown = shown, alpha = 1, mouse = true, hooks = {} }
    function frame:IsShown() return self.shown end
    function frame:GetAlpha() return self.alpha end
    function frame:SetAlpha(alpha) self.alpha = alpha end
    function frame:IsMouseEnabled() return self.mouse end
    function frame:EnableMouse(enabled) self.mouse = enabled end
    function frame:HookScript(event, callback) self.hooks[event] = callback end
    function frame:SetShown(visible)
        if self.shown == visible then return end
        self.shown = visible
        local callback = self.hooks[visible and "OnShow" or "OnHide"]
        if callback then callback(self) end
    end
    function frame:Show() self:SetShown(true) end
    function frame:Hide() self:SetShown(false) end
    return frame
end

local nativeMail, nativeCrafting = mockIndicator(true), mockIndicator(true)
MinimapCluster = { IndicatorFrame = { MailFrame = nativeMail, CraftingOrderFrame = nativeCrafting } }
Minimap.GetRegions = noop
GameTimeFrame = mockIndicator(true)
ProfessionsCustomerOrdersFrame = mockIndicator(true)
local icons = { calendar = mockIndicator(false), mail = mockIndicator(false), crafting = mockIndicator(false) }
Q.indicatorButtons = icons
Q.CreateIndicatorButton = function(_, key) return icons[key] end
Q.ShowIndicatorIcon, Q.UpdateCalendarDate, Q.LayoutIndicatorColumn = noop, noop, noop
Q.RequestSmartTopRightSnap = noop
Q.db.display.time = false
Q.db.minimap.square = false
local pendingMail = true
HasNewMail = function() return pendingMail end
Q:ApplyMailFramePosition()
assert(Q:ShouldCleanSquareMinimap())
Q:SetNativeMinimapControlsHidden(true)
assert(icons.mail:IsShown() and nativeMail.alpha == 0 and not nativeMail.mouse,
    "replace native mail even with the clock hidden")
assert(icons.crafting:IsShown() and nativeCrafting.alpha == 0 and not nativeCrafting.mouse,
    "replace native crafting orders even with the clock hidden")
assert(icons.calendar:IsShown() and not GameTimeFrame:IsShown(), "replace native calendar with enhancements enabled")
GameTimeFrame:Show()
assert(not GameTimeFrame:IsShown(), "native calendar stays hidden when Blizzard shows it again")
assert(ProfessionsCustomerOrdersFrame.alpha == 1 and ProfessionsCustomerOrdersFrame.mouse,
    "the crafting order window is not a minimap indicator")

ProfessionsCustomerOrders_MinimapButton = mockIndicator(false)
Q:UpdateTimeStatusIcons()
assert(ProfessionsCustomerOrders_MinimapButton.alpha == 0,
    "new native indicator must be managed even when icon visibility is unchanged")
nativeCrafting:Hide()
assert(not icons.crafting:IsShown(), "an open order window must not show a crafting notification")
pendingMail = false
Q:ApplyMailFramePosition()
assert(not icons.mail:IsShown(), "a mail event must clear the replacement icon")

Q.db.minimap.enabled = false
Q:ApplyMailFramePosition()
Q:SetNativeMinimapControlsHidden(false)
assert(nativeMail.alpha == 1 and nativeMail.mouse and nativeCrafting.alpha == 1 and nativeCrafting.mouse,
    "disabling the enhancement must restore the native indicators")
assert(GameTimeFrame:IsShown() and not icons.calendar:IsShown(), "restore the native calendar on disable")
GameTimeFrame, ProfessionsCustomerOrdersFrame, ProfessionsCustomerOrders_MinimapButton, HasNewMail = nil, nil, nil, nil
Q.db.minimap.enabled, Q.db.minimap.square = true, true

local firstTick, everyMinute, iconUpdates = nil, nil, 0
local timer = { Cancel = noop }
C_Timer = {
    NewTimer = function(_, callback) firstTick = callback; return timer end,
    NewTicker = function(_, callback) everyMinute = callback; return timer end,
}
Q.db.display.time, Q.db.display.system = false, false
Q.UpdateTimeStatusIcons = function() iconUpdates = iconUpdates + 1 end
Q:RefreshStatUpdaterState()
firstTick()
assert(everyMinute, "calendar needs a repeating ticker even with the clock hidden")
everyMinute()
assert(iconUpdates == 2)
Q.db.display.system = true
Q.db.minimap.enabled = false
Q:RefreshStatUpdaterState()
assert(not Q.systemTicker, "do not poll FPS/MS while enhancements are disabled")
Q.db.minimap.enabled = true
Q:RefreshStatUpdaterState()
assert(Q.systemTicker and Q.systemTickerInterval == 5, "enhanced minimap owns the FPS/MS ticker")
Q.db.display.system = false
Q:RefreshStatUpdaterState()
assert(not Q.systemTicker)

local combat, airborne = false, false
InCombatLockdown = function() return combat end

local landingButton = mockIndicator(true)
landingButton.parent = MinimapCluster
landingButton.points = { TOPLEFT = {"TOPLEFT", MinimapCluster, "TOPLEFT", 12, -153} }
function landingButton:GetParent() return self.parent end
function landingButton:SetParent(parent) self.parent = parent end
function landingButton:GetNumPoints() return self.points.TOPLEFT and 1 or 0 end
function landingButton:GetPoint() return unpack(self.points.TOPLEFT) end
function landingButton:ClearAllPoints() self.points = {} end
function landingButton:SetPoint(point, ...) self.points[point] = {point, ...} end
function landingButton:SetLandingPageIconOffset(x, y)
    self:SetPoint("TOPLEFT", self.parent, "TOPLEFT", x, y)
end
ExpansionLandingPageMinimapButton = landingButton
local previousHook = hooksecurefunc
hooksecurefunc = function(frame, method, callback)
    local original = frame[method]
    frame[method] = function(self, ...)
        original(self, ...)
        callback(self, ...)
    end
end
Q:ApplyExpansionLandingPageButtonPosition(true)
landingButton:SetLandingPageIconOffset(12, -153)
assert(landingButton:GetParent() == Minimap and landingButton.points.BOTTOMLEFT and not landingButton.points.TOPLEFT,
    "a Blizzard icon refresh on an already-visible button must preserve the square minimap's bottom-left anchor")
combat = true
landingButton:SetLandingPageIconOffset(12, -153)
assert(Q.pendingMinimapSettings and landingButton.points.TOPLEFT, "defer repair until combat ends")
combat = false
Q:ApplyExpansionLandingPageButtonPosition(true)
assert(landingButton.points.BOTTOMLEFT and not landingButton.points.TOPLEFT)
Q.db.minimap.enabled = false
Q:ApplyExpansionLandingPageButtonPosition(true)
landingButton:SetLandingPageIconOffset(15, -150)
assert(not landingButton.points.BOTTOMLEFT and landingButton.points.TOPLEFT[4] == 15,
    "disabled enhancements must use Blizzard's position")
Q.db.minimap.enabled, Q.pendingMinimapSettings = true, nil
ExpansionLandingPageMinimapButton, hooksecurefunc = nil, previousHook

local function move(self, point)
    assert(not combat, "attempted to move a protected minimap in combat")
    self.anchor = point
end
Minimap.ClearAllPoints = noop
Minimap.SetPoint = move
Minimap.SetAlpha = noop
Minimap.SetScale = noop
Minimap.SetClampedToScreen = noop
Minimap.GetMaskTexture = function() return "originalMask" end
Minimap.SetMaskTexture = function(self, mask) self.mask = mask end
local border = mockIndicator(true)
border.alpha = .75
MinimapCluster = { SetScale = noop, SetClampedToScreen = noop, GetRegions = noop, BorderTop = border }
AddonCompartmentFrame = mockIndicator(true)
Q.nativeMinimapControlsCaptured, Q.nativeMinimapControls = nil, nil
Q.squareBorder = {
    SetShown = function(self, shown) self.shown = shown end,
    Hide = function(self) self.shown = false end,
}
for _, method in ipairs({
    "ApplyMinimapMoveMode", "ApplyQueueStatusButtonPosition",
    "ApplyMailFramePosition", "ApplyTrackingButtonPosition", "ApplyDifficultyFramePosition",
    "ApplyExpansionLandingPageButtonPosition", "UpdateUtilityRow", "ApplyNativeControlSkin",
    "RefreshOutdoorFlightWatcher", "RefreshMinimapAttachedElements", "HideOutdoorFlightMinimapControls",
}) do Q[method] = noop end
Q.ApplySmartTopRightSnap = function(_, leavingFlight)
    if leavingFlight then move(Minimap, "TOPRIGHT") end
end
Q.ShouldUseOutdoorFlightCenter = function() return airborne end
Q.db.minimap.borderEnabled = false
GetMinimapShape = nil
Q:ApplyMinimapSettings()
assert(GetMinimapShape() == "SQUARE")
assert(not border:IsShown() and not AddonCompartmentFrame:IsShown())
Q.db.minimap.hideCompartment = false
Q:ApplyMinimapSettings()
assert(AddonCompartmentFrame:IsShown() and AddonCompartmentFrame.alpha == 1)
AddonCompartmentFrame:Hide()
AddonCompartmentFrame:Show()
assert(AddonCompartmentFrame:IsShown(), "allow Blizzard to show the menu when not hidden")
Q.flightModeActive = true
Q:SetNativeMinimapControlsHidden(true)
assert(AddonCompartmentFrame.alpha == 0 and not AddonCompartmentFrame.mouse)
Q.flightModeActive = false
Q:SetNativeMinimapControlsHidden(true)
assert(AddonCompartmentFrame.alpha == 1 and AddonCompartmentFrame.mouse)
Q.db.minimap.hideCompartment = true
MinimapCluster.DielFrame = mockIndicator(true)
Q.db.minimap.square = false
Q:ApplyMinimapSettings()
assert(not MinimapCluster.DielFrame:IsShown() and not AddonCompartmentFrame:IsShown())
assert(GetMinimapShape() == "SQUARE" and Minimap.mask:find("WHITE8X8", 1, true), "ignore stale round settings")
Q.db.minimap.enabled = false
Q:ApplyMinimapSettings()
assert(border:IsShown() and border.alpha == .75, "restore original border opacity after square mode")
assert(MinimapCluster.DielFrame:IsShown(), "restore late-loaded day/night art")
assert(AddonCompartmentFrame:IsShown() and AddonCompartmentFrame.alpha == 1)
assert(Minimap.mask == "originalMask", "restore the native mask")
assert(GetMinimapShape == nil, "restore the original absence of a shape provider")

Q.db.minimap.enabled, Q.db.minimap.square = true, true
combat, airborne = true, true
Q:UpdateOutdoorFlightCenterState(true)
assert(not Q:IsOutdoorFlightCenterActive() and Q.pendingFlightApply)
combat = false
Minimap.SetPoint = function() error("simulated anchoring failure") end
assert(not pcall(Q.UpdateOutdoorFlightCenterState, Q, false))
assert(not Q:IsOutdoorFlightCenterActive(), "failed move cannot commit the flight state")
Minimap.SetPoint = move
Q:UpdateOutdoorFlightCenterState(false)
assert(Q:IsOutdoorFlightCenterActive() and Minimap.anchor == "TOP")
combat, airborne = true, false
Q:UpdateOutdoorFlightCenterState(false)
assert(Q:IsOutdoorFlightCenterActive() and Minimap.anchor == "TOP")
combat = false
Q:UpdateOutdoorFlightCenterState(false)
assert(not Q:IsOutdoorFlightCenterActive() and Minimap.anchor == "TOPRIGHT" and not Q.squareBorder.shown)

Q.db.bag.exclude = "PreviouslyExcludedMinimapButton"
Q.hasScannedButtons = true
Q.CreateBagFrames, Q.PlaceBagButton, Q.LayoutBag = noop, noop, noop
Q.bagFrame.IsShown = function() return false end
Q.ApplyAll = Q.ApplyBagSettings
local rescanned
Q.RescanButtons = function() rescanned = true end
Q:ResetDefaults()
assert(rescanned and not Q:GetExcludeTable().PreviouslyExcludedMinimapButton)
print("PASS: button collection, pinned hover, profession slots, native indicators, calendar, shape, flight recovery and reset")

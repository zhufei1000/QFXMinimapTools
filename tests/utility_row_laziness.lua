-- Run from the repository root: lua tests/utility_row_laziness.lua
local Q = {}
local noop = function() end
local methods = {}
local function object(kind, parent)
    local obj = {
        kind = kind, parent = parent, scripts = {}, children = {}, regions = {},
        shown = false, width = 10, height = 10,
    }
    setmetatable(obj, { __index = function(_, key)
        if methods[key] then return methods[key] end
        if key:match("^Set") or key:match("^Register") or key:match("^Clear")
            or key:match("^Enable") then return noop end
    end })
    if parent then
        local list = (kind == "FontString" or kind == "Texture") and parent.regions or parent.children
        list[#list + 1] = obj
    end
    return obj
end
function methods:GetWidth() return self.width end
function methods:GetHeight() return self.height end
function methods:SetSize(width, height) self.width, self.height = width, height end
function methods:SetPoint(...) self.point = { ... } end
function methods:GetPoint() return table.unpack(self.point or {}) end
function methods:GetNumPoints() return self.point and 1 or 0 end
function methods:GetFrameLevel() return self.level or 1 end
function methods:GetFrameStrata() return self.strata or "LOW" end
function methods:SetScript(event, fn) self.scripts[event] = fn end
function methods:Show() self.shown = true end
function methods:Hide() self.shown = false end
function methods:IsShown() return self.shown end
function methods:SetShown(value) self.shown = value and true or false end
function methods:CreateTexture() return object("Texture", self) end
function methods:CreateFontString() return object("FontString", self) end
function methods:SetText(text) self.text = text end
function methods:GetText() return self.text or "" end
function methods:SetTextColor() end
function methods:GetStringWidth() return #(self.text or "") * 6 end
function methods:GetStringHeight() return 12 end
function methods:SetFont(path, size) self.font, self.fontSize = path, size; return true end
function methods:GetFont() return self.font, self.fontSize, "" end

UIParent = object("Frame")
Minimap = object("Frame", UIParent)
Minimap:SetSize(198, 198)
GetLocale = function() return "enUS" end
STANDARD_TEXT_FONT = "Fonts/FRIZQT__.TTF"
function CreateFrame(kind, name, parent) return object(kind, parent or UIParent) end
local function loadAddon(file) assert(loadfile("QFXMinimapTools/" .. file))("QFXMinimapTools", Q) end
loadAddon("Locale.lua"); loadAddon("Core/Utils.lua")
Q.IsForever = function() return false end
Q.InvalidateExcludeCache = noop
loadAddon("Core/Defaults.lua"); loadAddon("Modules/Minimap.lua")
Q:LoadDB()
Q.UpdateTimeStatusIcons = noop
Q.GetUtilitySystemText = function() return "60 | 20" end
Q.GetUtilityPhaseText = function() return "123" end
local coordinateLookups = 0
Q.GetUtilityCoordinatesText = function()
    coordinateLookups = coordinateLookups + 1
    return "10, 20"
end

Q.db.minimap.enabled = true
Q.db.display.system, Q.db.display.coordinates, Q.db.display.phaseID = false, false, false
Q:UpdateUtilityRow()
assert(Q.utilityRow == nil and Q.utilityTextFrames == nil,
    "do not allocate utility widgets when all utility displays are off")

Q:UpdateUtilityRow()
assert(coordinateLookups == 0, "disabled coordinates must not query the map")
Q.db.display.system = true
Q:UpdateUtilityRow()
assert(Q.utilityTextFrames.system and not Q.utilityTextFrames.coordinates
    and not Q.utilityTextFrames.phase, "create only the enabled utility text frame")
assert(Q.utilityRow and Q.utilityRow:IsShown())

Q.db.display.coordinates = true
Q:UpdateUtilityRow()
assert(coordinateLookups == 1 and Q.utilityTextFrames.coordinates:IsShown())
Q.db.display.system, Q.db.display.coordinates = false, false
Q:UpdateUtilityRow()
assert(not Q.utilityRow:IsShown() and not Q.utilityTextFrames.system:IsShown()
    and not Q.utilityTextFrames.coordinates:IsShown(), "hide existing row widgets without recreating them")

local row, system = Q.utilityRow, Q.utilityTextFrames.system
Q.db.display.system = true
Q:UpdateUtilityRow()
assert(Q.utilityRow == row and Q.utilityTextFrames.system == system,
    "re-enabling must reuse existing utility frames")
Q.db.minimap.enabled = false
Q:UpdateUtilityRow()
assert(not Q.utilityRow:IsShown(), "disabling enhancements hides the utility row")
print("PASS: utility text frames stay lazy, reuse instances and skip disabled coordinate queries")

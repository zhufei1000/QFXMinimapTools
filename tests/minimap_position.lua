-- Run from the repository root: lua tests/minimap_position.lua
local Q, noop = {}, function() end
for _, file in ipairs({"Locale.lua", "Core/Utils.lua", "Core/Defaults.lua", "Modules/Minimap.lua"}) do
    assert(loadfile("QFXMinimapTools/" .. file))("QFXMinimapTools", Q)
end
Q.InvalidateExcludeCache = noop
Q:LoadDB()
local db = Q.db.minimap
local combat, secret = false, {}
InCombatLockdown = function() return combat end
issecretvalue = function(v) return v == secret end
local function frame(w, h, scale)
    local f = {w=w, h=h, scale=scale}
    function f:GetWidth() return self.w end
    function f:GetHeight() return self.h end
    function f:GetEffectiveScale() return self.scale end
    function f:GetCenter() return self.x, self.y end
    function f:ClearAllPoints() assert(not combat); self.point = nil end
    function f:SetPoint(point, relative, relPoint, x, y)
        assert(not combat)
        self.point, self.relative, self.relPoint, self.x, self.y = point, relative, relPoint, x, y
    end
    f.SetClampedToScreen = noop
    return f
end
UIParent, Minimap, MinimapCluster = frame(2133, 1200, .9), frame(198, 198, 1.08), frame()
Q.snapAnchor = frame()
Q.RefreshMinimapAttachedElements, Q.RequestAttachedElementRefresh = noop, noop
Q.UpdateSquareBorderPosition = noop
local function near(x,y) return math.abs(x-y) < .00001 end
local function checkBounds()
    local scale = Minimap.scale / UIParent.scale
    local border = db.borderEnabled and db.borderSize or 0
    local w, h = Minimap.w / 2 + border, Minimap.h / 2 + border
    assert(Minimap.point == "CENTER" and Minimap.relative == UIParent and Minimap.relPoint == "BOTTOMLEFT")
    assert(Minimap.x >= w and Minimap.y >= h)
    assert((Minimap.x + w) * scale <= UIParent.w + .00001, "clipped on the right")
    assert((Minimap.y + h + (db.topBar and 24 or 0)) * scale <= UIParent.h + .00001, "clipped at the top")
end
local function apply(scale)
    db.scale, Minimap.scale = scale, UIParent.scale * scale
    Q:ApplyManualMinimapPosition()
    checkBounds()
end

-- Old profiles stored map-local coordinates without a reference scale.
db.autoSnap, db.manualPoint = false, {x=1676.83, y=896.83}
apply(1.25)
assert(near((Minimap.x + 99) * 1.25, UIParent.w) and near((Minimap.y + 99) * 1.25, UIParent.h),
    "recover an already clipped legacy position on login")
db.manualPoint = {x=1676.83, y=896.83}
apply(1.2)
local x, y = Minimap:GetCenter()
assert(near(x,1676.83) and near(y,896.83))
for _, scale in ipairs({1.25, 1.5, 2, .7, 1.2}) do apply(scale) end
assert(near(x, Minimap.x) and near(y, Minimap.y), "temporary clamping must not drift the original position")
db.borderEnabled, db.borderSize, db.topBar = true, 12, true
apply(2)
db.manualPoint = {x=600, y=360, scale=1.2}
for _, scale in ipairs({.7, 1.2, 1.25, 2}) do
    apply(scale)
    assert(near(Minimap.x * scale, 720) and near(Minimap.y * scale, 432), "center moved during scaling")
end
UIParent.w, UIParent.h = 800, 600
Q:RequestSmartTopRightSnap()
checkBounds()
UIParent.w, UIParent.h = 1920, 1080
Q:RequestSmartTopRightSnap()
assert(near(Minimap.x,360) and near(Minimap.y,216))

-- Pointer offsets use physical pixels, even with a non-default UI scale.
local cursorX, cursorY = 900, 600
GetCursorPosition = function() return cursorX, cursorY end
db.locked = false
Q.minimapMover = {
    SetScript = function(self, name, fn) self[name] = fn end,
    GetScript = function(self, name) return self[name] end,
}
Q:StartMoveMinimap()
cursorX, cursorY = 990, 690
Q.minimapMover.OnUpdate()
assert(near(Minimap.x,410) and near(Minimap.y,266))
Q:RequestSmartTopRightSnap()
assert(near(Minimap.x,410), "queued position update interrupted the drag")
for _, dx in ipairs({-5000,5000}) do
    for _, dy in ipairs({-5000,5000}) do
        cursorX, cursorY = dx, dy
        Q.minimapMover.OnUpdate()
        checkBounds()
    end
end
Q:StopMoveMinimap()
assert(not Q.minimapMover.OnUpdate and db.manualPoint.scale == 2)
apply(1.2)
apply(2)
local last = Minimap.x
combat = true
Q:ApplyManualMinimapPosition()
assert(Q.pendingMinimapSettings and Minimap.x == last)
combat = false
UIParent.w = secret
Q:ApplyManualMinimapPosition()
assert(Minimap.point and Minimap.x == last)
UIParent.w = 1920
Q.flightModeActive = true
Minimap.x = 0
Q:ApplyManualMinimapPosition()
assert(Minimap.x == 0)
Q:ApplyManualMinimapPosition(true)
checkBounds()
Q.flightModeActive, db.autoSnap = false, true
Q:ApplySmartTopRightSnap()
assert(Minimap.point == "TOPRIGHT" and Minimap.relative == Q.snapAnchor)
assert(Q.snapAnchor.y == Q.snapAnchor.x - 48)
print("PASS: manual scale, legacy positions, screen edges, drag, resize, combat, landing and auto snap")

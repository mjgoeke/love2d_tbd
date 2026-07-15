--- Trail: records recent positions and draws ghost copies to show movement.
---
--- Two usage patterns:
---
--- 1) Instance trail (for long-lived objects like enemies):
---        local trail = Trail.new(6)
---        trail:record(x, y, angle)       -- call in update
---        trail:draw(function(x, y, angle, alpha) ... end)  -- call in draw
---
--- 2) Inline trail (for short-lived projectiles):
---        Trail.record(proj, length)      -- call in update; stores trail on proj
---        Trail.draw(proj, function(x, y, alpha) ... end)   -- call in draw

---@class TrailPoint
---@field x number
---@field y number
---@field angle number

---@class Trail
---@field points TrailPoint[]
---@field length number
---@field head number
---@field count number
local Trail = {}
Trail.__index = Trail

---@param length number Number of ghost positions to keep (default 5)
---@return Trail
function Trail.new(length)
    length = length or 5
    local self = setmetatable({
        points = {},
        length = length,
        head = 0,
        count = 0,
    }, Trail)
    -- Pre-allocate slots
    for i = 1, length do
        self.points[i] = { x = 0, y = 0, angle = 0 }
    end
    return self
end

--- Record a position snapshot (instance method).
---@param x number
---@param y number
---@param angle? number
function Trail:record(x, y, angle)
    self.head = (self.head % self.length) + 1
    local pt = self.points[self.head]
    pt.x = x
    pt.y = y
    pt.angle = angle or 0
    if self.count < self.length then
        self.count = self.count + 1
    end
end

--- Draw ghost copies from oldest to newest (instance method).
--- The callback receives (x, y, angle, alpha) where alpha fades from ~0 to ~0.5.
---@param fn fun(x: number, y: number, angle: number, alpha: number)
function Trail:draw(fn)
    if self.count < 2 then return end
    -- Walk from oldest to newest (skip the newest which is the real object)
    local n = self.count - 1  -- don't draw the current position
    for i = 1, n do
        local idx = ((self.head - self.count + i - 1) % self.length) + 1
        local pt = self.points[idx]
        local alpha = (i / (n + 1)) * 0.5  -- fade: oldest ≈ 0, newest ghost ≈ 0.45
        fn(pt.x, pt.y, pt.angle, alpha)
    end
end

--- Reset all recorded positions.
function Trail:reset()
    self.head = 0
    self.count = 0
end

---------------------------------------------------------------------------
-- Static helpers for inline projectile trails
-- Stores trail data directly on the projectile table as _trail / _trailHead / _trailCount.
---------------------------------------------------------------------------

--- Record a position on a projectile table (static function).
---@param obj table  Any table with x, y fields (and optionally angle)
---@param length? number  Trail length (default 4)
function Trail.recordInline(obj, length)
    length = length or 4
    if not obj._trail then
        obj._trail = {}
        obj._trailHead = 0
        obj._trailCount = 0
        obj._trailLen = length
        for i = 1, length do
            obj._trail[i] = { x = 0, y = 0 }
        end
    end
    local head = (obj._trailHead % obj._trailLen) + 1
    obj._trailHead = head
    local pt = obj._trail[head]
    pt.x = obj.x
    pt.y = obj.y
    if obj._trailCount < obj._trailLen then
        obj._trailCount = obj._trailCount + 1
    end
end

--- Draw inline trail ghosts for a projectile (static function).
---@param obj table
---@param fn fun(x: number, y: number, alpha: number)
function Trail.drawInline(obj, fn)
    if not obj._trail or obj._trailCount < 2 then return end
    local len = obj._trailLen
    local count = obj._trailCount
    local head = obj._trailHead
    local n = count - 1
    for i = 1, n do
        local idx = ((head - count + i - 1) % len) + 1
        local pt = obj._trail[idx]
        local alpha = (i / (n + 1)) * 0.45
        fn(pt.x, pt.y, alpha)
    end
end

return Trail

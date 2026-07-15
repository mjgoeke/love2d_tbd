--- Trail: motion blur by tweening between previous and current position.
---
--- Keeps only two snapshots (prev + current). On draw, lerps TWEEN_STEPS
--- copies between them. All ghosts use TRAIL_ALPHA except the middle one
--- which draws at full opacity (1.0).

local TRAIL_ALPHA = 0.1
local TWEEN_STEPS = 20

---@class Trail
---@field prevX number
---@field prevY number
---@field prevAngle number
---@field curX number
---@field curY number
---@field curAngle number
---@field hasPrev boolean
---@field drawFn fun(x: number, y: number, angle: number, alpha: number)
local Trail = {}
Trail.__index = Trail

--- Helper: shortest-path angle lerp.
local function lerpAngle(a, b, t)
    local diff = (b - a) % (2 * math.pi)
    if diff > math.pi then diff = diff - 2 * math.pi end
    return a + diff * t
end

--- Return the alpha for a given step index.
local function stepAlpha(i)
    local mid = math.floor(TWEEN_STEPS / 2)
    if i == mid then return 1.0 end
    return TRAIL_ALPHA
end

---@param drawFn fun(x: number, y: number, angle: number, alpha: number)
---@return Trail
function Trail.new(drawFn)
    return setmetatable({
        prevX = 0, prevY = 0, prevAngle = 0,
        curX = 0, curY = 0, curAngle = 0,
        hasPrev = false,
        drawFn = drawFn,
    }, Trail)
end

--- Record current position. Shifts current → prev automatically.
---@param x number
---@param y number
---@param angle? number
function Trail:record(x, y, angle)
    angle = angle or 0
    if self.hasPrev then
        self.prevX = self.curX
        self.prevY = self.curY
        self.prevAngle = self.curAngle
    else
        -- First record after reset: init prev to same position (no stale flash)
        self.prevX = x
        self.prevY = y
        self.prevAngle = angle
    end
    self.curX = x
    self.curY = y
    self.curAngle = angle
    self.hasPrev = true
end

--- Draw tweened ghosts centered on current position.
--- Tween range: prev → prev + 2*(cur-prev), so cur is at t=0.5 (middle).
function Trail:draw()
    if not self.hasPrev then return end
    local fn = self.drawFn
    if not fn then return end
    local mid = math.floor(TWEEN_STEPS / 2)
    -- Extrapolated endpoint: prev + 2*(cur - prev) = 2*cur - prev
    local endX = 2 * self.curX - self.prevX
    local endY = 2 * self.curY - self.prevY
    local endAngle = self.curAngle + (self.curAngle - self.prevAngle)
    local midX, midY, midA
    for i = 0, TWEEN_STEPS - 1 do
        local t = i / TWEEN_STEPS
        local x = self.prevX + (endX - self.prevX) * t
        local y = self.prevY + (endY - self.prevY) * t
        local a = lerpAngle(self.prevAngle, endAngle, t)
        if i == mid then
            midX, midY, midA = x, y, a
        else
            fn(x, y, a, TRAIL_ALPHA)
        end
    end
    if midX then
        fn(midX, midY, midA, 1.0)
    end
end

--- Reset trail state.
function Trail:reset()
    self.hasPrev = false
end

---------------------------------------------------------------------------
-- Static helpers for inline projectile trails
---------------------------------------------------------------------------

--- Record position on a projectile table (stores prev + current directly).
---@param obj table  Any table with x, y fields (and optionally angle)
function Trail.recordInline(obj)
    local angle = obj.angle or 0
    if obj._trailHas then
        obj._trailPX = obj._trailCX
        obj._trailPY = obj._trailCY
        obj._trailPA = obj._trailCA
    end
    obj._trailCX = obj.x
    obj._trailCY = obj.y
    obj._trailCA = angle
    obj._trailHas = true
end

--- Draw tweened inline trail ghosts between prev and current position.
---@param obj table
---@param fn fun(x: number, y: number, angle: number, alpha: number)
function Trail.drawInline(obj, fn)
    if not obj._trailHas then return end
    local px, py = obj._trailPX, obj._trailPY
    if not px then return end  -- need at least one prev
    local cx, cy = obj._trailCX, obj._trailCY
    local pa = obj._trailPA or 0
    local ca = obj._trailCA or 0
    -- Extrapolated endpoint: prev + 2*(cur - prev) = 2*cur - prev
    local endX = 2 * cx - px
    local endY = 2 * cy - py
    local endA = ca + (ca - pa)
    local mid = math.floor(TWEEN_STEPS / 2)
    local midX, midY, midA
    for i = 0, TWEEN_STEPS - 1 do
        local t = i / TWEEN_STEPS
        local x = px + (endX - px) * t
        local y = py + (endY - py) * t
        local a = lerpAngle(pa, endA, t)
        if i == mid then
            midX, midY, midA = x, y, a
        else
            fn(x, y, a, TRAIL_ALPHA)
        end
    end
    if midX then
        fn(midX, midY, midA, 1.0)
    end
end

return Trail

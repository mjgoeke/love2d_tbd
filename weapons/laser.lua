local Laser = {}

local Config = require("config")
local Input = require("input")
local Trail = require("trail")
local BulletManager = require("bullet_manager")

---@class LaserState
---@field bullets BulletStore
---@field cooldown number
---@field autofire boolean
---@field level number

local function makeProjectile(player, cfg, xOffset)
    local angle = player.angle or 0
    local sinA = math.sin(angle)
    local cosA = math.cos(angle)
    -- Rotate the offset and spawn position around the player
    local ox = (xOffset or 0) * cosA
    local oy = (xOffset or 0) * sinA
    return {
        x = player.x - cfg.width / 2 + ox,
        y = player.y + player.size / 2 - cfg.height + oy,
        w = cfg.width,
        h = cfg.height,
        size = math.max(cfg.width, cfg.height),
        damage = cfg.damage,
        vx = sinA * cfg.speed,
        vy = -cosA * cfg.speed,
        angle = angle
    }
end

local LEVELS = {}

local function generateLevel(level)
    local numShots = level
    return {
        cooldown = math.max(0.05, 0.15 + (level - 1) * 0.005),
        speed = 900 * Config.SCALE,
        width = 4 * Config.SCALE,
        height = 12 * Config.SCALE,
        damage = 25 + (level - 1) * 3,
        color = {1, 0.2, 0.2},
        fire = function(state, player, cfg)
            local halfWidth = player.size / (level <=  3 and 2 or 1)
            if numShots == 1 then
                BulletManager.add(state.bullets, makeProjectile(player, cfg, 0))
            else
                for i = 1, numShots do
                    local t = (i - 1) / (numShots - 1)  -- 0 to 1
                    local xOff = -halfWidth + t * (halfWidth * 2)
                    BulletManager.add(state.bullets, makeProjectile(player, cfg, xOff))
                end
            end
        end
    }
end

for lvl = 1, 20 do
    LEVELS[lvl] = generateLevel(lvl)
end

Laser.maxLevel = #LEVELS

---@param player PlayerInstance
---@return LaserState
function Laser.create(player)
    return {
        bullets = BulletManager.create(),
        cooldown = 0,
        autofire = true,
        level = 2
    }
end

---@param state LaserState
---@param player PlayerInstance
---@param dt number
function Laser.update(state, player, dt)
    local cfg = LEVELS[state.level]
    
    -- Auto-fire while space is held
    state.cooldown = math.max(0, state.cooldown - dt)
    if state.autofire and Input.down("fire") then
        if state.cooldown <= 0 then
            Laser.fire(state, player)
        end
    end
    
    BulletManager.updateLinear(state.bullets, dt, {
        beforeStep = function(p)
            Trail.recordInline(p)
        end,
        step = function(p, delta)
            p.x = p.x + p.vx * delta
            p.y = p.y + p.vy * delta
        end,
        isOut = function(p)
            return p.y + p.h < 0 or p.x + p.w < 0 or p.x > Config.GAME_WIDTH
        end
    })
end

---@param state LaserState
---@param player PlayerInstance
function Laser.fire(state, player)
    local cfg = LEVELS[state.level]
    cfg.fire(state, player, cfg)
    state.cooldown = cfg.cooldown
end

---@param state LaserState
function Laser.draw(state)
    local cfg = LEVELS[state.level]
    for _, p in ipairs(BulletManager.list(state.bullets)) do
        -- Trail ghosts
        Trail.drawInline(p, function(tx, ty, angle, alpha)
            love.graphics.setColor(cfg.color[1], cfg.color[2], cfg.color[3], alpha)
            love.graphics.push()
            love.graphics.translate(tx + p.w / 2, ty + p.h / 2)
            love.graphics.rotate(angle)
            love.graphics.rectangle("fill", -p.w / 2, -p.h / 2, p.w, p.h)
            love.graphics.pop()
        end)
    end
    love.graphics.setColor(1, 1, 1)
end

---@param state LaserState
function Laser.upgrade(state)
    if state.level < Laser.maxLevel then
        state.level = state.level + 1
        return true
    end
    return false
end

---@param state LaserState
function Laser.getProjectiles(state)
    return BulletManager.list(state.bullets)
end

---@param state LaserState
---@param i number
function Laser.removeProjectile(state, i)
    BulletManager.remove(state.bullets, i)
end

return Laser

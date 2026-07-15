local RadialLaser = {}

local Config = require("config")
local Input = require("input")
local Trail = require("trail")

---@class RadialLaserState
---@field projectiles table[]
---@field cooldown number
---@field autofire boolean
---@field level number

local function makeProjectile(player, cfg, angle)
    angle = angle or 0
    local playerAngle = player.angle or 0
    local totalAngle = math.rad(angle) + playerAngle
    return {
        x = player.x - cfg.width / 2,
        y = player.y - player.size / 2 - cfg.height,
        w = cfg.width,
        h = cfg.height,
        size = math.max(cfg.width, cfg.height),
        damage = cfg.damage,
        vx = math.sin(totalAngle) * cfg.speed,
        vy = -math.cos(totalAngle) * cfg.speed
    }
end

local LEVELS = {}

local function generateLevel(level)
    local numShots = level + 2  -- starts at 3 shots
    local maxAngle = math.min(15 + (level - 1) * 5, 75)
    return {
        cooldown = math.max(0.08, 0.18 - (level - 1) * 0.005),
        speed = (900 + (level - 1) * 15) * Config.SCALE,
        width = 4 * Config.SCALE,
        height = 14 * Config.SCALE,
        damage = 20 + (level - 1) * 2,
        color = {0.2, 0.6, 1},
        fire = function(state, player, cfg)
            local offset = player.size / numShots
            for i = 1, numShots do
                local t = (i - 1) / math.max(numShots - 1, 1)
                local angle = -maxAngle + t * 2 * maxAngle
                local xShift = offset * (2 * t - 1) * (numShots - 1) / 2
                local p = makeProjectile(player, cfg, angle)
                p.x = p.x + xShift
                p.y = p.y + player.size
                table.insert(state.projectiles, p)
            end
        end
    }
end

for lvl = 1, 20 do
    LEVELS[lvl] = generateLevel(lvl)
end

RadialLaser.maxLevel = #LEVELS

---@param player PlayerInstance
---@return RadialLaserState
function RadialLaser.create(player)
    return {
        projectiles = {},
        cooldown = 0,
        autofire = true,
        level = 1
    }
end

---@param state RadialLaserState
---@param player PlayerInstance
---@param dt number
function RadialLaser.update(state, player, dt)
    local cfg = LEVELS[state.level]

    -- Auto-fire while space is held
    state.cooldown = math.max(0, state.cooldown - dt)
    if state.autofire and Input.down("fire") then
        if state.cooldown <= 0 then
            RadialLaser.fire(state, player)
        end
    end

    -- Move projectiles
    for i = #state.projectiles, 1, -1 do
        local p = state.projectiles[i]
        Trail.recordInline(p, 4)
        p.x = p.x + p.vx * dt
        p.y = p.y + p.vy * dt

        -- Remove off-screen projectiles
        if p.y + p.h < 0 or p.x + p.w < 0 or p.x > Config.GAME_WIDTH then
            table.remove(state.projectiles, i)
        end
    end
end

---@param state RadialLaserState
---@param player PlayerInstance
function RadialLaser.fire(state, player)
    local cfg = LEVELS[state.level]
    cfg.fire(state, player, cfg)
    state.cooldown = cfg.cooldown
end

---@param state RadialLaserState
function RadialLaser.draw(state)
    local cfg = LEVELS[state.level]
    for _, p in ipairs(state.projectiles) do
        -- Trail ghosts
        Trail.drawInline(p, function(tx, ty, alpha)
            love.graphics.setColor(cfg.color[1], cfg.color[2], cfg.color[3], alpha)
            love.graphics.push()
            love.graphics.translate(tx + p.w / 2, ty + p.h / 2)
            love.graphics.rotate(math.atan2(p.vx, -p.vy))
            love.graphics.rectangle("fill", -p.w / 2, -p.h / 2, p.w, p.h)
            love.graphics.pop()
        end)
        -- Main projectile
        love.graphics.setColor(cfg.color)
        love.graphics.push()
        love.graphics.translate(p.x + p.w / 2, p.y + p.h / 2)
        love.graphics.rotate(math.atan2(p.vx, -p.vy))
        love.graphics.rectangle("fill", -p.w / 2, -p.h / 2, p.w, p.h)
        love.graphics.pop()
    end
    love.graphics.setColor(1, 1, 1)
end

---@param state RadialLaserState
function RadialLaser.upgrade(state)
    if state.level < RadialLaser.maxLevel then
        state.level = state.level + 1
        return true
    end
    return false
end

---@param state RadialLaserState
function RadialLaser.getProjectiles(state)
    return state.projectiles
end

---@param state RadialLaserState
---@param i number
function RadialLaser.removeProjectile(state, i)
    table.remove(state.projectiles, i)
end

return RadialLaser

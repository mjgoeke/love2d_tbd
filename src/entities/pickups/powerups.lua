local Config = require("src.core.config.config")
local Player = require("src.entities.player.player")

local Powerups = {}


local FALL_SPEED = 100 * Config.SCALE
local POWERUP_SIZE = 30 * Config.SCALE
local DROP_CHANCE = 0.15  -- 15% chance per destroyed rock

---@class PowerupItem
---@field x number
---@field y number
---@field size number
---@field type string
---@field time number

-- Powerup types
local TYPES = {
    laser_upgrade = {
        color = {0.2, 1, 0.4},
        label = "L",
        apply = function(player)
            if player.weapon and player.weapon.upgrade then
                player.weapon.upgrade(player.weaponState)
            end
        end
    },
    invulnerability = {
        color = {0.35, 0.7, 1.0},
        label = "I",
        apply = function(player)
            Player.grantInvulnerability(player, "powerup", 15)
        end
    }
}

local function randomPowerupType()
    if math.random() < 0.25 then
        return "invulnerability"
    end
    return "laser_upgrade"
end

local function circlesOverlap(circlesA, circlesB)
    for _, circleA in ipairs(circlesA) do
        for _, circleB in ipairs(circlesB) do
            local dx = circleA.x - circleB.x
            local dy = circleA.y - circleB.y
            local r = circleA.r + circleB.r
            if dx * dx + dy * dy <= r * r then
                return true
            end
        end
    end
    return false
end

local items = {}

function Powerups.reset()
    items = {}
end

function Powerups.trySpawn(x, y)
    if math.random() < DROP_CHANCE then
        table.insert(items, {
            x = x,
            y = y,
            size = POWERUP_SIZE,
            type = randomPowerupType(),
            time = 0
        })
    end
end

function Powerups.update(dt)
    for i = #items, 1, -1 do
        local p = items[i]
        p.y = p.y + FALL_SPEED * dt
        p.time = p.time + dt
        
        -- Remove if off screen
        if p.y > 650 then
            table.remove(items, i)
        end
    end
end

---@param layers Layers
function Powerups.draw(layers)
    for _, p in ipairs(items) do
        layers.scene:add(function()
            local t = TYPES[p.type]
            local pulse = 0.7 + 0.3 * math.sin(p.time * 6)
            love.graphics.setColor(t.color[1] * pulse, t.color[2] * pulse, t.color[3] * pulse)
            love.graphics.rectangle("fill", p.x - p.size / 2, p.y - p.size / 2, p.size, p.size)
            
            love.graphics.setColor(1, 1, 1)
            love.graphics.rectangle("line", p.x - p.size / 2, p.y - p.size / 2, p.size, p.size)
            
            love.graphics.setColor(0, 0, 0)
            love.graphics.print(t.label, p.x - 3, p.y - 6)
            love.graphics.setColor(1, 1, 1)
        end)
    end
end

---@param item PowerupItem
---@return table[]
function Powerups.getCollisionCircles(item)
    return {
        {
            x = item.x,
            y = item.y,
            r = item.size
        }
    }
end

---@param player PlayerInstance
function Powerups.checkCollection(player)
    local playerCircles = Player.getCollisionCircles(player)
    for i = #items, 1, -1 do
        local p = items[i]
        if circlesOverlap(playerCircles, Powerups.getCollisionCircles(p)) then
            local t = TYPES[p.type]
            t.apply(player)
            table.remove(items, i)
        end
    end
end

return Powerups

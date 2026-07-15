local Enemies = {}

local Config = require("src.core.config.config")
local Rocks = require("src.entities.hazards.rocks")
local BulletManager = require("src.combat.projectiles.bullet_manager")

---@class Enemy1Instance
---@field x number
---@field y number
---@field size number
---@field health number
---@field speed number
---@field shootTimer number
---@field dodgeDx number
---@field destroying boolean
---@field explosionTimer number
---@field explosionFrame number
---@field time number

---@class EnemyProjectile
---@field x number
---@field y number
---@field vx number
---@field vy number
---@field size number
---@field damage number
---@field time number

-- Spawn settings
local spawnTimer = 0
local SPAWN_INTERVAL_MIN = 2.5
local SPAWN_INTERVAL_MAX = 5.0

-- Enemy properties
local ENEMY_SIZE = 14 * Config.SCALE       -- hitbox/visual radius-ish
local ENEMY_SPEED = 60 * Config.SCALE      -- downward drift
local ENEMY_STRAFE = 120 * Config.SCALE    -- lateral dodge speed
local ENEMY_HEALTH = 3

-- Shooting
local SHOOT_INTERVAL_MIN = 1.2
local SHOOT_INTERVAL_MAX = 2.5
local PROJECTILE_SPEED = 160 * Config.SCALE
local PROJECTILE_SIZE = 5 * Config.SCALE
local PROJECTILE_DAMAGE = 8

-- Rock dodge look-ahead
local DODGE_RANGE_X = 30 * Config.SCALE
local DODGE_RANGE_Y = 60 * Config.SCALE

-- Explosion reuse: piggyback on the same frames as rocks (folder 4)
local explosionFrames = {}
local EXPLOSION_FRAME_COUNT = 25
local EXPLOSION_FPS = 25
local EXPLOSION_FRAME_TIME = 1 / EXPLOSION_FPS

local enemies = {}
local projectileStore = BulletManager.create()

function Enemies.load()
    for i = 1, EXPLOSION_FRAME_COUNT do
        explosionFrames[i] = love.graphics.newImage(string.format("assets/explosions/4/%04d.png", i))
    end
end

function Enemies.reset()
    enemies = {}
    projectileStore = BulletManager.create()
    spawnTimer = math.random() * 2 + 1  -- brief initial delay
end

-- Spawn a single enemy at the top
local function spawnEnemy()
    local margin = 30 * Config.SCALE
    table.insert(enemies, {
        x = math.random(margin, Config.GAME_WIDTH - margin),
        y = -ENEMY_SIZE,
        size = ENEMY_SIZE,
        health = ENEMY_HEALTH,
        speed = ENEMY_SPEED + (math.random() - 0.5) * 20 * Config.SCALE,
        shootTimer = math.random() * 1.0 + 0.5,  -- small delay before first shot
        dodgeDx = 0, -- current lateral dodge velocity
        destroying = false,
        explosionTimer = 0,
        explosionFrame = 1,
        time = 0, -- alive timer for animation
    })
end

-- Shoot a projectile aimed at the player
local function shootAtPlayer(enemy, player)
    local dx = player.x - enemy.x
    local dy = player.y - enemy.y
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist < 1 then return end
    local vx = dx / dist * PROJECTILE_SPEED
    local vy = dy / dist * PROJECTILE_SPEED
    BulletManager.add(projectileStore, {
        x = enemy.x,
        y = enemy.y + ENEMY_SIZE * 0.5,
        vx = vx,
        vy = vy,
        size = PROJECTILE_SIZE,
        damage = PROJECTILE_DAMAGE,
        time = 0,
    })
end

-- Determine dodge direction based on nearby rocks
local function computeDodge(enemy, rocks)
    local threatLeft = 0
    local threatRight = 0
    for _, rock in ipairs(rocks) do
        if rock.destroying then goto cont end
        -- Only care about rocks that are roughly ahead (below) and close vertically
        local dy = rock.y - enemy.y
        if dy < -rock.size or dy > DODGE_RANGE_Y then goto cont end
        -- Horizontal overlap check
        local rockCx = rock.x
        local dx = rockCx - enemy.x
        if math.abs(dx) < DODGE_RANGE_X + rock.size / 2 then
            -- The rock is in our danger zone; accumulate threat on each side
            local urgency = 1 - (math.abs(dx) / (DODGE_RANGE_X + rock.size / 2))
            -- Closer vertically = more urgent
            local vUrgency = 1 - (math.max(0, dy) / DODGE_RANGE_Y)
            local threat = urgency * vUrgency
            if dx >= 0 then
                threatRight = threatRight + threat
            else
                threatLeft = threatLeft + threat
            end
        end
        ::cont::
    end
    -- Dodge away from the higher-threat side
    if threatLeft > 0.1 or threatRight > 0.1 then
        if threatRight > threatLeft then
            return -1  -- dodge left
        else
            return 1   -- dodge right
        end
    end
    return 0
end

function Enemies.update(enemies_unused, player, rocks, dt)
    -- Spawn timer
    spawnTimer = spawnTimer - dt
    if spawnTimer <= 0 then
        spawnEnemy()
        spawnTimer = SPAWN_INTERVAL_MIN + math.random() * (SPAWN_INTERVAL_MAX - SPAWN_INTERVAL_MIN)
    end

    -- Update enemies
    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if e.destroying then
            e.explosionTimer = e.explosionTimer + dt
            e.explosionFrame = math.floor(e.explosionTimer / EXPLOSION_FRAME_TIME) + 1
            e.y = e.y + e.speed * dt * 0.3  -- slow drift while exploding
            if e.explosionFrame > EXPLOSION_FRAME_COUNT then
                table.remove(enemies, i)
            end
        else
            e.time = e.time + dt

            -- Move downward
            e.y = e.y + e.speed * dt

            -- Dodge rocks
            local dodgeDir = computeDodge(e, rocks)
            local targetDx = dodgeDir * ENEMY_STRAFE
            -- Smooth toward target dodge velocity
            e.dodgeDx = e.dodgeDx + (targetDx - e.dodgeDx) * math.min(dt * 6, 1)
            e.x = e.x + e.dodgeDx * dt

            -- Clamp to screen
            e.x = math.max(ENEMY_SIZE, math.min(Config.GAME_WIDTH - ENEMY_SIZE, e.x))

            -- Shoot at player
            e.shootTimer = e.shootTimer - dt
            if e.shootTimer <= 0 and e.y > 0 then
                shootAtPlayer(e, player)
                e.shootTimer = SHOOT_INTERVAL_MIN + math.random() * (SHOOT_INTERVAL_MAX - SHOOT_INTERVAL_MIN)
            end

            -- Remove if off bottom
            if e.y > Config.GAME_HEIGHT + ENEMY_SIZE * 2 then
                table.remove(enemies, i)
            end
        end
    end

    BulletManager.updateLinear(projectileStore, dt, {
        step = function(p, delta)
            p.x = p.x + p.vx * delta
            p.y = p.y + p.vy * delta
            p.time = p.time + delta
        end,
        isOut = function(p)
            return p.x < -20 or p.x > Config.GAME_WIDTH + 20
                or p.y < -20 or p.y > Config.GAME_HEIGHT + 20
        end
    })
end

---@param enemy Enemy1Instance
function Enemies.destroy(enemy)
    enemy.destroying = true
    enemy.explosionTimer = 0
    enemy.explosionFrame = 1
end

-- Draw the dark roundish alien ship
local function drawEnemyShip(e)
    local cx, cy = e.x, e.y
    local r = e.size

    -- Body – dark ellipse (wider than tall)
    love.graphics.setColor(0.12, 0.10, 0.18, 1)
    love.graphics.ellipse("fill", cx, cy, r * 1.3, r * 0.9)

    -- Canopy / dome – slightly lighter, smaller
    love.graphics.setColor(0.22, 0.18, 0.32, 1)
    love.graphics.ellipse("fill", cx, cy - r * 0.15, r * 0.7, r * 0.55)

    -- Eye / cockpit glow – small bright dot
    local pulse = 0.6 + 0.4 * math.sin(e.time * 5)
    love.graphics.setColor(0.9 * pulse, 0.2, 0.3 * pulse, 1)
    love.graphics.circle("fill", cx, cy - r * 0.1, r * 0.22)

    -- Rim highlight
    love.graphics.setColor(0.35, 0.28, 0.50, 0.4)
    love.graphics.setLineWidth(1)
    love.graphics.ellipse("line", cx, cy, r * 1.3, r * 0.9)

    love.graphics.setColor(1, 1, 1, 1)
end

---@param layers Layers
function Enemies.draw(layers)
    for _, e in ipairs(enemies) do
        if e.destroying then
            layers.scene:add(function()
                local frame = math.min(e.explosionFrame, EXPLOSION_FRAME_COUNT)
                local img = explosionFrames[frame]
                if img then
                    local iw, ih = img:getWidth(), img:getHeight()
                    local explosionSize = e.size * 3
                    local scale = explosionSize / math.max(iw, ih)
                    love.graphics.draw(img, e.x, e.y, 0, scale, scale, iw / 2, ih / 2)
                end
            end)
        else
            layers.scene:add(function()
                drawEnemyShip(e)
            end)
        end
    end
    local function drawProjectile(tx, ty, alpha, p)
                local r = p.size
                local t = p.time

                -- Outer glow
                local pulse = 0.7 + 0.3 * math.sin(t * 12)
                love.graphics.setColor(1, 0.5, 0.2, 0.25 * pulse * alpha)
                love.graphics.circle("fill", tx, ty, r * 2.5)

                -- 6-pointed star
                local points = {}
                local spikes = 6
                local outerR = r * 1.5
                local innerR = r * 0.6
                local rot = t * 4
                for i = 0, spikes * 2 - 1 do
                    local a = rot + (math.pi * 2 / (spikes * 2)) * i - math.pi / 2
                    local dist = (i % 2 == 0) and outerR or innerR
                    table.insert(points, tx + math.cos(a) * dist)
                    table.insert(points, ty + math.sin(a) * dist)
                end
                love.graphics.setColor(1, 0.7, 0.15, 0.9 * alpha)
                love.graphics.polygon("fill", points)

                -- Bright core
                love.graphics.setColor(1, 0.95, 0.7, alpha)
                love.graphics.circle("fill", tx, ty, r * 0.45)

                love.graphics.setColor(1, 1, 1, 1)
            end
    for _, p in ipairs(BulletManager.list(projectileStore)) do
        layers.scene:add(function() drawProjectile(p.x, p.y, 1, p) end)
        layers.emit:add(function() drawProjectile(p.x, p.y, 1, p) end)
    end
end

-- Accessors for collision system
---@return Enemy1Instance[]
function Enemies.getEnemies()
    return enemies
end

---@return EnemyProjectile[]
function Enemies.getProjectiles()
    return BulletManager.list(projectileStore)
end

function Enemies.removeProjectile(i)
    BulletManager.remove(projectileStore, i)
end

---@param enemy Enemy1Instance
---@return table[]
function Enemies.getCollisionCircles(enemy)
    return {
        {
            x = enemy.x,
            y = enemy.y,
            r = enemy.size * 0.8
        }
    }
end

---@param projectile EnemyProjectile
---@return table[]
function Enemies.getProjectileCollisionCircles(projectile)
    return {
        {
            x = projectile.x,
            y = projectile.y,
            r = projectile.size / 2
        }
    }
end

return Enemies
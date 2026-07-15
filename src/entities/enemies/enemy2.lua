local Enemy2 = {}

local Config = require("src.core.config.config")
local BulletManager = require("src.combat.projectiles.bullet_manager")

---@class Enemy2Instance
---@field x number
---@field y number
---@field size number
---@field health number
---@field loopAngle number
---@field loopSpeed number
---@field loopRadius number
---@field diveCooldown number
---@field diving boolean
---@field diveTarget {x: number, y: number}
---@field diveDx number
---@field diveDy number
---@field laserCooldown number
---@field time number
---@field destroying boolean
---@field explosionTimer number
---@field explosionFrame number

-- Settings
local SPAWN_INTERVAL_MIN = 6.0
local SPAWN_INTERVAL_MAX = 12.0
local ENEMY_SIZE = 18 * Config.SCALE
local ENEMY_HEALTH = 6
local LOOP_SPEED = 120 * Config.SCALE
local LOOP_RADIUS = 80 * Config.SCALE
local DIVE_SPEED = 320 * Config.SCALE
local DIVE_COOLDOWN = 3.5
local LASER_COOLDOWN = 1.2
local LASER_SPEED = 260 * Config.SCALE
local LASER_SIZE = 7 * Config.SCALE
local LASER_DAMAGE = 16

local enemies = {}
local projectileStore = BulletManager.create()
local spawnTimer = 0

function Enemy2.reset()
    enemies = {}
    projectileStore = BulletManager.create()
    spawnTimer = math.random() * 3 + 2
end

function Enemy2.load()
    -- No assets needed, procedural visuals
end

local function spawnEnemy()
    local cx = math.random(LOOP_RADIUS, Config.GAME_WIDTH - LOOP_RADIUS)
    local cy = -ENEMY_SIZE * 2 -- spawn well above the screen
    local px, py = cx, Config.GAME_HEIGHT * 0.8 -- aim for player's region
    local dx = px - cx
    local dy = py - cy
    local dist = math.sqrt(dx * dx + dy * dy)
    local diveDx = dx / dist * DIVE_SPEED
    local diveDy = dy / dist * DIVE_SPEED
    table.insert(enemies, {
        x = cx,
        y = cy,
        size = ENEMY_SIZE,
        health = ENEMY_HEALTH,
        loopAngle = math.random() * math.pi * 2,
        loopSpeed = LOOP_SPEED * (0.8 + math.random() * 0.4),
        loopRadius = LOOP_RADIUS * (0.8 + math.random() * 0.4),
        diveCooldown = 0, -- dive immediately
        diving = true,
        diveTarget = { x = px, y = py },
        diveDx = diveDx,
        diveDy = diveDy,
        laserCooldown = LASER_COOLDOWN * (0.7 + math.random() * 0.6),
        time = 0,
        destroying = false,
        explosionTimer = 0,
        explosionFrame = 1,
    })
end

function Enemy2.update(_, player, _, dt)
    spawnTimer = spawnTimer - dt
    if spawnTimer <= 0 then
        spawnEnemy()
        spawnTimer = SPAWN_INTERVAL_MIN + math.random() * (SPAWN_INTERVAL_MAX - SPAWN_INTERVAL_MIN)
    end

    for i = #enemies, 1, -1 do
        local e = enemies[i]
        if e.destroying then
            -- ...explosion animation, if desired...
            -- Remove after timer (not implemented here)
        else
            e.time = e.time + dt
            if not e.diving then
                -- Looping motion
                e.loopAngle = e.loopAngle + e.loopSpeed * dt / e.loopRadius
                e.x = e.x + math.cos(e.loopAngle) * e.loopRadius * dt * 0.2
                e.y = e.y + math.sin(e.loopAngle) * e.loopRadius * dt * 0.2
                -- Dive bomb trigger
                e.diveCooldown = e.diveCooldown - dt
                if e.diveCooldown <= 0 then
                    e.diving = true
                    e.diveTarget = { x = player.x, y = player.y }
                    local dx = e.diveTarget.x - e.x
                    local dy = e.diveTarget.y - e.y
                    local dist = math.sqrt(dx * dx + dy * dy)
                    e.diveDx = dx / dist * DIVE_SPEED
                    e.diveDy = dy / dist * DIVE_SPEED
                end
            else
                -- Dive bomb motion
                e.x = e.x + e.diveDx * dt
                e.y = e.y + e.diveDy * dt
                -- Stop diving if off screen or past player
                if e.y > Config.GAME_HEIGHT + ENEMY_SIZE or (e.diveTarget and e.y > e.diveTarget.y + ENEMY_SIZE) then
                    e.diving = false
                    e.diveCooldown = DIVE_COOLDOWN * (0.7 + math.random() * 0.6)
                    -- Reset to a looping position
                    e.loopAngle = math.random() * math.pi * 2
                    e.x = math.random(LOOP_RADIUS, Config.GAME_WIDTH - LOOP_RADIUS)
                    e.y = math.random(LOOP_RADIUS, Config.GAME_HEIGHT * 0.4)
                end
            end
            -- Laser attack
            e.laserCooldown = e.laserCooldown - dt
            if e.laserCooldown <= 0 then
                local dx = player.x - e.x
                local dy = player.y - e.y
                local dist = math.sqrt(dx * dx + dy * dy)
                if dist > 1 then
                    local vx = dx / dist * LASER_SPEED
                    local vy = dy / dist * LASER_SPEED
                    BulletManager.add(projectileStore, {
                        x = e.x,
                        y = e.y,
                        vx = vx,
                        vy = vy,
                        size = LASER_SIZE,
                        damage = LASER_DAMAGE,
                        time = 0,
                    })
                end
                e.laserCooldown = LASER_COOLDOWN * (0.7 + math.random() * 0.6)
            end
            -- Remove if off screen
            if e.x < -ENEMY_SIZE or e.x > Config.GAME_WIDTH + ENEMY_SIZE or e.y > Config.GAME_HEIGHT + ENEMY_SIZE then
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

---@param enemy Enemy2Instance
function Enemy2.destroy(enemy)
    enemy.destroying = true
    enemy.explosionTimer = 0
    enemy.explosionFrame = 1
end

---@param layers Layers
function Enemy2.draw(layers)
    for _, e in ipairs(enemies) do
        if e.destroying then
            -- ...explosion animation, if desired...
        else
            layers.scene:add(function()
                local cx, cy = e.x, e.y
                local r = e.size
                local pulse = 0.7 + 0.3 * math.sin(e.time * 6)
                love.graphics.setColor(0.2, 0.4, 1, 0.9)
                love.graphics.circle("fill", cx, cy, r)
                love.graphics.setColor(0.7, 0.9, 1, 0.5 * pulse)
                love.graphics.circle("line", cx, cy, r * 1.15)
                love.graphics.setColor(1, 1, 1, 1)
            end)
        end
    end
    for _, p in ipairs(BulletManager.list(projectileStore)) do
        layers.scene:add(function()
            love.graphics.setColor(0.3, 0.7, 1, 1.0)
            local r = p.size
            love.graphics.rectangle("fill", p.x - r / 2, p.y - r / 2, r, r * 2)
        end)
    end
end

---@return Enemy2Instance[]
function Enemy2.getEnemies()
    return enemies
end

---@return EnemyProjectile[]
function Enemy2.getProjectiles()
    return BulletManager.list(projectileStore)
end

function Enemy2.removeProjectile(i)
    BulletManager.remove(projectileStore, i)
end

---@param enemy Enemy2Instance
---@return table[]
function Enemy2.getCollisionCircles(enemy)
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
function Enemy2.getProjectileCollisionCircles(projectile)
    return {
        {
            x = projectile.x,
            y = projectile.y,
            r = projectile.size / 2
        }
    }
end

return Enemy2

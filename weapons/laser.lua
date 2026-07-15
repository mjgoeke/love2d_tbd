local Laser = {}

local COOLDOWN = 0.15       -- seconds between shots
local PROJECTILE_SPEED = 600
local PROJECTILE_WIDTH = 4
local PROJECTILE_HEIGHT = 12
local DAMAGE = 25

function Laser.create(player)
    return {
        projectiles = {},
        cooldown = 0,
        autofire = true
    }
end

function Laser.update(state, player, dt)
    -- Auto-fire while space is held
    state.cooldown = math.max(0, state.cooldown - dt)
    if state.autofire and love.keyboard.isDown("space") then
        if state.cooldown <= 0 then
            Laser.fire(state, player)
        end
    end
    
    -- Move projectiles upward
    for i = #state.projectiles, 1, -1 do
        local p = state.projectiles[i]
        p.y = p.y - PROJECTILE_SPEED * dt
        
        -- Remove off-screen projectiles
        if p.y + p.h < 0 then
            table.remove(state.projectiles, i)
        end
    end
end

function Laser.fire(state, player)
    table.insert(state.projectiles, {
        x = player.x - PROJECTILE_WIDTH / 2,
        y = player.y - player.size / 2 - PROJECTILE_HEIGHT,
        w = PROJECTILE_WIDTH,
        h = PROJECTILE_HEIGHT,
        size = math.max(PROJECTILE_WIDTH, PROJECTILE_HEIGHT), -- for AABB compat
        damage = DAMAGE
    })
    state.cooldown = COOLDOWN
end

function Laser.draw(state)
    love.graphics.setColor(1, 0.2, 0.2)
    for _, p in ipairs(state.projectiles) do
        love.graphics.rectangle("fill", p.x, p.y, p.w, p.h)
    end
    love.graphics.setColor(1, 1, 1)
end

function Laser.getProjectiles(state)
    return state.projectiles
end

function Laser.removeProjectile(state, i)
    table.remove(state.projectiles, i)
end

return Laser

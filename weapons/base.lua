--[[
    Base Weapon Interface
    
    All weapons should return a table implementing these functions:
    
    weapon.create(player)      -> state table for this weapon instance
    weapon.update(state, player, dt) -> updates projectiles, cooldowns, etc.
    weapon.fire(state, player)       -> creates new projectile(s)
    weapon.draw(state)               -> draws all active projectiles
    weapon.getProjectiles(state)     -> returns projectile list for collision checks
    weapon.removeProjectile(state, i) -> removes a projectile by index
    
    Each projectile should have at minimum: { x, y, size, damage }
]]

local Weapon = {}

-- Default no-op implementations that weapons can override
function Weapon.newBase()
    return {
        create = function(player) return { projectiles = {} } end,
        update = function(state, player, dt) end,
        fire = function(state, player) end,
        draw = function(state) end,
        getProjectiles = function(state) return state.projectiles end,
        removeProjectile = function(state, i) table.remove(state.projectiles, i) end
    }
end

return Weapon

local Collision = {}

function Collision.checkAABB(a, b)
    return a.x < b.x + b.size and
           b.x < a.x + a.size and
           a.y < b.y + b.size and
           b.y < a.y + a.size
end

function Collision.checkPlayerRocks(player, rocks, onCollision)
    for i = #rocks, 1, -1 do
        local rock = rocks[i]
        if Collision.checkAABB(player, rock) then
            onCollision(rock, i)
            table.remove(rocks, i)
        end
    end
end

function Collision.checkProjectilesRocks(weapon, weaponState, rocks)
    local projectiles = weapon.getProjectiles(weaponState)
    for i = #projectiles, 1, -1 do
        local proj = projectiles[i]
        for j = #rocks, 1, -1 do
            local rock = rocks[j]
            if Collision.checkAABB(proj, rock) then
                table.remove(rocks, j)
                weapon.removeProjectile(weaponState, i)
                break  -- projectile is gone, move to next
            end
        end
    end
end

return Collision

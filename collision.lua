local Collision = {}

function Collision.checkAABB(a, b)
    local aw = a.w or a.size
    local ah = a.h or a.size
    local bw = b.w or b.size
    local bh = b.h or b.size
    return a.x < b.x + bw and
           b.x < a.x + aw and
           a.y < b.y + bh and
           b.y < a.y + ah
end

-- Returns 3 bounding boxes that approximate a circle for a rock:
--   1) center square  (~70% of size)
--   2) tall vertical  (~38% wide, ~92% tall)
--   3) wide horizontal (~92% wide, ~38% tall)
function Collision.getRockCrossBoxes(rock)
    local s = rock.size
    local cx, cy = rock.x, rock.y

    -- center box: 70% of size, offset by 15% on each side
    local cFrac = 0.70
    local cOff = (1 - cFrac) / 2 * s
    local center = { x = cx + cOff, y = cy + cOff, w = s * cFrac, h = s * cFrac }

    -- vertical box: 38% wide, 92% tall
    local vw, vh = 0.38, 0.92
    local vert = { x = cx + (1 - vw) / 2 * s, y = cy + (1 - vh) / 2 * s, w = s * vw, h = s * vh }

    -- horizontal box: 92% wide, 38% tall
    local hw, hh = 0.92, 0.38
    local horiz = { x = cx + (1 - hw) / 2 * s, y = cy + (1 - hh) / 2 * s, w = s * hw, h = s * hh }

    return center, vert, horiz
end

-- Check if an entity collides with a rock's cross-shaped hitbox
function Collision.checkCross(entity, rock)
    local c, v, h = Collision.getRockCrossBoxes(rock)
    return Collision.checkAABB(entity, c)
        or Collision.checkAABB(entity, v)
        or Collision.checkAABB(entity, h)
end

function Collision.checkPlayerRocks(player, rocks, onCollision)
    for i = #rocks, 1, -1 do
        local rock = rocks[i]
        if Collision.checkCross(player, rock) then
            onCollision(rock, i)
            table.remove(rocks, i)
        end
    end
end

function Collision.checkProjectilesRocks(weapon, weaponState, rocks, onRockDestroyed, onRockHit)
    local projectiles = weapon.getProjectiles(weaponState)
    for i = #projectiles, 1, -1 do
        local proj = projectiles[i]
        for j = #rocks, 1, -1 do
            local rock = rocks[j]
            if Collision.checkCross(proj, rock) then
                local damage = proj.damage or 1
                rock.health = (rock.health or rock.size) - damage
                if rock.health <= 0 then
                    if onRockDestroyed then
                        onRockDestroyed(rock)
                    end
                    table.remove(rocks, j)
                else
                    if onRockHit then
                        onRockHit(rock, damage)
                    end
                end
                weapon.removeProjectile(weaponState, i)
                break  -- projectile is gone, move to next
            end
        end
    end
end

return Collision

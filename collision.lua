local Rocks = require("objects.rocks")
local Collision = {}

-- Player projectiles vs enemy projectiles (blow up enemy shots)
function Collision.checkProjectilesEnemyProjectiles(weapon, weaponState, Enemies, onProjectileDestroyed)
    local playerProjectiles = weapon.getProjectiles(weaponState)
    local enemyProjectiles = Enemies.getProjectiles()
    for i = #playerProjectiles, 1, -1 do
        local pProj = playerProjectiles[i]
        local pw = pProj.w or pProj.size
        local ph = pProj.h or pProj.size
        local pBox = { x = pProj.x, y = pProj.y, w = pw, h = ph }
        for j = #enemyProjectiles, 1, -1 do
            local eProj = enemyProjectiles[j]
            local eBox = { x = eProj.x - eProj.size / 2, y = eProj.y - eProj.size / 2, w = eProj.size, h = eProj.size }
            if Collision.checkAABB(pBox, eBox) then
                Enemies.removeProjectile(j)
                if onProjectileDestroyed then
                    onProjectileDestroyed(eProj)
                end
                weapon.removeProjectile(weaponState, i)
                break
            end
        end
    end
end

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
---@param rock RockInstance
function Collision.getRockCrossBoxes(rock)
    local s = rock.size
    local cx, cy = rock.x - s / 2, rock.y - s / 2  -- top-left from center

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

-- Returns 2 bounding boxes for the player (player.x/y is center):
--   1) tall narrow body: 50% width, 90% height
--   2) wide bottom wing: 90% width, from 70%-90% height
---@param player PlayerInstance
function Collision.getPlayerBoxes(player)
    local s = player.size * 2.5
    local cx, cy = player.x, player.y

    local bw1, bh1 = s * 0.18, s * 0.88
    local body = { x = cx - bw1 / 2, y = cy - bh1 / 2, w = bw1, h = bh1 }

    local bw2 = s * 0.8
    local topFrac = 0.55
    local botFrac = 0.70
    local wingY = cy - s / 2 + s * topFrac
    local wingH = s * (botFrac - topFrac)
    local wing = { x = cx - bw2 / 2, y = wingY, w = bw2, h = wingH }

    return body, wing
end

---@param player PlayerInstance
---@param rocks RockInstance[]
---@param onCollision fun(rock: RockInstance, index: number)
function Collision.checkPlayerRocks(player, rocks, onCollision)
    local body, wing = Collision.getPlayerBoxes(player)
    for i = #rocks, 1, -1 do
        local rock = rocks[i]
        if not rock.destroying then
            local c, v, h = Collision.getRockCrossBoxes(rock)
            local hit = false
            for _, pbox in ipairs({body, wing}) do
                if Collision.checkAABB(pbox, c)
                or Collision.checkAABB(pbox, v)
                or Collision.checkAABB(pbox, h) then
                    hit = true
                    break
                end
            end
            if hit then
                onCollision(rock, i)
                Rocks.destroy(rock)
            end
        end
    end
end

function Collision.checkProjectilesRocks(weapon, weaponState, rocks, onRockDestroyed, onRockHit)
    local projectiles = weapon.getProjectiles(weaponState)
    for i = #projectiles, 1, -1 do
        local proj = projectiles[i]
        for j = #rocks, 1, -1 do
            local rock = rocks[j]
            if not rock.destroying and Collision.checkCross(proj, rock) then
                local damage = proj.damage or 1
                rock.health = (rock.health or rock.size) - damage
                if rock.health <= 0 then
                    Rocks.destroy(rock, weapon)
                    if onRockDestroyed then
                        onRockDestroyed(rock, weapon)
                    end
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

-- Check player weapon projectiles vs enemy ships
function Collision.checkProjectilesEnemies(weapon, weaponState, Enemies, onEnemyDestroyed)
    local projectiles = weapon.getProjectiles(weaponState)
    local enemyList = Enemies.getEnemies()
    for i = #projectiles, 1, -1 do
        local proj = projectiles[i]
        local pw = proj.w or proj.size
        local ph = proj.h or proj.size
        local projBox = { x = proj.x, y = proj.y, w = pw, h = ph }
        for j = #enemyList, 1, -1 do
            local e = enemyList[j]
            if not e.destroying then
                -- Enemy hitbox: centered circle approximated as square
                local eBox = {
                    x = e.x - e.size,
                    y = e.y - e.size * 0.7,
                    w = e.size * 2,
                    h = e.size * 1.4
                }
                if Collision.checkAABB(projBox, eBox) then
                    local damage = proj.damage or 1
                    e.health = e.health - damage
                    if e.health <= 0 then
                        Enemies.destroy(e)
                        if onEnemyDestroyed then
                            onEnemyDestroyed(e)
                        end
                    end
                    weapon.removeProjectile(weaponState, i)
                    break
                end
            end
        end
    end
end

-- Check enemy projectiles vs the player
---@param Enemies table
---@param player PlayerInstance
---@param onHit fun(proj: EnemyProjectile)
function Collision.checkEnemyProjectilesPlayer(Enemies, player, onHit)
    local body, wing = Collision.getPlayerBoxes(player)
    local projList = Enemies.getProjectiles()
    for i = #projList, 1, -1 do
        local p = projList[i]
        local pBox = { x = p.x - p.size / 2, y = p.y - p.size / 2, w = p.size, h = p.size }
        if Collision.checkAABB(pBox, body) or Collision.checkAABB(pBox, wing) then
            Enemies.removeProjectile(i)
            if onHit then
                onHit(p)
            end
        end
    end
end

-- Check player body vs enemy body (contact damage)
---@param player PlayerInstance
---@param Enemies table
---@param onCollision fun(enemy: table)
function Collision.checkPlayerEnemies(player, Enemies, onCollision)
    local body, wing = Collision.getPlayerBoxes(player)
    local enemyList = Enemies.getEnemies()
    for i = #enemyList, 1, -1 do
        local e = enemyList[i]
        if not e.destroying then
            local eBox = {
                x = e.x - e.size,
                y = e.y - e.size * 0.7,
                w = e.size * 2,
                h = e.size * 1.4
            }
            local hit = false
            for _, pbox in ipairs({body, wing}) do
                if Collision.checkAABB(pbox, eBox) then
                    hit = true
                    break
                end
            end
            if hit then
                Enemies.destroy(e)
                if onCollision then
                    onCollision(e)
                end
            end
        end
    end
end

return Collision

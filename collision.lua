local Rocks = require("objects.rocks")
local Collision = {}

local PI = math.pi

local function circleOverlap(a, b)
    local dx = a.x - b.x
    local dy = a.y - b.y
    local r = a.r + b.r
    return dx * dx + dy * dy <= r * r
end

local function circleFromRect(entity)
    local w = entity.w or entity.size
    local h = entity.h or entity.size
    return {
        x = entity.x + w / 2,
        y = entity.y + h / 2,
        r = math.sqrt((w * h) / PI)
    }
end

local function circleFromCentered(entity, radius)
    return {
        x = entity.x,
        y = entity.y,
        r = radius
    }
end

-- Player projectiles vs enemy projectiles (blow up enemy shots)
function Collision.checkProjectilesEnemyProjectiles(weapon, weaponState, Enemies, onProjectileDestroyed)
    local playerProjectiles = weapon.getProjectiles(weaponState)
    local enemyProjectiles = Enemies.getProjectiles()
    for i = #playerProjectiles, 1, -1 do
        local pProj = playerProjectiles[i]
        local pCircle = circleFromRect(pProj)
        for j = #enemyProjectiles, 1, -1 do
            local eProj = enemyProjectiles[j]
            local eCircle = circleFromCentered(eProj, eProj.size / 2)
            if circleOverlap(pCircle, eCircle) then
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

function Collision.checkCircle(a, b)
    return circleOverlap(a, b)
end

-- Returns a circle that approximates the visible rock body.
---@param rock RockInstance
function Collision.getRockCircles(rock)
    return {
        {
            x = rock.x,
            y = rock.y,
            r = rock.size * 0.42
        }
    }
end

function Collision.checkEntityRock(entity, rock)
    local entityCircle = circleFromRect(entity)
    local rockCircles = Collision.getRockCircles(rock)
    for _, rockCircle in ipairs(rockCircles) do
        if circleOverlap(entityCircle, rockCircle) then
            return true
        end
    end
    return false
end

-- Returns 2 circles for the player ship body.
---@param player PlayerInstance
function Collision.getPlayerCircles(player)
    local s = player.size * 2.5
    local cx, cy = player.x, player.y

    local body = { x = cx, y = cy - s * 0.05, r = s * 0.16 }
    local wing = { x = cx, y = cy + s * 0.12, r = s * 0.22 }

    return { body, wing }
end

---@param player PlayerInstance
---@param rocks RockInstance[]
---@param onCollision fun(rock: RockInstance, index: number)
function Collision.checkPlayerRocks(player, rocks, onCollision)
    local playerCircles = Collision.getPlayerCircles(player)
    for i = #rocks, 1, -1 do
        local rock = rocks[i]
        if not rock.destroying then
            local rockCircles = Collision.getRockCircles(rock)
            local hit = false
            for _, playerCircle in ipairs(playerCircles) do
                for _, rockCircle in ipairs(rockCircles) do
                    if circleOverlap(playerCircle, rockCircle) then
                        hit = true
                        break
                    end
                end
                if hit then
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
            if not rock.destroying and Collision.checkEntityRock(proj, rock) then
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
        local projCircle = circleFromRect(proj)
        for j = #enemyList, 1, -1 do
            local e = enemyList[j]
            if not e.destroying then
                local enemyCircle = circleFromCentered(e, e.size * 0.8)
                if circleOverlap(projCircle, enemyCircle) then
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
    local playerCircles = Collision.getPlayerCircles(player)
    local projList = Enemies.getProjectiles()
    for i = #projList, 1, -1 do
        local p = projList[i]
        local pCircle = circleFromCentered(p, p.size / 2)
        local hit = false
        for _, playerCircle in ipairs(playerCircles) do
            if circleOverlap(pCircle, playerCircle) then
                hit = true
                break
            end
        end
        if hit then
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
    local playerCircles = Collision.getPlayerCircles(player)
    local enemyList = Enemies.getEnemies()
    for i = #enemyList, 1, -1 do
        local e = enemyList[i]
        if not e.destroying then
            local enemyCircle = circleFromCentered(e, e.size * 0.8)
            local hit = false
            for _, playerCircle in ipairs(playerCircles) do
                if circleOverlap(playerCircle, enemyCircle) then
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

-- Backward-compatible aliases for debug helpers.
function Collision.getRockCrossBoxes(rock)
    local circles = Collision.getRockCircles(rock)
    return circles[1], circles[1], circles[1]
end

function Collision.getPlayerBoxes(player)
    local circles = Collision.getPlayerCircles(player)
    return circles[1], circles[2]
end

function Collision.checkCross(entity, rock)
    return Collision.checkEntityRock(entity, rock)
end

function Collision.checkAABB(a, b)
    return circleOverlap(a, b)
end

return Collision

local Rocks = require("src.entities.hazards.rocks")
local Player = require("src.entities.player.player")
local Collision = {}

---@class CircleCollider
---@field x number
---@field y number
---@field r number

local PI = math.pi

---@param a CircleCollider
---@param b CircleCollider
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

function Collision.getProjectileCircle(projectile)
    return circleFromRect(projectile)
end

local function getProjectileCircles(projectile)
    return { Collision.getProjectileCircle(projectile) }
end

local function circlesOverlap(circlesA, circlesB)
    for _, circleA in ipairs(circlesA) do
        for _, circleB in ipairs(circlesB) do
            if circleOverlap(circleA, circleB) then
                return true
            end
        end
    end
    return false
end

---@param listA table[]
---@param listB table[]
---@param getCirclesA fun(a: table): table[]
---@param getCirclesB fun(b: table): table[]
---@param onCollision fun(a: table, b: table, indexA: number, indexB: number): boolean?
function Collision.checkCollision(listA, listB, getCirclesA, getCirclesB, onCollision)
    if not listA or not listB then
        return
    end
    for i = #listA, 1, -1 do
        local a = listA[i]
        local circlesA = getCirclesA(a)
        for j = #listB, 1, -1 do
            local b = listB[j]
            if circlesOverlap(circlesA, getCirclesB(b)) then
                local stop = onCollision(a, b, i, j)
                if stop then
                    break
                end
            end
        end
    end
end

---@param list1 CircleCollider[]
---@param list2 CircleCollider[]
---@param onHit fun(a: CircleCollider, b: CircleCollider): boolean?
function Collision.checkPairs(list1, list2, onHit)
    for i = #list1, 1, -1 do
        local a = list1[i]
        for j = #list2, 1, -1 do
            local b = list2[j]
            if circleOverlap(a, b) then
                local stop = onHit(a, b)
                if stop then
                    break
                end
            end
        end
    end
end


-- Player projectiles vs enemy projectiles (blow up enemy shots)
function Collision.checkProjectilesEnemyProjectiles(weapon, weaponState, Enemies, onProjectileDestroyed)
    local playerProjectiles = weaponState.projectiles or {}
    local enemyProjectiles = Enemies.getProjectiles()
    Collision.checkCollision(
        playerProjectiles,
        enemyProjectiles,
        getProjectileCircles,
        Enemies.getProjectileCollisionCircles,
        function(_, enemyProjectile, projectileIndex, enemyProjectileIndex)
            Enemies.removeProjectile(enemyProjectileIndex)
            if onProjectileDestroyed then
                onProjectileDestroyed(enemyProjectile)
            end
            weapon.removeProjectile(weaponState, projectileIndex)
            return true
        end
    )
end

---@param player PlayerInstance
---@param rocks RockInstance[]
---@param onCollision fun(rock: RockInstance, index: number)
function Collision.checkPlayerRocks(player, rocks, onCollision)
    Collision.checkCollision(
        { player },
        rocks,
        Player.getCollisionCircles,
        Rocks.getCollisionCircles,
        function(_, rock, _, rockIndex)
            if not rock.destroying then
                onCollision(rock, rockIndex)
                Rocks.destroy(rock)
                return true
            end
        end
    )
end

function Collision.checkProjectilesRocks(weapon, weaponState, rocks, onRockDestroyed, onRockHit)
    local projectiles = weaponState.projectiles or {}
    Collision.checkCollision(
        projectiles,
        rocks,
        getProjectileCircles,
        Rocks.getCollisionCircles,
        function(proj, rock, projectileIndex)
            if not rock.destroying then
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
                weapon.removeProjectile(weaponState, projectileIndex)
                return true
            end
        end
    )
end

-- Check player weapon projectiles vs enemy ships
function Collision.checkProjectilesEnemies(weapon, weaponState, Enemies, onEnemyDestroyed)
    local projectiles = weaponState.projectiles or {}
    local enemyList = Enemies.getEnemies()
    Collision.checkCollision(
        projectiles,
        enemyList,
        getProjectileCircles,
        Enemies.getCollisionCircles,
        function(proj, enemy, projectileIndex)
            if not enemy.destroying then
                local damage = proj.damage or 1
                enemy.health = enemy.health - damage
                if enemy.health <= 0 then
                    Enemies.destroy(enemy)
                    if onEnemyDestroyed then
                        onEnemyDestroyed(enemy)
                    end
                end
                weapon.removeProjectile(weaponState, projectileIndex)
                return true
            end
        end
    )
end

-- Check enemy projectiles vs the player
---@param Enemies table
---@param player PlayerInstance
---@param onHit fun(proj: EnemyProjectile)
function Collision.checkEnemyProjectilesPlayer(Enemies, player, onHit)
    local projList = Enemies.getProjectiles()
    Collision.checkCollision(
        projList,
        { player },
        Enemies.getProjectileCollisionCircles,
        Player.getCollisionCircles,
        function(projectile, _, projectileIndex)
            Enemies.removeProjectile(projectileIndex)
            if onHit then
                onHit(projectile)
            end
            return true
        end
    )
end

-- Check player body vs enemy body (contact damage)
---@param player PlayerInstance
---@param Enemies table
---@param onCollision fun(enemy: table)
function Collision.checkPlayerEnemies(player, Enemies, onCollision)
    local enemyList = Enemies.getEnemies()
    Collision.checkCollision(
        enemyList,
        { player },
        Enemies.getCollisionCircles,
        Player.getCollisionCircles,
        function(enemy)
            if not enemy.destroying then
                Enemies.destroy(enemy)
                if onCollision then
                    onCollision(enemy)
                end
                return true
            end
        end
    )
end

return Collision

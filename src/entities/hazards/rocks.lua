local Rocks = {}

local Config = require("src.core.config.config")
local loadImagePair = require("src.shared.image_loader")

---@class RockInstance
---@field x number       center x
---@field y number       center y
---@field size number
---@field health number
---@field speed number
---@field image love.Image
---@field imageEmit love.Image
---@field angle number
---@field angleSpeed number
---@field destroying? boolean
---@field destroyWeapon? table
---@field explosionTimer? number
---@field explosionFrame? number

local spawnTimer = 0
local rockImages = {}
local rockEmissionImages = {}
local explosionFrames = {}
local explosionSFX = {}

-- Explosion animation settings
local EXPLOSION_FRAME_COUNT = 30
local EXPLOSION_FPS = 30
local EXPLOSION_FRAME_TIME = 1 / EXPLOSION_FPS

function Rocks.load()
    for i = 1, 5 do
        rockImages[i], rockEmissionImages[i] = loadImagePair("assets/rocks/rock" .. i .. ".png", 0.25)
    end
    for i = 1, EXPLOSION_FRAME_COUNT do
        explosionFrames[i] = love.graphics.newImage(string.format("assets/explosions/3/%04d.png", i))
    end
    for i = 1, 5 do
        table.insert(explosionSFX, love.audio.newSource("assets/sfx/rock_explode" .. i .. ".wav", "static"))
    end
end

---@return RockInstance[]
function Rocks.reset()
    spawnTimer = 0
    return {}
end

-- Mark a rock as destroying and start the explosion animation.
-- weapon is stored on the rock for potential future use.
---@param rock RockInstance
---@param weapon? table
function Rocks.destroy(rock, weapon)
    rock.destroying = true
    rock.destroyWeapon = weapon
    rock.explosionTimer = 0
    rock.explosionFrame = 1
    if #explosionSFX > 0 then
        explosionSFX[math.random(#explosionSFX)]:clone():play()
    end
end

-- Returns circles that approximate the visible rock body.
---@param rock RockInstance
---@return table[]
function Rocks.getCollisionCircles(rock)
    return {
        {
            x = rock.x,
            y = rock.y,
            r = rock.size * 0.42
        }
    }
end

---@param rocks RockInstance[]
---@param dt number
function Rocks.update(rocks, dt)
    spawnTimer = spawnTimer - dt
    if spawnTimer <= 0 then
        if math.random() < 0.10 then -- 10% chance
            local imgIdx = math.random(1, #rockImages)
            local img = rockImages[imgIdx]
            local imgEmit = rockEmissionImages[imgIdx]
            local s = math.random(20, 80) * Config.SCALE
            table.insert(rocks, {
                x = math.random(0, Config.GAME_WIDTH),
                y = -Config.GAME_HEIGHT / 2,
                size = s,
                health = s,
                speed = math.random(100, 300) * Config.SCALE,
                image = img,
                imageEmit = imgEmit,
                angleSpeed = (math.random() - 0.5) * 4,
                angle = math.random() * math.pi * 2
            })
        end
        spawnTimer = 0.3
    end

    for i = #rocks, 1, -1 do
        local rock = rocks[i]
        if rock.destroying then
            -- Advance explosion animation
            rock.explosionTimer = rock.explosionTimer + dt
            rock.explosionFrame = math.floor(rock.explosionTimer / EXPLOSION_FRAME_TIME) + 1
            -- Keep drifting in the rock's original direction
            rock.y = rock.y + rock.speed * dt
            -- Remove rock once all frames have played
            if rock.explosionFrame > EXPLOSION_FRAME_COUNT then
                table.remove(rocks, i)
            end
        else
            rock.y = rock.y + rock.speed * dt
            rock.angle = rock.angle + rock.angleSpeed * dt
        end
    end
end

---@param rocks RockInstance[]
---@param layers Layers
function Rocks.draw(rocks, layers)
    for _, rock in ipairs(rocks) do
        if rock.destroying then
            local function drawExplosion(tx, ty, angle, alpha)
                    local frame = math.min(rock.explosionFrame, EXPLOSION_FRAME_COUNT)
                    local img = explosionFrames[frame]
                    local iw, ih = img:getWidth(), img:getHeight()
                    local explosionSize = rock.size * 2
                    local scale = explosionSize / math.max(iw, ih)
                    love.graphics.setColor(1, 1, 1, alpha)
                    love.graphics.draw(img, tx, ty, 0, scale, scale, iw / 2, ih / 2)
                    love.graphics.setColor(1, 1, 1, 1)
                end
            layers.scene:add(function() drawExplosion(rock.x, rock.y, 0, 1) end)
            layers.emit:add(function () drawExplosion(rock.x, rock.y, 0, 1) end)
        else
            local function drawRock(tx, ty, angle, alpha, img)
                local iw, ih = img:getWidth(), img:getHeight()
                local scale = rock.size / math.max(iw, ih)
                love.graphics.setColor(1, 1, 1, alpha)
                love.graphics.draw(img, tx, ty, angle, scale, scale, iw / 2, ih / 2)
                love.graphics.setColor(1, 1, 1, 1)
            end

            layers.scene:add(function() drawRock(rock.x, rock.y, rock.angle, 1.0, rock.image) end)
            layers.emit:add(function() drawRock(rock.x, rock.y, rock.angle, 0.5, rock.imageEmit) end)
        end
    end
end

return Rocks

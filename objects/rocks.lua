local Rocks = {}

local Config = require("config")

---@class RockInstance
---@field x number
---@field y number
---@field size number
---@field health number
---@field speed number
---@field image love.Image
---@field imageIndex number
---@field rotation number
---@field rotSpeed number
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
        local src = love.graphics.newImage("objects/rock" .. i .. ".png")
        local sw, sh = src:getWidth(), src:getHeight()
        local dw, dh = math.floor(sw / 4), math.floor(sh / 4)
        local c = love.graphics.newCanvas(dw, dh)
        love.graphics.setCanvas(c)
        love.graphics.clear(0, 0, 0, 0)
        love.graphics.draw(src, 0, 0, 0, dw / sw, dh / sh)
        love.graphics.setCanvas()
        rockImages[i] = love.graphics.newImage(c:newImageData())

        -- Load emission texture if it exists, otherwise fall back to the regular image
        local emitPath = "objects/rock" .. i .. "_emit.png"
        local info = love.filesystem.getInfo(emitPath)
        if info then
            local esrc = love.graphics.newImage(emitPath)
            local esw, esh = esrc:getWidth(), esrc:getHeight()
            local edw, edh = math.floor(esw / 4), math.floor(esh / 4)
            local ec = love.graphics.newCanvas(edw, edh)
            love.graphics.setCanvas(ec)
            love.graphics.clear(0, 0, 0, 0)
            love.graphics.draw(esrc, 0, 0, 0, edw / esw, edh / esh)
            love.graphics.setCanvas()
            rockEmissionImages[i] = love.graphics.newImage(ec:newImageData())
        else
            rockEmissionImages[i] = rockImages[i]
        end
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

---@param rocks RockInstance[]
---@param dt number
function Rocks.update(rocks, dt)
    spawnTimer = spawnTimer - dt
    if spawnTimer <= 0 then
        if math.random() < 0.10 then -- 10% chance
            local imgIdx = math.random(1, #rockImages)
            local img = rockImages[imgIdx]
            local s = math.random(20, 80) * Config.SCALE
            table.insert(rocks, {
                x = math.random(0, Config.GAME_WIDTH),
                y = -Config.GAME_HEIGHT / 2,
                size = s,
                health = s,
                speed = math.random(100, 300) * Config.SCALE,
                image = img,
                imageIndex = imgIdx,
                rotation = math.random() * math.pi * 2,
                rotSpeed = (math.random() - 0.5) * 4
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
            rock.rotation = rock.rotation + rock.rotSpeed * dt
        end
    end
end

---@param rocks RockInstance[]
---@param layers Layers
function Rocks.draw(rocks, layers)
    for _, rock in ipairs(rocks) do
        if rock.destroying then
            local drawExplosion = function()
                local frame = math.min(rock.explosionFrame, EXPLOSION_FRAME_COUNT)
                local img = explosionFrames[frame]
                local iw, ih = img:getWidth(), img:getHeight()
                local explosionSize = rock.size * 2
                local scale = explosionSize / math.max(iw, ih)
                local cx = rock.x + rock.size / 2
                local cy = rock.y + rock.size / 2
                love.graphics.draw(img, cx, cy, 0, scale, scale, iw / 2, ih / 2)
            end

            layers.scene:add(drawExplosion)
            layers.emit:add(drawExplosion)
        else
            layers.scene:add(function()
                local img = rock.image
                local iw, ih = img:getWidth(), img:getHeight()
                local scale = rock.size / math.max(iw, ih)
                love.graphics.draw(img, rock.x + rock.size / 2, rock.y + rock.size / 2,
                    rock.rotation, scale, scale, iw / 2, ih / 2)
            end)
            layers.emit:add(function()
                local img = rockEmissionImages[rock.imageIndex] or rock.image
                local iw, ih = img:getWidth(), img:getHeight()
                local scale = rock.size / math.max(iw, ih)
                love.graphics.draw(img, rock.x + rock.size / 2, rock.y + rock.size / 2,
                    rock.rotation, scale, scale, iw / 2, ih / 2)
            end)
        end
    end
end

return Rocks

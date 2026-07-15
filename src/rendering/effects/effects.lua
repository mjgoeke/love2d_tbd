local Camera = require("lib.hump.camera")
local Config = require("src.core.config.config")

local Effects = {}

local cam
local screenShake = { time = 0, strength = 0, updateCounter = 0 }
local baseX, baseY

function Effects.reset()
    baseX = Config.GAME_WIDTH / 2
    baseY = Config.GAME_HEIGHT / 2
    cam = Camera(baseX, baseY)
    screenShake = { time = 0, strength = 0, updateCounter = 0 }
end

function Effects.update(dt)
    screenShake.time = math.max(0, screenShake.time - dt)
    screenShake.updateCounter = (screenShake.updateCounter + 1) % 5

    if screenShake.time > 0 and screenShake.updateCounter == 0 then
        local d = screenShake.strength * math.min(screenShake.time * 10, 1)
        cam:lookAt(baseX + math.random(-d, d), baseY + math.random(-d, d))
    elseif screenShake.time <= 0 then
        cam:lookAt(baseX, baseY)
    end
end

---@param time number
---@param strength number
function Effects.shakeScreen(time, strength)
    screenShake.time = time
    screenShake.strength = strength
end

function Effects.attach()
    cam:attach(0, 0, Config.GAME_WIDTH, Config.GAME_HEIGHT, true)
end

function Effects.detach()
    cam:detach()
end

function Effects.isShaking()
    return screenShake.time > 0
end

function Effects.getCamera()
    return cam
end

return Effects

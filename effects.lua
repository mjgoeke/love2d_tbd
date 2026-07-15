local Effects = {}

local screenShake = { time = 0, strength = 0, dx = 0, dy = 0, updateCounter = 0 }

function Effects.reset()
    screenShake = { time = 0, strength = 0, dx = 0, dy = 0, updateCounter = 0 }
end

function Effects.update(dt)
    screenShake.time = math.max(0, screenShake.time - dt)
    screenShake.updateCounter = (screenShake.updateCounter + 1) % 5
end

function Effects.shakeScreen(time, strength)
    screenShake.time = time
    screenShake.strength = strength
end

function Effects.applyShake()
    if screenShake.time > 0 and screenShake.updateCounter == 0 then
        local d = screenShake.strength * math.min(screenShake.time * 10, 1)
        screenShake.dx = math.random(-d, d)
        screenShake.dy = math.random(-d, d)
    end
    if screenShake.time > 0 then
        love.graphics.translate(screenShake.dx, screenShake.dy)
    end
end

function Effects.isShaking()
    return screenShake.time > 0
end

return Effects

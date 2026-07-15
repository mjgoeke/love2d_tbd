local Rocks = {}

local spawnTimer = 0
local rockImages = {}

function Rocks.load()
    for i = 1, 5 do
        rockImages[i] = love.graphics.newImage("objects/rock" .. i .. ".png")
    end
end

function Rocks.reset()
    spawnTimer = 0
    return {}
end

function Rocks.update(rocks, dt)
    spawnTimer = spawnTimer - dt
    if spawnTimer <= 0 then
        local img = rockImages[math.random(1, #rockImages)]
        local s = math.random(20, 80)
        table.insert(rocks, {
            x = math.random(0, 800),
            y = -20,
            size = s,
            health = s,
            speed = math.random(100, 300),
            image = img,
            rotation = math.random() * math.pi * 2,
            rotSpeed = (math.random() - 0.5) * 4
        })
        spawnTimer = 0.3
    end

    for i, rock in ipairs(rocks) do
        rock.y = rock.y + rock.speed * dt
        rock.rotation = rock.rotation + rock.rotSpeed * dt
    end
end

function Rocks.draw(rocks)
    for i, rock in ipairs(rocks) do
        local img = rock.image
        local iw, ih = img:getWidth(), img:getHeight()
        local scale = rock.size / math.max(iw, ih)
        love.graphics.draw(img, rock.x + rock.size / 2, rock.y + rock.size / 2,
            rock.rotation, scale, scale, iw / 2, ih / 2)
    end
end

return Rocks

local Rocks = {}

local spawnTimer = 0

function Rocks.reset()
    spawnTimer = 0
    return {}
end

function Rocks.update(rocks, dt)
    spawnTimer = spawnTimer - dt
    if spawnTimer <= 0 then
        table.insert(rocks, {
            x = math.random(0, 800),
            y = -20,
            size = 20,
            speed = math.random(100, 300)
        })
        spawnTimer = 0.3
    end

    for i, rock in ipairs(rocks) do
        rock.y = rock.y + rock.speed * dt
    end
end

function Rocks.draw(rocks)
    for i, rock in ipairs(rocks) do
        love.graphics.rectangle("fill", rock.x, rock.y, rock.size, rock.size)
    end
end

return Rocks

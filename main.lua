player = { x = 400, y = 500, size = 30, speed = 300, health = 100, dx = 0 }
rocks = {}
spawnTimer = 0
score = 0
screenShake_ = { time = 0, strength = 0, dx = 0, dy = 0, updateCounter = 0 }
overallRate = 1

function love.load()
    love.window.setMode(800, 600)
    math.randomseed(os.time())
    playerImages = {
        middle = love.graphics.newImage("player_b_m.png"),
        left1 = love.graphics.newImage("player_b_l1.png"),
        left2 = love.graphics.newImage("player_b_l2.png"),
        right1 = love.graphics.newImage("player_b_r1.png"),
        right2 = love.graphics.newImage("player_b_r2.png")
    }
    playerImage = playerImages.middle
    startGame()
end

function startGame()
    player = {
        x = 400,
        y = 500,
        size = 30,
        speed = 300,
        health = 100,
        dx = 0,
        maxDx = 400,
        acceleration = 1200
    }

    overallRate = 1
    rocks = {}
    score = 0
    spawnTimer = 0
    screenShake = { time = 0, strength = 0, dx = 0, dy = 0, updateCounter = 0 }
    gameOver = false
end

function love.update(dt)
    if gameOver then return end
    score = score + dt
    screenShake_.time = math.max(0, screenShake_.time - dt)
    screenShake_.updateCounter = (screenShake_.updateCounter + 1) % 5
    
    if love.keyboard.isDown("up") then
        player.y = player.y - player.speed * dt
    end
    
    -- Handle horizontal velocity
    if love.keyboard.isDown("left") then
        player.dx = math.max(-player.maxDx, player.dx - player.acceleration * dt)
    elseif love.keyboard.isDown("right") then
        player.dx = math.min(player.maxDx, player.dx + player.acceleration * dt)
    else
        -- Decelerate when no key is pressed
        if player.dx > 0 then
            player.dx = math.max(0, player.dx - player.acceleration * dt * 0.99)
        elseif player.dx < 0 then
            player.dx = math.min(0, player.dx + player.acceleration * dt * 0.99)
        end
    end
    
    -- Apply velocity
    player.x = player.x + player.dx * dt
    
    -- Update player image based on velocity
    local dxPercent = math.abs(player.dx) / player.maxDx
    if player.dx < -0.1 * player.maxDx then
        if dxPercent > 0.6 then
            playerImage = playerImages.left2
        else
            playerImage = playerImages.left1
        end
    elseif player.dx > 0.1 * player.maxDx then
        if dxPercent > 0.6 then
            playerImage = playerImages.right2
        else
            playerImage = playerImages.right1
        end
    else
        playerImage = playerImages.middle
    end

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

    for i, rock in ipairs(rocks) do
        if checkCollision(player, rock) then
            player.health = (player.health) - rock.speed * 0.1
            shakeScreen(1, rock.speed * 0.05)
            table.remove(rocks, i)

            if player.health <= 0 then
                gameOver = true
            end
        end
    end

end

function love.draw()
    love.graphics.push()

    if not gameOver and screenShake_.time > 0 and screenShake_.updateCounter == 0 then
        local d = screenShake_.strength * math.min(screenShake_.time * 10, 1)
        screenShake_.dx = math.random(-d, d)
        screenShake_.dy = math.random(-d, d)
    end
    if not gameOver and screenShake_.time > 0 then
        love.graphics.translate(screenShake_.dx, screenShake_.dy)
    end

    love.graphics.draw(playerImage, player.x, player.y)
    for i, rock in ipairs(rocks) do
        love.graphics.rectangle("fill", rock.x, rock.y, rock.size, rock.size)
    end

    love.graphics.pop()


    love.graphics.print("Score: " .. math.floor(score), 10, 10)
    love.graphics.print("Health: " .. player.health, 10, 30)
   
    if gameOver then
        love.graphics.print("Game Over - Press R to Restart", 250, 300)
    end

end

function love.keypressed(key)
    if gameOver and key == "r" then
        startGame()
    end
end

function shakeScreen(time, strength)
    screenShake_.time = time
    screenShake_.strength = strength
end

function checkCollision(a, b)
    return a.x < b.x + b.size and
           b.x < a.x + a.size and
           a.y < b.y + b.size and
           b.y < a.y + a.size
end

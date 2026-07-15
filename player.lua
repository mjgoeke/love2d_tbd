local Player = {}

Player.images = {}
Player.currentImage = nil

local defaultWeapon = nil

function Player.load(weapon)
    Player.images = {
        middle = love.graphics.newImage("player_b_m.png"),
        left1 = love.graphics.newImage("player_b_l1.png"),
        left2 = love.graphics.newImage("player_b_l2.png"),
        right1 = love.graphics.newImage("player_b_r1.png"),
        right2 = love.graphics.newImage("player_b_r2.png")
    }
    Player.currentImage = Player.images.middle
    defaultWeapon = weapon
end

function Player.create()
    local p = {
        x = 400,
        y = 500,
        size = 30,
        speed = 300,
        health = 100,
        dx = 0,
        maxDx = 400,
        acceleration = 1200,
        weapon = defaultWeapon,
        weaponState = nil
    }
    if p.weapon then
        p.weaponState = p.weapon.create(p)
    end
    return p
end

function Player.update(player, dt)
    -- Handle vertical movement
    if love.keyboard.isDown("up") then
        player.y = player.y - player.speed * dt
    end
    if love.keyboard.isDown("down") then
        player.y = player.y + player.speed * dt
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
            Player.currentImage = Player.images.left2
        else
            Player.currentImage = Player.images.left1
        end
    elseif player.dx > 0.1 * player.maxDx then
        if dxPercent > 0.6 then
            Player.currentImage = Player.images.right2
        else
            Player.currentImage = Player.images.right1
        end
    else
        Player.currentImage = Player.images.middle
    end

    -- Update weapon
    if player.weapon and player.weaponState then
        player.weapon.update(player.weaponState, player, dt)
    end
end

function Player.draw(player)
    local img = Player.currentImage
    local ox = img:getWidth() / 2
    local oy = img:getHeight() / 2
    love.graphics.draw(img, player.x, player.y, 0, 1, 1, ox, oy)
    if player.weapon and player.weaponState then
        player.weapon.draw(player.weaponState)
    end
end

return Player

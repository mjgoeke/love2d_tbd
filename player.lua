local Player = {}

local Config = require("config")
local Input = require("input")
local ExhaustParticleSystem = require("exhaust_particle_system")

Player.images = {}
Player.currentImage = nil

local defaultWeapon = nil

function Player.load(weapon)
    Player.images = {
        middle = love.graphics.newImage("assets/player/player_b_m.png"),
        left1 = love.graphics.newImage("assets/player/player_b_l1.png"),
        left2 = love.graphics.newImage("assets/player/player_b_l2.png"),
        right1 = love.graphics.newImage("assets/player/player_b_r1.png"),
        right2 = love.graphics.newImage("assets/player/player_b_r2.png")
    }
    Player.currentImage = Player.images.middle
    ExhaustParticleSystem.load()
    defaultWeapon = weapon
end

function Player.create()
    local p = {
        x = Config.GAME_WIDTH / 2,
        y = Config.GAME_HEIGHT * 0.83,
        size = 30 * Config.SCALE,
        speed = 325 * Config.SCALE,
        health = 100,
        dx = 0,
        dy = 0,
        maxDx = 600 * Config.SCALE,
        acceleration = 5000 * Config.SCALE,
        weapon = defaultWeapon,
        weaponState = nil,
        angle = 0,  -- rotation angle in radians (0 = facing up)
        exhaust = ExhaustParticleSystem.new()
    }
    if p.weapon then
        p.weaponState = p.weapon.create(p)
    end
    return p
end

function Player.update(player, dt)
    -- Get analog move vector (±1 for keyboard, fractional for stick)
    local mx, my = Input.get("move")

    player.dx = mx * 0.3 + player.dx *.8 -- simple smoothing for analog inputs 
    player.dy = my * 0.3 + player.dy *.8 -- simple smoothing for analog inputs 
    
    player.x = player.x + player.dx * player.speed * dt
    player.y = player.y + player.dy * player.speed * dt
    --player.x = player.x + mx * player.speed * dt
    --player.y = player.y + my * player.speed * dt
    
    -- Clamp player center within screen bounds
    player.x = math.max(0, math.min(Config.GAME_WIDTH, player.x))
    player.y = math.max(0, math.min(Config.GAME_HEIGHT, player.y))

    -- Update aim angle from right stick
    local ax, ay = Input.get("aim")
    if math.abs(ax) > 0 or math.abs(ay) > 0 then
        local target = math.atan2(ax, -ay)
        -- Shortest-path delta to avoid wraparound snap
        local diff = (target - player.angle + math.pi) % (2 * math.pi) - math.pi
        player.angle = player.angle + diff * .1
    end

    -- Determine banking based on movement relative to facing direction
    -- Project movement onto the player's local right axis (perpendicular to angle)
    local rightX = math.cos(player.angle)   -- right-pointing unit vector relative to facing
    local rightY = math.sin(player.angle)
    local strafe = mx * rightX + my * rightY  -- dot product: positive = moving right of facing dir

    if strafe < -0.1 then
        if strafe < -0.6 then
            Player.currentImage = Player.images.left2
        else
            Player.currentImage = Player.images.left1
        end
    elseif strafe > 0.1 then
        if strafe > 0.6 then
            Player.currentImage = Player.images.right2
        else
            Player.currentImage = Player.images.right1
        end
    else
        Player.currentImage = Player.images.middle
    end

    -- Update exhaust particles
    --local shouldEmit = (mx * math.sin(player.angle) + my * -math.cos(player.angle)) > 0.1
    local shouldEmit = math.abs(mx) + math.abs(my) > 0.1
    local emitX = player.x + math.sin(player.angle + math.pi) * player.size
    local emitY = player.y - math.cos(player.angle + math.pi) * player.size
    player.exhaust:update(dt, emitX, emitY, player.angle, shouldEmit)

    -- Update weapon
    if player.weapon and player.weaponState then
        player.weapon.update(player.weaponState, player, dt)
    end
end

function Player.draw(player)
    -- Draw weapon first so player ship renders on top
    if player.weapon and player.weaponState then
        player.weapon.draw(player.weaponState)
    end
    -- Draw exhaust particles behind the ship
    player.exhaust:draw()

    -- Draw player ship on top
    local img = Player.currentImage
    local iw, ih = img:getWidth(), img:getHeight()
    local s = player.size / math.max(iw, ih) * 3
    love.graphics.draw(img, player.x, player.y, player.angle, s, s, iw / 2, ih / 2)
end

return Player

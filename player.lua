local Player = {}

local Config = require("config")
local Input = require("input")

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
        x = Config.GAME_WIDTH / 2,
        y = Config.GAME_HEIGHT * 0.83,
        size = 30 * Config.SCALE,
        speed = 600 * Config.SCALE,
        health = 100,
        dx = 0,
        maxDx = 600 * Config.SCALE,
        acceleration = 5000 * Config.SCALE,
        weapon = defaultWeapon,
        weaponState = nil
    }
    if p.weapon then
        p.weaponState = p.weapon.create(p)
    end
    return p
end

function Player.update(player, dt)
    -- Get analog move vector (±1 for keyboard, fractional for stick)
    local mx, my = Input.get("move")

    -- Handle vertical movement (analog-scaled)
    player.x = player.x + mx * player.speed * dt
    player.y = player.y + my * player.speed * dt
    
    -- Clamp player center within screen bounds
    player.x = math.max(0, math.min(Config.GAME_WIDTH, player.x))
    player.y = math.max(0, math.min(Config.GAME_HEIGHT, player.y))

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
    -- Draw weapon first so player ship renders on top
    if player.weapon and player.weaponState then
        player.weapon.draw(player.weaponState)
    end
    local img = Player.currentImage
    local iw, ih = img:getWidth(), img:getHeight()
    local s = player.size / math.max(iw, ih) * 3
    love.graphics.draw(img, player.x, player.y, 0, s, s, iw / 2, ih / 2)
end

return Player

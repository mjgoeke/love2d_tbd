local Player = {}
local Beam = require("weapons.beam")

local Config = require("config")
local ExhaustParticleSystem = require("exhaust_particle_system")

local controlModes = {
    dualStick = require("controls_dualstick"),
    singleStick = require("controls_singlestick"),
}

Player.images = {}
Player.currentImage = nil
Player.controlMode = "dualStick"

local defaultWeapon = Beam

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

---@alias WeaponModule {create: (fun(player: PlayerInstance): WeaponState), update: (fun(state: WeaponState, player: PlayerInstance, dt: number)), fire: (fun(state: WeaponState, player: PlayerInstance)), draw: (fun(state: WeaponState)), getProjectiles: (fun(state: WeaponState): table[]), removeProjectile: (fun(state: WeaponState, i: number))}
---@alias WeaponState BeamState|LaserState|RadialLaserState

---@class PlayerInstance
---@field x number
---@field y number
---@field size number
---@field speed number
---@field health number
---@field dx number
---@field dy number
---@field maxDx number
---@field acceleration number
---@field weapon WeaponModule
---@field weaponState WeaponState?
---@field angle number
---@field exhaust ExhaustParticleSystem
---@return PlayerInstance
function Player.create()
    local p = {
        x = Config.GAME_WIDTH / 2,
        y = Config.GAME_HEIGHT * 0.83,
        size = 25 * Config.SCALE,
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
    p.weaponState = p.weapon.create(p)
    return p
end

---@param player PlayerInstance
function Player.update(player, dt)
    -- Delegate movement/aiming to the active control mode
    local controls = controlModes[Player.controlMode]
    local strafe, shouldEmit = controls.update(player, dt)

    -- Clamp player center within screen bounds
    player.x = math.max(0, math.min(Config.GAME_WIDTH, player.x))
    player.y = math.max(0, math.min(Config.GAME_HEIGHT, player.y))

    -- Determine banking based on strafe value from controls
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
    local emitX = player.x + math.sin(player.angle + math.pi) * player.size
    local emitY = player.y - math.cos(player.angle + math.pi) * player.size
    player.exhaust:update(dt, emitX, emitY, player.angle, shouldEmit)

    -- Update weapon
    if player.weapon and player.weaponState then
        player.weapon.update(player.weaponState, player, dt)
    end
end

---@param player PlayerInstance
---@param layers Layers
function Player.drawWeapon(player, layers)
    if player.weapon and player.weaponState then
        layers.scene:add(function()
            player.weapon.draw(player.weaponState)
        end)
        layers.emit:add(function()
            player.weapon.draw(player.weaponState)
        end)
    end
end

---@param player PlayerInstance
---@param layers Layers
function Player.drawExhaust(player, layers)
    layers.scene:add(function()
        player.exhaust:draw()
    end)
    layers.emit:add(function()
        player.exhaust:draw()
    end)
end

---@param player PlayerInstance
---@param layers Layers
function Player.drawShip(player, layers)
    layers.scene:add(function()
        local img = Player.currentImage
        local iw, ih = img:getWidth(), img:getHeight()
        local s = player.size / math.max(iw, ih) * 3
        love.graphics.draw(img, player.x, player.y, player.angle, s, s, iw / 2, ih / 2)
    end)
end

return Player
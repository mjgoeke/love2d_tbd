local Player = {}
local Beam = require("src.combat.weapons.beam")

local Config = require("src.core.config.config")
local ExhaustParticleSystem = require("src.entities.player.exhaust_particle_system")
local Time = require("src.shared.time")

local controlModes = {
    dualStick = require("src.entities.player.controls_dualstick"),
    singleStick = require("src.entities.player.controls_singlestick"),
}

Player.images = {}
Player.currentImage = nil
Player.controlMode = "dualStick"

local defaultWeapon = Beam

function Player.load(weapon)
    local names = {
        middle = "assets/player/player_b_m.png",
        left1  = "assets/player/player_b_l1.png",
        left2  = "assets/player/player_b_l2.png",
        right1 = "assets/player/player_b_r1.png",
        right2 = "assets/player/player_b_r2.png",
    }
    for key, path in pairs(names) do
        Player.images[key] = love.graphics.newImage(path)
    end
    Player.currentImage = Player.images.middle
    ExhaustParticleSystem.load()
    defaultWeapon = weapon
end

---@alias WeaponModule {create: (fun(): WeaponState), update: (fun(state: WeaponState, player: PlayerInstance, dt: number)), fire: (fun(state: WeaponState, player: PlayerInstance)), draw: (fun(state: WeaponState)), removeProjectile: (fun(state: WeaponState, i: number))}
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
---@field invulnTimers table<string, number>
---@field invulnFlags table<string, boolean>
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
        exhaust = ExhaustParticleSystem.new(),
        invulnTimers = {},
        invulnFlags = {},
    }
    p.weaponState = p.weapon.create()
    return p
end

local function ensureImagesLoaded()
    if not Player.images.middle then
        Player.load(defaultWeapon)
    end
    if not Player.currentImage then
        Player.currentImage = Player.images.middle
    end
end

local function normalizeWeaponState(weaponState)
    if not weaponState then
        return
    end
    if weaponState.projectiles == nil then
        if weaponState.bullets and weaponState.bullets.items then
            weaponState.projectiles = weaponState.bullets.items
        else
            weaponState.projectiles = {}
        end
    end
end

---@param player PlayerInstance
function Player.update(player, dt)
    ensureImagesLoaded()
    normalizeWeaponState(player.weaponState)
    for key, timeLeft in pairs(player.invulnTimers) do
        timeLeft = timeLeft - dt
        if timeLeft <= 0 then
            player.invulnTimers[key] = nil
        else
            player.invulnTimers[key] = timeLeft
        end
    end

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
---@param source string
---@param duration number
function Player.grantInvulnerability(player, source, duration)
    if duration <= 0 then
        return
    end
    local current = player.invulnTimers[source] or 0
    player.invulnTimers[source] = math.max(current, duration)
end

---@param player PlayerInstance
---@param source string
---@param enabled boolean
function Player.setInvulnerability(player, source, enabled)
    player.invulnFlags[source] = enabled == true
end

---@param player PlayerInstance
---@param source string
function Player.clearInvulnerability(player, source)
    player.invulnFlags[source] = nil
    player.invulnTimers[source] = nil
end

---@param player PlayerInstance
---@return boolean
function Player.isInvulnerable(player)
    for _, enabled in pairs(player.invulnFlags) do
        if enabled then
            return true
        end
    end
    for _, timeLeft in pairs(player.invulnTimers) do
        if timeLeft > 0 then
            return true
        end
    end
    return false
end

-- Returns 2 circles for the player ship body.
---@param player PlayerInstance
---@return table[]
function Player.getCollisionCircles(player)
    local s = player.size * 2.5
    local cx, cy = player.x, player.y

    local body = { x = cx, y = cy - s * 0.2, r = s * 0.15 }
    local wing = { x = cx, y = cy + s * 0.1, r = s * 0.275 }
    local wingLeft = { x = cx - s * 0.35, y = cy + s * 0.15, r = s * 0.1 }
    local wingRight = { x = cx + s * 0.35, y = cy + s * 0.15, r = s * 0.1 }
    local noseTip = { x = cx, y = cy - s * 0.375, r = s * 0.08 }

    return { body, wing, wingLeft, wingRight, noseTip }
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
    ensureImagesLoaded()
    local flashBright = Player.isInvulnerable(player) and (math.floor(Time.get() * 10) % 2 == 0)

    layers.scene:add(function()
        local img = Player.currentImage or Player.images.middle
        if not img then
            return
        end
        local iw, ih = img:getWidth(), img:getHeight()
        local s = player.size / math.max(iw, ih) * 3
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.draw(img, player.x, player.y, player.angle, s, s, iw / 2, ih / 2)
        if (flashBright) then
            love.graphics.setBlendMode("add")
            love.graphics.draw(img, player.x, player.y, player.angle, s, s, iw / 2, ih / 2)
            love.graphics.setBlendMode("alpha")
        end
        love.graphics.setColor(1, 1, 1, 1)
    end)
    layers.emit:add(function()
        local img = Player.currentImage or Player.images.middle
        if not img then
            return
        end
        local iw, ih = img:getWidth(), img:getHeight()
        local s = player.size / math.max(iw, ih) * 3
        love.graphics.setColor(0, 0, 0, 1)
        love.graphics.draw(img, player.x, player.y, player.angle, s, s, iw / 2, ih / 2)
        love.graphics.setColor(1, 1, 1, 1)
    end)
end

return Player
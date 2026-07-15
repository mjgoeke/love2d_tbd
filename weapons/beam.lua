local Beam = {}

local Config = require("config")
local Input = require("input")
local Trail = require("trail")
local BulletManager = require("bullet_manager")

---@class BeamState
---@field bullets BulletStore
---@field firing boolean
---@field focusTimer number
---@field focused boolean
---@field holdTimer number
---@field cooldownTimer number
---@field overheated boolean
---@field level number
---@field playerX number
---@field playerY number
---@field playerSize number
---@field playerAngle number
---@field trail Trail

-- Animation duration for the beam to narrow from full width to 2px
local FOCUS_TIME = 0.3
-- Beam color when focusing (bright white with some transparency)
local FOCUS_COLOR = {1, 1, 1, 0.6}
-- Beam color when active/damaging
local ACTIVE_COLOR = {0.8, 0.8, 1, 1}
-- Core glow color
local GLOW_COLOR = {0.7, 0.85, 1, 0.3}

local BEAM_MIN_WIDTH = 2 * Config.SCALE
-- Base damage per beam segment per 1/60th of a second; scaled by dt for framerate independence
local DAMAGE_PER_TICK = 2

-- Max hold time and cooldown
local BASE_MAX_HOLD = 0.5   -- seconds the beam can be held at level 1
local HOLD_PER_LEVEL = 0.25 -- extra hold time per level
local COOLDOWN_TIME = 0.5   -- seconds before beam can fire again

local beamSFX = nil
local beamStopSFX = nil

local RUMBLE_FIRE = 0.02
local RUMBLE_FIRE_TIME = 0.02
local RUMBLE_START = 0.2
local RUMBLE_START_TIME = 0.02
local RUMBLE_STOP = 0.2
local RUMBLE_STOP_TIME = 0.02
local RUMBLE_OVERHEAT = 0.55
local RUMBLE_OVERHEAT_TIME = 0.015

function Beam.load()
    beamSFX = love.audio.newSource("assets/sfx/beam.wav", "static")
    beamSFX:setVolume(0.5)
    beamStopSFX = love.audio.newSource("assets/sfx/beam_end.wav", "static")
    beamStopSFX:setVolume(0.1)
end

---@param player PlayerInstance
---@return BeamState
function Beam.create(player)
    local state
    state = {
        bullets = BulletManager.create(),
        firing = false,
        focusTimer = 0,    -- counts up to FOCUS_TIME
        focused = false,   -- true once narrowing animation is complete
        holdTimer = 0,     -- how long beam has been held
        cooldownTimer = 0, -- cooldown remaining before next use
        overheated = false,-- true when max hold exceeded
        level = 1,
        trail = Trail.new(function(x, y, angle, alpha)
            local beamLength = Config.GAME_WIDTH
            love.graphics.push()
            love.graphics.translate(x, y)
            love.graphics.rotate(angle)
            -- Ghost glow
            love.graphics.setColor(GLOW_COLOR[1], GLOW_COLOR[2], GLOW_COLOR[3], GLOW_COLOR[4] * alpha)
            love.graphics.rectangle("fill", -6 * Config.SCALE, -beamLength, 12 * Config.SCALE, beamLength)
            -- Ghost core
            love.graphics.setColor(ACTIVE_COLOR[1], ACTIVE_COLOR[2], ACTIVE_COLOR[3], alpha)
            love.graphics.rectangle("fill", -BEAM_MIN_WIDTH / 2, -beamLength, BEAM_MIN_WIDTH, beamLength)
            love.graphics.pop()
        end),
    }
    return state
end

Beam.maxLevel = 99

function Beam.fire(state, player)
    -- Beam fires continuously via update, no discrete fire action needed
end

---@param state BeamState
---@param player PlayerInstance
---@param dt number
function Beam.update(state, player, dt)
    -- Store player position for draw
    state.playerX = player.x
    state.playerY = player.y
    state.playerSize = player.size
    state.playerAngle = player.angle or 0

    -- Tick cooldown
    if state.cooldownTimer > 0 then
        state.cooldownTimer = state.cooldownTimer - dt
        if state.cooldownTimer <= 0 then
            state.cooldownTimer = 0
            state.overheated = false
        end
    end

    local maxHold = BASE_MAX_HOLD + HOLD_PER_LEVEL * (state.level - 1)

    if Input.down("fire") and not state.overheated then
        if not state.firing then
            state.firing = true
            state.focusTimer = 0
            state.focused = false
            state.holdTimer = 0
            BulletManager.clear(state.bullets)
            state.trail:reset()
            Input.vibrate(RUMBLE_START, RUMBLE_START, RUMBLE_START_TIME)
            if beamSFX then
                beamSFX:stop()
                beamSFX:play()
            end
        end

        -- Keep a light continuous rumble while firing.
        Input.vibrate(RUMBLE_FIRE, RUMBLE_FIRE, RUMBLE_FIRE_TIME)

        -- Record beam origin for trail
        state.trail:record(player.x, player.y, state.playerAngle)

        -- Track hold time
        state.holdTimer = state.holdTimer + dt
        if state.holdTimer >= maxHold then
            -- Overheated: force stop and start cooldown
            state.overheated = true
            state.cooldownTimer = COOLDOWN_TIME
            Input.vibrate(RUMBLE_OVERHEAT, RUMBLE_OVERHEAT, RUMBLE_OVERHEAT_TIME)
            if beamSFX then
                beamSFX:stop()
                if beamStopSFX then
                    beamStopSFX:stop()
                    beamStopSFX:play()
                end
            end
            state.firing = false
            state.focused = false
            state.focusTimer = 0
            state.holdTimer = 0
            BulletManager.clear(state.bullets)
            return
        end

        if not state.focused then
            state.focusTimer = state.focusTimer + dt
            if state.focusTimer >= FOCUS_TIME then
                state.focused = true
                state.focusTimer = FOCUS_TIME
            end
        end

        -- Loop the beam SFX: jump back to 2s when it reaches 6s
        if beamSFX and beamSFX:isPlaying() then
            if beamSFX:tell() >= 6 then
                beamSFX:seek(2)
            end
        end

        -- Subdivide beam into 40 slightly overlapping hitboxes along its length
        local angle = player.angle or 0
        local beamLength = (Config.GAME_WIDTH + Config.GAME_HEIGHT) * .707 
        local sinA = math.sin(angle)
        local cosA = math.cos(angle)
        local scaledDamage = DAMAGE_PER_TICK + DAMAGE_PER_TICK * state.level / 4
        local segments = 80
        local overlap = 0
        local beamProjectiles = {}
        for i = 0, segments - 1 do
            local t = i / segments
            local sx = player.x + sinA * (t * beamLength)
            local sy = player.y - cosA * (t * beamLength)
            local ex = player.x + sinA * ((t + 1 / segments) * beamLength)
            local ey = player.y - cosA * ((t + 1 / segments) * beamLength)
            local bx = math.min(sx, ex) - BEAM_MIN_WIDTH / 2
            local by = math.min(sy, ey) - BEAM_MIN_WIDTH / 2
            local bw = math.abs(ex - sx) + BEAM_MIN_WIDTH
            local bh = math.abs(ey - sy) + BEAM_MIN_WIDTH
            beamProjectiles[i + 1] = {
                x = bx - overlap,
                y = by - overlap,
                w = bw + overlap * 2,
                h = bh + overlap * 2,
                size = BEAM_MIN_WIDTH,
                damage = scaledDamage * dt * 60
            }
        end
        BulletManager.set(state.bullets, beamProjectiles)
    else
        if state.firing and beamSFX then
            beamSFX:stop()
            if beamStopSFX then
                beamStopSFX:stop()
                beamStopSFX:play()
            end
        end
        if state.firing then
            -- Start cooldown when releasing normally too
            state.cooldownTimer = COOLDOWN_TIME
            Input.vibrate(RUMBLE_STOP, RUMBLE_STOP, RUMBLE_STOP_TIME)
        end
        state.firing = false
        state.focused = false
        state.focusTimer = 0
        state.holdTimer = 0
        BulletManager.clear(state.bullets)
    end
end

---@param state BeamState
function Beam.draw(state)
    if not state.firing then return end

    -- Focus rectangle: full player-size width → 0 over FOCUS_TIME
    if not state.focused then
        local t = state.focusTimer / FOCUS_TIME  -- 0 → 1
        local halfW = state.playerSize * (1 - t)
        local beamLength = Config.GAME_WIDTH
        love.graphics.push()
        love.graphics.translate(state.playerX, state.playerY)
        love.graphics.rotate(state.playerAngle)
        love.graphics.setColor(FOCUS_COLOR)
        love.graphics.rectangle("fill", -halfW, -beamLength, halfW * 2, beamLength)
        love.graphics.pop()
    end

    state.trail:draw()
    love.graphics.setColor(1, 1, 1)
end

---@param state BeamState
function Beam.upgrade(state)
    state.level = state.level + 1
    return true
end

---@param state BeamState
function Beam.getProjectiles(state)
    return BulletManager.list(state.bullets)
end

function Beam.removeProjectile(state, i)
    -- Beam doesn't get consumed on hit; it persists while firing
    -- Don't remove - just no-op so the beam stays
end

return Beam

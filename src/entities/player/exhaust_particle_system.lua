local ParticleSystem = require("src.shared.particle_system")
local Config = require("src.core.config.config")

---@class ExhaustParticleSystem
---@field ps ParticleSystem
---@field emitTimer number
local ExhaustParticleSystem = {}
ExhaustParticleSystem.__index = ExhaustParticleSystem

local exhaustImage = nil

local PARTICLE_COUNT = 20
local PARTICLE_LIFETIME = 0.4
local EMIT_INTERVAL = PARTICLE_LIFETIME / PARTICLE_COUNT
local PARTICLE_SPEED = 200 * Config.SCALE
local PARTICLE_SPREAD = 12 * Config.SCALE   -- lateral randomness
local PARTICLE_START_SIZE = 25 * Config.SCALE
local PARTICLE_END_SIZE = 1 * Config.SCALE

function ExhaustParticleSystem.load()
    exhaustImage = love.graphics.newImage("assets/player/exhaust/exhaust_1.png")
end

---@return ExhaustParticleSystem
function ExhaustParticleSystem.new()
    local self = setmetatable({}, ExhaustParticleSystem)
    self.ps = ParticleSystem.new(PARTICLE_COUNT)
    self.emitTimer = 0
    return self
end

function ExhaustParticleSystem:update(dt, px, py, angle, emit)
    self.emitTimer = self.emitTimer + dt

    -- Emit new particles at steady rate
    while self.emitTimer >= EMIT_INTERVAL and emit do
        self.emitTimer = self.emitTimer - EMIT_INTERVAL

        -- Spawn at the back of the ship (opposite of facing direction)
        local backDirX = math.sin(angle + math.pi)
        local backDirY = -math.cos(angle + math.pi)

        -- Small random lateral offset
        local rightX = math.cos(angle)
        local rightY = math.sin(angle)
        local spread = (math.random() - 0.5) * PARTICLE_SPREAD

        self.ps:emit({
            x = px + spread * rightX,
            y = py + spread * rightY,
            mx = backDirX * PARTICLE_SPEED + (math.random() - 0.5) * 200 * Config.SCALE,
            my = backDirY * PARTICLE_SPEED + (math.random() - 0.5) * 200 * Config.SCALE,
            size = PARTICLE_START_SIZE + (math.random() - 0.5) * 20 * Config.SCALE,
            angle = math.random() * math.pi * 2,
            angularVelocity = (math.random() - 0.5) * 10,
            opacity = math.random(),
        })
    end

    -- Update particles: shrink, fade, kill when expired
    self.ps:update(dt, function(p, dt)
        local life = p.t / PARTICLE_LIFETIME
        if life >= 1 then return false end
        p.size = PARTICLE_START_SIZE + (PARTICLE_END_SIZE - PARTICLE_START_SIZE) * life
        p.opacity = 1 - life
        return true
    end)
end

function ExhaustParticleSystem:draw()
    if not exhaustImage then return end
    local iw, ih = exhaustImage:getWidth(), exhaustImage:getHeight()
    for _, p in ipairs(self.ps:getParticles()) do
        local s = p.size / math.max(iw, ih)
        love.graphics.setColor(1, 1, 1, p.opacity)
        love.graphics.draw(exhaustImage, p.x, p.y, p.angle, s, s, iw / 2, ih / 2)
    end
    love.graphics.setColor(1, 1, 1, 1)
end

return ExhaustParticleSystem

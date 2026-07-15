local ParticleSystem = {}
ParticleSystem.__index = ParticleSystem

function ParticleSystem.new(maxParticles)
    local self = setmetatable({}, ParticleSystem)
    self.maxParticles = maxParticles or 20
    self.particles = {}
    return self
end

-- Add a particle with x, y, mx, my, size, opacity, t
function ParticleSystem:emit(props)
    if #self.particles >= self.maxParticles then
        -- Recycle the oldest particle
        table.remove(self.particles, 1)
    end
    table.insert(self.particles, {
        x = props.x or 0,
        y = props.y or 0,
        mx = props.mx or 0,
        my = props.my or 0,
        angle = props.angle or 0,
        angularVelocity = props.angularVelocity or 0,
        size = props.size or 1,
        opacity = props.opacity or 1,
        t = 0
    })
end

-- Update all particles; `updateFn(particle, dt)` should return false to kill
function ParticleSystem:update(dt, updateFn)
    for i = #self.particles, 1, -1 do
        local p = self.particles[i]
        p.t = p.t + dt
        p.x = p.x + p.mx * dt
        p.y = p.y + p.my * dt
        p.angle = p.angle + (p.angularVelocity or 0) * dt
        if updateFn and not updateFn(p, dt) then
            table.remove(self.particles, i)
        end
    end
end

function ParticleSystem:clear()
    self.particles = {}
end

function ParticleSystem:getParticles()
    return self.particles
end

return ParticleSystem

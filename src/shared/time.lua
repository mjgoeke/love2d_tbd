local Time = {}

local elapsed = 0

function Time.update(dt)
    elapsed = elapsed + dt
end

function Time.get()
    return elapsed
end

function Time.reset()
    elapsed = 0
end

return Time
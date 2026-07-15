--- A simple draw queue that collects draw calls and flushes them in order.
---@class Layer
---@field queue function[]
local Layer = {}
Layer.__index = Layer

---@return Layer
function Layer.new()
    return setmetatable({ queue = {} }, Layer)
end

---@param fn function
function Layer:add(fn)
    self.queue[#self.queue + 1] = fn
end

function Layer:flush()
    for i = 1, #self.queue do
        self.queue[i]()
    end
    self.queue = {}
end

return Layer
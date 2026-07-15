--- Load an image and its emission counterpart.
--- If no _emit file exists, constructs one by keeping the original alpha
--- but setting RGB to (0, 0, 0).
---
---@param path string       e.g. "assets/rocks/rock1.png"
---@param scale? number     downsample factor (default 1, e.g. 0.25 for quarter-size)
---@return love.Image main, love.Image emit
local function loadImagePair(path, scale)
    scale = scale or 1
    local src = love.graphics.newImage(path)
    local sw, sh = src:getWidth(), src:getHeight()
    local dw, dh = math.floor(sw * scale), math.floor(sh * scale)

    -- Draw scaled main image
    local mc = love.graphics.newCanvas(dw, dh)
    love.graphics.setCanvas(mc)
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.draw(src, 0, 0, 0, dw / sw, dh / sh)
    love.graphics.setCanvas()
    local main = love.graphics.newImage(mc:newImageData())

    -- Try loading a dedicated emit texture
    local emitPath = path:gsub("%.png$", "_emit.png")
    local info = love.filesystem.getInfo(emitPath)
    local emit
    if info then
        local esrc = love.graphics.newImage(emitPath)
        local esw, esh = esrc:getWidth(), esrc:getHeight()
        local edw, edh = math.floor(esw * scale), math.floor(esh * scale)
        local ec = love.graphics.newCanvas(edw, edh)
        love.graphics.setCanvas(ec)
        love.graphics.clear(0, 0, 0, 0)
        love.graphics.draw(esrc, 0, 0, 0, edw / esw, edh / esh)
        love.graphics.setCanvas()
        emit = love.graphics.newImage(ec:newImageData())
    else
        -- Construct emit: black silhouette preserving original alpha
        local data = mc:newImageData()
        data:mapPixel(function(x, y, r, g, b, a)
            return 0, 0, 0, a
        end)
        emit = love.graphics.newImage(data)
    end

    return main, emit
end

return loadImagePair

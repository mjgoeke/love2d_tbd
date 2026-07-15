local Collision = require("src.combat.collision.collision")
local Config = require("src.core.config.config")
local Player = require("src.entities.player.player")
local Rocks = require("src.entities.hazards.rocks")

local Debug = {}

local debugMode = 0;
local showFps = false
local showBoxes = false
local showMagnification = false
local magnifyShader = nil

function Debug.load()
    magnifyShader = love.graphics.newShader("assets/shaders/magnify_debug.glsl")
    magnifyShader:send("threshold", 0.95)
end

function Debug.toggle()
    debugMode = (debugMode + 1) % 4
    showFps = debugMode == 1
    showBoxes = debugMode == 2
    showMagnification = debugMode == 3
    if showFps then
        love.window.setVSync(0)
    else
        love.window.setVSync(1)
    end
end

function Debug.isEnabled()
    return debugMode ~= 0
end

local function drawCircle(x, y, r)
    -- Fill
    love.graphics.setColor(1, 0, 0, 0.25)
    love.graphics.circle("fill", x, y, r)
    -- Border
    love.graphics.setColor(1, 0, 0, 0.5)
    love.graphics.setLineWidth(1)
    love.graphics.circle("line", x, y, r)
    love.graphics.setColor(1, 1, 1, 1)
end

-- Draw the player's collision circles
---@param player PlayerInstance
function Debug.drawPlayer(player)
    if not showBoxes then return end
    local circles = Player.getCollisionCircles(player)
    for _, c in ipairs(circles) do
        drawCircle(c.x, c.y, c.r)
    end
end

-- Draw all rock hit circles (skip destroying rocks)
---@param rocks RockInstance[]
function Debug.drawRocks(rocks)
    if not showBoxes then return end
    for _, rock in ipairs(rocks) do
        if not rock.destroying then
            local circles = Rocks.getCollisionCircles(rock)
            for _, c in ipairs(circles) do
                drawCircle(c.x, c.y, c.r)
            end
        end
    end
end

-- Draw collision circles for all player projectiles
function Debug.drawProjectiles(weapon, weaponState)
    if not showBoxes then return end
    if not weapon or not weaponState then return end
    local projectiles = weapon.getProjectiles(weaponState)
    for _, proj in ipairs(projectiles) do
        local c = Collision.getProjectileCircle(proj)
        drawCircle(c.x, c.y, c.r)
    end
end

-- Draw enemy hit circles and their projectile circles
function Debug.drawEnemies(Enemies)
    if not showBoxes then return end
    local enemyList = Enemies.getEnemies()
    for _, e in ipairs(enemyList) do
        if not e.destroying then
            local circles = Enemies.getCollisionCircles(e)
            for _, c in ipairs(circles) do
                drawCircle(c.x, c.y, c.r)
            end
        end
    end
    local projList = Enemies.getProjectiles()
    for _, p in ipairs(projList) do
        local circles = Enemies.getProjectileCollisionCircles(p)
        for _, c in ipairs(circles) do
            drawCircle(c.x, c.y, c.r)
        end
    end
end

-- Draw frame budget bar and FPS text in top-right corner
function Debug.drawFPS()
    if not showFps then return end
    local dt = love.timer.getDelta()
    local frameMs = dt * 1000
    local budget = 16.67  -- 60fps target
    local usage = math.min(frameMs / budget, 1.0)  -- clamp to 100%

    local barWidth = 8
    local barHeight = Config.GAME_HEIGHT
    local barX = Config.GAME_WIDTH - barWidth
    local barY = 0

    -- Background (dark)
    love.graphics.setColor(0.15, 0.15, 0.15, 0.7)
    love.graphics.rectangle("fill", barX, barY, barWidth, barHeight)

    -- Filled portion from bottom
    local fillHeight = barHeight * usage
    local fillY = barY + barHeight - fillHeight

    -- Color based on usage
    if usage < 0.5 then
        love.graphics.setColor(0, 1, 0, 0.8)
    elseif usage < 0.8 then
        love.graphics.setColor(1, 1, 0, 0.8)
    else
        love.graphics.setColor(1, 0, 0, 0.8)
    end
    love.graphics.rectangle("fill", barX, fillY, barWidth, fillHeight)

    -- Border
    love.graphics.setColor(1, 1, 1, 0.4)
    love.graphics.setLineWidth(1)
    love.graphics.rectangle("line", barX, barY, barWidth, barHeight)

    -- FPS text
    local fps = love.timer.getFPS()
    local text = "FPS: " .. tostring(fps)
    local font = love.graphics.getFont()
    local textWidth = font:getWidth(text)
    local textX = Config.GAME_WIDTH - barWidth - textWidth - 8
    local textY = 4
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.print(text, textX, textY)
    love.graphics.setColor(1, 1, 1, 1)
end

local _origDraw = nil

-- Activate the magnification-detection shader (call before drawing game objects)
-- Wraps love.graphics.draw to send texture dimensions per draw call.
function Debug.attachMagnifyShader()
    if showMagnification and magnifyShader then
        love.graphics.setShader(magnifyShader)
        if not _origDraw then
            _origDraw = love.graphics.draw
        end
        ---@diagnostic disable-next-line: duplicate-set-field
        love.graphics.draw = function(drawable, ...)
            -- Send texture dimensions if the drawable is an Image or Canvas
            if drawable.getDimensions then
                local w, h = drawable:getDimensions()
                magnifyShader:send("tex_dimensions", {w, h})
            end
            _origDraw(drawable, ...)
        end
    end
end

-- Deactivate the magnification-detection shader (call after drawing game objects)
function Debug.detachMagnifyShader()
    if showMagnification and magnifyShader then
        love.graphics.setShader()
        if _origDraw then
            love.graphics.draw = _origDraw
        end
    end
end

return Debug

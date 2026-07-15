local Config = require("config")
local Layer = require("renderer.layer")

---@class Layers
---@field scene Layer
---@field emit  Layer

local Renderer = {}

---@type Layers
Renderer.layers = nil

local GAME_W = Config.GAME_WIDTH    -- 640
local GAME_H = Config.GAME_HEIGHT   -- 360

local scene, emission, blurTemp
local blurShader
local BLOOM_INTENSITY = 1  -- number of additive passes (higher = brighter bloom)

-- Motion-blur state (accumulation buffer, purely post-process)
local prevFrames = {}           -- ring buffer of history canvases
local HISTORY_COUNT = 6        -- number of past frames to track
local historyIndex  = 0         -- current write position in ring buffer
local historyFilled = 0         -- how many history slots contain valid data
local motionBlurTemp
local motionBlurEnabled    = false
local motionBlurDebug      = false  -- when true, skip the sharp frame to see only ghosts
local MOTION_BLUR_BASE_ALPHA = 0.1  -- opacity of the most recent ghost
local MOTION_BLUR_ALPHA_STEP = MOTION_BLUR_BASE_ALPHA/HISTORY_COUNT  -- opacity drop per older layer

function Renderer.init()
    Renderer.layers = {
        scene = Layer.new(),
        emit  = Layer.new(),
    }

    scene    = love.graphics.newCanvas(GAME_W, GAME_H)
    emission = love.graphics.newCanvas(GAME_W, GAME_H)
    blurTemp = love.graphics.newCanvas(GAME_W, GAME_H)

    blurShader = love.graphics.newShader("assets/shaders/blur.glsl")

    -- Motion blur resources
    for i = 1, HISTORY_COUNT do
        prevFrames[i] = love.graphics.newCanvas(GAME_W, GAME_H)
    end
    motionBlurTemp = love.graphics.newCanvas(GAME_W, GAME_H)
    historyIndex  = 0
    historyFilled = 0
end

---------------------------------------------------------------------------
-- 1. Render the full scene into the scene canvas
---------------------------------------------------------------------------
function Renderer.renderScene()
    love.graphics.setCanvas(scene)
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.setBlendMode("alpha")
    Renderer.layers.scene:flush()
    love.graphics.setCanvas()
end

---------------------------------------------------------------------------
-- 2. Render glow sources into the half-res emission canvas
---------------------------------------------------------------------------
function Renderer.renderEmission()
    love.graphics.setCanvas(emission)
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.setBlendMode("alpha")
    Renderer.layers.emit:flush()
    love.graphics.setCanvas()
end

---------------------------------------------------------------------------
-- 3. Two-pass Gaussian blur on the emission canvas
--    emission → blurTemp (horizontal)
--    blurTemp → emission (vertical)
---------------------------------------------------------------------------
function Renderer.applyBloom()
    love.graphics.setShader(blurShader)

    -- Horizontal pass: emission → blurTemp
    blurShader:send("direction", {1.0, 0.0})
    blurShader:send("resolution", {GAME_W, GAME_H})
    love.graphics.setCanvas(blurTemp)
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.setBlendMode("alpha", "premultiplied")
    love.graphics.draw(emission, 0, 0)

    -- Vertical pass: blurTemp → emission
    blurShader:send("direction", {0.0, 1.0})
    love.graphics.setCanvas(emission)
    love.graphics.clear(0, 0, 0, 0)
    love.graphics.draw(blurTemp, 0, 0)

    love.graphics.setShader()
    love.graphics.setCanvas()
end

---------------------------------------------------------------------------
-- 3b. Accumulation-buffer motion blur (post-process, toggle-able)
--     Draws history frames oldest-to-newest behind the current scene
--     with linearly decreasing opacity to leave smeary trails.
---------------------------------------------------------------------------
function Renderer.applyMotionBlur()
    if not motionBlurEnabled then return end

    -- Push current scene into the ring buffer
    historyIndex = (historyIndex % HISTORY_COUNT) + 1
    love.graphics.setCanvas(prevFrames[historyIndex])
    love.graphics.setBlendMode("replace", "premultiplied")
    love.graphics.draw(scene, 0, 0)
    love.graphics.setCanvas()
    historyFilled = math.min(historyFilled + 1, HISTORY_COUNT)

    -- Need at least 2 frames to show a trail
    if historyFilled < 2 then return end

    -- Build composite: start with a black canvas, paint history oldest→newest,
    -- then the sharp current frame on top at full opacity.
    love.graphics.setCanvas(motionBlurTemp)
    love.graphics.clear(0, 0, 0, 1)

    local ghostCount = historyFilled - 1
    for step = ghostCount, 1, -1 do
        -- step = ghostCount is the oldest, step = 1 is the most recent ghost
        local idx = ((historyIndex - 1 - step) % HISTORY_COUNT) + 1
        local alpha = math.max(0, MOTION_BLUR_BASE_ALPHA - (step - 1) * MOTION_BLUR_ALPHA_STEP)
        if alpha > 0 then
            love.graphics.setBlendMode("alpha")
            if motionBlurDebug then
                love.graphics.setColor(1, 0, 1, alpha) -- magenta tint for debugging
            else
                love.graphics.setColor(1, 1, 1, alpha)
            end
            love.graphics.draw(prevFrames[idx], 0, 0)
        end
    end

    -- Current frame on top (skip in debug mode to isolate ghosts)
    --if not motionBlurDebug then
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.setBlendMode("alpha")
        love.graphics.draw(scene, 0, 0)
    --end

    love.graphics.setBlendMode("alpha")
    love.graphics.setCanvas()

    -- Swap so `scene` now holds the composited result
    scene, motionBlurTemp = motionBlurTemp, scene
end

---------------------------------------------------------------------------
-- Motion blur public helpers
---------------------------------------------------------------------------
function Renderer.toggleMotionBlur()
    motionBlurEnabled = not motionBlurEnabled
    if motionBlurEnabled then
        historyFilled = 0
        historyIndex  = 0
    end
end

function Renderer.isMotionBlurEnabled()
    return motionBlurEnabled
end

function Renderer.toggleMotionBlurDebug()
    motionBlurDebug = not motionBlurDebug
end

---------------------------------------------------------------------------
-- 4. Composite: draw scene then additively blend the blurred emission on top
---------------------------------------------------------------------------
function Renderer.composite()
    -- Black background (scene now has transparent bg for motion blur support)
    love.graphics.setColor(0, 0, 0, 1)
    love.graphics.rectangle("fill", 0, 0, GAME_W, GAME_H)
    love.graphics.setColor(1, 1, 1, 1)

    -- Draw the scene canvas (full res)
    love.graphics.setBlendMode("alpha", "premultiplied")
    love.graphics.draw(scene, 0, 0)

    -- Additively blend the bloom on top, scaled back to full res
    love.graphics.setBlendMode("add")
    for i = 1, BLOOM_INTENSITY do
        love.graphics.draw(emission, 0, 0)
    end

    -- Reset blend mode
    love.graphics.setBlendMode("alpha")
end

---------------------------------------------------------------------------
-- Full pipeline in one call
---------------------------------------------------------------------------
function Renderer.drawWorld()
    -- Save whatever canvas push has active (so we can restore it for compositing)
    local previousCanvas = love.graphics.getCanvas()

    Renderer.renderScene()
    Renderer.renderEmission()
    Renderer.applyMotionBlur()
    Renderer.applyBloom()

    -- Restore push's canvas before compositing onto it
    love.graphics.setCanvas(previousCanvas)
    Renderer.composite()
end

return Renderer

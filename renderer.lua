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

-- Motion-blur state (optical-flow based, purely post-process)
local prevFrame, velocityBuf, motionBlurTemp
local motionEstimateShader, motionBlurShader, velocityDebugShader
local motionBlurEnabled    = true
local motionBlurDebug      = false
local motionBlurFirstFrame = true
local MOTION_BLUR_STRENGTH = 2.0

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
    prevFrame      = love.graphics.newCanvas(GAME_W, GAME_H)
    motionBlurTemp = love.graphics.newCanvas(GAME_W, GAME_H)
    velocityBuf    = love.graphics.newCanvas(GAME_W, GAME_H, {format = "rgba16f"})
    motionEstimateShader = love.graphics.newShader("assets/shaders/motion_estimate.glsl")
    motionBlurShader     = love.graphics.newShader("assets/shaders/motion_blur.glsl")
    velocityDebugShader  = love.graphics.newShader("assets/shaders/velocity_debug.glsl")
    motionBlurFirstFrame = true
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
-- 3b. Optical-flow motion blur (post-process, toggle-able)
--     Pass 1 – estimate per-pixel velocity via Lucas-Kanade
--     Pass 2 – directional blur along estimated vectors
---------------------------------------------------------------------------
function Renderer.applyMotionBlur()
    if not motionBlurEnabled then return end

    -- Flatten scene onto an opaque copy for flow estimation
    -- (scene has alpha=0 background, flow needs solid pixels)
    love.graphics.setCanvas(motionBlurTemp)
    love.graphics.clear(0, 0, 0, 1)
    love.graphics.setBlendMode("alpha")
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(scene, 0, 0)
    love.graphics.setCanvas()

    -- First frame: seed the history buffer and skip the blur
    if motionBlurFirstFrame then
        motionBlurFirstFrame = false
        love.graphics.setCanvas(prevFrame)
        love.graphics.setBlendMode("replace", "premultiplied")
        love.graphics.draw(motionBlurTemp, 0, 0)
        love.graphics.setBlendMode("alpha")
        love.graphics.setCanvas()
        return
    end

    -- Pass 1: estimate motion vectors (opaque scene vs prevFrame → velocityBuf)
    love.graphics.setShader(motionEstimateShader)
    motionEstimateShader:send("prevFrame", prevFrame)
    motionEstimateShader:send("texelSize", {1.0 / GAME_W, 1.0 / GAME_H})
    love.graphics.setCanvas(velocityBuf)
    love.graphics.clear(0, 0, 0, 1)
    love.graphics.setBlendMode("replace", "premultiplied")
    love.graphics.draw(motionBlurTemp, 0, 0)
    love.graphics.setShader()

    -- Save current opaque frame for next frame's estimation
    love.graphics.setCanvas(prevFrame)
    love.graphics.setBlendMode("replace", "premultiplied")
    love.graphics.draw(motionBlurTemp, 0, 0)

    -- Pass 2: directional blur, or velocity visualisation in debug mode
    if motionBlurDebug then
        -- Debug: render velocity buffer as colour onto motionBlurTemp
        love.graphics.setShader(velocityDebugShader)
        velocityDebugShader:send("scale", 100.0)
        love.graphics.setCanvas(motionBlurTemp)
        love.graphics.clear(0, 0, 0, 1)
        love.graphics.setBlendMode("replace", "premultiplied")
        love.graphics.draw(velocityBuf, 0, 0)
        love.graphics.setShader()
    else
        -- Normal: directional blur (opaque scene + velocityBuf → motionBlurTemp)
        love.graphics.setShader(motionBlurShader)
        motionBlurShader:send("velocityTex", velocityBuf)
        motionBlurShader:send("strength", MOTION_BLUR_STRENGTH)
        love.graphics.setCanvas(motionBlurTemp)
        love.graphics.clear(0, 0, 0, 1)
        love.graphics.setBlendMode("replace", "premultiplied")
        love.graphics.draw(scene, 0, 0)
        love.graphics.setShader()
    end

    love.graphics.setBlendMode("alpha")
    love.graphics.setCanvas()

    -- Swap so `scene` now holds the blurred result
    scene, motionBlurTemp = motionBlurTemp, scene
end

---------------------------------------------------------------------------
-- Motion blur public helpers
---------------------------------------------------------------------------
function Renderer.toggleMotionBlur()
    motionBlurEnabled = not motionBlurEnabled
    if motionBlurEnabled then
        motionBlurFirstFrame = true
    end
end

function Renderer.isMotionBlurEnabled()
    return motionBlurEnabled
end

function Renderer.toggleMotionBlurDebug()
    motionBlurDebug = not motionBlurDebug
end

function Renderer.isMotionBlurDebug()
    return motionBlurDebug
end

function Renderer.getMotionBlurStrength()
    return MOTION_BLUR_STRENGTH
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

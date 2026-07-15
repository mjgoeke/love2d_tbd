local Config = require("src.core.config.config")
local Layer = require("src.rendering.layer")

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

function Renderer.init()
    Renderer.layers = {
        scene = Layer.new(),
        emit  = Layer.new(),
    }

    scene    = love.graphics.newCanvas(GAME_W, GAME_H)
    emission = love.graphics.newCanvas(GAME_W, GAME_H)
    blurTemp = love.graphics.newCanvas(GAME_W, GAME_H)

    blurShader = love.graphics.newShader("assets/shaders/blur.glsl")
end

---------------------------------------------------------------------------
-- 1. Render the full scene into the scene canvas
---------------------------------------------------------------------------
function Renderer.renderScene()
    love.graphics.setCanvas(scene)
    love.graphics.clear(0, 0, 0, 1)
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
-- 4. Composite: draw scene then additively blend the blurred emission on top
---------------------------------------------------------------------------
function Renderer.composite()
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
    Renderer.applyBloom()

    -- Restore push's canvas before compositing onto it
    love.graphics.setCanvas(previousCanvas)
    Renderer.composite()
end

return Renderer

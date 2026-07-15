local Player = require("player")
local Rocks = require("rocks")
local Effects = require("effects")
local Collision = require("collision")
local UI = require("ui")
local Laser = require("weapons.laser")

local player
local rocks
local score
local gameOver

-- Virtual resolution (game designs to this)
local GAME_WIDTH = 800
local GAME_HEIGHT = 600
local canvas
local scale = 1
local offsetX = 0
local offsetY = 0

local function updateScale()
    local windowW, windowH = love.graphics.getDimensions()
    scale = math.min(windowW / GAME_WIDTH, windowH / GAME_HEIGHT)
    offsetX = (windowW - GAME_WIDTH * scale) / 2
    offsetY = (windowH - GAME_HEIGHT * scale) / 2
end

function love.load()
    love.window.setMode(1280, 720, {
        resizable = true,
        vsync = 1,
        minwidth = 800,
        minheight = 600
    })
    canvas = love.graphics.newCanvas(GAME_WIDTH, GAME_HEIGHT)
    updateScale()
    math.randomseed(os.time())
    Player.load(Laser)
    startGame()
end

function love.resize(w, h)
    updateScale()
end

function startGame()
    player = Player.create()
    rocks = Rocks.reset()
    Effects.reset()
    score = 0
    gameOver = false
end

function love.update(dt)
    if gameOver then return end
    
    score = score + dt
    Effects.update(dt)
    Player.update(player, dt)
    Rocks.update(rocks, dt)
    
    Collision.checkPlayerRocks(player, rocks, function(rock, index)
        player.health = player.health - rock.speed * 0.1
        Effects.shakeScreen(1, rock.speed * 0.05)
        
        if player.health <= 0 then
            gameOver = true
        end
    end)
    
    -- Projectile vs rock collisions
    if player.weaponState then
        Collision.checkProjectilesRocks(player.weapon, player.weaponState, rocks)
    end
end

function love.draw()
    -- Draw everything to the canvas at virtual resolution
    love.graphics.setCanvas(canvas)
    love.graphics.clear(0, 0, 0)
    
    love.graphics.push()
    
    if not gameOver then
        Effects.applyShake()
    end
    
    Player.draw(player)
    Rocks.draw(rocks)
    
    love.graphics.pop()
    
    UI.drawHUD(score, player.health)
    
    if gameOver then
        UI.drawGameOver()
    end
    
    love.graphics.setCanvas()
    
    -- Draw scaled canvas with letterboxing
    love.graphics.clear(0, 0, 0)
    love.graphics.draw(canvas, offsetX, offsetY, 0, scale, scale)
end

function love.keypressed(key)
    if gameOver and key == "r" then
        startGame()
    end
end

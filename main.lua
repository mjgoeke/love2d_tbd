local Player = require("player")
local Rocks = require("objects.rocks")
local Effects = require("effects")
local Collision = require("collision")
local UI = require("ui")
local Beam = require("weapons.beam")
local Laser = require("weapons.laser")
local RadialLaser = require("weapons.radial_laser")
local Powerups = require("powerups")
local Debug = require("debugdraw")

local player
local rocks
local score
local gameOver
local paused
local playerCollideSFX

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
    love.window.setMode(0, 0, {
        resizable = true,
        vsync = 1,
        minwidth = 800,
        minheight = 600
    })
    love.window.maximize()
    canvas = love.graphics.newCanvas(GAME_WIDTH, GAME_HEIGHT)
    updateScale()
    math.randomseed(os.time())
    Rocks.load()
    Beam.load()
    playerCollideSFX = love.audio.newSource("assets/sfx/player_collide.wav", "static")
    Player.load(Beam)
    startGame()
end

function love.resize(w, h)
    updateScale()
end

function startGame()
    player = Player.create()
    rocks = Rocks.reset()
    Effects.reset()
    Powerups.reset()
    score = 0
    gameOver = false
    paused = false
end

function love.update(dt)
    if gameOver or paused then return end
    
    score = score + dt
    Effects.update(dt)
    Player.update(player, dt)
    Rocks.update(rocks, dt)
    
    Collision.checkPlayerRocks(player, rocks, function(rock, index)
        player.health = player.health - rock.speed * 0.1
        Effects.shakeScreen(1, rock.speed * 0.05)
        if playerCollideSFX then
            playerCollideSFX:clone():play()
        end
        
        if player.health <= 0 then
            gameOver = true
        end
    end)
    
    -- Projectile vs rock collisions (spawn powerups from destroyed rocks)
    if player.weaponState then
        Collision.checkProjectilesRocks(player.weapon, player.weaponState, rocks, function(rock, weapon)
            Powerups.trySpawn(rock.x + rock.size / 2, rock.y + rock.size / 2)
        end)
    end
    
    Powerups.update(dt)
    Powerups.checkCollection(player)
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
    Powerups.draw()
    
    Debug.drawPlayer(player)
    Debug.drawRocks(rocks)
    Debug.drawProjectiles(player.weapon, player.weaponState)
    
    love.graphics.pop()
    
    UI.drawHUD(score, player.health)
    
    if gameOver then
        UI.drawGameOver()
    end
    
    if paused then
        UI.drawPaused()
    end
    
    love.graphics.setCanvas()
    
    -- Draw scaled canvas with letterboxing
    love.graphics.clear(0, 0, 0)
    love.graphics.draw(canvas, offsetX, offsetY, 0, scale, scale)
end

function love.keypressed(key)
    if key == "escape" then
        if not gameOver then
            paused = not paused
        end
    end
    if key == "q" then
        love.event.quit()
    end
    if gameOver and key == "r" then
        startGame()
    end
    if key == "d" then
        Debug.toggle()
    end
end

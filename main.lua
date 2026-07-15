local Player = require("player")
local Rocks = require("objects.rocks")
local Enemy1 = require("objects.enemy1")
local Enemy2 = require("objects.enemy2")
local Effects = require("effects")
local Collision = require("collision")
local UI = require("ui")
local Beam = require("weapons.beam")
local Laser = require("weapons.laser")
local RadialLaser = require("weapons.radial_laser")
local Powerups = require("powerups")
local Debug = require("debugdraw")
local Config = require("config")

local player
local rocks
local score
local gameOver
local paused
local playerCollideSFX
local musicIntro
local musicLoop
local musicState = "none"

-- Virtual resolution (game designs to this)
local GAME_WIDTH = Config.GAME_WIDTH
local GAME_HEIGHT = Config.GAME_HEIGHT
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
    love.graphics.setDefaultFilter("linear", "linear")
    -- Wrap newImage to auto-enable mipmaps with sharpness bias of 1
    local _origNewImage = love.graphics.newImage
    love.graphics.newImage = function(path, ...)
        local img = _origNewImage(path, {mipmaps = true})
        img:setMipmapFilter("linear", 2)
        return img
    end
    love.window.setMode(0, 0, {
        resizable = false,
        vsync = true,
        minwidth = 800,
        minheight = 600,
        borderless = true
    })
    love.window.maximize()
    canvas = love.graphics.newCanvas(GAME_WIDTH, GAME_HEIGHT)--, {msaa = 4})
    canvas:setFilter("nearest", "nearest")
    updateScale()
    math.randomseed(os.time())
    Rocks.load()
    Enemy1.load()
    Enemy2.load()
    Beam.load()
    playerCollideSFX = love.audio.newSource("assets/sfx/player_collide.wav", "static")
    Player.load(Beam)
    -- Load music
    musicIntro = love.audio.newSource("assets/music/mind_game.mp3", "static")
    musicLoop = musicIntro
    musicLoop:setLooping(true)
    startGame()
end

function love.resize(w, h)
    updateScale()
end

function startGame()
    player = Player.create()
    rocks = Rocks.reset()
    Enemy1.reset()
    Enemy2.reset()
    Effects.reset()
    Powerups.reset()
    score = 0
    gameOver = false
    paused = false
    -- Start music
    if musicIntro then
        musicIntro:stop()
        musicIntro:play()
        musicState = "intro"
    end
    if musicLoop then
        musicLoop:stop()
    end
end

function love.update(dt)
    if gameOver or paused then return end

    -- Music state machine
    if musicState == "intro" and musicIntro and not musicIntro:isPlaying() then
        if musicLoop then
            musicLoop:play()
            musicState = "loop"
        end
    end
    
    -- score is now only incremented for destroying rocks and enemies
    Effects.update(dt)
    Player.update(player, dt)
    Rocks.update(rocks, dt)
    Enemy1.update(nil, player, rocks, dt)
    Enemy2.update(nil, player, rocks, dt)
    
    Collision.checkPlayerRocks(player, rocks, function(rock, index)
        player.health = player.health - rock.speed * 0.1
        Effects.shakeScreen(1, rock.speed * 0.05)
        if playerCollideSFX then
            playerCollideSFX:clone():play()
        end
        score = score + 2 -- points for destroying a rock
        if player.health <= 0 then
            gameOver = true
        end
    end)
    
    -- Projectile vs rock collisions (spawn powerups from destroyed rocks)
    if player.weaponState then
        Collision.checkProjectilesRocks(player.weapon, player.weaponState, rocks, function(rock, weapon)
            Powerups.trySpawn(rock.x + rock.size / 2, rock.y + rock.size / 2)
            score = score + 2 -- points for destroying a rock
        end)
        -- Player weapon vs enemies
        Collision.checkProjectilesEnemies(player.weapon, player.weaponState, Enemy1, function(enemy)
            score = score + 5 -- points for destroying an enemy
            Powerups.trySpawn(enemy.x, enemy.y)
        end)
        -- Player weapon vs enemy2
        Collision.checkProjectilesEnemies(player.weapon, player.weaponState, Enemy2, function(enemy)
            score = score + 8 -- points for destroying enemy2
            Powerups.trySpawn(enemy.x, enemy.y)
        end)
        -- Player weapon vs enemy projectiles
        Collision.checkProjectilesEnemyProjectiles(player.weapon, player.weaponState, Enemy1, function(proj)
            Effects.shakeScreen(0.15, 1)
        end)
        -- Player weapon vs enemy2 projectiles
        Collision.checkProjectilesEnemyProjectiles(player.weapon, player.weaponState, Enemy2, function(proj)
            Effects.shakeScreen(0.15, 1)
        end)
    end
    
    -- Enemy projectiles vs player
    Collision.checkEnemyProjectilesPlayer(Enemy1, player, function(proj)
        player.health = player.health - proj.damage
        Effects.shakeScreen(0.3, 2)
        if playerCollideSFX then
            playerCollideSFX:clone():play()
        end
        if player.health <= 0 then
            gameOver = true
        end
    end)
    Collision.checkEnemyProjectilesPlayer(Enemy2, player, function(proj)
        player.health = player.health - proj.damage
        Effects.shakeScreen(0.3, 2)
        if playerCollideSFX then
            playerCollideSFX:clone():play()
        end
        if player.health <= 0 then
            gameOver = true
        end
    end)
    
    -- Player body vs enemies (contact damage)
    Collision.checkPlayerEnemies(player, Enemy1, function(enemy)
        player.health = player.health - 15
        Effects.shakeScreen(0.5, 3)
        if playerCollideSFX then
            playerCollideSFX:clone():play()
        end
        if player.health <= 0 then
            gameOver = true
        end
    end)
    Collision.checkPlayerEnemies(player, Enemy2, function(enemy)
        player.health = player.health - 25
        Effects.shakeScreen(0.7, 4)
        if playerCollideSFX then
            playerCollideSFX:clone():play()
        end
        if player.health <= 0 then
            gameOver = true
        end
    end)
    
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
    Enemy1.draw()
    Enemy2.draw()
    Powerups.draw()
    
    Debug.drawPlayer(player)
    Debug.drawRocks(rocks)
    Debug.drawEnemies(Enemy1)
    Debug.drawEnemies(Enemy2)
    Debug.drawProjectiles(player.weapon, player.weaponState)
    
    love.graphics.pop()
    
    UI.drawHUD(math.floor(score), math.floor(player.health))
    Debug.drawFPS()
    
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

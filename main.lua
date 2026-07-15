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
local Renderer = require("renderer")
local push = require("lib.push")
local Input = require("input")

local player
local rocks
local score
local gameOver
local paused
local pausedCooldown = 0
local playerCollideSFX
local musicIntro
local musicLoop
local musicState = "none"

-- Virtual resolution (game designs to this)
local GAME_WIDTH = Config.GAME_WIDTH
local GAME_HEIGHT = Config.GAME_HEIGHT

function love.load()
    love.mouse.setVisible(false)
    -- Use nearest for push's canvases (sharp pixel upscale)
    love.graphics.setDefaultFilter("nearest", "nearest")
    -- Get desktop resolution for fullscreen-like borderless window
    local desktopW, desktopH = love.window.getDesktopDimensions()
    push:setupScreen(GAME_WIDTH, GAME_HEIGHT, desktopW, desktopH, {
        fullscreen = true,
        resizable = false,
        vsync = 1,
        canvas = true,
        pixelperfect = false
    })
    -- Switch to linear for game assets (sprites, etc.)
    love.graphics.setDefaultFilter("linear", "linear")
    -- Wrap newImage to auto-enable mipmaps with sharpness bias of 1
    local _origNewImage = love.graphics.newImage
    love.graphics.newImage = function(path, ...)
        local img = _origNewImage(path, {mipmaps = true})
        img:setMipmapFilter("linear", 1)
        return img
    end
    math.randomseed(os.time())
    Input.load()
    Rocks.load()
    Enemy1.load()
    Enemy2.load()
    Beam.load()
    Debug.load()
    playerCollideSFX = love.audio.newSource("assets/sfx/player_collide.wav", "static")
    Player.load(Beam)

    Renderer.init()

    -- Load music
    musicIntro = love.audio.newSource("assets/music/mind_game.mp3", "static")
    musicLoop = musicIntro
    musicLoop:setLooping(true)
    startGame()
end

function love.resize(w, h)
    push:resize(w, h)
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
    Input.update()

    if not gameOver and Input.pressed("pause") and pausedCooldown <= 0 then
        pausedCooldown = 0.5
        paused = not paused
    end
    pausedCooldown = math.max(0, pausedCooldown - dt)

    if Input.pressed("quit") then
        love.event.quit()
    end

    if gameOver and Input.pressed("restart") then
        startGame()
    end
    if Input.pressed("debug") then
        Debug.toggle()
    end
    if Input.pressed("motionblur") then
        Renderer.toggleMotionBlur()
    end
    if Input.pressed("motionblur_debug") then
        Renderer.toggleMotionBlurDebug()
    end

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
    push:start()

    local layers = Renderer.layers

    -- Scene frame setup (camera, debug shader)
    layers.scene:add(function()
        if not gameOver then
            Effects.attach()
        else
            love.graphics.push()
        end
        Debug.attachMagnifyShader()
    end)

    -- Objects enqueue their draws to appropriate layers
    Player.drawWeapon(player, layers)
    Player.drawExhaust(player, layers)
    Player.drawShip(player, layers)
    Rocks.draw(rocks, layers)
    Enemy1.draw(layers)
    Enemy2.draw(layers)
    Powerups.draw(layers)

    -- Scene frame teardown
    layers.scene:add(function()
        Debug.detachMagnifyShader()
        Debug.drawPlayer(player)
        Debug.drawRocks(rocks)
        Debug.drawEnemies(Enemy1)
        Debug.drawEnemies(Enemy2)
        Debug.drawProjectiles(player.weapon, player.weaponState)
        if not gameOver then
            Effects.detach()
        else
            love.graphics.pop()
        end
    end)

    Renderer.drawWorld()

    -- Debug status bar along the top
    local mbOn = Renderer.isMotionBlurEnabled()
    local mbDbg = Renderer.isMotionBlurDebug()
    local mbStr = Renderer.getMotionBlurStrength()
    local status = string.format(
        "MotionBlur: %s  |  Debug: %s  |  Strength: %.1f",
        mbOn and "ON" or "OFF",
        mbDbg and "ON" or "OFF",
        mbStr
    )
    love.graphics.setColor(0, 0, 0, 0.6)
    love.graphics.rectangle("fill", 0, 0, GAME_WIDTH, 14)
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.print(status, 80, 2)

    UI.drawHUD(math.floor(score), math.floor(player.health))
    Debug.drawFPS()

    if gameOver then
        UI.drawGameOver()
    end

    if paused then
        UI.drawPaused()
    end

    push:finish()
end
local Player = require("src.entities.player.player")
local Rocks = require("src.entities.hazards.rocks")
local Enemy1 = require("src.entities.enemies.enemy1")
local Enemy2 = require("src.entities.enemies.enemy2")
local Effects = require("src.rendering.effects.effects")
local Collision = require("src.combat.collision.collision")
local UI = require("src.ui.ui")
local Beam = require("src.combat.weapons.beam")
local Laser = require("src.combat.weapons.laser")
local RadialLaser = require("src.combat.weapons.radial_laser")
local Powerups = require("src.entities.pickups.powerups")
local Debug = require("src.rendering.debugdraw")
local Config = require("src.core.config.config")
local Renderer = require("src.rendering.renderer")
local push = require("lib.push")
local Input = require("src.core.input.input")
local Time = require("src.shared.time")
local lurker = require("lib.lurker")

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
local hitInvulnerabilityDuration = 0.5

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
        --fullscreen = true,
        fullscreen = false,
        resizable = false,
        vsync = 1,
        canvas = true,
        pixelperfect = false
    })
    -- Switch to linear for game assets (sprites, etc.)
    love.graphics.setDefaultFilter("linear", "linear")
    -- Wrap newImage to auto-enable mipmaps with sharpness bias of 1
    local _origNewImage = love.graphics.newImage
    ---@diagnostic disable-next-line: duplicate-set-field
    love.graphics.newImage = function(path, ...)
        local img = _origNewImage(path, {mipmaps = true})
        img:setMipmapFilter("linear", 1)
        return img
    end
    math.randomseed(os.time())
    Time.reset()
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
    StartGame()
end

function love.resize(w, h)
    push:resize(w, h)
end

function StartGame()
    player = Player.create()
    Player.setInvulnerability(player, "debug", Debug.isEnabled())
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

local function applyPlayerDamage(amount, shakeDuration, shakeStrength)
    if Player.isInvulnerable(player) then
        return false
    end

    player.health = player.health - amount
    Player.grantInvulnerability(player, "hit", hitInvulnerabilityDuration)
    Effects.shakeScreen(shakeDuration, shakeStrength)
    if playerCollideSFX then
        playerCollideSFX:clone():play()
    end
    if player.health <= 0 then
        gameOver = true
    end
    return true
end

function love.update(dt)
    lurker.update()
    Input.update()
    Time.update(dt)

    if not gameOver and Input.pressed("pause") and pausedCooldown <= 0 then
        pausedCooldown = 0.5
        paused = not paused
    end
    pausedCooldown = math.max(0, pausedCooldown - dt)

    if Input.pressed("quit") then
        love.event.quit()
    end

    if gameOver and Input.pressed("restart") then
        StartGame()
    end
    if Input.pressed("debug") then
        Debug.toggle()
        Player.setInvulnerability(player, "debug", Debug.isEnabled())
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
        applyPlayerDamage(rock.speed * 0.1, 1, rock.speed * 0.05)
        score = score + 2 -- points for destroying a rock
    end)
    
    -- Projectile vs rock collisions (spawn powerups from destroyed rocks)
    if player.weaponState then
        Collision.checkProjectilesRocks(player.weapon, player.weaponState, rocks, function(rock, weapon)
            Powerups.trySpawn(rock.x, rock.y)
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
        applyPlayerDamage(proj.damage, 0.3, 2)
    end)
    Collision.checkEnemyProjectilesPlayer(Enemy2, player, function(proj)
        applyPlayerDamage(proj.damage, 0.3, 2)
    end)
    
    -- Player body vs enemies (contact damage)
    Collision.checkPlayerEnemies(player, Enemy1, function(enemy)
        applyPlayerDamage(15, 0.5, 3)
    end)
    Collision.checkPlayerEnemies(player, Enemy2, function(enemy)
        applyPlayerDamage(25, 0.7, 4)
    end)
    
    Powerups.update(dt)
    Powerups.checkCollection(player)
end

---@diagnostic disable-next-line: duplicate-set-field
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
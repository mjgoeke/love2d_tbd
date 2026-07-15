local UI = {}

local Config = require("src.core.config.config")

function UI.drawHUD(score, health)
    love.graphics.print("Score: " .. math.floor(score), 10, 10)
    love.graphics.print("Health: " .. health, 10, 30)
end

function UI.drawGameOver()
    love.graphics.print("Game Over - Press R to Restart", 250, 300)
end

function UI.drawPaused()
    local text = "PAUSED"
    local font = love.graphics.getFont()
    local tw = font:getWidth(text)
    local th = font:getHeight()
    local padX, padY = 30, 15
    local bw = tw + padX * 2
    local bh = th + padY * 2
    local bx = (Config.GAME_WIDTH - bw) / 2
    local by = (Config.GAME_HEIGHT - bh) / 2

    -- Background box
    love.graphics.setColor(0, 0, 0, 0.75)
    love.graphics.rectangle("fill", bx, by, bw, bh)
    -- Border
    love.graphics.setColor(1, 1, 1, 0.8)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", bx, by, bw, bh)
    -- Text
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.print(text, bx + padX, by + padY)
end

return UI

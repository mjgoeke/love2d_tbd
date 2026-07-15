local UI = {}

function UI.drawHUD(score, health)
    love.graphics.print("Score: " .. math.floor(score), 10, 10)
    love.graphics.print("Health: " .. health, 10, 30)
end

function UI.drawGameOver()
    love.graphics.print("Game Over - Press R to Restart", 250, 300)
end

return UI

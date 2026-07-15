local Input = require("input")

local DualStick = {}

--[[
    Dual-stick mode:
    - Left stick / WASD / arrows: move in screen-space (x/y)
    - Right stick: aim (sets facing angle)
    Returns: bankStrafe value for sprite banking
]]
function DualStick.update(player, dt)
    -- Get analog move vector (±1 for keyboard, fractional for stick)
    local mx, my = Input.get("move")

    player.dx = mx * 0.3 + player.dx * 0.8  -- simple smoothing for analog inputs
    player.dy = my * 0.3 + player.dy * 0.8

    player.x = player.x + player.dx * player.speed * dt
    player.y = player.y + player.dy * player.speed * dt

    -- Update aim angle from right stick
    local ax, ay = Input.get("aim")
    if math.abs(ax) > 0 or math.abs(ay) > 0 then
        local target = math.atan2(ax, -ay)
        -- Shortest-path delta to avoid wraparound snap
        local diff = (target - player.angle + math.pi) % (2 * math.pi) - math.pi
        player.angle = player.angle + diff * 0.1
    end

    -- Banking: project movement onto the player's local right axis
    local rightX = math.cos(player.angle)
    local rightY = math.sin(player.angle)
    local strafe = mx * rightX + my * rightY

    -- Exhaust when moving
    local shouldEmit = math.abs(mx) + math.abs(my) > 0.1

    return strafe, shouldEmit
end

return DualStick

local Input = require("src.core.input.input")

local SingleStick = {}

local TURN_SPEED = 3.5   -- radians per second at full deflection
local THRUST_ACCEL = 800  -- acceleration along facing direction (pixels/s² before Config.SCALE)

--[[
    Single-stick mode:
    - Left stick / WASD / arrows: thrust in that screen-space direction
    - Right stick (aim_left / aim_right): rotate the ship
    Returns: bankStrafe value for sprite banking, shouldEmit for exhaust
]]
function SingleStick.update(player, dt)
    local mx, my = Input.get("move")
    local ax, _ = Input.get("aim")

    -- Aim left/right rotates
    player.angle = player.angle + ax * TURN_SPEED * dt

    -- Move input thrusts in screen-space directions
    player.dx = player.dx + mx * THRUST_ACCEL * dt
    player.dy = player.dy + my * THRUST_ACCEL * dt

    -- Apply drag so the ship slows down when not thrusting
    -- Framerate-independent: 0.97 per frame at 60fps
    local drag = 0.97 ^ (dt * 60)
    player.dx = player.dx * drag
    player.dy = player.dy * drag

    player.x = player.x + player.dx * dt
    player.y = player.y + player.dy * dt

    -- Banking: use aim (turn) input as strafe indicator
    local strafe = -ax

    -- Exhaust when moving
    local shouldEmit = math.abs(mx) + math.abs(my) > 0.1

    return strafe, shouldEmit
end

return SingleStick

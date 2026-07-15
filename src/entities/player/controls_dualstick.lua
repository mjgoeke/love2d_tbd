local Input = require("src.core.input.input")
local Config = require("src.core.config.config")

local DualStick = {}

local THRUST_ACCEL = 1200 * Config.SCALE -- acceleration in pixels/s² (before Config.SCALE)
local DRAG = 0.97         -- per-frame drag at 60fps

--[[
    Dual-stick mode:
    - Left stick / WASD / arrows: thrust in screen-space (momentum-based)
    - Right stick: aim (sets facing angle)
    Returns: bankStrafe value for sprite banking
]]
function DualStick.update(player, dt)
    -- Get analog move vector (±1 for keyboard, fractional for stick)
    local mx, my = Input.get("move")

    -- Thrust: input accelerates in screen-space
    player.dx = player.dx + mx * THRUST_ACCEL * dt
    player.dy = player.dy + my * THRUST_ACCEL * dt

    -- Framerate-independent drag so the ship drifts and slows when not thrusting
    local drag = DRAG ^ (dt * 60)
    player.dx = player.dx * drag
    player.dy = player.dy * drag

    player.x = player.x + player.dx * dt
    player.y = player.y + player.dy * dt

    -- Update aim angle from right stick
    local ax, ay = Input.get("aim")
    if math.abs(ax) > 0 or math.abs(ay) > 0 then
        local target = math.atan2(ax, -ay)
        -- Shortest-path delta to avoid wraparound snap
        local diff = (target - player.angle + math.pi) % (2 * math.pi) - math.pi
        local aimSmoothing = 1 - 0.9 ^ (dt * 60)
        player.angle = player.angle + diff * aimSmoothing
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

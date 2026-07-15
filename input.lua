local baton = require("lib.baton")

local Input = {}

local input

function Input.load()
    local joystick = love.joystick.getJoysticks()[1]
    input = baton.new({
        controls = {
            left  = { "key:left",  "key:a", "axis:leftx-", "button:dpleft"  },
            right = { "key:right", "key:d", "axis:leftx+", "button:dpright" },
            up    = { "key:up",    "key:w", "axis:lefty-", "button:dpup"    },
            down  = { "key:down",  "key:s", "axis:lefty+", "button:dpdown"  },
            fire  = { "key:space", "axis:triggerright+" },
            pause = { "key:escape", "button:start", "button:12" },
            quit =  { "key:q", "button:back"},
            restart =  { "key:r", "button:start", "button:12"},
            debug = { "key:;", "button:y"},
            motionblur = { "key:m" },
            motionblur_debug = { "key:n" },
            aim_left  = { "axis:rightx-" },
            aim_right = { "axis:rightx+" },
            aim_up    = { "axis:righty-" },
            aim_down  = { "axis:righty+" },
        },
        pairs = {
            move = { "left", "right", "up", "down" },
            aim  = { "aim_left", "aim_right", "aim_up", "aim_down" },
        },
        deadzone = 0.2,
        joystick = joystick,
    })
end

function Input.update()
    input:update()
end

function Input.down(control)
    return input:down(control)
end

function Input.pressed(control)
    return input:pressed(control)
end

function Input.released(control)
    return input:released(control)
end

function Input.get(control)
    return input:get(control)
end

return Input

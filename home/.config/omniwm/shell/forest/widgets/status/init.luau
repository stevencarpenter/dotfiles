interval = 1

local audio = require("../lib/audio")
local battery = require("../lib/battery")
local calendar = require("../lib/calendar")
local wifi = require("../lib/wifi")

local function symbol(name, color)
    return ui.symbol{ name = name, color = color, size = 14, w = 17, h = 17 }
end

local function label(text)
    return ui.text{ text = text, font = "JetBrainsMono-Regular", size = 12, color = "foreground" }
end

local function button(panel, props)
    props.gap = 5
    props.h = 26
    props.radius = 6
    props.hover = "foreground/0.08"
    props.popout = true
    props.onClick = function(ctx)
        ctx.state.panel = panel
    end
    return ui.row(props)
end

function render(ctx)
    local sound = audio.state(ctx)
    local network = wifi.state(ctx)
    local power = battery.state(ctx)
    local now = ctx.data.seconds
    local row = {
        h = 26, gap = 10, radius = 8, fill = "surface",
        ui.box{ w = 1, h = 1 },
        ui.row{
            onClick = "volume mute", onScroll = audio.scroll, help = sound.percent or "Volume",
            symbol(sound.symbol, if sound.muted then "mutedForeground" else "orange"),
        },
    }
    if network then
        local name = if network.wired then "cable.connector" elseif network.connected then "wifi" else "wifi.slash"
        row[#row + 1] = button("wifi", {
            help = network.help, symbol(name, if network.connected or network.wired then "purple" else "error"),
        })
    end
    if power then
        row[#row + 1] = button("battery", {
            symbol(power.symbol, if power.low then power.tint else "success"), label(power.percent),
        })
    end
    row[#row + 1] = button("calendar", {
        help = os.date("!%A, %B %d, %Y  %H:%M:%S UTC", now),
        symbol("calendar", "mint"), label(os.date("%A, %B %d, %Y", now)),
        ui.box{ w = 1, h = 1 },
        symbol("clock.fill", "blue"), label(os.date("%H:%M:%S %Z", now)),
    })
    row[#row + 1] = ui.box{ w = 1, h = 1 }
    return ui.row(row)
end

function popout(ctx)
    if ctx.state.panel == "wifi" then
        return wifi.popout(ctx)
    elseif ctx.state.panel == "battery" then
        return battery.popout(ctx)
    end
    return calendar.popout(ctx)
end

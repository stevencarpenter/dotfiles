spanIslands = true

local function app(item, workspace, badges)
    local slot = {
        key = item.id, w = 24, h = 24, radius = 6, hover = "foreground/0.1",
        target = "window " .. item.id, menu = true, preview = true, drag = true,
        help = item.name, onClick = "window focus " .. item.id,
        ui.icon{
            window = item.id, placeholder = "app.dashed", w = 20, h = 20,
            opacity = if workspace.focused then 1 else 0.8,
        },
    }
    if badges ~= "off" and item.badge ~= "" then
        slot.help ..= " (" .. item.badge .. ")"
        slot[#slot + 1] = ui.box{
            align = "topTrailing", w = 6, h = 6, radius = 3, fill = "badge",
        }
    end
    if item.count > 1 then
        slot.popout = true
        slot.onClick = function(ctx)
            ctx.state.picker = item.id
        end
    end
    return ui.stack(slot)
end

local function tab(workspace, badges)
    local target = "workspace " .. workspace.id
    local row = {
        key = workspace.id, h = 26, radius = 8, gap = 0,
        fill = if workspace.focused then "elevatedSurface" else nil,
        hover = "foreground/0.08", onClick = "switch-workspace " .. workspace.id,
        target = target, menu = true, drop = true,
        ui.box{ w = 7, h = 1 },
        ui.text{
            text = workspace.name, font = "JetBrainsMono-Bold", size = 13,
            color = if workspace.focused then "accent" else "mutedForeground",
        },
        ui.box{ w = 3, h = 1 },
    }
    for _, item in ipairs(workspace.windows) do
        row[#row + 1] = app(item, workspace, badges)
    end
    row[#row + 1] = ui.box{ w = 4, h = 1 }
    return ui.row(row)
end

function render(ctx)
    local bar = ctx.data.bar
    local tabs = { gap = 3, scroll = true }
    for _, workspace in ipairs(bar.workspaces) do
        if bar.island == "all" or workspace.focused == (bar.island == "active") then
            tabs[#tabs + 1] = tab(workspace, bar.badges)
        end
    end
    return ui.row(tabs)
end

function popout(ctx)
    local rows = { gap = 2, pad = 6, scroll = true }
    for _, workspace in ipairs(ctx.data.bar.workspaces) do
        for _, item in ipairs(workspace.windows) do
            if item.id == ctx.state.picker then
                for _, window in ipairs(item.windows) do
                    rows[#rows + 1] = ui.row{
                        onClick = "window focus " .. window.id, hover = "foreground/0.1", pad = 8, radius = 6,
                        ui.text{ text = if window.title ~= "" then window.title else item.name, maxWidth = 300 },
                    }
                end
            end
        end
    end
    return ui.column(rows)
end

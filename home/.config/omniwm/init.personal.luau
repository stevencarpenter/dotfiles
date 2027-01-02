--!strict
local wm = omniwm
local cmd = wm.cmd

wm.keymap.set("Option+H", cmd.focus("left"))
wm.keymap.set("Option+J", cmd.focus("down"))
wm.keymap.set("Option+K", cmd.focus("up"))
wm.keymap.set("Option+L", cmd.focus("right"))

wm.keymap.set("Option+Shift+H", cmd.move("left"))
wm.keymap.set("Option+Shift+J", cmd.move("down"))
wm.keymap.set("Option+Shift+K", cmd.move("up"))
wm.keymap.set("Option+Shift+L", cmd.move("right"))

wm.keymap.set("Control+Option+H", cmd.moveColumn("left"))
wm.keymap.set("Control+Option+L", cmd.moveColumn("right"))

local workspaceKeys = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "G" }
for index, key in workspaceKeys do
    wm.keymap.set("Option+" .. key, cmd.switchWorkspace(index))
    wm.keymap.set("Option+Shift+" .. key, function()
        wm.dispatch(cmd.moveToWorkspace(index))
        wm.dispatch(cmd.switchWorkspace(index))
    end, { label = "Move Window to Workspace " .. key })
end

local function byLayout(niri: ConfigAction, dwindle: ConfigAction)
    return function(ctx: ConfigContext)
        wm.dispatch(if ctx.layout == "dwindle" then dwindle else niri)
    end
end

wm.keymap.set("Option+Comma", byLayout(cmd.setWorkspaceLayout("dwindle"), cmd.toggleSplit()), { label = "Tile or Rotate Split" })
local function eligible(window: ConfigWindowRow): boolean
    return window.column ~= nil and not window.floating and not window.fullscreen
        and not window.minimized and not window.appHidden and not window.scratchpad
end

local accordionReads: {ConfigRead} = { "workspaceWindows", "workspaces", "columns", "details" }
local function expandColumns(ctx: ConfigLookups)
    local tabbed: {[string]: boolean} = {}
    for _, workspace in ctx.workspaces or {} do
        for index, column in workspace.columns or {} do
            tabbed[workspace.name .. ":" .. index] = column.mode == "tabbed"
        end
    end
    for _, window in ctx.workspaceWindows or {} do
        if eligible(window) then
            local key = window.workspace .. ":" .. (window.column or 0)
            if tabbed[key] then
                tabbed[key] = false
                wm.dispatch("window", "toggle-column-tabbed", window.id)
            end
            if (window.columnSize or 1) > 1 then
                wm.dispatch("window", "place-in-own-column", window.id, window.column or 1)
            end
            wm.dispatch("window", "set-container-primary-span", window.id, "100%")
        end
    end
end

local accordionPending = false
wm.on("layout.changed", function(ctx)
    if not accordionPending then
        return
    end
    accordionPending = false
    expandColumns(ctx)
end, { reads = accordionReads })

local function accordion(ctx: ConfigContext)
    if ctx.layout == "niri" then
        expandColumns(ctx)
        return
    end
    accordionPending = true
    wm.dispatch(cmd.setWorkspaceLayout("niri"))
end

for _, chord in { "Option+Period", "Option+Shift+Period" } do
    wm.keymap.set(chord, accordion, { label = "Accordion", reads = accordionReads })
end
wm.keymap.set("Option+Shift+Space", function(ctx: ConfigContext)
    if ctx.layout == "niri" then
        wm.dispatch(cmd.setWorkspaceLayout("dwindle"))
    else
        accordion(ctx)
    end
end, { label = "Toggle Tiles and Accordion", reads = accordionReads })
wm.keymap.set("Option+F", cmd.toggleFullscreen())

local barReads: {ConfigRead} = { "focusTarget", "windows", "workspaceBar" }
local barHidden = false
local function syncBar(ctx: ConfigLookups)
    local bar = ctx.workspaceBar
    if not bar then
        return
    end
    local target = ctx.focusTarget and ctx.focusTarget.id
    local fullscreen = false
    for _, window in ctx.windows or {} do
        if window.id == target then
            if window.floating then
                return
            end
            fullscreen = window.fullscreen == "omniwm"
        end
    end
    for _, display in bar.displays do
        if display.id == bar.interactionDisplay then
            if fullscreen and display.visible then
                barHidden = true
                wm.dispatch(cmd.toggleWorkspaceBar())
            elseif not fullscreen and barHidden then
                barHidden = false
                if not display.visible then
                    wm.dispatch(cmd.toggleWorkspaceBar())
                end
            end
        end
    end
end
wm.on("window.fullscreen", syncBar, { reads = barReads })
wm.on("window.active", syncBar, { reads = barReads })
wm.on("window.close", syncBar, { reads = barReads })
wm.on("workspace.active", syncBar, { reads = barReads })

wm.keymap.set("Option+Shift+F", cmd.toggleFocusedWindowFloating())
wm.keymap.set("Option+E", cmd.balanceSizes())

wm.keymap.set("Option+Shift+N", wm.act.launch({ "/bin/sh", "-c", '"$HOME/.local/bin/obsidian-capture" new --vault obsidian' }))
wm.keymap.set("Option+Shift+D", wm.act.launch({ "/bin/sh", "-c", '"$HOME/.local/bin/obsidian-capture" daily --vault obsidian' }))

local resize = wm.keymap.mode("resize")
wm.keymap.set("Option+R", resize)
local function resizeKey(key: string, label: string, action: ConfigFunction)
    wm.keymap.set(key, action, { mode = "resize", label = label, repeatWhileHeld = true })
end

resizeKey("H", "Decrease Width", byLayout(cmd.setContainerPrimarySpan("-50"), cmd.resize("horizontal", "shrink")))
resizeKey("L", "Increase Width", byLayout(cmd.setContainerPrimarySpan("+50"), cmd.resize("horizontal", "grow")))
resizeKey("J", "Increase Height", byLayout(cmd.setWindowSecondarySpan("+50"), cmd.resize("vertical", "grow")))
resizeKey("K", "Decrease Height", byLayout(cmd.setWindowSecondarySpan("-50"), cmd.resize("vertical", "shrink")))

local function smartResize(key: string, delta: string, operation: "grow" | "shrink")
    local function resizeFocused(ctx: ConfigContext)
        if ctx.layout == "dwindle" then
            wm.dispatch(cmd.resizeFocused(operation))
            return
        end
        local p = ctx.placement
        if p and p.column and #p.members > 1 then
            for _, workspace in ctx.workspaces or {} do
                if workspace.name == p.workspace and workspace.columns then
                    local column = workspace.columns[p.column]
                    if column and column.mode == "normal" then
                        wm.dispatch(cmd.setWindowSecondarySpan(delta))
                        return
                    end
                end
            end
        end
        wm.dispatch(cmd.setContainerPrimarySpan(delta))
    end
    local label = if operation == "grow" then "Grow Window" else "Shrink Window"
    local reads: {ConfigRead} = { "placement", "workspaces", "details" }
    wm.keymap.set("Option+" .. key, resizeFocused, { label = label, reads = reads })
    wm.keymap.set(key, resizeFocused, { mode = "resize", label = label, reads = reads, repeatWhileHeld = true })
end

smartResize("Minus", "-50", "shrink")
smartResize("Equal", "+50", "grow")
wm.keymap.set("Shift+Minus", cmd.cycleSize("backward"), { mode = "resize" })
wm.keymap.set("Shift+Equal", cmd.cycleSize("forward"), { mode = "resize" })
wm.keymap.set("F", cmd.toggleContainerFullPrimarySpan(), { mode = "resize" })
wm.keymap.set("Return", cmd.exitKeyboardMode(), { mode = "resize" })

local service = wm.keymap.mode("service", { oneShot = true })
wm.keymap.set("Option+Shift+Semicolon", service)
wm.keymap.set("B", cmd.balanceSizes(), { mode = "service" })
wm.keymap.set("C", cmd.alignColumn("center"), { mode = "service" })
wm.keymap.set("D", cmd.toggleInactiveDimming(), { mode = "service" })
wm.keymap.set("L", cmd.toggleWorkspaceLayout(), { mode = "service" })
wm.keymap.set("O", cmd.toggleOverview(), { mode = "service" })
wm.keymap.set("S", cmd.openSettings(), { mode = "service" })
wm.keymap.set("T", cmd.toggleColumnTabbed(), { mode = "service" })
wm.keymap.set("W", cmd.toggleWorkspaceBar(), { mode = "service" })

wm.keymap.set("F", function(ctx: ConfigContext)
    if ctx.layout ~= "niri" then
        return
    end
    local tiles: {ConfigWindowRow} = {}
    for _, window in ctx.workspaceWindows or {} do
        if eligible(window) then
            table.insert(tiles, window)
        end
    end
    table.sort(tiles, function(a, b)
        if a.column == b.column then
            return (a.columnPosition or 1) < (b.columnPosition or 1)
        end
        return (a.column or 0) < (b.column or 0)
    end)
    local rows: {ConfigBatchRow} = {}
    for slot, window in tiles do
        table.insert(rows, { action = "place-in-own-column", id = window.id, slot = slot })
    end
    if #rows > 0 then
        wm.dispatch("batch", rows)
    end
end, { mode = "service", label = "Flatten Niri Columns", reads = { "workspaceWindows", "columns", "details" } })

local commsReads: {ConfigRead} = { "windows", "dwindle", "details" }
local commsPending = false

local function arrangeComms(ctx: ConfigLookups): boolean
    local tree = ctx.dwindle
    if not tree then
        return false
    end
    local bundles: {[string]: string} = {}
    for _, window in ctx.windows or {} do
        if window.workspace == "8" and window.bundleId then
            bundles[window.id] = window.bundleId
        end
    end
    local mail: string?, calendar: string? = nil, nil
    local right: {string} = {}
    for _, node in tree.nodes do
        if node.kind == "leaf" then
            for _, id in node.members do
                local bundle = bundles[id]
                if bundle == "com.apple.mail" and not mail then
                    mail = id
                elseif bundle == "com.flexibits.fantastical2.mac" and not calendar then
                    calendar = id
                elseif bundle == "com.apple.MobileSMS" then
                    table.insert(right, 1, id)
                else
                    table.insert(right, id)
                end
            end
        end
    end
    if not mail or not calendar then
        return false
    end
    local nodes: {ConfigDwindleNode} = {}
    if #right > 0 then
        table.insert(nodes, { kind = "split", orientation = "horizontal", ratio = 1 })
    end
    -- The first child of a vertical split is the bottom tile.
    table.insert(nodes, { kind = "split", orientation = "vertical", ratio = 1 })
    table.insert(nodes, { kind = "leaf", members = { calendar }, active = 1 })
    table.insert(nodes, { kind = "leaf", members = { mail }, active = 1 })
    for index = #right, 1, -1 do
        if index > 1 then
            table.insert(nodes, { kind = "split", orientation = "vertical", ratio = 2 / index })
        end
        table.insert(nodes, { kind = "leaf", members = { right[index] }, active = 1 })
    end
    wm.dispatch("dwindle", "replace", { workspaceId = tree.workspaceId, revision = tree.revision, nodes = nodes })
    return true
end

local function arrangePendingComms(ctx: ConfigLookups)
    if commsPending and arrangeComms(ctx) then
        commsPending = false
    end
end
wm.on("workspace.active", arrangePendingComms, { reads = commsReads, filter = { workspace = "8" } })
wm.on("layout.changed", arrangePendingComms, { reads = commsReads })

local function showComms(ctx: ConfigLookups)
    commsPending = false
    if arrangeComms(ctx) then
        return
    end
    commsPending = true
    wm.dispatch(cmd.switchWorkspace(8))
    wm.dispatch(cmd.setWorkspaceLayout("dwindle"))
    wm.timer({ afterSeconds = 1 }, function(later: ConfigLookups)
        arrangePendingComms(later)
        commsPending = false
    end, { reads = commsReads })
end
wm.keymap.set("8", showComms, { mode = "service", label = "Arrange Communications", reads = commsReads })

local function assign(bundleId: string, workspace: string)
    wm.rule { bundleId = bundleId, assignToWorkspace = workspace, assignToWorkspaceForAllWindows = true }
end

local function float(bundleId: string)
    wm.rule { bundleId = bundleId, layout = "float" }
end

for _, bundleId in {
    "com.epicgames.UnrealEditor",
    "com.epicgames.CrashReportClient",
    "org.godotengine.godot",
    "com.unity3d.UnityEditor5.x",
    "com.apple.iphonesimulator",
} do
    wm.rule { bundleId = bundleId, layout = "float", assignToWorkspace = "10", assignToWorkspaceForAllWindows = true }
end

assign("com.mitchellh.ghostty", "1")
assign("com.anthropic.aibo.macOS", "1")
assign("org.mozilla.firefoxdeveloperedition", "2")
wm.rule { bundleId = "app.zen-browser.zen", assignToWorkspace = "2" }
assign("com.jetbrains.intellij", "3")
assign("dev.zed.Zed-Preview", "3")
assign("com.tinyspeck.slackmacgap", "4")
assign("com.anthropic.claudefordesktop", "5")
assign("com.openai.codex", "5")
assign("com.t3tools.t3code", "5")
assign("com.todesktop.230313mzl4w4u92", "6")
assign("com.superlogical.rex", "6")
assign("md.obsidian", "7")
assign("com.apple.mail", "8")
assign("com.flexibits.fantastical2.mac", "8")
assign("com.apple.MobileSMS", "8")
assign("com.apple.ScreenSharing", "9")

wm.rule { bundleId = "", titleSubstring = "Terrain Deformation", layout = "float" }

for _, bundleId in {
    "com.apple.systempreferences",
    "com.apple.SystemPreferences",
    "com.1password.1password",
    "com.raycast.macos",
    "com.apple.finder",
    "com.apple.calculator",
    "com.apple.ActivityMonitor",
    "com.electron.wispr-flow",
} do
    float(bundleId)
end

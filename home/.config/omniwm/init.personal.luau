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

wm.keymap.set("Option+Comma", cmd.toggleWorkspaceLayout())
wm.keymap.set("Option+Period", cmd.toggleColumnTabbed())
wm.keymap.set("Option+Shift+Space", cmd.toggleColumnTabbed())
wm.keymap.set("Option+F", cmd.toggleFullscreen())
wm.keymap.set("Option+Shift+F", cmd.toggleFocusedWindowFloating())
wm.keymap.set("Option+E", cmd.balanceSizes())

wm.keymap.set("Option+Shift+N", wm.act.launch({ "/bin/sh", "-c", '"$HOME/.local/bin/obsidian-capture" new --vault obsidian' }))
wm.keymap.set("Option+Shift+D", wm.act.launch({ "/bin/sh", "-c", '"$HOME/.local/bin/obsidian-capture" daily --vault obsidian' }))

local resize = wm.keymap.mode("resize")
wm.keymap.set("Option+R", resize)
wm.keymap.set("H", cmd.setContainerPrimarySpan("-50"), { mode = "resize", repeatWhileHeld = true })
wm.keymap.set("L", cmd.setContainerPrimarySpan("+50"), { mode = "resize", repeatWhileHeld = true })
wm.keymap.set("J", cmd.setWindowSecondarySpan("+50"), { mode = "resize", repeatWhileHeld = true })
wm.keymap.set("K", cmd.setWindowSecondarySpan("-50"), { mode = "resize", repeatWhileHeld = true })
wm.keymap.set("Minus", cmd.cycleSize("backward"), { mode = "resize" })
wm.keymap.set("Equal", cmd.cycleSize("forward"), { mode = "resize" })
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
assign("org.mozilla.firefoxdeveloperedition", "2")
assign("com.jetbrains.intellij", "3")
assign("com.tinyspeck.slackmacgap", "4")
assign("com.anthropic.claudefordesktop", "5")
assign("com.openai.codex", "5")
assign("com.todesktop.230313mzl4w4u92", "6")
assign("md.obsidian", "7")
assign("com.apple.mail", "8")
assign("com.apple.iCal", "8")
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

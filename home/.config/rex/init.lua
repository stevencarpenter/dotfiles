-- Rex keymap adopted from home/.config/tmux/tmux.conf.
-- The tmux prefix (C-Space) is the first key of each sequence.
-- After an edit, run `rex config check`, then `rex config reload`.
-- Rex does not watch this file.

-- Hosts come from hosts.lua, which dfm renders from 1Password
-- (home/.config/rex/hosts.lua.tpl). A machine without it gets no hosts from this file.
local hosts = (os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/rex/hosts.lua"
local hosts_file = io.open(hosts, "r")
if hosts_file ~= nil then
  hosts_file:close()
  dofile(hosts)
end

local prefix = "ctrl+space"
local shell = "com.superlogical.terminal.shell"
local home = os.getenv("HOME")

local function p(key)
  return prefix .. ">" .. key
end

-- Prefix pressed twice sends C-Space to the program in the pane.
rex.bind(p("ctrl+space"), "pane.send_key", { key = "ctrl+space" })

-- [ PREFIX + r ] Reload the config.
rex.bind(p("r"), "client.config.reload")

-- Move between panes vim style.
rex.bind(p("h"), "pane.focus", { direction = "left" })
rex.bind(p("j"), "pane.focus", { direction = "down" })
rex.bind(p("k"), "pane.focus", { direction = "up" })
rex.bind(p("l"), "pane.focus", { direction = "right" })

-- New tabs and panes start from $HOME, not from the focused pane's
-- directory (same reason as tmux.conf: agent panes keep stale cwds).
rex.action{
  name = "tab_new_home",
  title = "New Tab in Home",
  category = "Tabs",
  run = function(ctx, args)
    local w, err = rex.session.new_window{
      layout = rex.layout.block{ flavor = shell, options = { cwd = home } },
    }
    if err ~= nil then error(err, 0) end
    -- The server makes the window active, but the app keeps showing its
    -- current tab until it is told to move.
    rex.client.queue("session.select", {
      session_id = ctx.session_id,
      window_id = w.window_id,
    })
  end,
}

rex.action{
  name = "split_home",
  title = "Split Pane in Home",
  category = "Panes",
  args = { direction = "string" },
  run = function(ctx, args)
    local _, err = rex.session.new_split{
      anchor_id = ctx.block_id,
      direction = args.direction,
      side = "after",
      focus = true,
      layout = rex.layout.block{ flavor = shell, options = { cwd = home } },
    }
    if err ~= nil then error(err, 0) end
  end,
}

rex.bind(p("c"), "tab_new_home")
rex.bind(p("shift+\\"), "split_home", { direction = "horizontal" }) -- |
rex.bind(p("-"), "split_home", { direction = "vertical" })

-- Previous and next tab (tmux window).
rex.bind(p("ctrl+p"), "client.tab.previous")
rex.bind(p("ctrl+n"), "client.tab.next")

-- Last tab and last pane. Rex keeps one focus history for tabs and panes,
-- so both keys go back to the previous focus.
rex.bind(p("tab"), "client.navigate.back")
rex.bind(p("shift+tab"), "client.navigate.back")

-- [ PREFIX + g ] Vim-golf brief in a floating pane (84% x 90%, centered).
-- The pane closes when less exits.
rex.action{
  name = "vim_golf_brief",
  title = "Vim Golf Brief",
  run = function(ctx, args)
    local _, err = rex.session.new_layer{
      bounds = { 0.08, 0.05, 0.84, 0.90 },
      focus = true,
      layout = rex.layout.block{
        flavor = shell,
        options = { command = { home .. "/.dotfiles/scripts/vim-golf", "brief" } },
      },
    }
    if err ~= nil then error(err, 0) end
  end,
}
rex.bind(p("g"), "vim_golf_brief")

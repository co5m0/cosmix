local terminal = "com.superlogical.terminal"

local prefixes = { "ctrl+a" }

local function prefix(key, action, args)
  for _, p in ipairs(prefixes) do
    rex.bind(p .. ">" .. key, action, args)
  end
end

for _, p in ipairs(prefixes) do
  rex.bind(p .. ">" .. p, "pane.send_key", { key = p })
end

-- Tabs (tmux windows)
prefix("c", "client.tab.new")
prefix("ctrl+h", "client.tab.previous")
prefix("ctrl+l", "client.tab.next")
prefix(",", "client.tab.rename")
for i = 1, 9 do
  prefix(tostring(i), "client.tab.goto", { index = i })
end
prefix("0", "client.tab.goto", { index = 10 })

-- Sessions
prefix("ctrl+c", "session.new")
prefix("ctrl+f", "session.switch")
prefix("s", "session.switch")
prefix("shift+4", "session.rename")

-- Splits
prefix("-", "pane.split", { direction = "down" })
prefix("shift+-", "pane.split", { direction = "right" })
prefix("shift+5", "pane.split", { direction = "right" })
prefix("shift+'", "pane.split", { direction = "down" })

-- Panes
for key, dir in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  prefix(key, "pane.focus", { direction = dir })
  prefix("shift+" .. key, "pane.resize", { direction = dir, amount = 2 })
end
for key, dir in pairs({ up = "up", down = "down", left = "left", right = "right" }) do
  prefix(key, "pane.resize", { direction = dir, amount = 10 })
  prefix("shift+" .. key, "pane.balance")
end
prefix("shift+.", "pane.move.right")
prefix("shift+,", "pane.move.left")
prefix("shift+=", "pane.zoom")
prefix("z", "pane.zoom")
prefix("x", "pane.close")

-- Copy mode
prefix("enter", "pane.copy_mode.enter")
prefix("[", "pane.copy_mode.enter")

prefix("r", "client.config.reload")

local layouts = require("layouts")
rex.action({
  name = "flip_layout",
  title = "Flip Pane Layout",
  run = function(ctx)
    layouts.flip(ctx.session_id)
  end,
})
prefix("space", "flip_layout")

-- vim-tmux-navigator: Ctrl+hjkl goes to vim/fzf, else moves focus.
local vim_like = {
  vi = true, vim = true, nvim = true, view = true, gvim = true, lvim = true,
  vimdiff = true, nvimdiff = true, fzf = true,
}

local function navigate(direction)
  return function(ctx)
    local p = rex.block.call(terminal, "process", { block_id = ctx.block_id })
    local fg = p and p.foreground
    if fg and vim_like[fg.name] then
      return false
    end
    rex.session.focus_direction({ session_id = ctx.session_id, direction = direction })
    return true
  end
end

rex.bind("ctrl+h", navigate("left"))
rex.bind("ctrl+j", navigate("down"))
rex.bind("ctrl+k", navigate("up"))
rex.bind("ctrl+l", navigate("right"))

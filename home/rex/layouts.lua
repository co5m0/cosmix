-- Flips every split in the active window: side-by-side panes become stacked and vice versa.
local M = {}

local flip = { horizontal = "vertical", vertical = "horizontal" }

local function first(node)
  return node.block_id or first(node.split.before)
end

local function rest(node, out)
  if node.split then
    table.insert(out, first(node.split.after))
    rest(node.split.before, out)
    rest(node.split.after, out)
  end
  return out
end

local function build(sid, node)
  if not node.split then return end
  local s = node.split
  rex.session.move_block({
    session_id = sid,
    block_id = first(s.after),
    anchor_block_id = first(s.before),
    direction = flip[s.direction],
    ratio = s.ratio,
  })
  build(sid, s.before)
  build(sid, s.after)
end

function M.flip(sid)
  local view = rex.session.view({ session_id = sid })
  if not view then return end
  local win
  for _, w in ipairs(view.windows) do
    if w.window_id == view.active_window_id then win = w end
  end
  local layer
  for _, l in ipairs(win and win.layers or {}) do
    if l.kind == "tiled" then layer = l end
  end
  if not layer or not layer.layout or not layer.layout.split then return end

  for _, id in ipairs(rest(layer.layout, {})) do
    rex.session.detach_block({ session_id = sid, block_id = id })
  end
  build(sid, layer.layout)
  if win.focused_block_id then
    rex.session.focus_block({ session_id = sid, block_id = win.focused_block_id })
  end
end

return M

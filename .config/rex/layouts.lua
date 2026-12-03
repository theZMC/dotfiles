-- tmux-style layout presets for Rex: prefix Space (next-layout) cycles
-- even-horizontal -> even-vertical -> main-horizontal -> main-vertical -> tiled,
-- and prefix alt+1..5 picks one directly, as in tmux.
--
-- Rex has no layout presets, so this rebuilds the window's tiled layout: every
-- pane but the first is detached (it keeps running) and placed back with
-- session.move_block. Floating panes are left alone.

local M = {}

local terminal = "com.superlogical.terminal"

M.order = { "even-horizontal", "even-vertical", "main-horizontal", "main-vertical", "tiled" }

-- tmux's defaults: main-pane-width 80 cells, main-pane-height 24 lines.
local main_pane_cells = { horizontal = 80, vertical = 24 }

local function check(result, err)
  if result == nil then error(err, 0) end
  return result
end

-- Leaves of a layout tree in tmux's pane order: left to right, top to bottom.
local function leaves(node, out)
  if node.block_id then
    out[#out + 1] = { id = node.block_id, rect = node.rect }
  elseif node.split then
    leaves(node.split.before, out)
    leaves(node.split.after, out)
  end
  return out
end

-- The window holding block_id (in any layer), and its tiled layer.
local function find_window(view, block_id)
  for _, w in ipairs(view.windows or {}) do
    for _, layer in ipairs(w.layers or {}) do
      for _, leaf in ipairs(layer.layout and leaves(layer.layout, {}) or {}) do
        if leaf.id == block_id then
          for _, l in ipairs(w.layers) do
            if l.kind == "tiled" then return w, l end
          end
        end
      end
    end
  end
end

-- The main pane's share of the window, from tmux's size in cells.
local function main_ratio(first, axis)
  local size = rex.block.call(terminal, "size", { block_id = first.id })
  local cells = size and (axis == "horizontal" and size.columns or size.rows)
  local share = first.rect and (axis == "horizontal" and first.rect[3] or first.rect[4])
  if not cells or not share or share <= 0 then return 0.5 end
  local window_cells = cells / share
  return math.max(0.2, math.min(0.8, main_pane_cells[axis] / window_cells))
end

local function place(block, anchor, direction, ratio)
  check(rex.session.move_block{
    block_id = block,
    anchor_block_id = anchor,
    direction = direction,
    side = "after",
    ratio = ratio,
  })
end

-- Lay ids out evenly along direction. ids[1] must already be placed.
local function even(ids, direction)
  local n = #ids
  for i = 2, n do
    -- Splitting ids[i-1] leaves it 1/(panes still to place + 1) of its space.
    place(ids[i], ids[i - 1], direction, 1 / (n - i + 2))
  end
end

local function rest(ids)
  local out = {}
  for i = 2, #ids do out[#out + 1] = ids[i] end
  return out
end

local build = {
  ["even-horizontal"] = function(ids) even(ids, "horizontal") end,
  ["even-vertical"] = function(ids) even(ids, "vertical") end,
  -- Main pane on top, the others side by side below it.
  ["main-horizontal"] = function(ids, ratios)
    place(ids[2], ids[1], "vertical", ratios.vertical)
    even(rest(ids), "horizontal")
  end,
  -- Main pane on the left, the others stacked to its right.
  ["main-vertical"] = function(ids, ratios)
    place(ids[2], ids[1], "horizontal", ratios.horizontal)
    even(rest(ids), "vertical")
  end,
  -- tmux's grid: grow rows, then columns, until every pane fits; fill by row.
  tiled = function(ids)
    local n, rows, cols = #ids, 1, 1
    while rows * cols < n do
      rows = rows + 1
      if rows * cols < n then cols = cols + 1 end
    end
    local leaders = {}
    for r = 0, rows - 1 do leaders[#leaders + 1] = ids[r * cols + 1] end
    even(leaders, "vertical")
    for r = 0, rows - 1 do
      local row = {}
      for c = 1, cols do row[#row + 1] = ids[r * cols + c] end
      even(row, "horizontal")
    end
  end,
}

-- Put any of ids that are still detached back beside the first pane, so a
-- failure halfway never leaves a running pane out of the window.
local function recover(ids)
  local listed = rex.session.list_blocks{}
  local detached = {}
  for _, b in ipairs(listed and listed.blocks or {}) do
    if b.placement ~= "placed" then detached[b.block_id] = true end
  end
  local anchor = ids[1]
  for i = 2, #ids do
    if detached[ids[i]] then
      pcall(place, ids[i], anchor, "horizontal", 0.5)
      anchor = ids[i]
    end
  end
end

-- Remember the last preset per window, like tmux does.
local function state_path(window_id)
  local dir = (os.getenv("TMPDIR") or "/tmp/"):gsub("/?$", "/")
  return dir .. "rex-layout-" .. window_id:gsub("[^%w%-]", "_")
end

local function read_state(window_id)
  local f = io.open(state_path(window_id), "r")
  if not f then return nil end
  local name = f:read("*l")
  f:close()
  return name
end

local function write_state(window_id, name)
  local f = io.open(state_path(window_id), "w")
  if f then
    f:write(name, "\n")
    f:close()
  end
end

function M.apply(ctx, name)
  if not build[name] then error("unknown layout: " .. tostring(name), 0) end
  local view = check(rex.session.view{})
  local window, layer = find_window(view, ctx.block_id)
  if not layer or not layer.layout then return end

  local panes = leaves(layer.layout, {})
  if #panes < 2 then return end

  local ids = {}
  for i, p in ipairs(panes) do ids[i] = p.id end
  local ratios = {
    horizontal = main_ratio(panes[1], "horizontal"),
    vertical = main_ratio(panes[1], "vertical"),
  }

  if window.zoomed_block_id then
    rex.session.zoom_block{ block_id = window.zoomed_block_id, zoom = false }
  end

  for i = 2, #ids do check(rex.session.detach_block{ block_id = ids[i] }) end
  local ok, err = pcall(build[name], ids, ratios)
  if not ok then
    recover(ids)
    error(err, 0)
  end

  rex.session.focus_block{ block_id = window.focused_block_id or ctx.block_id }
  write_state(window.window_id, name)
end

function M.next(ctx)
  local view = check(rex.session.view{})
  local window = find_window(view, ctx.block_id)
  if not window then return end
  local current, index = read_state(window.window_id), 0
  for i, name in ipairs(M.order) do
    if name == current then index = i end
  end
  M.apply(ctx, M.order[index % #M.order + 1])
end

return M

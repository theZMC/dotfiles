-- Rex keybindings that mirror .config/tmux/tmux.conf.
-- Rex doesn't watch this file: run `rex config reload` (or prefix R) after edits.

local terminal = "com.superlogical.terminal"

-- tmux.conf never sets a prefix, so it's tmux's default C-b.
local prefix = "ctrl+b"
local leader = prefix .. ">"

--------------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------------

-- The foreground process of a terminal block, or nil.
local function foreground(block_id)
  local p = rex.block.call(terminal, "process", { block_id = block_id })
  return p and p.foreground
end

-- tmux's #{pane_current_path}: the foreground process's cwd, falling back to
-- whatever the shell last reported.
local function pane_current_path(block_id)
  local fg = foreground(block_id)
  if fg and fg.cwd and fg.cwd ~= "" then return fg.cwd end
  local pwd = rex.block.call(terminal, "pwd", { block_id = block_id })
  return pwd and pwd.pwd
end

local function shell_block(options)
  return rex.layout.block{ flavor = "com.superlogical.terminal.shell", options = options }
end

--------------------------------------------------------------------------------
-- vim-tmux-navigator: ctrl+h/j/k/l
--------------------------------------------------------------------------------
-- When the focused pane runs vim (or a nested tmux), the key falls through to
-- it; nvim's smart-splits calls `rex focus` when it hits its own edge (see
-- .config/nvim/lua/plugins/rex.lua). Otherwise Rex moves focus itself.

-- Same set as vim-tmux-navigator's is_vim regex: g?(view|l?n?vim?x?|fzf)(diff)?
local function is_vim_name(name)
  name = (name or ""):match("[^/]*$"):gsub("^g", ""):gsub("diff$", "")
  return name == "view" or name == "fzf" or name:match("^l?n?vim?x?$") ~= nil
end

local function passes_through(block_id)
  local fg = foreground(block_id)
  if not fg then return false end
  for _, name in ipairs({ fg.argv0, fg.name }) do
    if is_vim_name(name) or (name or ""):match("[^/]*$") == "tmux" then return true end
  end
  return false
end

local function navigate(direction)
  return function(ctx)
    if passes_through(ctx.block_id) then return false end -- send the key on
    -- tmux's select-pane wraps at the edge, so this does too.
    rex.session.focus_direction{ direction = direction, wrap = true }
    return true
  end
end

rex.bind("ctrl+h", navigate("left"))
rex.bind("ctrl+j", navigate("down"))
rex.bind("ctrl+k", navigate("up"))
rex.bind("ctrl+l", navigate("right"))

--------------------------------------------------------------------------------
-- Custom actions
--------------------------------------------------------------------------------

-- bind '"' split-window -v -c "#{pane_current_path}"
-- bind %   split-window -h -c "#{pane_current_path}"
-- (Rex's own pane.split doesn't carry the cwd over, so pass it explicitly.)
local function split_here(direction)
  return function(ctx)
    local split, err = rex.session.new_split{
      anchor_id = ctx.block_id,
      direction = direction,
      side = "after",
      focus = true,
      layout = shell_block{ cwd = pane_current_path(ctx.block_id) },
    }
    if split == nil then error(err, 0) end
  end
end

rex.action{
  name = "split_right_here",
  title = "Split Pane Right in Current Directory",
  category = "Panes",
  run = split_here("horizontal"),
}

rex.action{
  name = "split_down_here",
  title = "Split Pane Down in Current Directory",
  category = "Panes",
  run = split_here("vertical"),
}

-- bind -n C-g display-popup -E -d "#{pane_current_path}" -xC -yC -w 90% -h 90% \
--   "$SHELL -ilc 'lazygit'"
rex.action{
  name = "lazygit_popup",
  title = "Lazygit in Floating Pane",
  category = "Panes",
  keywords = "git popup float",
  run = function(ctx)
    local layer, err = rex.session.new_layer{
      bounds = { 0.05, 0.05, 0.9, 0.9 },
      focus = true,
      layout = shell_block{
        shell = "none",
        command = { os.getenv("SHELL") or "/bin/zsh", "-ilc", "lazygit" },
        cwd = pane_current_path(ctx.block_id),
      },
    }
    if layer == nil then error(err, 0) end
  end,
}

-- Layout presets (tmux's next-layout / select-layout); see layouts.lua.
local layouts = require("layouts")

rex.action{
  name = "layout_next",
  title = "Next Layout",
  category = "Panes",
  keywords = "layout preset cycle tiled even main tmux",
  run = function(ctx) layouts.next(ctx) end,
}

rex.action{
  name = "layout_select",
  title = "Select Layout",
  category = "Panes",
  keywords = "layout preset tiled even main tmux",
  args = { name = "string" },
  run = function(ctx, args) layouts.apply(ctx, args.name) end,
}

--------------------------------------------------------------------------------
-- Root bindings (bind -n)
--------------------------------------------------------------------------------

rex.bind("ctrl+g", "lazygit_popup")

--------------------------------------------------------------------------------
-- Prefix bindings: tmux defaults, tmux-sensible, and tmux.conf
--------------------------------------------------------------------------------
-- Keys are written unshifted (US layout): % is shift+5, " is shift+', etc.

-- Panes
rex.bind(leader .. "shift+5", "split_right_here") -- %
rex.bind(leader .. "shift+'", "split_down_here") -- "
rex.bind(leader .. "z", "pane.zoom")
rex.bind(leader .. "x", "pane.close")
rex.bind(leader .. "o", "pane.focus_next")
rex.bind(leader .. "shift+1", "pane.move_to_new_tab") -- ! break-pane
rex.bind(leader .. "shift+[", "pane.move", { direction = "left" }) -- { swap-pane -U
rex.bind(leader .. "shift+]", "pane.move", { direction = "right" }) -- } swap-pane -D
rex.bind(leader .. "space", "layout_next") -- next-layout
for i, name in ipairs(layouts.order) do
  rex.bind(leader .. "alt+" .. i, "layout_select", { name = name }) -- M-1..M-5
end
for _, dir in ipairs({ "left", "right", "up", "down" }) do
  rex.bind(leader .. dir, "pane.focus", { direction = dir })
  rex.bind(leader .. "ctrl+" .. dir, "pane.resize", { direction = dir })
end

-- Windows (Rex tabs). tmux numbers windows from 0 (no base-index in
-- tmux.conf), so prefix 0 is the first tab, as it is in tmux.
rex.bind(leader .. "c", "client.tab.new")
rex.bind(leader .. "n", "client.tab.next")
rex.bind(leader .. "p", "client.tab.previous")
rex.bind(leader .. "ctrl+n", "client.tab.next") -- tmux-sensible
rex.bind(leader .. "ctrl+p", "client.tab.previous") -- tmux-sensible
rex.bind(leader .. ",", "client.tab.rename")
rex.bind(leader .. "shift+7", "client.tab.close") -- &
for i = 0, 9 do
  rex.bind(leader .. i, "client.tab.goto", { index = i + 1 })
end

-- Sessions
rex.bind(leader .. "s", "session.switch")
rex.bind(leader .. "shift+4", "session.rename") -- $
rex.bind(leader .. "shift+9", "session.previous") -- (
rex.bind(leader .. "shift+0", "session.next") -- )
rex.bind(leader .. "shift+s", "session.new") -- :new-session
rex.bind(leader .. "shift+x", "session.close") -- :kill-session

-- w is tmux's choose-tree: the session picker is the closest match.
-- (pane.go_to, "Go to Anything…", reports itself unavailable here.)
rex.bind(leader .. "w", "session.switch")
-- bind W <fzf window switcher>: the command palette, which also searches actions.
rex.bind(leader .. "shift+w", "client.palette.toggle")

-- Copy mode (mode-keys vi + tmux-yank). Rex's copy mode is vi-style already:
-- v / V / ctrl+v select, y or enter yanks to the clipboard, / and ? search.
rex.bind(leader .. "[", "pane.copy_mode.enter")
rex.bind(leader .. "pageup", "pane.copy_mode.enter")
rex.bind(leader .. "]", "pane.paste")

-- tmux-fuzzback (prefix ?): search the scrollback.
rex.bind(leader .. "shift+/", "client.find.open")

-- tmux-sensible: prefix R reloads the config.
rex.bind(leader .. "shift+r", "client.config.reload")

-- send-prefix: press the prefix twice to send it to the terminal.
rex.bind(leader .. prefix, "pane.send_key", { key = prefix })

--------------------------------------------------------------------------------
-- F12: turn Rex's bindings off so keys reach a nested (ssh) tmux
--------------------------------------------------------------------------------
-- Inside the "off" mode the prefix and ctrl+h/j/k/l go straight to the
-- terminal. Escape is passed through too, since by default it leaves a mode.
rex.bind("f12", "client.mode.enter", { name = "off" })
rex.bind("off/f12", "client.mode.exit")
for _, key in ipairs({ prefix, "ctrl+h", "ctrl+j", "ctrl+k", "ctrl+l", "ctrl+g", "escape" }) do
  rex.bind("off/" .. key, "pane.send_key", { key = key })
end

-- Rex pane navigation (the nvim half of .config/rex/init.lua).
--
-- AstroNvim maps <C-h/j/k/l> to smart-splits, which hands off to tmux at
-- nvim's outer edge. Inside Rex there's no multiplexer for smart-splits to
-- detect, so tell Rex to move focus instead. Inside tmux (even tmux running in
-- Rex) this does nothing and smart-splits keeps talking to tmux.
if vim.env.REX_BLOCK == nil or vim.env.TMUX ~= nil then return {} end

-- Use the CLI that came with this Rex, whatever PATH looks like.
local rex = vim.env.REX_BIN_DIR and (vim.env.REX_BIN_DIR .. "/rex") or "rex"

---@type LazySpec
return {
  "mrjones2014/smart-splits.nvim",
  optional = true,
  opts = {
    -- Wraps at the far edge, like tmux's select-pane and Rex's ctrl+h/j/k/l.
    at_edge = function(ctx) vim.system { rex, "focus", ctx.direction, "--wrap" } end,
  },
}

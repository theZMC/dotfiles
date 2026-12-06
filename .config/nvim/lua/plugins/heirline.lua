-- Keep terminals from stretching the statusline into the padding below it.
--
-- Rex (and Ghostty with window-padding-color = extend) fills the padding under
-- the last row by stretching each cell's background downward. With noice's
-- cmdheight = 0 that row is the statusline, and its "█" separators (see
-- astroui.lua) show their *background* there, the next section's color.
--
-- libghostty never stretches a row that holds a powerline glyph, so end the
-- statusline with one, drawn in its background color so it's invisible. The
-- rest of nvim's padding still takes its colors.

---@type LazySpec
return {
  "rebelot/heirline.nvim",
  optional = true,
  opts = function(_, opts)
    if not opts.statusline then return end
    table.insert(opts.statusline, {
      provider = "\u{E0B0}", -- powerline right-pointing triangle
      -- file_info_bg is the background of the last (nav) section; the
      -- heirline-nvchad-statusline recipe defines it.
      hl = { fg = "file_info_bg", bg = "file_info_bg" },
    })
  end,
}

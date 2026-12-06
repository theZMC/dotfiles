-- Tools managed by mise (~/.config/mise/config.toml) instead of Mason.
-- Community packs may still add these to Mason's ensure_installed list, so filter them out.
local mise_managed = { zls = true }

---@type LazySpec
return {
  {
    "WhoIsSethDaniel/mason-tool-installer.nvim",
    opts = function(_, opts)
      opts.ensure_installed = vim.tbl_filter(
        function(tool) return not mise_managed[type(tool) == "table" and tool[1] or tool] end,
        require("astrocore").list_insert_unique(opts.ensure_installed, {
          "yamlfmt",
          "hclfmt",
          "taplo",
        })
      )
    end,
  },
}

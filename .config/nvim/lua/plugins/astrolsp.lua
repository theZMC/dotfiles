local is_yaml = function(_, bufnr)
  local filetype = vim.api.nvim_get_option_value("filetype", { buf = bufnr })
  return filetype == "yaml" or filetype == "helm"
end

---@type LazySpec
return {
  "AstroNvim/astrolsp",
  ---@type AstroLSPOpts
  opts = {
    -- Servers installed outside Mason (e.g. via mise) must be enabled explicitly
    servers = { "zls" },
    commands = {
      K8sSelectSchema = {
        function() require("k8s_schema").select() end,
        cond = is_yaml,
      },
    },
    mappings = {
      n = {
        ["<leader>lK"] = {
          function() vim.cmd "K8sSelectSchema" end,
          desc = "Select K8s yaml schema",
          cond = is_yaml,
        },
      },
    },
    ---@diagnostic disable: missing-fields
    config = {
      clangd = { capabilities = { offsetEncoding = "utf-8" } },
      jsonls = {
        filetypes = { "json", "jsonc", "json5" },
      },
      gopls = {
        settings = {
          gopls = {
            analyses = {
              shadow = false,
            },
          },
        },
      },
      zls = {
        settings = {
          zls = {
            -- Build-on-save turns on automatically when the project's build.zig
            -- defines a `check` step (see https://zigtools.org/zls/guides/build-on-save/).
            -- Leave `enable_build_on_save` unset so that ZLS only uses build-on-save
            -- when a `check` step exists and doesn't fall back to a slow full `install` build.
            -- `-fincremental` uses Zig's incremental compilation, which reports
            -- semantic/type errors almost instantly after each save.
            build_on_save_args = { "-fincremental" },
          },
        },
      },
    },
  },
}

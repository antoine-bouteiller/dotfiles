-- Nix provides these through extraPackages; mason's copies would shadow them on PATH.
local nix_tools = { "ktlint" }

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        kotlin_language_server = { mason = false },
      },
    },
  },
  {
    "mason-org/mason.nvim",
    opts = function(_, opts)
      opts.ensure_installed = vim.tbl_filter(function(tool)
        return not vim.tbl_contains(nix_tools, tool)
      end, opts.ensure_installed or {})
    end,
  },
}

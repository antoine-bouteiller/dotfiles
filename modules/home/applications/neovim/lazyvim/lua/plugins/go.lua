-- Nix provides these through extraPackages; mason's copies would shadow them on PATH.
local nix_tools = { "goimports", "gofumpt", "golangci-lint" }

return {
  {
    "neovim/nvim-lspconfig",
    opts = {
      servers = {
        gopls = { mason = false },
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

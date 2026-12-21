-- Keymaps are automatically loaded on the VeryLazy event.
-- With the Kitty keyboard protocol, the terminal reports Option and Cmd keys as <M-…> and <D-…>
-- rather than as the shell's control sequences, so map the macOS editing shortcuts explicitly.
local map = vim.keymap.set

map({ "i", "c" }, "<M-BS>", "<C-w>", { desc = "Delete word before cursor" })
map({ "i", "c" }, "<D-BS>", "<C-u>", { desc = "Delete to start of line" })
map("x", "<D-c>", '"+y', { desc = "Copy to system clipboard" })

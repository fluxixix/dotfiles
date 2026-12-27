return {
  {
    "christoomey/vim-tmux-navigator",
    event = "VeryLazy",
    init = function() vim.g.tmux_navigator_no_mappings = 1 end,
    config = function()
      -- Override AstroNvim's built-in split navigation so the keys reach tmux
      -- when there is no split in that direction.
      vim.keymap.set("n", "<C-h>", "<cmd><C-U>TmuxNavigateLeft<cr>", { desc = "Move to left split" })
      vim.keymap.set("n", "<C-j>", "<cmd><C-U>TmuxNavigateDown<cr>", { desc = "Move to below split" })
      vim.keymap.set("n", "<C-k>", "<cmd><C-U>TmuxNavigateUp<cr>", { desc = "Move to above split" })
      vim.keymap.set("n", "<C-l>", "<cmd><C-U>TmuxNavigateRight<cr>", { desc = "Move to right split" })
    end,
  },
}

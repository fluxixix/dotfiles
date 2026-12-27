local function resize(cmd, delta)
  return function()
    local step = vim.v.count1 * 2 * delta
    vim.cmd(cmd .. " " .. step)
  end
end

return {
  {
    "AstroNvim/astrocore",
    ---@type AstroCoreOpts
    opts = {
      mappings = {
        n = {
          -- Buffers
          H = {
            function() require("astrocore.buffer").nav(-vim.v.count1) end,
            desc = "Previous buffer",
          },
          L = {
            function() require("astrocore.buffer").nav(vim.v.count1) end,
            desc = "Next buffer",
          },

          -- Yazi group (mappings are defined in yazi.lua)
          ["<Leader>y"] = { desc = "Yazi" },

          -- Markdown preview toggle (only active in Markdown buffers)
          ["<Leader>mp"] = {
            function()
              if vim.bo.filetype == "markdown" or vim.bo.filetype == "markdown.mdx" then
                local ok, render_markdown = pcall(require, "render-markdown")
                if ok then render_markdown.buf_toggle() end
              end
            end,
            desc = "Toggle Markdown render",
          },

          -- Splits: symbols match the divider
          ["<Leader>-"] = { "<Cmd>split<CR>", desc = "Horizontal Split" },
          ["<Leader>|"] = { "<Cmd>vsplit<CR>", desc = "Vertical Split" },
          ["<Leader>\\"] = false,
          ["\\"] = false,
          ["|"] = false,

          -- Window resize: Alt+h/j/k/l, all four directions consistent
          ["<M-h>"] = { resize("vertical resize", -1), desc = "Resize split left" },
          ["<M-j>"] = { resize("resize", 1), desc = "Resize split down" },
          ["<M-k>"] = { resize("resize", -1), desc = "Resize split up" },
          ["<M-l>"] = { resize("vertical resize", 1), desc = "Resize split right" },
          ["<C-Left>"] = false,
          ["<C-Down>"] = false,
          ["<C-Up>"] = false,
          ["<C-Right>"] = false,
        },
      },
    },
  },
  {
    -- Navigation is handled by vim-tmux-navigator; resize by <M-h/j/k/l> above.
    "smart-splits-nvim/smart-splits.nvim",
    enabled = false,
  },
}

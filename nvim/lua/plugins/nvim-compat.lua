-- Neovim 0.13 turned `diffopt` into a map-style option. AstroNvim v5's default
-- options still assign a list, which fails with "Cannot convert given Lua
-- table". Override it with the map form until AstroNvim is upgraded.
return {
  "AstroNvim/astrocore",
  opts = function(_, opts)
    if vim.fn.has "nvim-0.13" == 1 then
      opts.options = opts.options or {}
      opts.options.opt = opts.options.opt or {}
      opts.options.opt.diffopt = vim.tbl_deep_extend("force", vim.opt.diffopt:get(), {
        algorithm = "histogram",
        linematch = 60,
      })
    end
  end,
}

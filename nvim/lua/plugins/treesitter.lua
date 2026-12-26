-- Customize Treesitter

---@type LazySpec
return {
  "nvim-treesitter/nvim-treesitter",
  opts = {
    ensure_installed = "all",
    ignore_install = { "ipkg", "prolog", "problog" }, -- prolog/problog upstream repo (foxyseta/tree-sitter-prolog) is gone (404)
  },
}

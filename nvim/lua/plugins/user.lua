---@type LazySpec
return {
  "andweeb/presence.nvim",
  {
    "ray-x/lsp_signature.nvim",
    event = "BufRead",
    config = function() require("lsp_signature").setup() end,
  },

  {
    "folke/snacks.nvim",
    opts = {
      dashboard = {
        preset = {
          header = table.concat({
            [[                                                   ]],
            [[                                              ___  ]],
            [[                                           ,o88888 ]],
            [[                                        ,o8888888' ]],
            [[                  ,:o:o:oooo.        ,8O88Pd8888"  ]],
            [[              ,.::.::o:ooooOoOoO. ,oO8O8Pd888'"    ]],
            [[            ,.:.::o:ooOoOoOO8O8OOo.8OOPd8O8O"      ]],
            [[           , ..:.::o:ooOoOOOO8OOOOo.FdO8O8"        ]],
            [[          , ..:.::o:ooOoOO8O888O8O,COCOO"          ]],
            [[         , . ..:.::o:ooOoOOOO8OOOOCOCO"            ]],
            [[          . ..:.::o:ooOoOoOO8O8OCCCC"o             ]],
            [[             . ..:.::o:ooooOoCoCCC"o:o             ]],
            [[             . ..:.::o:o:,cooooCo"oo:o:            ]],
            [[          `   . . ..:.:cocoooo"'o:o:::'            ]],
            [[          .`   . ..::ccccoc"'o:o:o:::'             ]],
            [[         :.:.    ,c:cccc"':.:.:.:.:.'              ]],
            [[       ..:.:"'`::::c:"'..:.:.:.:.:.'               ]],
            [[     ...:.'.:.::::"'    . . . . .'                 ]],
            [[    .. . ....:."' `   .  . . ''                    ]],
            [[  . . . ...."'                                     ]],
            [[  .. . ."'                                         ]],
            [[ .                                                 ]],
            [[                                                   ]],
          }, "\n"),
        },
      },
    },
  },

  -- disable default plugin
  { "max397574/better-escape.nvim", enabled = false },

  {
    "L3MON4D3/LuaSnip",
    config = function(plugin, opts)
      require "astronvim.plugins.configs.luasnip"(plugin, opts)
      local luasnip = require "luasnip"
      luasnip.filetype_extend("javascript", { "javascriptreact" })
    end,
  },

  {
    "windwp/nvim-autopairs",
    config = function(plugin, opts)
      require "astronvim.plugins.configs.nvim-autopairs"(plugin, opts)
      local npairs = require "nvim-autopairs"
      local Rule = require "nvim-autopairs.rule"
      local cond = require "nvim-autopairs.conds"
      npairs.add_rules(
        {
          Rule("$", "$", { "tex", "latex" })
            :with_pair(cond.not_after_regex "%%")
            :with_pair(cond.not_before_regex("xxx", 3))
            :with_move(cond.none())
            :with_del(cond.not_after_regex "xx")
            :with_cr(cond.none()),
        },
        Rule("a", "a", "-vim")
      )
    end,
  },
}

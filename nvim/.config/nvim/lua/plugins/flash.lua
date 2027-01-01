-- Flash overrides: tweak jump behavior on top of the astrocommunity.motion.flash-nvim recipe
---@type LazySpec
return {
  "folke/flash.nvim",
  opts = function(_, opts)
    local utils = require "astrocore"
    return utils.extend_tbl(opts, {
      labels = "asdfghjklqwertyuiopzxcvbnm",
      search = { incremental = true },
      char = {
        autohide = true,
        highlight = { backdrop = false },
      },
    })
  end,
}

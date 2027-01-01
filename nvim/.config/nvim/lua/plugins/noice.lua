-- Noice overrides: center the floating cmdline instead of the command_palette preset's top position
---@type LazySpec
return {
  "folke/noice.nvim",
  opts = function(_, opts)
    local utils = require "astrocore"
    return utils.extend_tbl(opts, {
      presets = { command_palette = false }, -- disable top-anchored palette; use default centered cmdline_popup
      views = {
        cmdline_popup = { position = { row = "50%", col = "50%" } },
      },
    })
  end,
}

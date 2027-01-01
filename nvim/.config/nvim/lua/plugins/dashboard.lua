-- if true then return {} end -- WARN: REMOVE THIS LINE TO ACTIVATE THIS FILE
-- Dashboard: replace default AstroNvim header with maxtensor ASCII art, offset from the top
---@type LazySpec
return {
  "folke/snacks.nvim",
  opts = function(_, opts)
    if not opts.dashboard then opts.dashboard = {} end
    if not opts.dashboard.preset then opts.dashboard.preset = {} end
    opts.dashboard.preset.header = table.concat({
      "",
      "",
      "",
      "███╗   ███╗ █████╗ ██╗  ██╗████████╗███████╗███╗   ██╗███████╗ ██████╗ ██████╗ ",
      "████╗ ████║██╔══██╗╚██╗██╔╝╚══██╔══╝██╔════╝████╗  ██║██╔════╝██╔═══██╗██╔══██╗",
      "██╔████╔██║███████║ ╚███╔╝    ██║   █████╗  ██╔██╗ ██║███████╗██║   ██║██████╔╝",
      "██║╚██╔╝██║██╔══██║ ██╔██╗    ██║   ██╔══╝  ██║╚██╗██║╚════██║██║   ██║██╔══██╗",
      "██║ ╚═╝ ██║██║  ██║██╔╝ ██╗   ██║   ███████╗██║ ╚████║███████║╚██████╔╝██║  ██║",
      "╚═╝     ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝   ╚═╝   ╚══════╝╚═╝  ╚═══╝╚══════╝ ╚═════╝ ╚═╝  ╚═╝",
    }, "\n")
  end,
}

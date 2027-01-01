-- OpenCode keymaps: remap prefix from <Leader>O to <Leader>a
---@type LazySpec
return {
  "AstroNvim/astrocore",
  ---@type AstroCoreOpts
  opts = {
    mappings = {
      n = {
        ["<Leader>O"] = false,
        ["<Leader>Ot"] = false,
                        ["<Leader>Oa"] = false,
        ["<Leader>O+"] = false,
        ["<Leader>Oe"] = false,
        ["<Leader>On"] = false,
        ["<Leader>Os"] = false,

        ["<Leader>a"] = { desc = require("astroui").get_icon("OpenCode", 1, true) .. "OpenCode" },
        ["<Leader>at"] = { function() require("opencode").toggle() end, desc = "Toggle embedded" },
        ["<Leader>aa"] = { function() require("opencode").ask("@this: ", { submit = true }) end, desc = "Ask about this" },
        ["<Leader>ap"] = { function() require("opencode").prompt("@buffer", { append = true }) end, desc = "Add buffer to prompt" },
        ["<Leader>ae"] = { function() require("opencode").prompt("Explain @this and its context", { submit = true }) end, desc = "Explain this code" },
        ["<Leader>an"] = { function() require("opencode").command "session.new" end, desc = "New session" },
        ["<Leader>as"] = { function() require("opencode").select() end, desc = "Select prompt" },
      },
      v = {
        ["<Leader>O"] = false,
        ["<Leader>Oa"] = false,
        ["<Leader>O+"] = false,
        ["<Leader>Os"] = false,

        ["<Leader>a"] = { desc = require("astroui").get_icon("OpenCode", 1, true) .. "OpenCode" },
        ["<Leader>aa"] = { function() require("opencode").ask("@this: ", { submit = true }) end, desc = "Ask about selection" },
        ["<Leader>ap"] = { function() require("opencode").prompt "@this" end, desc = "Add selection to prompt" },
        ["<Leader>as"] = { function() require("opencode").select() end, desc = "Select prompt" },
      },
    },
  },
}

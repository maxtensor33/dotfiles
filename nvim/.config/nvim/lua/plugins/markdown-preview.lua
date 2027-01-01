-- markdown-preview: build from source with npm (prebuilt download via mkdp#util#install failed on this machine)
---@type LazySpec
return {
  "iamcco/markdown-preview.nvim",
  build = "cd app && npm install",
}

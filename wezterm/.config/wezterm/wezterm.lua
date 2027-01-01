-- Pull in the wezterm API
local wezterm = require 'wezterm'

-- This will hold the configuration.
local config = wezterm.config_builder()

-- Geometry
config.initial_cols = 120
config.initial_rows = 28

-- Font / colors
config.font_size = 20
config.font = wezterm.font 'MaxTensorMono Nerd Font'
config.color_scheme = 'Catppuccin Mocha'
-- config.color_scheme = 'OneDark (base16)'

-- Window
config.window_decorations = 'RESIZE'
config.window_padding = {
  left = 10,
  right = 10,
  top = 10,
  bottom = 10,
}

-- 增大顶部标签栏(标题栏)高度
config.use_fancy_tab_bar = true
config.window_frame = {
  font = wezterm.font 'MaxTensorMono Nerd Font',
  font_size = 14,
  active_titlebar_bg = '#1e1e2e',
  inactive_titlebar_bg = '#1e1e2e',
}

-- IME
config.use_ime = true
config.xim_im_name = "fcitx5"


-- 把 fcitx5 的环境变量传递给 wezterm 启动的子进程,
-- 避免子进程 (如 nvim/vim) 出现输入法不可用的问题.
config.set_environment_variables = {
  XMODIFIERS = '@im=fcitx5',
  GTK_IM_MODULE = 'fcitx5',
  QT_IM_MODULE = 'fcitx5',
  QT6_IM_MODULE = 'fcitx5',
  SDL_IM_MODULE = 'fcitx5',
  GLFW_IM_MODULE = 'ibus',
  INPUT_METHOD = 'fcitx5',
  IM_CONFIG_PHASE = '1',
}

-- Keybindings
config.keys = {
  { key = "F11", action = wezterm.action.ToggleFullScreen },
  { key = "q", mods = "CTRL|SHIFT", action = wezterm.action.QuitApplication },
}

return config

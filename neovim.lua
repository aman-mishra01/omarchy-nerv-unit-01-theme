-- NERV Unit-01: Neovim uses nvimgelion, a published Evangelion colour scheme
-- (github.com/nyngwang/nvimgelion), instead of the aether spec Omarchy would
-- otherwise generate from colors.toml. Delete this file to go back to that.
return {
  { "nyngwang/nvimgelion", lazy = false, priority = 1000 },
  { "LazyVim/LazyVim", opts = { colorscheme = "nvimgelion" } },
}

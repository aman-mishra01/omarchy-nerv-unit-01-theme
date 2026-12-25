-- NERV Unit-01 Hyprland overrides: violet -> EVA green -> orange borders.
local active_border_color = {
  colors = { "rgba(5b2e91ee)", "rgba(9ef01aee)", "rgba(fb8c2acc)" },
  angle = 45,
}
local inactive_border_color = "rgba(1c1428cc)"

hl.config({
  general = {
    gaps_in = 4,
    gaps_out = 5,
    border_size = 2,
    col = {
      active_border = active_border_color,
      inactive_border = inactive_border_color,
    },
  },

  decoration = {
    rounding = 3,
    rounding_power = 3,
    shadow = {
      enabled = true,
      range = 18,
      render_power = 4,
      color = "rgba(5b2e9155)",
      color_inactive = "rgba(030207c8)",
    },
  },

  group = {
    col = {
      border_active = active_border_color,
      border_inactive = inactive_border_color,
    },
    groupbar = {
      text_color = "rgb(9ef01a)",
      text_color_inactive = "rgb(e6def2)",
      col = {
        active = "rgba(6a35b86b)",
        inactive = "rgba(1c1428e0)",
      },
    },
  },
})

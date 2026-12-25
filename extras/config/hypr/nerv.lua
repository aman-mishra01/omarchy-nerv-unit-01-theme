-- NERV (nerv-unit-01 theme) window rules.
--
-- The NERV screensaver is a kitty window with class org.omarchy.screensaver
-- (~/.local/bin/nerv-launch-screensaver, started by the eva.idle plugin).
-- Omarchy 4.6 dropped its rules for that class when its own screensaver became
-- a native overlay, so without these it opened as an ordinary tiled window.
o.window("^org\\.omarchy\\.screensaver$", {
  fullscreen = true,
  no_anim = true,
  border_size = 0,
  rounding = 0,
  no_blur = true,
  no_shadow = true,
  opacity = "1 1",
  idle_inhibit = "none",
})

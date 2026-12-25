# NERV // Unit-01 — an Evangelion theme for Omarchy

![NERV Unit-01 desktop](screenshots/desktop.png)

An [Omarchy](https://omarchy.org) theme in Evangelion Unit-01 colours only: armour violet,
EVA green, NERV orange, and NERV red for alerts. With the extras installed it also
changes the lock screen, the screensaver, the bar, the terminal greeting and the prompt.

| | |
|---|---|
| ![SEELE lock screen](screenshots/lock.png) | ![Terminal greeting](screenshots/terminal.png) |
| **SEELE lock screen**: seven SOUND ONLY monoliths wake as you type, an amber sweep while the password is checked, a red 否決 on a wrong one. Clock, battery, keyboard layout and a CAPS LOCK warning. | **Terminal**: the MAGI status panel with the Unit-01 face, a NERV HUD backdrop and a NERV prompt (a failed command shows `PATTERN BLUE <code>`). |

![Bar](screenshots/bar.png)

**Bar**: workspaces in EVA green and violet, the clock in violet and orange, each icon in a
Unit-01 colour, and a battery tag that reads `UMBILICAL` on AC and counts down
`INTERNAL h:mm:ss` on battery. Below 30% it turns orange; below 15% it blinks red.

<img src="screenshots/intro.gif" width="480" alt="Wallpaper boot intro"> 

**Wallpaper intro**: a 6-second MAGI boot plays at login and settles exactly on the NERV HUD wallpaper.

![NERV screensaver](screenshots/screensaver.png)

**Screensaver**: a NERV HUD. The clock is an EVA internal-power style 7-segment display, and its
INTERNAL / EXTERNAL lamps and MAIN ENERGY bar show your real battery and charger. MELCHIOR,
BALTHASAR and CASPER vote on a new proposal every few seconds (承認 or 否決), the EVA-01 synchro
graph runs beside it, and every 75 seconds it cuts to an EVA title card. It fits any screen size,
drifts a few pixels now and then so nothing burns in, and ends on any key, click or mouse move.

## What's in it

- **Theme** (`colors.toml`, `shell.toml`): the palette for every app Omarchy themes, plus
  btop, tmux, kitty and Neovim ([nvimgelion](https://github.com/nyngwang/nvimgelion)).
  Two wallpapers: NERV HUD (with its boot intro) and MAGI vote.
- **SEELE lock screen** and **NERV HUD screensaver**, both drawn by Omarchy's own
  Quickshell, so they stay sharp at any resolution and scale.
- **Bar**: coloured workspaces, clock and icons, and the activity-limit battery tag.
- **Terminal**: fastfetch MAGI greeting with the Unit-01 face, starship prompt, NERV backdrop.
- **Optional**: the SEELE emblem on the disk-unlock boot screen.

## Install

Needs Omarchy 4.6 or newer.

### Colours and wallpapers only

```bash
omarchy theme install https://github.com/aman-mishra01/omarchy-nerv-unit-01-theme
```

Omarchy drops a downloaded theme's kitty, Neovim and Hyprland files, which run code, so
this gives you the palette, bar colours, btop, tmux and the wallpapers with their intro.

### Everything (lock screen, screensaver, bar, terminal)

```bash
git clone https://github.com/aman-mishra01/omarchy-nerv-unit-01-theme ~/nerv-unit-01
~/nerv-unit-01/extras/install.sh --dry-run    # lists every change, changes nothing
~/nerv-unit-01/extras/install.sh
```

Read `extras/install.sh` before you run it. It:

- installs the theme as your own copy, so its kitty, Neovim and Hyprland files apply
- replaces Omarchy's lock, idle, workspaces and clock with patched copies
  (`eva.lock`, `eva.idle`, `eva.workspaces`, `eva.clock`)
- adds the bar plugins `eva.activity-limit` (battery tag) and `eva.icon-colors`
- adds the greeting block to `~/.bashrc` and replaces `~/.config/starship.toml`
- adds `~/.config/fastfetch/nerv.jsonc`
- adds a tmux status line, Neovim's nvimgelion colours, and three Omarchy hooks
- backs up everything it replaces to `~/.local/share/nerv-unit-01/backup-<time>/`

Add `--hide-stock-battery` to take Omarchy's battery icon off the bar, since the NERV tag
shows the same thing.

The terminal parts need **kitty**, **fastfetch** and **starship**. If any is missing:

```bash
omarchy install terminal kitty            # also makes kitty your default terminal
omarchy pkg add fastfetch starship
```

Then try:

```bash
omarchy-shell lock preview          # SEELE lock (click to close)
nerv-launch-screensaver force       # NERV screensaver (any key exits)
```

**SEELE boot logo (optional).** This rebuilds your boot images. It falls back to
Omarchy's own logo on its own if a later Omarchy update changes the boot splash.

```bash
sudo ~/.local/share/nerv-unit-01/seele-splash/install.sh
```

## Updates

Omarchy updates are handled for you. The patched lock, idle, workspaces and clock are
rebuilt from the new Omarchy code after every `omarchy update` (by `eva-shell-sync`,
from a post-update hook), so they keep Omarchy's fixes. If Omarchy changes the
workspaces or clock widget so much that a patch no longer fits, that widget shows its stock
look; if the lock can't be rebuilt, the previous lock stays. Either way you get a notification.

To update the theme itself:

```bash
git -C ~/nerv-unit-01 pull && ~/nerv-unit-01/extras/install.sh
```

## Uninstall

```bash
sudo ~/.local/share/nerv-unit-01/seele-splash/uninstall.sh   # only if you installed the boot logo
~/.local/share/nerv-unit-01/uninstall.sh
```

The uninstaller deletes the files the installer created and puts back the files it replaced.
It removes only the marked NERV lines from `~/.bashrc`, `hyprland.lua`, `tmux.conf` and
`kitty.conf`, and only the NERV plugins from `shell.json`, so your other changes stay.
Omarchy's own lock, idle, workspaces and clock return, and your previous theme is re-applied.

## Change the colours

The bar colours are the `[nerv]` section of `shell.toml`:

```toml
[nerv]
workspace-active = "#9EF01A"   # EVA green
clock-time = "#FB8C2A"         # NERV orange
icon-audio = "#9EF01A"         # any bar widget: icon-<id without "omarchy.">
icon-network = "#B194FA"
tone-low = "#FB8C2A"           # battery tag under 30%
```

A theme without a `[nerv]` section leaves every widget in its stock colours, so other
themes still look normal with the extras installed.

## Layout

```
colors.toml shell.toml btop.theme tmux.conf    theme (what `omarchy theme install` uses)
kitty.conf kitty-overrides.conf neovim.lua     applied only by the full install
hyprland.lua lock-hud.png lock-logo.png
backgrounds/  preview.png
screensaver/hud/                               NERV HUD screensaver (Quickshell, QML)
extras/
  install.sh uninstall.sh
  bin/          eva-shell-sync, nerv-launch-screensaver
  tools/        SeeleHud.qml (lock HUD), bar-patches.py, lock-shot.sh (offscreen lock render)
  plugins/      eva.activity-limit, eva.icon-colors
  config/       fastfetch, starship, hypr, nvim, bashrc greeting
  hooks/        post-update (eva-shell-sync), theme-set (tmux), font-set (kitty faces)
  seele-splash/ optional boot logo (mkinitcpio hook over omarchy-splash)
  generators/   the Python scripts that made the wallpapers, intro, lock texture and face
                (make_nerv_v2.py needs the MSI x EVA Unit-01 wallpaper, which is not included;
                finish_eva_face.py then smooths the face's edges)
```

## Credits and notice

- Palette partly from [nvimgelion](https://github.com/nyngwang/nvimgelion) by nyngwang.
- Built on [Omarchy](https://github.com/omacom/omarchy), [Quickshell](https://quickshell.org),
  [fastfetch](https://github.com/fastfetch-cli/fastfetch) and [starship](https://starship.rs).

This is a non-commercial fan project. It is not affiliated with or endorsed by khara,
Inc., Studio Gainax or any Evangelion rights holder. *Neon Genesis Evangelion*, NERV,
SEELE, MAGI and Evangelion Unit-01, with their logos and artwork, belong to their owners.
The code and configuration here are MIT licensed (see [LICENSE](LICENSE)); that licence
does not cover the Evangelion names, logos or artwork. If you are a rights holder and want
something removed, please open an issue and it will be taken down.

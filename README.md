# Web Stash

Quickshell + Hyprland clipboard manager with a procedural orb web, top-10 ranked nodes, opaque peek cards, pinned items, and a floating full-content viewer.

## Layout
- `quickshell/` — `shell.qml` and `assets/`
- `bin/` — `web-stash-ctl` and capture helper scripts
- `systemd/` — user capture service units

## Hyprland Snippet
Add to `~/.config/hypr/hyprland/keybinds.lua`:

```lua
-- Web Stash global clipboard history (F8)
hl.bind("F8", hl.dsp.exec_cmd("qs -p /home/<USER>/.config/quickshell/web-stash ipc call stash toggle"), { description = "Web Stash: Toggle" })

-- Web Stash: Autostart
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    hl.exec_cmd("qs -p /home/<USER>/.config/quickshell/web-stash -n -d")
end)
```

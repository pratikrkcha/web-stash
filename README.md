<div align="center">

# 🕷️ Web Stash

**A Spider-Man–themed clipboard manager for Hyprland & Quickshell**

Procedural orb web · Hanging pixel Spidey · Top-10 ranked nodes · Persistent pins · Opaque peek cards · Floating full-content viewer

![Quickshell](https://img.shields.io/badge/Quickshell-QtQuick-41CD52?style=flat-square)
![Hyprland](https://img.shields.io/badge/Hyprland-Wayland-00B4D8?style=flat-square)
![cliphist](https://img.shields.io/badge/Backend-cliphist%20%2B%20wl--clipboard-FF453A?style=flat-square)

<br />

<img src="docs/screenshots/web-overlay.jpg" alt="Web Stash procedural orb web overlay" width="90%" />

</div>

---

## ✨ Features

### 🕸️ Procedural Orb Web & Hanging Pixel Spider-Man
- **Deterministic Canvas Web:** Draws 12 radial threads, 6 spiral rings, 8 screen-edge anchor strands, dew drops, and custom silk wraps around each occupied clipboard node (`seed 133742`).
- **Animated Entry & Audio:** An upside-down pixel-art Spider-Man drops down from the top edge on a drawn silk thread with overshoot physics while playing `thwip.wav` via `pw-play`.

<div align="center">
  <a href="https://cdn.jsdelivr.net/gh/pratikrkcha/web-stash@main/docs/thwip-preview.mp4">
    <img src="docs/screenshots/thwip-preview.png" alt="Click to play the Web-Shooter Thwip sound" width="68%" />
  </a>
  <br />
  <sub>🔊 Click the card above to play the web-shooter <code>thwip</code> clip in-browser (<a href="https://cdn.jsdelivr.net/gh/pratikrkcha/web-stash@main/docs/thwip-preview.mp4">MP4 player</a> · <a href="https://cdn.jsdelivr.net/gh/pratikrkcha/web-stash@main/quickshell/assets/thwip.wav">WAV player</a>)</sub>
</div>

### 🎯 Top-10 Ranked Nodes & Persistent Pins ("Stuck" Threads)
- **Top-10 History Slots:** Displays your 10 most recent unpinned clipboard entries as color-coded numbered orbs (`#1`–`#10`) for text and framed thumbnails for images.
- **Pin Up to 8 Favorites:** Stick important text snippets or images (`★` white badge) so they persist in `~/.local/share/web-stash/pins.json` (with pinned images stored in `~/.local/share/web-stash/pins/`), surviving clipboard clears.

### 🃏 Opaque Peek Cards & Quick Actions
- Hovering any orb or stepping with the keyboard reveals a solid `#11111A` peek card positioned cleanly beside the node.
- Shows the item's rank color, type metadata (`Text · N chars` or `Image · W×H`), relative timestamp, a 9-line wrapped text preview or scaled image thumbnail, and one-click **Stick / Unstick**, **Cut**, and **Plain** (paste as `text/plain`) pill buttons.

<div align="center">
  <img src="docs/screenshots/peek-card.jpg" alt="Opaque peek card with Stick, Cut, and Plain actions" width="75%" />
</div>

### 🪟 Draggable Floating Full-Content Viewer
- Clicking the text or image body inside a peek card opens an independent, draggable floating viewer modal above the web (`z: 200`).
- Displays the complete scrollable text or the full uncropped image proportionally (`PreserveAspectFit`) with rank, dimensions/character count, age, and a `×` close button.

<div align="center">
  <img src="docs/screenshots/image-viewer.jpg" alt="Floating full-content image viewer" width="82%" />
</div>

### ⚡ Spatial Keyboard Navigation & Live Filtering
- **Type to Filter:** Start typing anywhere (or press `/`) to filter entries live—prefix matches are ranked ahead of substring matches, and typing `image` matches image entries.
- **Spatial Movement:** Press `X` to enter keyboard selection mode, `Tab` / `Shift+Tab` to cycle by rank, or arrow keys (`↑ ↓ ← →`) to jump spatially across nodes on the web.
- **Instant Number Paste:** Hit `Alt+1` through `Alt+9` (and `Alt+0` for `#10`) to paste directly without moving the mouse.

### 🖥️ Terminal-Aware Auto-Paste
- Copies the chosen entry with `wl-copy`, inspects the focused window via `hyprctl activewindow -j`, and automatically sends `Ctrl+Shift+V` to terminals (`kitty`, `alacritty`, `foot`, `wezterm`, `ghostty`, `konsole`, `gnome-terminal`, `xterm`, `terminator`, `tilix`, `warp`, `rio`) or `Ctrl+V` to GUI apps via `wtype` (with `ydotool` fallback, or a `"Copied"` toast if neither is installed).

### 🔒 Privacy-Aware Background Capture
- Two `systemd --user` watchers (`web-stash-text.service` & `web-stash-image.service`) run `wl-paste --watch web-stash-capture`.
- Automatically ignores `sensitive`, `clear`, and `nil` clipboard states as well as `x-kde-passwordManagerHint` entries, skips payloads larger than 5 MiB, locks `cliphist -max-items 50` writes with `flock`, and notifies the running Quickshell instance over IPC.

---

## 🎮 Controls & Shortcuts

### Mouse
| Action | Effect |
| :--- | :--- |
| **Hover node** | Open peek card |
| **Left-click node** | Paste item (`Shift + Left-click` for plain text) |
| **Right-click node** | Stick / Unstick (pin / unpin) |
| **Middle-click node** | Cut (delete) item |
| **Click peek card body** | Open floating full-content viewer |

### Keyboard
| Shortcut | Effect |
| :--- | :--- |
| `F8` | Toggle Web Stash overlay (Hyprland bind) |
| `Alt+1` .. `Alt+9`, `Alt+0` | Instant paste ranked item `#1`–`#10` |
| `X` | Toggle keyboard selection mode |
| `Tab` / `Shift+Tab` | Step next / previous by rank |
| `↑` `↓` `←` `→` | Spatial navigation between nodes |
| `Enter` / `Shift+Enter` | Paste selected item / paste as plain text |
| `P` (or `Ctrl+P` in search) | Stick / Unstick selected item |
| `Delete` | Cut (delete) selected item |
| `Ctrl+Delete` | Clear all unpinned items (`Enter` confirm, `Esc` cancel) |
| `/` or any text | Start live search (`Backspace` edits query) |
| `Esc` | Step back: cancel confirm → clear search → clear selection → close |

---

## 📦 Dependencies

- **Core:** `quickshell`, `hyprland` (`hyprctl`), `cliphist`, `wl-clipboard` (`wl-paste`, `wl-copy`), `python3`, `flock` (`util-linux`), `bash`
- **Auto-paste:** `wtype` (or `ydotool` fallback)
- **Audio & Thumbnails (recommended):** `pipewire` (`pw-play` for `thwip.wav`), `python-pillow` / `imagemagick` (`magick`) / `ffmpeg` (for `176×128` image thumbnails)
- **Font:** `Inter` (falls back to `sans-serif`)

---

## 🚀 Installation

### 1. Install Quickshell files, scripts, and systemd units

```bash
mkdir -p ~/.config/quickshell/web-stash ~/.local/bin ~/.config/systemd/user

cp -a quickshell/. ~/.config/quickshell/web-stash/
cp bin/web-stash-ctl bin/web-stash-capture ~/.local/bin/
chmod +x ~/.local/bin/web-stash-ctl ~/.local/bin/web-stash-capture

cp systemd/web-stash-text.service systemd/web-stash-image.service ~/.config/systemd/user/
```

> **Note:** Update the `ctl` and `openSound` paths at the top of `~/.config/quickshell/web-stash/shell.qml` (`lines 10–11`) if your home directory is not `/home/lilpaws`.

### 2. Enable clipboard capture services

```bash
systemctl --user daemon-reload
systemctl --user enable --now web-stash-text.service web-stash-image.service
```

### 3. Hyprland configuration

Add to `~/.config/hypr/hyprland/keybinds.lua` (replace `<USER>` with your username):

```lua
-- Web Stash global clipboard history (F8)
hl.bind("F8", hl.dsp.exec_cmd("qs -p /home/<USER>/.config/quickshell/web-stash ipc call stash toggle"), { description = "Web Stash: Toggle" })

-- Web Stash: Autostart
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP")
    hl.exec_cmd("qs -p /home/<USER>/.config/quickshell/web-stash -n -d")
end)
```

---

## 🗂️ Project Layout & Storage

```text
web-stash/
├── bin/
│   ├── web-stash-capture         # wl-paste --watch hook (privacy filter + cliphist + IPC notify)
│   └── web-stash-ctl             # Python backend (ranking, pins, thumbnails, paste, delete)
├── docs/
│   ├── screenshots/              # README showcase screenshots & thwip preview card
│   └── thwip-preview.mp4         # 1.1s web-shooter sound clip with animated waveform
├── quickshell/
│   ├── assets/                   # Hanging/sprite Spidey PNGs, corner webs, thwip.wav
│   └── shell.qml                 # Procedural web canvas, nodes, peek card, viewer, keybinds
└── systemd/
    ├── web-stash-image.service   # User service watching image clipboard updates
    └── web-stash-text.service    # User service watching text clipboard updates
```

Runtime state is stored outside the repo:
- `~/.local/share/web-stash/pins.json` & `pins/` — persistent pinned items and pinned image copies
- `~/.local/share/web-stash/meta.json` — timestamps, character counts, and image dimensions
- `~/.cache/web-stash/` — generated PNG thumbnails (`176×128`)

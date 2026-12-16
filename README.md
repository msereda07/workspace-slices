# Workspace Slices

A scrolling-layout workspace minimap plugin for **Noctalia v5** (Umbriel & niri) and **DMS / Dux Shell** (niri).

```text
Icons inside tiles (current)      Icons beside slices (all)        Slices only (none)
  ━━━━━━━━━                         ━━━━━━━    [🎵]                  ━━━━━━━
  [ 🦊 ][ 💻 ][ 💬 ]                ███▓▓▓     [🦊][💻][💬]          ███▓▓▓
  ━━━━━━━━━━━━                      ━━━━━━━━━━ [📁][📝]              ━━━━━━━━━━
```

Every workspace's on-screen portion lines up in one shared viewport band while strips slide around it as workspaces scroll. When app icons are enabled (`Current workspace` or `All workspaces`), matching rows expand taller to render app icons either **directly inside each column tile** or **beside the slice strip**.

## Settings

Both the **Noctalia v5** and **DMS** plugins share the same configurable style options:

- **App Icons**
  - Mode: `Current workspace` / `All workspaces` / `None (slices only)`
  - Placement: `Inside tiles` / `Beside slices`
  - Target icon size (`8`–`24` px, auto-clamps to bar height and tile bounds)
  - Max icons per row/tile (`1`–`12`, collapses extras into `+N` in beside mode)
  - Group duplicate apps per workspace/column
  - Dim unfocused window icons
- **Colors**
  - Automatic theme palette tracking (Noctalia Material 3 / DMS `Theme`) or custom colors
  - Highlight focused column distinctly from other on-screen columns
  - Custom colors for Active, Focused, Off-screen, Inactive, and Urgent states
  - Adjustable off-screen and inactive opacity
- **Layout & Style**
  - Strip width (`36`–`240` px), slice thickness, row gap, and column gap
  - Corner radius (`0`–`20` px, auto-clamped to slice/tile height)
  - Show/hide empty workspaces
  - Compositor window gap (for niri scroll estimation)

## Installation

### Noctalia v5 (Umbriel & niri)

Add this repository as a custom Git plugin source and enable `msereda07/workspace-slices`:

```bash
noctalia msg plugins source add workspace-slices git https://github.com/msereda07/workspace-slices
noctalia msg plugins enable msereda07/workspace-slices
```

Or declare it in `config.toml` / Home Manager (`programs.noctalia.settings`):

```toml
[[plugins.source]]
name = "workspace-slices"
kind = "git"
location = "https://github.com/msereda07/workspace-slices"
enabled = true

[plugins]
enabled = ["msereda07/workspace-slices"]

[widget.workspace_slices]
type = "msereda07/workspace-slices:bar"
```

Then add `"workspace_slices"` to your bar section (e.g. `bar.default.start`).

### DMS / Dux Shell (niri)

Clone directly into `~/.config/dms/plugins/workspaceSlices`:

```bash
git clone https://github.com/msereda07/workspace-slices ~/.config/dms/plugins/workspaceSlices
```

Or pin it in `~/.config/dms/plugins.lock.json`:

```json
{
  "workspaceSlices": {
    "repo": "https://github.com/msereda07/workspace-slices",
    "commit": "<commit-sha>"
  }
}
```

Enable **Workspace Slices** in **DMS Settings → Plugins**, add `workspaceSlices` to your bar, and customize it from the plugin's settings card.

## Repository Layout

```text
.
├── catalog.toml                        # Noctalia v5 plugin source catalog
├── plugin.json                         # DMS (Dux Shell) plugin manifest
├── dms/
│   ├── WorkspaceSlices.qml             # DMS bar widget
│   └── WorkspaceSlicesSettings.qml     # DMS settings UI
└── workspace-slices/                   # Noctalia v5 plugin
    ├── plugin.toml                     # Manifest & settings schema
    ├── service.luau                    # Shared Umbriel & niri event stream
    ├── widget.luau                     # Declarative Luau bar widget
    └── translations/en.json            # UI labels & tooltips
```

## License

MIT

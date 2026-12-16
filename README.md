# Workspace Slices

A scrolling-layout workspace minimap plugin for **Noctalia v5** (Umbriel & niri) and **DMS / Dux Shell** (niri).

```text
App Icons: Active workspace          App Icons: All workspaces          App Icons: None
  ━━━━━━━                              ━━━━━━━    [🎵]                    ━━━━━━━
  ███▓▓▓  [🦊][💻][💬]                 ███▓▓▓     [🦊][💻][💬]            ███▓▓▓
  ━━━━━━━━━━                           ━━━━━━━━━━ [📁][📝]                ━━━━━━━━━━
```

Every workspace's on-screen portion lines up in one shared viewport band while strips slide around it as workspaces scroll. When app icons are enabled, matching rows expand taller to show app icons right alongside their slice strip.

## Settings

Both the **Noctalia v5** and **DMS** plugins share the same configurable style options:

- **App Icons**
  - Mode: `Active workspace` / `All workspaces` / `None (slices only)`
  - Target icon size (`8`–`24` px, auto-clamps to bar height)
  - Max icons per row (`1`–`12`, collapses extras into `+N`)
  - Group duplicate apps per workspace
  - Dim unfocused window icons
- **Colors**
  - Automatic theme palette tracking (Noctalia Material 3 / DMS `Theme`) or custom colors
  - Highlight focused column distinctly from other on-screen columns
  - Custom colors for Active, Focused, Off-screen, Inactive, and Urgent states
  - Adjustable off-screen and inactive opacity
- **Layout & Style**
  - Strip width, slice thickness, row gap, and column gap
  - Corner style: `Pill` / `Rounded` / `Square`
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

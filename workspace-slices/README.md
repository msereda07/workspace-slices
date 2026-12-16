# Workspace Slices

A scrolling-layout workspace minimap for **Noctalia v5** supporting both **Umbriel** and **niri**.

Each workspace is rendered as a horizontal slice aligned to a shared viewport band. Active workspaces show individual columns (dim off-screen, bright on-screen, with optional focused-column highlighting), while inactive workspaces stay compact.

## Features

- **App Icons (Inside Tiles or Beside Slices)**: Show icons on the **Current workspace**, **All workspaces**, or **None (slices only)** — rendered either directly inside each column tile or alongside the aligned slice strip, with click-to-focus support.
- **Theme & Custom Colors**: Automatically follows your Noctalia palette, or switch to custom color pickers for active, focused, off-screen, inactive, and urgent states plus independent opacity sliders.
- **Layout & Geometry**: Configure strip width (up to 240 px), slice thickness, row/column gaps, corner style (`pill`, `rounded`, `square`), empty workspace visibility, icon grouping, and max icons per row/tile.
- **Native Umbriel & niri Support**: Reads true live viewport geometry on Umbriel (including non-scrolling layouts) and reconstructs niri's scrolling strip natively.

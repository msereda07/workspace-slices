import QtQuick
import qs.Common
import qs.Widgets
import qs.Modules.Plugins
import qs.Modules.Settings.Widgets

PluginSettings {
    id: settingsRoot

    pluginId: "workspaceSlices"

    SettingsCard {
        title: "App Icons"
        iconName: "apps"

        SelectionSetting {
            id: appIconsSetting
            settingKey: "appIcons"
            label: "Show app icons"
            description: "Which workspaces expand to display application icons (inside tiles or beside slices)"
            options: [
                { label: "Current workspace", value: "active" },
                { label: "All workspaces", value: "all" },
                { label: "None (slices only)", value: "none" }
            ]
            defaultValue: "active"
        }

        SelectionSetting {
            visible: appIconsSetting.value !== "none"
            settingKey: "iconPlacement"
            label: "Icon placement"
            description: "Place app icons directly inside each column tile or alongside the slice strip"
            options: [
                { label: "Inside tiles", value: "inside" },
                { label: "Beside slices", value: "beside" }
            ]
            defaultValue: "beside"
        }

        SliderSetting {
            visible: appIconsSetting.value !== "none"
            settingKey: "iconSize"
            label: "Icon size"
            description: "Target size of app icons in expanded rows (auto-clamps to fit the bar height)"
            defaultValue: 14
            minimum: 8
            maximum: 24
            unit: "px"
        }

        SliderSetting {
            visible: appIconsSetting.value !== "none"
            settingKey: "maxIcons"
            label: "Max icons per row"
            description: "Cap how many app icons appear on one row before showing a +N badge"
            defaultValue: 6
            minimum: 1
            maximum: 12
        }

        ToggleSetting {
            visible: appIconsSetting.value !== "none"
            settingKey: "groupIcons"
            label: "Group duplicate apps"
            description: "Show each application once per workspace instead of one icon per window"
            defaultValue: false
        }

        ToggleSetting {
            visible: appIconsSetting.value !== "none"
            settingKey: "dimUnfocusedIcons"
            label: "Dim unfocused icons"
            description: "Subtly lower opacity on app icons that are not the focused window"
            defaultValue: true
        }
    }

    SettingsCard {
        title: "Colors"
        iconName: "palette"

        ToggleSetting {
            id: useThemeColorsSetting
            settingKey: "useThemeColors"
            label: "Use theme colors"
            description: "Follow the active shell palette automatically instead of custom colors"
            defaultValue: true
        }

        ToggleSetting {
            id: highlightFocusedSetting
            settingKey: "highlightFocusedColumn"
            label: "Highlight focused column"
            description: "Distinguish the focused column from other on-screen columns on the active workspace"
            defaultValue: true
        }

        ColorSetting {
            visible: !useThemeColorsSetting.value
            settingKey: "activeColor"
            label: "Active on-screen color"
            description: "Color for visible columns on the active workspace"
            defaultValue: Theme.primary
        }

        ColorSetting {
            visible: !useThemeColorsSetting.value && highlightFocusedSetting.value
            settingKey: "focusedColor"
            label: "Focused column color"
            description: "Accent color for the currently focused column"
            defaultValue: Theme.primary
        }

        ColorSetting {
            visible: !useThemeColorsSetting.value
            settingKey: "offscreenColor"
            label: "Off-screen column color"
            description: "Base color for scrolled-out columns on the active workspace"
            defaultValue: Theme.primary
        }

        ColorSetting {
            visible: !useThemeColorsSetting.value
            settingKey: "inactiveColor"
            label: "Inactive workspace color"
            description: "Base color for non-active workspace slices"
            defaultValue: Theme.surfaceText
        }

        ColorSetting {
            visible: !useThemeColorsSetting.value
            settingKey: "urgentColor"
            label: "Urgent color"
            description: "Highlight color for urgent workspaces and windows"
            defaultValue: Theme.error
        }

        SliderSetting {
            settingKey: "offscreenOpacity"
            label: "Off-screen column opacity"
            description: "Opacity of columns scrolled outside the viewport band"
            defaultValue: 28
            minimum: 5
            maximum: 100
            unit: "%"
        }

        SliderSetting {
            settingKey: "inactiveOpacity"
            label: "Inactive workspace opacity"
            description: "Opacity of inactive workspace strips"
            defaultValue: 65
            minimum: 10
            maximum: 100
            unit: "%"
        }
    }

    SettingsCard {
        title: "Layout & Style"
        iconName: "tune"

        SliderSetting {
            settingKey: "stripWidth"
            label: "Strip width"
            description: "Horizontal width of the minimap slice area"
            defaultValue: 64
            minimum: 36
            maximum: 240
            unit: "px"
        }

        SliderSetting {
            settingKey: "sliceThickness"
            label: "Slice thickness"
            description: "Height of each slice bar"
            defaultValue: 3
            minimum: 2
            maximum: 8
            unit: "px"
        }

        SliderSetting {
            settingKey: "rowGap"
            label: "Row gap"
            description: "Vertical spacing between workspace rows"
            defaultValue: 2
            minimum: 1
            maximum: 6
            unit: "px"
        }

        SliderSetting {
            settingKey: "columnGap"
            label: "Column gap"
            description: "Horizontal spacing between active-workspace column segments"
            defaultValue: 1
            minimum: 0
            maximum: 4
            unit: "px"
        }

        SelectionSetting {
            settingKey: "cornerStyle"
            label: "Corner style"
            description: "Rounding applied to slice bars"
            options: [
                { label: "Pill", value: "pill" },
                { label: "Rounded", value: "rounded" },
                { label: "Square", value: "square" }
            ]
            defaultValue: "pill"
        }

        ToggleSetting {
            settingKey: "showEmptyWorkspaces"
            label: "Show empty workspaces"
            description: "Keep workspaces with no windows visible as a faint viewport-width slice"
            defaultValue: false
        }

        SliderSetting {
            settingKey: "windowGap"
            label: "Compositor window gap"
            description: "Match your niri layout { gaps } value so column spacing aligns accurately"
            defaultValue: 10
            minimum: 0
            maximum: 32
            unit: "px"
        }
    }
}

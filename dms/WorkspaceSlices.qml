import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.Common
import qs.Services
import qs.Widgets
import qs.Modules.Plugins

// Scrolling-layout workspace minimap for DMS (Dux Shell) on niri:
// one row per workspace on this bar's output, stacked in niri's order.
// Every workspace's on-screen slice aligns in one shared viewport band while
// strips slide around it as workspaces scroll. When app icons are enabled
// ("active" or "all"), matching rows expand taller to show app icons either
// directly inside each column tile or right alongside the slice strip.
PluginComponent {
    id: root

    // ── Settings ─────────────────────────────────────────────────────────────
    readonly property string appIcons: pluginData.appIcons || "active"
    readonly property string iconPlacement: pluginData.iconPlacement || "beside"
    readonly property int iconSizePref: Math.max(8, Math.min(24, Number(pluginData.iconSize ?? 14)))
    readonly property int maxIcons: Math.max(1, Math.min(12, Number(pluginData.maxIcons ?? 6)))
    readonly property bool groupIcons: Boolean(pluginData.groupIcons ?? false)
    readonly property bool dimUnfocusedIcons: pluginData.dimUnfocusedIcons !== undefined ? Boolean(pluginData.dimUnfocusedIcons) : true

    readonly property bool useThemeColors: pluginData.useThemeColors !== undefined ? Boolean(pluginData.useThemeColors) : true
    readonly property bool highlightFocusedColumn: pluginData.highlightFocusedColumn !== undefined ? Boolean(pluginData.highlightFocusedColumn) : true
    readonly property real offscreenAlpha: Math.max(0.05, Math.min(1.0, Number(pluginData.offscreenOpacity ?? 28) / 100.0))
    readonly property real inactiveAlpha: Math.max(0.10, Math.min(1.0, Number(pluginData.inactiveOpacity ?? 65) / 100.0))

    readonly property color activeBaseColor: useThemeColors ? Theme.primary : (pluginData.activeColor || Theme.primary)
    readonly property color focusedBaseColor: useThemeColors ? Theme.primary : (pluginData.focusedColor || activeBaseColor)
    readonly property color offscreenBaseColor: useThemeColors ? Theme.primary : (pluginData.offscreenColor || activeBaseColor)
    readonly property color inactiveBaseColor: useThemeColors ? Theme.surfaceText : (pluginData.inactiveColor || Theme.surfaceText)
    readonly property color urgentBaseColor: useThemeColors ? Theme.error : (pluginData.urgentColor || Theme.error)

    // When focused-column highlight is on with theme colors, slightly soften
    // non-focused on-screen columns so the focused column stands out cleanly.
    readonly property color activeColumnColor: (highlightFocusedColumn && useThemeColors)
        ? Theme.withAlpha(activeBaseColor, 0.58)
        : activeBaseColor
    readonly property color focusedColumnColor: focusedBaseColor
    readonly property color offscreenColumnColor: Theme.withAlpha(offscreenBaseColor, offscreenAlpha)
    readonly property color inactiveRowColor: Theme.withAlpha(inactiveBaseColor, inactiveAlpha)
    readonly property color emptyRowColor: Theme.withAlpha(inactiveBaseColor, inactiveAlpha * 0.35)

    // Tile mode (icons inside tiles): tonal fills + crisp borders so icons remain legible.
    readonly property color tileFocusedFill: Theme.withAlpha(focusedBaseColor, 0.34)
    readonly property color tileFocusedBorder: focusedBaseColor
    readonly property color tileActiveFill: Theme.withAlpha(activeBaseColor, 0.20)
    readonly property color tileActiveBorder: Theme.withAlpha(activeBaseColor, 0.58)
    readonly property color tileOffFill: Theme.withAlpha(offscreenBaseColor, Math.max(0.06, Math.min(0.70, offscreenAlpha * 0.85)))
    readonly property color tileOffBorder: Theme.withAlpha(offscreenBaseColor, Math.max(0.14, Math.min(0.85, offscreenAlpha + 0.14)))
    readonly property color tileInactiveFill: Theme.withAlpha(inactiveBaseColor, Math.max(0.08, Math.min(0.60, inactiveAlpha * 0.28)))
    readonly property color tileInactiveBorder: Theme.withAlpha(inactiveBaseColor, Math.max(0.18, Math.min(0.85, inactiveAlpha * 0.58)))
    readonly property color tileInactiveOffFill: Theme.withAlpha(inactiveBaseColor, Math.max(0.05, Math.min(0.40, inactiveAlpha * 0.14)))
    readonly property color tileInactiveOffBorder: Theme.withAlpha(inactiveBaseColor, Math.max(0.10, Math.min(0.55, inactiveAlpha * 0.28)))
    readonly property color tileUrgentFill: Theme.withAlpha(urgentBaseColor, 0.34)
    readonly property color tileUrgentBorder: urgentBaseColor

    readonly property real maxLength: Math.max(36, Math.min(240, Number(pluginData.stripWidth ?? 64)))
    readonly property real sliceThicknessPref: Math.max(2, Math.min(8, Number(pluginData.sliceThickness ?? 3)))
    readonly property real rowGapPref: Math.max(1, Math.min(6, Number(pluginData.rowGap ?? 2)))
    readonly property real columnGap: Math.max(0, Math.min(4, Number(pluginData.columnGap ?? 1)))
    readonly property real cornerRadius: {
        if (pluginData.cornerRadius !== undefined && pluginData.cornerRadius !== null)
            return Math.max(0, Math.min(20, Number(pluginData.cornerRadius)));
        if (pluginData.cornerStyle === "square")
            return 0;
        if (pluginData.cornerStyle === "pill")
            return 20;
        return 4;
    }
    readonly property bool showEmptyWorkspaces: Boolean(pluginData.showEmptyWorkspaces ?? false)
    readonly property real gaps: Math.max(0, Math.min(32, Number(pluginData.windowGap ?? 10)))

    function sliceRadius(h, w) {
        const cap = (w !== undefined && w > 0) ? Math.min(h / 2, w / 2) : (h / 2);
        return Math.min(cornerRadius, Math.max(0, cap));
    }

    // Re-evaluate icon resolution whenever desktop entries change.
    property int _desktopEntriesRevision: 0
    Connections {
        target: DesktopEntries
        function onApplicationsChanged() {
            root._desktopEntriesRevision++;
        }
    }

    // ── Niri scrolling layout reconstruction ─────────────────────────────────
    function resolveWindowIcon(w) {
        const keyBase = w.app_id || w.appId || w.class || w.windowClass || "";
        const moddedId = Paths.moddedAppId(keyBase);
        let coreIcon = "";
        try {
            coreIcon = AppSearchService.windowIcon(keyBase, w) || "";
        } catch (e) {
            coreIcon = "";
        }
        const desktopEntry = moddedId ? DesktopEntries.heuristicLookup(moddedId) : null;
        const icon = coreIcon || Paths.getAppIcon(moddedId, desktopEntry) || "";
        const name = Paths.getAppName(moddedId, desktopEntry) || w.title || keyBase || "?";
        return {
            windowId: w.id,
            appId: moddedId || keyBase || "unknown",
            icon: icon,
            name: name,
            title: w.title || name,
            focused: Boolean(w.is_focused || w.focused),
            urgent: Boolean(w.is_urgent || w.urgent),
            count: 1
        };
    }

    function collectIcons(orderedWindows, activeWindowId) {
        const list = [];
        const byApp = {};
        for (const w of orderedWindows) {
            const info = resolveWindowIcon(w);
            if (w.id === activeWindowId)
                info.focused = true;
            if (groupIcons) {
                const key = info.appId + "|" + info.icon;
                if (byApp[key]) {
                    byApp[key].count++;
                    if (info.focused) {
                        byApp[key].focused = true;
                        byApp[key].windowId = info.windowId;
                    }
                    if (info.urgent)
                        byApp[key].urgent = true;
                    continue;
                }
                byApp[key] = info;
            }
            list.push(info);
        }
        return list;
    }

    function niriColumns(ws, windows, viewWidth, gapSize) {
        const byColumn = [];
        const floating = [];
        for (const w of windows) {
            if (w.workspace_id !== ws.id)
                continue;
            if (w.is_floating || !w.layout || !w.layout.pos_in_scrolling_layout) {
                floating.push(w);
                continue;
            }
            const [col, row] = w.layout.pos_in_scrolling_layout;
            if (!byColumn[col - 1])
                byColumn[col - 1] = [];
            byColumn[col - 1][row - 1] = w;
        }

        let x = 0;
        const result = [];
        const orderedWindows = [];
        for (const column of byColumn) {
            if (!column)
                continue;
            const cells = column.filter(Boolean);
            if (cells.length === 0)
                continue;
            const width = Math.max(...cells.map(w => (w.layout && w.layout.tile_size ? w.layout.tile_size[0] : viewWidth * 0.5)));
            const focusedWin = cells.find(w => w.id === ws.active_window_id || w.is_focused);
            const isFocusedCol = Boolean(focusedWin);
            const isUrgentCol = cells.some(w => w.is_urgent);
            const colIcons = collectIcons(cells, ws.active_window_id);
            const primaryWindowId = focusedWin ? focusedWin.id : (cells.length > 0 ? cells[0].id : null);
            result.push({
                x: x,
                width: width,
                cells: cells,
                focused: isFocusedCol,
                urgent: isUrgentCol,
                icons: colIcons,
                primaryWindowId: primaryWindowId
            });
            for (const c of cells)
                orderedWindows.push(c);
            x += width + gapSize;
        }

        for (const f of floating)
            orderedWindows.push(f);

        // Workspaces with only floating windows still get a single slice so they remain visible.
        if (result.length === 0 && floating.length > 0) {
            const focusedFloat = floating.find(w => w.id === ws.active_window_id || w.is_focused);
            result.push({
                x: 0,
                width: viewWidth,
                cells: floating,
                focused: Boolean(focusedFloat),
                urgent: floating.some(w => w.is_urgent),
                icons: collectIcons(floating, ws.active_window_id),
                primaryWindowId: focusedFloat ? focusedFloat.id : floating[0].id
            });
            x = viewWidth + gapSize;
        }

        const focused = result.find(c => c.focused);
        let scroll = 0;
        if (focused)
            scroll = Math.min(focused.x, Math.max(0, focused.x + focused.width + 2 * gapSize - viewWidth));

        return {
            columns: result,
            width: result.length ? x - gapSize : viewWidth,
            scroll: scroll,
            empty: orderedWindows.length === 0,
            icons: collectIcons(orderedWindows, ws.active_window_id)
        };
    }

    readonly property string outputName: parentScreen?.name ?? NiriService.currentOutput
    readonly property real viewWidth: NiriService.outputs[outputName]?.logical?.width ?? parentScreen?.width ?? 1920

    readonly property var rows: {
        // Track desktop entry updates so icons re-resolve once loaded.
        const _rev = root._desktopEntriesRevision;
        const _grp = root.groupIcons;
        const _empty = root.showEmptyWorkspaces;
        return NiriService.allWorkspaces
            .filter(ws => ws.output === outputName)
            .sort((a, b) => a.idx - b.idx)
            .map(ws => Object.assign({
                id: ws.id,
                idx: ws.idx,
                name: ws.name || String(ws.idx),
                active: ws.is_active,
                urgent: Boolean(ws.is_urgent)
            }, niriColumns(ws, NiriService.windows, viewWidth, gaps)))
            .filter(r => _empty || !r.empty);
    }

    function rowShowsIcons(rowInfo) {
        if (!rowInfo || !rowInfo.icons || rowInfo.icons.length === 0)
            return false;
        if (appIcons === "all")
            return true;
        if (appIcons === "active")
            return Boolean(rowInfo.active);
        return false;
    }

    function rowShowsIconsInside(rowInfo) {
        return iconPlacement === "inside" && rowShowsIcons(rowInfo);
    }

    function rowShowsIconsBeside(rowInfo) {
        return iconPlacement !== "inside" && rowShowsIcons(rowInfo);
    }

    // Where each strip's on-screen part starts: niri keeps a gap at the screen
    // edge, so it's one gap before the scroll position.
    function viewStart(row) {
        return row.scroll - gaps;
    }

    readonly property real reachLeft: rows.length ? Math.max(0, ...rows.map(r => viewStart(r))) : 0
    readonly property real reachRight: rows.length ? Math.max(0, ...rows.map(r => r.width - viewStart(r) - viewWidth)) : 0
    readonly property real scale: maxLength / Math.max(1, reachLeft + viewWidth + reachRight)

    readonly property real bandX: reachLeft * scale
    readonly property real bandWidth: viewWidth * scale

    function focusRelative(step) {
        if (rows.length === 0)
            return;
        const i = rows.findIndex(r => r.active);
        const targetIndex = i < 0 ? 0 : i + step;
        const next = rows[targetIndex];
        if (next)
            NiriService.switchToWorkspace(next.id);
    }

    component Smooth: NumberAnimation {
        duration: Theme.mediumDuration
        easing.type: Theme.emphasizedEasing
    }

    // ── Horizontal bar pill ──────────────────────────────────────────────────
    horizontalBarPill: Component {
        Item {
            id: map

            readonly property bool iconsInsideMode: root.iconPlacement === "inside"
            readonly property real maxAvailHeight: Math.max(14, root.widgetThickness - 4)
            readonly property real rowGap: root.rowGapPref
            readonly property int rowCount: root.rows.length
            readonly property int iconRowCount: {
                let n = 0;
                for (let i = 0; i < root.rows.length; i++) {
                    if (root.rowShowsIcons(root.rows[i]))
                        n++;
                }
                return n;
            }
            readonly property int plainRowCount: Math.max(0, rowCount - iconRowCount)

            // Fit plain slices and expanded icon/tile rows cleanly inside the bar thickness.
            readonly property real plainThickness: {
                if (rowCount === 0)
                    return root.sliceThicknessPref;
                if (iconRowCount === 0) {
                    const target = Math.max(12, root.widgetThickness * 0.65);
                    return Math.max(2, Math.min(root.sliceThicknessPref, (target - rowGap * (rowCount - 1)) / rowCount));
                }
                return Math.max(2, Math.min(root.sliceThicknessPref, 4));
            }

            readonly property real perIconRowAvail: {
                if (iconRowCount === 0)
                    return 0;
                const reserved = rowGap * Math.max(0, rowCount - 1) + plainRowCount * plainThickness;
                return Math.floor((maxAvailHeight - reserved) / iconRowCount);
            }

            readonly property real effectiveIconSize: {
                if (iconRowCount === 0)
                    return 0;
                if (iconsInsideMode) {
                    const maxForTile = Math.max(6, perIconRowAvail - 4);
                    return Math.max(6, Math.min(root.iconSizePref, maxForTile));
                }
                return Math.max(8, Math.min(root.iconSizePref, perIconRowAvail));
            }

            readonly property real tileHeight: {
                if (!iconsInsideMode || iconRowCount === 0)
                    return plainThickness;
                return Math.max(plainThickness, Math.min(perIconRowAvail, effectiveIconSize + 4));
            }

            readonly property real sliceHeight: plainThickness
            readonly property real iconSpacing: effectiveIconSize <= 10 ? 2 : 3
            readonly property real iconSectionGap: 6

            readonly property real maxIconsWidth: {
                if (iconsInsideMode || iconRowCount === 0)
                    return 0;
                let widest = 0;
                for (let i = 0; i < root.rows.length; i++) {
                    const r = root.rows[i];
                    if (!root.rowShowsIconsBeside(r))
                        continue;
                    const shown = Math.min(r.icons.length, root.maxIcons);
                    const overflow = r.icons.length > root.maxIcons ? 14 : 0;
                    const w = shown * effectiveIconSize + Math.max(0, shown - 1) * iconSpacing + (overflow > 0 ? iconSpacing + overflow : 0);
                    if (w > widest)
                        widest = w;
                }
                return widest;
            }

            readonly property real totalContentHeight: {
                if (rowCount === 0)
                    return plainThickness;
                let h = rowGap * Math.max(0, rowCount - 1);
                for (let i = 0; i < root.rows.length; i++) {
                    const r = root.rows[i];
                    if (root.rowShowsIconsInside(r))
                        h += tileHeight;
                    else if (root.rowShowsIconsBeside(r))
                        h += Math.max(sliceHeight, effectiveIconSize);
                    else
                        h += sliceHeight;
                }
                return h;
            }

            property real bandX: root.bandX
            property real bandWidth: root.bandWidth

            Behavior on bandX {
                enabled: !SettingsData.reduceMotion
                Smooth {}
            }
            Behavior on bandWidth {
                enabled: !SettingsData.reduceMotion
                Smooth {}
            }

            implicitWidth: root.maxLength + (maxIconsWidth > 0 ? iconSectionGap + maxIconsWidth : 0)
            implicitHeight: Math.min(root.widgetThickness, Math.max(root.widgetThickness * 0.6, totalContentHeight))

            Behavior on implicitWidth {
                enabled: !SettingsData.reduceMotion
                Smooth {}
            }

            // Whole-widget scroll wheel switches workspaces smoothly.
            WheelHandler {
                id: wsWheel
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                property real deltaAccum: 0
                property bool gestureDone: false
                property Timer resetTimer: Timer {
                    interval: 220
                    onTriggered: {
                        wsWheel.deltaAccum = 0;
                        wsWheel.gestureDone = false;
                    }
                }
                onWheel: event => {
                    if (event.pixelDelta.y === 0) {
                        resetTimer.restart();
                        deltaAccum += event.angleDelta.y;
                        if (Math.abs(deltaAccum) >= 120) {
                            root.focusRelative(deltaAccum > 0 ? -1 : 1);
                            deltaAccum = 0;
                        }
                        return;
                    }
                    resetTimer.restart();
                    if (gestureDone)
                        return;
                    deltaAccum += event.pixelDelta.y;
                    if (Math.abs(deltaAccum) >= 40) {
                        root.focusRelative(deltaAccum > 0 ? -1 : 1);
                        gestureDone = true;
                    }
                }
            }

            Column {
                id: rowsColumn
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                spacing: map.rowGap

                move: Transition {
                    enabled: !SettingsData.reduceMotion
                    Smooth {
                        property: "y"
                    }
                }

                // Delegates keyed by index so niri event rebuilds animate in-place.
                Repeater {
                    model: root.rows.length

                    Item {
                        id: row

                        required property int index
                        readonly property var info: root.rows[index] ?? {
                            id: -1,
                            active: false,
                            urgent: false,
                            empty: true,
                            columns: [],
                            icons: [],
                            width: 0,
                            scroll: 0
                        }
                        readonly property bool showsIconsInside: root.rowShowsIconsInside(info)
                        readonly property bool showsIconsBeside: root.rowShowsIconsBeside(info)
                        readonly property bool segmentedTrack: !info.empty && (info.active || showsIconsInside)
                        readonly property real offset: (root.reachLeft - root.viewStart(info)) * root.scale
                        readonly property real barHeight: map.sliceHeight

                        width: rowsColumn.width
                        height: showsIconsInside
                            ? map.tileHeight
                            : (showsIconsBeside ? Math.max(barHeight, map.effectiveIconSize) : barHeight)

                        Behavior on height {
                            enabled: !SettingsData.reduceMotion
                            Smooth {}
                        }

                        opacity: 0
                        Component.onCompleted: opacity = 1

                        Behavior on opacity {
                            enabled: !SettingsData.reduceMotion
                            Smooth {}
                        }

                        // Slice / tile minimap track (fixed width so every row aligns to the viewport band).
                        Item {
                            id: sliceTrack
                            x: 0
                            anchors.verticalCenter: parent.verticalCenter
                            width: root.maxLength
                            height: row.showsIconsInside ? map.tileHeight : row.barHeight

                            Behavior on height {
                                enabled: !SettingsData.reduceMotion
                                Smooth {}
                            }

                            // Generous click target over the slice track background (switches workspace).
                            MouseArea {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                height: Math.max(row.height, map.rowGap + row.barHeight + 4)
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (row.info.id !== -1)
                                        NiriService.switchToWorkspace(row.info.id);
                                }
                            }

                            // Inactive or empty workspace (when not rendered as icon tiles): single continuous slice.
                            Rectangle {
                                x: row.offset
                                width: Math.max(2, row.info.width * root.scale)
                                height: sliceTrack.height
                                radius: root.sliceRadius(height, width)
                                color: row.info.urgent
                                    ? root.urgentBaseColor
                                    : (row.info.empty ? root.emptyRowColor : root.inactiveRowColor)
                                opacity: row.segmentedTrack ? 0 : 1

                                Behavior on x {
                                    enabled: !SettingsData.reduceMotion
                                    Smooth {}
                                }
                                Behavior on width {
                                    enabled: !SettingsData.reduceMotion
                                    Smooth {}
                                }
                                Behavior on opacity {
                                    enabled: !SettingsData.reduceMotion
                                    Smooth {}
                                }
                            }

                            // Active workspace or icon-tile workspace: segmented columns.
                            Item {
                                anchors.fill: parent
                                opacity: row.segmentedTrack ? 1 : 0

                                Behavior on opacity {
                                    enabled: !SettingsData.reduceMotion
                                    Smooth {}
                                }

                                Repeater {
                                    model: row.info.columns.length

                                    Item {
                                        id: segment

                                        required property int index
                                        readonly property var column: row.info.columns[index] ?? {
                                            x: 0,
                                            width: 0,
                                            focused: false,
                                            urgent: false,
                                            icons: [],
                                            primaryWindowId: null
                                        }
                                        readonly property real tileGap: (row.showsIconsInside && root.columnGap > 0)
                                            ? Math.max(2, root.columnGap)
                                            : root.columnGap
                                        readonly property real onStart: Math.max(segment.x, map.bandX)
                                        readonly property real onEnd: Math.min(segment.x + segment.width, map.bandX + map.bandWidth)
                                        readonly property bool isOnScreen: (onEnd - onStart) >= 1.5

                                        x: row.offset + column.x * root.scale
                                        width: Math.max(row.showsIconsInside ? 2 : 1, column.width * root.scale - tileGap)
                                        height: sliceTrack.height

                                        Behavior on x {
                                            enabled: !SettingsData.reduceMotion
                                            Smooth {}
                                        }
                                        Behavior on width {
                                            enabled: !SettingsData.reduceMotion
                                            Smooth {}
                                        }

                                        // Full column base (off-screen dim in slice mode, tonal card in tile mode).
                                        Rectangle {
                                            anchors.fill: parent
                                            radius: root.sliceRadius(height, width)
                                            color: {
                                                if (!row.showsIconsInside)
                                                    return column.urgent ? Theme.withAlpha(root.urgentBaseColor, 0.5) : root.offscreenColumnColor;
                                                if (column.urgent)
                                                    return root.tileUrgentFill;
                                                if (row.info.active) {
                                                    if (!segment.isOnScreen)
                                                        return root.tileOffFill;
                                                    return (root.highlightFocusedColumn && column.focused)
                                                        ? root.tileFocusedFill
                                                        : root.tileActiveFill;
                                                }
                                                return segment.isOnScreen ? root.tileInactiveFill : root.tileInactiveOffFill;
                                            }
                                            border.width: row.showsIconsInside ? 1 : 0
                                            border.color: {
                                                if (!row.showsIconsInside)
                                                    return "transparent";
                                                if (column.urgent)
                                                    return root.tileUrgentBorder;
                                                if (row.info.active) {
                                                    if (!segment.isOnScreen)
                                                        return root.tileOffBorder;
                                                    return (root.highlightFocusedColumn && column.focused)
                                                        ? root.tileFocusedBorder
                                                        : root.tileActiveBorder;
                                                }
                                                return segment.isOnScreen ? root.tileInactiveBorder : root.tileInactiveOffBorder;
                                            }
                                        }

                                        // Viewport-clipped on-screen highlight (thin slice mode).
                                        Rectangle {
                                            visible: !row.showsIconsInside && segment.isOnScreen
                                            x: segment.onStart - segment.x
                                            width: Math.max(0, segment.onEnd - segment.onStart)
                                            height: parent.height
                                            radius: root.sliceRadius(height, width)
                                            color: column.urgent
                                                ? root.urgentBaseColor
                                                : (root.highlightFocusedColumn && column.focused
                                                    ? root.focusedColumnColor
                                                    : root.activeColumnColor)
                                        }

                                        // Click tile background to focus its primary window (or switch workspace).
                                        MouseArea {
                                            id: tileMouse
                                            anchors.fill: parent
                                            enabled: row.showsIconsInside
                                            hoverEnabled: row.showsIconsInside
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (column.primaryWindowId !== undefined && column.primaryWindowId !== null)
                                                    NiriService.focusWindow(column.primaryWindowId);
                                                else if (row.info.id !== -1)
                                                    NiriService.switchToWorkspace(row.info.id);
                                            }
                                        }

                                        // App icons fitted strictly inside the column tile.
                                        Row {
                                            id: tileIconsRow
                                            readonly property real innerW: Math.max(0, segment.width - 4)
                                            readonly property real innerH: Math.max(0, segment.height - 4)
                                            readonly property real iconPx: Math.floor(Math.min(map.effectiveIconSize, innerH, innerW))
                                            readonly property int iconGap: 2
                                            readonly property int fitCount: (row.showsIconsInside && iconPx >= 6 && column.icons && column.icons.length > 0)
                                                ? Math.min(column.icons.length, root.maxIcons, Math.max(1, Math.floor((innerW + iconGap) / (iconPx + iconGap))))
                                                : 0

                                            anchors.centerIn: parent
                                            spacing: iconGap
                                            visible: fitCount > 0
                                            clip: true

                                            Repeater {
                                                model: tileIconsRow.fitCount > 0 ? column.icons.slice(0, tileIconsRow.fitCount) : []

                                                Item {
                                                    id: tileIconItem
                                                    required property var modelData
                                                    readonly property bool isFocusedTileIcon: Boolean(modelData.focused && row.info.active)

                                                    width: tileIconsRow.iconPx
                                                    height: tileIconsRow.iconPx

                                                    IconImage {
                                                        id: tileAppImg
                                                        anchors.fill: parent
                                                        source: modelData.icon || ""
                                                        opacity: isFocusedTileIcon || !root.dimUnfocusedIcons
                                                            ? 1.0
                                                            : (tileIconMouse.containsMouse || tileMouse.containsMouse
                                                                ? 0.95
                                                                : (row.info.active
                                                                    ? (segment.isOnScreen ? 0.80 : 0.55)
                                                                    : (segment.isOnScreen ? 0.72 : 0.45)))
                                                        visible: status === Image.Ready

                                                        Behavior on opacity {
                                                            enabled: !SettingsData.reduceMotion
                                                            NumberAnimation { duration: 120 }
                                                        }
                                                    }

                                                    // Fallback badge when no desktop icon is available.
                                                    Rectangle {
                                                        anchors.fill: parent
                                                        radius: width / 2
                                                        color: isFocusedTileIcon ? root.focusedColumnColor : root.inactiveRowColor
                                                        opacity: isFocusedTileIcon || !root.dimUnfocusedIcons ? 0.9 : 0.6
                                                        visible: tileAppImg.status !== Image.Ready

                                                        StyledText {
                                                            anchors.centerIn: parent
                                                            text: (modelData.name || "?").slice(0, 1).toUpperCase()
                                                            font.pixelSize: Math.max(6, Math.round(parent.height * 0.62))
                                                            font.weight: Font.Bold
                                                            color: Theme.surface
                                                        }
                                                    }

                                                    MouseArea {
                                                        id: tileIconMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            if (modelData.windowId !== undefined && modelData.windowId !== null)
                                                                NiriService.focusWindow(modelData.windowId);
                                                            else if (row.info.id !== -1)
                                                                NiriService.switchToWorkspace(row.info.id);
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Expanded row app icons right alongside the workspace slice ("beside" mode).
                        Row {
                            id: iconRow
                            x: root.maxLength + map.iconSectionGap
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: map.iconSpacing
                            visible: row.showsIconsBeside && map.effectiveIconSize > 0
                            opacity: row.showsIconsBeside ? 1 : 0

                            Behavior on opacity {
                                enabled: !SettingsData.reduceMotion
                                Smooth {}
                            }

                            Repeater {
                                model: row.showsIconsBeside ? row.info.icons.slice(0, root.maxIcons) : []

                                Item {
                                    id: appIconItem
                                    required property var modelData
                                    readonly property bool isFocusedApp: Boolean(modelData.focused && row.info.active)

                                    width: map.effectiveIconSize
                                    height: map.effectiveIconSize

                                    IconImage {
                                        id: appImg
                                        anchors.fill: parent
                                        source: modelData.icon || ""
                                        opacity: isFocusedApp || !root.dimUnfocusedIcons
                                            ? 1.0
                                            : (iconMouse.containsMouse ? 0.95 : (row.info.active ? 0.68 : 0.55))
                                        visible: status === Image.Ready

                                        Behavior on opacity {
                                            enabled: !SettingsData.reduceMotion
                                            NumberAnimation { duration: 120 }
                                        }
                                    }

                                    // Fallback badge if an app has no resolved desktop icon.
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: width / 2
                                        color: isFocusedApp ? root.focusedColumnColor : root.inactiveRowColor
                                        opacity: isFocusedApp || !root.dimUnfocusedIcons ? 0.9 : 0.55
                                        visible: appImg.status !== Image.Ready

                                        StyledText {
                                            anchors.centerIn: parent
                                            text: (modelData.name || "?").slice(0, 1).toUpperCase()
                                            font.pixelSize: Math.max(7, Math.round(parent.height * 0.62))
                                            font.weight: Font.Bold
                                            color: Theme.surface
                                        }
                                    }

                                    // Subtle accent dot beneath the currently focused window's icon.
                                    Rectangle {
                                        visible: isFocusedApp && root.highlightFocusedColumn && map.effectiveIconSize >= 10
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        anchors.bottom: parent.bottom
                                        anchors.bottomMargin: -2
                                        width: Math.max(3, Math.round(parent.width * 0.35))
                                        height: 2
                                        radius: 1
                                        color: root.focusedColumnColor
                                    }

                                    MouseArea {
                                        id: iconMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.windowId !== undefined && modelData.windowId !== null)
                                                NiriService.focusWindow(modelData.windowId);
                                            else if (row.info.id !== -1)
                                                NiriService.switchToWorkspace(row.info.id);
                                        }
                                    }
                                }
                            }

                            // Overflow "+N" indicator when a workspace exceeds maxIcons.
                            StyledText {
                                visible: row.showsIconsBeside && row.info.icons.length > root.maxIcons
                                anchors.verticalCenter: parent.verticalCenter
                                text: "+" + (row.info.icons.length - root.maxIcons)
                                font.pixelSize: Math.max(8, Math.round(map.effectiveIconSize * 0.72))
                                font.weight: Font.Medium
                                color: row.info.active ? root.activeBaseColor : root.inactiveRowColor
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Vertical bar pill ────────────────────────────────────────────────────
    verticalBarPill: Component {
        Item {
            id: vmap

            readonly property real vStripWidth: Math.max(18, root.widgetThickness - 8)
            readonly property real vScale: vStripWidth / Math.max(1, root.reachLeft + root.viewWidth + root.reachRight)
            readonly property real vBandX: root.reachLeft * vScale
            readonly property real vBandWidth: root.viewWidth * vScale
            readonly property real vIconSize: Math.max(10, Math.min(root.iconSizePref, vStripWidth - 2))
            readonly property real vTileHeight: Math.max(root.sliceThicknessPref, Math.min(vIconSize + 4, vStripWidth))

            implicitWidth: vStripWidth
            implicitHeight: vColumn.implicitHeight + 4

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => root.focusRelative(event.angleDelta.y > 0 ? -1 : 1)
            }

            Column {
                id: vColumn
                anchors.centerIn: parent
                width: vmap.vStripWidth
                spacing: root.rowGapPref + 1

                Repeater {
                    model: root.rows.length

                    Column {
                        id: vrow
                        required property int index
                        readonly property var info: root.rows[index] ?? {
                            id: -1,
                            active: false,
                            urgent: false,
                            empty: true,
                            columns: [],
                            icons: [],
                            width: 0,
                            scroll: 0
                        }
                        readonly property bool showsIconsInside: root.rowShowsIconsInside(info)
                        readonly property bool showsIconsBeside: root.rowShowsIconsBeside(info)
                        readonly property bool segmentedTrack: !info.empty && (info.active || showsIconsInside)
                        readonly property real offset: (root.reachLeft - root.viewStart(info)) * vmap.vScale

                        width: vColumn.width
                        spacing: 2

                        Item {
                            width: vrow.width
                            height: vrow.showsIconsInside ? vmap.vTileHeight : root.sliceThicknessPref

                            MouseArea {
                                anchors.fill: parent
                                anchors.topMargin: -3
                                anchors.bottomMargin: -3
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (vrow.info.id !== -1)
                                        NiriService.switchToWorkspace(vrow.info.id);
                                }
                            }

                            Rectangle {
                                x: vrow.offset
                                width: Math.max(2, vrow.info.width * vmap.vScale)
                                height: parent.height
                                radius: root.sliceRadius(height, width)
                                color: vrow.info.urgent ? root.urgentBaseColor : (vrow.info.empty ? root.emptyRowColor : root.inactiveRowColor)
                                visible: !vrow.segmentedTrack
                            }

                            Item {
                                anchors.fill: parent
                                visible: vrow.segmentedTrack

                                Repeater {
                                    model: vrow.info.columns.length

                                    Item {
                                        id: vseg
                                        required property int index
                                        readonly property var column: vrow.info.columns[index] ?? {
                                            x: 0,
                                            width: 0,
                                            focused: false,
                                            urgent: false,
                                            icons: [],
                                            primaryWindowId: null
                                        }
                                        readonly property real onStart: Math.max(vseg.x, vmap.vBandX)
                                        readonly property real onEnd: Math.min(vseg.x + vseg.width, vmap.vBandX + vmap.vBandWidth)
                                        readonly property bool isOnScreen: (onEnd - onStart) >= 1.0

                                        x: vrow.offset + column.x * vmap.vScale
                                        width: Math.max(vrow.showsIconsInside ? 2 : 1, column.width * vmap.vScale - root.columnGap)
                                        height: parent.height

                                        Rectangle {
                                            anchors.fill: parent
                                            radius: root.sliceRadius(height, width)
                                            color: {
                                                if (!vrow.showsIconsInside)
                                                    return root.offscreenColumnColor;
                                                if (column.urgent)
                                                    return root.tileUrgentFill;
                                                if (vrow.info.active) {
                                                    if (!vseg.isOnScreen)
                                                        return root.tileOffFill;
                                                    return root.highlightFocusedColumn && column.focused
                                                        ? root.tileFocusedFill
                                                        : root.tileActiveFill;
                                                }
                                                return vseg.isOnScreen ? root.tileInactiveFill : root.tileInactiveOffFill;
                                            }
                                            border.width: vrow.showsIconsInside ? 1 : 0
                                            border.color: {
                                                if (!vrow.showsIconsInside)
                                                    return "transparent";
                                                if (column.urgent)
                                                    return root.tileUrgentBorder;
                                                if (vrow.info.active) {
                                                    if (!vseg.isOnScreen)
                                                        return root.tileOffBorder;
                                                    return root.highlightFocusedColumn && column.focused
                                                        ? root.tileFocusedBorder
                                                        : root.tileActiveBorder;
                                                }
                                                return vseg.isOnScreen ? root.tileInactiveBorder : root.tileInactiveOffBorder;
                                            }
                                        }

                                        Rectangle {
                                            visible: !vrow.showsIconsInside && vseg.isOnScreen
                                            x: vseg.onStart - vseg.x
                                            width: Math.max(0, vseg.onEnd - vseg.onStart)
                                            height: parent.height
                                            radius: root.sliceRadius(height, width)
                                            color: root.highlightFocusedColumn && column.focused ? root.focusedColumnColor : root.activeColumnColor
                                        }

                                        MouseArea {
                                            anchors.fill: parent
                                            enabled: vrow.showsIconsInside
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (column.primaryWindowId !== undefined && column.primaryWindowId !== null)
                                                    NiriService.focusWindow(column.primaryWindowId);
                                                else if (vrow.info.id !== -1)
                                                    NiriService.switchToWorkspace(vrow.info.id);
                                            }
                                        }

                                        IconImage {
                                            readonly property var firstIcon: (column.icons && column.icons.length > 0) ? column.icons[0] : null
                                            readonly property real sz: Math.floor(Math.min(vmap.vIconSize, vseg.width - 2, vseg.height - 2))
                                            visible: vrow.showsIconsInside && firstIcon !== null && sz >= 6 && status === Image.Ready
                                            anchors.centerIn: parent
                                            width: Math.max(0, sz)
                                            height: Math.max(0, sz)
                                            source: firstIcon ? (firstIcon.icon || "") : ""
                                            opacity: (firstIcon && firstIcon.focused && vrow.info.active) || !root.dimUnfocusedIcons ? 1.0 : 0.65
                                        }
                                    }
                                }
                            }
                        }

                        Flow {
                            width: vrow.width
                            spacing: 2
                            visible: vrow.showsIconsBeside

                            Repeater {
                                model: vrow.showsIconsBeside ? vrow.info.icons.slice(0, root.maxIcons) : []

                                IconImage {
                                    required property var modelData
                                    width: vmap.vIconSize
                                    height: vmap.vIconSize
                                    source: modelData.icon || ""
                                    opacity: (modelData.focused && vrow.info.active) || !root.dimUnfocusedIcons ? 1.0 : 0.65

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: NiriService.focusWindow(modelData.windowId)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

--!nonstrict
-- Workspace Slices bar widget for Noctalia v5 (Umbriel & niri).
-- Renders viewport-aligned stacked workspace slices and expands rows when app
-- icons are enabled ("active" or "all") to show icons alongside each slice.

local snapshot = {
  compositor = noctalia.compositor.name(),
  available = false,
  workspaces = {},
  windows = {},
  outputWidths = {},
}

local currentRows = {}
local iconCache = {}
local actionSeq = 0

-- ── Settings helpers ─────────────────────────────────────────────────────────

local function clamp(val, lo, hi)
  if val < lo then
    return lo
  end
  if val > hi then
    return hi
  end
  return val
end

local function readConfig()
  local appIcons = noctalia.getConfig("app_icons")
  if appIcons ~= "all" and appIcons ~= "none" then
    appIcons = "active"
  end

  local cornerStyle = noctalia.getConfig("corner_style")
  if cornerStyle ~= "rounded" and cornerStyle ~= "square" then
    cornerStyle = "pill"
  end

  local useTheme = noctalia.getConfig("use_theme_colors")
  if useTheme == nil then
    useTheme = true
  end

  local highlightFocused = noctalia.getConfig("highlight_focused_column")
  if highlightFocused == nil then
    highlightFocused = true
  end

  local dimUnfocused = noctalia.getConfig("dim_unfocused_icons")
  if dimUnfocused == nil then
    dimUnfocused = true
  end

  return {
    appIcons = appIcons,
    iconSize = clamp(tonumber(noctalia.getConfig("icon_size")) or 14, 8, 24),
    maxIcons = clamp(tonumber(noctalia.getConfig("max_icons")) or 6, 1, 12),
    groupIcons = noctalia.getConfig("group_icons") == true,
    dimUnfocusedIcons = dimUnfocused == true,
    useThemeColors = useTheme == true,
    highlightFocusedColumn = highlightFocused == true,
    activeColor = tostring(noctalia.getConfig("active_color") or "#86d6bf"),
    focusedColor = tostring(noctalia.getConfig("focused_color") or "#a9cbe3"),
    offscreenColor = tostring(noctalia.getConfig("offscreen_color") or "#86d6bf"),
    inactiveColor = tostring(noctalia.getConfig("inactive_color") or "#dee4e0"),
    urgentColor = tostring(noctalia.getConfig("urgent_color") or "#ffb4ab"),
    offscreenAlpha = clamp((tonumber(noctalia.getConfig("offscreen_opacity")) or 28) / 100.0, 0.05, 1.0),
    inactiveAlpha = clamp((tonumber(noctalia.getConfig("inactive_opacity")) or 65) / 100.0, 0.10, 1.0),
    stripWidth = clamp(tonumber(noctalia.getConfig("strip_width")) or 64, 36, 160),
    sliceThickness = clamp(tonumber(noctalia.getConfig("slice_thickness")) or 3, 2, 8),
    rowGap = clamp(tonumber(noctalia.getConfig("row_gap")) or 2, 1, 6),
    columnGap = clamp(tonumber(noctalia.getConfig("column_gap")) or 1, 0, 4),
    cornerStyle = cornerStyle,
    showEmpty = noctalia.getConfig("show_empty_workspaces") == true,
    windowGap = clamp(tonumber(noctalia.getConfig("window_gap")) or 10, 0, 32),
  }
end

local function colorWithAlpha(token, alpha)
  local a = clamp(alpha, 0.0, 1.0)
  if type(token) ~= "string" or token == "" then
    return string.format("primary/%.2f", a)
  end
  if string.sub(token, 1, 1) == "#" then
    local base = string.sub(token, 1, 7)
    if #base == 4 then
      local r = string.sub(base, 2, 2)
      local g = string.sub(base, 3, 3)
      local b = string.sub(base, 4, 4)
      base = "#" .. r .. r .. g .. g .. b .. b
    end
    local byte = math.floor(a * 255 + 0.5)
    return string.format("%s%02x", base, byte)
  end
  local slash = string.find(token, "/", 1, true)
  local role = if slash ~= nil then string.sub(token, 1, slash - 1) else token
  return string.format("%s/%.2f", role, a)
end

local function resolvePalette(cfg)
  if cfg.useThemeColors then
    local activeCol = if cfg.highlightFocusedColumn then "primary/0.58" else "primary"
    return {
      active = activeCol,
      focused = "primary",
      offscreen = colorWithAlpha("primary", cfg.offscreenAlpha),
      inactive = colorWithAlpha("on_surface", cfg.inactiveAlpha),
      empty = colorWithAlpha("on_surface", cfg.inactiveAlpha * 0.35),
      urgent = "error",
      urgentOff = "error/0.50",
      overflowText = "on_surface_variant",
    }
  end

  return {
    active = cfg.activeColor,
    focused = if cfg.highlightFocusedColumn then cfg.focusedColor else cfg.activeColor,
    offscreen = colorWithAlpha(cfg.offscreenColor, cfg.offscreenAlpha),
    inactive = colorWithAlpha(cfg.inactiveColor, cfg.inactiveAlpha),
    empty = colorWithAlpha(cfg.inactiveColor, cfg.inactiveAlpha * 0.35),
    urgent = cfg.urgentColor,
    urgentOff = colorWithAlpha(cfg.urgentColor, 0.50),
    overflowText = colorWithAlpha(cfg.inactiveColor, math.min(1.0, cfg.inactiveAlpha + 0.2)),
  }
end

local function sliceRadius(cornerStyle, h)
  if cornerStyle == "square" then
    return 0
  end
  if cornerStyle == "rounded" then
    return math.min(2, h / 2)
  end
  return h / 2
end

local function resolveIconPath(appId, sizePx)
  if type(appId) ~= "string" or appId == "" then
    return nil
  end
  local key = appId .. "@" .. tostring(sizePx)
  local cached = iconCache[key]
  if cached ~= nil then
    if cached == false then
      return nil
    end
    return cached
  end
  local path = noctalia.appIconPath(appId, sizePx)
  iconCache[key] = if path ~= nil and path ~= "" then path else false
  return path
end

local function collectIcons(orderedWindows, groupIcons)
  local icons = {}
  local seen = {}
  for _, w in ipairs(orderedWindows) do
    local appId = tostring(w.appId or "")
    local title = tostring(w.title or appId)
    if title == "" then
      title = "Window"
    end
    if groupIcons and appId ~= "" then
      local existing = seen[appId]
      if existing ~= nil then
        existing.count += 1
        if w.focused then
          existing.focused = true
          existing.windowId = w.id
          existing.title = title
        end
        if w.urgent then
          existing.urgent = true
        end
      else
        local entry = {
          windowId = w.id,
          appId = appId,
          title = title,
          focused = w.focused == true,
          urgent = w.urgent == true,
          count = 1,
        }
        seen[appId] = entry
        table.insert(icons, entry)
      end
    else
      table.insert(icons, {
        windowId = w.id,
        appId = appId,
        title = title,
        focused = w.focused == true,
        urgent = w.urgent == true,
        count = 1,
      })
    end
  end
  return icons
end

-- ── Layout normalization (viewport-relative x coordinates) ───────────────────

local function buildUmbrielRow(ws, allWindows, viewWidth, cfg)
  local scrollingByCol = {}
  local colIndices = {}
  local nonScrolling = {}
  local floating = {}

  for _, w in ipairs(allWindows) do
    if w.workspace == ws.id and w.minimized ~= true and w.pinned ~= true and w.tab_hidden ~= true then
      local normWin = {
        id = w.id,
        appId = w.app_id or "",
        title = w.title or w.app_id or "",
        focused = (w.id == ws.focused_window) or (w.focused == true),
        urgent = w.urgent == true,
        x = tonumber(w.x) or 0,
        y = tonumber(w.y) or 0,
        w = tonumber(w.w) or (viewWidth * 0.5),
        column = tonumber(w.column) or -1,
        row = tonumber(w.row) or 0,
      }
      if w.floating == true then
        table.insert(floating, normWin)
      elseif normWin.column >= 0 then
        if scrollingByCol[normWin.column] == nil then
          scrollingByCol[normWin.column] = {}
          table.insert(colIndices, normWin.column)
        end
        table.insert(scrollingByCol[normWin.column], normWin)
      else
        table.insert(nonScrolling, normWin)
      end
    end
  end

  local columns = {}
  local orderedWindows = {}

  if #colIndices > 0 then
    table.sort(colIndices)
    for _, colIdx in ipairs(colIndices) do
      local cells = scrollingByCol[colIdx]
      table.sort(cells, function(a, b)
        return a.row < b.row
      end)
      local minX = cells[1].x
      local maxEnd = cells[1].x + cells[1].w
      local colFocused = false
      local colUrgent = false
      for _, c in ipairs(cells) do
        if c.x < minX then
          minX = c.x
        end
        if c.x + c.w > maxEnd then
          maxEnd = c.x + c.w
        end
        if c.focused then
          colFocused = true
        end
        if c.urgent then
          colUrgent = true
        end
        table.insert(orderedWindows, c)
      end
      table.insert(columns, {
        x = minX,
        width = math.max(1, maxEnd - minX),
        focused = colFocused,
        urgent = colUrgent,
      })
    end
  elseif #nonScrolling > 0 then
    table.sort(nonScrolling, function(a, b)
      if a.x == b.x then
        return a.y < b.y
      end
      return a.x < b.x
    end)
    -- Group stacked windows sharing essentially the same horizontal band.
    for _, w in ipairs(nonScrolling) do
      table.insert(orderedWindows, w)
      local merged = false
      for _, col in ipairs(columns) do
        if math.abs(col.x - w.x) <= 24 and math.abs(col.width - w.w) <= 24 then
          if w.focused then
            col.focused = true
          end
          if w.urgent then
            col.urgent = true
          end
          merged = true
          break
        end
      end
      if not merged then
        table.insert(columns, {
          x = w.x,
          width = math.max(1, w.w),
          focused = w.focused,
          urgent = w.urgent,
        })
      end
    end
  end

  for _, f in ipairs(floating) do
    table.insert(orderedWindows, f)
  end

  if #columns == 0 and #floating > 0 then
    local anyFocused = false
    local anyUrgent = false
    for _, f in ipairs(floating) do
      if f.focused then
        anyFocused = true
      end
      if f.urgent then
        anyUrgent = true
      end
    end
    table.insert(columns, {
      x = 0,
      width = viewWidth,
      focused = anyFocused,
      urgent = anyUrgent,
    })
  end

  local empty = (#orderedWindows == 0)
  local minX = 0
  local maxX = viewWidth
  if #columns > 0 then
    minX = columns[1].x
    maxX = columns[1].x + columns[1].width
    for _, col in ipairs(columns) do
      if col.x < minX then
        minX = col.x
      end
      if col.x + col.width > maxX then
        maxX = col.x + col.width
      end
    end
  end

  return {
    id = ws.id,
    index = tonumber(ws.index) or 0,
    name = tostring(ws.name or ws.index or ""),
    named = ws.named == true,
    output = ws.output,
    active = ws.active == true,
    urgent = ws.urgent == true,
    empty = empty,
    columns = columns,
    minX = minX,
    maxX = maxX,
    windowCount = #orderedWindows,
    icons = collectIcons(orderedWindows, cfg.groupIcons),
  }
end

local function buildNiriRow(ws, allWindows, viewWidth, cfg)
  local gaps = cfg.windowGap
  local byCol = {}
  local colIndices = {}
  local floating = {}

  for _, w in ipairs(allWindows) do
    if w.workspace_id == ws.id then
      local normWin = {
        id = w.id,
        appId = w.app_id or "",
        title = w.title or w.app_id or "",
        focused = (w.id == ws.active_window_id) or (w.is_focused == true),
        urgent = w.is_urgent == true,
        layout = w.layout,
      }
      local pos = if type(w.layout) == "table" then w.layout.pos_in_scrolling_layout else nil
      if w.is_floating == true or type(pos) ~= "table" or type(pos[1]) ~= "number" then
        table.insert(floating, normWin)
      else
        local colIdx = pos[1]
        normWin.row = tonumber(pos[2]) or 1
        if byCol[colIdx] == nil then
          byCol[colIdx] = {}
          table.insert(colIndices, colIdx)
        end
        table.insert(byCol[colIdx], normWin)
      end
    end
  end

  table.sort(colIndices)
  local x = 0
  local rawCols = {}
  local orderedWindows = {}
  local focusedCol = nil

  for _, colIdx in ipairs(colIndices) do
    local cells = byCol[colIdx]
    table.sort(cells, function(a, b)
      return (a.row or 1) < (b.row or 1)
    end)
    local width = 0
    local colFocused = false
    local colUrgent = false
    for _, c in ipairs(cells) do
      local ts = if type(c.layout) == "table" then c.layout.tile_size else nil
      local tw = if type(ts) == "table" and type(ts[1]) == "number" then ts[1] else (viewWidth * 0.5)
      if tw > width then
        width = tw
      end
      if c.focused then
        colFocused = true
      end
      if c.urgent then
        colUrgent = true
      end
      table.insert(orderedWindows, c)
    end
    local entry = {
      x = x,
      width = math.max(1, width),
      focused = colFocused,
      urgent = colUrgent,
    }
    if colFocused then
      focusedCol = entry
    end
    table.insert(rawCols, entry)
    x += entry.width + gaps
  end

  for _, f in ipairs(floating) do
    table.insert(orderedWindows, f)
  end

  if #rawCols == 0 and #floating > 0 then
    local anyFocused = false
    local anyUrgent = false
    for _, f in ipairs(floating) do
      if f.focused then
        anyFocused = true
      end
      if f.urgent then
        anyUrgent = true
      end
    end
    local entry = { x = 0, width = viewWidth, focused = anyFocused, urgent = anyUrgent }
    if anyFocused then
      focusedCol = entry
    end
    table.insert(rawCols, entry)
  end

  local scroll = 0
  if focusedCol ~= nil then
    scroll = math.min(focusedCol.x, math.max(0, focusedCol.x + focusedCol.width + 2 * gaps - viewWidth))
  end
  local viewStart = scroll - gaps

  local columns = {}
  local minX = 0
  local maxX = viewWidth
  for i, col in ipairs(rawCols) do
    local relX = col.x - viewStart
    local relEnd = relX + col.width
    table.insert(columns, {
      x = relX,
      width = col.width,
      focused = col.focused,
      urgent = col.urgent,
    })
    if i == 1 or relX < minX then
      minX = relX
    end
    if i == 1 or relEnd > maxX then
      maxX = relEnd
    end
  end

  return {
    id = ws.id,
    idx = tonumber(ws.idx) or 0,
    index = tonumber(ws.idx) or 0,
    name = tostring(ws.name or ws.idx or ""),
    named = false,
    output = ws.output,
    active = ws.is_active == true,
    urgent = ws.is_urgent == true,
    empty = (#orderedWindows == 0),
    columns = columns,
    minX = minX,
    maxX = maxX,
    windowCount = #orderedWindows,
    icons = collectIcons(orderedWindows, cfg.groupIcons),
  }
end

local function computeRows(cfg)
  local targetOutput = barWidget.outputName() or noctalia.focusedOutputName()
  local viewWidth = 1920
  if targetOutput ~= nil and type(snapshot.outputWidths) == "table" and type(snapshot.outputWidths[targetOutput]) == "number" then
    viewWidth = snapshot.outputWidths[targetOutput]
  else
    local outs = noctalia.outputs()
    if type(outs) == "table" then
      for _, out in ipairs(outs) do
        if type(out) == "table" and (targetOutput == nil or out.name == targetOutput) and type(out.width) == "number" and out.width > 0 then
          viewWidth = out.width
          break
        end
      end
    end
  end

  local filtered = {}
  for _, ws in ipairs(snapshot.workspaces or {}) do
    if type(ws) == "table" and (targetOutput == nil or ws.output == targetOutput) then
      table.insert(filtered, ws)
    end
  end

  table.sort(filtered, function(a, b)
    local ia = tonumber(a.index or a.idx) or 0
    local ib = tonumber(b.index or b.idx) or 0
    return ia < ib
  end)

  local rows = {}
  for _, ws in ipairs(filtered) do
    local row
    if snapshot.compositor == "umbriel" then
      row = buildUmbrielRow(ws, snapshot.windows or {}, viewWidth, cfg)
    elseif snapshot.compositor == "niri" then
      row = buildNiriRow(ws, snapshot.windows or {}, viewWidth, cfg)
    end
    if row ~= nil and (cfg.showEmpty or not row.empty) then
      table.insert(rows, row)
    end
  end

  return rows, viewWidth
end

-- ── Actions ──────────────────────────────────────────────────────────────────

local function dispatchAction(payload)
  actionSeq += 1
  payload.seq = actionSeq
  noctalia.state.set("workspace_slices.action", payload)
end

local function switchToWorkspace(row)
  dispatchAction({
    kind = "switch_workspace",
    workspace = {
      id = row.id,
      index = row.index,
      idx = row.idx or row.index,
      name = row.name,
      named = row.named,
      output = row.output,
    },
  })
end

local function focusWindow(windowId)
  dispatchAction({
    kind = "focus_window",
    windowId = windowId,
  })
end

-- ── Declarative UI builder ───────────────────────────────────────────────────

local function rowShowsIcons(row, cfg)
  if cfg.appIcons == "none" or #row.icons == 0 then
    return false
  end
  if cfg.appIcons == "all" then
    return true
  end
  return row.active == true
end

local function workspaceTooltip(row)
  if row.windowCount == 0 then
    return noctalia.tr("tooltip.workspace_empty", { name = row.name })
  end
  if row.windowCount == 1 then
    return noctalia.tr("tooltip.workspace_one", { name = row.name })
  end
  return noctalia.tr("tooltip.workspace", { name = row.name, count = row.windowCount })
end

local function buildSliceTrack(row, stripWidth, barHeight, reachLeft, scale, bandStart, bandEnd, cfg, pal)
  local rad = sliceRadius(cfg.cornerStyle, barHeight)
  local children = {}

  if not row.active or row.empty then
    local startPx = clamp((reachLeft + row.minX) * scale, 0, stripWidth)
    local endPx = clamp((reachLeft + row.maxX) * scale, startPx + 2, stripWidth)
    local barW = math.max(2, endPx - startPx)
    if startPx >= 0.5 then
      table.insert(children, ui.box({ width = startPx, height = barHeight }))
    end
    local fillColor = if row.urgent then pal.urgent elseif row.empty then pal.empty else pal.inactive
    table.insert(children, ui.box({
      width = barW,
      height = barHeight,
      fill = fillColor,
      radius = rad,
    }))
    local tail = stripWidth - (startPx + barW)
    if tail >= 0.5 then
      table.insert(children, ui.box({ width = tail, height = barHeight }))
    end
  else
    local cursor = 0
    for idx, col in ipairs(row.columns) do
      local segStart = clamp((reachLeft + col.x) * scale, cursor, stripWidth)
      local rawEnd = (reachLeft + col.x + col.width) * scale - cfg.columnGap
      local segEnd = clamp(math.max(segStart + 1, rawEnd), segStart, stripWidth)
      local segW = segEnd - segStart
      if segW >= 0.5 then
        local gapBefore = segStart - cursor
        if gapBefore >= 0.5 then
          table.insert(children, ui.box({ width = gapBefore, height = barHeight }))
        end

        local offColor = if col.urgent then pal.urgentOff else pal.offscreen
        local onColor = if col.urgent
          then pal.urgent
          elseif (cfg.highlightFocusedColumn and col.focused) then pal.focused
          else pal.active

        local onStart = math.max(segStart, bandStart)
        local onEnd = math.min(segEnd, bandEnd)
        local onW = onEnd - onStart

        if onW < 1.5 then
          -- Entire segment is off-screen (slivers under 1.5px are rounding).
          table.insert(children, ui.box({
            key = "seg_" .. tostring(idx),
            width = segW,
            height = barHeight,
            fill = offColor,
            radius = rad,
          }))
        else
          local leftOff = onStart - segStart
          local rightOff = segEnd - onEnd
          if leftOff >= 0.5 then
            table.insert(children, ui.box({
              width = leftOff,
              height = barHeight,
              fill = offColor,
              radius = rad,
            }))
          end
          table.insert(children, ui.box({
            key = "seg_on_" .. tostring(idx),
            width = onW,
            height = barHeight,
            fill = onColor,
            radius = rad,
          }))
          if rightOff >= 0.5 then
            table.insert(children, ui.box({
              width = rightOff,
              height = barHeight,
              fill = offColor,
              radius = rad,
            }))
          end
        end

        cursor = segEnd
      end
    end

    local tail = stripWidth - cursor
    if tail >= 0.5 then
      table.insert(children, ui.box({ width = tail, height = barHeight }))
    end
  end

  return ui.row({
    width = stripWidth,
    height = barHeight,
    gap = 0,
    align = "center",
    tooltip = workspaceTooltip(row),
    onClick = function()
      switchToWorkspace(row)
    end,
  }, children)
end

local function buildIconNodes(row, effIconSize, cfg, pal)
  local nodes = {}
  local limit = math.min(#row.icons, cfg.maxIcons)

  for i = 1, limit do
    local item = row.icons[i]
    local isFocused = item.focused and row.active
    local op = 1.0
    if not isFocused and cfg.dimUnfocusedIcons then
      op = if row.active then 0.68 else 0.55
    end
    local iconPath = resolveIconPath(item.appId, effIconSize)
    local clickFn = function()
      if item.windowId ~= nil then
        focusWindow(item.windowId)
      else
        switchToWorkspace(row)
      end
    end

    local showFocusBar = isFocused and cfg.highlightFocusedColumn and effIconSize >= 10
    local iconWidget
    if iconPath ~= nil and iconPath ~= "" then
      iconWidget = ui.image({
        key = "ic_" .. tostring(item.windowId or i),
        path = iconPath,
        width = effIconSize,
        height = effIconSize,
        fit = "contain",
        opacity = op,
        tooltip = if showFocusBar then nil else item.title,
        onClick = if showFocusBar then nil else clickFn,
      })
    else
      iconWidget = ui.glyph({
        key = "gl_" .. tostring(item.windowId or i),
        name = "app-window",
        size = math.max(8, effIconSize - 2),
        color = if isFocused then pal.focused else pal.inactive,
        opacity = op,
      })
    end

    if showFocusBar then
      table.insert(nodes, ui.column({
        key = "iw_" .. tostring(item.windowId or i),
        gap = 1,
        align = "center",
        tooltip = item.title,
        onClick = clickFn,
      }, {
        iconWidget,
        ui.box({
          width = math.max(3, math.floor(effIconSize * 0.4)),
          height = 2,
          fill = pal.focused,
          radius = 1,
        }),
      }))
    elseif iconPath == nil or iconPath == "" then
      table.insert(nodes, ui.row({
        key = "iw_" .. tostring(item.windowId or i),
        align = "center",
        tooltip = item.title,
        onClick = clickFn,
      }, { iconWidget }))
    else
      table.insert(nodes, iconWidget)
    end
  end

  if #row.icons > cfg.maxIcons then
    table.insert(nodes, ui.label({
      text = "+" .. tostring(#row.icons - cfg.maxIcons),
      fontSize = math.max(8, math.floor(effIconSize * 0.72)),
      fontWeight = "medium",
      color = if row.active then pal.active else pal.overflowText,
    }))
  end

  return nodes
end

local function render()
  local cfg = readConfig()
  local pal = resolvePalette(cfg)

  if snapshot.compositor ~= "umbriel" and snapshot.compositor ~= "niri" then
    barWidget.setVisible(false)
    barWidget.setTooltip(noctalia.tr("tooltip.unsupported"))
    return
  end

  if snapshot.available ~= true then
    barWidget.setVisible(false)
    return
  end

  local rows, viewWidth = computeRows(cfg)
  currentRows = rows

  if #rows == 0 then
    barWidget.setVisible(false)
    return
  end
  barWidget.setVisible(true)
  barWidget.clearTooltip()

  local reachLeft = 0
  local reachRight = 0
  for _, r in ipairs(rows) do
    local left = math.max(0, -r.minX)
    local right = math.max(0, r.maxX - viewWidth)
    if left > reachLeft then
      reachLeft = left
    end
    if right > reachRight then
      reachRight = right
    end
  end

  local totalSpan = math.max(1, reachLeft + viewWidth + reachRight)
  local vertical = barWidget.isVertical()
  local barThickness = tonumber(noctalia.getSetting("bar.default.thickness")) or 36
  local stripWidth = if vertical then clamp(barThickness - 10, 18, 48) else cfg.stripWidth
  local scale = stripWidth / totalSpan
  local bandStart = reachLeft * scale
  local bandEnd = (reachLeft + viewWidth) * scale

  -- Fit plain rows and expanded icon rows comfortably inside the bar thickness.
  local iconRows = 0
  for _, r in ipairs(rows) do
    if rowShowsIcons(r, cfg) then
      iconRows += 1
    end
  end
  local plainRows = #rows - iconRows

  local maxAvail = math.max(14, barThickness - 6)
  local sliceH = cfg.sliceThickness
  if not vertical then
    if iconRows == 0 then
      local target = math.max(12, barThickness * 0.65)
      sliceH = clamp(math.floor((target - cfg.rowGap * (#rows - 1)) / #rows), 2, cfg.sliceThickness)
    else
      sliceH = clamp(cfg.sliceThickness, 2, 4)
    end
  end

  local effIconSize = cfg.iconSize
  if not vertical and iconRows > 0 then
    local reserved = cfg.rowGap * math.max(0, #rows - 1) + plainRows * sliceH
    local perIconRow = math.floor((maxAvail - reserved) / iconRows)
    effIconSize = clamp(perIconRow, 8, cfg.iconSize)
  elseif vertical then
    effIconSize = clamp(stripWidth - 2, 10, cfg.iconSize)
  end

  local iconGap = if effIconSize <= 10 then 2 else 3
  local rowNodes = {}

  for idx, r in ipairs(rows) do
    local track = buildSliceTrack(r, stripWidth, sliceH, reachLeft, scale, bandStart, bandEnd, cfg, pal)
    local showsIcons = rowShowsIcons(r, cfg)

    if showsIcons then
      local iconNodes = buildIconNodes(r, effIconSize, cfg, pal)
      if vertical then
        table.insert(rowNodes, ui.column({
          key = "ws_" .. tostring(r.id or idx),
          gap = 2,
          align = "center",
        }, {
          track,
          ui.column({ gap = 2, align = "center" }, iconNodes),
        }))
      else
        table.insert(rowNodes, ui.row({
          key = "ws_" .. tostring(r.id or idx),
          gap = 6,
          align = "center",
          minHeight = math.max(sliceH, effIconSize),
        }, {
          track,
          ui.row({ gap = iconGap, align = "center" }, iconNodes),
        }))
      end
    else
      table.insert(rowNodes, ui.row({
        key = "ws_" .. tostring(r.id or idx),
        gap = 0,
        align = "center",
        height = sliceH,
      }, { track }))
    end
  end

  barWidget.render(ui.column({
    gap = cfg.rowGap,
    align = if vertical then "center" else "start",
    justify = "center",
  }, rowNodes))
end

-- ── Entry callbacks ──────────────────────────────────────────────────────────

function update()
  render()
end

function onConfigChanged()
  iconCache = {}
  render()
end

function onScroll(_axis, steps, startsGesture)
  if not startsGesture or #currentRows <= 1 then
    return
  end
  local activeIdx = 0
  for i, r in ipairs(currentRows) do
    if r.active then
      activeIdx = i
      break
    end
  end
  if activeIdx == 0 then
    return
  end
  local delta = if steps > 0 then 1 else -1
  local target = currentRows[activeIdx + delta]
  if target ~= nil then
    switchToWorkspace(target)
  end
end

noctalia.setUpdateInterval(2000)

noctalia.state.watch("workspace_slices.state", function(value)
  if type(value) == "table" then
    snapshot = value
    render()
  end
end)

local initial = noctalia.state.get("workspace_slices.state")
if type(initial) == "table" then
  snapshot = initial
end
render()

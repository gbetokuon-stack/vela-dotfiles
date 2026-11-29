import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Widgets

PanelWindow {
    id: dockWin

    readonly property string pos: Store.dockPosition
    readonly property string styleId: Store.dockStyle
    readonly property string visMode: Store.dockVisibility
    readonly property string indStyle: Store.dockIndicator

    readonly property bool isVertical: pos === "left" || pos === "right"
    readonly property bool isBottom: pos === "bottom"
    readonly property bool isLeft: pos === "left"
    readonly property bool isRight: pos === "right"

    readonly property bool isPrism: styleId === "prism"
    readonly property bool isMacos: styleId === "macos"
    readonly property bool isIsland: styleId === "island"
    readonly property bool isCyber: styleId === "cyber"
    readonly property bool isTaskbar: styleId === "taskbar"
    readonly property bool isMinimal: styleId === "minimal"
    readonly property bool isAura: styleId === "aura"
    readonly property bool isArchbar: styleId === "archbar"

    readonly property int iconBase: Math.max(32, Math.min(60, Store.dockIconSize))
    readonly property real peakScale: Store.dockMagnify ? Math.max(1.0, Math.min(1.7, Store.dockMagScale / 100.0)) : 1.0
    readonly property int padMain: isMinimal ? 6 : (isTaskbar ? 8 : (isAura ? 11 : (isMacos ? 10 : 9)))
    readonly property int iconGap: isMinimal ? 4 : (isAura ? 8 : (isMacos ? 7 : 6))
    readonly property int barThickness: Math.round(iconBase + padMain * 2 + (isCyber ? 6 : 4))
    readonly property int edgeMargin: isTaskbar ? 0 : Math.max(0, Store.dockMargin)
    readonly property int cornerRadius: isTaskbar ? 0 : (isAura ? Math.round(barThickness / 2) : Math.max(0, Store.dockRadius))
    readonly property real bgAlpha: Math.max(0.25, Math.min(0.98, Store.dockOpacity / 100.0))
    readonly property color shellBg: isAura
        ? Colors.alpha(Colors.surfaceContainer, bgAlpha)
        : Colors.alpha(Colors.surfaceContainerLowest, bgAlpha)
    readonly property color shellBorder: isCyber
        ? Colors.alpha(Colors.primary, 0.75)
        : (isAura ? Colors.alpha(Colors.primary, 0.45)
            : (isMacos ? Colors.alpha(Colors.m3onSurface, 0.22)
                : (isMinimal ? Colors.glassBorderSubtle : Colors.glassBorder)))

    readonly property int windowExtent: Math.round(iconBase * Math.max(1.35, peakScale) + edgeMargin + 160)

    anchors {
        bottom: isBottom || isVertical
        top: isVertical
        left: isBottom || isLeft
        right: isBottom || isRight
    }

    implicitHeight: isVertical ? 0 : windowExtent
    implicitWidth: isVertical ? windowExtent : 0
    color: "transparent"
    visible: Store.dockEnabled

    WlrLayershell.namespace: "vela-dock"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    // Smart autohide ignores exclusion zone so windows and games have 100% full screen
    exclusionMode: (visMode === "always" && !hasFullscreen) ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: (visMode === "always" && !hasFullscreen) ? Math.round(barThickness + edgeMargin) : 0

    // Input mask: only visible dock shell + edge reveal strip + open context menu accept pointer clicks
    mask: Region {
        item: dockWin.isRevealed ? dockInteractiveBounds : edgeSensor
        Region { item: edgeSensor }
        Region { item: ctxMenuMaskItem }
    }

    // =================================================================
    // INTELLIHIDE / GAME DODGE / SMART AUTOHIDE ENGINE
    // =================================================================
    property bool edgeHovered: false
    property bool dockHovered: false
    property bool menuHovered: false
    property bool revealSticky: false

    readonly property bool hasFullscreen: Hyprland.focusedWorkspace?.hasFullscreen ?? false
    readonly property bool workspaceOccupied: {
        const ws = Hyprland.focusedWorkspace
        if (!ws) return false
        const tls = ws.toplevels ? ws.toplevels.values : []
        return (tls && tls.length > 0) || (Hyprland.activeToplevel !== null)
    }

    readonly property bool pointerActive: edgeHovered || dockHovered || menuHovered || ctxOpen || revealSticky
    readonly property bool isRevealed: {
        if (!Store.dockEnabled) return false
        if (Store.dockStudioOpen) return true
        if (pointerActive) return true
        if (hasFullscreen) return false
        if (visMode === "always") return true
        if (visMode === "smart") return !workspaceOccupied
        return false // autohide
    }

    property real revealAnim: isRevealed ? 1.0 : 0.0
    Behavior on revealAnim {
        NumberAnimation {
            duration: dockWin.isRevealed ? 240 : 190
            easing.type: dockWin.isRevealed ? Easing.OutQuint : Easing.InCubic
        }
    }

    Timer {
        id: hideGraceTimer
        interval: 420
        repeat: false
        onTriggered: {
            if (!dockWin.edgeHovered && !dockWin.dockHovered && !dockWin.menuHovered && !dockWin.ctxOpen) {
                dockWin.revealSticky = false
            }
        }
    }

    function touchHover() {
        revealSticky = true
        hideGraceTimer.stop()
    }

    function scheduleHideGrace() {
        if (!edgeHovered && !dockHovered && !menuHovered && !ctxOpen) {
            hideGraceTimer.restart()
        }
    }

    // Live Clock & Media
    property string dockClock: Qt.formatDateTime(new Date(), "HH:mm")
    Timer {
        interval: 10000
        running: dockWin.isTaskbar || dockWin.isIsland
        repeat: true
        onTriggered: dockWin.dockClock = Qt.formatDateTime(new Date(), "HH:mm")
    }

    readonly property var activePlayer: {
        const players = Mpris.players.values
        if (!players || players.length === 0) return null
        for (let i = 0; i < players.length; i++) {
            if (players[i].playbackState === MprisPlaybackState.Playing) return players[i]
        }
        return players[0]
    }
    readonly property bool isMediaPlaying: activePlayer !== null && activePlayer.playbackState === MprisPlaybackState.Playing

    // Continuous Gaussian wave magnification tracker
    property bool stripHovered: false
    property real hoverAxisPos: -1000
    property int hoveredAppIdx: -1
    property string hoveredLabel: ""
    property string hoveredSublabel: ""
    property real hoveredCenterAxis: 0

    // Right-click context menu state
    property bool ctxOpen: false
    property var ctxApp: null
    property real ctxAnchorAxis: 0

    function openContextMenu(appData, anchorAxis) {
        ctxApp = appData
        ctxAnchorAxis = anchorAxis
        ctxOpen = true
        touchHover()
    }

    function closeContextMenu() {
        ctxOpen = false
        ctxApp = null
        scheduleHideGrace()
    }

    // Smart app discovery & merger
    function normKey(raw) {
        if (!raw) return ""
        let s = String(raw).trim().toLowerCase()
        if (s.endsWith(".desktop")) s = s.slice(0, -8)
        const parts = s.split(".")
        const tail = parts[parts.length - 1]
        if (tail === "dolphin") return "org.kde.dolphin"
        if (tail === "pavucontrol") return "pavucontrol"
        if (s.includes("firefox")) return "firefox"
        if (s.includes("kitty")) return "kitty"
        if (s.includes("chromium")) return "chromium"
        if (s.includes("brave")) return "brave"
        if (s.includes("code")) return "code"
        if (s.includes("antigravity")) return "antigravity"
        return s
    }

    function fallbackGlyph(idStr) {
        const s = String(idStr || "").toLowerCase()
        if (s.includes("kitty") || s.includes("term") || s.includes("alacritty")) return "󰆍"
        if (s.includes("firefox") || s.includes("zen")) return "󰈹"
        if (s.includes("chrom") || s.includes("brave")) return "󰊯"
        if (s.includes("dolphin") || s.includes("thunar") || s.includes("files")) return "󰉋"
        if (s.includes("btop") || s.includes("htop")) return "󰍛"
        if (s.includes("pavucontrol") || s.includes("audio")) return "󰕾"
        if (s.includes("code") || s.includes("vscod")) return "󰨞"
        if (s.includes("antigravity")) return "󰚩"
        if (s.includes("discord") || s.includes("vesktop")) return "󰙯"
        if (s.includes("spotify")) return "󰓇"
        if (s.includes("steam")) return "󰓓"
        if (s.includes("obs")) return "󰑋"
        if (s.includes("mpv") || s.includes("vlc")) return "󰐊"
        return "󰣆"
    }

    function findCatalogApp(key) {
        const list = Store.apps || []
        const k = normKey(key)
        const rawLower = String(key || "").toLowerCase()
        for (let i = 0; i < list.length; i++) {
            const a = list[i]
            const aid = String(a.id || "").toLowerCase()
            const aname = String(a.name || "").toLowerCase()
            const aicon = String(a.icon || "").toLowerCase()
            if (aid === rawLower || normKey(aid) === k) return a
            if (aicon === rawLower || normKey(aicon) === k) return a
            if (rawLower === "kitty" && aid === "vela-terminal") return a
            if (aname === rawLower) return a
        }
        for (let i = 0; i < list.length; i++) {
            const a = list[i]
            const aid = String(a.id || "").toLowerCase()
            if (k.length >= 3 && (aid.includes(k) || k.includes(aid))) return a
        }
        return null
    }

    function resolveIcon(iconName, appId) {
        const tries = []
        if (iconName) tries.push(iconName)
        if (appId) {
            tries.push(appId)
            const parts = String(appId).split(".")
            if (parts.length > 1) tries.push(parts[parts.length - 1])
            tries.push(String(appId).toLowerCase())
        }
        const norm = normKey(appId)
        if (norm === "org.kde.dolphin") tries.push("system-file-manager", "dolphin")
        if (norm === "pavucontrol") tries.push("multimedia-volume-control", "pavucontrol")
        if (norm === "btop") tries.push("btop", "utilities-system-monitor")
        if (norm === "kitty") tries.push("kitty", "utilities-terminal")
        if (norm === "firefox") tries.push("firefox", "web-browser")
        for (let i = 0; i < tries.length; i++) {
            const cand = String(tries[i] || "").trim()
            if (!cand || cand.startsWith("/") || cand.startsWith("file://")) continue
            if (Quickshell.hasThemeIcon(cand)) {
                const p = Quickshell.iconPath(cand, true)
                if (p && p.length > 0) return p
            }
        }
        return ""
    }

    readonly property var dockApps: {
        const _activeTl = ToplevelManager.activeToplevel
        const _hyprAct = Hyprland.activeToplevel
        const _appsCatalog = Store.apps
        const pinnedIds = Array.isArray(Store.dockPinned) ? Store.dockPinned : []
        const liveTls = ToplevelManager.toplevels ? ToplevelManager.toplevels.values : []

        const byKey = {}
        const ordered = []

        for (let i = 0; i < pinnedIds.length; i++) {
            const rawId = String(pinnedIds[i])
            const k = normKey(rawId)
            if (!k || byKey[k]) continue
            const cat = findCatalogApp(rawId)
            const name = cat ? cat.name : (rawId.split(".").pop().replace(/^\w/, c => c.toUpperCase()))
            const execCmd = cat ? cat.exec : (k === "org.kde.dolphin" ? "dolphin" : (k === "btop" ? "kitty -e btop" : rawId))
            const iconPath = resolveIcon(cat ? cat.icon : "", rawId)
            const entry = {
                key: k,
                appId: rawId,
                name: name,
                exec: execCmd,
                iconPath: iconPath,
                glyph: cat ? (cat.glyph || fallbackGlyph(rawId)) : fallbackGlyph(rawId),
                pinned: true,
                running: false,
                active: false,
                windowCount: 0,
                toplevels: [],
                activeTitle: ""
            }
            byKey[k] = entry
            ordered.push(entry)
        }

        if (liveTls && liveTls.length > 0) {
            for (let i = 0; i < liveTls.length; i++) {
                const tl = liveTls[i]
                if (!tl) continue
                const rawAppId = tl.appId || ""
                if (!rawAppId) continue
                const k = normKey(rawAppId)
                let entry = byKey[k]
                if (!entry) {
                    if (!Store.dockShowRunning) continue
                    const cat = findCatalogApp(rawAppId)
                    const pretty = cat
                        ? cat.name
                        : rawAppId.split(".").pop().replace(/[-_]/g, " ").replace(/\b\w/g, c => c.toUpperCase())
                    entry = {
                        key: k,
                        appId: rawAppId,
                        name: pretty,
                        exec: cat ? cat.exec : rawAppId,
                        iconPath: resolveIcon(cat ? cat.icon : "", rawAppId),
                        glyph: cat ? (cat.glyph || fallbackGlyph(rawAppId)) : fallbackGlyph(rawAppId),
                        pinned: false,
                        running: true,
                        active: false,
                        windowCount: 0,
                        toplevels: [],
                        activeTitle: ""
                    }
                    byKey[k] = entry
                    ordered.push(entry)
                }
                entry.running = true
                entry.windowCount += 1
                entry.toplevels.push(tl)
                if (tl.activated) {
                    entry.active = true
                    entry.activeTitle = tl.title || ""
                } else if (!entry.activeTitle && tl.title) {
                    entry.activeTitle = tl.title
                }
            }
        }
        return ordered
    }

    function activateOrLaunch(app, forceNew) {
        if (!app) return
        closeContextMenu()
        if (!forceNew && app.toplevels && app.toplevels.length > 0) {
            const tls = app.toplevels
            if (tls.length === 1) {
                tls[0].activate()
            } else {
                let curIdx = -1
                for (let i = 0; i < tls.length; i++) {
                    if (tls[i].activated) {
                        curIdx = i
                        break
                    }
                }
                const nextTl = tls[(curIdx + 1) % tls.length]
                nextTl.activate()
            }
        } else {
            Store.recordAppLaunch(app.appId)
            Store.runCmd(app.exec)
        }
    }

    // =================================================================
    // INLINE COMPONENTS (Direct children of PanelWindow)
    // =================================================================

    // 2. REUSABLE UTILITY ICON BUTTON
    component DockUtilBtn: Item {
        id: ubtn
        property string iconText: ""
        property string tipText: ""
        property bool activeState: false
        property color accentColor: Colors.primary
        signal triggered(var mouse)

        readonly property int tileSz: Math.max(30, Math.round(dockWin.iconBase * 0.86))
        implicitWidth: tileSz
        implicitHeight: tileSz

        Rectangle {
            anchors.centerIn: parent
            width: ubtn.tileSz
            height: ubtn.tileSz
            radius: dockWin.isCyber ? 8 : Math.round(ubtn.tileSz * 0.34)
            color: ubtn.activeState
                ? ubtn.accentColor
                : (uHover.containsMouse ? Colors.alpha(ubtn.accentColor, 0.22) : Colors.glassHighlight)
            border.width: ubtn.activeState || uHover.containsMouse ? 1 : (dockWin.isCyber ? 1 : 0)
            border.color: ubtn.activeState || uHover.containsMouse ? ubtn.accentColor : Colors.glassBorderSubtle
            scale: uHover.pressed ? 0.90 : (uHover.containsMouse ? 1.08 : 1.0)

            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutQuint } }
            Behavior on color { ColorAnimation { duration: 150 } }

            Text {
                anchors.centerIn: parent
                text: ubtn.iconText
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: Math.max(13, Math.round(ubtn.tileSz * 0.44))
                color: ubtn.activeState ? Colors.m3onPrimary : (uHover.containsMouse ? ubtn.accentColor : Colors.m3onSurface)
            }
        }

        MouseArea {
            id: uHover
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onEntered: {
                dockWin.dockHovered = true
                dockWin.touchHover()
                dockWin.stripHovered = true
                dockWin.hoveredLabel = ubtn.tipText
                dockWin.hoveredSublabel = ""
                const pt = ubtn.mapToItem(dockWin.contentItem, ubtn.width / 2, ubtn.height / 2)
                dockWin.hoveredCenterAxis = dockWin.isVertical ? pt.y : pt.x
            }
            onExited: {
                if (dockWin.hoveredLabel === ubtn.tipText) {
                    dockWin.hoveredLabel = ""
                }
            }
            onClicked: mouse => ubtn.triggered(mouse)
        }
    }

    // 3. RUNNING INDICATOR (PILL, DOT, BAR, GLOW, RING)
    component RunningIndicator: Item {
        id: rInd
        property bool running: false
        property bool active: false
        property int winCount: 0

        visible: running && dockWin.indStyle !== "glow" && dockWin.indStyle !== "ring"
        width: dockWin.isVertical ? 5 : (dockWin.indStyle === "dot" ? (winCount > 1 ? 14 : 6) : (active ? 20 : 10))
        height: dockWin.isVertical ? (dockWin.indStyle === "dot" ? (winCount > 1 ? 14 : 6) : (active ? 20 : 10)) : 4

        Rectangle {
            visible: dockWin.indStyle === "pill" || dockWin.indStyle === "bar"
            anchors.centerIn: parent
            width: dockWin.isVertical ? (dockWin.indStyle === "bar" ? 3 : 4) : (rInd.active ? (dockWin.indStyle === "bar" ? 22 : 18) : 8)
            height: dockWin.isVertical ? (rInd.active ? (dockWin.indStyle === "bar" ? 22 : 18) : 8) : (dockWin.indStyle === "bar" ? 3 : 4)
            radius: dockWin.indStyle === "bar" ? 1.5 : 2
            color: rInd.active ? Colors.primary : Colors.alpha(Colors.m3onSurface, 0.55)

            Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
            Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
            Behavior on color { ColorAnimation { duration: 160 } }
        }

        GridLayout {
            visible: dockWin.indStyle === "dot"
            anchors.centerIn: parent
            flow: dockWin.isVertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
            rows: dockWin.isVertical ? -1 : 1
            columns: dockWin.isVertical ? 1 : -1
            rowSpacing: 3
            columnSpacing: 3

            Repeater {
                model: Math.min(3, Math.max(1, rInd.winCount))
                delegate: Rectangle {
                    width: rInd.active ? 5 : 4
                    height: rInd.active ? 5 : 4
                    radius: 2.5
                    color: rInd.active ? Colors.primary : Colors.alpha(Colors.m3onSurface, 0.65)
                }
            }
        }
    }

    // 4. APP STRIP WITH GAUSSIAN CONTINUOUS WAVE MAGNIFICATION
    component AppStrip: Item {
        id: appStripRoot
        implicitWidth: appsGrid.implicitWidth
        implicitHeight: appsGrid.implicitHeight

        GridLayout {
            id: appsGrid
            anchors.centerIn: parent
            flow: dockWin.isVertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
            rows: dockWin.isVertical ? -1 : 1
            columns: dockWin.isVertical ? 1 : -1
            rowSpacing: dockWin.iconGap
            columnSpacing: dockWin.iconGap

            Repeater {
                model: dockWin.dockApps
                delegate: Item {
                    id: appSlot
                    required property var modelData
                    required property int index

                    readonly property real slotCenterAxis: dockWin.isVertical ? (y + height / 2) : (x + width / 2)
                    readonly property real waveDist: dockWin.stripHovered && dockWin.hoverAxisPos >= 0
                        ? Math.abs(slotCenterAxis - dockWin.hoverAxisPos) / Math.max(24, dockWin.iconBase + dockWin.iconGap)
                        : 99
                    readonly property real magFactor: (Store.dockMagnify && dockWin.stripHovered && waveDist < 2.6)
                        ? (1.0 + (dockWin.peakScale - 1.0) * Math.exp(-waveDist * waveDist * 1.15))
                        : 1.0

                    property real animScale: magFactor
                    Behavior on animScale { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }

                    property real clickBounce: 0
                    SequentialAnimation {
                        id: launchBounceAnim
                        NumberAnimation { target: appSlot; property: "clickBounce"; to: -12; duration: 130; easing.type: Easing.OutQuad }
                        NumberAnimation { target: appSlot; property: "clickBounce"; to: 0; duration: 240; easing.type: Easing.OutBounce }
                    }

                    readonly property int effMain: Math.round(dockWin.iconBase * (dockWin.isMacos ? (1.0 + (animScale - 1.0) * 0.72) : (1.0 + (animScale - 1.0) * 0.35)))
                    Layout.preferredWidth: dockWin.isVertical ? dockWin.iconBase : effMain
                    Layout.preferredHeight: dockWin.isVertical ? effMain : dockWin.iconBase
                    Layout.alignment: Qt.AlignCenter

                    readonly property real liftPx: (animScale - 1.0) * dockWin.iconBase * (dockWin.isMacos ? 0.58 : 0.34)

                    Item {
                        id: visualTile
                        anchors.centerIn: parent
                        width: dockWin.iconBase
                        height: dockWin.iconBase
                        scale: appSlot.animScale

                        transform: Translate {
                            x: dockWin.isLeft ? appSlot.liftPx : (dockWin.isRight ? -appSlot.liftPx : 0)
                            y: dockWin.isBottom ? -appSlot.liftPx + appSlot.clickBounce : appSlot.clickBounce
                        }

                        Rectangle {
                            visible: modelData.running && dockWin.indStyle === "glow"
                            anchors.centerIn: parent
                            width: parent.width + 10
                            height: parent.height + 10
                            radius: (width) / 2
                            color: Colors.alpha(Colors.primary, modelData.active ? 0.35 : 0.16)
                        }

                        Rectangle {
                            visible: modelData.running && dockWin.indStyle === "ring"
                            anchors.centerIn: parent
                            width: parent.width + 4
                            height: parent.height + 4
                            radius: (width) / 2
                            color: "transparent"
                            border.width: modelData.active ? 2 : 1
                            border.color: modelData.active ? Colors.primary : Colors.alpha(Colors.primary, 0.45)
                        }

                        Item {
                            anchors.centerIn: parent
                            width: Math.round(dockWin.iconBase * 0.82)
                            height: Math.round(dockWin.iconBase * 0.82)

                            Image {
                                visible: modelData.iconPath && modelData.iconPath.length > 0
                                anchors.fill: parent
                                source: modelData.iconPath ? (modelData.iconPath.startsWith("/") ? ("file://" + modelData.iconPath) : modelData.iconPath) : ""
                                fillMode: Image.PreserveAspectFit
                                smooth: true
                                mipmap: true
                            }

                            Rectangle {
                                visible: !modelData.iconPath || modelData.iconPath.length === 0
                                anchors.fill: parent
                                radius: 10
                                color: modelData.active ? Colors.primary : Colors.glassHighlight
                                border.width: 1
                                border.color: Colors.glassBorderSubtle
                            Text {
                                anchors.centerIn: parent
                                text: modelData.glyph || "󰣆"
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: Math.round(parent.height * 0.52)
                                color: modelData.active ? Colors.m3onPrimary : Colors.m3onSurface
                            }
                        }
                    }

                        RunningIndicator {
                            running: modelData.running
                            active: modelData.active
                            winCount: modelData.windowCount
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: dockWin.isBottom ? parent.bottom : undefined
                            anchors.bottomMargin: dockWin.isBottom ? 1 : 0
                            anchors.top: !dockWin.isBottom && !dockWin.isVertical ? parent.top : undefined
                            anchors.left: dockWin.isLeft ? parent.left : undefined
                            anchors.right: dockWin.isRight ? parent.right : undefined
                        }

                        Rectangle {
                            visible: modelData.windowCount > 1
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: -2
                            anchors.rightMargin: -2
                            width: 15
                            height: 15
                            radius: 7.5
                            color: Colors.primary
                            border.width: 1
                            border.color: Colors.surfaceContainerLowest
                            Text {
                                anchors.centerIn: parent
                                text: String(modelData.windowCount)
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 8
                                font.bold: true
                                color: Colors.m3onPrimary
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

                        function updateWave(mx, my) {
                            dockWin.dockHovered = true
                            dockWin.touchHover()
                            dockWin.stripHovered = true
                            dockWin.hoveredAppIdx = index
                            dockWin.hoveredLabel = modelData.name
                            dockWin.hoveredSublabel = modelData.activeTitle || (modelData.running ? "Đang chạy" : "")
                            const pt = appSlot.mapToItem(appsGrid, mx, my)
                            dockWin.hoverAxisPos = dockWin.isVertical ? pt.y : pt.x
                            const globalPt = appSlot.mapToItem(dockWin.contentItem, appSlot.width / 2, appSlot.height / 2)
                            dockWin.hoveredCenterAxis = dockWin.isVertical ? globalPt.y : globalPt.x
                        }

                        onEntered: updateWave(width / 2, height / 2)
                        onPositionChanged: m => updateWave(m.x, m.y)
                        onExited: {
                            if (dockWin.hoveredAppIdx === index) {
                                dockWin.hoveredAppIdx = -1
                            }
                        }
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) {
                                const pt = appSlot.mapToItem(dockWin.contentItem, appSlot.width / 2, appSlot.height / 2)
                                dockWin.openContextMenu(modelData, dockWin.isVertical ? pt.y : pt.x)
                            } else if (mouse.button === Qt.MiddleButton) {
                                launchBounceAnim.restart()
                                dockWin.activateOrLaunch(modelData, true)
                            } else {
                                if (!modelData.running) launchBounceAnim.restart()
                                dockWin.activateOrLaunch(modelData, false)
                            }
                        }
                    }
                }
            }
        }
    }

    // =================================================================
    // VISUAL LAYOUT ITEMS
    // =================================================================

    // Edge sensor for revealing autohidden dock
    Item {
        id: edgeSensor
        anchors.bottom: dockWin.isBottom || dockWin.isVertical ? parent.bottom : undefined
        anchors.top: dockWin.isVertical ? parent.top : undefined
        anchors.left: dockWin.isBottom || dockWin.isLeft ? parent.left : undefined
        anchors.right: dockWin.isBottom || dockWin.isRight ? parent.right : undefined
        height: dockWin.isVertical ? parent.height : 6
        width: dockWin.isVertical ? 6 : parent.width
        z: 1

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onEntered: {
                dockWin.edgeHovered = true
                dockWin.touchHover()
            }
            onExited: {
                dockWin.edgeHovered = false
                dockWin.scheduleHideGrace()
            }
        }
    }

    // Tooltip Pill
    Rectangle {
        id: tooltipPill
        visible: Store.dockShowLabels && dockWin.stripHovered && dockWin.hoveredLabel.length > 0 && !dockWin.ctxOpen && dockWin.revealAnim > 0.7
        z: 40
        radius: dockWin.isCyber ? 6 : 12
        color: Colors.alpha(Colors.surfaceContainerLowest, 0.94)
        border.width: 1
        border.color: dockWin.isCyber ? Colors.primary : Colors.glassBorder
        width: Math.min(260, tipCol.implicitWidth + 22)
        height: tipCol.implicitHeight + 12

        x: {
            if (dockWin.isBottom) {
                const raw = dockWin.hoveredCenterAxis - width / 2
                return Math.max(12, Math.min(dockWin.width - width - 12, raw))
            }
            if (dockWin.isLeft) {
                return Math.round(dockWin.edgeMargin + dockWin.barThickness + (dockWin.iconBase * (dockWin.peakScale - 1)) + 16)
            }
            return Math.round(dockWin.width - dockWin.edgeMargin - dockWin.barThickness - (dockWin.iconBase * (dockWin.peakScale - 1)) - width - 16)
        }
        y: {
            if (dockWin.isBottom) {
                const liftExtra = Math.round(dockWin.iconBase * (dockWin.peakScale - 1) * 0.75)
                return Math.max(6, Math.round(dockWin.height - dockWin.edgeMargin - dockWin.barThickness - liftExtra - height - 16))
            }
            const raw = dockWin.hoveredCenterAxis - height / 2
            return Math.max(12, Math.min(dockWin.height - height - 12, raw))
        }

        opacity: visible ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 120 } }
        Behavior on x { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

        Column {
            id: tipCol
            anchors.centerIn: parent
            spacing: 1
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: dockWin.hoveredLabel
                font.family: dockWin.isCyber ? "JetBrainsMono Nerd Font" : "Inter"
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: Colors.m3onSurface
                elide: Text.ElideRight
                width: Math.min(implicitWidth, 232)
                horizontalAlignment: Text.AlignHCenter
            }
            Text {
                visible: dockWin.hoveredSublabel.length > 0
                anchors.horizontalCenter: parent.horizontalCenter
                text: dockWin.hoveredSublabel
                font.family: "JetBrainsMono Nerd Font"
                font.pixelSize: 9
                color: Colors.primary
                elide: Text.ElideRight
                width: Math.min(implicitWidth, 232)
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }

    // Context Menu Mask Item
    Item {
        id: ctxMenuMaskItem
        z: 50
        width: dockWin.ctxOpen ? (ctxCol.implicitWidth + 24) : 0
        height: dockWin.ctxOpen ? (ctxCol.implicitHeight + 18) : 0
        x: {
            if (!dockWin.ctxOpen) return 0
            if (dockWin.isBottom) {
                const raw = dockWin.ctxAnchorAxis - width / 2
                return Math.max(12, Math.min(dockWin.width - width - 12, raw))
            }
            if (dockWin.isLeft) return Math.round(dockWin.edgeMargin + dockWin.barThickness + 14)
            return Math.round(dockWin.width - dockWin.edgeMargin - dockWin.barThickness - width - 14)
        }
        y: {
            if (!dockWin.ctxOpen) return 0
            if (dockWin.isBottom) {
                return Math.max(6, Math.round(dockWin.height - dockWin.edgeMargin - dockWin.barThickness - height - 14))
            }
            const raw = dockWin.ctxAnchorAxis - height / 2
            return Math.max(12, Math.min(dockWin.height - height - 12, raw))
        }

        Rectangle {
            anchors.fill: parent
            visible: dockWin.ctxOpen
            radius: dockWin.isCyber ? 10 : 18
            color: Colors.alpha(Colors.surfaceContainerLowest, 0.94)
            border.width: 1
            border.color: Colors.glassBorder

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onEntered: { dockWin.menuHovered = true; dockWin.touchHover() }
                onExited: { dockWin.menuHovered = false; dockWin.scheduleHideGrace() }
            }

            ColumnLayout {
                id: ctxCol
                anchors.fill: parent
                anchors.margins: 10
                spacing: 4

                Text {
                    text: dockWin.ctxApp ? dockWin.ctxApp.name : ""
                    font.family: "Inter"
                    font.pixelSize: 11
                    font.bold: true
                    color: Colors.m3onSurface
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Colors.glassBorderSubtle }

                // Action: Pin / Unpin
                Rectangle {
                    Layout.fillWidth: true; height: 28; radius: 10
                    color: actPinHover.containsMouse ? Colors.alpha(Colors.primary, 0.22) : "transparent"
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 8
                        Text { text: dockWin.ctxApp && dockWin.ctxApp.pinned ? "󰤱" : "󰤰"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; color: Colors.primary }
                        Text {
                            text: dockWin.ctxApp && dockWin.ctxApp.pinned ? "Bỏ ghim khỏi Dock" : "Ghim vào Dock"
                            font.family: "Inter"; font.pixelSize: 11; color: Colors.m3onSurface; Layout.fillWidth: true
                        }
                    }
                    MouseArea {
                        id: actPinHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (dockWin.ctxApp) {
                                const id = dockWin.ctxApp.appId
                                dockWin.closeContextMenu()
                                Store.togglePinDockApp(id)
                            }
                        }
                    }
                }

                // Action: Close Window
                Rectangle {
                    visible: dockWin.ctxApp !== null && dockWin.ctxApp.running
                    Layout.fillWidth: true; height: 28; radius: 10
                    color: actCloseHover.containsMouse ? Colors.alpha(Colors.error, 0.24) : "transparent"
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 8
                        Text { text: "󰅖"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; color: Colors.error }
                        Text {
                            text: dockWin.ctxApp && dockWin.ctxApp.windowCount > 1
                                ? `Đóng cửa sổ (${dockWin.ctxApp.windowCount})`
                                : "Đóng cửa sổ"
                            font.family: "Inter"; font.pixelSize: 11; color: Colors.error; Layout.fillWidth: true
                        }
                    }
                    MouseArea {
                        id: actCloseHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (dockWin.ctxApp && dockWin.ctxApp.toplevels && dockWin.ctxApp.toplevels.length > 0) {
                                const tl = dockWin.ctxApp.toplevels[0]
                                dockWin.closeContextMenu()
                                tl.close()
                            }
                        }
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Colors.glassBorderSubtle }

                // Action: Open Dock Studio
                Rectangle {
                    Layout.fillWidth: true; height: 28; radius: 10
                    color: actStudioHover.containsMouse ? Colors.alpha(Colors.primary, 0.22) : "transparent"
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 8
                        Text { text: "󱂬"; font.family: "JetBrainsMono Nerd Font"; font.pixelSize: 12; color: Colors.primary }
                        Text { text: "Cấu hình Dock Studio"; font.family: "Inter"; font.pixelSize: 11; color: Colors.m3onSurface; Layout.fillWidth: true }
                    }
                    MouseArea {
                        id: actStudioHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            dockWin.closeContextMenu()
                            Store.toggleDockStudio()
                        }
                    }
                }
            }
        }
    }

    // Main interactive dock container
    Item {
        id: dockInteractiveBounds
        z: 10

        readonly property real slideDist: dockWin.barThickness + dockWin.edgeMargin + 40
        opacity: Math.max(0.0, Math.min(1.0, dockWin.revealAnim * 1.15))

        transform: Translate {
            x: dockWin.isLeft
                ? -(1.0 - dockWin.revealAnim) * dockInteractiveBounds.slideDist
                : (dockWin.isRight ? (1.0 - dockWin.revealAnim) * dockInteractiveBounds.slideDist : 0)
            y: dockWin.isBottom ? (1.0 - dockWin.revealAnim) * dockInteractiveBounds.slideDist : 0
        }

        width: {
            if (dockWin.isBottom) {
                return dockWin.isTaskbar ? parent.width : Math.min(parent.width - 24, dockInnerContainer.implicitWidth)
            }
            return dockWin.isTaskbar ? dockWin.barThickness : dockInnerContainer.implicitWidth
        }
        height: {
            if (dockWin.isVertical) {
                return dockWin.isTaskbar ? parent.height : Math.min(parent.height - 24, dockInnerContainer.implicitHeight)
            }
            return dockWin.isTaskbar ? dockWin.barThickness : dockInnerContainer.implicitHeight
        }

        anchors.horizontalCenter: dockWin.isBottom ? parent.horizontalCenter : undefined
        anchors.verticalCenter: dockWin.isVertical ? parent.verticalCenter : undefined
        anchors.bottom: dockWin.isBottom ? parent.bottom : undefined
        anchors.bottomMargin: dockWin.isBottom ? dockWin.edgeMargin : 0
        anchors.left: dockWin.isLeft ? parent.left : undefined
        anchors.leftMargin: dockWin.isLeft ? dockWin.edgeMargin : 0
        anchors.right: dockWin.isRight ? parent.right : undefined
        anchors.rightMargin: dockWin.isRight ? dockWin.edgeMargin : 0

        Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }
        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutQuint } }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.RightButton
            onEntered: {
                dockWin.dockHovered = true
                dockWin.touchHover()
            }
            onExited: {
                dockWin.dockHovered = false
                dockWin.stripHovered = false
                dockWin.hoveredAppIdx = -1
                dockWin.hoveredLabel = ""
                dockWin.scheduleHideGrace()
            }
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    Store.toggleDockStudio()
                }
            }
        }

        // Inner Container holding specific preset styles
        Item {
            id: dockInnerContainer
            anchors.fill: dockWin.isTaskbar ? parent : undefined
            anchors.centerIn: dockWin.isTaskbar ? undefined : parent
            implicitWidth: dockWin.isIsland
                ? islandsLayout.implicitWidth
                : (dockWin.isTaskbar ? dockWin.barThickness : unifiedCapsule.implicitWidth)
            implicitHeight: dockWin.isIsland
                ? islandsLayout.implicitHeight
                : (dockWin.isTaskbar ? dockWin.barThickness : unifiedCapsule.implicitHeight)

            // 1. DYNAMIC ISLANDS (3 SPLIT FLOATING CAPSULES)
            GridLayout {
                id: islandsLayout
                visible: dockWin.isIsland
                anchors.centerIn: parent
                flow: dockWin.isVertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                rows: dockWin.isVertical ? -1 : 1
                columns: dockWin.isVertical ? 1 : -1
                rowSpacing: 10
                columnSpacing: 10

                // Pod 1: DeepSeek Mascot + Launcher Trigger
                Rectangle {
                    implicitWidth: dockWin.isVertical ? dockWin.barThickness : (pod1Row.implicitWidth + 16)
                    implicitHeight: dockWin.isVertical ? (pod1Row.implicitHeight + 16) : dockWin.barThickness
                    radius: dockWin.cornerRadius
                    color: dockWin.shellBg
                    border.width: 1
                    border.color: dockWin.shellBorder

                    GridLayout {
                        id: pod1Row
                        anchors.centerIn: parent
                        flow: dockWin.isVertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                        rows: dockWin.isVertical ? -1 : 1
                        columns: dockWin.isVertical ? 1 : -1
                        rowSpacing: 6
                        columnSpacing: 6

                        MascotPod {
                            visible: Store.dockShowMascot
                        }

                        DockUtilBtn {
                            iconText: "◆"
                            tipText: "App Launcher (Super+Space)"
                            activeState: Store.launcherOpen
                            onTriggered: Store.toggleLauncher()
                        }
                    }
                }

                // Pod 2: Core Apps Strip
                Rectangle {
                    implicitWidth: dockWin.isVertical ? dockWin.barThickness : (islandAppStrip.implicitWidth + dockWin.padMain * 2 + 10)
                    implicitHeight: dockWin.isVertical ? (islandAppStrip.implicitHeight + dockWin.padMain * 2 + 10) : dockWin.barThickness
                    radius: dockWin.cornerRadius
                    color: dockWin.shellBg
                    border.width: 1
                    border.color: dockWin.shellBorder

                    AppStrip {
                        id: islandAppStrip
                        anchors.centerIn: parent
                    }
                }

                // Pod 3: Media & Quick Tools
                Rectangle {
                    visible: Store.dockShowUtils || dockWin.isMediaPlaying
                    implicitWidth: dockWin.isVertical ? dockWin.barThickness : (pod3Row.implicitWidth + 16)
                    implicitHeight: dockWin.isVertical ? (pod3Row.implicitHeight + 16) : dockWin.barThickness
                    radius: dockWin.cornerRadius
                    color: dockWin.shellBg
                    border.width: 1
                    border.color: dockWin.shellBorder

                    GridLayout {
                        id: pod3Row
                        anchors.centerIn: parent
                        flow: dockWin.isVertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                        rows: dockWin.isVertical ? -1 : 1
                        columns: dockWin.isVertical ? 1 : -1
                        rowSpacing: 6
                        columnSpacing: 6

                        DockUtilBtn {
                            visible: dockWin.activePlayer !== null
                            iconText: dockWin.isMediaPlaying ? "󰏤" : "󰐊"
                            tipText: dockWin.activePlayer?.trackTitle || "Media Play/Pause"
                            activeState: dockWin.isMediaPlaying
                            accentColor: Colors.tertiary
                            onTriggered: dockWin.activePlayer?.togglePlaying()
                        }

                        DockUtilBtn {
                            visible: Store.dockShowUtils
                            iconText: "󰸉"
                            tipText: "Wallpaper Picker (Super+B)"
                            activeState: Store.wallpaperOpen
                            onTriggered: Store.toggleWallpaper()
                        }

                        DockUtilBtn {
                            visible: Store.dockShowUtils
                            iconText: "󱂬"
                            tipText: "Dock Studio (Super+Shift+B)"
                            activeState: Store.dockStudioOpen
                            accentColor: Colors.tertiary
                            onTriggered: mouse => {
                                if (mouse.button === Qt.RightButton) Store.cycleDockStyle()
                                else Store.toggleDockStudio()
                            }
                        }
                    }
                }
            }

            // 2. FULL-WIDTH MODERN GLASS TASKBAR
            Rectangle {
                id: taskbarShell
                visible: dockWin.isTaskbar
                anchors.fill: parent
                radius: 0
                color: dockWin.shellBg

                Rectangle {
                    anchors.top: dockWin.isBottom ? parent.top : (dockWin.isVertical ? parent.top : undefined)
                    anchors.bottom: dockWin.isVertical ? parent.bottom : undefined
                    anchors.left: dockWin.isBottom ? parent.left : (dockWin.isRight ? parent.left : undefined)
                    anchors.right: dockWin.isBottom ? parent.right : (dockWin.isLeft ? parent.right : undefined)
                    height: dockWin.isBottom ? 1 : parent.height
                    width: dockWin.isVertical ? 1 : parent.width
                    color: Colors.glassBorder
                }

                // Left: DeepSeek Mascot + Start
                RowLayout {
                    anchors.left: parent.left
                    anchors.leftMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    MascotPod {
                        visible: Store.dockShowMascot
                    }

                    DockUtilBtn {
                        iconText: "◆"
                        tipText: "Start / Spotlight"
                        activeState: Store.launcherOpen
                        onTriggered: Store.toggleLauncher()
                    }
                }

                // Center: App Strip
                AppStrip {
                    anchors.centerIn: parent
                }

                // Right: Utils & Clock
                RowLayout {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8

                    DockUtilBtn {
                        visible: Store.dockShowUtils
                        iconText: "󰸉"
                        tipText: "Wallpaper Picker"
                        activeState: Store.wallpaperOpen
                        onTriggered: Store.toggleWallpaper()
                    }

                    DockUtilBtn {
                        visible: Store.dockShowUtils
                        iconText: "󱂬"
                        tipText: "Dock Studio"
                        activeState: Store.dockStudioOpen
                        onTriggered: Store.toggleDockStudio()
                    }

                    Rectangle {
                        width: tbClock.implicitWidth + 18
                        height: 28
                        radius: 14
                        color: Colors.glassHighlight
                        Text {
                            id: tbClock
                            anchors.centerIn: parent
                            text: dockWin.dockClock
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 11
                            font.bold: true
                            color: Colors.m3onSurface
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Store.toggleDeck()
                        }
                    }
                }
            }

            // 3. UNIFIED FLOATING CAPSULE (PRISM, MACOS, CYBER, MINIMAL, AURA, ARCHBAR)
            Rectangle {
                id: unifiedCapsule
                visible: !dockWin.isIsland && !dockWin.isTaskbar
                anchors.centerIn: parent
                implicitWidth: dockWin.isVertical
                    ? dockWin.barThickness
                    : (unifiedFlow.implicitWidth + dockWin.padMain * 2 + (dockWin.isMinimal ? 6 : 14))
                implicitHeight: dockWin.isVertical
                    ? (unifiedFlow.implicitHeight + dockWin.padMain * 2 + (dockWin.isMinimal ? 6 : 14))
                    : dockWin.barThickness
                radius: dockWin.cornerRadius
                color: dockWin.shellBg
                border.width: dockWin.isCyber ? 1.5 : 1
                border.color: dockWin.shellBorder

                Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
                Behavior on color { ColorAnimation { duration: 180 } }
                Behavior on border.color { ColorAnimation { duration: 180 } }

                // PRISM: Top Iridescent Specular Shimmer Line
                Rectangle {
                    visible: dockWin.isPrism && !dockWin.isVertical
                    anchors.top: parent.top
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(30, parent.width - dockWin.cornerRadius * 1.8)
                    height: 1.5
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.25; color: Colors.alpha(Colors.primary, 0.75) }
                        GradientStop { position: 0.75; color: Colors.alpha(Colors.tertiary, 0.75) }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                // MACOS LIQUID GLASS: Soft Inner Glass Bevel Reflection
                Rectangle {
                    visible: dockWin.isMacos
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: Math.max(0, parent.radius - 1)
                    color: "transparent"
                    border.width: 1
                    border.color: Colors.alpha(Colors.m3onSurface, 0.14)
                }

                // CYBER NEON HUD: Glowing Laser Edge
                Rectangle {
                    visible: dockWin.isCyber
                    anchors.bottom: dockWin.isBottom ? parent.bottom : undefined
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    height: 2
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Colors.primary }
                        GradientStop { position: 0.5; color: Colors.tertiary }
                        GradientStop { position: 1.0; color: Colors.primary }
                    }
                }

                // Capsule Content Layout
                GridLayout {
                    id: unifiedFlow
                    anchors.centerIn: parent
                    flow: dockWin.isVertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                    rows: dockWin.isVertical ? -1 : 1
                    columns: dockWin.isVertical ? 1 : -1
                    rowSpacing: dockWin.isMinimal ? 6 : 9
                    columnSpacing: dockWin.isMinimal ? 6 : 9

                    // DeepSeek Mascot (Dancing Chibi)
                    MascotPod {
                        visible: Store.dockShowMascot && !dockWin.isMinimal
                    }

                    // Launcher Button
                    DockUtilBtn {
                        visible: Store.dockShowUtils && !dockWin.isMinimal && !dockWin.isArchbar
                        iconText: "◆"
                        tipText: "App Launcher (Super+Space)"
                        activeState: Store.launcherOpen
                        onTriggered: Store.toggleLauncher()
                    }

                    // Subtle Divider
                    Rectangle {
                        visible: (Store.dockShowMascot || Store.dockShowUtils) && !dockWin.isMinimal
                        Layout.alignment: Qt.AlignCenter
                        width: dockWin.isVertical ? Math.round(dockWin.iconBase * 0.55) : 1
                        height: dockWin.isVertical ? 1 : Math.round(dockWin.iconBase * 0.55)
                        color: dockWin.isCyber ? Colors.alpha(Colors.primary, 0.40) : Colors.glassBorderSubtle
                    }

                    // Core Pinned & Running Apps Strip
                    AppStrip {}

                    // Trailing Divider
                    Rectangle {
                        visible: Store.dockShowUtils && !dockWin.isMinimal
                        Layout.alignment: Qt.AlignCenter
                        width: dockWin.isVertical ? Math.round(dockWin.iconBase * 0.55) : 1
                        height: dockWin.isVertical ? 1 : Math.round(dockWin.iconBase * 0.55)
                        color: dockWin.isCyber ? Colors.alpha(Colors.primary, 0.40) : Colors.glassBorderSubtle
                    }

                    // Quick Utilities
                    DockUtilBtn {
                        visible: Store.dockShowUtils && !dockWin.isMinimal
                        iconText: "󰸉"
                        tipText: "Wallpaper Picker (Super+B)"
                        activeState: Store.wallpaperOpen
                        onTriggered: Store.toggleWallpaper()
                    }

                    DockUtilBtn {
                        visible: Store.dockShowUtils && !dockWin.isMinimal
                        iconText: "󱂬"
                        tipText: "Dock Studio (Super+Shift+B)"
                        activeState: Store.dockStudioOpen
                        accentColor: Colors.tertiary
                        onTriggered: mouse => {
                            if (mouse.button === Qt.RightButton) Store.cycleDockStyle()
                            else Store.toggleDockStudio()
                        }
                    }
                }
            }
        }
    }
}

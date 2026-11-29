import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris
import Quickshell.Widgets
import "components"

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

    // Proportions & Geometry
    readonly property int iconBase: Math.max(32, Math.min(60, Store.dockIconSize))
    readonly property real peakScale: Store.dockMagnify ? Math.max(1.0, Math.min(1.68, Store.dockMagScale / 100.0)) : 1.0
    readonly property int padMain: isMinimal ? 6 : (isTaskbar ? 8 : (isAura ? 12 : (isMacos ? 10 : 9)))
    readonly property int iconGap: isMinimal ? 5 : (isAura ? 9 : (isMacos ? 8 : 7))
    readonly property int crownSize: Math.max(38, Math.round(iconBase * 1.04))
    readonly property int barThickness: Math.round(Math.max(iconBase, crownSize) + padMain * 2 + (isCyber ? 6 : 2))
    readonly property int edgeMargin: isTaskbar ? 0 : Math.max(0, Store.dockMargin)
    readonly property int cornerRadius: isTaskbar ? 0 : (isAura ? Math.round(barThickness / 2) : (isCyber ? Math.min(10, Store.dockRadius) : Math.max(0, Store.dockRadius)))
    readonly property real bgAlpha: Math.max(0.28, Math.min(0.98, Store.dockOpacity / 100.0))

    // Smoked Obsidian Couture Surface Tokens
    readonly property color obsidianTop: Colors.isLight
        ? Colors.alpha("#fafbfe", bgAlpha)
        : Colors.alpha(Colors.mix("#181C26", Colors.surfaceContainer, 0.45), Math.min(0.98, bgAlpha + 0.08))
    readonly property color obsidianBot: Colors.isLight
        ? Colors.alpha("#eceff7", bgAlpha)
        : Colors.alpha(Colors.mix("#090B10", Colors.surfaceContainerLowest, 0.55), Math.min(0.98, bgAlpha + 0.14))
    readonly property color shellBorder: isCyber
        ? Colors.alpha(Colors.primary, 0.78)
        : (isAura
            ? Colors.alpha(Colors.primary, 0.52)
            : (isMacos
                ? Colors.alpha(Colors.m3onSurface, 0.24)
                : (isMinimal ? Colors.glassBorderSubtle : Colors.glassBorder)))
    readonly property color goldRim: Qt.rgba(1.0, 0.84, 0.28, 0.85)
    readonly property color goldRimSoft: Qt.rgba(0.96, 0.78, 0.22, 0.48)
    readonly property color goldGlow: Qt.rgba(1.0, 0.82, 0.20, 0.20)

    readonly property int windowExtent: Math.round(iconBase * Math.max(1.40, peakScale) + edgeMargin + 170)

    anchors {
        bottom: isBottom || isVertical
        top: isVertical
        left: isBottom || isLeft
        right: isBottom || isRight
    }

    implicitHeight: isVertical ? 0 : windowExtent
    implicitWidth: isVertical ? windowExtent : 0
    color: "transparent"
    visible: Store.dockEnabled && !Store.dockScreenshotHidden

    WlrLayershell.namespace: "vela-dock"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    exclusionMode: (visMode === "always" && !hasFullscreen) ? ExclusionMode.Normal : ExclusionMode.Ignore
    exclusiveZone: (visMode === "always" && !hasFullscreen) ? Math.round(barThickness + edgeMargin) : 0

    mask: Region {
        item: dockWin.isRevealed ? dockInteractiveBounds : edgeSensor
        Region { item: edgeSensor }
        Region { item: ctxMenuMaskItem }
    }

    // Reveal & Pointer State
    property bool edgeHovered: false
    property bool dockHovered: false
    property bool menuHovered: false
    property bool revealSticky: false

    readonly property bool hasFullscreen: Hyprland.focusedWorkspace?.hasFullscreen ?? false
    readonly property int activeWsId: Hyprland.focusedWorkspace?.id ?? 1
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
        return false
    }

    property real revealAnim: isRevealed ? 1.0 : 0.0
    Behavior on revealAnim {
        NumberAnimation {
            duration: dockWin.isRevealed ? 250 : 190
            easing.type: dockWin.isRevealed ? Easing.OutQuint : Easing.InCubic
        }
    }

    Timer {
        id: hideGraceTimer
        interval: 460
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

    // Live Clock for Island & Taskbar
    property string dockClock: Qt.formatDateTime(new Date(), "HH:mm")
    Timer {
        interval: 10000
        running: dockWin.isTaskbar || dockWin.isIsland
        repeat: true
        onTriggered: dockWin.dockClock = Qt.formatDateTime(new Date(), "HH:mm")
    }

    // MPRIS Media State
    readonly property var activePlayer: {
        const players = Mpris.players.values
        if (!players || players.length === 0) return null
        for (let i = 0; i < players.length; i++) {
            if (players[i].playbackState === MprisPlaybackState.Playing) return players[i]
        }
        return players[0]
    }
    readonly property bool isMediaPlaying: activePlayer !== null && activePlayer.playbackState === MprisPlaybackState.Playing

    // Hover & Tooltip State
    property bool stripHovered: false
    property real hoverAxisPos: -1000
    property int hoveredAppIdx: -1
    property string hoveredLabel: ""
    property string hoveredSublabel: ""
    property bool hoveredRunning: false
    property real hoveredCenterAxis: 0

    // Context Menu State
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

    function setTooltip(centerAxis, label, sublabel, isRunning) {
        hoveredLabel = label
        hoveredSublabel = sublabel
        hoveredRunning = isRunning
        hoveredCenterAxis = centerAxis
    }

    function clearTooltipIfMatches(label) {
        if (hoveredLabel === label) {
            hoveredLabel = ""
            hoveredSublabel = ""
            hoveredRunning = false
        }
    }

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
                tls[(curIdx + 1) % tls.length].activate()
            }
        } else {
            Store.recordAppLaunch(app.appId)
            Store.runCmd(app.exec)
        }
    }

    // =========================================================================
    // REUSABLE OBSIDIAN COUTURE SHELL FRAME (All Floating Pods & Capsules)
    // =========================================================================
    component ObsidianShellFrame: Item {
        id: sf
        property int frameRadius: dockWin.cornerRadius
        property bool auraRing: dockWin.isAura
        property bool cyberTrim: dockWin.isCyber
        property bool prismTrim: dockWin.isPrism
        property bool innerBevel: dockWin.isMacos

        // Floating ambient elevation shadow halo
        Rectangle {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: dockWin.isBottom ? 4 : 0
            width: parent.width + 6
            height: parent.height + 6
            radius: sf.frameRadius + 3
            color: sf.auraRing ? Colors.alpha(Colors.primary, 0.14) : Colors.alpha("#000000", 0.34)
        }

        // Smoked Obsidian multi-stop frosted shell
        Rectangle {
            id: mainPlate
            anchors.fill: parent
            radius: sf.frameRadius
            gradient: Gradient {
                GradientStop { position: 0.0; color: dockWin.obsidianTop }
                GradientStop { position: 1.0; color: dockWin.obsidianBot }
            }
            border.width: 1
            border.color: dockWin.shellBorder

            Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.OutQuint } }
            Behavior on border.color { ColorAnimation { duration: 180 } }

            // Specular Platinum + Subtle Gold Top Catchlight
            Rectangle {
                visible: !dockWin.isVertical && !sf.cyberTrim && parent.width > sf.frameRadius * 2
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(24, parent.width - sf.frameRadius * 1.6)
                height: 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.25; color: sf.prismTrim ? dockWin.goldRimSoft : Colors.specularTop }
                    GradientStop { position: 0.50; color: Colors.specularTop }
                    GradientStop { position: 0.75; color: sf.prismTrim ? Colors.alpha(Colors.primary, 0.65) : Colors.specularTop }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }

            // Liquid Glass Inner Bevel (macOS Liquid & Aura)
            Rectangle {
                visible: sf.innerBevel || sf.auraRing
                anchors.fill: parent
                anchors.margins: 1
                radius: Math.max(0, parent.radius - 1)
                color: "transparent"
                border.width: 1
                border.color: sf.auraRing ? Colors.alpha(Colors.primary, 0.18) : Qt.rgba(1, 1, 1, 0.09)
            }

            // Cyber HUD Laser Edge + Chamfer Corner Ticks
            Rectangle {
                visible: sf.cyberTrim
                anchors.bottom: dockWin.isBottom ? parent.bottom : undefined
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                height: 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: dockWin.goldRim }
                    GradientStop { position: 0.5; color: Colors.primary }
                    GradientStop { position: 1.0; color: dockWin.goldRim }
                }
            }

            Repeater {
                model: sf.cyberTrim ? 4 : 0
                delegate: Rectangle {
                    required property int index
                    readonly property bool isRight: index % 2 === 1
                    readonly property bool isBot: index >= 2
                    width: 8
                    height: 2
                    color: dockWin.goldRim
                    anchors.left: !isRight ? parent.left : undefined
                    anchors.right: isRight ? parent.right : undefined
                    anchors.top: !isBot ? parent.top : undefined
                    anchors.bottom: isBot ? parent.bottom : undefined
                    anchors.margins: 3
                }
            }
        }
    }

    // =========================================================================
    // HERO 24K GOLD CADUCEUS LAUNCHER CROWN
    // =========================================================================
    component CaduceusCrownBtn: Item {
        id: crown
        property bool labeled: false
        property string tipText: "App Launcher (Super+Space)"

        readonly property int sz: dockWin.crownSize
        readonly property int pillW: labeled ? (sz + 46) : sz
        implicitWidth: pillW
        implicitHeight: sz

        readonly property bool isHovered: crownMouse.containsMouse
        readonly property bool isActive: Store.launcherOpen

        // Warm 24K Gold Ambient Aura
        Rectangle {
            anchors.centerIn: parent
            width: crown.pillW + (crown.isHovered || crown.isActive ? 10 : 4)
            height: crown.sz + (crown.isHovered || crown.isActive ? 10 : 4)
            radius: dockWin.isCyber ? 10 : Math.round(height / 2)
            color: crown.isActive
                ? Qt.rgba(1.0, 0.84, 0.24, 0.28)
                : (crown.isHovered ? Qt.rgba(1.0, 0.84, 0.24, 0.20) : Qt.rgba(1.0, 0.82, 0.20, 0.08))
            Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }
            Behavior on height { NumberAnimation { duration: 180; easing.type: Easing.OutQuint } }
            Behavior on color { ColorAnimation { duration: 180 } }
        }

        // Obsidian Gold Medallion Plate
        Rectangle {
            id: crownBody
            anchors.centerIn: parent
            width: crown.pillW
            height: crown.sz
            radius: dockWin.isCyber ? 8 : Math.round(crown.sz / 2)
            gradient: Gradient {
                GradientStop { position: 0.0; color: crown.isActive ? "#2B2210" : (crown.isHovered ? "#211E17" : "#151821") }
                GradientStop { position: 1.0; color: "#090B10" }
            }
            border.width: 1
            border.color: (crown.isActive || crown.isHovered) ? dockWin.goldRim : dockWin.goldRimSoft
            scale: crownMouse.pressed ? 0.92 : (crown.isHovered ? 1.12 : 1.0)
            transform: Translate {
                y: dockWin.isBottom && crown.isHovered ? -5 : 0
                x: dockWin.isLeft && crown.isHovered ? 4 : (dockWin.isRight && crown.isHovered ? -4 : 0)
            }

            Behavior on scale { NumberAnimation { duration: 170; easing.type: Easing.OutBack } }
            Behavior on border.color { ColorAnimation { duration: 160 } }

            Row {
                anchors.centerIn: parent
                spacing: 6

                CaduceusLogo {
                    anchors.verticalCenter: parent.verticalCenter
                    size: Math.max(28, Math.round(crown.sz * 0.84))
                }

                Text {
                    visible: crown.labeled
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Apps"
                    font.family: "Inter"
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    color: "#FFE57F"
                }
            }
        }

        MouseArea {
            id: crownMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: {
                dockWin.dockHovered = true
                dockWin.touchHover()
                dockWin.stripHovered = true
                const pt = crown.mapToItem(dockWin.contentItem, crown.width / 2, crown.height / 2)
                dockWin.setTooltip(dockWin.isVertical ? pt.y : pt.x, crown.tipText, "Vela Spotlight · Super + Space", crown.isActive)
            }
            onExited: dockWin.clearTooltipIfMatches(crown.tipText)
            onClicked: Store.toggleLauncher()
        }
    }

    // =========================================================================
    // REFINED OBSIDIAN UTILITY POD BUTTONS (Wallpaper, Media, Studio)
    // =========================================================================
    component DockUtilBtn: Item {
        id: ubtn
        property string iconText: ""
        property string tipText: ""
        property string subTip: ""
        property bool activeState: false
        property color accentColor: Colors.primary
        signal triggered(var mouse)

        readonly property int tileSz: Math.max(32, Math.round(dockWin.iconBase * 0.84))
        implicitWidth: tileSz
        implicitHeight: tileSz

        Rectangle {
            anchors.centerIn: parent
            width: ubtn.tileSz
            height: ubtn.tileSz
            radius: dockWin.isCyber ? 8 : Math.round(ubtn.tileSz * 0.34)
            color: ubtn.activeState
                ? Colors.alpha(ubtn.accentColor, 0.24)
                : (uHover.containsMouse ? Colors.glassCardHover : Colors.glassCard)
            border.width: 1
            border.color: ubtn.activeState || uHover.containsMouse
                ? Colors.alpha(ubtn.accentColor, 0.78)
                : Colors.glassBorderSubtle
            scale: uHover.pressed ? 0.90 : (uHover.containsMouse ? 1.09 : 1.0)

            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.OutQuint } }
            Behavior on color { ColorAnimation { duration: 150 } }
            Behavior on border.color { ColorAnimation { duration: 150 } }

            // Subtle top specular hairline on utility tile
            Rectangle {
                visible: !dockWin.isCyber
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.max(10, parent.width - 12)
                height: 1
                color: Colors.specularTop
                opacity: uHover.containsMouse ? 0.9 : 0.45
            }

            NerdIcon {
                anchors.centerIn: parent
                glyph: ubtn.iconText
                size: Math.max(14, Math.round(ubtn.tileSz * 0.45))
                tint: ubtn.activeState || uHover.containsMouse ? ubtn.accentColor : Colors.m3onSurface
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
                const pt = ubtn.mapToItem(dockWin.contentItem, ubtn.width / 2, ubtn.height / 2)
                dockWin.setTooltip(dockWin.isVertical ? pt.y : pt.x, ubtn.tipText, ubtn.subTip, ubtn.activeState)
            }
            onExited: dockWin.clearTooltipIfMatches(ubtn.tipText)
            onClicked: mouse => ubtn.triggered(mouse)
        }
    }

    // =========================================================================
    // CRISP RUNNING INDICATOR (Pill / Dot / Laser Bar / Glow / Ring)
    // =========================================================================
    component RunningIndicator: Item {
        id: rInd
        property bool running: false
        property bool active: false
        property int winCount: 0

        visible: running && dockWin.indStyle !== "glow" && dockWin.indStyle !== "ring"
        width: dockWin.isVertical ? 6 : (dockWin.indStyle === "dot" ? (winCount > 1 ? 16 : 6) : (active ? 22 : 10))
        height: dockWin.isVertical ? (dockWin.indStyle === "dot" ? (winCount > 1 ? 16 : 6) : (active ? 22 : 10)) : 5

        Rectangle {
            visible: dockWin.indStyle === "pill" || dockWin.indStyle === "bar"
            anchors.centerIn: parent
            width: dockWin.isVertical ? (dockWin.indStyle === "bar" ? 3 : 4) : (rInd.active ? (dockWin.indStyle === "bar" ? 22 : 16) : 8)
            height: dockWin.isVertical ? (rInd.active ? (dockWin.indStyle === "bar" ? 22 : 16) : 8) : (dockWin.indStyle === "bar" ? 2 : 4)
            radius: dockWin.indStyle === "bar" ? 1 : 2
            color: rInd.active ? dockWin.goldRim : Colors.alpha(Colors.m3onSurface, 0.52)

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
                    radius: 2
                    color: rInd.active ? dockWin.goldRim : Colors.alpha(Colors.m3onSurface, 0.65)
                }
            }
        }
    }

    // =========================================================================
    // PARABOLIC 144HZ APPLICATION STRIP
    // =========================================================================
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
                    Behavior on animScale { NumberAnimation { duration: 105; easing.type: Easing.OutCubic } }

                    property real clickBounce: 0
                    SequentialAnimation {
                        id: launchBounceAnim
                        NumberAnimation { target: appSlot; property: "clickBounce"; to: -13; duration: 120; easing.type: Easing.OutQuad }
                        NumberAnimation { target: appSlot; property: "clickBounce"; to: 0; duration: 240; easing.type: Easing.OutBounce }
                    }

                    readonly property int effMain: Math.round(dockWin.iconBase * (dockWin.isMacos ? (1.0 + (animScale - 1.0) * 0.74) : (1.0 + (animScale - 1.0) * 0.38)))
                    Layout.preferredWidth: dockWin.isVertical ? dockWin.iconBase : effMain
                    Layout.preferredHeight: dockWin.isVertical ? effMain : dockWin.iconBase
                    Layout.alignment: Qt.AlignCenter

                    readonly property real liftPx: (animScale - 1.0) * dockWin.iconBase * (dockWin.isMacos ? 0.58 : 0.36)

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

                        // Focused Obsidian Cushion Backing
                        Rectangle {
                            visible: modelData.active && dockWin.indStyle !== "glow" && dockWin.indStyle !== "ring"
                            anchors.centerIn: parent
                            width: parent.width + 2
                            height: parent.height + 2
                            radius: dockWin.isCyber ? 8 : Math.round(width * 0.28)
                            color: Qt.rgba(1, 1, 1, 0.065)
                            border.width: 1
                            border.color: dockWin.isArchbar ? dockWin.goldRimSoft : Colors.glassBorderSubtle
                        }

                        // Aura Glow Mode
                        Rectangle {
                            visible: modelData.running && dockWin.indStyle === "glow"
                            anchors.centerIn: parent
                            width: parent.width + 10
                            height: parent.height + 10
                            radius: Math.round(width / 2)
                            color: modelData.active ? dockWin.goldGlow : Colors.alpha(Colors.primary, 0.16)
                        }

                        // Precision Focus Ring Mode
                        Rectangle {
                            visible: modelData.running && dockWin.indStyle === "ring"
                            anchors.centerIn: parent
                            width: parent.width + 4
                            height: parent.height + 4
                            radius: dockWin.isCyber ? 9 : Math.round(width * 0.32)
                            color: "transparent"
                            border.width: modelData.active ? 2 : 1
                            border.color: modelData.active ? dockWin.goldRim : Colors.alpha(Colors.primary, 0.45)
                        }

                        // App Icon Artwork or Obsidian Monogram Plate
                        Item {
                            anchors.centerIn: parent
                            width: Math.round(dockWin.iconBase * 0.80)
                            height: Math.round(dockWin.iconBase * 0.80)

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
                                radius: 11
                                color: modelData.active ? Colors.accentMedium : Colors.glassCard
                                border.width: 1
                                border.color: modelData.active ? dockWin.goldRimSoft : Colors.glassBorderSubtle
                                NerdIcon {
                                    anchors.centerIn: parent
                                    glyph: modelData.glyph || "󰣆"
                                    size: Math.round(parent.height * 0.52)
                                    tint: modelData.active ? dockWin.goldRim : Colors.m3onSurface
                                }
                            }
                        }

                        RunningIndicator {
                            running: modelData.running
                            active: modelData.active
                            winCount: modelData.windowCount
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: dockWin.isBottom ? parent.bottom : undefined
                            anchors.bottomMargin: dockWin.isBottom ? -1 : 0
                            anchors.top: !dockWin.isBottom && !dockWin.isVertical ? parent.top : undefined
                            anchors.left: dockWin.isLeft ? parent.left : undefined
                            anchors.right: dockWin.isRight ? parent.right : undefined
                        }

                        // Multi-window count pill
                        Rectangle {
                            visible: modelData.windowCount > 1
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: -2
                            anchors.rightMargin: -2
                            width: 16
                            height: 16
                            radius: 8
                            color: "#11141C"
                            border.width: 1
                            border.color: modelData.active ? dockWin.goldRim : Colors.glassBorder
                            Text {
                                anchors.centerIn: parent
                                text: String(modelData.windowCount)
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 9
                                font.bold: true
                                color: modelData.active ? "#FFE57F" : Colors.m3onSurface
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
                            const pt = appSlot.mapToItem(appsGrid, mx, my)
                            dockWin.hoverAxisPos = dockWin.isVertical ? pt.y : pt.x
                            const globalPt = appSlot.mapToItem(dockWin.contentItem, appSlot.width / 2, appSlot.height / 2)
                            const sub = modelData.activeTitle || (modelData.running ? `Đang chạy (${modelData.windowCount})` : "")
                            dockWin.setTooltip(dockWin.isVertical ? globalPt.y : globalPt.x, modelData.name, sub, modelData.running)
                        }

                        onEntered: updateWave(width / 2, height / 2)
                        onPositionChanged: m => updateWave(m.x, m.y)
                        onExited: {
                            if (dockWin.hoveredAppIdx === index) dockWin.hoveredAppIdx = -1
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

    // =========================================================================
    // EDGE REVEAL SENSOR (8px Responsive Zone)
    // =========================================================================
    Item {
        id: edgeSensor
        anchors.bottom: dockWin.isBottom || dockWin.isVertical ? parent.bottom : undefined
        anchors.top: dockWin.isVertical ? parent.top : undefined
        anchors.left: dockWin.isBottom || dockWin.isLeft ? parent.left : undefined
        anchors.right: dockWin.isBottom || dockWin.isRight ? parent.right : undefined
        height: dockWin.isVertical ? parent.height : 8
        width: dockWin.isVertical ? 8 : parent.width
        z: 1

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onEntered: { dockWin.edgeHovered = true; dockWin.touchHover() }
            onExited: { dockWin.edgeHovered = false; dockWin.scheduleHideGrace() }
        }
    }

    // =========================================================================
    // FLOATING OBSIDIAN TOOLTIP PILL
    // =========================================================================
    Rectangle {
        id: tooltipPill
        visible: Store.dockShowLabels && dockWin.stripHovered && dockWin.hoveredLabel.length > 0 && !dockWin.ctxOpen && dockWin.revealAnim > 0.7
        z: 40
        radius: dockWin.isCyber ? 8 : 13
        color: Colors.glassElevated
        border.width: 1
        border.color: dockWin.hoveredRunning ? dockWin.goldRimSoft : (dockWin.isCyber ? Colors.primary : Colors.glassBorder)
        width: Math.min(280, tipRow.implicitWidth + 24)
        height: tipRow.implicitHeight + 12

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
                const liftExtra = Math.round(dockWin.iconBase * (dockWin.peakScale - 1) * 0.78)
                return Math.max(6, Math.round(dockWin.height - dockWin.edgeMargin - dockWin.barThickness - liftExtra - height - 16))
            }
            const raw = dockWin.hoveredCenterAxis - height / 2
            return Math.max(12, Math.min(dockWin.height - height - 12, raw))
        }

        opacity: visible ? 1.0 : 0.0
        Behavior on opacity { NumberAnimation { duration: 120 } }
        Behavior on x { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }

        Row {
            id: tipRow
            anchors.centerIn: parent
            spacing: 7

            Rectangle {
                visible: dockWin.hoveredRunning
                anchors.verticalCenter: parent.verticalCenter
                width: 6
                height: 6
                radius: 3
                color: dockWin.goldRim
            }

            Column {
                spacing: 1
                Text {
                    text: dockWin.hoveredLabel
                    font.family: dockWin.isCyber ? "JetBrainsMono Nerd Font" : "Inter"
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: Colors.m3onSurface
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, 232)
                }
                Text {
                    visible: dockWin.hoveredSublabel.length > 0
                    text: dockWin.hoveredSublabel
                    font.family: "JetBrainsMono Nerd Font"
                    font.pixelSize: 9
                    color: dockWin.hoveredRunning ? "#FFE57F" : Colors.m3onSurfaceVariant
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, 232)
                }
            }
        }
    }

    // =========================================================================
    // OBSIDIAN APP CONTEXT MENU
    // =========================================================================
    Item {
        id: ctxMenuMaskItem
        z: 50
        width: dockWin.ctxOpen ? Math.max(200, ctxCol.implicitWidth + 24) : 0
        height: dockWin.ctxOpen ? (ctxCol.implicitHeight + 20) : 0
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
            color: Colors.glassElevated
            border.width: 1
            border.color: dockWin.goldRimSoft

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

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Text {
                        text: dockWin.ctxApp ? dockWin.ctxApp.name : ""
                        font.family: "Inter"
                        font.pixelSize: 12
                        font.bold: true
                        color: Colors.m3onSurface
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }
                    Text {
                        visible: dockWin.ctxApp !== null && dockWin.ctxApp.running
                        text: dockWin.ctxApp ? `${dockWin.ctxApp.windowCount} cửa sổ` : ""
                        font.family: "JetBrainsMono Nerd Font"
                        font.pixelSize: 9
                        color: "#FFE57F"
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: Colors.glassBorderSubtle }

                // Open New Window
                Rectangle {
                    Layout.fillWidth: true; height: 28; radius: 10
                    color: actNewHover.containsMouse ? Colors.accentSoft : "transparent"
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 8
                        NerdIcon { glyph: "󰏌"; size: 12; tint: dockWin.goldRim }
                        Text { text: "Mở cửa sổ mới"; font.family: "Inter"; font.pixelSize: 11; color: Colors.m3onSurface; Layout.fillWidth: true }
                    }
                    MouseArea {
                        id: actNewHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (dockWin.ctxApp) dockWin.activateOrLaunch(dockWin.ctxApp, true)
                        }
                    }
                }

                // Pin / Unpin
                Rectangle {
                    Layout.fillWidth: true; height: 28; radius: 10
                    color: actPinHover.containsMouse ? Colors.accentSoft : "transparent"
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 8
                        NerdIcon { glyph: dockWin.ctxApp && dockWin.ctxApp.pinned ? "󰤱" : "󰤰"; size: 12; tint: Colors.primary }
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

                // Close Window (when running)
                Rectangle {
                    visible: dockWin.ctxApp !== null && dockWin.ctxApp.running
                    Layout.fillWidth: true; height: 28; radius: 10
                    color: actCloseHover.containsMouse ? Colors.alpha(Colors.error, 0.24) : "transparent"
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 8
                        NerdIcon { glyph: "󰅖"; size: 12; tint: Colors.error }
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

                // Open Dock Studio
                Rectangle {
                    Layout.fillWidth: true; height: 28; radius: 10
                    color: actStudioHover.containsMouse ? Colors.accentSoft : "transparent"
                    RowLayout {
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8; spacing: 8
                        NerdIcon { glyph: "󱂬"; size: 12; tint: Colors.primary }
                        Text { text: "Cấu hình Dock Studio"; font.family: "Inter"; font.pixelSize: 11; color: Colors.m3onSurface; Layout.fillWidth: true }
                    }
                    MouseArea {
                        id: actStudioHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                        onClicked: { dockWin.closeContextMenu(); Store.toggleDockStudio() }
                    }
                }
            }
        }
    }

    // =========================================================================
    // MAIN INTERACTIVE DOCK BOUNDS
    // =========================================================================
    Item {
        id: dockInteractiveBounds
        z: 10

        readonly property real slideDist: dockWin.barThickness + dockWin.edgeMargin + 44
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
            onEntered: { dockWin.dockHovered = true; dockWin.touchHover() }
            onExited: {
                dockWin.dockHovered = false
                dockWin.stripHovered = false
                dockWin.hoveredAppIdx = -1
                dockWin.hoveredLabel = ""
                dockWin.hoveredSublabel = ""
                dockWin.hoveredRunning = false
                dockWin.scheduleHideGrace()
            }
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Store.toggleDockStudio()
            }
        }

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

            // -----------------------------------------------------------------
            // 1. DYNAMIC ISLANDS (3 SEPARATED FLOATING OBSIDIAN PODS)
            // -----------------------------------------------------------------
            GridLayout {
                id: islandsLayout
                visible: dockWin.isIsland
                anchors.centerIn: parent
                flow: dockWin.isVertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                rows: dockWin.isVertical ? -1 : 1
                columns: dockWin.isVertical ? 1 : -1
                rowSpacing: 10
                columnSpacing: 10

                // Island Pod 1: Mascot + Hero 24K Gold Caduceus Crown
                Item {
                    implicitWidth: dockWin.isVertical ? dockWin.barThickness : (pod1Row.implicitWidth + 18)
                    implicitHeight: dockWin.isVertical ? (pod1Row.implicitHeight + 18) : dockWin.barThickness

                    ObsidianShellFrame { anchors.fill: parent }

                    GridLayout {
                        id: pod1Row
                        anchors.centerIn: parent
                        flow: dockWin.isVertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                        rows: dockWin.isVertical ? -1 : 1
                        columns: dockWin.isVertical ? 1 : -1
                        rowSpacing: 8
                        columnSpacing: 8

                        MascotPod { visible: Store.dockShowMascot }
                        CaduceusCrownBtn {}
                    }
                }

                // Island Pod 2: Main App Strip
                Item {
                    implicitWidth: dockWin.isVertical ? dockWin.barThickness : (islandAppStrip.implicitWidth + dockWin.padMain * 2 + 12)
                    implicitHeight: dockWin.isVertical ? (islandAppStrip.implicitHeight + dockWin.padMain * 2 + 12) : dockWin.barThickness

                    ObsidianShellFrame { anchors.fill: parent }
                    AppStrip {
                        id: islandAppStrip
                        anchors.centerIn: parent
                    }
                }

                // Island Pod 3: Media + Utilities + Mini Clock
                Item {
                    visible: Store.dockShowUtils || dockWin.isMediaPlaying
                    implicitWidth: dockWin.isVertical ? dockWin.barThickness : (pod3Row.implicitWidth + 18)
                    implicitHeight: dockWin.isVertical ? (pod3Row.implicitHeight + 18) : dockWin.barThickness

                    ObsidianShellFrame { anchors.fill: parent }

                    GridLayout {
                        id: pod3Row
                        anchors.centerIn: parent
                        flow: dockWin.isVertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                        rows: dockWin.isVertical ? -1 : 1
                        columns: dockWin.isVertical ? 1 : -1
                        rowSpacing: 7
                        columnSpacing: 7

                        DockUtilBtn {
                            visible: dockWin.activePlayer !== null
                            iconText: dockWin.isMediaPlaying ? "󰏤" : "󰐊"
                            tipText: dockWin.isMediaPlaying ? "Tạm dừng nhạc" : "Phát nhạc"
                            subTip: dockWin.activePlayer?.trackTitle || ""
                            activeState: dockWin.isMediaPlaying
                            accentColor: dockWin.goldRim
                            onTriggered: dockWin.activePlayer?.togglePlaying()
                        }

                        DockUtilBtn {
                            visible: Store.dockShowUtils
                            iconText: "󰸉"
                            tipText: "Wallpaper Picker"
                            subTip: "Super + W"
                            activeState: Store.wallpaperOpen
                            onTriggered: Store.toggleWallpaper()
                        }

                        DockUtilBtn {
                            visible: Store.dockShowUtils
                            iconText: "󱂬"
                            tipText: "Dock Studio"
                            subTip: "Chuột phải để đổi Style"
                            activeState: Store.dockStudioOpen
                            accentColor: dockWin.goldRim
                            onTriggered: mouse => {
                                if (mouse.button === Qt.RightButton) Store.cycleDockStyle()
                                else Store.toggleDockStudio()
                            }
                        }
                    }
                }
            }

            // -----------------------------------------------------------------
            // 2. FULL-WIDTH OBSIDIAN GLASS TASKBAR
            // -----------------------------------------------------------------
            Rectangle {
                id: taskbarShell
                visible: dockWin.isTaskbar
                anchors.fill: parent
                radius: 0
                gradient: Gradient {
                    GradientStop { position: 0.0; color: dockWin.obsidianTop }
                    GradientStop { position: 1.0; color: dockWin.obsidianBot }
                }

                // Hairline glass top border
                Rectangle {
                    anchors.top: dockWin.isBottom || dockWin.isVertical ? parent.top : undefined
                    anchors.bottom: dockWin.isVertical ? parent.bottom : undefined
                    anchors.left: dockWin.isBottom || dockWin.isRight ? parent.left : undefined
                    anchors.right: dockWin.isBottom || dockWin.isLeft ? parent.right : undefined
                    height: dockWin.isBottom ? 1 : parent.height
                    width: dockWin.isVertical ? 1 : parent.width
                    gradient: Gradient {
                        orientation: dockWin.isVertical ? Gradient.Vertical : Gradient.Horizontal
                        GradientStop { position: 0.0; color: Colors.glassBorder }
                        GradientStop { position: 0.5; color: dockWin.goldRimSoft }
                        GradientStop { position: 1.0; color: Colors.glassBorder }
                    }
                }

                // Left Group (or top on vertical)
                RowLayout {
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 10
                    visible: !dockWin.isVertical

                    CaduceusCrownBtn { labeled: true; tipText: "Vela Apps" }
                    MascotPod { visible: Store.dockShowMascot }
                }

                AppStrip { anchors.centerIn: parent }

                // Right Group: Utils + Telemetry Clock Pill
                RowLayout {
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    visible: !dockWin.isVertical

                    DockUtilBtn {
                        visible: dockWin.activePlayer !== null
                        iconText: dockWin.isMediaPlaying ? "󰏤" : "󰐊"
                        tipText: dockWin.isMediaPlaying ? "Tạm dừng nhạc" : "Phát nhạc"
                        subTip: dockWin.activePlayer?.trackTitle || ""
                        activeState: dockWin.isMediaPlaying
                        accentColor: dockWin.goldRim
                        onTriggered: dockWin.activePlayer?.togglePlaying()
                    }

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
                        accentColor: dockWin.goldRim
                        onTriggered: Store.toggleDockStudio()
                    }

                    Rectangle {
                        width: tbClock.implicitWidth + 20
                        height: 30
                        radius: 15
                        color: tbClockHover.containsMouse ? Colors.glassCardHover : Colors.glassCard
                        border.width: 1
                        border.color: dockWin.goldRimSoft
                        Row {
                            id: tbClock
                            anchors.centerIn: parent
                            spacing: 6
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 5; height: 5; radius: 3
                                color: dockWin.goldRim
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: dockWin.dockClock
                                font.family: "JetBrainsMono Nerd Font"
                                font.pixelSize: 11
                                font.bold: true
                                color: Colors.m3onSurface
                            }
                        }
                        MouseArea { id: tbClockHover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Store.toggleDeck() }
                    }
                }
            }

            // -----------------------------------------------------------------
            // 3. UNIFIED FLOATING CAPSULE (Prism, macOS, Cyber, Minimal, Aura, Archbar)
            // -----------------------------------------------------------------
            Item {
                id: unifiedCapsule
                visible: !dockWin.isIsland && !dockWin.isTaskbar
                anchors.centerIn: parent
                implicitWidth: dockWin.isVertical
                    ? dockWin.barThickness
                    : (unifiedFlow.implicitWidth + dockWin.padMain * 2 + (dockWin.isMinimal ? 8 : 16))
                implicitHeight: dockWin.isVertical
                    ? (unifiedFlow.implicitHeight + dockWin.padMain * 2 + (dockWin.isMinimal ? 8 : 16))
                    : dockWin.barThickness

                ObsidianShellFrame { anchors.fill: parent }

                GridLayout {
                    id: unifiedFlow
                    anchors.centerIn: parent
                    flow: dockWin.isVertical ? GridLayout.TopToBottom : GridLayout.LeftToRight
                    rows: dockWin.isVertical ? -1 : 1
                    columns: dockWin.isVertical ? 1 : -1
                    rowSpacing: dockWin.isMinimal ? 6 : 9
                    columnSpacing: dockWin.isMinimal ? 6 : 9

                    // Archbar Workspace Pill
                    Rectangle {
                        visible: dockWin.isArchbar
                        Layout.alignment: Qt.AlignCenter
                        width: wsLbl.implicitWidth + 14
                        height: 26
                        radius: 8
                        color: "#11141C"
                        border.width: 1
                        border.color: dockWin.goldRimSoft
                        Text {
                            id: wsLbl
                            anchors.centerIn: parent
                            text: `WS ${dockWin.activeWsId}`
                            font.family: "JetBrainsMono Nerd Font"
                            font.pixelSize: 10
                            font.bold: true
                            color: "#FFE57F"
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Store.toggleLayout() }
                    }

                    MascotPod { visible: Store.dockShowMascot && !dockWin.isMinimal }

                    CaduceusCrownBtn {
                        visible: Store.dockShowUtils || !dockWin.isMinimal
                    }

                    // Gold-platinum vertical/horizontal hairline separator
                    Rectangle {
                        visible: (Store.dockShowMascot || Store.dockShowUtils || dockWin.isArchbar || !dockWin.isMinimal)
                        Layout.alignment: Qt.AlignCenter
                        width: dockWin.isVertical ? Math.round(dockWin.iconBase * 0.56) : 1
                        height: dockWin.isVertical ? 1 : Math.round(dockWin.iconBase * 0.56)
                        color: dockWin.isCyber ? dockWin.goldRimSoft : Colors.glassBorderSubtle
                    }

                    AppStrip {}

                    Rectangle {
                        visible: (Store.dockShowUtils || dockWin.isMediaPlaying) && !dockWin.isMinimal
                        Layout.alignment: Qt.AlignCenter
                        width: dockWin.isVertical ? Math.round(dockWin.iconBase * 0.56) : 1
                        height: dockWin.isVertical ? 1 : Math.round(dockWin.iconBase * 0.56)
                        color: dockWin.isCyber ? dockWin.goldRimSoft : Colors.glassBorderSubtle
                    }

                    DockUtilBtn {
                        visible: dockWin.activePlayer !== null && !dockWin.isMinimal
                        iconText: dockWin.isMediaPlaying ? "󰏤" : "󰐊"
                        tipText: dockWin.isMediaPlaying ? "Tạm dừng nhạc" : "Phát nhạc"
                        subTip: dockWin.activePlayer?.trackTitle || ""
                        activeState: dockWin.isMediaPlaying
                        accentColor: dockWin.goldRim
                        onTriggered: dockWin.activePlayer?.togglePlaying()
                    }

                    DockUtilBtn {
                        visible: Store.dockShowUtils && !dockWin.isMinimal
                        iconText: "󰸉"
                        tipText: "Wallpaper Picker"
                        subTip: "Super + W"
                        activeState: Store.wallpaperOpen
                        onTriggered: Store.toggleWallpaper()
                    }

                    DockUtilBtn {
                        visible: Store.dockShowUtils && !dockWin.isMinimal
                        iconText: "󱂬"
                        tipText: "Dock Studio"
                        subTip: "Chuột phải đổi Style · Super + Shift + B"
                        activeState: Store.dockStudioOpen
                        accentColor: dockWin.goldRim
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

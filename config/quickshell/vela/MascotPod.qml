import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

Item {
    id: mascotItem
    property int iconSize: Math.max(32, Math.min(60, Store.dockIconSize))
    implicitWidth: iconSize
    implicitHeight: iconSize
    Layout.alignment: Qt.AlignCenter

    // =========================================================================
    // Multi-Mascot Skins (DeepSeek Whale, Straw Hat Luffy, Kaoruko Waguri)
    // =========================================================================
    readonly property var skins: [
        {
            id: "deepseek",
            name: "DeepSeek",
            avatar: "assets/deepseek-avatar.png",
            dance: "assets/deepseek-dance.gif",
            color: "#4A90E2",
            badge: "🐳"
        },
        {
            id: "luffy",
            name: "Luffy",
            avatar: "assets/luffy-avatar.png",
            dance: "assets/luffy-dance.gif",
            color: "#FF3B30",
            badge: "👒"
        },
        {
            id: "waguri",
            name: "Waguri",
            avatar: "assets/waguri-avatar.png",
            dance: "assets/waguri-dance.gif",
            color: "#E056FD",
            badge: "🌸"
        }
    ]

    property int skinIndex: 0
    readonly property var currentSkin: skins[skinIndex]

    function nextSkin() {
        skinIndex = (skinIndex + 1) % skins.length
        triggerSpeech("✨ Đổi sang mascot: " + currentSkin.name + " " + currentSkin.badge, currentSkin.name)
    }

    // =========================================================================
    // System & Media State Detection
    // =========================================================================
    readonly property var activePlayer: {
        const players = Mpris.players.values
        if (!players || players.length === 0) return null
        for (let i = 0; i < players.length; i++) {
            if (players[i].playbackState === MprisPlaybackState.Playing) return players[i]
        }
        return players[0]
    }
    readonly property bool isMediaPlaying: activePlayer !== null && activePlayer.playbackState === MprisPlaybackState.Playing
    readonly property string mediaTitle: activePlayer ? (activePlayer.trackTitle || "") : ""
    readonly property string mediaArtist: activePlayer ? (activePlayer.trackArtists ? activePlayer.trackArtists.join(", ") : "") : ""

    readonly property bool isCharging: Store.batStatus === "Charging"
    readonly property bool isLowBattery: Store.batCap <= 20 && !isCharging
    readonly property bool isGaming: Store.gpuState !== "D3cold" || Store.cpuTemp >= 75
    readonly property bool isUnderLoad: Store.cpuPct >= 80

    // Dynamic aura/ring color
    readonly property color auraColor: {
        if (isGaming) return "#FF4D6D"
        if (isCharging) return "#FFD166"
        if (isLowBattery) return "#EF476F"
        if (isMediaPlaying) return Colors.primary
        return Colors.alpha(Colors.primary, 0.55)
    }

    property bool hovered: mHover.containsMouse
    property real swayAngle: 0
    property real bounceOffset: 0
    property real heartY: 0
    property real heartOpacity: 0
    property real heartScale: 0.5

    // =========================================================================
    // Manga Speech Bubble State & Auto-Dismiss Timer
    // =========================================================================
    property string speechTitle: currentSkin.name
    property string speechText: ""
    property bool speechOpen: false

    function triggerSpeech(text, title) {
        speechText = text
        speechTitle = title || currentSkin.name
        speechOpen = true
        bubbleDismissTimer.restart()
    }

    Timer {
        id: bubbleDismissTimer
        interval: 3800
        onTriggered: {
            if (!mascotItem.hovered) {
                mascotItem.speechOpen = false
            }
        }
    }

    onHoveredChanged: {
        if (hovered) {
            pickGreeting()
            speechOpen = true
        } else if (!bubbleDismissTimer.running) {
            speechOpen = false
        }
    }

    onMediaTitleChanged: {
        if (isMediaPlaying && mediaTitle !== "") {
            triggerSpeech("♪ " + mediaTitle + (mediaArtist ? " — " + mediaArtist : ""), "Now Playing")
        }
    }

    function pickGreeting() {
        if (isGaming) {
            triggerSpeech("FPS MAX! RTX 4050 quẩy game cực mượt! 🎮🔥", "Game Mode")
            return
        }
        if (isCharging) {
            triggerSpeech("Đang sạc điện nha sếp (" + Store.batCap + "%) ⚡", "Charging")
            return
        }
        if (isLowBattery) {
            triggerSpeech("Đói pin quá... Cắm sạc cho tớ với (" + Store.batCap + "%) 🪫", "Low Battery")
            return
        }
        if (isMediaPlaying) {
            triggerSpeech("♪ " + (mediaTitle || "Nhạc đang phiêu") + (mediaArtist ? " • " + mediaArtist : ""), "Grooving")
            return
        }

        const h = new Date().getHours()
        let greet = ""
        if (h >= 0 && h < 6) greet = "Cú đêm code à bro? 🌙 Nhớ nghỉ sớm nha!"
        else if (h >= 6 && h < 11) greet = "Chào buổi sáng! Ngày mới rực rỡ nhé! ☀️"
        else if (h >= 11 && h < 14) greet = "Trưa rồi! Nghỉ tay đi ăn cơm thôi! 🍱"
        else if (h >= 14 && h < 18) greet = "Buổi chiều tỉnh táo làm việc nhé! ☕"
        else greet = "Tối rồi, thư giãn quẩy game chút đi! 🎧✨"

        triggerSpeech(greet + "\n🌡️ CPU " + Store.cpuTemp + "°C • RAM " + Store.memPct + "%", currentSkin.name)
    }

    // =========================================================================
    // Petting & Interaction System
    // =========================================================================
    readonly property var petQuotes: [
        "Yaay! Cưng tớ thế! (≧◡≦) ♡",
        "HP Victus 144Hz mượt đét! ✨",
        "Code không bao giờ dính bug nha sếp! 🚀",
        "Nhột quá đi nè haha! 🐾",
        "Bấm chuột giữa để đổi sang Luffy / Waguri nha! 🔄",
        "Tớ luôn ở đây cùng cậu nè! (✿◠‿◠)",
        "Gõ phím nghe vui tai quá! ⌨️🎶"
    ]
    property int quoteIdx: 0

    function petMascot() {
        mascotBounce.restart()
        heartAnim.restart()
        quoteIdx = (quoteIdx + 1) % petQuotes.length
        triggerSpeech(petQuotes[quoteIdx], "Petting (UwU)")
        try {
            petSoundProc.running = false
            petSoundProc.running = true
        } catch (e) {}
    }

    Process {
        id: petSoundProc
        command: ["canberra-gtk-play", "-i", "audio-volume-change"]
    }

    // =========================================================================
    // Dynamic Animations (BPM / Sway / Bounce / Heart Float)
    // =========================================================================
    SequentialAnimation {
        id: wiggleAnim
        running: mascotItem.hovered || mascotItem.isMediaPlaying || mascotItem.isGaming
        loops: Animation.Infinite
        NumberAnimation {
            target: mascotItem
            property: "swayAngle"
            to: mascotItem.isGaming ? 15 : (mascotItem.isMediaPlaying ? 12 : 8)
            duration: mascotItem.isGaming ? 120 : (mascotItem.isMediaPlaying ? 160 : 200)
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: mascotItem
            property: "swayAngle"
            to: mascotItem.isGaming ? -15 : (mascotItem.isMediaPlaying ? -12 : -8)
            duration: mascotItem.isGaming ? 130 : (mascotItem.isMediaPlaying ? 170 : 220)
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: mascotItem
            property: "swayAngle"
            to: 0
            duration: mascotItem.isGaming ? 100 : (mascotItem.isMediaPlaying ? 130 : 160)
            easing.type: Easing.InOutQuad
        }
        PauseAnimation {
            duration: mascotItem.isGaming ? 60 : (mascotItem.isMediaPlaying ? 80 : 140)
        }
    }

    SequentialAnimation {
        id: mascotBounce
        NumberAnimation { target: mascotItem; property: "bounceOffset"; to: -16; duration: 130; easing.type: Easing.OutQuad }
        NumberAnimation { target: mascotItem; property: "bounceOffset"; to: 0; duration: 260; easing.type: Easing.OutBounce }
    }

    ParallelAnimation {
        id: heartAnim
        NumberAnimation { target: mascotItem; property: "heartY"; from: 0; to: -44; duration: 650; easing.type: Easing.OutCubic }
        NumberAnimation { target: mascotItem; property: "heartScale"; from: 0.6; to: 1.35; duration: 650; easing.type: Easing.OutBack }
        SequentialAnimation {
            NumberAnimation { target: mascotItem; property: "heartOpacity"; from: 1.0; to: 1.0; duration: 350 }
            NumberAnimation { target: mascotItem; property: "heartOpacity"; to: 0.0; duration: 300 }
        }
    }

    // =========================================================================
    // Mascot Visual Body (Circle Container, Avatar, Animated Dance Loop)
    // =========================================================================
    Rectangle {
        id: mascotCircle
        anchors.centerIn: parent
        width: parent.width - 2
        height: parent.height - 2
        radius: width / 2
        color: mascotItem.hovered ? Colors.alpha(mascotItem.auraColor, 0.28) : Colors.glassHighlight
        border.width: (mascotItem.hovered || mascotItem.isGaming || mascotItem.isCharging) ? 2 : 1
        border.color: mascotItem.auraColor
        scale: mascotItem.hovered ? 1.14 : 1.0
        rotation: mascotItem.swayAngle
        y: mascotItem.bounceOffset

        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: 160 } }
        Behavior on border.color { ColorAnimation { duration: 200 } }

        AnimatedImage {
            id: danceGif
            visible: mascotItem.hovered || mascotItem.isMediaPlaying || mascotItem.isGaming
            anchors.fill: parent
            anchors.margins: 2
            source: Qt.resolvedUrl(mascotItem.currentSkin.dance)
            fillMode: Image.PreserveAspectCrop
            playing: visible
            smooth: true
        }

        Image {
            id: staticAvatar
            visible: !danceGif.visible
            anchors.fill: parent
            anchors.margins: 2
            source: Qt.resolvedUrl(mascotItem.currentSkin.avatar)
            fillMode: Image.PreserveAspectCrop
            smooth: true
            mipmap: true
        }

        // Mini status badge pill (bottom-right of avatar)
        Rectangle {
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.bottomMargin: -1
            anchors.rightMargin: -1
            width: 16
            height: 16
            radius: 8
            color: mascotItem.auraColor
            border.width: 1.5
            border.color: Colors.surfaceContainerLowest
            visible: mascotItem.isCharging || mascotItem.isLowBattery || mascotItem.isGaming || mascotItem.isMediaPlaying

            Text {
                anchors.centerIn: parent
                text: mascotItem.isGaming ? "🎮" : (mascotItem.isCharging ? "⚡" : (mascotItem.isLowBattery ? "🪫" : "♪"))
                font.pixelSize: 9
                color: "#FFFFFF"
            }
        }
    }

    // =========================================================================
    // Floating Heart / Particle on Click
    // =========================================================================
    Text {
        id: heartParticle
        text: mascotItem.isMediaPlaying ? "♪" : (mascotItem.isCharging ? "⚡" : "❤️")
        font.pixelSize: 18
        color: mascotItem.auraColor
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height / 2 + mascotItem.heartY
        scale: mascotItem.heartScale
        opacity: mascotItem.heartOpacity
        visible: opacity > 0.01
    }

    // =========================================================================
    // Manga Speech Bubble
    // =========================================================================
    Rectangle {
        id: speechBubble
        visible: mascotItem.speechOpen && mascotItem.speechText !== ""
        anchors.bottom: mascotCircle.top
        anchors.bottomMargin: 14
        anchors.horizontalCenter: mascotCircle.horizontalCenter
        width: Math.max(160, Math.min(280, speechCol.implicitWidth + 24))
        height: speechCol.implicitHeight + 16
        radius: 12
        color: Colors.alpha(Colors.surfaceContainerLowest, 0.94)
        border.width: 1
        border.color: mascotItem.auraColor

        scale: visible ? 1.0 : 0.8
        opacity: visible ? 1.0 : 0.0
        Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }
        Behavior on opacity { NumberAnimation { duration: 180 } }

        Column {
            id: speechCol
            anchors.centerIn: parent
            width: parent.width - 20
            spacing: 3

            Row {
                spacing: 6
                Text {
                    text: mascotItem.currentSkin.badge
                    font.pixelSize: 11
                }
                Text {
                    text: mascotItem.speechTitle
                    font.family: "Inter"
                    font.pixelSize: 10
                    font.bold: true
                    color: mascotItem.auraColor
                    elide: Text.ElideRight
                    width: Math.min(180, implicitWidth)
                }
            }

            Text {
                text: mascotItem.speechText
                font.family: "Inter"
                font.pixelSize: 11
                color: Colors.m3onSurface
                wrapMode: Text.Wrap
                width: parent.width
                lineHeight: 1.15
            }
        }

        // Pointer Tail
        Rectangle {
            anchors.top: parent.bottom
            anchors.topMargin: -4
            anchors.horizontalCenter: parent.horizontalCenter
            width: 8
            height: 8
            rotation: 45
            color: speechBubble.color
            border.width: 1
            border.color: mascotItem.auraColor
        }
    }

    // =========================================================================
    // Mouse Interaction Handling
    // =========================================================================
    MouseArea {
        id: mHover
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton

        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                Store.toggleDockStudio()
            } else if (mouse.button === Qt.MiddleButton) {
                mascotItem.nextSkin()
            } else {
                mascotItem.petMascot()
            }
        }

        onDoubleClicked: mouse => {
            if (mouse.button === Qt.LeftButton) {
                Store.toggleDeck()
            }
        }
    }
}

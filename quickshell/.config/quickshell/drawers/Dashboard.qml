import QtQuick
import Quickshell
import "../theme"
import "../state"
import "../components"
import "panels"

Item {
    id: root

    readonly property bool isOpen: DrawerState.dashboardOpen
    property real morphProgress: isOpen ? 1 : 0
    readonly property bool animatingOrOpen: isOpen || morphProgress > 0.005

    readonly property var pageIds: ["overview", "network", "bluetooth", "audio", "power", "agents", "docker"]
    property int activeIndex: 0
    readonly property string activePage: pageIds[activeIndex]

    function selectPage(pageId: string): void {
        const idx = pageIds.indexOf(pageId);
        if (idx >= 0)
            activeIndex = idx;
    }

    function stepPage(delta: int): void {
        const len = pageIds.length;
        activeIndex = (activeIndex + delta + len) % len;
    }

    onIsOpenChanged: {
        if (isOpen)
            dashboardScope.forceActiveFocus();
    }

    onAnimatingOrOpenChanged: {
        if (!animatingOrOpen)
            activeIndex = 0;
    }

    Behavior on morphProgress {
        NumberAnimation {
            duration: root.isOpen ? Theme.animMorph : Theme.animMorphClose
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.morphCurve
        }
    }

    readonly property real targetWidth: 484
    readonly property real rawTargetHeight: contentCol.implicitHeight + Theme.padLg * 2
    property real smoothHeight: rawTargetHeight
    readonly property real currentWidth: targetWidth * (0.52 + 0.48 * morphProgress)
    readonly property real currentHeight: smoothHeight * morphProgress

    Behavior on smoothHeight {
        enabled: root.morphProgress > 0.95
        NumberAnimation {
            duration: Theme.animNormal
            easing.type: Easing.OutCubic
        }
    }

    visible: animatingOrOpen
    width: targetWidth + Theme.filletRadius * 2
    height: Math.max(1, currentHeight)

    SystemClock {
        id: dayClock
        precision: SystemClock.Hours
    }

    readonly property var today: dayClock.date
    readonly property int currentYear: today.getFullYear()
    readonly property int currentMonth: today.getMonth()
    readonly property int currentDay: today.getDate()

    readonly property var calendarCells: {
        const firstDay = new Date(currentYear, currentMonth, 1);
        const startOffset = (firstDay.getDay() + 6) % 7; // Monday = 0
        const daysInMonth = new Date(currentYear, currentMonth + 1, 0).getDate();
        const cells = [];
        for (let i = 0; i < startOffset; i++) cells.push(0);
        for (let d = 1; d <= daysInMonth; d++) cells.push(d);
        return cells;
    }

    function tabIcon(pageId: string): string {
        if (pageId === "overview") return "󰣇";
        if (pageId === "network") return NetworkState.icon;
        if (pageId === "bluetooth") return BluetoothState.icon !== "" ? BluetoothState.icon : "";
        if (pageId === "audio") return AudioState.icon;
        if (pageId === "power") return BatteryState.profileIcon;
        if (pageId === "docker") return "";
        return "󰚩";
    }

    function tabLabel(pageId: string): string {
        if (pageId === "overview") return "Home";
        if (pageId === "network") return "Wi-Fi";
        if (pageId === "bluetooth") return "BT";
        if (pageId === "audio") return "Sound";
        if (pageId === "power") return "Power";
        if (pageId === "docker") return "Docker";
        return "Agents";
    }

    function tabInactiveIconColor(pageId: string): color {
        if (pageId === "network")
            return NetworkState.connected ? Theme.text : Theme.muted;
        if (pageId === "bluetooth")
            return BluetoothState.connectedCount > 0 ? Theme.accent : (BluetoothState.powered ? Theme.text : Theme.muted);
        if (pageId === "audio")
            return AudioState.muted ? Theme.muted : Theme.text;
        if (pageId === "power") {
            if (BatteryState.critical) return Theme.urgent;
            if (BatteryState.warning) return Theme.warning;
            if (BatteryState.charging) return Theme.green;
            return Theme.text;
        }
        if (pageId === "agents") {
            if (AgentUsageState.maxUsedPercent >= 90) return Theme.urgent;
            if (AgentUsageState.maxUsedPercent >= 75) return Theme.warning;
            return Theme.accent;
        }
        if (pageId === "docker") {
            if (!DockerState.available) return Theme.muted;
            if (DockerState.runningCount > 0) return Theme.green;
            if (DockerState.pausedCount > 0) return Theme.warning;
            return Theme.subtext;
        }
        return Theme.accent;
    }

    MorphSurface {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0
        width: root.currentWidth + Theme.filletRadius * 2
        height: Math.max(1, root.currentHeight)
        edge: "top"
        bodyWidth: root.currentWidth
        bodyHeight: root.currentHeight
        cornerRadius: Theme.radiusMorph
        filletRadius: Theme.filletRadius
        fillColor: Theme.barBg
        borderColor: Theme.morphBorder
    }

    FocusScope {
        id: dashboardScope
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0
        width: root.currentWidth
        height: root.currentHeight
        clip: true
        focus: root.isOpen

        Keys.onEscapePressed: {
            if (root.activePage === "network" && networkPanel.hasActivePrompt)
                networkPanel.closePasswordPrompt();
            else
                DrawerState.close();
        }

        Keys.onLeftPressed: event => {
            if (root.activePage === "network" && networkPanel.hasActivePrompt)
                return;
            root.stepPage(-1);
            event.accepted = true;
        }

        Keys.onRightPressed: event => {
            if (root.activePage === "network" && networkPanel.hasActivePrompt)
                return;
            root.stepPage(1);
            event.accepted = true;
        }

        Keys.onPressed: event => {
            if (root.activePage === "network" && networkPanel.hasActivePrompt)
                return;
            if (event.key >= Qt.Key_1 && event.key <= Qt.Key_7) {
                root.activeIndex = event.key - Qt.Key_1;
                event.accepted = true;
            }
        }

        // Absorb clicks inside the drawer so the backdrop does not close it
        MouseArea {
            anchors.fill: parent
        }

        Column {
            id: contentCol
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: Theme.padLg
            }
            width: root.targetWidth - Theme.padLg * 2
            spacing: Theme.padMd
            opacity: Math.min(1, root.morphProgress * 1.45)

            // Paged navigation bar
            Rectangle {
                id: tabBar
                width: parent.width
                height: 48
                radius: Theme.radiusMd
                color: Theme.base

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.NoButton
                    onWheel: wheel => {
                        if (wheel.angleDelta.y > 0)
                            root.stepPage(-1);
                        else if (wheel.angleDelta.y < 0)
                            root.stepPage(1);
                    }
                }

                Row {
                    anchors {
                        fill: parent
                        margins: 4
                    }
                    spacing: 4

                    Repeater {
                        model: root.pageIds

                        Rectangle {
                            id: tabBtn
                            required property string modelData
                            required property int index

                            readonly property bool selected: root.activeIndex === index

                            width: (parent.width - 4 * (root.pageIds.length - 1)) / root.pageIds.length
                            height: parent.height
                            radius: Theme.radiusSm
                            color: selected
                                ? Theme.accent
                                : (tabMouse.containsMouse ? Theme.surface0 : "transparent")

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 1

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.tabIcon(tabBtn.modelData)
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.iconSm
                                    color: tabBtn.selected
                                        ? Theme.accentText
                                        : root.tabInactiveIconColor(tabBtn.modelData)
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.tabLabel(tabBtn.modelData)
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    font.bold: tabBtn.selected
                                    color: tabBtn.selected ? Theme.accentText : Theme.subtext
                                }
                            }

                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.activeIndex = tabBtn.index
                            }
                        }
                    }
                }
            }

            // Page 0: Overview
            Column {
                id: overviewPage
                visible: root.activePage === "overview"
                width: parent.width
                spacing: Theme.padMd

                // Header row
                Row {
                    width: parent.width
                    spacing: Theme.padSm

                    Text {
                        text: Qt.formatDateTime(root.today, "dddd, dd MMM yyyy")
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontLg
                        font.bold: true
                        color: Theme.text
                    }
                }

                // Quick toggles grid (2x2 Caelestia pill tiles)
                Grid {
                    width: parent.width
                    columns: 2
                    spacing: Theme.padSm

                    // Wi-Fi tile
                    Rectangle {
                        width: (parent.width - Theme.padSm) / 2
                        height: 48
                        radius: Theme.radiusMd
                        color: NetworkState.wifiEnabled ? Theme.accent : Theme.surface0

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton)
                                    root.selectPage("network");
                                else
                                    NetworkState.toggleWifi();
                            }
                        }

                        Row {
                            anchors {
                                left: parent.left
                                right: wifiDetailBtn.left
                                verticalCenter: parent.verticalCenter
                                leftMargin: Theme.padMd
                                rightMargin: Theme.padXs
                            }
                            spacing: Theme.padSm

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: NetworkState.icon
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.iconMd
                                color: NetworkState.wifiEnabled ? Theme.accentText : Theme.text
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 28

                                Text {
                                    text: "Wi-Fi"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSm
                                    font.bold: true
                                    color: NetworkState.wifiEnabled ? Theme.accentText : Theme.text
                                }

                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: NetworkState.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    color: NetworkState.wifiEnabled ? Theme.accentText : Theme.subtext
                                }
                            }
                        }

                        Rectangle {
                            id: wifiDetailBtn
                            anchors {
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                                rightMargin: 6
                            }
                            width: 24
                            height: 28
                            radius: Theme.radiusSm
                            color: wifiDetailMouse.containsMouse
                                ? (NetworkState.wifiEnabled ? "#2611111b" : Theme.surface1)
                                : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "›"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontLg
                                font.bold: true
                                color: NetworkState.wifiEnabled ? Theme.accentText : Theme.subtext
                            }

                            MouseArea {
                                id: wifiDetailMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectPage("network")
                            }
                        }
                    }

                    // Bluetooth tile
                    Rectangle {
                        width: (parent.width - Theme.padSm) / 2
                        height: 48
                        radius: Theme.radiusMd
                        color: BluetoothState.powered ? Theme.accent : Theme.surface0

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton)
                                    root.selectPage("bluetooth");
                                else
                                    BluetoothState.togglePower();
                            }
                        }

                        Row {
                            anchors {
                                left: parent.left
                                right: btDetailBtn.left
                                verticalCenter: parent.verticalCenter
                                leftMargin: Theme.padMd
                                rightMargin: Theme.padXs
                            }
                            spacing: Theme.padSm

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: BluetoothState.icon !== "" ? BluetoothState.icon : ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.iconMd
                                color: BluetoothState.powered ? Theme.accentText : Theme.text
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 28

                                Text {
                                    text: "Bluetooth"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSm
                                    font.bold: true
                                    color: BluetoothState.powered ? Theme.accentText : Theme.text
                                }

                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: BluetoothState.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    color: BluetoothState.powered ? Theme.accentText : Theme.subtext
                                }
                            }
                        }

                        Rectangle {
                            id: btDetailBtn
                            anchors {
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                                rightMargin: 6
                            }
                            width: 24
                            height: 28
                            radius: Theme.radiusSm
                            color: btDetailMouse.containsMouse
                                ? (BluetoothState.powered ? "#2611111b" : Theme.surface1)
                                : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "›"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontLg
                                font.bold: true
                                color: BluetoothState.powered ? Theme.accentText : Theme.subtext
                            }

                            MouseArea {
                                id: btDetailMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectPage("bluetooth")
                            }
                        }
                    }

                    // Power profile tile
                    Rectangle {
                        width: (parent.width - Theme.padSm) / 2
                        height: 48
                        radius: Theme.radiusMd
                        color: Theme.surface0

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton)
                                    root.selectPage("power");
                                else
                                    BatteryState.cycleProfile();
                            }
                        }

                        Row {
                            anchors {
                                left: parent.left
                                right: powerDetailBtn.left
                                verticalCenter: parent.verticalCenter
                                leftMargin: Theme.padMd
                                rightMargin: Theme.padXs
                            }
                            spacing: Theme.padSm

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: BatteryState.profileIcon
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.iconMd
                                color: Theme.accent
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 28

                                Text {
                                    text: "Power"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSm
                                    font.bold: true
                                    color: Theme.text
                                }

                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: BatteryState.profileLabel
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    color: Theme.subtext
                                }
                            }
                        }

                        Rectangle {
                            id: powerDetailBtn
                            anchors {
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                                rightMargin: 6
                            }
                            width: 24
                            height: 28
                            radius: Theme.radiusSm
                            color: powerDetailMouse.containsMouse ? Theme.surface1 : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "›"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontLg
                                font.bold: true
                                color: Theme.subtext
                            }

                            MouseArea {
                                id: powerDetailMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectPage("power")
                            }
                        }
                    }

                    // Audio tile
                    Rectangle {
                        width: (parent.width - Theme.padSm) / 2
                        height: 48
                        radius: Theme.radiusMd
                        color: AudioState.muted ? Theme.surface0 : Theme.surface1

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton)
                                    root.selectPage("audio");
                                else
                                    AudioState.toggleMute();
                            }
                        }

                        Row {
                            anchors {
                                left: parent.left
                                right: audioDetailBtn.left
                                verticalCenter: parent.verticalCenter
                                leftMargin: Theme.padMd
                                rightMargin: Theme.padXs
                            }
                            spacing: Theme.padSm

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: AudioState.icon
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.iconMd
                                color: AudioState.muted ? Theme.muted : Theme.accent
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 28

                                Text {
                                    text: "Audio"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSm
                                    font.bold: true
                                    color: Theme.text
                                }

                                Text {
                                    text: AudioState.muted ? "Muted" : (AudioState.percent + "%")
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    color: Theme.subtext
                                }
                            }
                        }

                        Rectangle {
                            id: audioDetailBtn
                            anchors {
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                                rightMargin: 6
                            }
                            width: 24
                            height: 28
                            radius: Theme.radiusSm
                            color: audioDetailMouse.containsMouse ? Theme.surface2 : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "›"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontLg
                                font.bold: true
                                color: Theme.subtext
                            }

                            MouseArea {
                                id: audioDetailMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectPage("audio")
                            }
                        }
                    }
                }

                // Agents quick summary row
                Rectangle {
                    width: parent.width
                    height: 40
                    radius: Theme.radiusMd
                    color: agentsCardMouse.containsMouse ? Theme.surface1 : Theme.surface0

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    Row {
                        anchors {
                            left: parent.left
                            verticalCenter: parent.verticalCenter
                            leftMargin: Theme.padMd
                        }
                        spacing: Theme.padSm

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰚩"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.iconMd
                            color: AgentUsageState.maxUsedPercent >= 90
                                ? Theme.urgent
                                : (AgentUsageState.maxUsedPercent >= 75 ? Theme.warning : Theme.accent)
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Agents"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSm
                            font.bold: true
                            color: Theme.text
                        }
                    }

                    Row {
                        anchors {
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                            rightMargin: Theme.padMd
                        }
                        spacing: Theme.padSm

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: AgentUsageState.loading
                                ? "Refreshing..."
                                : ("Peak " + AgentUsageState.maxUsedPercent + "%")
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: AgentUsageState.maxUsedPercent >= 90
                                ? Theme.urgent
                                : (AgentUsageState.maxUsedPercent >= 75 ? Theme.warning : Theme.subtext)
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "›"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontLg
                            font.bold: true
                            color: Theme.subtext
                        }
                    }

                    MouseArea {
                        id: agentsCardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectPage("agents")
                    }
                }

                // Volume slider
                Rectangle {
                    width: parent.width
                    height: 36
                    radius: Theme.radiusPill
                    color: Theme.base

                    Row {
                        anchors {
                            fill: parent
                            leftMargin: Theme.padMd
                            rightMargin: Theme.padMd
                        }
                        spacing: Theme.padSm

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: AudioState.icon
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.iconSm
                            color: Theme.accent
                        }

                        Item {
                            id: volTrack
                            width: parent.width - 68
                            height: parent.height

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 8
                                radius: Theme.radiusPill
                                color: Theme.surface0

                                Rectangle {
                                    width: Math.max(0, Math.min(parent.width, parent.width * Math.min(1.0, AudioState.volume)))
                                    height: parent.height
                                    radius: Theme.radiusPill
                                    color: Theme.accent
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onPressed: mouse => AudioState.setVolume(mouse.x / width)
                                onPositionChanged: mouse => {
                                    if (pressed) AudioState.setVolume(mouse.x / width);
                                }
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 34
                            horizontalAlignment: Text.AlignRight
                            text: AudioState.percent + "%"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: Theme.subtext
                        }
                    }
                }

                // Brightness slider
                Rectangle {
                    visible: BrightnessState.available
                    width: parent.width
                    height: 36
                    radius: Theme.radiusPill
                    color: Theme.base

                    Row {
                        anchors {
                            fill: parent
                            leftMargin: Theme.padMd
                            rightMargin: Theme.padMd
                        }
                        spacing: Theme.padSm

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: BrightnessState.icon
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.iconSm
                            color: Theme.warning
                        }

                        Item {
                            width: parent.width - 68
                            height: parent.height

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 8
                                radius: Theme.radiusPill
                                color: Theme.surface0

                                Rectangle {
                                    width: Math.max(0, Math.min(parent.width, parent.width * (BrightnessState.percent / 100.0)))
                                    height: parent.height
                                    radius: Theme.radiusPill
                                    color: Theme.warning
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onPressed: mouse => BrightnessState.setPercent(Math.round((mouse.x / width) * 100), false)
                                onPositionChanged: mouse => {
                                    if (pressed) BrightnessState.setPercent(Math.round((mouse.x / width) * 100), false);
                                }
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 34
                            horizontalAlignment: Text.AlignRight
                            text: BrightnessState.percent + "%"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: Theme.subtext
                        }
                    }
                }

                // System stats bar
                Rectangle {
                    width: parent.width
                    height: 36
                    radius: Theme.radiusMd
                    color: Theme.base

                    Row {
                        anchors.centerIn: parent
                        spacing: Theme.padLg

                        Text {
                            text: "󰍛 CPU " + SystemMetricsState.cpuPercent + "%"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSm
                            color: Theme.text
                        }

                        Text {
                            text: "󰘚 RAM " + SystemMetricsState.memUsedGb + "/" + SystemMetricsState.memTotalGb + "G"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSm
                            color: Theme.text
                        }

                        Text {
                            visible: BatteryState.present
                            text: BatteryState.icon + " " + BatteryState.percent + "%"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSm
                            color: BatteryState.critical ? Theme.urgent : (BatteryState.warning ? Theme.warning : Theme.green)
                        }
                    }
                }

                // Compact calendar
                Rectangle {
                    width: parent.width
                    height: calCol.implicitHeight + Theme.padMd * 2
                    radius: Theme.radiusMd
                    color: Theme.base

                    Column {
                        id: calCol
                        anchors {
                            left: parent.left
                            right: parent.right
                            top: parent.top
                            margins: Theme.padMd
                        }
                        spacing: 6

                        Grid {
                            width: parent.width
                            columns: 7

                            Repeater {
                                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                                Text {
                                    required property string modelData
                                    width: parent.width / 7
                                    horizontalAlignment: Text.AlignHCenter
                                    text: modelData
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    color: Theme.muted
                                }
                            }
                        }

                        Grid {
                            width: parent.width
                            columns: 7
                            rowSpacing: 4

                            Repeater {
                                model: root.calendarCells

                                Item {
                                    required property int modelData
                                    width: parent.width / 7
                                    height: 24

                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: 24
                                        height: 24
                                        radius: Theme.radiusPill
                                        color: modelData === root.currentDay ? Theme.accent : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            visible: modelData > 0
                                            text: modelData
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontXs
                                            font.bold: modelData === root.currentDay
                                            color: modelData === root.currentDay ? Theme.accentText : Theme.text
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Page 1: Network details
            NetworkPanel {
                id: networkPanel
                visible: root.activePage === "network"
                active: root.isOpen && root.activePage === "network"
                width: parent.width
                onFocusRequested: dashboardScope.forceActiveFocus()
            }

            // Page 2: Bluetooth details
            BluetoothPanel {
                id: bluetoothPanel
                visible: root.activePage === "bluetooth"
                active: root.isOpen && root.activePage === "bluetooth"
                width: parent.width
            }

            // Page 3: Audio details
            AudioPanel {
                id: audioPanel
                visible: root.activePage === "audio"
                active: root.isOpen && root.activePage === "audio"
                width: parent.width
            }

            // Page 4: Power details
            PowerPanel {
                id: powerPanel
                visible: root.activePage === "power"
                active: root.isOpen && root.activePage === "power"
                width: parent.width
            }

            // Page 5: Agent usage details
            AgentUsagePanel {
                id: agentUsagePanel
                visible: root.activePage === "agents"
                active: root.isOpen && root.activePage === "agents"
                width: parent.width
            }

            // Page 6: Docker containers
            DockerPanel {
                id: dockerPanel
                visible: root.activePage === "docker"
                active: root.isOpen && root.activePage === "docker"
                width: parent.width
            }
        }
    }
}

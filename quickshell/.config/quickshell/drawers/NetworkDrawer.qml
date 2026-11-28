import QtQuick
import Quickshell
import "../theme"
import "../state"
import "../components"

Item {
    id: root

    readonly property bool isOpen: DrawerState.networkOpen
    property real morphProgress: isOpen ? 1 : 0
    readonly property bool animatingOrOpen: isOpen || morphProgress > 0.005

    property string promptSsid: ""
    property bool showPassword: false

    readonly property var ethernetDevices: {
        const list = NetworkState.devices || [];
        const out = [];
        for (let i = 0; i < list.length; i++) {
            if (list[i].type === "ethernet")
                out.push(list[i]);
        }
        return out;
    }

    function openPasswordPrompt(ssidName: string): void {
        if (promptSsid === ssidName) {
            promptSsid = "";
            drawerScope.forceActiveFocus();
            return;
        }
        showPassword = false;
        promptSsid = ssidName;
    }

    function closePasswordPrompt(): void {
        promptSsid = "";
        showPassword = false;
        drawerScope.forceActiveFocus();
    }

    onIsOpenChanged: {
        if (isOpen) {
            promptSsid = "";
            showPassword = false;
            NetworkState.clearError();
            NetworkState.refreshDetails(true);
            drawerScope.forceActiveFocus();
        } else {
            promptSsid = "";
            showPassword = false;
        }
    }

    Behavior on morphProgress {
        NumberAnimation {
            duration: root.isOpen ? Theme.animMorph : Theme.animMorphClose
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.morphCurve
        }
    }

    readonly property real targetWidth: 388
    readonly property real targetHeight: contentCol.implicitHeight + Theme.padLg * 2
    readonly property real currentWidth: targetWidth * (0.52 + 0.48 * morphProgress)
    readonly property real currentHeight: targetHeight * morphProgress

    visible: animatingOrOpen
    width: targetWidth + Theme.filletRadius * 2
    height: Math.max(1, currentHeight)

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
        fillColor: Theme.mantle
        borderColor: Theme.morphBorder
    }

    FocusScope {
        id: drawerScope
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0
        width: root.currentWidth
        height: root.currentHeight
        clip: true
        focus: root.isOpen

        Keys.onEscapePressed: {
            if (root.promptSsid !== "")
                root.closePasswordPrompt();
            else
                DrawerState.close();
        }

        // Absorb clicks inside the drawer so the backdrop doesn't close it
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

            // Header row
            Item {
                width: parent.width
                height: 28

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.padSm

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: NetworkState.icon
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconMd
                        color: NetworkState.connected ? Theme.accent : Theme.muted
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Network"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontLg
                        font.bold: true
                        color: Theme.text
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.padSm

                    // Wi-Fi power toggle switch
                    Rectangle {
                        width: 42
                        height: 24
                        radius: Theme.radiusPill
                        anchors.verticalCenter: parent.verticalCenter
                        color: NetworkState.wifiEnabled ? Theme.accent : Theme.surface0

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        Rectangle {
                            width: 18
                            height: 18
                            radius: Theme.radiusPill
                            anchors.verticalCenter: parent.verticalCenter
                            x: NetworkState.wifiEnabled ? parent.width - width - 3 : 3
                            color: NetworkState.wifiEnabled ? Theme.accentText : Theme.subtext

                            Behavior on x {
                                NumberAnimation { duration: Theme.animFast; easing.type: Easing.OutCubic }
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NetworkState.toggleWifi()
                        }
                    }

                    // Rescan button
                    Rectangle {
                        width: 26
                        height: 26
                        radius: Theme.radiusPill
                        anchors.verticalCenter: parent.verticalCenter
                        color: rescanMouse.containsMouse && NetworkState.wifiEnabled
                            ? Theme.surface1
                            : Theme.surface0
                        opacity: NetworkState.wifiEnabled ? 1 : 0.45

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "󰑐"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.iconSm
                            color: NetworkState.scanning ? Theme.accent : Theme.text
                        }

                        MouseArea {
                            id: rescanMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: NetworkState.wifiEnabled && !NetworkState.scanning
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NetworkState.rescan()
                        }
                    }

                    // Advanced nmtui fallback button
                    Rectangle {
                        width: 26
                        height: 26
                        radius: Theme.radiusPill
                        anchors.verticalCenter: parent.verticalCenter
                        color: tuiMouse.containsMouse ? Theme.surface1 : Theme.surface0

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "󰆍"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.iconSm
                            color: Theme.subtext
                        }

                        MouseArea {
                            id: tuiMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                DrawerState.close();
                                NetworkState.openTui();
                            }
                        }
                    }
                }
            }

            // Error banner
            Rectangle {
                visible: NetworkState.errorMessage !== ""
                width: parent.width
                implicitHeight: errRow.implicitHeight + Theme.padSm * 2
                radius: Theme.radiusSm
                color: "#28f38ba8"
                border.width: 1
                border.color: Theme.urgent

                Item {
                    id: errRow
                    anchors {
                        left: parent.left
                        right: parent.right
                        verticalCenter: parent.verticalCenter
                        leftMargin: Theme.padSm
                        rightMargin: Theme.padSm
                    }
                    implicitHeight: Math.max(errText.implicitHeight, 20)

                    Text {
                        id: errText
                        anchors {
                            left: parent.left
                            right: errDismiss.left
                            rightMargin: Theme.padSm
                            verticalCenter: parent.verticalCenter
                        }
                        text: NetworkState.errorMessage
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.urgent
                        wrapMode: Text.Wrap
                    }

                    Text {
                        id: errDismiss
                        anchors {
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                        }
                        text: "󰅖"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSm
                        color: Theme.urgent

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NetworkState.clearError()
                        }
                    }
                }
            }

            // Transient status notice
            Rectangle {
                visible: NetworkState.errorMessage === "" && NetworkState.statusNotice !== ""
                width: parent.width
                height: 28
                radius: Theme.radiusSm
                color: "#22a6e3a1"
                border.width: 1
                border.color: "#55a6e3a1"

                Text {
                    anchors.centerIn: parent
                    width: parent.width - Theme.padMd * 2
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: NetworkState.statusNotice
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    color: Theme.green
                }
            }

            // Active connection card
            Rectangle {
                visible: NetworkState.connected
                width: parent.width
                implicitHeight: activeCol.implicitHeight + Theme.padMd * 2
                radius: Theme.radiusMd
                color: Theme.base
                border.width: 1
                border.color: Theme.surface0

                Column {
                    id: activeCol
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Theme.padMd
                    }
                    spacing: Theme.padSm

                    Item {
                        width: parent.width
                        height: 36

                        Row {
                            anchors.left: parent.left
                            anchors.right: activeDisconnectBtn.left
                            anchors.rightMargin: Theme.padSm
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Theme.padSm

                            Rectangle {
                                width: 32
                                height: 32
                                radius: Theme.radiusSm
                                anchors.verticalCenter: parent.verticalCenter
                                color: "#2289b4fa"

                                Text {
                                    anchors.centerIn: parent
                                    text: NetworkState.icon
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.iconMd
                                    color: Theme.accent
                                }
                            }

                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 42
                                spacing: 2

                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: NetworkState.label
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontMd
                                    font.bold: true
                                    color: Theme.text
                                }

                                Text {
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: {
                                        const parts = [];
                                        if (NetworkState.activeDevice) parts.push(NetworkState.activeDevice);
                                        if (NetworkState.connectionType === "wifi") {
                                            if (NetworkState.activeBand) parts.push(NetworkState.activeBand);
                                            if (NetworkState.activeSignal > 0) parts.push(NetworkState.activeSignal + "%");
                                            if (NetworkState.activeSecurity) parts.push(NetworkState.activeSecurity);
                                        } else {
                                            parts.push("Ethernet");
                                        }
                                        return parts.join(" · ");
                                    }
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    color: Theme.subtext
                                }
                            }
                        }

                        Rectangle {
                            id: activeDisconnectBtn
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: discLabel.implicitWidth + Theme.padMd * 2
                            height: 26
                            radius: Theme.radiusSm
                            color: discMouse.containsMouse ? Theme.surface1 : Theme.surface0

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            Text {
                                id: discLabel
                                anchors.centerIn: parent
                                text: NetworkState.busyTarget === NetworkState.activeDevice ? "..." : "Disconnect"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontXs
                                color: Theme.urgent
                            }

                            MouseArea {
                                id: discMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NetworkState.disconnectDevice(NetworkState.activeDevice)
                            }
                        }
                    }

                    // IP / Gateway / DNS strip
                    Rectangle {
                        visible: NetworkState.ipAddress !== ""
                        width: parent.width
                        height: 1
                        color: Theme.surface0
                    }

                    Row {
                        visible: NetworkState.ipAddress !== ""
                        width: parent.width
                        spacing: Theme.padMd

                        Text {
                            text: "IP " + NetworkState.ipAddress.split("/")[0]
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: ipCopyMouse.containsMouse ? Theme.accent : Theme.subtext

                            MouseArea {
                                id: ipCopyMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NetworkState.copyText(NetworkState.ipAddress.split("/")[0])
                            }
                        }

                        Text {
                            visible: NetworkState.gateway !== ""
                            text: "GW " + NetworkState.gateway
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: Theme.muted
                        }

                        Text {
                            visible: NetworkState.dns !== "" && NetworkState.dns !== NetworkState.gateway
                            text: "DNS " + NetworkState.dns
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: Theme.muted
                        }
                    }
                }
            }

            // Ethernet interfaces card (shown when a wired adapter is present and disconnected/available)
            Rectangle {
                visible: {
                    for (let i = 0; i < root.ethernetDevices.length; i++) {
                        if (!root.ethernetDevices[i].connected) return true;
                    }
                    return false;
                }
                width: parent.width
                implicitHeight: ethCol.implicitHeight + Theme.padSm * 2
                radius: Theme.radiusMd
                color: Theme.base
                border.width: 1
                border.color: Theme.surface0

                Column {
                    id: ethCol
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Theme.padSm
                    }
                    spacing: Theme.padXs

                    Repeater {
                        model: root.ethernetDevices

                        Item {
                            required property var modelData
                            visible: !modelData.connected
                            width: parent.width
                            height: visible ? 32 : 0

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: Theme.padXs
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.padSm

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "󰀂"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.iconSm
                                    color: Theme.muted
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.device + " · " + modelData.state
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSm
                                    color: Theme.subtext
                                }
                            }

                            Rectangle {
                                visible: modelData.state === "disconnected"
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                width: ethConnText.implicitWidth + Theme.padMd * 2
                                height: 24
                                radius: Theme.radiusSm
                                color: ethConnMouse.containsMouse ? Theme.surface1 : Theme.surface0

                                Text {
                                    id: ethConnText
                                    anchors.centerIn: parent
                                    text: NetworkState.busyTarget === modelData.device ? "..." : "Connect"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    color: Theme.accent
                                }

                                MouseArea {
                                    id: ethConnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: NetworkState.connectDevice(modelData.device)
                                }
                            }
                        }
                    }
                }
            }

            // VPN / WireGuard profiles card
            Rectangle {
                visible: (NetworkState.vpnConnections || []).length > 0
                width: parent.width
                implicitHeight: vpnCol.implicitHeight + Theme.padMd * 2
                radius: Theme.radiusMd
                color: Theme.base
                border.width: 1
                border.color: Theme.surface0

                Column {
                    id: vpnCol
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Theme.padMd
                    }
                    spacing: Theme.padSm

                    Text {
                        text: "VPN"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        font.bold: true
                        color: Theme.muted
                    }

                    Repeater {
                        model: NetworkState.vpnConnections

                        Rectangle {
                            required property var modelData
                            width: parent.width
                            height: 34
                            radius: Theme.radiusSm
                            color: vpnMouse.containsMouse ? Theme.surface0 : "transparent"

                            Row {
                                anchors.left: parent.left
                                anchors.leftMargin: Theme.padSm
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.padSm

                                Rectangle {
                                    width: 7
                                    height: 7
                                    radius: Theme.radiusPill
                                    anchors.verticalCenter: parent.verticalCenter
                                    color: modelData.active ? Theme.green : Theme.surface2
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.name
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSm
                                    color: modelData.active ? Theme.text : Theme.subtext
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.type
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    color: Theme.muted
                                }
                            }

                            Text {
                                anchors.right: parent.right
                                anchors.rightMargin: Theme.padSm
                                anchors.verticalCenter: parent.verticalCenter
                                text: NetworkState.busyTarget === modelData.name
                                    ? "..."
                                    : (modelData.active ? "On" : "Off")
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontXs
                                color: modelData.active ? Theme.green : Theme.muted
                            }

                            MouseArea {
                                id: vpnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: NetworkState.toggleVpn(modelData.name, modelData.active)
                            }
                        }
                    }
                }
            }

            // Wi-Fi off empty state
            Rectangle {
                visible: !NetworkState.wifiEnabled
                width: parent.width
                implicitHeight: offCol.implicitHeight + Theme.padLg * 2
                radius: Theme.radiusMd
                color: Theme.base
                border.width: 1
                border.color: Theme.surface0

                Column {
                    id: offCol
                    anchors.centerIn: parent
                    spacing: Theme.padSm

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "󰤮"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconLg
                        color: Theme.muted
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Wi-Fi is turned off"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSm
                        color: Theme.subtext
                    }

                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: turnOnText.implicitWidth + Theme.padLg * 2
                        height: 28
                        radius: Theme.radiusPill
                        color: turnOnMouse.containsMouse ? Theme.lavender : Theme.accent

                        Text {
                            id: turnOnText
                            anchors.centerIn: parent
                            text: "Turn On Wi-Fi"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            font.bold: true
                            color: Theme.accentText
                        }

                        MouseArea {
                            id: turnOnMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NetworkState.toggleWifi()
                        }
                    }
                }
            }

            // Wi-Fi networks list card
            Rectangle {
                visible: NetworkState.wifiEnabled
                width: parent.width
                implicitHeight: wifiSectionCol.implicitHeight + Theme.padMd * 2
                radius: Theme.radiusMd
                color: Theme.base
                border.width: 1
                border.color: Theme.surface0

                Column {
                    id: wifiSectionCol
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: Theme.padMd
                    }
                    spacing: Theme.padSm

                    Item {
                        width: parent.width
                        height: 18

                        Text {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Wi-Fi Networks (" + (NetworkState.networks ? NetworkState.networks.length : 0) + ")"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            font.bold: true
                            color: Theme.muted
                        }

                        Text {
                            visible: NetworkState.scanning
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Scanning..."
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: Theme.accent
                        }
                    }

                    Text {
                        visible: !NetworkState.networks || NetworkState.networks.length === 0
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        topPadding: Theme.padMd
                        bottomPadding: Theme.padMd
                        text: NetworkState.scanning ? "Searching for networks..." : "No Wi-Fi networks found"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSm
                        color: Theme.muted
                    }

                    Flickable {
                        visible: NetworkState.networks && NetworkState.networks.length > 0
                        width: parent.width
                        height: Math.min(wifiListCol.implicitHeight, 290)
                        contentWidth: width
                        contentHeight: wifiListCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: wifiListCol
                            width: parent.width
                            spacing: 4

                            Repeater {
                                model: NetworkState.networks

                                Column {
                                    id: netDelegate
                                    required property var modelData
                                    readonly property bool isPrompting: root.promptSsid === modelData.ssid
                                    readonly property bool isBusy: NetworkState.busyTarget === modelData.ssid

                                    width: parent.width
                                    spacing: 4

                                    Rectangle {
                                        width: parent.width
                                        height: 38
                                        radius: Theme.radiusSm
                                        color: modelData.active
                                            ? "#2089b4fa"
                                            : (netDelegate.isPrompting
                                                ? Theme.surface0
                                                : (netRowMouse.containsMouse ? Theme.surface0 : "transparent"))
                                        border.width: modelData.active ? 1 : 0
                                        border.color: "#5589b4fa"

                                        Behavior on color {
                                            ColorAnimation { duration: Theme.animFast }
                                        }

                                        MouseArea {
                                            id: netRowMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: {
                                                if (modelData.active)
                                                    return;
                                                if (modelData.saved || !modelData.secured) {
                                                    root.promptSsid = "";
                                                    NetworkState.connectWifi(modelData.ssid, "", modelData.saved);
                                                } else {
                                                    root.openPasswordPrompt(modelData.ssid);
                                                }
                                            }
                                        }

                                        Row {
                                            anchors {
                                                left: parent.left
                                                right: rightMeta.left
                                                leftMargin: Theme.padSm
                                                rightMargin: Theme.padSm
                                                verticalCenter: parent.verticalCenter
                                            }
                                            spacing: Theme.padSm

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: NetworkState.signalIcon(modelData.signal)
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Theme.iconSm
                                                color: modelData.active
                                                    ? Theme.accent
                                                    : (modelData.signal >= 60 ? Theme.text : Theme.subtext)
                                            }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: Math.min(implicitWidth, parent.width - 68)
                                                elide: Text.ElideRight
                                                text: modelData.ssid
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Theme.fontSm
                                                font.bold: modelData.active
                                                color: modelData.active ? Theme.accent : Theme.text
                                            }

                                            Rectangle {
                                                visible: modelData.band !== ""
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: bandTxt.implicitWidth + 8
                                                height: 16
                                                radius: 4
                                                color: Theme.surface0

                                                Text {
                                                    id: bandTxt
                                                    anchors.centerIn: parent
                                                    text: modelData.band
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 9
                                                    color: Theme.muted
                                                }
                                            }
                                        }

                                        Row {
                                            id: rightMeta
                                            anchors {
                                                right: parent.right
                                                rightMargin: Theme.padSm
                                                verticalCenter: parent.verticalCenter
                                            }
                                            spacing: 6

                                            Text {
                                                visible: modelData.saved && !modelData.active && !netDelegate.isBusy
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "Saved"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Theme.fontXs
                                                color: Theme.green
                                            }

                                            Text {
                                                visible: modelData.secured && !modelData.active
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "󰌾"
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Theme.fontXs
                                                color: Theme.muted
                                            }

                                            Text {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: netDelegate.isBusy
                                                    ? "..."
                                                    : (modelData.active ? "󰄬" : modelData.signal + "%")
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Theme.fontXs
                                                color: modelData.active ? Theme.green : Theme.muted
                                            }

                                            // Forget saved network button
                                            Rectangle {
                                                visible: modelData.saved
                                                width: 22
                                                height: 22
                                                radius: Theme.radiusPill
                                                anchors.verticalCenter: parent.verticalCenter
                                                color: forgetMouse.containsMouse ? Theme.surface1 : "transparent"

                                                Text {
                                                    anchors.centerIn: parent
                                                    text: "󰆴"
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: Theme.fontSm
                                                    color: forgetMouse.containsMouse ? Theme.urgent : Theme.muted
                                                }

                                                MouseArea {
                                                    id: forgetMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: NetworkState.forgetNetwork(modelData.ssid)
                                                }
                                            }
                                        }
                                    }

                                    // Inline password prompt for secured unsaved networks
                                    Rectangle {
                                        visible: netDelegate.isPrompting
                                        width: parent.width
                                        height: visible ? 76 : 0
                                        radius: Theme.radiusSm
                                        color: Theme.mantle
                                        border.width: 1
                                        border.color: Theme.surface1

                                        Column {
                                            anchors {
                                                fill: parent
                                                margins: Theme.padSm
                                            }
                                            spacing: Theme.padSm

                                            Rectangle {
                                                width: parent.width
                                                height: 28
                                                radius: 6
                                                color: Theme.base
                                                border.width: 1
                                                border.color: pwInput.activeFocus ? Theme.accent : Theme.surface1

                                                TextInput {
                                                    id: pwInput
                                                    anchors {
                                                        left: parent.left
                                                        right: eyeBtn.left
                                                        leftMargin: Theme.padSm
                                                        rightMargin: Theme.padXs
                                                        verticalCenter: parent.verticalCenter
                                                    }
                                                    color: Theme.text
                                                    selectionColor: Theme.accent
                                                    selectedTextColor: Theme.accentText
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: Theme.fontSm
                                                    echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                                                    clip: true

                                                    onVisibleChanged: {
                                                        if (visible) {
                                                            text = "";
                                                            forceActiveFocus();
                                                        }
                                                    }

                                                    Keys.onEscapePressed: root.closePasswordPrompt()
                                                    onAccepted: {
                                                        if (text.length > 0) {
                                                            const pw = text;
                                                            root.closePasswordPrompt();
                                                            NetworkState.connectWifi(modelData.ssid, pw, false);
                                                        }
                                                    }

                                                    Text {
                                                        anchors.fill: parent
                                                        verticalAlignment: Text.AlignVCenter
                                                        text: "Password for " + modelData.ssid
                                                        font: pwInput.font
                                                        color: Theme.muted
                                                        visible: pwInput.text.length === 0
                                                        elide: Text.ElideRight
                                                    }
                                                }

                                                Item {
                                                    id: eyeBtn
                                                    anchors {
                                                        right: parent.right
                                                        rightMargin: Theme.padXs
                                                        verticalCenter: parent.verticalCenter
                                                    }
                                                    width: 22
                                                    height: 22

                                                    Text {
                                                        anchors.centerIn: parent
                                                        text: root.showPassword ? "󰈉" : "󰈈"
                                                        font.family: Theme.fontFamily
                                                        font.pixelSize: Theme.fontSm
                                                        color: Theme.subtext
                                                    }

                                                    MouseArea {
                                                        anchors.fill: parent
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.showPassword = !root.showPassword
                                                    }
                                                }
                                            }

                                            Row {
                                                anchors.right: parent.right
                                                spacing: Theme.padSm

                                                Rectangle {
                                                    width: cancelLbl.implicitWidth + Theme.padMd * 2
                                                    height: 24
                                                    radius: 6
                                                    color: cancelMouse.containsMouse ? Theme.surface1 : Theme.surface0

                                                    Text {
                                                        id: cancelLbl
                                                        anchors.centerIn: parent
                                                        text: "Cancel"
                                                        font.family: Theme.fontFamily
                                                        font.pixelSize: Theme.fontXs
                                                        color: Theme.subtext
                                                    }

                                                    MouseArea {
                                                        id: cancelMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: root.closePasswordPrompt()
                                                    }
                                                }

                                                Rectangle {
                                                    width: joinLbl.implicitWidth + Theme.padMd * 2
                                                    height: 24
                                                    radius: 6
                                                    color: pwInput.text.length > 0
                                                        ? (joinMouse.containsMouse ? Theme.lavender : Theme.accent)
                                                        : Theme.surface0

                                                    Text {
                                                        id: joinLbl
                                                        anchors.centerIn: parent
                                                        text: "Connect"
                                                        font.family: Theme.fontFamily
                                                        font.pixelSize: Theme.fontXs
                                                        font.bold: true
                                                        color: pwInput.text.length > 0 ? Theme.accentText : Theme.muted
                                                    }

                                                    MouseArea {
                                                        id: joinMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        enabled: pwInput.text.length > 0
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            const pw = pwInput.text;
                                                            root.closePasswordPrompt();
                                                            NetworkState.connectWifi(modelData.ssid, pw, false);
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
                }
            }
        }
    }
}

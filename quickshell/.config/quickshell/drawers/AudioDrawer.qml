import QtQuick
import Quickshell
import "../theme"
import "../state"
import "../components"

Item {
    id: root

    readonly property bool isOpen: DrawerState.audioOpen
    property real morphProgress: isOpen ? 1 : 0
    readonly property bool animatingOrOpen: isOpen || morphProgress > 0.005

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

    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0
        width: root.currentWidth
        height: root.currentHeight
        clip: true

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
                        text: AudioState.icon
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconMd
                        color: AudioState.muted ? Theme.muted : Theme.accent
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Sound"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontLg
                        font.bold: true
                        color: Theme.text
                    }
                }

                // Quick mute toggle pill
                Rectangle {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: mutePillText.implicitWidth + Theme.padMd * 2
                    height: 24
                    radius: Theme.radiusPill
                    color: AudioState.muted
                        ? Theme.surface0
                        : (headerMuteMouse.containsMouse ? Theme.surface1 : Theme.surface0)

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    Text {
                        id: mutePillText
                        anchors.centerIn: parent
                        text: AudioState.muted ? "Muted" : (AudioState.percent + "%")
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        font.bold: true
                        color: AudioState.muted ? Theme.urgent : Theme.accent
                    }

                    MouseArea {
                        id: headerMuteMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: AudioState.toggleMute()
                    }
                }
            }

            // Output section
            Column {
                width: parent.width
                spacing: Theme.padXs

                Text {
                    text: "Output"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    font.bold: true
                    color: Theme.muted
                }

                // Master output volume slider
                Rectangle {
                    width: parent.width
                    height: 40
                    radius: Theme.radiusMd
                    color: Theme.base

                    Row {
                        anchors {
                            fill: parent
                            leftMargin: Theme.padSm
                            rightMargin: Theme.padMd
                        }
                        spacing: Theme.padSm

                        Rectangle {
                            width: 28
                            height: 28
                            radius: Theme.radiusPill
                            anchors.verticalCenter: parent.verticalCenter
                            color: outMuteMouse.containsMouse ? Theme.surface0 : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: AudioState.icon
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.iconSm
                                color: AudioState.muted ? Theme.muted : Theme.accent
                            }

                            MouseArea {
                                id: outMuteMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: AudioState.toggleMute()
                            }
                        }

                        Item {
                            width: parent.width - 78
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
                                    color: AudioState.muted ? Theme.surface2 : Theme.accent
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onPressed: mouse => AudioState.setVolume(Math.max(0, Math.min(1, mouse.x / width)))
                                onPositionChanged: mouse => {
                                    if (pressed)
                                        AudioState.setVolume(Math.max(0, Math.min(1, mouse.x / width)));
                                }
                                onWheel: wheel => {
                                    if (wheel.angleDelta.y > 0)
                                        AudioState.stepVolume(0.05);
                                    else if (wheel.angleDelta.y < 0)
                                        AudioState.stepVolume(-0.05);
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
                            color: AudioState.muted ? Theme.muted : Theme.subtext
                        }
                    }
                }

                // Output device selector
                Repeater {
                    model: AudioState.sinks

                    Rectangle {
                        required property var modelData
                        readonly property bool isDefault: AudioState.sink !== null
                            && AudioState.sink !== undefined
                            && AudioState.sink.id === modelData.id

                        width: contentCol.width
                        height: 36
                        radius: Theme.radiusMd
                        color: isDefault
                            ? Theme.surface0
                            : (sinkMouse.containsMouse ? Theme.surface0 : Theme.base)
                        border.width: isDefault ? 1 : 0
                        border.color: Theme.accent

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        Row {
                            anchors {
                                fill: parent
                                leftMargin: Theme.padMd
                                rightMargin: Theme.padMd
                            }
                            spacing: Theme.padSm

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: isDefault ? "󰄬" : "󰓃"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.iconSm
                                color: isDefault ? Theme.accent : Theme.muted
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 24
                                elide: Text.ElideRight
                                text: AudioState.nodeLabel(modelData)
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSm
                                font.bold: isDefault
                                color: isDefault ? Theme.text : Theme.subtext
                            }
                        }

                        MouseArea {
                            id: sinkMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AudioState.setDefaultSink(modelData)
                        }
                    }
                }
            }

            // Input section
            Column {
                visible: AudioState.sourceReady || AudioState.sources.length > 0
                width: parent.width
                spacing: Theme.padXs

                Text {
                    text: "Input"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    font.bold: true
                    color: Theme.muted
                }

                // Default input volume slider
                Rectangle {
                    visible: AudioState.sourceReady
                    width: parent.width
                    height: 40
                    radius: Theme.radiusMd
                    color: Theme.base

                    Row {
                        anchors {
                            fill: parent
                            leftMargin: Theme.padSm
                            rightMargin: Theme.padMd
                        }
                        spacing: Theme.padSm

                        Rectangle {
                            width: 28
                            height: 28
                            radius: Theme.radiusPill
                            anchors.verticalCenter: parent.verticalCenter
                            color: inMuteMouse.containsMouse ? Theme.surface0 : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: AudioState.sourceIcon
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.iconSm
                                color: AudioState.sourceMuted ? Theme.urgent : Theme.accent
                            }

                            MouseArea {
                                id: inMuteMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: AudioState.toggleSourceMute()
                            }
                        }

                        Item {
                            width: parent.width - 78
                            height: parent.height

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width
                                height: 8
                                radius: Theme.radiusPill
                                color: Theme.surface0

                                Rectangle {
                                    width: Math.max(0, Math.min(parent.width, parent.width * Math.min(1.0, AudioState.sourceVolume)))
                                    height: parent.height
                                    radius: Theme.radiusPill
                                    color: AudioState.sourceMuted ? Theme.surface2 : Theme.accent
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onPressed: mouse => AudioState.setSourceVolume(Math.max(0, Math.min(1, mouse.x / width)))
                                onPositionChanged: mouse => {
                                    if (pressed)
                                        AudioState.setSourceVolume(Math.max(0, Math.min(1, mouse.x / width)));
                                }
                                onWheel: wheel => {
                                    if (wheel.angleDelta.y > 0)
                                        AudioState.stepSourceVolume(0.05);
                                    else if (wheel.angleDelta.y < 0)
                                        AudioState.stepSourceVolume(-0.05);
                                }
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 34
                            horizontalAlignment: Text.AlignRight
                            text: AudioState.sourcePercent + "%"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: AudioState.sourceMuted ? Theme.muted : Theme.subtext
                        }
                    }
                }

                // Input device selector
                Repeater {
                    model: AudioState.sources

                    Rectangle {
                        required property var modelData
                        readonly property bool isDefault: AudioState.source !== null
                            && AudioState.source !== undefined
                            && AudioState.source.id === modelData.id

                        width: contentCol.width
                        height: 36
                        radius: Theme.radiusMd
                        color: isDefault
                            ? Theme.surface0
                            : (srcMouse.containsMouse ? Theme.surface0 : Theme.base)
                        border.width: isDefault ? 1 : 0
                        border.color: Theme.accent

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        Row {
                            anchors {
                                fill: parent
                                leftMargin: Theme.padMd
                                rightMargin: Theme.padMd
                            }
                            spacing: Theme.padSm

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: isDefault ? "󰄬" : "󰍬"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.iconSm
                                color: isDefault ? Theme.accent : Theme.muted
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 24
                                elide: Text.ElideRight
                                text: AudioState.nodeLabel(modelData)
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSm
                                font.bold: isDefault
                                color: isDefault ? Theme.text : Theme.subtext
                            }
                        }

                        MouseArea {
                            id: srcMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: AudioState.setDefaultSource(modelData)
                        }
                    }
                }
            }

            // Active application playback streams
            Column {
                visible: AudioState.streams.length > 0
                width: parent.width
                spacing: Theme.padXs

                Text {
                    text: "Applications"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    font.bold: true
                    color: Theme.muted
                }

                Flickable {
                    width: parent.width
                    height: Math.min(streamsCol.implicitHeight, 176)
                    contentHeight: streamsCol.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    Column {
                        id: streamsCol
                        width: parent.width
                        spacing: Theme.padXs

                        Repeater {
                            model: AudioState.streams

                            Rectangle {
                                required property var modelData
                                readonly property bool hasAudio: modelData && modelData.audio !== null && modelData.audio !== undefined
                                readonly property real streamVol: hasAudio ? modelData.audio.volume : 0
                                readonly property bool streamMuted: hasAudio ? modelData.audio.muted : false
                                readonly property int streamPct: Math.round(streamVol * 100)

                                width: streamsCol.width
                                height: 54
                                radius: Theme.radiusMd
                                color: Theme.base

                                Column {
                                    anchors {
                                        fill: parent
                                        leftMargin: Theme.padMd
                                        rightMargin: Theme.padMd
                                        topMargin: 6
                                        bottomMargin: 6
                                    }
                                    spacing: 4

                                    Item {
                                        width: parent.width
                                        height: 16

                                        Text {
                                            anchors.left: parent.left
                                            anchors.right: streamPctText.left
                                            anchors.rightMargin: Theme.padSm
                                            anchors.verticalCenter: parent.verticalCenter
                                            elide: Text.ElideRight
                                            text: AudioState.nodeLabel(modelData)
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontXs
                                            font.bold: true
                                            color: Theme.text
                                        }

                                        Text {
                                            id: streamPctText
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: streamMuted ? "Muted" : (streamPct + "%")
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontXs
                                            color: streamMuted ? Theme.muted : Theme.subtext
                                        }
                                    }

                                    Row {
                                        width: parent.width
                                        height: 22
                                        spacing: Theme.padSm

                                        Rectangle {
                                            width: 22
                                            height: 22
                                            radius: Theme.radiusPill
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: appMuteMouse.containsMouse ? Theme.surface0 : "transparent"

                                            Text {
                                                anchors.centerIn: parent
                                                text: streamMuted ? "󰝟" : ""
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Theme.fontSm
                                                color: streamMuted ? Theme.muted : Theme.accent
                                            }

                                            MouseArea {
                                                id: appMuteMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: AudioState.toggleNodeMute(modelData)
                                            }
                                        }

                                        Item {
                                            width: parent.width - 30
                                            height: parent.height

                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: parent.width
                                                height: 6
                                                radius: Theme.radiusPill
                                                color: Theme.surface0

                                                Rectangle {
                                                    width: Math.max(0, Math.min(parent.width, parent.width * Math.min(1.0, streamVol)))
                                                    height: parent.height
                                                    radius: Theme.radiusPill
                                                    color: streamMuted ? Theme.surface2 : Theme.accent
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onPressed: mouse => AudioState.setNodeVolume(modelData, Math.max(0, Math.min(1, mouse.x / width)))
                                                onPositionChanged: mouse => {
                                                    if (pressed)
                                                        AudioState.setNodeVolume(modelData, Math.max(0, Math.min(1, mouse.x / width)));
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

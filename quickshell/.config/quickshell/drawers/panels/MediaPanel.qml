import QtQuick
import Quickshell
import "../../theme"
import "../../state"

Column {
    id: root

    property bool active: false
    spacing: Theme.padMd

    onActiveChanged: {
        if (active)
            MediaState.syncPosition();
    }

    // Header row
    Item {
        width: parent.width
        height: 26

        Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: Theme.padSm

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "󰎈"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.iconMd
                color: Theme.accent
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: MediaState.hasPlayer ? MediaState.identity : "Media"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontLg
                font.bold: true
                color: Theme.text
            }
        }

        // Player switcher pill when multiple MPRIS players exist
        Rectangle {
            visible: MediaState.players.length > 1
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 22
            width: switchText.implicitWidth + 14
            radius: Theme.radiusPill
            color: switchMouse.containsMouse ? Theme.surface1 : Theme.surface0

            Text {
                id: switchText
                anchors.centerIn: parent
                text: "Switch (" + MediaState.players.length + ")"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontXs
                font.bold: true
                color: Theme.subtext
            }

            MouseArea {
                id: switchMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: MediaState.cyclePlayer()
            }
        }
    }

    // Empty state
    Rectangle {
        visible: !MediaState.hasPlayer
        width: parent.width
        height: 100
        radius: Theme.radiusMd
        color: Theme.base
        border.width: 1
        border.color: Theme.surface0

        Column {
            anchors.centerIn: parent
            spacing: Theme.padXs

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "󰎊"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.iconLg
                color: Theme.muted
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "No active media player"
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSm
                color: Theme.muted
            }
        }
    }

    // Active player card
    Rectangle {
        visible: MediaState.hasPlayer
        width: parent.width
        implicitHeight: playerCol.implicitHeight + Theme.padMd * 2
        radius: Theme.radiusMd
        color: Theme.base
        border.width: 1
        border.color: Theme.surface0

        Column {
            id: playerCol
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: Theme.padMd
            }
            spacing: Theme.padMd

            // Album art and track metadata
            Row {
                width: parent.width
                spacing: Theme.padMd

                Rectangle {
                    width: 76
                    height: 76
                    radius: Theme.radiusSm
                    color: Theme.surface0
                    border.width: 1
                    border.color: Theme.surface1
                    clip: true

                    Image {
                        id: artImg
                        anchors.fill: parent
                        source: MediaState.artUrl
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        visible: status === Image.Ready
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !artImg.visible
                        text: "󰎈"
                        font.family: Theme.fontFamily
                        font.pixelSize: 28
                        color: Theme.muted
                    }
                }

                Column {
                    width: parent.width - 76 - Theme.padMd
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Text {
                        width: parent.width
                        text: MediaState.title
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontMd
                        font.bold: true
                        color: Theme.text
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: MediaState.artist !== ""
                        width: parent.width
                        text: MediaState.artist
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSm
                        color: Theme.subtext
                        elide: Text.ElideRight
                    }

                    Text {
                        visible: MediaState.album !== ""
                        width: parent.width
                        text: MediaState.album
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.muted
                        elide: Text.ElideRight
                    }
                }
            }

            // Scrub bar
            Column {
                visible: MediaState.length > 0
                width: parent.width
                spacing: 4

                Item {
                    id: scrubTrack
                    width: parent.width
                    height: 16

                    readonly property real ratio: MediaState.length > 0
                        ? Math.max(0, Math.min(1, MediaState.position / MediaState.length))
                        : 0

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 5
                        radius: Theme.radiusPill
                        color: Theme.surface0

                        Rectangle {
                            width: parent.width * scrubTrack.ratio
                            height: parent.height
                            radius: Theme.radiusPill
                            color: Theme.accent
                        }
                    }

                    Rectangle {
                        visible: MediaState.canSeek
                        x: Math.max(0, Math.min(parent.width - width, parent.width * scrubTrack.ratio - width / 2))
                        anchors.verticalCenter: parent.verticalCenter
                        width: scrubMouse.containsMouse || scrubMouse.pressed ? 13 : 10
                        height: width
                        radius: Theme.radiusPill
                        color: Theme.text
                    }

                    MouseArea {
                        id: scrubMouse
                        anchors.fill: parent
                        enabled: MediaState.canSeek
                        hoverEnabled: true
                        cursorShape: MediaState.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor

                        function seekFromX(mx: real): void {
                            const frac = Math.max(0, Math.min(1, mx / Math.max(1, width)));
                            MediaState.seekTo(frac * MediaState.length);
                        }

                        onPressed: mouse => seekFromX(mouse.x)
                        onPositionChanged: mouse => {
                            if (pressed)
                                seekFromX(mouse.x);
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: 14

                    Text {
                        anchors.left: parent.left
                        text: MediaState.formatTime(MediaState.position)
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.muted
                    }

                    Text {
                        anchors.right: parent.right
                        text: MediaState.formatTime(MediaState.length)
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.muted
                    }
                }
            }

            // Playback controls
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.padMd

                // Previous
                Rectangle {
                    width: 34
                    height: 34
                    radius: Theme.radiusPill
                    anchors.verticalCenter: parent.verticalCenter
                    color: prevMouse.containsMouse && MediaState.canGoPrevious ? Theme.surface1 : Theme.surface0
                    opacity: MediaState.canGoPrevious ? 1.0 : 0.4

                    Text {
                        anchors.centerIn: parent
                        text: "󰒮"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconMd
                        color: Theme.text
                    }

                    MouseArea {
                        id: prevMouse
                        anchors.fill: parent
                        enabled: MediaState.canGoPrevious
                        hoverEnabled: true
                        cursorShape: MediaState.canGoPrevious ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: MediaState.previous()
                    }
                }

                // Play / Pause
                Rectangle {
                    width: 42
                    height: 42
                    radius: Theme.radiusPill
                    anchors.verticalCenter: parent.verticalCenter
                    color: MediaState.playing ? Theme.accent : (playMouse.containsMouse ? Theme.surface2 : Theme.surface1)
                    opacity: MediaState.canTogglePlaying ? 1.0 : 0.4

                    Behavior on color {
                        ColorAnimation { duration: Theme.animFast }
                    }

                    Text {
                        anchors.centerIn: parent
                        text: MediaState.playing ? "󰏤" : "󰐊"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconLg
                        color: MediaState.playing ? Theme.accentText : Theme.text
                    }

                    MouseArea {
                        id: playMouse
                        anchors.fill: parent
                        enabled: MediaState.canTogglePlaying
                        hoverEnabled: true
                        cursorShape: MediaState.canTogglePlaying ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: MediaState.togglePlaying()
                    }
                }

                // Next
                Rectangle {
                    width: 34
                    height: 34
                    radius: Theme.radiusPill
                    anchors.verticalCenter: parent.verticalCenter
                    color: nextMouse.containsMouse && MediaState.canGoNext ? Theme.surface1 : Theme.surface0
                    opacity: MediaState.canGoNext ? 1.0 : 0.4

                    Text {
                        anchors.centerIn: parent
                        text: "󰒭"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconMd
                        color: Theme.text
                    }

                    MouseArea {
                        id: nextMouse
                        anchors.fill: parent
                        enabled: MediaState.canGoNext
                        hoverEnabled: true
                        cursorShape: MediaState.canGoNext ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: MediaState.next()
                    }
                }
            }
        }
    }
}

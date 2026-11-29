import QtQuick
import Quickshell
import "../theme"
import "../state"
import "../components"

Item {
    id: root

    readonly property bool isOpen: DrawerState.wallpaperOpen
    property real morphProgress: isOpen ? 1 : 0
    readonly property bool animatingOrOpen: isOpen || morphProgress > 0.005

    property string activeFolder: ""
    property int selectedIndex: 0

    readonly property var filteredWallpapers: {
        const all = WallpaperState.wallpapers || [];
        if (root.activeFolder === "")
            return all;
        return all.filter(w => w.folder === root.activeFolder);
    }

    onIsOpenChanged: {
        if (isOpen) {
            WallpaperState.refresh();
            syncSelectionToCurrent();
        }
    }

    onFilteredWallpapersChanged: {
        if (selectedIndex >= filteredWallpapers.length)
            selectedIndex = Math.max(0, filteredWallpapers.length - 1);
    }

    function syncSelectionToCurrent(): void {
        const list = root.filteredWallpapers;
        for (let i = 0; i < list.length; i++) {
            if (list[i].path === WallpaperState.currentPath) {
                root.selectedIndex = i;
                thumbList.positionViewAtIndex(i, ListView.Center);
                return;
            }
        }
        root.selectedIndex = 0;
    }

    function moveSelection(delta: int): void {
        const len = root.filteredWallpapers.length;
        if (len <= 0)
            return;
        root.selectedIndex = (root.selectedIndex + delta + len) % len;
        thumbList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
    }

    function applySelected(): void {
        const list = root.filteredWallpapers;
        if (root.selectedIndex >= 0 && root.selectedIndex < list.length)
            WallpaperState.setWallpaper(list[root.selectedIndex].path, "grow");
    }

    Behavior on morphProgress {
        NumberAnimation {
            duration: root.isOpen ? Theme.animMorph : Theme.animMorphClose
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.morphCurve
        }
    }

    readonly property real targetWidth: Math.min(parent ? parent.width - 120 : 960, 960)
    readonly property real targetHeight: 214
    readonly property real currentWidth: targetWidth * (0.65 + 0.35 * morphProgress)
    readonly property real currentHeight: targetHeight * morphProgress

    visible: animatingOrOpen
    width: targetWidth + Theme.filletRadius * 2
    height: Math.max(1, currentHeight)

    focus: root.isOpen
    Keys.onEscapePressed: DrawerState.close()
    Keys.onLeftPressed: root.moveSelection(-1)
    Keys.onRightPressed: root.moveSelection(1)
    Keys.onReturnPressed: root.applySelected()
    Keys.onEnterPressed: root.applySelected()
    Keys.onPressed: event => {
        if (event.key === Qt.Key_H) {
            root.moveSelection(-1);
            event.accepted = true;
        } else if (event.key === Qt.Key_L) {
            root.moveSelection(1);
            event.accepted = true;
        } else if (event.key === Qt.Key_Space) {
            root.applySelected();
            event.accepted = true;
        } else if (event.key === Qt.Key_R) {
            WallpaperState.randomWallpaper();
            event.accepted = true;
        }
    }

    MorphSurface {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: root.currentWidth + Theme.filletRadius * 2
        height: Math.max(1, root.currentHeight)
        edge: "bottom"
        bodyWidth: root.currentWidth
        bodyHeight: root.currentHeight
        cornerRadius: Theme.radiusMorph
        filletRadius: Theme.filletRadius
        fillColor: Theme.barBg
        borderColor: Theme.morphBorder
    }

    Item {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: root.currentWidth
        height: root.currentHeight
        clip: true

        // Absorb clicks inside the drawer so the backdrop does not close it
        MouseArea {
            anchors.fill: parent
        }

        Column {
            anchors {
                horizontalCenter: parent.horizontalCenter
                top: parent.top
                topMargin: Theme.padMd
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
                        text: "󰸉"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconMd
                        color: Theme.accent
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Wallpapers"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontLg
                        font.bold: true
                        color: Theme.text
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(22, countLabel.implicitWidth + 10)
                        height: 18
                        radius: Theme.radiusPill
                        color: Theme.surface0

                        Text {
                            id: countLabel
                            anchors.centerIn: parent
                            text: root.filteredWallpapers.length.toString()
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            font.bold: true
                            color: Theme.subtext
                        }
                    }

                    // Folder filter pills when subfolders exist
                    Row {
                        visible: WallpaperState.folders.length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.padXs

                        Rectangle {
                            height: 22
                            width: allText.implicitWidth + 14
                            radius: Theme.radiusPill
                            color: root.activeFolder === ""
                                ? Theme.accent
                                : (allMouse.containsMouse ? Theme.surface1 : Theme.surface0)

                            Text {
                                id: allText
                                anchors.centerIn: parent
                                text: "All"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontXs
                                font.bold: true
                                color: root.activeFolder === "" ? Theme.accentText : Theme.subtext
                            }

                            MouseArea {
                                id: allMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.activeFolder = "";
                                    root.syncSelectionToCurrent();
                                }
                            }
                        }

                        Repeater {
                            model: WallpaperState.folders

                            Rectangle {
                                required property string modelData
                                readonly property bool selected: root.activeFolder === modelData

                                height: 22
                                width: folderText.implicitWidth + 14
                                radius: Theme.radiusPill
                                color: selected
                                    ? Theme.accent
                                    : (folderMouse.containsMouse ? Theme.surface1 : Theme.surface0)

                                Text {
                                    id: folderText
                                    anchors.centerIn: parent
                                    text: modelData
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    font.bold: true
                                    color: parent.selected ? Theme.accentText : Theme.subtext
                                }

                                MouseArea {
                                    id: folderMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.activeFolder = modelData;
                                        root.syncSelectionToCurrent();
                                    }
                                }
                            }
                        }
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.padSm

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "←/→ Enter"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.muted
                    }

                    // Random wallpaper pill
                    Rectangle {
                        height: 24
                        width: randRow.implicitWidth + 14
                        radius: Theme.radiusPill
                        anchors.verticalCenter: parent.verticalCenter
                        color: randMouse.containsMouse ? Theme.surface1 : Theme.surface0

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        Row {
                            id: randRow
                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "󰒟"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSm
                                color: Theme.accent
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Random"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontXs
                                font.bold: true
                                color: Theme.text
                            }
                        }

                        MouseArea {
                            id: randMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: WallpaperState.randomWallpaper()
                        }
                    }

                    // Refresh button
                    Rectangle {
                        width: 24
                        height: 24
                        radius: Theme.radiusPill
                        anchors.verticalCenter: parent.verticalCenter
                        color: refMouse.containsMouse ? Theme.surface1 : Theme.surface0

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "󰑐"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.iconSm
                            color: WallpaperState.loading ? Theme.muted : Theme.text
                        }

                        MouseArea {
                            id: refMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: WallpaperState.refresh()
                        }
                    }
                }
            }

            // Empty state
            Rectangle {
                visible: root.filteredWallpapers.length === 0
                width: parent.width
                height: 136
                radius: Theme.radiusMd
                color: Theme.base
                border.width: 1
                border.color: Theme.surface0

                Text {
                    anchors.centerIn: parent
                    text: WallpaperState.loading
                        ? "Scanning wallpapers..."
                        : "No wallpapers found in ~/Pictures/wallpapers"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSm
                    color: Theme.muted
                }
            }

            // Horizontal preview strip
            Item {
                visible: root.filteredWallpapers.length > 0
                width: parent.width
                height: 140

                ListView {
                    id: thumbList
                    anchors.fill: parent
                    orientation: ListView.Horizontal
                    spacing: Theme.padMd
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.filteredWallpapers

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: event => {
                            const delta = event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                            const maxX = Math.max(0, thumbList.contentWidth - thumbList.width);
                            thumbList.contentX = Math.max(0, Math.min(maxX, thumbList.contentX - delta * 0.8));
                        }
                    }

                    delegate: Item {
                        id: tile
                        required property var modelData
                        required property int index

                        readonly property bool isCurrent: modelData.path === WallpaperState.currentPath
                        readonly property bool isSelected: index === root.selectedIndex

                        width: 204
                        height: 136

                        Rectangle {
                            id: frame
                            anchors.fill: parent
                            radius: Theme.radiusMd
                            color: Theme.base
                            clip: true

                            Image {
                                anchors.fill: parent
                                anchors.margins: 2
                                source: "file://" + tile.modelData.path
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                cache: true
                                sourceSize.width: 320
                                sourceSize.height: 200
                                smooth: true
                            }

                            // Bottom label scrim
                            Rectangle {
                                anchors {
                                    left: parent.left
                                    right: parent.right
                                    bottom: parent.bottom
                                    margins: 2
                                }
                                height: 32
                                radius: Theme.radiusMd - 2
                                gradient: Gradient {
                                    GradientStop { position: 0.0; color: "#0011111b" }
                                    GradientStop { position: 1.0; color: "#dd11111b" }
                                }

                                Row {
                                    anchors {
                                        left: parent.left
                                        right: parent.right
                                        bottom: parent.bottom
                                        leftMargin: 8
                                        rightMargin: 8
                                        bottomMargin: 5
                                    }
                                    spacing: 6

                                    Text {
                                        width: parent.width - (folderTag.visible ? folderTag.width + 6 : 0)
                                        anchors.verticalCenter: parent.verticalCenter
                                        elide: Text.ElideRight
                                        text: tile.modelData.name
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontXs
                                        font.bold: tile.isCurrent || tile.isSelected
                                        color: Theme.text
                                    }

                                    Rectangle {
                                        id: folderTag
                                        visible: root.activeFolder === "" && tile.modelData.folder !== ""
                                        anchors.verticalCenter: parent.verticalCenter
                                        height: 15
                                        width: tagTxt.implicitWidth + 8
                                        radius: Theme.radiusPill
                                        color: "#cc313244"

                                        Text {
                                            id: tagTxt
                                            anchors.centerIn: parent
                                            text: tile.modelData.folder
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 9
                                            color: Theme.subtext
                                        }
                                    }
                                }
                            }

                            // Active indicator badge
                            Rectangle {
                                visible: tile.isCurrent
                                anchors {
                                    top: parent.top
                                    right: parent.right
                                    topMargin: 8
                                    rightMargin: 8
                                }
                                width: 20
                                height: 20
                                radius: Theme.radiusPill
                                color: Theme.accent

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰄬"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    font.bold: true
                                    color: Theme.accentText
                                }
                            }

                            // Selection and hover border overlay
                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusMd
                                color: "transparent"
                                border.width: tile.isCurrent || tile.isSelected || tileMouse.containsMouse ? 2 : 1
                                border.color: tile.isCurrent
                                    ? Theme.accent
                                    : (tile.isSelected
                                        ? Theme.lavender
                                        : (tileMouse.containsMouse ? Theme.surface2 : Theme.surface0))
                            }

                            MouseArea {
                                id: tileMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.selectedIndex = tile.index;
                                    WallpaperState.setWallpaper(tile.modelData.path, "grow");
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

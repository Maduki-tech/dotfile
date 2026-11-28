import QtQuick
import Quickshell
import "../theme"
import "../state"

Item {
    id: root

    visible: DrawerState.launcherOpen
    width: 560
    height: 440

    property string query: ""
    property int selectedIndex: 0

    readonly property var filteredApps: {
        const all = DesktopEntries.applications.values || [];
        const q = query.trim().toLowerCase();
        const scored = [];

        for (let i = 0; i < all.length; i++) {
            const entry = all[i];
            if (!entry || entry.noDisplay) continue;
            const name = (entry.name || "").toLowerCase();
            const comment = (entry.comment || "").toLowerCase();
            const generic = (entry.genericName || "").toLowerCase();

            if (q === "") {
                scored.push({ entry: entry, score: 0, name: name });
                continue;
            }

            let score = -1;
            if (name.startsWith(q)) score = 300 - name.length;
            else if (name.indexOf(q) !== -1) score = 200 - name.indexOf(q);
            else if (generic.indexOf(q) !== -1 || comment.indexOf(q) !== -1) score = 100;
            else {
                // Subsequence fuzzy match
                let qi = 0;
                for (let ni = 0; ni < name.length && qi < q.length; ni++) {
                    if (name[ni] === q[qi]) qi++;
                }
                if (qi === q.length) score = 50;
            }

            if (score >= 0)
                scored.push({ entry: entry, score: score, name: name });
        }

        scored.sort((a, b) => {
            if (b.score !== a.score) return b.score - a.score;
            return a.name.localeCompare(b.name);
        });

        return scored.slice(0, 40).map(item => item.entry);
    }

    onVisibleChanged: {
        if (visible) {
            query = "";
            selectedIndex = 0;
            searchInput.text = "";
            searchInput.forceActiveFocus();
        }
    }

    onFilteredAppsChanged: {
        if (selectedIndex >= filteredApps.length)
            selectedIndex = Math.max(0, filteredApps.length - 1);
    }

    function moveSelection(delta: int): void {
        if (filteredApps.length === 0) return;
        selectedIndex = (selectedIndex + delta + filteredApps.length) % filteredApps.length;
        appList.positionViewAtIndex(selectedIndex, ListView.Contain);
    }

    function launchSelected(): void {
        if (filteredApps.length === 0) return;
        const app = filteredApps[selectedIndex];
        if (app) {
            app.execute();
            DrawerState.close();
        }
    }

    // Drawer surface attached to bottom edge with rounded top corners
    Rectangle {
        id: card
        width: parent.width
        height: parent.height
        y: root.visible ? 0 : 24
        opacity: root.visible ? 1 : 0
        color: Theme.base
        topLeftRadius: Theme.radiusLg
        topRightRadius: Theme.radiusLg
        bottomLeftRadius: 0
        bottomRightRadius: 0
        border.width: 1
        border.color: Theme.surface1

        Behavior on y {
            NumberAnimation { duration: Theme.animNormal; easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
            NumberAnimation { duration: Theme.animFast }
        }

        // Absorb clicks so backdrop does not close when clicking inside
        MouseArea {
            anchors.fill: parent
        }

        Column {
            anchors {
                fill: parent
                margins: Theme.padLg
            }
            spacing: Theme.padMd

            // Filtered app list
            ListView {
                id: appList
                width: parent.width
                height: parent.height - searchBox.height - Theme.padMd
                clip: true
                spacing: 4
                model: root.filteredApps
                currentIndex: root.selectedIndex

                delegate: Rectangle {
                    required property var modelData
                    required property int index

                    width: appList.width
                    height: 44
                    radius: Theme.radiusMd
                    color: index === root.selectedIndex
                        ? Theme.surface0
                        : (rowMouse.containsMouse ? Theme.mantle : "transparent")
                    border.width: index === root.selectedIndex ? 1 : 0
                    border.color: Theme.accent

                    Row {
                        anchors {
                            fill: parent
                            leftMargin: Theme.padMd
                            rightMargin: Theme.padMd
                        }
                        spacing: Theme.padMd

                        Item {
                            width: 24
                            height: 24
                            anchors.verticalCenter: parent.verticalCenter

                            Image {
                                id: appIcon
                                anchors.fill: parent
                                source: modelData.icon ? Quickshell.iconPath(modelData.icon, true) : ""
                                sourceSize.width: 24
                                sourceSize.height: 24
                                smooth: true
                                visible: status === Image.Ready
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !appIcon.visible
                                text: "󰣆"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.iconMd
                                color: Theme.accent
                            }
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 44
                            spacing: 1

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: modelData.name || ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontMd
                                font.bold: index === root.selectedIndex
                                color: index === root.selectedIndex ? Theme.accent : Theme.text
                            }

                            Text {
                                visible: (modelData.comment || "") !== ""
                                width: parent.width
                                elide: Text.ElideRight
                                text: modelData.comment || ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontXs
                                color: Theme.muted
                            }
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.selectedIndex = index
                        onClicked: {
                            root.selectedIndex = index;
                            root.launchSelected();
                        }
                    }
                }
            }

            // Bottom pill search bar matching Caelestia's launcher
            Rectangle {
                id: searchBox
                width: parent.width
                height: 44
                radius: Theme.radiusPill
                color: Theme.mantle
                border.width: 1
                border.color: Theme.accent

                Row {
                    anchors {
                        fill: parent
                        leftMargin: Theme.padLg
                        rightMargin: Theme.padLg
                    }
                    spacing: Theme.padSm

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconSm
                        color: Theme.accent
                    }

                    Item {
                        width: parent.width - 30
                        height: parent.height

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: searchInput.text === ""
                            text: "Search applications..."
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontMd
                            color: Theme.muted
                        }

                        TextInput {
                            id: searchInput
                            anchors {
                                left: parent.left
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                            }
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontMd
                            color: Theme.text
                            selectionColor: Theme.accent
                            selectedTextColor: Theme.accentText
                            clip: true

                            onTextChanged: {
                                root.query = text;
                                root.selectedIndex = 0;
                            }

                            Keys.onEscapePressed: DrawerState.close()
                            Keys.onReturnPressed: root.launchSelected()
                            Keys.onEnterPressed: root.launchSelected()
                            Keys.onDownPressed: root.moveSelection(1)
                            Keys.onUpPressed: root.moveSelection(-1)
                            Keys.onPressed: event => {
                                if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_N) {
                                    root.moveSelection(1);
                                    event.accepted = true;
                                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P) {
                                    root.moveSelection(-1);
                                    event.accepted = true;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

import QtQuick
import Quickshell
import "../theme"
import "../state"

Item {
    id: root

    readonly property bool isOpen: DrawerState.clipboardOpen
    property real morphProgress: isOpen ? 1 : 0
    readonly property bool animatingOrOpen: isOpen || morphProgress > 0.005

    property string query: ""
    property int selectedIndex: 0
    property var revealedIds: ({})

    function isRevealed(entryId: string): bool {
        return !!root.revealedIds[entryId];
    }

    function toggleReveal(entryId: string): void {
        const next = Object.assign({}, root.revealedIds);
        next[entryId] = !next[entryId];
        root.revealedIds = next;
    }

    function sensitiveColor(stype: string): color {
        if (stype === "API Key" || stype === "JWT" || stype === "Private Key")
            return Theme.urgent;
        if (stype === "Password")
            return Theme.warning;
        return Theme.mauve;
    }

    function sensitiveIcon(stype: string): string {
        if (stype === "Email")
            return "󰇮";
        if (stype === "API Key" || stype === "JWT")
            return "󰌋";
        return "󰌾";
    }

    readonly property var filteredEntries: {
        const list = ClipboardState.entries || [];
        const q = root.query.trim().toLowerCase();
        if (q === "")
            return list;
        return list.filter(item => {
            if (item.sensitive && !root.isRevealed(item.id))
                return (item.sensitiveType || "").toLowerCase().indexOf(q) !== -1;
            return (item.preview || "").toLowerCase().indexOf(q) !== -1
                || (item.sensitiveType || "").toLowerCase().indexOf(q) !== -1;
        });
    }

    onIsOpenChanged: {
        if (isOpen) {
            root.query = "";
            root.selectedIndex = 0;
            root.revealedIds = ({});
            ClipboardState.refresh();
            searchInput.forceActiveFocus();
        } else {
            root.revealedIds = ({});
        }
    }

    onFilteredEntriesChanged: {
        if (selectedIndex >= filteredEntries.length)
            selectedIndex = Math.max(0, filteredEntries.length - 1);
    }

    function moveSelection(delta: int): void {
        const len = root.filteredEntries.length;
        if (len <= 0)
            return;
        root.selectedIndex = (root.selectedIndex + delta + len) % len;
        entryList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
    }

    function activateSelected(): void {
        const list = root.filteredEntries;
        if (root.selectedIndex >= 0 && root.selectedIndex < list.length) {
            ClipboardState.copyEntry(list[root.selectedIndex].id);
            DrawerState.close();
        }
    }

    function deleteSelected(): void {
        const list = root.filteredEntries;
        if (root.selectedIndex >= 0 && root.selectedIndex < list.length) {
            const item = list[root.selectedIndex];
            ClipboardState.deleteEntry(item.rawLine, item.id);
        }
    }

    Behavior on morphProgress {
        NumberAnimation {
            duration: root.isOpen ? Theme.animMorph : Theme.animMorphClose
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.morphCurve
        }
    }

    visible: animatingOrOpen
    width: 680
    height: 468

    Rectangle {
        anchors.centerIn: parent
        width: parent.width
        height: parent.height
        scale: 0.94 + 0.06 * root.morphProgress
        opacity: root.morphProgress
        radius: Theme.radiusLg
        color: Theme.barBg
        border.width: 1.5
        border.color: Theme.morphBorder
        clip: true

        // Absorb clicks inside the palette
        MouseArea {
            anchors.fill: parent
        }

        Column {
            anchors.fill: parent
            anchors.margins: Theme.padMd
            spacing: Theme.padSm

            // Search header row
            Rectangle {
                width: parent.width
                height: 42
                radius: Theme.radiusMd
                color: Theme.base
                border.width: 1
                border.color: searchInput.activeFocus ? Theme.accent : Theme.surface0

                Row {
                    anchors {
                        left: parent.left
                        right: headerActions.left
                        verticalCenter: parent.verticalCenter
                        leftMargin: Theme.padMd
                        rightMargin: Theme.padSm
                    }
                    spacing: Theme.padSm

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰅍"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconMd
                        color: Theme.accent
                    }

                    Item {
                        width: parent.width - 24
                        height: 24
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: searchInput.text.length === 0
                            text: "Search clipboard history..."
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontMd
                            color: Theme.muted
                        }

                        TextInput {
                            id: searchInput
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text
                            selectionColor: Theme.accent
                            selectedTextColor: Theme.accentText
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontMd
                            clip: true
                            text: root.query
                            onTextChanged: {
                                root.query = text;
                                root.selectedIndex = 0;
                            }

                            Keys.onEscapePressed: DrawerState.close()
                            Keys.onUpPressed: root.moveSelection(-1)
                            Keys.onDownPressed: root.moveSelection(1)
                            Keys.onReturnPressed: root.activateSelected()
                            Keys.onEnterPressed: root.activateSelected()
                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Delete && (event.modifiers & Qt.ShiftModifier)) {
                                    root.deleteSelected();
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_N && (event.modifiers & Qt.ControlModifier)) {
                                    root.moveSelection(1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_P && (event.modifiers & Qt.ControlModifier)) {
                                    root.moveSelection(-1);
                                    event.accepted = true;
                                }
                            }
                        }
                    }
                }

                Row {
                    id: headerActions
                    anchors {
                        right: parent.right
                        rightMargin: Theme.padSm
                        verticalCenter: parent.verticalCenter
                    }
                    spacing: Theme.padXs

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(22, countTxt.implicitWidth + 10)
                        height: 20
                        radius: Theme.radiusPill
                        color: Theme.surface0

                        Text {
                            id: countTxt
                            anchors.centerIn: parent
                            text: root.filteredEntries.length.toString()
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            font.bold: true
                            color: Theme.subtext
                        }
                    }

                    Rectangle {
                        readonly property bool hasItems: (ClipboardState.entries || []).length > 0
                        height: 24
                        width: wipeTxt.implicitWidth + 14
                        radius: Theme.radiusPill
                        anchors.verticalCenter: parent.verticalCenter
                        color: hasItems && wipeMouse.containsMouse ? Theme.urgent : Theme.surface0
                        opacity: hasItems ? 1.0 : 0.45

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        Text {
                            id: wipeTxt
                            anchors.centerIn: parent
                            text: "Wipe"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            font.bold: true
                            color: parent.hasItems && wipeMouse.containsMouse
                                ? Theme.accentText
                                : (parent.hasItems ? Theme.text : Theme.muted)
                        }

                        MouseArea {
                            id: wipeMouse
                            anchors.fill: parent
                            enabled: parent.hasItems
                            hoverEnabled: true
                            cursorShape: parent.hasItems ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: ClipboardState.wipe()
                        }
                    }
                }
            }

            // Results list or empty state
            Item {
                width: parent.width
                height: parent.height - 42 - 22 - Theme.padSm * 2

                Text {
                    visible: root.filteredEntries.length === 0
                    anchors.centerIn: parent
                    text: ClipboardState.loading
                        ? "Loading clipboard history..."
                        : (root.query.trim() !== "" ? "No matching clipboard entries" : "Clipboard history is empty")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSm
                    color: Theme.muted
                }

                ListView {
                    id: entryList
                    visible: root.filteredEntries.length > 0
                    anchors.fill: parent
                    spacing: 6
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.filteredEntries

                    delegate: Rectangle {
                        id: rowItem
                        required property var modelData
                        required property int index

                        readonly property bool selected: index === root.selectedIndex

                        width: entryList.width
                        height: modelData.isImage ? 58 : 42
                        radius: Theme.radiusSm
                        color: selected
                            ? Theme.surface1
                            : (rowMouse.containsMouse ? Theme.surface0 : Theme.base)
                        border.width: 1
                        border.color: selected ? Theme.accent : Theme.surface0

                        Behavior on color {
                            ColorAnimation { duration: Theme.animFast }
                        }

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.selectedIndex = rowItem.index
                            onClicked: {
                                ClipboardState.copyEntry(rowItem.modelData.id);
                                DrawerState.close();
                            }
                        }

                        Row {
                            anchors {
                                left: parent.left
                                right: rowControls.left
                                verticalCenter: parent.verticalCenter
                                leftMargin: Theme.padMd
                                rightMargin: Theme.padSm
                            }
                            spacing: Theme.padSm

                            // Image thumbnail or text/sensitive icon
                            Item {
                                width: rowItem.modelData.isImage ? 68 : 18
                                height: rowItem.modelData.isImage ? 42 : 18
                                anchors.verticalCenter: parent.verticalCenter

                                Rectangle {
                                    visible: rowItem.modelData.isImage
                                    anchors.fill: parent
                                    radius: 6
                                    color: Theme.mantle
                                    border.width: 1
                                    border.color: Theme.surface1
                                    clip: true

                                    Image {
                                        anchors.fill: parent
                                        source: rowItem.modelData.imagePath !== ""
                                            ? ("file://" + rowItem.modelData.imagePath)
                                            : ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        sourceSize.width: 136
                                        sourceSize.height: 84
                                        smooth: true
                                    }
                                }

                                Text {
                                    visible: !rowItem.modelData.isImage
                                    anchors.centerIn: parent
                                    text: rowItem.modelData.sensitive
                                        ? root.sensitiveIcon(rowItem.modelData.sensitiveType)
                                        : "󰈙"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.iconSm
                                    color: rowItem.modelData.sensitive
                                        ? root.sensitiveColor(rowItem.modelData.sensitiveType)
                                        : (rowItem.selected ? Theme.accent : Theme.muted)
                                }
                            }

                            // Sensitive type badge
                            Rectangle {
                                id: typeBadge
                                visible: !!rowItem.modelData.sensitive
                                anchors.verticalCenter: parent.verticalCenter
                                height: 20
                                width: badgeTxt.implicitWidth + 12
                                radius: Theme.radiusPill
                                color: Theme.surface0
                                border.width: 1
                                border.color: root.sensitiveColor(rowItem.modelData.sensitiveType)

                                Text {
                                    id: badgeTxt
                                    anchors.centerIn: parent
                                    text: rowItem.modelData.sensitiveType || ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    font.bold: true
                                    color: root.sensitiveColor(rowItem.modelData.sensitiveType)
                                }
                            }

                            // Masked pill or normal preview text
                            Item {
                                readonly property bool masked: !!rowItem.modelData.sensitive && !root.isRevealed(rowItem.modelData.id)
                                width: parent.width
                                    - (rowItem.modelData.isImage ? 76 : 26)
                                    - (typeBadge.visible ? typeBadge.width + Theme.padSm : 0)
                                height: 24
                                anchors.verticalCenter: parent.verticalCenter

                                Rectangle {
                                    visible: parent.masked
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.min(parent.width, maskedTxt.implicitWidth + 16)
                                    height: 22
                                    radius: 6
                                    color: Theme.surface0
                                    opacity: 0.85

                                    Text {
                                        id: maskedTxt
                                        anchors {
                                            left: parent.left
                                            right: parent.right
                                            verticalCenter: parent.verticalCenter
                                            leftMargin: 8
                                            rightMargin: 8
                                        }
                                        elide: Text.ElideRight
                                        text: rowItem.modelData.maskedPreview || "••••••••••••••••"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSm
                                        color: Theme.muted
                                    }
                                }

                                Text {
                                    visible: !parent.masked
                                    width: parent.width
                                    anchors.verticalCenter: parent.verticalCenter
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                    text: rowItem.modelData.preview
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSm
                                    color: rowItem.selected ? Theme.text : Theme.subtext
                                }
                            }
                        }

                        Row {
                            id: rowControls
                            anchors {
                                right: parent.right
                                rightMargin: Theme.padSm
                                verticalCenter: parent.verticalCenter
                            }
                            spacing: 4

                            // Reveal / hide toggle for sensitive entries
                            Rectangle {
                                visible: !!rowItem.modelData.sensitive
                                width: 24
                                height: 24
                                radius: Theme.radiusPill
                                color: eyeMouse.containsMouse ? Theme.surface2 : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: root.isRevealed(rowItem.modelData.id) ? "󰈉" : "󰈈"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSm
                                    color: root.isRevealed(rowItem.modelData.id)
                                        ? Theme.accent
                                        : (eyeMouse.containsMouse ? Theme.text : Theme.muted)
                                }

                                MouseArea {
                                    id: eyeMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.toggleReveal(rowItem.modelData.id)
                                }
                            }

                            Rectangle {
                                width: 24
                                height: 24
                                radius: Theme.radiusPill
                                color: delMouse.containsMouse ? Theme.surface2 : "transparent"

                                Text {
                                    anchors.centerIn: parent
                                    text: "󰅖"
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontXs
                                    color: delMouse.containsMouse ? Theme.urgent : Theme.muted
                                }

                                MouseArea {
                                    id: delMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: ClipboardState.deleteEntry(rowItem.modelData.rawLine, rowItem.modelData.id)
                                }
                            }
                        }
                    }
                }
            }

            // Footer hints
            Item {
                width: parent.width
                height: 20

                Row {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.padMd

                    Text {
                        text: "↑/↓ Navigate"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.muted
                    }
                    Text {
                        text: "Enter Copy"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.muted
                    }
                    Text {
                        text: "Shift+Del Remove"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.muted
                    }
                    Text {
                        text: "Esc Close"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.muted
                    }
                }
            }
        }
    }
}

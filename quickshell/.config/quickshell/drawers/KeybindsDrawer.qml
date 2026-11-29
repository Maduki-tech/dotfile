import QtQuick
import Quickshell
import "../theme"
import "../state"

Item {
    id: root

    readonly property bool isOpen: DrawerState.keybindsOpen
    property real morphProgress: isOpen ? 1 : 0
    readonly property bool animatingOrOpen: isOpen || morphProgress > 0.005

    property string query: ""
    property string activeCategory: "All"
    property int selectedIndex: 0
    property string copiedFeedback: ""

    readonly property var filteredBindings: {
        const list = KeybindsState.bindings || [];
        const cat = root.activeCategory;
        const q = root.query.trim().toLowerCase();
        const tokens = q ? q.split(/\s+/).filter(t => t.length > 0) : [];

        return list.filter(item => {
            if (cat !== "All" && item.category !== cat)
                return false;
            if (tokens.length === 0)
                return true;
            const haystack = (
                (item.combo || "") + " " +
                (item.description || "") + " " +
                (item.command || "") + " " +
                (item.category || "") + " " +
                (item.keywords || "")
            ).toLowerCase();
            for (let i = 0; i < tokens.length; i++) {
                if (haystack.indexOf(tokens[i]) === -1)
                    return false;
            }
            return true;
        });
    }

    function keycapBg(label: string): color {
        if (label === "Super")
            return "#2a89b4fa";
        if (label === "Shift" || label === "Ctrl" || label === "Alt" || label === "AltGr" || label === "Right Alt")
            return "#28cba6f7";
        return Theme.surface0;
    }

    function keycapBorder(label: string): color {
        if (label === "Super")
            return "#7789b4fa";
        if (label === "Shift" || label === "Ctrl" || label === "Alt" || label === "AltGr" || label === "Right Alt")
            return "#66cba6f7";
        return Theme.surface1;
    }

    function keycapText(label: string): color {
        if (label === "Super")
            return Theme.accent;
        if (label === "Shift" || label === "Ctrl" || label === "Alt" || label === "AltGr" || label === "Right Alt")
            return Theme.mauve;
        return Theme.text;
    }

    function categoryColor(cat: string): color {
        if (cat === "Apps & Shell") return Theme.accent;
        if (cat === "Windows") return Theme.lavender;
        if (cat === "Navigation") return Theme.green;
        if (cat === "Workspaces") return Theme.mauve;
        if (cat === "Clipboard") return Theme.warning;
        if (cat === "Media & Hardware") return "#94e2d5";
        if (cat === "Dictation") return Theme.urgent;
        if (cat === "Mouse & Gestures") return "#fab387";
        return Theme.subtext;
    }

    onIsOpenChanged: {
        if (isOpen) {
            root.query = "";
            root.activeCategory = "All";
            root.selectedIndex = 0;
            root.copiedFeedback = "";
            KeybindsState.refresh();
            searchInput.forceActiveFocus();
        }
    }

    onFilteredBindingsChanged: {
        if (selectedIndex >= filteredBindings.length)
            selectedIndex = Math.max(0, filteredBindings.length - 1);
    }

    function moveSelection(delta: int): void {
        const len = root.filteredBindings.length;
        if (len <= 0)
            return;
        root.selectedIndex = (root.selectedIndex + delta + len) % len;
        bindList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
    }

    function cycleCategory(delta: int): void {
        const cats = KeybindsState.categories || ["All"];
        if (cats.length <= 1)
            return;
        const idx = Math.max(0, cats.indexOf(root.activeCategory));
        root.activeCategory = cats[(idx + delta + cats.length) % cats.length];
        root.selectedIndex = 0;
        bindList.positionViewAtBeginning();
    }

    function copySelected(copyCommand: bool): void {
        const list = root.filteredBindings;
        if (root.selectedIndex < 0 || root.selectedIndex >= list.length)
            return;
        const item = list[root.selectedIndex];
        const value = copyCommand ? (item.command || item.combo) : item.combo;
        KeybindsState.copyText(value);
        root.copiedFeedback = copyCommand ? "Copied command" : ("Copied " + item.combo);
        feedbackTimer.restart();
    }

    Timer {
        id: feedbackTimer
        interval: 1600
        onTriggered: root.copiedFeedback = ""
    }

    Behavior on morphProgress {
        NumberAnimation {
            duration: root.isOpen ? Theme.animMorph : Theme.animMorphClose
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.morphCurve
        }
    }

    visible: animatingOrOpen
    width: 780
    height: 540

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
                        text: "󰌌"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.iconMd
                        color: Theme.accent
                    }

                    Item {
                        width: parent.width - 28
                        height: 24
                        anchors.verticalCenter: parent.verticalCenter

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: searchInput.text.length === 0
                            text: "Search keybinds, actions, or commands..."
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
                            Keys.onTabPressed: event => {
                                root.cycleCategory(1);
                                event.accepted = true;
                            }
                            Keys.onBacktabPressed: event => {
                                root.cycleCategory(-1);
                                event.accepted = true;
                            }
                            Keys.onReturnPressed: event => {
                                root.copySelected(!!(event.modifiers & Qt.ShiftModifier));
                                event.accepted = true;
                            }
                            Keys.onEnterPressed: event => {
                                root.copySelected(!!(event.modifiers & Qt.ShiftModifier));
                                event.accepted = true;
                            }
                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_N && (event.modifiers & Qt.ControlModifier)) {
                                    root.moveSelection(1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_P && (event.modifiers & Qt.ControlModifier)) {
                                    root.moveSelection(-1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_L && (event.modifiers & Qt.ControlModifier)) {
                                    searchInput.text = "";
                                    root.activeCategory = "All";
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

                    // Clear query button
                    Rectangle {
                        visible: root.query.length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: 22
                        height: 22
                        radius: Theme.radiusPill
                        color: clearMouse.containsMouse ? Theme.surface1 : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "󰅖"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: clearMouse.containsMouse ? Theme.text : Theme.muted
                        }

                        MouseArea {
                            id: clearMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchInput.text = "";
                                searchInput.forceActiveFocus();
                            }
                        }
                    }

                    // Match count pill
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(28, countTxt.implicitWidth + 12)
                        height: 22
                        radius: Theme.radiusPill
                        color: Theme.surface0

                        Text {
                            id: countTxt
                            anchors.centerIn: parent
                            text: root.filteredBindings.length === (KeybindsState.bindings || []).length
                                ? String(root.filteredBindings.length)
                                : (root.filteredBindings.length + "/" + (KeybindsState.bindings || []).length)
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: Theme.subtext
                        }
                    }
                }
            }

            // Category filter pills
            Flickable {
                id: catBar
                width: parent.width
                height: 28
                contentWidth: catRow.implicitWidth
                contentHeight: height
                clip: true
                flickableDirection: Flickable.HorizontalFlick

                Row {
                    id: catRow
                    spacing: Theme.padXs
                    anchors.verticalCenter: parent.verticalCenter

                    Repeater {
                        model: KeybindsState.categories || ["All"]

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool active: root.activeCategory === modelData

                            height: 26
                            width: catLabel.implicitWidth + 18
                            radius: Theme.radiusPill
                            color: active
                                ? Theme.accent
                                : (catMouse.containsMouse ? Theme.surface1 : Theme.surface0)
                            border.width: active ? 0 : 1
                            border.color: Theme.surface1

                            Behavior on color {
                                ColorAnimation { duration: Theme.animFast }
                            }

                            Text {
                                id: catLabel
                                anchors.centerIn: parent
                                text: modelData
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontXs
                                font.bold: active
                                color: active ? Theme.accentText : Theme.subtext
                            }

                            MouseArea {
                                id: catMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.activeCategory = modelData;
                                    root.selectedIndex = 0;
                                    bindList.positionViewAtBeginning();
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }

            // Bindings list
            Item {
                width: parent.width
                height: parent.height - 42 - 28 - 22 - Theme.padSm * 3

                Text {
                    anchors.centerIn: parent
                    visible: root.filteredBindings.length === 0
                    text: KeybindsState.loading
                        ? "Loading keybindings..."
                        : (root.query ? ("No keybinds matching \"" + root.query + "\"") : "No keybindings found")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontMd
                    color: Theme.muted
                }

                ListView {
                    id: bindList
                    anchors.fill: parent
                    clip: true
                    spacing: 4
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.filteredBindings

                    delegate: Rectangle {
                        id: rowItem
                        required property var modelData
                        required property int index
                        readonly property bool selected: index === root.selectedIndex

                        width: bindList.width
                        height: 44
                        radius: Theme.radiusSm
                        color: selected
                            ? Theme.surface1
                            : (rowMouse.containsMouse ? Theme.surface0 : "transparent")
                        border.width: selected ? 1 : 0
                        border.color: selected ? "#5589b4fa" : "transparent"

                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onEntered: root.selectedIndex = rowItem.index
                            onClicked: mouse => {
                                root.selectedIndex = rowItem.index;
                                root.copySelected(!!(mouse.modifiers & Qt.ShiftModifier));
                                searchInput.forceActiveFocus();
                            }
                        }

                        // Left: keycap pills
                        Row {
                            id: keyRow
                            anchors {
                                left: parent.left
                                leftMargin: Theme.padSm
                                verticalCenter: parent.verticalCenter
                            }
                            width: 220
                            spacing: 4

                            Repeater {
                                model: rowItem.modelData.keys || []

                                delegate: Row {
                                    required property var modelData
                                    required property int index
                                    spacing: 4
                                    anchors.verticalCenter: parent.verticalCenter

                                    Text {
                                        visible: index > 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "+"
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontXs
                                        color: Theme.muted
                                    }

                                    Rectangle {
                                        anchors.verticalCenter: parent.verticalCenter
                                        height: 24
                                        width: Math.max(24, capTxt.implicitWidth + 12)
                                        radius: 6
                                        color: root.keycapBg(modelData)
                                        border.width: 1
                                        border.color: root.keycapBorder(modelData)

                                        Text {
                                            id: capTxt
                                            anchors.centerIn: parent
                                            text: modelData
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontXs
                                            font.bold: true
                                            color: root.keycapText(modelData)
                                        }
                                    }
                                }
                            }
                        }

                        // Middle: description + dimmed command
                        Column {
                            anchors {
                                left: keyRow.right
                                leftMargin: Theme.padSm
                                right: catBadge.visible ? catBadge.left : parent.right
                                rightMargin: Theme.padSm
                                verticalCenter: parent.verticalCenter
                            }
                            spacing: 1

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                text: rowItem.modelData.description || ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSm
                                font.bold: rowItem.selected
                                color: rowItem.selected ? Theme.text : Theme.subtext
                            }

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                maximumLineCount: 1
                                text: rowItem.modelData.command || ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontXs
                                color: Theme.muted
                            }
                        }

                        // Right: category pill (shown when viewing All)
                        Rectangle {
                            id: catBadge
                            visible: root.activeCategory === "All"
                            anchors {
                                right: parent.right
                                rightMargin: Theme.padSm
                                verticalCenter: parent.verticalCenter
                            }
                            height: 20
                            width: badgeTxt.implicitWidth + 12
                            radius: Theme.radiusPill
                            color: Theme.base
                            border.width: 1
                            border.color: "#44585b70"

                            Text {
                                id: badgeTxt
                                anchors.centerIn: parent
                                text: rowItem.modelData.category || ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontXs
                                color: root.categoryColor(rowItem.modelData.category || "")
                            }
                        }
                    }
                }
            }

            // Footer hints
            Item {
                width: parent.width
                height: 22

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
                        text: "Tab Category"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.muted
                    }
                    Text {
                        text: "Enter Copy key"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.muted
                    }
                    Text {
                        text: "Shift+Enter Copy cmd"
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

                Text {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.copiedFeedback
                        ? root.copiedFeedback
                        : (KeybindsState.source ? ("Source: " + KeybindsState.source) : "")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    font.bold: root.copiedFeedback !== ""
                    color: root.copiedFeedback !== "" ? Theme.green : Theme.muted
                }
            }
        }
    }
}

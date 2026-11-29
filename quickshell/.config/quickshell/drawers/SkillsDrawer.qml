import QtQuick
import Quickshell
import "../theme"
import "../state"

Item {
    id: root

    readonly property bool isOpen: DrawerState.skillsOpen
    property real morphProgress: isOpen ? 1 : 0
    readonly property bool animatingOrOpen: isOpen || morphProgress > 0.005

    property string query: ""
    property string activeCategory: "All"
    property int selectedIndex: 0
    property string statusFeedback: ""

    readonly property var filteredSkills: {
        const list = SkillsState.skills || [];
        const cat = root.activeCategory;
        const q = root.query.trim().toLowerCase();
        const tokens = q ? q.split(/\s+/).filter(t => t.length > 0) : [];

        return list.filter(item => {
            if (cat !== "All" && item.category !== cat)
                return false;
            if (tokens.length === 0)
                return true;
            const haystack = (
                (item.name || "") + " " +
                ("/" + (item.name || "")) + " " +
                (item.title || "") + " " +
                (item.description || "") + " " +
                (item.category || "")
            ).toLowerCase();
            for (let i = 0; i < tokens.length; i++) {
                if (haystack.indexOf(tokens[i]) === -1)
                    return false;
            }
            return true;
        });
    }

    function categoryColor(cat: string): color {
        if (cat === "Workflow") return Theme.accent;
        if (cat === "Coding") return Theme.green;
        if (cat === "Writing & Docs") return Theme.mauve;
        if (cat === "Research & Learning") return Theme.warning;
        if (cat === "Tools & Meta") return "#94e2d5";
        return Theme.subtext;
    }

    onIsOpenChanged: {
        if (isOpen) {
            root.query = "";
            root.activeCategory = "All";
            root.selectedIndex = 0;
            root.statusFeedback = "";
            SkillsState.refresh();
            searchInput.forceActiveFocus();
        }
    }

    onFilteredSkillsChanged: {
        if (selectedIndex >= filteredSkills.length)
            selectedIndex = Math.max(0, filteredSkills.length - 1);
    }

    function moveSelection(delta: int): void {
        const len = root.filteredSkills.length;
        if (len <= 0)
            return;
        root.selectedIndex = (root.selectedIndex + delta + len) % len;
        skillList.positionViewAtIndex(root.selectedIndex, ListView.Contain);
    }

    function cycleCategory(delta: int): void {
        const cats = SkillsState.categories || ["All"];
        if (cats.length <= 1)
            return;
        const idx = Math.max(0, cats.indexOf(root.activeCategory));
        root.activeCategory = cats[(idx + delta + cats.length) % cats.length];
        root.selectedIndex = 0;
        skillList.positionViewAtBeginning();
    }

    function activateSelected(copyOnly: bool): void {
        const list = root.filteredSkills;
        if (root.selectedIndex < 0 || root.selectedIndex >= list.length)
            return;
        const item = list[root.selectedIndex];
        if (copyOnly) {
            const slashName = "/" + (item.name || "");
            SkillsState.copyText(slashName);
            root.statusFeedback = "Copied " + slashName;
            feedbackTimer.restart();
            return;
        }
        if (!item.path)
            return;
        DrawerState.close();
        SkillsState.openSkill(item.path);
    }

    Timer {
        id: feedbackTimer
        interval: 1600
        onTriggered: root.statusFeedback = ""
    }

    Behavior on morphProgress {
        NumberAnimation {
            duration: root.isOpen ? Theme.animMorph : Theme.animMorphClose
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.morphCurve
        }
    }

    visible: animatingOrOpen
    width: 820
    height: 560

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
                        text: "󰂺"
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
                            text: "Search skills by name, heading, or description..."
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
                                root.activateSelected(!!(event.modifiers & Qt.ShiftModifier));
                                event.accepted = true;
                            }
                            Keys.onEnterPressed: event => {
                                root.activateSelected(!!(event.modifiers & Qt.ShiftModifier));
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
                            text: root.filteredSkills.length === (SkillsState.skills || []).length
                                ? String(root.filteredSkills.length)
                                : (root.filteredSkills.length + "/" + (SkillsState.skills || []).length)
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
                        model: SkillsState.categories || ["All"]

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
                                    skillList.positionViewAtBeginning();
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }

            // Skills list
            Item {
                width: parent.width
                height: parent.height - 42 - 28 - 22 - Theme.padSm * 3

                Text {
                    anchors.centerIn: parent
                    visible: root.filteredSkills.length === 0
                    text: SkillsState.loading
                        ? "Loading skills..."
                        : (root.query ? ("No skills matching \"" + root.query + "\"") : "No skills found")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontMd
                    color: Theme.muted
                }

                ListView {
                    id: skillList
                    anchors.fill: parent
                    clip: true
                    spacing: 5
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.filteredSkills

                    delegate: Rectangle {
                        id: rowItem
                        required property var modelData
                        required property int index
                        readonly property bool selected: index === root.selectedIndex

                        width: skillList.width
                        height: 64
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
                                root.activateSelected(!!(mouse.modifiers & Qt.ShiftModifier));
                                if (mouse.modifiers & Qt.ShiftModifier)
                                    searchInput.forceActiveFocus();
                            }
                        }

                        Column {
                            anchors {
                                left: parent.left
                                right: rightMeta.left
                                verticalCenter: parent.verticalCenter
                                leftMargin: Theme.padMd
                                rightMargin: Theme.padSm
                            }
                            spacing: 4

                            Row {
                                width: parent.width
                                spacing: Theme.padSm

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: rowItem.modelData.title || rowItem.modelData.name || ""
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontMd
                                    font.bold: true
                                    color: rowItem.selected ? Theme.text : Theme.subtext
                                    elide: Text.ElideRight
                                    width: Math.min(implicitWidth, parent.width - slashPill.width - Theme.padSm)
                                }

                                Rectangle {
                                    id: slashPill
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 20
                                    width: slashTxt.implicitWidth + 12
                                    radius: 6
                                    color: "#2a89b4fa"
                                    border.width: 1
                                    border.color: "#6689b4fa"

                                    Text {
                                        id: slashTxt
                                        anchors.centerIn: parent
                                        text: "/" + (rowItem.modelData.name || "")
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontXs
                                        font.bold: true
                                        color: Theme.accent
                                    }
                                }
                            }

                            Text {
                                width: parent.width
                                text: rowItem.modelData.description || ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontXs
                                color: rowItem.selected ? Theme.subtext : Theme.muted
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                lineHeight: 1.25
                            }
                        }

                        Row {
                            id: rightMeta
                            anchors {
                                right: parent.right
                                rightMargin: Theme.padSm
                                verticalCenter: parent.verticalCenter
                            }
                            spacing: Theme.padXs

                            Rectangle {
                                visible: root.activeCategory === "All"
                                anchors.verticalCenter: parent.verticalCenter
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

                            Text {
                                visible: rowItem.selected
                                anchors.verticalCenter: parent.verticalCenter
                                text: ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.iconSm
                                color: Theme.green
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
                        text: "Enter Open in Neovim"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.muted
                    }
                    Text {
                        text: "Shift+Enter Copy /name"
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
                    text: root.statusFeedback
                        ? root.statusFeedback
                        : (SkillsState.source ? ("Source: " + SkillsState.source) : "")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    font.bold: root.statusFeedback !== ""
                    color: root.statusFeedback !== "" ? Theme.green : Theme.muted
                }
            }
        }
    }
}

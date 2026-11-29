import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../theme"
import "../state"

Item {
    id: root

    readonly property bool isOpen: DrawerState.launcherOpen
    property real morphProgress: isOpen ? 1 : 0
    readonly property bool animatingOrOpen: isOpen || morphProgress > 0.005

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

    property string query: ""
    property int selectedIndex: 0

    Process {
        id: actionProc
    }

    readonly property var builtInCommands: [
        {
            name: "Lock Screen",
            subtitle: "Lock the current session",
            keywords: "lock screen hyprlock",
            icon: "󰌾",
            accent: Theme.accent,
            action: "lock"
        },
        {
            name: "Suspend",
            subtitle: "Put the computer to sleep",
            keywords: "sleep suspend power",
            icon: "󰤄",
            accent: Theme.lavender,
            action: "suspend"
        },
        {
            name: "Reboot",
            subtitle: "Restart the system",
            keywords: "restart reboot power",
            icon: "󰜉",
            accent: Theme.warning,
            action: "reboot"
        },
        {
            name: "Shut Down",
            subtitle: "Power off the system",
            keywords: "shutdown poweroff halt",
            icon: "⏻",
            accent: Theme.urgent,
            action: "shutdown"
        },
        {
            name: "Log Out",
            subtitle: "Exit Hyprland session",
            keywords: "logout exit hyprland",
            icon: "󰍃",
            accent: Theme.subtext,
            action: "logout"
        },
        {
            name: "Dashboard",
            subtitle: "Open quick settings and system metrics",
            keywords: "dashboard quick settings wifi bluetooth audio",
            icon: "󰕮",
            accent: Theme.accent,
            action: "dashboard"
        },
        {
            name: "Session Menu",
            subtitle: "Open power and session controls",
            keywords: "session power menu",
            icon: "󰐥",
            accent: Theme.mauve,
            action: "session"
        },
        {
            name: "Reload Hyprland",
            subtitle: "Reload Hyprland configuration",
            keywords: "hyprland reload config refresh",
            icon: "󰑓",
            accent: Theme.green,
            action: "reload-hyprland"
        },
        {
            name: "Screenshot Region",
            subtitle: "Capture a screen region to clipboard",
            keywords: "screenshot capture grim slurp clipboard",
            icon: "󰹑",
            accent: Theme.accent,
            action: "screenshot"
        },
        {
            name: "Skills Cheatsheet",
            subtitle: "Browse agent skills and open them in Neovim",
            keywords: "skills cheatsheet agents docs nvim neovim",
            icon: "󰂺",
            accent: Theme.green,
            action: "skills"
        },
        {
            name: "Keybinds Cheatsheet",
            subtitle: "Search Hyprland keybindings",
            keywords: "keybinds shortcuts cheatsheet help keys",
            icon: "󰌌",
            accent: Theme.lavender,
            action: "keybinds"
        }
    ]

    function evaluateMath(raw: string): var {
        const expr = raw.trim();
        if (expr.length < 3) return null;
        if (!/[+\-*/%^]/.test(expr)) return null;
        if (!/^[0-9+\-*/%^().\s]+$/.test(expr)) return null;
        try {
            const normalized = expr.replace(/\^/g, "**");
            const fn = new Function('"use strict"; return (' + normalized + ');');
            const val = fn();
            if (typeof val !== "number" || !isFinite(val)) return null;
            const clean = Number(val.toPrecision(12)).toString();
            return {
                expression: expr,
                answer: clean
            };
        } catch (e) {
            return null;
        }
    }

    function matchScore(q: string, name: string, extra: string): int {
        if (q === "") return 0;
        const n = name.toLowerCase();
        const e = extra.toLowerCase();

        if (n === q) return 400;
        if (n.startsWith(q)) return 320 - Math.min(n.length, 60);

        const words = n.split(/[\s\-_]+/);
        for (let i = 0; i < words.length; i++) {
            if (words[i].startsWith(q)) return 260 - i * 10;
        }

        const idx = n.indexOf(q);
        if (idx !== -1) return 200 - Math.min(idx, 60);

        if (e.indexOf(q) !== -1) return 110;

        let qi = 0;
        for (let ni = 0; ni < n.length && qi < q.length; ni++) {
            if (n[ni] === q[qi]) qi++;
        }
        if (qi === q.length) return 60;

        return -1;
    }

    readonly property var results: {
        const q = query.trim().toLowerCase();
        const items = [];

        const calc = evaluateMath(query);
        if (calc) {
            items.push({
                kind: "calc",
                section: "Calculator",
                name: calc.answer,
                subtitle: calc.expression,
                typeLabel: "Calculator",
                actionLabel: "Copy Answer",
                score: 1000,
                data: calc
            });
        }

        const appMatches = [];
        const allApps = DesktopEntries.applications.values || [];
        for (let i = 0; i < allApps.length; i++) {
            const entry = allApps[i];
            if (!entry || entry.noDisplay) continue;
            const name = entry.name || "";
            const extra = (entry.genericName || "") + " " + (entry.comment || "");
            const score = matchScore(q, name, extra);
            if (score >= 0) {
                appMatches.push({
                    kind: "app",
                    section: q === "" ? "Applications" : "Results",
                    name: name,
                    subtitle: entry.comment || entry.genericName || "",
                    iconSource: entry.icon ? Quickshell.iconPath(entry.icon, true) : "",
                    typeLabel: "Application",
                    actionLabel: "Open Application",
                    score: score,
                    data: entry
                });
            }
        }

        const cmdMatches = [];
        for (let i = 0; i < builtInCommands.length; i++) {
            const cmd = builtInCommands[i];
            const score = matchScore(q, cmd.name, cmd.subtitle + " " + cmd.keywords);
            if (score >= 0) {
                cmdMatches.push({
                    kind: "command",
                    section: q === "" ? "Commands" : "Results",
                    name: cmd.name,
                    subtitle: cmd.subtitle,
                    glyph: cmd.icon,
                    glyphColor: cmd.accent,
                    typeLabel: "Command",
                    actionLabel: "Run Command",
                    score: score,
                    data: cmd
                });
            }
        }

        if (q === "") {
            appMatches.sort((a, b) => a.name.localeCompare(b.name));
            return items.concat(appMatches.slice(0, 40)).concat(cmdMatches);
        }

        const combined = appMatches.concat(cmdMatches);
        combined.sort((a, b) => {
            if (b.score !== a.score) return b.score - a.score;
            return a.name.localeCompare(b.name);
        });
        return items.concat(combined.slice(0, 40));
    }

    readonly property var selectedItem: (selectedIndex >= 0 && selectedIndex < results.length)
        ? results[selectedIndex]
        : null

    onIsOpenChanged: {
        if (isOpen) {
            query = "";
            selectedIndex = 0;
            searchInput.text = "";
            searchInput.forceActiveFocus();
            resultList.positionViewAtBeginning();
        }
    }

    onResultsChanged: {
        if (selectedIndex >= results.length)
            selectedIndex = Math.max(0, results.length - 1);
    }

    function moveSelection(delta: int): void {
        if (results.length === 0) return;
        selectedIndex = (selectedIndex + delta + results.length) % results.length;
        resultList.positionViewAtIndex(selectedIndex, ListView.Contain);
    }

    function runShellCommand(cmd: var): void {
        DrawerState.close();
        actionProc.command = cmd;
        actionProc.running = true;
    }

    function executeSelected(): void {
        const item = selectedItem;
        if (!item) return;

        if (item.kind === "app") {
            item.data.execute();
            DrawerState.close();
            return;
        }

        if (item.kind === "calc") {
            runShellCommand(["wl-copy", item.data.answer]);
            return;
        }

        if (item.kind === "command") {
            const act = item.data.action;
            if (act === "lock") {
                runShellCommand(["sh", "-c", "command -v hyprlock >/dev/null && hyprlock || loginctl lock-session"]);
            } else if (act === "suspend") {
                runShellCommand(["systemctl", "suspend"]);
            } else if (act === "reboot") {
                runShellCommand(["systemctl", "reboot"]);
            } else if (act === "shutdown") {
                runShellCommand(["systemctl", "poweroff"]);
            } else if (act === "logout") {
                DrawerState.close();
                Hyprland.dispatch("exit");
            } else if (act === "dashboard") {
                DrawerState.open("dashboard");
            } else if (act === "skills") {
                DrawerState.open("skills");
            } else if (act === "keybinds") {
                DrawerState.open("keybinds");
            } else if (act === "session") {
                DrawerState.open("session");
            } else if (act === "reload-hyprland") {
                runShellCommand(["hyprctl", "reload"]);
            } else if (act === "screenshot") {
                runShellCommand(["sh", "-c", "sleep 0.15 && ~/.config/hypr/scripts/screenshot.sh region"]);
            }
        }
    }

    // Raycast-style floating command palette with pill-to-panel morph
    Rectangle {
        id: card
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.round(360 + (parent.width - 360) * root.morphProgress)
        height: Math.round(52 + (parent.height - 52) * root.morphProgress)
        y: Math.round(-16 * (1 - root.morphProgress))
        scale: 0.94 + 0.06 * root.morphProgress
        opacity: Math.min(1, root.morphProgress * 1.35)
        radius: Math.round(Theme.radiusMorph + 12 * (1 - root.morphProgress))
        color: Theme.barPillBg
        border.width: 1.5
        border.color: Theme.morphBorder
        clip: true

        // Absorb clicks inside the palette
        MouseArea {
            anchors.fill: parent
        }

        // Top search bar
        Item {
            id: searchHeader
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
            }
            height: 56

            Row {
                anchors {
                    fill: parent
                    leftMargin: Theme.padLg
                    rightMargin: Theme.padLg
                }
                spacing: Theme.padMd

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: ""
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.iconMd
                    color: root.query !== "" ? Theme.accent : Theme.muted
                }

                Item {
                    width: parent.width - 28 - (clearBtn.visible ? 28 : 0)
                    height: parent.height

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: searchInput.text === ""
                        text: "Search apps, commands, or calculate..."
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXl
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
                        font.pixelSize: Theme.fontXl
                        color: Theme.text
                        selectionColor: Theme.accent
                        selectedTextColor: Theme.accentText
                        clip: true

                        onTextChanged: {
                            root.query = text;
                            root.selectedIndex = 0;
                            resultList.positionViewAtBeginning();
                        }

                        Keys.onEscapePressed: DrawerState.close()
                        Keys.onReturnPressed: root.executeSelected()
                        Keys.onEnterPressed: root.executeSelected()
                        Keys.onDownPressed: root.moveSelection(1)
                        Keys.onUpPressed: root.moveSelection(-1)
                        Keys.onTabPressed: root.moveSelection(1)
                        Keys.onBacktabPressed: root.moveSelection(-1)
                        Keys.onPressed: event => {
                            if (event.modifiers & Qt.ControlModifier) {
                                if (event.key === Qt.Key_N || event.key === Qt.Key_J) {
                                    root.moveSelection(1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_P || event.key === Qt.Key_K) {
                                    root.moveSelection(-1);
                                    event.accepted = true;
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    id: clearBtn
                    visible: root.query !== ""
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22
                    radius: Theme.radiusPill
                    color: clearMouse.containsMouse ? Theme.surface1 : Theme.surface0

                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontMd
                        color: Theme.subtext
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
            }

            Rectangle {
                anchors {
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                }
                height: 1
                color: Theme.surface0
            }
        }

        // Results area
        Item {
            id: listContainer
            anchors {
                top: searchHeader.bottom
                left: parent.left
                right: parent.right
                bottom: footerBar.top
                leftMargin: Theme.padSm
                rightMargin: Theme.padSm
                topMargin: Theme.padSm
                bottomMargin: Theme.padSm
            }

            ListView {
                id: resultList
                anchors.fill: parent
                clip: true
                spacing: 2
                model: root.results
                currentIndex: root.selectedIndex
                boundsBehavior: Flickable.StopAtBounds

                section.property: "section"
                section.criteria: ViewSection.FullString
                section.delegate: Item {
                    required property string section
                    width: resultList.width
                    height: 26

                    Text {
                        anchors {
                            left: parent.left
                            leftMargin: Theme.padSm
                            verticalCenter: parent.verticalCenter
                        }
                        text: section
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        font.bold: true
                        color: Theme.muted
                    }
                }

                delegate: Rectangle {
                    required property var modelData
                    required property int index

                    readonly property bool isSelected: index === root.selectedIndex
                    readonly property bool isCalc: modelData.kind === "calc"

                    width: resultList.width
                    height: isCalc ? 76 : 40
                    radius: Theme.radiusSm
                    color: isSelected
                        ? Theme.surface0
                        : (rowMouse.containsMouse ? Theme.mantle : "transparent")

                    // Calculator card layout
                    Row {
                        visible: isCalc
                        anchors {
                            fill: parent
                            leftMargin: Theme.padLg
                            rightMargin: Theme.padLg
                        }
                        spacing: Theme.padMd

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: (parent.width - 44) * 0.48
                            spacing: 2

                            Text {
                                width: parent.width
                                elide: Text.ElideRight
                                text: modelData.subtitle || ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontLg
                                color: Theme.subtext
                            }

                            Text {
                                text: "Expression"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontXs
                                color: Theme.muted
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "→"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXl
                            color: Theme.accent
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: (parent.width - 44) * 0.48
                            spacing: 2

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignRight
                                elide: Text.ElideLeft
                                text: modelData.name || ""
                                font.family: Theme.fontFamily
                                font.pixelSize: 22
                                font.bold: true
                                color: Theme.text
                            }

                            Text {
                                width: parent.width
                                horizontalAlignment: Text.AlignRight
                                text: "Press Enter to copy"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontXs
                                color: Theme.muted
                            }
                        }
                    }

                    // Standard Raycast app / command row
                    Item {
                        visible: !isCalc
                        anchors {
                            fill: parent
                            leftMargin: Theme.padSm
                            rightMargin: Theme.padMd
                        }

                        // Icon container
                        Rectangle {
                            id: iconBox
                            width: 24
                            height: 24
                            radius: 6
                            anchors {
                                left: parent.left
                                verticalCenter: parent.verticalCenter
                            }
                            color: modelData.kind === "command" ? Theme.mantle : "transparent"

                            Image {
                                id: appIcon
                                anchors.fill: parent
                                source: modelData.iconSource || ""
                                sourceSize.width: 24
                                sourceSize.height: 24
                                smooth: true
                                visible: modelData.kind === "app" && status === Image.Ready
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !appIcon.visible
                                text: modelData.glyph || "󰣆"
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.iconSm
                                color: modelData.glyphColor || Theme.accent
                            }
                        }

                        // Right-aligned type metadata
                        Text {
                            id: typeBadge
                            anchors {
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                            }
                            text: modelData.typeLabel || ""
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: isSelected ? Theme.subtext : Theme.muted
                        }

                        // Inline title + subtle subtitle
                        Row {
                            anchors {
                                left: iconBox.right
                                leftMargin: Theme.padMd
                                right: typeBadge.left
                                rightMargin: Theme.padMd
                                verticalCenter: parent.verticalCenter
                            }
                            spacing: Theme.padSm
                            clip: true

                            Text {
                                id: titleText
                                anchors.verticalCenter: parent.verticalCenter
                                text: modelData.name || ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontMd
                                font.bold: isSelected
                                color: Theme.text
                            }

                            Text {
                                visible: (modelData.subtitle || "") !== ""
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(0, parent.width - titleText.implicitWidth - Theme.padSm)
                                elide: Text.ElideRight
                                text: modelData.subtitle || ""
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSm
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
                            root.executeSelected();
                        }
                    }
                }
            }

            // Empty state
            Column {
                visible: root.results.length === 0
                anchors.centerIn: parent
                spacing: Theme.padXs

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "No results"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontLg
                    font.bold: true
                    color: Theme.subtext
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: 'Nothing matched "' + root.query + '"'
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSm
                    color: Theme.muted
                }
            }
        }

        // Bottom Raycast action bar
        Rectangle {
            id: footerBar
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            height: 36
            color: Theme.barBg

            Rectangle {
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                }
                height: 1
                color: Theme.surface0
            }

            Row {
                anchors {
                    left: parent.left
                    leftMargin: Theme.padLg
                    verticalCenter: parent.verticalCenter
                }
                spacing: Theme.padSm

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "󱓞"
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.iconSm
                    color: Theme.accent
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.results.length + (root.results.length === 1 ? " result" : " results")
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontXs
                    color: Theme.muted
                }
            }

            Row {
                anchors {
                    right: parent.right
                    rightMargin: Theme.padLg
                    verticalCenter: parent.verticalCenter
                }
                spacing: Theme.padMd

                // Primary action hint
                Row {
                    visible: root.selectedItem !== null
                    spacing: 6
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.selectedItem ? root.selectedItem.actionLabel : ""
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.text
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: enterKey.implicitWidth + 10
                        height: 20
                        radius: 5
                        color: Theme.surface0
                        border.width: 1
                        border.color: Theme.surface1

                        Text {
                            id: enterKey
                            anchors.centerIn: parent
                            text: "↵"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: Theme.subtext
                        }
                    }
                }

                Rectangle {
                    visible: root.selectedItem !== null
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 14
                    color: Theme.surface1
                }

                // Navigation hint
                Row {
                    spacing: 6
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Navigate"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.muted
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: navKey.implicitWidth + 10
                        height: 20
                        radius: 5
                        color: Theme.surface0
                        border.width: 1
                        border.color: Theme.surface1

                        Text {
                            id: navKey
                            anchors.centerIn: parent
                            text: "↑↓"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: Theme.subtext
                        }
                    }
                }

                // Close hint
                Row {
                    spacing: 6
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Close"
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        color: Theme.muted
                    }

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: escKey.implicitWidth + 10
                        height: 20
                        radius: 5
                        color: Theme.surface0
                        border.width: 1
                        border.color: Theme.surface1

                        Text {
                            id: escKey
                            anchors.centerIn: parent
                            text: "Esc"
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontXs
                            color: Theme.subtext
                        }
                    }
                }
            }
        }
    }
}

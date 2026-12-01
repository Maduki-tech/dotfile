import QtQuick
import "../theme"

// Monday-first month grid. Highlights `today` when it falls in the shown month.
Column {
    id: root

    required property date today
    property int year: today.getFullYear()
    property int month: today.getMonth()

    readonly property bool showingToday: year === today.getFullYear() && month === today.getMonth()

    readonly property var cells: {
        const startOffset = (new Date(year, month, 1).getDay() + 6) % 7; // Monday = 0
        const daysInMonth = new Date(year, month + 1, 0).getDate();
        const out = [];
        for (let i = 0; i < startOffset; i++) out.push(0);
        for (let d = 1; d <= daysInMonth; d++) out.push(d);
        return out;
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
            model: root.cells

            Item {
                required property int modelData
                readonly property bool isToday: root.showingToday && modelData === root.today.getDate()
                width: parent.width / 7
                height: 24

                Rectangle {
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    radius: Theme.radiusPill
                    color: parent.isToday ? Theme.accent : "transparent"

                    Text {
                        anchors.centerIn: parent
                        visible: modelData > 0
                        text: modelData
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontXs
                        font.bold: parent.parent.isToday
                        color: parent.parent.isToday ? Theme.accentText : Theme.text
                    }
                }
            }
        }
    }
}

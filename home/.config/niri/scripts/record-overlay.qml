// Shown by `record area` while it records: a thin frame just outside the recorded area and a stop
// button with the elapsed time below it (above it when the area reaches the bottom of the screen), both
// outside the area so neither ends up in the video. Only the button takes clicks; it runs `record stop`.
// REC_AREA is slurp's "X,Y WxH" in logical coordinates; colours come from the current theme.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    readonly property var area: {
        const m = (Quickshell.env("REC_AREA") || "").match(/(-?\d+),(-?\d+) (\d+)x(\d+)/);
        return m ? { x: +m[1], y: +m[2], w: +m[3], h: +m[4] } : { x: 0, y: 0, w: 0, h: 0 };
    }
    readonly property var target: {
        const cx = area.x + area.w / 2, cy = area.y + area.h / 2;
        for (const s of Quickshell.screens)
            if (cx >= s.x && cx < s.x + s.width && cy >= s.y && cy < s.y + s.height) return s;
        return Quickshell.screens[0];
    }

    property var palette: ({})
    property int radius: 4
    FileView {
        path: Quickshell.env("HOME") + "/.local/state/theme-picker/current/sky.json"
        onLoaded: {
            try {
                const sky = JSON.parse(text());
                root.palette = sky.palette || {};
                root.radius = sky.look && sky.look.radius !== undefined ? sky.look.radius : 4;
            } catch (e) {}
        }
    }
    readonly property color mark: palette.urgent || "#FF6F8E"
    readonly property color surface: palette.surface || "#161A33"
    readonly property color fg: palette.fg || "#E8EAF4"

    PanelWindow {
        id: win
        screen: root.target
        anchors { left: true; right: true; top: true; bottom: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        mask: Region { item: button }
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "record-overlay"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        // The area in this window's coordinates.
        readonly property real ax: root.area.x - root.target.x
        readonly property real ay: root.area.y - root.target.y

        Rectangle {
            readonly property int gap: 2
            x: win.ax - gap - border.width
            y: win.ay - gap - border.width
            width: root.area.w + 2 * (gap + border.width)
            height: root.area.h + 2 * (gap + border.width)
            color: "transparent"
            border.width: 2
            border.color: root.mark
        }

        Rectangle {
            id: button
            readonly property int margin: 10
            readonly property bool below: win.ay + root.area.h + margin + height <= win.height
            x: Math.max(0, Math.min(win.ax + root.area.w - width, win.width - width))
            y: below ? win.ay + root.area.h + margin
                     : Math.max(0, win.ay - margin - height)
            width: row.implicitWidth + 24
            height: 32
            radius: root.radius
            color: hover.hovered ? Qt.lighter(root.surface, 1.4) : root.surface
            border.width: 1
            border.color: root.mark

            Row {
                id: row
                anchors.centerIn: parent
                spacing: 8
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 12; height: 12
                    radius: Math.min(root.radius, 2)
                    color: root.mark
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    property int seconds: 0
                    text: Math.floor(seconds / 60) + ":" + String(seconds % 60).padStart(2, "0")
                    color: root.fg
                    font.pixelSize: 14
                    font.features: { "tnum": 1 }
                    Timer { interval: 1000; running: true; repeat: true; onTriggered: parent.seconds++ }
                }
            }

            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: stop.running = true }
            Process {
                id: stop
                command: [Quickshell.env("HOME") + "/.config/niri/scripts/record", "stop"]
            }
        }
    }
}

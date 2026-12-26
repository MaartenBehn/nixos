pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import Spectra

// Four metrics, each with its own glyph over its value, in a pill like the
// standard entry. Hover shows the details beside the bar in the same
// hover surface as the workspace-windows plugin; it never pins.
Item {
    id: root

    property var plugin
    readonly property var look: Spectra.look
    readonly property var theme: Spectra.theme
    readonly property var metrics: plugin ? plugin.data : null

    property bool hovered: false
    property real originY: 0

    readonly property bool barAtRight: {
        let p = root.parent;
        while (p) {
            if (p.atRight !== undefined)
                return p.atRight;
            p = p.parent;
        }
        return false;
    }

    readonly property var items: [
        { icon: "memory", label: "CPU", value: metrics?.cpu !== undefined ? metrics.cpu + "%" : "–" },
        { icon: "memory_alt", label: "RAM", value: metrics?.ram !== undefined ? metrics.ram + "%" : "–" },
        { icon: "monitor", label: "GPU", value: metrics?.gpu !== undefined && metrics?.gpu !== null ? metrics.gpu + "%" : "–" },
        { icon: "hard_drive", label: "Disk free", value: metrics?.disk_free ?? "–" }
    ]

    implicitWidth: look.barPillWidth
    implicitHeight: content.implicitHeight + 2 * look.space.xs

    Rectangle {
        anchors.fill: parent
        radius: look.radiusFull
        color: look.surfaceColor("high")
    }

    Column {
        id: content
        anchors.centerIn: parent
        spacing: look.space.xs

        Repeater {
            model: root.items

            Column {
                id: metric
                required property var modelData

                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 0

                Glyph {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: metric.modelData.icon
                    filled: true
                    size: look.barIconSize
                    color: theme.primary
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: metric.modelData.value
                    color: theme.onSurface
                    font.family: look.fontFamily
                    font.pixelSize: look.type.caption.size
                    font.weight: look.type.caption.weight
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
    }

    HoverHandler {
        id: entryHover

        onHoveredChanged: {
            root.hovered = hovered;
            if (hovered)
                root.originY = root.mapToItem(null, 0, 0).y;
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onClicked: root.plugin?.run("hyprctl dispatch \"hl.dsp.exec_cmd('kitty -e btop')\"")
    }

    PanelWindow {
        id: detailsWindow

        readonly property bool live: root.hovered && root.items.length > 0
        readonly property real fullWidth: Math.max(140, details.implicitWidth + root.look.space.md)
        readonly property real growRoom: Math.ceil(fullWidth * 0.21)
        readonly property real bodyWidth: Math.max(0, Math.min(width, fullWidth * progress))
        property real progress: 0

        function animate(): void {
            grow.stop();
            shrink.stop();
            if (live)
                grow.start();
            else
                shrink.start();
        }

        onLiveChanged: animate()
        Component.onCompleted: if (live)
            progress = 1

        visible: live || progress > 0
        screen: Quickshell.screens.find(s => s.name === root.plugin?.monitor) ?? null
        anchors {
            top: true
            left: !root.barAtRight
            right: root.barAtRight
        }
        margins.top: root.originY - root.look.radiusNormal
        implicitWidth: fullWidth + growRoom
        implicitHeight: bodyHeight + 2 * root.look.radiusNormal
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "spectra-system-resources-details"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        color: "transparent"
        mask: Region {}

        readonly property real bodyHeight: details.implicitHeight + 2 * root.look.space.sm

        NumberAnimation {
            id: grow
            target: detailsWindow
            property: "progress"
            to: 1
            duration: root.look.reducedMotion ? 200 : 500
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.38, 1.21, 0.22, 1, 1, 1]
        }

        NumberAnimation {
            id: shrink
            target: detailsWindow
            property: "progress"
            to: 0
            duration: 200
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.2, 0, 0, 1, 1, 1]
        }

        Item {
            id: detailsClip
            x: root.barAtRight ? detailsWindow.width - detailsWindow.bodyWidth : 0
            y: 0
            width: detailsWindow.bodyWidth
            height: detailsWindow.height
            clip: true

            HoverSurface {
                anchors.fill: parent
                atRight: root.barAtRight
                bodyY: root.look.radiusNormal
                bodyHeight: detailsWindow.bodyHeight
            }

            Item {
                id: detailsItem
                x: root.barAtRight ? 0 : detailsWindow.bodyWidth - detailsWindow.fullWidth
                y: 0
                width: detailsWindow.fullWidth
                height: detailsWindow.height

                Column {
                    id: details
                    anchors.centerIn: parent
                    spacing: root.look.space.xs

                    Repeater {
                        model: root.items

                        Row {
                            id: row
                            required property var modelData

                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: root.look.space.sm

                            Glyph {
                                anchors.verticalCenter: parent.verticalCenter
                                name: row.modelData.icon
                                filled: true
                                size: root.look.icon.sm
                                color: root.theme.primary
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 80
                                text: row.modelData.label
                                color: root.theme.onSurfaceVariant
                                font.family: root.look.fontFamily
                                font.pixelSize: root.look.type.body.size
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.modelData.value
                                color: root.theme.onSurface
                                font.family: root.look.fontFamily
                                font.pixelSize: root.look.type.body.size
                                font.weight: root.look.type.bodyStrong.weight
                            }
                        }
                    }
                }
            }
        }
    }
}

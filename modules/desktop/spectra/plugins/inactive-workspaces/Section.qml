pragma ComponentBehavior: Bound

import QtQuick
import Spectra

Column {
    id: root

    property int workspace: 0
    property var groups: []
    property real groupWidth: Spectra.look.barWsSlot
    property real groupPad: Spectra.look.space.xs
    property real tilePad: Spectra.look.space.xs
    property real tileHeight: 0
    property real numberGroupHeight: 0
    property real captionHeight: 0
    property real groupGap: Spectra.look.space.xs
    property color highlightColor: Spectra.theme.onSurfaceVariant
    property color activeInk: Spectra.theme.surface

    spacing: groupGap

    Rectangle {
        id: numberGroup
        x: (root.width - root.groupWidth) / 2
        width: root.groupWidth
        height: root.numberGroupHeight
        color: "transparent"

        Text {
            anchors.fill: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: root.workspace > 0 ? String(root.workspace) : "·"
            color: Spectra.theme.primary
            font.pixelSize: Spectra.look.type.headline.size
            font.weight: Font.Bold
            font.family: Spectra.look.fontFamily
        }
    }

    Repeater {
        model: root.groups

        Rectangle {
            id: groupBox
            required property var modelData

            x: (root.width - root.groupWidth) / 2
            width: root.groupWidth
            height: groupColumn.implicitHeight + 2 * root.groupPad
            radius: Spectra.look.radiusFull
            color: Spectra.look.surfaceColor("highest")

            Repeater {
                model: groupBox.modelData.items

                Rectangle {
                    required property var modelData
                    required property int index

                    visible: modelData.active
                    x: 0
                    y: index * root.tileHeight
                    width: root.groupWidth
                    height: root.tileHeight + 2 * root.groupPad
                    radius: Spectra.look.radiusFull
                    color: root.highlightColor
                }
            }

            Column {
                id: groupColumn
                y: root.groupPad
                width: parent.width
                spacing: 0

                Repeater {
                    model: groupBox.modelData.items

                    Item {
                        id: tile
                        required property var modelData

                        width: groupBox.width
                        height: root.tileHeight

                        Item {
                            x: 0
                            y: root.tilePad
                            width: parent.width
                            height: Spectra.look.barIconSize

                            Glyph {
                                anchors.centerIn: parent
                                name: tile.modelData.icon
                                filled: tile.modelData.active
                                size: Spectra.look.barIconSize
                                color: tile.modelData.active ? root.activeInk : Spectra.theme.onSurface
                            }
                        }

                        Text {
                            x: 0
                            y: root.tilePad + Spectra.look.barIconSize
                            width: parent.width
                            height: root.captionHeight
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: tile.modelData.short
                            color: tile.modelData.active ? root.activeInk : Spectra.theme.onSurface
                            font.pixelSize: Spectra.look.type.caption.size
                            font.family: Spectra.look.fontFamily
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: 8
                        }
                    }
                }
            }
        }
    }
}

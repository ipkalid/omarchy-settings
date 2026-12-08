import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Every installed icon set, as previews to pick from.
SettingsPage {
    id: page
    pane: "appearance"
    lists: ["iconSets"]

    readonly property var icons: backend.lists.iconSets || []
    readonly property string current: backend.values["appearance.icons"] || ""
    readonly property bool switching: backend.busy.indexOf("appearance.icons") >= 0
    readonly property bool installing: backend.busy.indexOf("icons.install") >= 0

    SettingsGroup {
        title: ""
        separated: false
        footer: page.switching ? qsTr("Applying “%1” icons…").arg(page.current)
                               : qsTr("An icon set changes app icons across the dock and app launcher.")

        Item {
            width: parent.width
            implicitHeight: grid.implicitHeight + 24

            GridLayout {
                id: grid
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: ui.s(12)
                columns: Math.max(2, Math.floor(width / 150))
                columnSpacing: 10
                rowSpacing: 12

                Repeater {
                    model: page.icons
                    delegate: ColumnLayout {
                        id: tile
                        required property var modelData
                        readonly property bool selected: modelData.name === page.current
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        spacing: ui.s(6)

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: width * 0.6
                            radius: theme.radius
                            color: ui.bg
                            border.width: tile.selected ? 3 : (iconHover.hovered || tile.activeFocus ? 2 : 1)
                            border.color: tile.selected ? ui.accent : iconHover.hovered || tile.activeFocus ? ui.muted : ui.normalBorder
                            clip: true

                            Image {
                                anchors.fill: parent
                                anchors.margins: parent.border.width
                                visible: !!tile.modelData.preview
                                source: tile.modelData.preview || ""
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 320
                                smooth: true
                            }
                            PaneIcon {
                                anchors.centerIn: parent
                                visible: !tile.modelData.preview
                                glyph: "\u{F0831}"
                                tint: tile.selected ? ui.accent : ui.muted
                                size: ui.display
                            }
                            Spinner {
                                anchors.centerIn: parent
                                running: tile.selected && page.switching
                                visible: running
                            }
                            HoverHandler { id: iconHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { onTapped: backend.set("appearance.icons", tile.modelData.name) }
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: tile.modelData.name
                            color: tile.selected ? ui.fg : ui.muted
                            font.pixelSize: ui.small
                            font.weight: tile.selected ? Font.DemiBold : Font.Normal
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                        }
                        activeFocusOnTab: true
                        Keys.onReturnPressed: backend.set("appearance.icons", modelData.name)
                        Keys.onSpacePressed: backend.set("appearance.icons", modelData.name)
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: modelData.name
                    }
                }
            }
        }
    }

    SettingsGroup {
        title: qsTr("Add an Icon Set")
        footer: qsTr("Paste an icon set's git address; it is downloaded and applied.")
        SettingRow {
            id: iconUrlRow
            label: qsTr("From a git URL")
            busy: page.installing
            OmaField {
                id: iconUrl
                width: Math.max(ui.s(120), Math.min(Math.round(280 * ui.scale), iconUrlRow.controlRoom - installIcons.width - ui.s(8)))
                placeholderText: "https://github.com/…"
                onAccepted: installIcons.clicked()
            }
            OmaButton {
                id: installIcons
                text: qsTr("Install")
                enabled: iconUrl.text.trim().length > 0 && !page.installing
                onClicked: backend.act("icons.install", [iconUrl.text.trim()], ["iconSets"], "appearance")
            }
        }
    }

    SettingsGroup {
        visible: page.icons.some(i => i.custom)
        title: qsTr("Icon Sets You Added")
        Repeater {
            model: page.icons.filter(i => i.custom)
            delegate: SettingRow {
                required property var modelData
                label: modelData.name
                sublabel: modelData.stock ? qsTr("Your changes to a built-in icon set") : qsTr("Installed by you")
                OmaButton {
                    text: modelData.stock ? qsTr("Remove Changes") : qsTr("Remove")
                    enabled: !modelData.current
                    tooltip: modelData.current ? qsTr("Switch to another icon set first") : ""
                    onClicked: { removeIcons.target = modelData; removeIcons.open() }
                }
            }
        }
    }

    Connections {
        target: backend
        function onActionFinished(action, error) { if (action === "icons.install" && error.length === 0) iconUrl.text = "" }
    }

    OmaDialog {
        id: removeIcons
        property var target: ({ name: "", slug: "", stock: false })
        title: qsTr("Remove “%1”?").arg(target.name)
        acceptText: qsTr("Remove")
        onAccepted: backend.act("icons.remove", [target.slug], ["iconSets"])
        Text {
            Layout.fillWidth: true
            text: removeIcons.target.stock ? qsTr("The built-in icon set stays; only your changes to it are deleted.")
                                           : qsTr("Its folder in ~/.config/omarchy/icons is deleted.")
            horizontalAlignment: Text.AlignLeft
            color: ui.muted
            font.family: ui.font
            font.pixelSize: ui.small
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
        }
    }
}

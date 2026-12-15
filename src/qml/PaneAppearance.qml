import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

SettingsPage {
    id: page
    pane: "appearance"
    title: qsTr("Appearance")
    tagline: page.current
    glyph: "\u{F03D8}"
    description: qsTr("Choose a theme for the whole desktop, and how windows and text look.")
    lists: ["themes", "iconSets", "editors"]
    readonly property var editors: backend.lists.editors || ({})
    resetPane: "appearance"

    readonly property var themes: backend.lists.themes || []
    readonly property string current: backend.values["appearance.theme"] || ""
    readonly property bool switching: backend.busy.indexOf("appearance.theme") >= 0
    readonly property var iconSets: backend.lists.iconSets || []
    readonly property string currentIcons: backend.values["appearance.icons"] || ""
    readonly property bool switchingIcons: backend.busy.indexOf("appearance.icons") >= 0

    SettingsGroup {
        title: qsTr("Theme")
        footer: page.switching ? qsTr("Applying “%1” to the desktop…").arg(page.current)
                               : qsTr("A theme sets the colors, wallpaper, and fonts of everything at once.")
        // The current theme, opening the gallery of all of them on a page of
        // its own.
        SettingRow {
            id: themeRow
            label: page.current
            sublabel: qsTr("%n themes installed", "", page.themes.length)
            clickable: true
            busy: page.switching
            activeFocusOnTab: true
            onActivated: win.openSub("AppearanceThemes", qsTr("Themes"))
            Keys.onReturnPressed: activated()
            Keys.onSpacePressed: activated()
            // Room for the preview beside the label, and for the label, the
            // preview, and the button when they stack in a narrow window.
            implicitHeight: Math.max(Math.round(90 * ui.scale), naturalHeight)
            Rectangle {
                width: Math.round(120 * ui.scale)
                height: Math.round(72 * ui.scale)
                radius: theme.radius
                color: ui.bg
                border.width: 1
                border.color: ui.normalBorder
                clip: true
                Image {
                    anchors.fill: parent
                    anchors.margins: 1
                    source: (page.themes.find(t => t.current) || {}).preview || ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 240
                    asynchronous: true
                }
            }
            OmaButton {
                text: qsTr("Browse Themes")
                anchors.verticalCenter: parent.verticalCenter
                onClicked: themeRow.activated()
            }
        }
        ButtonRow {
            label: qsTr("Refresh current theme")
            sublabel: qsTr("Re-renders theme templates for apps and the shell")
            text: qsTr("Refresh")
            busy: backend.busy.indexOf("theme.refresh") >= 0
            onClicked: backend.act("theme.refresh", [], ["themes"])
        }
    }

    SettingsGroup {
        title: qsTr("Icon Set")
        footer: page.switchingIcons ? qsTr("Applying “%1” icons…").arg(page.currentIcons)
                                    : qsTr("An icon set changes app icons across the dock and app launcher.")
        SettingRow {
            id: iconRow
            label: page.currentIcons
            sublabel: qsTr("%n icon sets installed", "", page.iconSets.length)
            clickable: true
            busy: page.switchingIcons
            activeFocusOnTab: true
            onActivated: win.openSub("AppearanceIcons", qsTr("Icon Sets"))
            Keys.onReturnPressed: activated()
            Keys.onSpacePressed: activated()
            implicitHeight: Math.max(Math.round(90 * ui.scale), naturalHeight)
            Rectangle {
                width: Math.round(120 * ui.scale)
                height: Math.round(72 * ui.scale)
                radius: theme.radius
                color: ui.bg
                border.width: 1
                border.color: ui.normalBorder
                clip: true
                Image {
                    anchors.fill: parent
                    anchors.margins: 1
                    visible: source.toString().length > 0
                    source: (page.iconSets.find(i => i.current) || {}).preview || ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 240
                    asynchronous: true
                }
                PaneIcon {
                    anchors.centerIn: parent
                    visible: !((page.iconSets.find(i => i.current) || {}).preview)
                    glyph: "\u{F0831}"
                    tint: ui.muted
                    size: ui.display
                }
            }
            OmaButton {
                text: qsTr("Browse Icon Sets")
                anchors.verticalCenter: parent.verticalCenter
                onClicked: iconRow.activated()
            }
        }
    }

    SettingsGroup {
        title: qsTr("Windows")
        ChoiceRow {
            setting: "appearance.corners"
            label: qsTr("Window corners")
            options: [
                { value: "theme", text: qsTr("As the theme sets them") },
                { value: "sharp", text: qsTr("Sharp") },
                { value: "rounded", text: qsTr("Rounded") },
                { value: "custom", text: qsTr("Custom") }
            ]
        }
        SliderRow {
            visible: backend.values["appearance.corners"] === "custom"
            setting: "desktop.rounding"
            label: qsTr("Corner radius")
            to: 20
            format: v => qsTr("%1 px").arg(Math.round(v).toLocaleString(Qt.locale(), 'f', 0))
        }
        ChoiceRow {
            setting: "appearance.transparency"
            label: qsTr("Window transparency")
            options: [
                { value: "opaque", text: qsTr("Opaque") },
                { value: "transparent", text: qsTr("Transparent") },
                { value: "glassy", text: qsTr("Glassy") }
            ]
        }
        ToggleRow {
            setting: "appearance.animations"
            label: qsTr("Animations, blur, and shadows")
            sublabel: qsTr("Turn off on computers without a graphics card to keep things quick")
        }
        ToggleRow {
            setting: "desktop.shadow"
            label: qsTr("Shadows under windows")
            sublabel: backend.values["appearance.animations"] === false ? qsTr("Off while animations are off") : ""
            dimmed: backend.values["appearance.animations"] === false || value === undefined
        }
    }

    // Omarchy themes these apps too when it can; each can keep its own.
    SettingsGroup {
        visible: !!(page.editors.code || page.editors.cursor || page.editors.codium || page.editors.herdr)
        title: qsTr("Other Apps")
        footer: qsTr("Turn one off to keep the theme you chose in that app.")
        ToggleRow { visible: !!page.editors.code; setting: "appearance.themeVscode"; label: qsTr("Theme VS Code") }
        ToggleRow { visible: !!page.editors.cursor; setting: "appearance.themeCursor"; label: qsTr("Theme Grok Build") }
        ToggleRow { visible: !!page.editors.codium; setting: "appearance.themeCodium"; label: qsTr("Theme VSCodium") }
        ToggleRow {
            visible: !!page.editors.herdr
            setting: "appearance.themeSync"
            label: qsTr("Send theme changes to your herdr machines")
        }
    }


}

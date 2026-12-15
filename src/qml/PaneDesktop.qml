import QtQuick
import QtQuick.Controls

SettingsPage {
    id: page
    configFiles: ["looknfeel", "shell"]
    resetPane: "desktop"
    pane: "desktop"
    title: qsTr("Desktop & Dock")
    tagline: ({ dwindle: qsTr("Tiling"), scrolling: qsTr("Scrolling"), floating: qsTr("Floating") })[backend.values["desktop.layout"]] || ""
    glyph: "\u{F056E}"
    description: qsTr("Place the dock, and choose how windows are laid out and focused.")

    lists: ["dock", "apps", "windowRules"]
    readonly property var pinned: backend.lists.dock || []
    readonly property bool dockOff: backend.values["desktop.dockVisibility"] === "off"

    function pixels(v) { return qsTr("%1 px").arg(Math.round(v).toLocaleString(Qt.locale(), 'f', 0)) }
    readonly property var sides: [
        { value: "top", text: qsTr("Top") }, { value: "bottom", text: qsTr("Bottom") },
        { value: "left", text: qsTr("Left") }, { value: "right", text: qsTr("Right") }
    ]

    SettingsGroup {
        title: qsTr("Dock")
        footer: qsTr("The dock gives quick access to your pinned and running apps.")
        ChoiceRow {
            setting: "desktop.dockVisibility"
            label: qsTr("Show the dock")
            menuWidth: ui.s(240)
            options: [
                { value: "always", text: qsTr("Always") },
                { value: "first-app", text: qsTr("Until a window opens") },
                { value: "hidden", text: qsTr("At the screen edge") },
                { value: "off", text: qsTr("Off") }
            ]
        }
        ChoiceRow {
            setting: "desktop.dockPosition"
            label: qsTr("Position on screen")
            options: page.sides
            dimmed: page.dockOff
        }
        ChoiceRow {
            setting: "desktop.dockBackground"
            label: qsTr("Dock background")
            dimmed: page.dockOff
            options: [
                { value: "auto", text: qsTr("Automatic") },
                { value: "glassy", text: qsTr("Glassy") },
                { value: "none", text: qsTr("Clear") }
            ]
        }
        Repeater {
            model: page.pinned
            delegate: SettingRow {
                required property var modelData
                required property int index
                label: modelData.name
                sublabel: qsTr("Pinned")
                OmaButton {
                    glyph: "\u{F0143}"
                    bordered: false
                    enabled: index > 0
                    tooltip: qsTr("Move up")
                    onClicked: {
                        const ids = page.pinned.map(p => p.id)
                        ids.splice(index - 1, 0, ids.splice(index, 1)[0])
                        backend.act("dock.order", ids, ["dock"])
                    }
                }
                OmaButton {
                    glyph: "\u{F0156}"
                    bordered: false
                    tooltip: qsTr("Unpin")
                    onClicked: backend.act("dock.unpin", [modelData.id], ["dock"])
                }
            }
        }
        SettingRow {
            label: qsTr("Pin an app")
            ChoiceBox {
                id: pinApp
                maxWidth: Math.round(240 * ui.scale)
                model: (backend.lists.apps || []).filter(a => !page.pinned.some(p => p.id === a.id))
                textRole: "name"
                valueRole: "id"
                currentIndex: -1
                placeholder: qsTr("Choose an app")
                onCountChanged: Qt.callLater(() => currentIndex = -1)
                Accessible.name: qsTr("App to pin")
            }
            OmaButton {
                text: qsTr("Pin")
                enabled: pinApp.currentIndex >= 0
                onClicked: backend.act("dock.pin", [pinApp.currentValue], ["dock"])
            }
        }
        ButtonRow {
            label: qsTr("Restore default dock")
            sublabel: qsTr("Resets dock position, visibility, and pinned apps")
            text: qsTr("Restore Defaults")
            onClicked: backend.act("dock.defaults", [], ["dock"], "desktop")
        }
    }

    SettingsGroup {
        title: qsTr("Windows")
        footer: qsTr("Tiling fills the screen with windows side by side, scrolling lines them up in a strip you scroll through, and floating lets you place them anywhere.")
        ChoiceRow {
            setting: "desktop.layout"
            label: qsTr("Arrange new workspaces by")
            options: [
                { value: "dwindle", text: qsTr("Tiling") },
                { value: "floating", text: qsTr("Floating") },
                { value: "scrolling", text: qsTr("Scrolling") }
            ]
        }
        ToggleRow {
            setting: "desktop.fullscreenDesktop"
            label: qsTr("Full screen desktop")
            sublabel: qsTr("Hides the bar and the gaps together, for the most room")
        }
        ToggleRow { setting: "desktop.gaps"; label: qsTr("Gaps between windows") }
        SliderRow {
            setting: "desktop.gapsInner"
            label: qsTr("Gap between windows")
            dimmed: backend.values["desktop.gaps"] === false || value === undefined
            to: 30
            format: page.pixels
        }
        SliderRow { setting: "desktop.gapsOuter"; label: qsTr("Gap at screen edges"); to: 60; format: page.pixels }
        SliderRow { setting: "desktop.borderSize"; label: qsTr("Window border"); to: 10; format: page.pixels }
        ToggleRow { setting: "desktop.dimInactive"; label: qsTr("Dim inactive windows") }
        ToggleRow {
            setting: "desktop.oneWindowRatio"
            label: qsTr("Keep a lone window from stretching")
            sublabel: qsTr("A single window on a wide screen stays a comfortable shape instead of filling it")
        }
        ToggleRow {
            visible: backend.values["desktop.layout"] === "dwindle"
            setting: "desktop.preserveSplit"
            label: qsTr("Keep how windows split when they move")
            sublabel: qsTr("Otherwise a window that moves may turn a side-by-side split into one above the other")
        }
        SliderRow {
            visible: backend.values["desktop.layout"] === "scrolling"
            setting: "desktop.columnWidth"
            label: qsTr("Width of a new column")
            from: 0.2
            to: 1
            stepSize: 0.05
            format: v => qsTr("%1%").arg(Math.round(v * 100).toLocaleString(Qt.locale(), 'f', 0))
        }
        ToggleRow { setting: "desktop.resizeOnBorder"; label: qsTr("Resize windows by dragging their border") }
    }

    SettingsGroup {
        NavRow {
            label: qsTr("Window Rules")
            sublabel: qsTr("Open apps floating, on a workspace, at a size")
            glyph: "\u{F05B2}"
            detail: ((backend.lists.windowRules || {}).rules || []).length > 0
                    ? qsTr("%n rules", "", backend.lists.windowRules.rules.length) : ""
            onOpen: win.openSub("DesktopRules", qsTr("Window Rules"))
        }
    }

    SettingsGroup {
        title: qsTr("Focus and Pointer")
        ChoiceRow {
            setting: "desktop.followMouse"
            label: qsTr("Which window gets the keyboard")
            menuWidth: ui.s(300)
            options: [
                { value: 1, text: qsTr("The one under the pointer") },
                { value: 0, text: qsTr("The one you click") },
                { value: 2, text: qsTr("The one you click; scrolling follows the pointer") },
                { value: 3, text: qsTr("Only from the keyboard") }
            ]
        }
        ToggleRow {
            setting: "desktop.focusOnActivate"
            label: qsTr("Switch to apps that ask for attention")
            sublabel: qsTr("Such as a browser opening a link from another app")
        }
        ToggleRow {
            setting: "desktop.cursorWarps"
            label: qsTr("Move the pointer to focused windows")
            sublabel: qsTr("When you switch windows from the keyboard")
        }
        ToggleRow {
            setting: "desktop.warpOnWorkspace"
            label: qsTr("Move the pointer along when switching workspaces")
        }
        ToggleRow { setting: "desktop.hideOnKeyPress"; label: qsTr("Hide the pointer while typing") }
        ChoiceRow {
            setting: "desktop.hideCursor"
            label: qsTr("Hide the pointer when idle")
            options: [
                { value: 0, text: qsTr("Never") },
                { value: 3, text: qsTr("After %n seconds", "", 3) },
                { value: 5, text: qsTr("After %n seconds", "", 5) },
                { value: 10, text: qsTr("After %n seconds", "", 10) },
                { value: 30, text: qsTr("After %n seconds", "", 30) }
            ]
        }
    }
}

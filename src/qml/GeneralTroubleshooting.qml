import QtQuick
import QtQuick.Layouts

// When something misbehaves: restart a part of the desktop, put a config
// back to Omarchy's, change the kernel, or start over.
SettingsPage {
    id: page
    pane: ""
    lists: ["system", "hardware"]

    readonly property var sys: backend.lists.system || ({})
    readonly property var hw: backend.lists.hardware || ({})

    SettingsGroup {
        separated: false
        title: qsTr("Restart")
        footer: qsTr("Restarting a part fixes most hiccups without logging out. Some open a terminal to show what they do.")
        Repeater {
            model: [
                { label: qsTr("The bar and notifications"), glyph: "\u{F06EB}", action: "restart.shell" },
                { label: qsTr("Browser"), glyph: "\u{F059F}", action: "restart.browser" },
                { label: qsTr("Sound"), glyph: "\u{F057E}", launch: "restartAudio" },
                { label: qsTr("Wi-Fi"), glyph: "\u{F05A9}", launch: "restartWifi" },
                { label: qsTr("Bluetooth"), glyph: "\u{F00AF}", launch: "restartBluetooth" },
                { label: qsTr("Trackpad"), glyph: "\u{F037D}", launch: "restartTrackpad" },
                { label: qsTr("Night Shift"), glyph: "\u{F0594}", action: "restart.nightLight" }
            ]
            delegate: ButtonRow {
                required property var modelData
                label: modelData.label
                glyph: modelData.glyph
                text: qsTr("Restart")
                onClicked: modelData.action ? backend.act(modelData.action, []) : backend.act("launch", [modelData.launch])
            }
        }
    }

    SettingsGroup {
        title: qsTr("Edit by Hand")
        footer: qsTr("Opens a config file in your editor. Hyprland applies its files as soon as you save.")
        Repeater {
            model: [
                { label: "hyprland.lua", detail: qsTr("Hyprland's main file"), file: "hyprland" },
                { label: "bindings.lua", detail: qsTr("Keyboard shortcuts"), file: "bindings" },
                { label: "input.lua", detail: qsTr("Keyboard and mouse"), file: "input" },
                { label: "looknfeel.lua", detail: qsTr("Gaps, borders, and animations"), file: "looknfeel" },
                { label: "monitors.lua", detail: qsTr("Displays"), file: "monitors" },
                { label: "autostart.lua", detail: qsTr("Programs started at login"), file: "autostart" },
                { label: "hyprsunset.conf", detail: qsTr("Night Shift"), file: "hyprsunset" },
                { label: "shell.json", detail: qsTr("The bar, dock, and idle times"), file: "shell" }
            ]
            delegate: ButtonRow {
                required property var modelData
                label: modelData.label
                sublabel: modelData.detail
                text: qsTr("Open…")
                onClicked: backend.act("edit", [modelData.file])
            }
        }
    }

    SettingsGroup {
        title: qsTr("Reset to Omarchy's Defaults")
        footer: qsTr("Puts a config back the way Omarchy ships it, after saving yours as a backup beside it. Settings' own changes come back on their own.")
        Repeater {
            model: [
                { label: qsTr("Hyprland"), detail: qsTr("Keybindings, monitors, input, and look in ~/.config/hypr"), launch: "refreshHyprland", show: true },
                { label: qsTr("The bar and shell"), detail: qsTr("shell.json: the bar's layout, plugins, and idle times"), launch: "refreshShell", show: true },
                { label: qsTr("Dock"), detail: qsTr("Pinned apps, position, and visibility"), launch: "refreshDock", show: true },
                { label: qsTr("Night Shift"), detail: qsTr("hyprsunset.conf"), launch: "refreshHyprsunset", show: true },
                { label: qsTr("Tmux"), detail: qsTr("~/.config/tmux"), launch: "refreshTmux", show: true },
                { label: "Herdr", detail: qsTr("~/.config/herdr"), launch: "refreshHerdr", show: page.sys.herdr === true },
                { label: qsTr("Chromium flags"), detail: qsTr("~/.config/chromium-flags.conf"), launch: "refreshChromium", show: page.sys.chromium === true },
                { label: "Neovim", detail: qsTr("Omarchy's Neovim configuration"), launch: "refreshNvim", show: page.sys.nvim === true },
                { label: qsTr("Pacman mirrors"), detail: qsTr("/etc/pacman.conf and Omarchy's package mirrors"), launch: "refreshPacman", show: true }
            ]
            delegate: ButtonRow {
                required property var modelData
                visible: modelData.show
                label: modelData.label
                sublabel: modelData.detail
                text: qsTr("Reset…")
                onClicked: { reset.item = modelData; reset.open() }
            }
        }
    }

    SettingsGroup {
        visible: (page.sys.kernels || []).length > 1
        title: qsTr("Kernel")
        footer: qsTr("The kernel the computer starts with. Change it only to work around a problem; the others stay in the boot menu either way.")
        SettingRow {
            label: qsTr("Start with")
            ChoiceBox {
                id: kernel
                maxWidth: Math.round(240 * ui.scale)
                model: page.sys.kernels || []
                currentIndex: (page.sys.kernels || []).indexOf(page.sys.kernel)
                onActivated: {
                    if (currentText !== page.sys.kernel) { kernelDialog.target = currentText; kernelDialog.open() }
                    currentIndex = Qt.binding(() => (page.sys.kernels || []).indexOf(page.sys.kernel))
                }
                Accessible.name: qsTr("Kernel")
            }
        }
    }

    SettingsGroup {
        title: qsTr("Diagnostics")
        ButtonRow {
            label: qsTr("Hardware check")
            sublabel: qsTr("Check Wi-Fi, Bluetooth, audio, display, touchpad, graphics, and battery")
            glyph: "\u{F079B}"
            text: qsTr("Run Check…")
            onClicked: backend.act("launch", ["rollcall"])
        }
        ButtonRow {
            visible: page.hw.uefi === true
            label: qsTr("Reboot to BIOS")
            sublabel: qsTr("Restart into the UEFI firmware setup")
            glyph: "\u{F061A}"
            text: qsTr("Reboot…")
            onClicked: firmwareDialog.open()
        }
        ButtonRow {
            visible: page.sys.tinyAvailable === true
            label: qsTr("Reboot into Tiny")
            sublabel: qsTr("Minimal Hyprland-only session with no shell, autostarts, or animations")
            glyph: "\u{F035B}"
            text: qsTr("Reboot…")
            onClicked: tinyDialog.open()
        }
    }

    SettingsGroup {
        title: qsTr("Start Over")
        footer: qsTr("Erases your files, apps, and settings and puts the computer back to a fresh Omarchy install.")
        ButtonRow {
            label: qsTr("Reset this computer")
            glyph: "\u{F0026}"
            tint: ui.urgent
            text: qsTr("Reset Computer…")
            onClicked: { factory.typed = ""; factory.open() }
        }
    }

    OmaDialog {
        id: reset
        property var item: ({ label: "", launch: "" })
        title: qsTr("Reset %1 to Omarchy's defaults?").arg(item.label)
        acceptText: qsTr("Reset")
        onAccepted: backend.act("launch", [item.launch])
        Text {
            Layout.fillWidth: true
            text: qsTr("Your current config is kept as a backup beside the new one, so you can copy anything back.")
            horizontalAlignment: Text.AlignLeft
            color: ui.muted
            font.family: ui.font
            font.pixelSize: ui.small
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
        }
    }

    OmaDialog {
        id: kernelDialog
        property string target
        title: qsTr("Start with %1?").arg(target)
        acceptText: qsTr("Switch Kernel")
        onAccepted: backend.act("launch", ["kernel:" + target], ["system"])
        Text {
            Layout.fillWidth: true
            text: qsTr("A terminal opens to rebuild the boot entries and asks for your password. The new kernel is used after you restart; if it gives trouble, pick the old one from the boot menu.")
            horizontalAlignment: Text.AlignLeft
            color: ui.muted
            font.family: ui.font
            font.pixelSize: ui.small
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
        }
    }

    OmaDialog {
        id: firmwareDialog
        title: qsTr("Reboot to BIOS?")
        acceptText: qsTr("Reboot")
        onAccepted: backend.act("system.firmware", [])
        Text {
            Layout.fillWidth: true
            text: qsTr("This computer will restart straight into its UEFI firmware setup. Save any open work first.")
            horizontalAlignment: Text.AlignLeft
            color: ui.muted
            font.family: ui.font
            font.pixelSize: ui.small
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
        }
    }

    OmaDialog {
        id: tinyDialog
        title: qsTr("Reboot into Tiny?")
        acceptText: qsTr("Reboot")
        onAccepted: backend.act("system.tiny", [])
        Text {
            Layout.fillWidth: true
            text: qsTr("Starts Hyprland alone for minimal memory use or recovery. Nothing locks on sleep. Return to the full desktop anytime by running omarchy system tiny off.")
            horizontalAlignment: Text.AlignLeft
            color: ui.muted
            font.family: ui.font
            font.pixelSize: ui.small
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
        }
    }

    // Typing the word is the point: this can't be undone.
    OmaDialog {
        id: factory
        property string typed
        title: qsTr("Erase everything on this computer?")
        acceptText: qsTr("Erase and Reset")
        canAccept: typed.trim().toUpperCase() === "RESET"
        onAccepted: backend.act("launch", ["factoryReset"])
        Text {
            Layout.fillWidth: true
            text: qsTr("Your files, apps, and settings are deleted and Omarchy starts fresh. Back up anything you want to keep first. Type RESET to continue; a terminal then asks once more.")
            horizontalAlignment: Text.AlignLeft
            color: ui.urgent
            font.family: ui.font
            font.pixelSize: ui.small
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
        }
        OmaField {
            Layout.fillWidth: true
            placeholderText: "RESET"
            text: factory.typed
            onTextChanged: factory.typed = text
        }
    }
}

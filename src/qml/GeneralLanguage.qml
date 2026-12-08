import QtQuick
import QtQuick.Layouts

SettingsPage {
    id: page
    pane: "general"
    lists: ["languages", "regionFormats", "system"]

    readonly property string region: (backend.lists.system || {}).region || "global"

    SettingsGroup {
        title: qsTr("Language")
        footer: qsTr("Omarchy and apps that follow it switch right away. Other apps switch the next time you log in.")
        ChoiceRow {
            setting: "general.language"
            label: qsTr("Preferred language")
            menuWidth: 260
            options: (backend.lists.languages || []).map(l => ({
                value: l.code, text: l.name === l.englishName ? l.name : l.name + " — " + l.englishName }))
        }
    }

    SettingsGroup {
        title: qsTr("Region")
        footer: qsTr("Formats change how dates, times, numbers, and units are written. Switching editions updates Omarchy's mirrors and region-specific apps in a terminal.")
        ChoiceRow {
            setting: "general.formats"
            label: qsTr("Number and date formats")
            menuWidth: Math.round(280 * ui.scale)
            options: [{ value: "default", text: qsTr("Follow language") }].concat(
                (backend.lists.regionFormats || []).map(f => ({
                    value: f.code, text: f.sample ? f.name + " · " + f.sample : f.name })))
        }
        SettingRow {
            label: qsTr("Omarchy edition")
            ChoiceBox {
                maxWidth: Math.round(220 * ui.scale)
                model: [
                    { value: "global", text: qsTr("Global") },
                    { value: "cn", text: qsTr("China") }
                ]
                textRole: "text"
                valueRole: "value"
                currentIndex: ["global", "cn"].indexOf(page.region)
                onActivated: {
                    if (currentValue !== page.region) {
                        editionDialog.target = currentValue
                        editionDialog.open()
                    }
                    currentIndex = Qt.binding(() => ["global", "cn"].indexOf(page.region))
                }
                Accessible.name: qsTr("Omarchy edition")
            }
        }
    }

    SettingsGroup {
        title: qsTr("Typing")
        footer: qsTr("Keyboard layouts are in Keyboard. Input methods add Chinese, Japanese, and Korean typing.")
        NavRow {
            label: qsTr("Keyboard")
            glyph: "\u{F030C}"
            onOpen: win.go("keyboard")
        }
        ButtonRow {
            label: qsTr("Input methods")
            text: qsTr("Set Up…")
            onClicked: backend.act("launch", ["inputMethods"])
        }
    }

    OmaDialog {
        id: editionDialog
        property string target: "global"
        title: target === "cn" ? qsTr("Switch to the China edition?") : qsTr("Switch to the Global edition?")
        acceptText: qsTr("Switch")
        onAccepted: backend.act("launch", ["region:" + target], ["system"])
        Text {
            Layout.fillWidth: true
            text: qsTr("A terminal opens to switch mirrors, region apps, and hotkeys, then updates Omarchy. It asks for your password.")
            horizontalAlignment: Text.AlignLeft
            color: ui.muted
            font.family: ui.font
            font.pixelSize: ui.small
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
        }
    }
}

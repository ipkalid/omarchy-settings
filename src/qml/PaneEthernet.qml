import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Wired Ethernet interfaces, IP configuration (DHCP / static IPv4), saved
// profiles, and shared network tools (DNS and speed test) so wired-only
// computers never have to go through Wi-Fi for them.
SettingsPage {
    id: page
    pane: "ethernet"
    title: page.active ? (page.active.connection || page.active.device) : qsTr("Ethernet")
    tagline: page.active
             ? (page.active.speed_mbps > 0 ? qsTr("Connected · %1 Mbps").arg(Number(page.active.speed_mbps).toLocaleString(Qt.locale(), 'f', 0))
                                           : qsTr("Connected"))
             : qsTr("Not connected")
    glyph: "\u{F0200}"
    description: qsTr("Configure wired network connections, IPv4 addresses, and DNS.")
    lists: ["ethernet", "system"]
    settings: ["network.dns"]
    pollMs: 10000

    readonly property var eth: backend.lists.ethernet || ({})
    readonly property var interfaces: eth.interfaces || []
    readonly property var profiles: eth.profiles || []
    readonly property var active: interfaces.find(i => i.connected === true)
    readonly property bool working: ["ethernet.connect", "ethernet.disconnect", "ethernet.dhcp", "ethernet.static", "ethernet.forget"]
                                    .some(a => backend.busy.indexOf(a) >= 0)

    Repeater {
        model: page.interfaces
        delegate: SettingsGroup {
            id: ifaceGroup
            required property var modelData
            Layout.fillWidth: true
            title: modelData.connection || modelData.device
            footer: modelData.mac ? qsTr("%1 · MAC %2").arg(modelData.device).arg(modelData.mac) : modelData.device

            SettingRow {
                label: modelData.connected ? qsTr("Connected")
                     : modelData.carrier ? qsTr("Cable plugged in") : qsTr("Cable unplugged")
                sublabel: modelData.connected && modelData.speed_mbps > 0
                          ? qsTr("%1 Mbps%2").arg(Number(modelData.speed_mbps).toLocaleString(Qt.locale(), 'f', 0))
                                             .arg(modelData.duplex ? " · " + modelData.duplex : "")
                          : ""
                glyph: "\u{F0200}"
                tint: modelData.connected ? ui.accent : ui.fg
                OmaButton {
                    text: modelData.connected ? qsTr("Disconnect") : qsTr("Connect")
                    enabled: !page.working && (modelData.connected || modelData.carrier)
                    onClicked: backend.act(modelData.connected ? "ethernet.disconnect" : "ethernet.connect",
                                           [modelData.device], ["ethernet"])
                }
            }
            InfoRow {
                visible: !!modelData.ip
                label: qsTr("IP address")
                value: modelData.prefix ? modelData.ip + "/" + modelData.prefix : (modelData.ip || "")
            }
            InfoRow {
                visible: !!modelData.gateway
                label: qsTr("Gateway")
                value: modelData.gateway || ""
            }
            InfoRow {
                visible: (modelData.dns || []).length > 0
                label: qsTr("DNS")
                value: (modelData.dns || []).join(", ")
            }
            SettingRow {
                visible: modelData.connected === true || modelData.carrier === true
                label: qsTr("IPv4 address")
                sublabel: qsTr("Switch between automatic DHCP and a static address")
                OmaButton {
                    text: qsTr("Automatic (DHCP)")
                    enabled: !page.working
                    onClicked: backend.act("ethernet.dhcp", [modelData.device], ["ethernet"])
                }
                OmaButton {
                    text: qsTr("Static IP…")
                    enabled: !page.working
                    onClicked: {
                        staticDialog.target = modelData.device
                        staticDialog.ipText = modelData.ip && modelData.prefix ? modelData.ip + "/" + modelData.prefix : ""
                        staticDialog.gwText = modelData.gateway || ""
                        staticDialog.dnsText = (modelData.dns || []).join(", ")
                        staticDialog.open()
                    }
                }
            }
        }
    }

    SettingsGroup {
        visible: page.profiles.length > 0
        title: qsTr("Saved Profiles")
        Repeater {
            model: page.profiles
            delegate: SettingRow {
                id: profRow
                required property var modelData
                readonly property string name: modelData.name || modelData.connection || modelData.uuid || ""
                readonly property string key: modelData.uuid || name
                label: name
                sublabel: modelData.active ? qsTr("Active") : (modelData.device || "")
                glyph: "\u{F0200}"
                tint: modelData.active ? ui.accent : ui.fg
                OmaButton {
                    visible: !modelData.active
                    text: qsTr("Connect")
                    enabled: !page.working
                    onClicked: backend.act("ethernet.connect", [profRow.key], ["ethernet"])
                }
                OmaButton {
                    text: qsTr("Forget")
                    bordered: false
                    enabled: !page.working
                    onClicked: { forgetDialog.profileName = profRow.name; forgetDialog.profileKey = profRow.key; forgetDialog.open() }
                }
            }
        }
    }

    SettingsGroup {
        title: qsTr("Network")
        footer: qsTr("DNS turns names into addresses. Changing it asks for your password; Custom opens a terminal to enter your own servers.")
        ChoiceRow {
            setting: "network.dns"
            label: qsTr("DNS servers")
            options: {
                const list = [{ value: "DHCP", text: qsTr("From the network") }]
                if ((backend.lists.system || {}).region === "cn" || backend.values["network.dns"] === "AliDNS")
                    list.push({ value: "AliDNS", text: "AliDNS" })
                list.push({ value: "Cloudflare", text: "Cloudflare" }, { value: "Google", text: "Google" },
                          { value: "Custom", text: qsTr("Custom…") })
                return list
            }
        }
        ButtonRow {
            label: qsTr("Internet speed")
            glyph: "\u{F04C5}"
            text: qsTr("Test…")
            onClicked: backend.act("summon", ["omarchy.speedtest"])
        }
    }

    OmaDialog {
        id: staticDialog
        property string target
        property string ipText
        property string gwText
        property string dnsText
        title: qsTr("Static IPv4 for %1").arg(target)
        acceptText: qsTr("Apply")
        canAccept: ipField.text.trim().length > 0 && gwField.text.trim().length > 0
        onOpened: {
            ipField.text = ipText
            gwField.text = gwText
            dnsField.text = dnsText
            ipField.forceActiveFocus()
        }
        onAccepted: backend.act("ethernet.static", [ipField.text.trim(), gwField.text.trim(), dnsField.text.trim(), target], ["ethernet"])
        OmaField {
            id: ipField
            Layout.fillWidth: true
            placeholderText: qsTr("IP address/prefix (e.g. 192.168.1.50/24)")
            onAccepted: gwField.forceActiveFocus()
        }
        OmaField {
            id: gwField
            Layout.fillWidth: true
            placeholderText: qsTr("Gateway (e.g. 192.168.1.1)")
            onAccepted: dnsField.forceActiveFocus()
        }
        OmaField {
            id: dnsField
            Layout.fillWidth: true
            placeholderText: qsTr("DNS servers, optional (e.g. 1.1.1.1, 8.8.8.8)")
            onAccepted: if (staticDialog.canAccept) staticDialog.accept()
        }
    }

    OmaDialog {
        id: forgetDialog
        property string profileName
        property string profileKey
        title: qsTr("Forget “%1”?").arg(profileName)
        acceptText: qsTr("Forget")
        onAccepted: backend.act("ethernet.forget", [profileKey], ["ethernet"])
        Text {
            Layout.fillWidth: true
            text: qsTr("The saved Ethernet profile and its IP settings will be removed.")
            horizontalAlignment: Text.AlignLeft
            color: ui.muted
            font.family: ui.font
            font.pixelSize: ui.small
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
        }
    }
}

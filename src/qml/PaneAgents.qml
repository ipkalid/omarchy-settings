import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Coding agent subscriptions (Claude, Codex, Grok), shared AGENTS.md
// instructions, local Open Models, and Omarchy Voice settings.
SettingsPage {
    id: page
    configFiles: ["agents", "voice"]
    pane: "agents"
    title: page.info.voiceAvailable ? qsTr("Agents & Voice") : qsTr("Agents")
    tagline: page.activeSummary
    glyph: "\u{F06A9}"
    description: qsTr("Manage coding agent subscriptions, shared agent instructions, local models, and Omarchy Voice.")
    lists: ["agentAccounts", "agentInfo", "voiceVoices", "voiceLanguages"]
    pollMs: 15000

    readonly property var providers: backend.lists.agentAccounts || []
    readonly property var info: backend.lists.agentInfo || ({})
    readonly property var voiceStatus: info.voiceStatus || ({})
    readonly property bool working: ["agent.accountUse", "agent.accountThreshold", "agent.accountRename",
                                     "agent.instructionsLink", "models.stop"]
                                    .some(a => backend.busy.indexOf(a) >= 0)
    readonly property string activeSummary: {
        const signed = providers.filter(p => (p.accounts || []).some(a => a.signedIn)).map(p => p.name)
        return signed.length > 0 ? signed.join(", ") : ""
    }

    function usageText(account) {
        const parts = []
        if (account.plan) parts.push(account.plan)
        if (account.email) parts.push(account.email)
        const limits = account.limits || []
        if (limits.length > 0) {
            const top = limits.reduce((best, l) => (l.percent || 0) > (best.percent || 0) ? l : best, limits[0])
            const pct = Math.round((top.percent || 0) * 100)
            parts.push(qsTr("%1: %2%").arg(top.title || top.label || qsTr("Usage")).arg(pct.toLocaleString(Qt.locale(), 'f', 0)))
        }
        return parts.join(" · ")
    }

    // ---- Coding Agent Subscriptions -----------------------------------------
    Repeater {
        model: page.providers
        delegate: SettingsGroup {
            id: provGroup
            required property var modelData
            readonly property var accounts: modelData.accounts || []
            Layout.fillWidth: true
            title: modelData.name || modelData.provider
            footer: qsTr("Omarchy notifies you when an account nears its limit so you can switch cleanly.")

            Repeater {
                model: provGroup.accounts
                delegate: SettingRow {
                    id: accRow
                    required property var modelData
                    readonly property bool isActive: modelData.active === true
                    readonly property bool signedIn: modelData.signedIn === true
                    label: modelData.label || modelData.id
                    sublabel: signedIn ? (page.usageText(modelData) || qsTr("Signed in")) : qsTr("Not signed in")
                    glyph: isActive && signedIn ? "\u{F012C}" : "\u{F0004}"
                    tint: isActive && signedIn ? ui.accent : ui.fg
                    selected: isActive && signedIn
                    OmaButton {
                        visible: !accRow.isActive && accRow.signedIn
                        text: qsTr("Use")
                        enabled: !page.working
                        onClicked: backend.act("agent.accountUse", [provGroup.modelData.provider, accRow.modelData.id], ["agentAccounts"])
                    }
                    OmaButton {
                        visible: accRow.signedIn
                        glyph: "\u{F03EB}"
                        bordered: false
                        tooltip: qsTr("Rename")
                        enabled: !page.working
                        onClicked: {
                            renameDialog.provider = provGroup.modelData.provider
                            renameDialog.accountId = accRow.modelData.id
                            renameDialog.currentLabel = accRow.modelData.label || accRow.modelData.id
                            renameDialog.open()
                        }
                    }
                    OmaButton {
                        visible: accRow.signedIn && !accRow.modelData.primary
                        glyph: "\u{F0A7A}"
                        bordered: false
                        tooltip: qsTr("Remove")
                        onClicked: backend.act("agent.accountRemove", [provGroup.modelData.provider, accRow.modelData.id], ["agentAccounts"])
                    }
                }
            }

            SettingRow {
                label: qsTr("Switch alert threshold")
                sublabel: qsTr("Offer to switch accounts when usage reaches this level")
                ChoiceBox {
                    maxWidth: ui.s(140)
                    readonly property var levels: [70, 75, 80, 85, 90, 95, 100]
                    model: levels.map(n => ({ value: n, text: qsTr("%1%").arg(n.toLocaleString(Qt.locale(), 'f', 0)) }))
                    textRole: "text"; valueRole: "value"
                    enabled: !page.working
                    currentIndex: {
                        const i = levels.indexOf(Number(provGroup.modelData.threshold))
                        return i >= 0 ? i : levels.indexOf(95)
                    }
                    onActivated: backend.act("agent.accountThreshold", [provGroup.modelData.provider, currentValue], ["agentAccounts"])
                    Accessible.name: qsTr("Switch alert threshold")
                }
            }

            ButtonRow {
                label: qsTr("Add another %1 account").arg(provGroup.modelData.name || provGroup.modelData.provider)
                text: qsTr("Sign In…")
                onClicked: backend.act("agent.accountAdd", [provGroup.modelData.provider], ["agentAccounts"])
            }
        }
    }

    SettingsGroup {
        visible: page.providers.length > 0
        ButtonRow {
            label: qsTr("Copy accounts to another Omarchy machine")
            sublabel: qsTr("Transfer signed-in agent subscriptions over SSH")
            glyph: "\u{F04E6}"
            text: qsTr("Copy…")
            onClicked: backend.act("agent.accountCopy", [])
        }
    }

    // ---- Shared Agent Instructions ------------------------------------------
    SettingsGroup {
        visible: page.info.instructionsAvailable === true
        title: qsTr("Agent Instructions")
        footer: qsTr("One shared ~/.agents/AGENTS.md file linked into every installed coding agent.")
        ButtonRow {
            label: "AGENTS.md"
            sublabel: page.info.instructionsExists ? qsTr("Global instructions for every coding agent") : qsTr("Not created yet")
            glyph: "\u{F0219}"
            text: qsTr("Edit…")
            onClicked: backend.act("agent.instructionsEdit", [])
        }
        ButtonRow {
            label: qsTr("Link to all agent harnesses")
            sublabel: qsTr("Connects Claude Code, Codex, Pi, OpenCode, and other harnesses to AGENTS.md")
            text: qsTr("Link Now")
            busy: backend.busy.indexOf("agent.instructionsLink") >= 0
            onClicked: backend.act("agent.instructionsLink", [], ["agentInfo"])
        }
    }

    // ---- Open Models (Local AI) ---------------------------------------------
    SettingsGroup {
        visible: page.info.localModelsAvailable === true
        title: qsTr("Open Models")
        footer: qsTr("Run open models on this machine or across your tailnet for coding agents, Fantasi, and Flowtunes.")
        InfoRow {
            visible: !!page.info.localModelsSummary && (page.info.localModels || []).length === 0
            label: qsTr("Status")
            value: page.info.localModelsSummary || ""
        }
        Repeater {
            model: page.info.localModels || []
            delegate: InfoRow {
                required property var modelData
                label: modelData.name || modelData.recipe || modelData.id || ""
                value: modelData.state || modelData.status || ""
            }
        }
        ButtonRow {
            label: qsTr("Manage local and tailnet models")
            glyph: "\u{F06A9}"
            text: qsTr("Open Panel")
            onClicked: backend.act("models.panel", [])
        }
        ButtonRow {
            label: qsTr("Stop running local models")
            text: qsTr("Stop")
            busy: backend.busy.indexOf("models.stop") >= 0
            onClicked: backend.act("models.stop", [], ["agentInfo"])
        }
    }

    // ---- Omarchy Voice (edge / 4.7+) ----------------------------------------
    SettingsGroup {
        visible: page.info.voiceAvailable === true
        title: qsTr("Omarchy Voice")
        footer: qsTr("Talk to Omarchy and hear replies aloud using a local voice model.")
        ChoiceRow {
            setting: "voice.voice"
            label: qsTr("Default voice")
            options: (backend.lists.voiceVoices || ["woman", "man"]).map(v => ({
                value: v,
                text: v === "woman" ? qsTr("Woman") : v === "man" ? qsTr("Man") : v
            }))
        }
        ChoiceRow {
            setting: "voice.effect"
            label: qsTr("Voice HUD effect")
            options: [
                { value: "halo", text: qsTr("Eclipse Halo") },
                { value: "ribbons", text: qsTr("Harmonic Ribbons") }
            ]
        }
        ChoiceRow {
            setting: "voice.language"
            label: qsTr("Spoken language")
            options: (backend.lists.voiceLanguages || ["auto"]).map(code => ({
                value: code,
                text: code === "auto" ? qsTr("Automatic (follow desktop language)") : code
            }))
        }
        ToggleRow {
            setting: "voice.confirmDestructive"
            label: qsTr("Confirm destructive commands")
            sublabel: qsTr("Ask before running actions that delete files or change the system")
        }
        ButtonRow {
            label: qsTr("Voice brain")
            sublabel: page.voiceStatus.brain ? qsTr("Currently using %1").arg(page.voiceStatus.brain)
                                             : qsTr("Choose the model that answers Voice")
            text: qsTr("Choose…")
            onClicked: backend.act("voice.brainMenu", [], ["agentInfo"])
        }
        ButtonRow {
            label: qsTr("Install voice language")
            text: qsTr("Install…")
            onClicked: backend.act("launch", ["voiceInstallLang"], ["voiceLanguages", "voiceVoices"])
        }
        ButtonRow {
            label: qsTr("Set up voice model")
            text: qsTr("Set Up…")
            onClicked: backend.act("launch", ["voiceSetup"], ["agentInfo"])
        }
        ButtonRow {
            label: qsTr("Check voice readiness")
            sublabel: qsTr("Verify microphone, local voice server, and brain")
            text: qsTr("Run Doctor…")
            onClicked: backend.act("launch", ["voiceDoctor"])
        }
    }

    OmaDialog {
        id: renameDialog
        property string provider
        property string accountId
        property string currentLabel
        title: qsTr("Rename account")
        acceptText: qsTr("Save")
        canAccept: labelField.text.trim().length > 0
        onOpened: { labelField.text = currentLabel; labelField.forceActiveFocus(); labelField.selectAll() }
        onAccepted: backend.act("agent.accountRename", [provider, accountId, labelField.text.trim()], ["agentAccounts"])
        OmaField {
            id: labelField
            Layout.fillWidth: true
            placeholderText: qsTr("Account name")
            onAccepted: if (renameDialog.canAccept) renameDialog.accept()
        }
    }
}

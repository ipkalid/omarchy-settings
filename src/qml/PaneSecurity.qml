import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Passwords, ways to unlock, remote login, administrator access, git
// identity, and booting. Setup runs Omarchy's own commands in a terminal,
// as its menu does, and the status of each is read back here.
SettingsPage {
    id: page
    configFiles: ["gitconfig"]
    pane: "security"
    title: qsTr("Login & Security")
    tagline: qsTr("Passwords and keys")
    glyph: "\u{F0237}"
    description: qsTr("Your password, faster ways to unlock, and keys for signing in to other machines.")
    lists: ["security", "hardware"]
    // Setup happens in a terminal; check back for when it is done.
    pollMs: 5000

    readonly property var sec: backend.lists.security || ({})
    readonly property var hw: backend.lists.hardware || ({})
    readonly property bool switchPending: ["trial", "promoted", "trial-failed"].indexOf(sec.bootSwitchPhase || "") >= 0
    function status(on) { return on ? qsTr("Set up") : qsTr("Not set up") }

    // A thing that is set up or not, with the command to do each.
    component SetupRow: SettingRow {
        id: srow
        property bool on: false
        property string setup
        property string remove
        sublabel: page.status(on)
        tint: on ? ui.accent : ui.fg
        OmaButton {
            text: srow.on ? qsTr("Remove…") : qsTr("Set Up…")
            bordered: !srow.on
            visible: srow.on ? srow.remove.length > 0 : srow.setup.length > 0
            onClicked: backend.act("launch", [srow.on ? srow.remove : srow.setup], ["security"])
        }
    }

    SettingsGroup {
        title: qsTr("Password")
        footer: qsTr("Your login password unlocks the screen and approves changes to the system. Each of these opens a terminal to walk you through it.")
        ButtonRow {
            label: qsTr("Login password")
            sublabel: qsTr("Also updates the system disk password when the drive is encrypted")
            glyph: "\u{F0306}"
            text: qsTr("Change…")
            onClicked: backend.act("launch", ["password"])
        }
        ButtonRow {
            label: qsTr("Disk encryption password")
            sublabel: qsTr("Asked for when the computer starts")
            glyph: "\u{F02CA}"
            text: qsTr("Change…")
            onClicked: backend.act("launch", ["drivePassword"])
        }
    }

    SettingsGroup {
        title: qsTr("Unlocking")
        SetupRow {
            label: qsTr("Fingerprint")
            glyph: "\u{F0237}"
            on: page.sec.fingerprint === true
            setup: "fingerprint"
            remove: "fingerprintRemove"
        }
        SetupRow {
            label: qsTr("Security key")
            glyph: "\u{F0306}"
            on: page.sec.fido2 === true
            setup: "fido2"
            remove: "fido2Remove"
        }
        SetupRow {
            label: qsTr("Passwordless login")
            sublabel: page.sec.passwordlessLogin ? qsTr("On: disk unlocks and wakes from sleep without a password")
                                                 : qsTr("Off")
            glyph: "\u{F033F}"
            on: page.sec.passwordlessLogin === true
            setup: "passwordlessLogin"
            remove: "passwordlessLoginOff"
        }
        SettingRow {
            visible: page.sec.tpmHardware === true && page.sec.tpmAvailable === true
            label: qsTr("TPM disk unlock")
            sublabel: page.sec.tpmEnabled ? qsTr("On: unlocks the encrypted disk with the TPM chip")
                                          : qsTr("Off")
            glyph: "\u{F035B}"
            tint: page.sec.tpmEnabled ? ui.accent : ui.fg
            OmaButton {
                text: page.sec.tpmEnabled ? qsTr("Manage…") : qsTr("Set Up…")
                bordered: !page.sec.tpmEnabled
                onClicked: backend.act("launch", ["tpmSetup"], ["security"])
            }
        }
    }

    SettingsGroup {
        title: qsTr("Remote Login")
        footer: qsTr("The SSH server lets you sign in to this computer from another one. Turn it on only on networks you trust.")
        SetupRow {
            label: qsTr("SSH server")
            sublabel: page.sec.sshd ? qsTr("On: other computers can sign in") : qsTr("Off")
            glyph: "\u{F08C0}"
            on: page.sec.sshd === true
            setup: "sshdSetup"
            remove: "sshdRemove"
        }
        SettingRow {
            visible: page.sec.sshTpmAgent === true
            label: qsTr("SSH agent")
            sublabel: qsTr("On: using this computer's TPM SSH agent")
            glyph: "\u{F035B}"
            tint: ui.accent
        }
        SettingRow {
            visible: page.sec.sshTpmAgent !== true && page.sec.tpmHardware === true && page.hw.sshAgent === true && page.sec.sshPublishAvailable === true
            label: qsTr("SSH agent")
            sublabel: qsTr("Using gcr's SSH agent; switch to TPM to hold this computer's key in hardware")
            glyph: "\u{F0306}"
            tint: ui.accent
            OmaButton {
                text: qsTr("Switch to TPM…")
                onClicked: backend.act("launch", ["sshSwitchTpm"], ["security", "hardware"])
            }
        }
        SetupRow {
            visible: page.sec.sshTpmAgent !== true && !(page.sec.tpmHardware === true && page.hw.sshAgent === true && page.sec.sshPublishAvailable === true)
            label: qsTr("SSH agent")
            sublabel: page.hw.sshAgent ? qsTr("On: your SSH key passphrase is remembered for the session")
                                       : qsTr("Remember your SSH key passphrase for the session")
            glyph: "\u{F0306}"
            on: page.hw.sshAgent === true
            setup: "sshAgent"
            remove: "sshAgentRemove"
        }
        ButtonRow {
            visible: page.sec.tpmHardware === true && page.sec.sshPublishAvailable === true && page.sec.githubAuth === true
            label: qsTr("Publish SSH key to GitHub")
            sublabel: qsTr("Create this computer's TPM SSH key and add it to GitHub")
            glyph: "\u{F0309}"
            text: qsTr("Publish…")
            onClicked: backend.act("launch", ["sshPublish"])
        }
        ButtonRow {
            visible: page.sec.tpmHardware === true && page.sec.sshPublishAvailable === true && page.sec.githubAuth === true
            label: qsTr("Revoke SSH key on GitHub")
            sublabel: qsTr("Remove this or a lost computer's SSH key from GitHub")
            glyph: "\u{F030A}"
            text: qsTr("Revoke…")
            onClicked: backend.act("launch", ["sshRevoke"])
        }
        ButtonRow {
            visible: page.sec.sshSyncActive === true
            label: qsTr("Sync SSH keys from GitHub")
            sublabel: qsTr("Allow SSH keys from your GitHub account to sign in here")
            glyph: "\u{F04E6}"
            text: qsTr("Sync…")
            onClicked: backend.act("launch", ["sshSync"])
        }
    }

    SettingsGroup {
        title: qsTr("Administrator")
        footer: qsTr("Both trade some safety for convenience: anything you run can then act as administrator, or reach Docker, without asking.")
        SetupRow {
            label: qsTr("Sudo without a password")
            sublabel: page.sec.passwordlessSudo ? qsTr("On") : qsTr("Off: sudo asks for your password")
            glyph: "\u{F033E}"
            on: page.sec.passwordlessSudo === true
            setup: "sudoPasswordless"
            remove: "sudoPasswordlessOff"
        }
        SetupRow {
            visible: page.sec.docker === true
            label: qsTr("Docker without sudo")
            // The session keeps the groups it started with, so a change shows
            // as pending until the next restart.
            sublabel: page.sec.dockerSudoless
                      ? (page.sec.dockerAfterRestart ? qsTr("On after you restart: until then docker needs sudo")
                                                     : qsTr("On: you're in the docker group"))
                      : (page.sec.dockerAfterRestart ? qsTr("Off after you restart: until then docker works without sudo")
                                                     : qsTr("Off: docker needs sudo"))
            glyph: "\u{F0868}"
            on: page.sec.dockerSudoless === true
            setup: "dockerSetup"
            remove: "dockerRemove"
        }
    }

    SettingsGroup {
        title: qsTr("Git")
        footer: qsTr("The name and email on your commits. Sign in to GitHub to push without typing a password.")
        SettingRow {
            label: qsTr("Name")
            busy: backend.busy.indexOf("security.gitName") >= 0
            OmaField {
                id: gitName
                width: Math.round(260 * ui.scale)
                placeholderText: qsTr("Your Name")
                text: backend.values["security.gitName"] || ""
                onAccepted: if (text.trim() !== backend.values["security.gitName"]) backend.set("security.gitName", text.trim())
                onActiveFocusChanged: if (!activeFocus) text = Qt.binding(() => backend.values["security.gitName"] || "")
                Accessible.name: qsTr("Name on your git commits")
            }
        }
        SettingRow {
            label: qsTr("Email")
            busy: backend.busy.indexOf("security.gitEmail") >= 0
            OmaField {
                id: gitEmail
                width: Math.round(260 * ui.scale)
                placeholderText: "you@example.com"
                text: backend.values["security.gitEmail"] || ""
                onAccepted: if (text.trim() !== backend.values["security.gitEmail"]) backend.set("security.gitEmail", text.trim())
                onActiveFocusChanged: if (!activeFocus) text = Qt.binding(() => backend.values["security.gitEmail"] || "")
                Accessible.name: qsTr("Email on your git commits")
            }
        }
        ButtonRow {
            label: qsTr("GitHub")
            text: qsTr("Sign In…")
            onClicked: backend.act("launch", ["gitSetup"])
        }
    }

    SettingsGroup {
        visible: page.sec.secureBootAvailable === true || page.sec.secureBoot === true || page.switchPending
        title: qsTr("Booting")
        footer: qsTr("Secure Boot checks that only signed kernels and boot images can start this computer. Setting it up walks you through enrolling keys in a terminal.")
        SettingRow {
            label: qsTr("Secure Boot")
            sublabel: page.sec.bootSwitchPhase === "trial"
                      ? qsTr("Reboot to test systemd-boot before finishing setup")
                      : page.sec.bootSwitchPhase === "promoted"
                      ? qsTr("Reboot once more to finish switching to systemd-boot")
                      : page.sec.bootSwitchPhase === "trial-failed"
                      ? qsTr("The switch to systemd-boot did not take; open setup to try again or revert")
                      : page.sec.secureBoot ? qsTr("On") : qsTr("Off")
            glyph: "\u{F0483}"
            tint: page.sec.secureBoot ? ui.accent : ui.fg
            OmaButton {
                text: page.sec.secureBoot || page.switchPending ? qsTr("Manage…") : qsTr("Set Up…")
                bordered: !page.sec.secureBoot
                onClicked: backend.act("launch", ["secureBoot"], ["security"])
            }
        }
    }
}

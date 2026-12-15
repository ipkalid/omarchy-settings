import QtQuick
import QtQuick.Controls

// Webcam hardware privacy status, laptop camera tuning relay, and live image
// adjustments (brightness, gamma, contrast, saturation, warmth, tint).
SettingsPage {
    id: page
    configFiles: ["camera"]
    pane: "camera"
    title: qsTr("Camera")
    tagline: page.cam.privacy === "off" ? qsTr("Privacy switch on")
           : page.cam.tuningActive ? qsTr("Tuning active")
           : page.cam.webcam ? qsTr("Ready") : ""
    glyph: "\u{F0100}"
    description: qsTr("Check your webcam's privacy switch and tune its image on supported laptops.")
    lists: ["camera"]
    pollMs: 10000

    readonly property var cam: backend.lists.camera || ({})
    readonly property bool hasMatch: !!(cam.tuningMatch && cam.tuningMatch.length > 0)
    readonly property bool hasControls: cam.hasControls === true
    function decimal(v) { return Number(v).toLocaleString(Qt.locale(), 'f', 2) }

    SettingsGroup {
        visible: !!page.cam.privacy
        title: qsTr("Privacy")
        InfoRow {
            label: qsTr("Hardware privacy switch")
            value: page.cam.privacy === "off" ? qsTr("Blocked (camera off)") : qsTr("Open (camera on)")
        }
    }

    SettingsGroup {
        visible: page.hasMatch
        title: qsTr("Laptop Camera Tuning")
        footer: qsTr("Runs Omarchy's tuned webcam relay matched to %1.").arg(page.cam.tuningMatch || "")
        ToggleRow {
            setting: "camera.tuning"
            label: qsTr("Use laptop camera tuning")
        }
        ButtonRow {
            visible: page.cam.tuningActive === true
            label: qsTr("Reset tuning overrides")
            sublabel: qsTr("Removes overrides in ~/.config/omarchy/camera.conf")
            text: qsTr("Reset")
            onClicked: backend.act("camera.tuningReset", [], ["camera"], "camera")
        }
    }

    SettingsGroup {
        visible: page.hasControls
        title: qsTr("Image")
        footer: qsTr("Adjustments apply live to the tuned webcam feed.")
        SliderRow { setting: "camera.brightness"; label: qsTr("Brightness"); from: -1; to: 1; stepSize: 0.05; format: page.decimal }
        SliderRow { setting: "camera.gamma"; label: qsTr("Gamma"); from: 0.5; to: 3; stepSize: 0.05; format: page.decimal }
        SliderRow { setting: "camera.contrast"; label: qsTr("Contrast"); from: 0; to: 2; stepSize: 0.05; format: page.decimal }
        SliderRow { setting: "camera.saturation"; label: qsTr("Saturation"); from: 0; to: 2; stepSize: 0.05; format: page.decimal }
        SliderRow { setting: "camera.warmth"; label: qsTr("Warmth"); from: -1; to: 1; stepSize: 0.05; format: page.decimal }
        SliderRow { setting: "camera.tint"; label: qsTr("Tint"); from: -1; to: 1; stepSize: 0.05; format: page.decimal }
        ButtonRow {
            label: qsTr("Restore default image settings")
            text: qsTr("Reset")
            onClicked: backend.act("camera.reset", [], ["camera"], "camera")
        }
    }

    SettingsGroup {
        visible: !page.hasMatch && !page.hasControls && !page.cam.privacy
        InfoRow {
            label: qsTr("Webcam")
            value: page.cam.webcam ? qsTr("Detected (no tunable controls for this camera)") : qsTr("No camera detected")
        }
    }
}

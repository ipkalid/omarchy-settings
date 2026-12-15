import QtQuick
import QtQuick.Controls

SettingsPage {
    id: page
    pane: "sound"
    title: qsTr("Sound")
    tagline: backend.values["sound.outputMuted"] === true ? qsTr("Muted") : backend.values["sound.outputVolume"] !== undefined ? qsTr("Volume %1").arg(page.percent(backend.values["sound.outputVolume"])) : ""
    glyph: "\u{F057E}"
    description: qsTr("Pick where sound plays and which microphone listens, and how loud each is.")
    lists: ["sinks", "sources", "audioExtras"]
    pollMs: 15000

    readonly property var extras: backend.lists.audioExtras || ({})
    function percent(v) { return qsTr("%1%").arg(Math.round(v).toLocaleString(Qt.locale(), 'f', 0)) }

    SettingsGroup {
        title: qsTr("Output")
        ChoiceRow {
            setting: "sound.output"
            label: qsTr("Play sound through")
            menuWidth: 300
            options: (backend.lists.sinks || []).map(d => ({ value: d.name, text: d.description }))
        }
        SliderRow {
            setting: "sound.outputVolume"
            label: qsTr("Output volume")
            to: 100
            live: true
            format: page.percent
        }
        ToggleRow {
            setting: "sound.outputMuted"
            label: qsTr("Mute")
        }
    }

    SettingsGroup {
        title: qsTr("Input")
        ChoiceRow {
            setting: "sound.input"
            label: qsTr("Listen through")
            menuWidth: 300
            options: (backend.lists.sources || []).map(d => ({ value: d.name, text: d.description }))
        }
        SliderRow {
            setting: "sound.inputVolume"
            label: qsTr("Input volume")
            to: 100
            live: true
            format: page.percent
        }
        ToggleRow {
            setting: "sound.inputMuted"
            label: qsTr("Mute")
        }
    }

    SettingsGroup {
        visible: page.extras.tuningMatched === true
        title: qsTr("Speaker Tuning")
        footer: qsTr("Plays the built-in speakers through the acoustic profile matched to %1.").arg(page.extras.tuningName || "")
        ToggleRow {
            setting: "sound.speakerTuning"
            label: qsTr("Laptop speaker tuning")
        }
    }

    SettingsGroup {
        visible: page.extras.mv7Connected === true
        title: qsTr("Shure MV7+ Microphone")
        footer: qsTr("Controls the microphone's onboard DSP directly.")
        ChoiceRow {
            setting: "sound.mv7Mode"
            label: qsTr("Level mode")
            options: [
                { value: "auto", text: qsTr("Auto level") },
                { value: "manual", text: qsTr("Manual") }
            ]
        }
        SliderRow {
            visible: backend.values["sound.mv7Mode"] === "manual"
            setting: "sound.mv7Gain"
            label: qsTr("Gain")
            from: 0; to: 36; stepSize: 1
            format: v => qsTr("%1 dB").arg(Math.round(v).toLocaleString(Qt.locale(), 'f', 0))
        }
        SliderRow {
            setting: "sound.mv7Tone"
            label: qsTr("Tone")
            from: -100; to: 100; stepSize: 5
            fromText: qsTr("Dark"); toText: qsTr("Bright")
            format: v => Math.round(v).toLocaleString(Qt.locale(), 'f', 0)
        }
        ChoiceRow {
            setting: "sound.mv7Hpf"
            label: qsTr("High-pass filter")
            options: [
                { value: "off", text: qsTr("Off") },
                { value: "75", text: qsTr("75 Hz") },
                { value: "150", text: qsTr("150 Hz") }
            ]
        }
        ToggleRow { setting: "sound.mv7Denoiser"; label: qsTr("Real-time denoiser") }
        ToggleRow { setting: "sound.mv7Popper"; label: qsTr("Popper stopper") }
        ToggleRow {
            visible: backend.values["sound.mv7Mode"] === "manual"
            setting: "sound.mv7Limiter"
            label: qsTr("Limiter")
        }
        ChoiceRow {
            visible: backend.values["sound.mv7Mode"] === "manual"
            setting: "sound.mv7Compressor"
            label: qsTr("Compressor")
            options: [
                { value: "off", text: qsTr("Off") },
                { value: "light", text: qsTr("Light") },
                { value: "medium", text: qsTr("Medium") },
                { value: "heavy", text: qsTr("Heavy") }
            ]
        }
    }
}

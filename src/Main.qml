import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import "qml"

ApplicationWindow {
    id: win
    width: 1000
    height: 720
    minimumWidth: 760
    minimumHeight: 520
    visible: true
    title: qsTr("Settings")
    color: ui.bg
    font.family: ui.font
    font.pixelSize: ui.body

    Material.theme: theme.dark ? Material.Dark : Material.Light
    Material.accent: theme.accent
    Material.background: ui.bg
    Material.foreground: ui.fg
    Material.roundedScale: theme.radius

    // Colors, type, and spacing, taken from the Omarchy shell's own design
    // tokens (shell/Commons/Style.qml) and the current theme, so the window
    // looks like the shell's Wi-Fi and Bluetooth panels.
    QtObject {
        id: ui
        readonly property var c: theme.colors
        readonly property color fg: c.foreground || (theme.dark ? "#cacccc" : "#2e3440")
        readonly property color bg: c.background || (theme.dark ? "#101315" : "#eff1f5")
        readonly property color accent: theme.accent
        readonly property color urgent: c.red || "#a55555"
        readonly property color muted: Qt.darker(fg, theme.dark ? 1.4 : 0.7)
        readonly property color muted2: Qt.darker(fg, theme.dark ? 1.5 : 0.65)
        readonly property color normalFill: alpha(fg, 0.04)
        readonly property color hoverFill: alpha(fg, 0.08)
        readonly property color selectedFill: alpha(fg, 0.18)
        readonly property color pressedFill: alpha(fg, 0.22)
        readonly property color normalBorder: alpha(fg, 0.4)
        readonly property color separator: alpha(fg, 0.12)
        function alpha(color, a) { return Qt.rgba(color.r, color.g, color.b, a) }

        readonly property string font: theme.fontFamily
        readonly property string iconFont: "JetBrainsMono Nerd Font"
        // The shell's type scale, anchored at its 12px base and following
        // the text size picked in Omarchy.
        readonly property real scale: theme.textSize / 12
        function s(px) { return Math.round(px * scale) }
        readonly property int caption: Math.round(theme.textSize * 0.833)
        readonly property int small: Math.round(theme.textSize * 0.917)
        readonly property int body: theme.textSize
        readonly property int title: Math.round(theme.textSize * 1.167)
        readonly property int heading: Math.round(theme.textSize * 1.333)
        readonly property int display: theme.textSize * 2
        readonly property int icon: title
        readonly property int controlHeight: s(28)
        readonly property int rowHeight: s(36)
    }

    readonly property var caps: backend.lists.capabilities || ({})

    // The sidebar, by purpose: network, system, personalization, desktop,
    // devices, then privacy & security. A hairline separates each group.
    readonly property var panes: [
        { id: "wifi", group: 0, title: qsTr("Wi-Fi"), glyph: "\u{F05A9}", show: caps.wifi !== false,
          keywords: qsTr("network internet wireless password") },
        { id: "ethernet", group: 0, title: qsTr("Ethernet"), glyph: "\u{F0200}", show: caps.ethernet === true,
          keywords: qsTr("network wired ethernet cable lan dhcp static ip dns speed test") },
        { id: "bluetooth", group: 0, title: qsTr("Bluetooth"), glyph: "\u{F00AF}", show: caps.bluetooth !== false,
          keywords: qsTr("headphones speaker mouse pair devices") },
        { id: "vpn", group: 0, title: qsTr("VPN"), glyph: "\u{F0582}", show: true,
          keywords: qsTr("vpn tailscale wireguard openvpn private network tunnel") },
        { id: "general", group: 1, title: qsTr("General"), glyph: "\u{F0493}", show: true,
          keywords: qsTr("about update language region formats edition date time zone clock default apps browser terminal editor name login items startup web apps file types backup export import") },
        { id: "notifications", group: 1, title: qsTr("Notifications"), glyph: "\u{F009A}", show: true,
          keywords: qsTr("do not disturb focus alerts") },
        { id: "power", group: 1, title: caps.battery ? qsTr("Battery") : qsTr("Power"), glyph: caps.battery ? "\u{F0079}" : "\u{F0241}",
          show: true, keywords: qsTr("battery charge limit health power profile performance energy suspend") },
        { id: "storage", group: 1, title: qsTr("Storage"), glyph: "\u{F02CA}", show: true,
          keywords: qsTr("storage disk space free full folders snapshots snapper package cache") },
        { id: "software", group: 1, title: qsTr("Apps"), glyph: "\u{F003B}", show: true,
          keywords: qsTr("apps install remove uninstall software packages aur cli browser editor terminal gaming steam development ai coding agents dictation appimage appimages") },
        { id: "plugins", group: 1, title: qsTr("Plugins"), glyph: "\u{F0431}", show: true,
          keywords: qsTr("plugins extensions widgets enable disable update install") },
        { id: "agents", group: 1, title: caps.voice ? qsTr("Agents & Voice") : qsTr("Agents"), glyph: "\u{F06A9}", show: true,
          keywords: qsTr("agents claude codex grok subscriptions accounts instructions models local ai voice brain halo ribbons") },
        { id: "appearance", group: 2, title: qsTr("Appearance"), glyph: "\u{F03D8}", show: true,
          keywords: qsTr("theme icons icon sets dark light color font text size corners transparency animations") },
        { id: "wallpaper", group: 2, title: qsTr("Wallpaper"), glyph: "\u{F02E9}", show: true,
          keywords: qsTr("background desktop picture image") },
        { id: "fonts", group: 2, title: qsTr("Fonts"), glyph: "\u{F06D6}", show: true,
          keywords: qsTr("font fonts monospace text size install cjk chinese japanese korean") },
        { id: "desktop", group: 3, title: qsTr("Desktop & Dock"), glyph: "\u{F056E}", show: true,
          keywords: qsTr("dock visibility background windows gaps layout tiling focus pointer full screen resize columns") },
        { id: "bar", group: 3, title: qsTr("Bar"), glyph: "\u{F06EB}", show: true,
          keywords: qsTr("bar top panel widgets arrange order clock tray position height opacity weather indicators") },
        { id: "menu", group: 3, title: qsTr("Omarchy Menu"), glyph: "\u{F035C}", show: true,
          keywords: qsTr("omarchy menu hide items sections launcher entries") },
        { id: "displays", group: 4, title: qsTr("Displays"), glyph: "\u{F0379}", show: true,
          keywords: qsTr("monitor resolution refresh rate scale night shift brightness rotation") },
        { id: "sound", group: 4, title: qsTr("Sound"), glyph: "\u{F057E}", show: true,
          keywords: qsTr("volume output input microphone speakers headphones mute tuning mv7 shure") },
        { id: "camera", group: 4, title: qsTr("Camera"), glyph: "\u{F0100}", show: caps.camera === true,
          keywords: qsTr("camera webcam video privacy tuning brightness contrast saturation warmth") },
        { id: "keyboard", group: 4, title: qsTr("Keyboard"), glyph: "\u{F030C}", show: true,
          keywords: qsTr("layout input sources repeat caps lock compose top row function media keys shortcuts keybindings") },
        { id: "pointer", group: 4, title: caps.touchpad ? qsTr("Mouse & Trackpad") : qsTr("Mouse"), glyph: "\u{F037D}",
          show: true, keywords: qsTr("mouse trackpad touchpad scroll speed tap click gestures") },
        { id: "printers", group: 4, title: qsTr("Printers"), glyph: "\u{F042A}", show: true,
          keywords: qsTr("printer print cups test page scanner") },
        { id: "lock", group: 5, title: qsTr("Lock Screen"), glyph: "\u{F033E}", show: true,
          keywords: qsTr("idle screensaver lock sleep awake") },
        { id: "security", group: 5, title: qsTr("Login & Security"), glyph: "\u{F0237}", show: true,
          keywords: qsTr("password passwordless login secure boot tpm fingerprint security key ssh github encryption") },
        { id: "firewall", group: 5, title: qsTr("Firewall"), glyph: "\u{F0498}", show: true,
          keywords: qsTr("firewall ufw ports block allow incoming security") },
    ]

    function paneById(id) { return panes.find(p => p.id === id) }

    // The pages inside panes, so searching finds them too: "agent" lists
    // General › Default Apps under General, and opens it.
    readonly property var subPages: [
        { pane: "general", page: "GeneralAbout", title: qsTr("About"), glyph: "\u{F02FC}",
          keywords: qsTr("computer name hostname model processor memory graphics disk version"), settings: ["general.hostname"] },
        { pane: "general", page: "GeneralUpdate", title: qsTr("Software Update"), glyph: "\u{F06B0}",
          keywords: qsTr("update upgrade channel firmware themes icons games clock sync") },
        { pane: "general", page: "GeneralLanguage", title: qsTr("Language & Region"), glyph: "\u{F05CA}",
          keywords: qsTr("language region formats edition china global keyboard input methods"),
          settings: ["general.language", "general.formats"] },
        { pane: "general", page: "GeneralDateTime", title: qsTr("Date & Time"), glyph: "\u{F0954}",
          keywords: qsTr("date time zone clock 24-hour automatic"),
          settings: ["general.timezone", "general.autoTime", "general.clockFormat", "general.clockVerticalFormat"] },
        { pane: "general", page: "GeneralLoginItems", title: qsTr("Login Items"), glyph: "\u{F0463}",
          keywords: qsTr("startup autostart login apps commands") },
        { pane: "general", page: "GeneralWebApps", title: qsTr("Web Apps"), glyph: "\u{F059F}",
          keywords: qsTr("web apps websites sites") },
        { pane: "general", page: "GeneralApps", title: qsTr("Default Apps"), glyph: "\u{F003B}",
          keywords: qsTr("default browser terminal editor coding agent dictation file types open with"),
          settings: ["general.browser", "general.terminal", "general.editor", "general.agent", "general.dictation"] },
        { pane: "general", page: "GeneralHooks", title: qsTr("Hooks"), glyph: "\u{F0BA3}",
          keywords: qsTr("hooks scripts run after update theme font boot battery") },
        { pane: "general", page: "GeneralTroubleshooting", title: qsTr("Troubleshooting"), glyph: "\u{F0BC6}",
          keywords: qsTr("restart reset refresh configs dock browser hardware check rollcall bios uefi kernel start over") },
        { pane: "general", page: "GeneralSync", title: qsTr("Sync"), glyph: "\u{F04E6}",
          keywords: qsTr("sync github repository backup another computer dotfiles packages apps restore") },
        { pane: "general", page: "GeneralSettingsApp", title: qsTr("Changes & Backup"), glyph: "\u{F006F}",
          keywords: qsTr("changes backup export import reset settings shortcut"),
          settings: ["integration.menuPlace", "integration.menuEntry"] },
        { pane: "appearance", page: "AppearanceThemes", title: qsTr("Themes"), glyph: "\u{F03D8}",
          keywords: qsTr("themes install remove git gallery") },
        { pane: "appearance", page: "AppearanceIcons", title: qsTr("Icon Sets"), glyph: "\u{F0831}",
          keywords: qsTr("icons icon sets papercraft arcade original"), settings: ["appearance.icons"] },
        { pane: "desktop", page: "DesktopRules", title: qsTr("Window Rules"), glyph: "\u{F05B2}",
          keywords: qsTr("window rules floating workspace size app") },
        { pane: "keyboard", page: "KeyboardShortcuts", title: qsTr("Keyboard Shortcuts"), glyph: "\u{F030C}",
          keywords: qsTr("shortcuts keybindings bindings hotkeys keys") },
    ]

    // Labels of every setting by pane, in the current language, so searching
    // for "repeat" or "night" finds the pane that has it.
    readonly property var settingLabels: {
        const _ = translator.language
        const byPane = {}
        for (const s of backend.index)
            byPane[s.pane] = (byPane[s.pane] || "") + " " + qsTranslate("Setting", s.label) + " " + s.label
        return byPane
    }

    property string query: ""
    readonly property string needle: query.trim().toLowerCase()
    function found(text) { return text.toLowerCase().indexOf(needle) >= 0 }
    function labelsOf(ids) {
        return (ids || []).map(id => { const s = backend.index.find(x => x.id === id); return s ? qsTranslate("Setting", s.label) + " " + s.label : "" }).join(" ")
    }
    // What the Apps pane offers, once someone searches, so "steam" finds it.
    onNeedleChanged: {
        if (needle.length < 2) return
        if (!backend.lists.software) backend.load("software")
        if (!backend.lists.appimages) backend.load("appimages")
    }
    readonly property var apps: (backend.lists.software || []).filter(i => i.category !== "tools")
    readonly property var appImages: (backend.lists.appimages || []).filter(a => a.location !== "downloads")

    // The sidebar: every pane, or while searching, the panes that match and
    // under each the pages and apps inside it that do.
    readonly property var visiblePanes: {
        const _ = translator.language
        const out = []
        for (const p of panes) {
            if (!p.show) continue
            if (needle.length === 0) { out.push(p); continue }
            const subs = subPages.filter(sp => sp.pane === p.id && found(sp.title + " " + sp.keywords + " " + labelsOf(sp.settings)))
                .map(sp => ({ id: p.id, group: p.group, title: sp.title, glyph: sp.glyph, page: sp.page }))
            const items = needle.length < 2 || p.id !== "software" ? []
                : apps.filter(a => found(a.label + " " + a.key + " " + (a.package || ""))).slice(0, 8)
                      .map(a => ({ id: p.id, group: p.group, title: a.label, glyph: a.icon, glyphFamily: a.iconFont, page: "" , item: true }))
                      .concat(appImages.filter(a => found(a.name)).slice(0, 8)
                      .map(a => ({ id: p.id, group: p.group, title: a.name, glyph: a.icon ? "" : "\u{F03D7}",
                                   iconSource: a.icon ? "file://" + a.icon : "", page: "", item: true })))
            if (found(p.title + " " + p.keywords + " " + (settingLabels[p.id] || "")) || subs.length > 0 || items.length > 0)
                out.push(p)
            for (const x of subs.concat(items)) out.push(x)
        }
        return out
    }
    // Opens a pane, or a page inside one, from the sidebar.
    function open(entry) {
        if (entry.page) { subParams = {}; go(entry.id, entry.page, entry.title) }
        else go(entry.id)
    }
    function isNested(entry) { return !!entry.page || !!entry.item }

    // Where we are: a pane, and optionally a page inside it (General > About).
    property string pane: "wifi"
    property string sub: ""
    property string subTitle: ""
    // What a sub-page was opened for (Settings > Choose Keys opens Shortcuts
    // ready to add one for Settings).
    property var subParams: ({})
    property var backStack: []
    property var forwardStack: []

    // Where the page was scrolled, so going back returns there.
    function here() {
        const y = pageLoader.item && pageLoader.item.flick ? pageLoader.item.flick.contentY : 0
        return { pane: pane, sub: sub, subTitle: subTitle, y: y, params: subParams }
    }
    property real pendingY: 0
    function go(paneId, subPage, subPageTitle, record, y) {
        if (paneId === pane && (subPage || "") === sub)
            return
        if (record !== false) {
            backStack = backStack.concat([here()])
            forwardStack = []
        }
        pendingY = y || 0
        pane = paneId
        sub = subPage || ""
        subTitle = subPageTitle || ""
    }
    // The first row matching the search on a page is scrolled to once, not
    // again every time something re-renders.
    property string revealedFor: ""
    function revealRow(row) {
        const key = pane + "|" + sub + "|" + query
        if (key === revealedFor || !row.visible || !pageLoader.item || !pageLoader.item.reveal)
            return
        revealedFor = key
        pageLoader.item.reveal(row)
    }

    function openSub(page, pageTitle, params) {
        subParams = params || {}
        // The same page for something else (another widget's options).
        if (page === sub) { subTitle = pageTitle; return }
        go(pane, page, pageTitle)
    }
    function back() {
        if (backStack.length === 0) return
        const to = backStack[backStack.length - 1]
        forwardStack = forwardStack.concat([here()])
        backStack = backStack.slice(0, -1)
        subParams = to.params || {}
        go(to.pane, to.sub, to.subTitle, false, to.y)
    }
    function forward() {
        if (forwardStack.length === 0) return
        const to = forwardStack[forwardStack.length - 1]
        backStack = backStack.concat([here()])
        forwardStack = forwardStack.slice(0, -1)
        subParams = to.params || {}
        go(to.pane, to.sub, to.subTitle, false, to.y)
    }

    // A page's short name in links: its component name without the pane's
    // (GeneralDateTime is general/datetime, KeyboardShortcuts is keyboard/shortcuts).
    function pageSlug(sp) {
        const prefix = sp.pane.toLowerCase()
        const name = sp.page.toLowerCase()
        return name.indexOf(prefix) === 0 && name.length > prefix.length ? name.slice(prefix.length) : name
    }
    // Opens what `omasettings open <pane>[/<page>]` names, from the command
    // line or from another launch while this window is open. Anything it
    // doesn't know opens the pane, or leaves the window where it is.
    function openTarget(target, record) {
        const parts = String(target || "").trim().toLowerCase().split("/")
        const paneId = parts[0]
        if (!paneId || !paneById(paneId))
            return
        const sp = parts[1] ? subPages.find(s => s.pane === paneId
                                                && (pageSlug(s) === parts[1] || s.page.toLowerCase() === parts[1])) : null
        // A fresh look, not the search that was typed in the window before.
        if (search.text.length > 0) search.text = ""
        if (sp) { subParams = {}; go(paneId, sp.page, sp.title, record) }
        else go(paneId, "", "", record)
    }

    Connections {
        target: backend
        function onOpenRequested(target) { win.openTarget(target) }
    }

    // Every pane and page as an entry under Settings in the Omarchy menu, and
    // for its search (off until switched on in Omarchy Menu): its title and
    // keywords in the language in use, and in English too, so either finds it.
    function menuSearchEntries() {
        const terms = (title, keywords) => {
            const out = []
            for (const t of [translator.english(title), keywords || "", translator.english(keywords || "")])
                if (t && t !== title && out.indexOf(t) < 0) out.push(t)
            return out
        }
        const out = []
        for (const p of panes) {
            if (!p.show) continue
            out.push({ id: p.id, target: p.id, icon: p.glyph, label: p.title, searchTerms: terms(p.title, p.keywords) })
            for (const sp of subPages.filter(s => s.pane === p.id))
                out.push({ id: p.id + "." + pageSlug(sp), target: p.id + "/" + pageSlug(sp), icon: sp.glyph,
                           label: sp.title, searchTerms: terms(sp.title, sp.keywords) })
        }
        return out
    }
    readonly property bool menuSearchOn: !!(backend.lists.menuSearch || {}).on
    function setMenuSearch(on) {
        backend.act("menu.searchEntries", [on ? menuSearchEntries() : [], qsTr("Settings")], ["menuSearch", "menuCustom"])
    }
    // While it's on, the entries follow the language and what this computer
    // has (Battery or Power); writing the same entries again changes nothing.
    Timer {
        id: menuSearchSync
        interval: 1500
        onTriggered: if (win.menuSearchOn) win.setMenuSearch(true)
    }
    onMenuSearchOnChanged: if (menuSearchOn) menuSearchSync.restart()
    onCapsChanged: menuSearchSync.restart()
    Connections {
        target: translator
        function onChanged() { menuSearchSync.restart() }
    }

    Component.onCompleted: {
        backend.load("capabilities")
        backend.load("menuSearch")
        // Where the window opens isn't somewhere to go back to.
        openTarget(initialPane, false)
    }

    property bool helpVisible: false

    function typing() {
        const item = win.activeFocusItem
        return item && (item instanceof TextInput || item instanceof TextEdit) && !item.readOnly
    }

    Shortcut { sequence: "?"; context: Qt.ApplicationShortcut; onActivated: win.helpVisible = !win.helpVisible }
    Shortcut { sequences: ["Q", StandardKey.Quit]; context: Qt.ApplicationShortcut; onActivated: Qt.quit() }
    Shortcut { sequences: [StandardKey.Find, "/"]; context: Qt.ApplicationShortcut; onActivated: { search.forceActiveFocus(); search.selectAll() } }
    Shortcut { sequences: [StandardKey.Undo]; context: Qt.ApplicationShortcut; enabled: !win.typing(); onActivated: backend.undo() }
    Shortcut { sequences: [StandardKey.Redo, "Ctrl+Shift+Z"]; context: Qt.ApplicationShortcut; enabled: !win.typing(); onActivated: backend.redo() }
    Shortcut { sequences: ["Alt+Left", "Ctrl+["]; context: Qt.ApplicationShortcut; onActivated: win.back() }
    Shortcut { sequences: ["Alt+Right", "Ctrl+]"]; context: Qt.ApplicationShortcut; onActivated: win.forward() }
    Shortcut { sequence: "Ctrl+E"; context: Qt.ApplicationShortcut; onActivated: if (pageLoader.item && pageLoader.item.openConfig) pageLoader.item.openConfig() }
    Shortcut { sequences: ["Ctrl+R", "F5"]; context: Qt.ApplicationShortcut; onActivated: { if (pageLoader.item) pageLoader.item.reload(); backend.load("capabilities") } }
    Shortcut {
        sequence: "Escape"
        context: Qt.ApplicationShortcut
        onActivated: {
            if (win.helpVisible) win.helpVisible = false
            else if (win.query.length > 0) { search.text = ""; sidebar.forceActiveFocus() }
            else if (win.sub.length > 0) win.back()
        }
    }
    Shortcut { sequence: "Ctrl+Down"; context: Qt.ApplicationShortcut; onActivated: sidebar.step(1) }
    Shortcut { sequence: "Ctrl+Up"; context: Qt.ApplicationShortcut; onActivated: sidebar.step(-1) }

    // Right-to-left languages mirror the window; the Translator sets the
    // application's layout direction.
    Item {
        anchors.fill: parent
        LayoutMirroring.enabled: Qt.application.layoutDirection === Qt.RightToLeft
        LayoutMirroring.childrenInherit: true

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // ---- Sidebar ------------------------------------------------------
            Rectangle {
                Layout.fillHeight: true
                // Narrower in a narrow window, so the page keeps its room.
                Layout.preferredWidth: Math.round(Math.min(ui.s(220), Math.max(ui.s(150), win.width * 0.28)))
                color: ui.bg

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: ui.s(12)
                    anchors.topMargin: ui.s(14)
                    spacing: ui.s(10)

                    Item {
                        Layout.fillWidth: true
                        implicitHeight: search.implicitHeight
                        OmaField {
                            id: search
                            anchors.left: parent.left
                            anchors.right: parent.right
                            // The sidebar's search stands a little taller
                            // than the fields in a page.
                            implicitHeight: ui.controlHeight + ui.s(4)
                            // Room for the search glyph on both sides, so it
                            // clears the text in either reading direction.
                            leftPadding: ui.s(18) + searchGlyph.width
                            rightPadding: ui.s(18) + searchGlyph.width
                            placeholderText: qsTr("Search")
                            onTextChanged: win.query = text
                            Keys.onDownPressed: sidebar.forceActiveFocus()
                            Keys.onReturnPressed: {
                                if (win.visiblePanes.length > 0) {
                                    win.open(win.visiblePanes[0])
                                    sidebar.forceActiveFocus()
                                }
                            }
                            Accessible.name: qsTr("Search settings")
                        }
                        PaneIcon {
                            id: searchGlyph
                            glyph: "\u{F0349}"
                            tint: ui.muted
                            size: ui.body
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: ui.s(10)
                        }
                    }

                    ListView {
                        id: sidebar
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        focus: true
                        model: win.visiblePanes
                        currentIndex: {
                            const atSub = win.visiblePanes.findIndex(p => !!p.page && p.id === win.pane && p.page === win.sub)
                            return atSub >= 0 ? atSub : win.visiblePanes.findIndex(p => !win.isNested(p) && p.id === win.pane)
                        }
                        keyNavigationEnabled: false
                        boundsBehavior: Flickable.StopAtBounds
                        // 23 panes are more than a window's height shows, so
                        // the list says it scrolls, and keeps the pane in view.
                        ScrollBar.vertical: OmaScrollBar {}
                        onCurrentIndexChanged: if (currentIndex >= 0) Qt.callLater(() => positionViewAtIndex(currentIndex, ListView.Contain))
                        Keys.onPressed: event => {
                            const page = Math.max(1, Math.floor(height / ui.s(30)) - 1)
                            if (event.key === Qt.Key_Home) win.open(win.visiblePanes[0])
                            else if (event.key === Qt.Key_End) win.open(win.visiblePanes[win.visiblePanes.length - 1])
                            else if (event.key === Qt.Key_PageDown) step(page)
                            else if (event.key === Qt.Key_PageUp) step(-page)
                            else return
                            event.accepted = true
                        }

                        function step(delta) {
                            const n = win.visiblePanes.length
                            if (n === 0) return
                            const i = Math.max(0, Math.min(n - 1, (currentIndex < 0 ? 0 : currentIndex + delta)))
                            win.open(win.visiblePanes[i])
                        }
                        Keys.onDownPressed: step(1)
                        Keys.onUpPressed: step(-1)
                        Keys.onRightPressed: if (pageLoader.item) pageLoader.item.nextItemInFocusChain(true).forceActiveFocus()

                        delegate: Item {
                            id: item
                            required property var modelData
                            required property int index
                            readonly property bool selected: index === sidebar.currentIndex
                            // A page or app inside the pane above, found by search.
                            readonly property bool nested: win.isNested(modelData)
                            // A hairline between groups, as in the shell's menus.
                            readonly property bool gap: index > 0 && win.visiblePanes[index - 1].group !== modelData.group
                            // Clear of the scroll bar when the list has one.
                            width: ListView.view.width - (sidebar.contentHeight > sidebar.height ? ui.s(12) : 0)
                            height: ui.s(30) + (gap ? ui.s(9) : 0)

                            Rectangle {
                                visible: item.gap
                                anchors.left: parent.left
                                anchors.right: parent.right
                                y: ui.s(4)
                                height: 1
                                color: ui.separator
                            }
                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: ui.s(30)
                                radius: theme.radius
                                color: item.selected ? ui.hoverFill : hover.hovered ? ui.normalFill : "transparent"
                                border.width: item.selected && sidebar.activeFocus ? 1 : 0
                                border.color: ui.alpha(ui.fg, 0.25)

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: item.nested ? ui.s(30) : ui.s(10)
                                    anchors.rightMargin: ui.s(10)
                                    spacing: ui.s(10)
                                    PaneIcon {
                                        visible: !item.modelData.iconSource
                                        glyph: item.modelData.glyph || ""
                                        family: item.modelData.glyphFamily || ""
                                        size: item.nested ? ui.small : ui.icon
                                        tint: item.selected ? ui.accent : item.nested ? ui.muted : ui.fg
                                        Layout.preferredWidth: ui.s(18)
                                    }
                                    // An AppImage's own icon.
                                    Image {
                                        visible: !!item.modelData.iconSource
                                        source: item.modelData.iconSource || ""
                                        Layout.preferredWidth: ui.s(18)
                                        Layout.preferredHeight: ui.small
                                        sourceSize.width: ui.s(36)
                                        sourceSize.height: ui.s(36)
                                        fillMode: Image.PreserveAspectFit
                                        asynchronous: true
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: item.modelData.title
                                        horizontalAlignment: Text.AlignLeft
                                        color: item.selected ? ui.accent : item.nested ? ui.muted : ui.fg
                                        font.family: ui.font
                                        font.pixelSize: item.nested ? ui.small : ui.body
                                        elide: Text.ElideRight
                                        textFormat: Text.PlainText
                                    }
                                }
                                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: { win.open(item.modelData); sidebar.forceActiveFocus() } }
                            }
                        }
                    }

                    // A fade over the last rows while there are more below.
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.topMargin: -ui.s(10) - height
                        height: ui.s(28)
                        visible: !sidebar.atYEnd
                        gradient: Gradient {
                            GradientStop { position: 0; color: ui.alpha(ui.bg, 0) }
                            GradientStop { position: 1; color: ui.bg }
                        }
                    }

                    Text {
                        visible: win.visiblePanes.length === 0
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: qsTr("No results for “%1”").arg(win.query)
                        color: ui.muted
                        font.family: ui.font
                        font.pixelSize: ui.small
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                    }

                    // Which Settings this is, under the list.
                    Text {
                        Layout.fillWidth: true
                        text: qsTr("Settings %1").arg(Qt.application.version)
                        horizontalAlignment: Text.AlignHCenter
                        color: ui.muted2
                        font.family: ui.font
                        font.pixelSize: ui.caption
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                }

                Rectangle {
                    anchors.right: parent.right
                    width: 1
                    height: parent.height
                    color: ui.separator
                }
            }

            // ---- Detail -------------------------------------------------------
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0

                // Back, forward, and where you are.
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: ui.s(48)
                    Layout.leftMargin: ui.s(12)
                    Layout.rightMargin: ui.s(12)
                    spacing: ui.s(4)

                    OmaButton {
                        glyph: Qt.application.layoutDirection === Qt.RightToLeft ? "\u{F0142}" : "\u{F0141}"
                        bordered: false
                        enabled: win.backStack.length > 0
                        onClicked: win.back()
                        tooltip: qsTr("Back")
                    }
                    OmaButton {
                        glyph: Qt.application.layoutDirection === Qt.RightToLeft ? "\u{F0141}" : "\u{F0142}"
                        bordered: false
                        enabled: win.forwardStack.length > 0
                        onClicked: win.forward()
                        tooltip: qsTr("Forward")
                    }
                    Text {
                        Layout.fillWidth: true
                        Layout.leftMargin: ui.s(6)
                        text: win.sub.length > 0 ? win.subTitle : (win.paneById(win.pane) || {}).title || ""
                        horizontalAlignment: Text.AlignLeft
                        color: ui.fg
                        font.family: ui.font
                        font.pixelSize: ui.body
                        font.bold: true
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                    }
                    OmaButton {
                        glyph: "\u{F054C}"
                        bordered: false
                        visible: backend.canUndo
                        onClicked: backend.undo()
                        tooltip: qsTr("Undo the last change (Ctrl+Z)")
                    }
                    OmaButton {
                        text: "?"
                        bordered: false
                        onClicked: win.helpVisible = true
                        tooltip: qsTr("Keyboard shortcuts (?)")
                    }
                    // Closes the app with the mouse, the same as Q.
                    OmaButton {
                        glyph: "\u{F0156}"
                        bordered: false
                        onClicked: Qt.quit()
                        tooltip: qsTr("Quit")
                    }
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: ui.separator }

                Loader {
                    id: pageLoader
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    source: {
                        const page = win.sub.length > 0 ? win.sub
                                   : "Pane" + win.pane.charAt(0).toUpperCase() + win.pane.slice(1)
                        return "qrc:/qml/" + page + ".qml"
                    }
                    onLoaded: if (item && item.restoreY !== undefined && win.pendingY > 0) item.restoreY = win.pendingY
                }

                // Errors are said in the window, never swallowed.
                Rectangle {
                    id: banner
                    Layout.fillWidth: true
                    Layout.margins: ui.s(12)
                    visible: backend.message.length > 0
                    implicitHeight: bannerRow.implicitHeight + ui.s(16)
                    radius: theme.radius
                    color: ui.alpha(ui.urgent, 0.12)
                    border.color: ui.urgent
                    border.width: 1

                    RowLayout {
                        id: bannerRow
                        anchors.fill: parent
                        anchors.margins: ui.s(8)
                        anchors.leftMargin: ui.s(12)
                        spacing: ui.s(10)
                        PaneIcon { glyph: "\u{F0026}"; tint: ui.urgent }
                        Text {
                            Layout.fillWidth: true
                            text: backend.message
                            horizontalAlignment: Text.AlignLeft
                            color: ui.fg
                            font.family: ui.font
                            font.pixelSize: ui.body
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                        }
                        OmaButton {
                            glyph: "\u{F0156}"
                            bordered: false
                            onClicked: backend.dismissMessage()
                            tooltip: qsTr("Dismiss")
                        }
                    }
                }
            }
        }

        HelpOverlay {
            anchors.fill: parent
            visible: win.helpVisible
        }
    }
}

// Branding, default tools, security setup, and troubleshooting: mostly
// Omarchy's own setup commands, with the state each one leaves behind read
// back so the window can show it.

#include "store.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QJsonDocument>
#include <QJsonArray>
#include <QJsonObject>
#include <QSaveFile>
#include <QFile>
#include <QTemporaryDir>
#include "theme.h"
#include <QDir>
#include <QFileInfo>
#include <QSet>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QVariantMap>

static QString tr(const char *text) { return QCoreApplication::translate("Store", text); }

static QString readText(const QString &path) {
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
}

static QVariantList asVariants(const QStringList &list) {
    QVariantList out;
    for (const QString &s : list)
        out << s;
    return out;
}

static const QStringList agents{"local", "pi", "omp", "opencode", "ori", "claude", "codex", "grok", "openclaw", "agy",
                                "hermes", "copilot", "crush", "cursor-agent", "muse", "kimi", "qwen", "dsh", "mcode",
                                "freebuff", "kilo", "devin", "amp"};

void Store::buildSystem() {
    {
        Setting s;
        s.id = "general.agent"; s.pane = "general"; s.type = "choice"; s.label = "Coding agent";
        s.choices = asVariants(agents);
        s.read = [this] { return QVariant(output("omarchy-default-agent", {})); };
        // --select sets the default without launching it; an uninstalled CLI
        // agent is installed first in a terminal.
        s.write = [this](const QVariant &v) { return runOk("omarchy-default-agent", {"--select", v.toString()}, 20000); };
        add(s);
    }
    {
        Setting s;
        s.id = "general.dictation"; s.pane = "general"; s.type = "choice"; s.label = "Dictation";
        s.choices = asVariants({"hex", "superwhisper", "voxtype"});
        s.read = [this] { return QVariant(output("omarchy-default-dictation", {})); };
        // Choosing one runs its installer in a terminal, which outlives us.
        s.write = [this](const QVariant &v) { return launch("omarchy-default-dictation", {v.toString()}); };
        add(s);
    }
    {
        Setting s;
        s.id = "desktop.oneWindowRatio"; s.pane = "desktop"; s.type = "bool"; s.label = "Keep a lone window from stretching";
        s.read = [this] { return QVariant(flag("hypr/single-window-aspect-ratio.lua")); };
        s.write = [this](const QVariant &v) {
            return runOk("omarchy-hyprland-toggle", {"single-window-aspect-ratio", v.toBool() ? "on" : "off"});
        };
        add(s);
    }
    {
        Setting s;
        s.id = "bar.batteryPercentage"; s.pane = "bar"; s.type = "bool"; s.label = "Show battery percentage";
        s.read = [this] { return QVariant(output("omarchy-bar", {"get", "omarchy.power", "showPercentage"}) == "true"); };
        s.write = [this](const QVariant &v) {
            if ((output("omarchy-bar", {"get", "omarchy.power", "showPercentage"}) == "true") == v.toBool())
                return QString();
            return runOk("omarchy-shell", {"omarchy.power", "togglePercentage"});
        };
        add(s);
    }
    // The laptop's own screen: off or mirrored, by Omarchy's toggles, which
    // only flip, so they run only when the state differs.
    for (const QString &which : {QStringLiteral("disable"), QStringLiteral("mirror")}) {
        Setting s;
        s.id = which == "disable" ? "display.laptopScreen" : "display.mirror"; s.pane = "displays"; s.type = "bool";
        s.label = which == "disable" ? "Use the laptop's screen" : "Mirror the laptop's screen";
        const QString toggle = "hypr/internal-monitor-" + which + ".lua";
        const QString command = which == "disable" ? "omarchy-hyprland-monitor-internal" : "omarchy-hyprland-monitor-internal-mirror";
        const bool inverted = which == "disable";
        s.read = [this, toggle, inverted] { return QVariant(flag(toggle) != inverted); };
        s.write = [this, toggle, inverted, command](const QVariant &v) {
            if ((flag(toggle) != inverted) == v.toBool())
                return QString();
            return runOk(command, {"toggle"}, 15000);
        };
        add(s);
    }
    {
        Setting s;
        s.id = "general.clockVerticalFormat"; s.pane = "general"; s.type = "choice"; s.label = "Clock in a side bar";
        s.choices = asVariants({"HH\n—\nmm", "h\n—\nmm\nAP", "dd\nMMM\n'W'ww\n''yy", "HH\nmm"});
        s.read = [this] { return QVariant(output("omarchy-bar", {"get", "omarchy.clock", "verticalFormat"})); };
        s.write = [this](const QVariant &v) { return runOk("omarchy-bar", {"set", "omarchy.clock", "verticalFormat", v.toString()}); };
        add(s);
    }
    {
        Setting s;
        s.id = "fonts.cjk"; s.pane = "fonts"; s.type = "choice"; s.label = "Chinese, Japanese, and Korean text";
        s.choices = asVariants({"default", "jp", "kr", "sc", "tc", "hk"});
        s.read = [this] { return QVariant(output("omarchy-font-cjk", {}).toLower()); };
        // Restarts the shell, which takes a moment.
        s.write = [this](const QVariant &v) { return runOk("omarchy-font-cjk", {v.toString()}, 30000); };
        add(s);
    }
    for (const QString &field : {QStringLiteral("name"), QStringLiteral("email")}) {
        Setting s;
        s.id = field == "name" ? "security.gitName" : "security.gitEmail"; s.pane = "security"; s.type = "text";
        s.label = field == "name" ? "Name on your git commits" : "Email on your git commits";
        s.read = [this, field] { return QVariant(output("git", {"config", "--global", "user." + field})); };
        s.write = [this, field](const QVariant &v) {
            const QString value = v.toString().trimmed();
            if (value.isEmpty() || value.contains('\n'))
                return tr("Enter a value");
            static const QRegularExpression email(R"(^[^@\s]+@[^@\s]+$)");
            if (field == "email" && !email.match(value).hasMatch())
                return tr("That doesn't look like an email address");
            return runOk("omarchy-setup-git", {"--" + field, value}, 15000);
        };
        add(s);
    }
}

// A single-byte UEFI global boolean variable (4-byte attributes header + value).
static bool readEfiBool(const QString &name) {
    QFile f("/sys/firmware/efi/efivars/" + name + "-8be4df61-93ca-11d2-aa0d-00e098032b8c");
    if (!f.open(QIODevice::ReadOnly))
        return false;
    const QByteArray bytes = f.read(5);
    return bytes.size() == 5 && static_cast<unsigned char>(bytes[4]) == 1;
}

// The Nerd Fonts Omarchy's menu offers to install: name, package, and
// the family it switches to.
static const QList<QStringList> &fontCatalog() {
    static const QList<QStringList> fonts{
        {"cascadia", "Cascadia Mono", "ttf-cascadia-mono-nerd", "CaskaydiaMono Nerd Font"},
        {"meslo", "Meslo LG Mono", "ttf-meslo-nerd", "MesloLGL Nerd Font"},
        {"fira", "Fira Code", "ttf-firacode-nerd", "FiraCode Nerd Font"},
        {"victor", "Victor Code", "ttf-victor-mono-nerd", "VictorMono Nerd Font"},
        {"bitstream", "Bitstream Vera Code", "ttf-bitstream-vera-mono-nerd", "BitstromWera Nerd Font"},
        {"iosevka", "Iosevka", "ttf-iosevka-nerd", "Iosevka Nerd Font Mono"},
        {"maple", "Maple Mono CN", "maplemono-nf-cn-basic", "Maple Mono NF CN"},
    };
    return fonts;
}

QVariant Store::listSystem(const QString &name) {
    if (name == "security") {
        // omarchy-sudo-docker --configured fails once the account is in the
        // docker group. A session keeps the groups it started with, so this
        // one (and Settings) can differ from the account until a restart;
        // `id -Gn` with no user names the groups of this process.
        const bool dockerSudoless = !run("omarchy-sudo-docker", {"--configured"}).ok();
        const bool sessionHasDocker = output("id", {"-Gn"}).split(' ', Qt::SkipEmptyParts).contains("docker");
        const QString bootBackend = output("omarchy-boot-backend", {});
        const bool secureBootAvailable = run("omarchy-pkg-present", {"omarchy-boot-secure"}).ok()
            && (bootBackend == "systemd-boot" || run("omarchy-boot-switch", {"--available"}).ok());
        QString bootSwitchPhase;
        for (const QString &line : readText("/var/lib/omarchy/boot/state").split('\n'))
            if (line.startsWith("phase="))
                bootSwitchPhase = line.mid(6).trimmed();
        const QString pwlessCmd = hasOmarchyCommand("omarchy-security-passwordless-login")
            ? QStringLiteral("omarchy-security-passwordless-login")
            : QStringLiteral("omarchy-setup-security-passwordless-login");
        const QString sudoPwlessCmd = hasOmarchyCommand("omarchy-security-passwordless-sudo")
            ? QStringLiteral("omarchy-security-passwordless-sudo")
            : QStringLiteral("omarchy-sudo-passwordless");
        const bool tpmHardware = hasOmarchyCommand("omarchy-hw-tpm2") && run("omarchy-hw-tpm2", {}).ok();
        const bool tpmAvailable = hasOmarchyCommand("omarchy-security-tpm");
        const bool tpmEnabled = tpmAvailable && hasOmarchyCommand("omarchy-luks-tpm2")
            && run("omarchy-luks-tpm2", {"--active"}, 5000).ok();
        const bool sshTpmAgent = hasOmarchyCommand("omarchy-security-ssh-agent")
            && run("omarchy-security-ssh-agent", {"--active"}, 5000).ok();
        const bool sshPublishAvailable = hasOmarchyCommand("omarchy-security-ssh-publish");
        const bool githubAuth = hasOmarchyCommand("omarchy-authenticated-github")
            && run("omarchy-authenticated-github", {}, 5000).ok();
        const bool sshSyncActive = hasOmarchyCommand("omarchy-security-ssh-sync")
            && run("omarchy-security-ssh-sync", {"--active"}, 5000).ok();
        return QVariantMap{
            {"sshd", output("systemctl", {"is-enabled", "sshd"}) == "enabled"},
            {"fingerprint", run("omarchy-pkg-present", {"fprintd"}).ok()},
            {"fingerprintHardware", run("omarchy-hw-fingerprint", {}).ok()},
            {"fido2", run("omarchy-pkg-present", {"pam-u2f"}).ok()},
            {"docker", !QStandardPaths::findExecutable("docker").isEmpty()},
            {"dockerSudoless", dockerSudoless},
            {"dockerAfterRestart", dockerSudoless != sessionHasDocker},
            {"passwordlessSudo", run(sudoPwlessCmd, {"--active"}, 5000).ok()},
            {"passwordlessLogin", run(pwlessCmd, {"--active"}, 5000).ok()},
            {"tpmHardware", tpmHardware},
            {"tpmAvailable", tpmAvailable},
            {"tpmEnabled", tpmEnabled},
            {"sshTpmAgent", sshTpmAgent},
            {"sshPublishAvailable", sshPublishAvailable},
            {"githubAuth", githubAuth},
            {"sshSyncActive", sshSyncActive},
            {"bootBackend", bootBackend},
            {"secureBootAvailable", secureBootAvailable},
            {"secureBoot", readEfiBool("SecureBoot")},
            {"bootSwitchPhase", bootSwitchPhase}};
    }
    if (name == "system") {
        bool gameExtras = false;
        const QDir vibesDir(m_paths.home + "/Games/vibes");
        for (const QString &entry : vibesDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot))
            if (QFileInfo(vibesDir.filePath(entry + "/.git")).isDir()) {
                gameExtras = true;
                break;
            }
        const QString region = output("omarchy-region", {});
        return QVariantMap{
            {"haptics", run("omarchy-hw-dell-xps-haptic-touchpad", {}).ok()
                            && !QStandardPaths::findExecutable("dell-xps-touchpad-haptics").isEmpty()},
            {"themeExtras", run("omarchy-theme-extras", {}).ok()},
            {"iconExtras", run("omarchy-icons-extras", {}).ok()},
            {"gameExtras", gameExtras},
            {"tinyAvailable", hasOmarchyCommand("omarchy-system-tiny")},
            {"herdr", !QStandardPaths::findExecutable("herdr").isEmpty()},
            {"chromium", !QStandardPaths::findExecutable("chromium").isEmpty()},
            {"nvim", !QStandardPaths::findExecutable("nvim").isEmpty()},
            {"mise", !QStandardPaths::findExecutable("mise").isEmpty()},
            {"region", region.isEmpty() ? QStringLiteral("global") : region},
            {"kernel", output("omarchy-kernel", {"get"})},
            {"kernels", output("omarchy-kernel", {"list"}).split('\n', Qt::SkipEmptyParts)}};
    }
    if (name == "hardware") {
        return QVariantMap{
            {"laptop", run("omarchy-hw-laptop", {}).ok()},
            {"hybridGpu", run("omarchy-hw-hybrid-gpu", {}).ok()},
            {"hybridMode", readText("/etc/supergfxd.conf").contains("\"mode\": \"Hybrid\"")},
            {"wifiConnected", run("omarchy-network-wifi-connected", {}).ok()},
            {"sshAgent", run("systemctl", {"--user", "-q", "is-enabled", "gcr-ssh-agent.socket"}).ok()},
            {"keyboardTopRow", output("omarchy-device-keyboard-toprow", {})},
            {"uefi", QFileInfo("/sys/firmware/efi").isDir()}};
    }
    if (name == "reminders")
        return QJsonDocument::fromJson(run("omarchy-reminder", {"show", "--json"}).out).object().toVariantMap();
    if (name == "fontCatalog") {
        const QStringList installed = output("omarchy-font-list", {}, 10000).split('\n');
        QVariantList out;
        for (const QStringList &f : fontCatalog())
            out << QVariantMap{{"key", f[0]}, {"name", f[1]}, {"family", f[3]}, {"installed", installed.contains(f[3])}};
        return out;
    }
    if (name == "branding") {
        return QVariantMap{{"about", readText(m_paths.config + "/omarchy/branding/about.txt")},
                           {"screensaver", readText(m_paths.config + "/omarchy/branding/screensaver.txt")}};
    }
    return {};
}

QString Store::actSystem(const QString &action, const QVariantList &args) {
    const QString a0 = args.value(0).toString();
    if (action.startsWith("branding.")) {
        if (a0 != "about" && a0 != "screensaver")
            return tr("Unknown branding %1").arg(a0);
        const QString command = "omarchy-branding-" + a0;
        // Editing opens an editor and an image opens the file chooser; both
        // outlive the click.
        if (action == "branding.edit")
            return launch(command, {"text"});
        if (action == "branding.image")
            return launch(command, {"image"});
        if (action == "branding.reset")
            return runOk(command, {"reset"}, 15000);
    }
    if (action == "haptics.set") {
        if (!QStringList{"low", "mid", "high"}.contains(a0))
            return tr("Unknown strength %1").arg(a0);
        return runOk("dell-xps-touchpad-haptics", {"set", a0}, 10000);
    }
    if (action == "menu.addItem" || action == "menu.editItem" || action == "menu.removeItem")
        return menuItemAction(action, args.value(0).toMap());
    if (action == "menu.hide" || action == "menu.show" || action == "menu.hideInside" || action == "menu.showAll")
        return menuAction(action, a0);
    if (action == "reminder.set") {
        const int minutes = a0.toInt();
        const QString message = args.value(1).toString().trimmed();
        if (minutes < 1 || minutes > 1440)
            return tr("Reminders are 1 minute to 24 hours away");
        if (message.contains('\n'))
            return tr("Keep the message on one line");
        QStringList command{QString::number(minutes)};
        if (!message.isEmpty())
            command << message;
        return runOk("omarchy-reminder", command, 10000);
    }
    if (action == "reminder.clear")
        return runOk("omarchy-reminder", {"clear"}, 10000);
    if (action == "summon") {
        // Omarchy's own panels for these: they draw live results.
        static const QStringList panels{"omarchy.speedtest", "omarchy.disk-speedtest", "omarchy.wifiqr"};
        if (!panels.contains(a0))
            return tr("Unknown panel %1").arg(a0);
        return runOk("omarchy-shell", {"shell", "summon", a0}, 5000);
    }
    if (action == "plugin.clone") {
        static const QRegularExpression validId("^omarchy\\.[a-z0-9._-]+$");
        if (!validId.match(a0).hasMatch())
            return tr("Only Omarchy's own plugins can be copied");
        return runOk("omarchy-plugin-clone", {a0}, 30000);
    }
    if (action == "xcompose.edit")
        return act("edit", {"xcompose"});
    if (action == "restart.browser")
        return launch("omarchy-restart-browser", {});
    if (action == "restart.shell")
        return launch("omarchy-restart-shell", {});
    if (action == "restart.nightLight")
        return runOk("omarchy-restart-hyprsunset", {}, 15000);
    return tr("Unknown action %1").arg(action);
}

// Commands that run in a terminal, with an argument that must be one of a
// known set.
QStringList Store::terminalCommand(const QString &id) {
    // Security commands moved from omarchy-setup-security-* /
    // omarchy-remove-security-* to unified omarchy-security-* after 4.6.1.
    auto sec = [this](const QString &unified, const QStringList &unifiedArgs, const QStringList &legacy) {
        return hasOmarchyCommand(unified) ? (QStringList{unified} + unifiedArgs) : legacy;
    };
    if (id == "sshdSetup") return sec("omarchy-security-sshd", {}, {"omarchy-setup-security-sshd"});
    if (id == "sshdRemove") return sec("omarchy-security-sshd", {"--disable"}, {"omarchy-remove-security-sshd"});
    if (id == "fingerprintRemove") return sec("omarchy-security-fingerprint", {"--disable"}, {"omarchy-remove-security-fingerprint"});
    if (id == "fido2Remove") return sec("omarchy-security-fido2", {"--disable"}, {"omarchy-remove-security-fido2"});
    if (id == "dockerSetup") return sec("omarchy-security-sudoless-docker", {}, {"omarchy-setup-security-sudoless-docker"});
    if (id == "dockerRemove") return sec("omarchy-security-sudoless-docker", {"--disable"}, {"omarchy-remove-security-sudoless-docker"});
    if (id == "sudoPasswordless") return sec("omarchy-security-passwordless-sudo", {}, {"omarchy-sudo-passwordless"});
    if (id == "sudoPasswordlessOff") return sec("omarchy-security-passwordless-sudo", {"--disable"}, {"omarchy-sudo-passwordless", "--disable"});
    if (id == "passwordlessLogin") return sec("omarchy-security-passwordless-login", {}, {"omarchy-setup-security-passwordless-login"});
    if (id == "passwordlessLoginOff") return sec("omarchy-security-passwordless-login", {"--disable"}, {"omarchy-setup-security-passwordless-login", "--disable"});
    if (id == "secureBoot")
        return hasOmarchyCommand("omarchy-security-secure-boot")
            ? QStringList{"env", "OMARCHY_PRESENTATION=1", "omarchy-security-secure-boot"}
            : QStringList{"omarchy-setup-security-secure-boot"};
    if (id == "sshAgentRemove")
        return sec("omarchy-security-ssh-agent", {"--disable-gcr"}, {"omarchy-remove-service-ssh-agent"});

    static const QMap<QString, QStringList> commands{
        {"tpmSetup", {"omarchy-security-tpm"}},
        {"sshSwitchTpm", {"bash", "-c", "omarchy-security-ssh-agent && omarchy-security-ssh-key"}},
        {"sshPublish", {"omarchy-security-ssh-publish"}},
        {"sshRevoke", {"omarchy-security-ssh-revoke"}},
        {"sshSync", {"omarchy-security-ssh-sync"}},
        {"gitSetup", {"omarchy-setup-git"}},
        {"githubLogin", {"gh", "auth", "login", "--web", "--git-protocol", "https"}},
        {"themeUpdate", {"omarchy-theme-update"}},
        {"iconsUpdate", {"omarchy-icons-update"}},
        {"gamesUpdate", {"omarchy-games-vibes-update"}},
        {"miseUpdate", {"omarchy-update-mise"}},
        {"orphanPkgs", {"omarchy-update-orphan-pkgs"}},
        {"timeSync", {"omarchy-update-time"}},
        {"restartAudio", {"omarchy-restart-audio"}},
        {"restartWifi", {"omarchy-restart-wifi"}},
        {"restartBluetooth", {"omarchy-restart-bluetooth"}},
        {"restartTrackpad", {"omarchy-restart-trackpad"}},
        {"refreshHyprland", {"omarchy-refresh-hyprland"}},
        {"refreshShell", {"omarchy-refresh-shell"}},
        {"refreshDock", {"omarchy-refresh-dock"}},
        {"refreshHyprsunset", {"omarchy-refresh-hyprsunset"}},
        {"refreshTmux", {"omarchy-refresh-tmux"}},
        {"refreshHerdr", {"omarchy-refresh-herdr"}},
        {"refreshChromium", {"omarchy-refresh-chromium"}},
        {"refreshPacman", {"omarchy-refresh-pacman"}},
        {"refreshNvim", {"omarchy-nvim-refresh"}},
        {"rollcall", {"omarchy-rollcall"}},
        {"batteryUsage", {"omarchy-battery-usage"}},
        {"voxtypeConfig", {"omarchy-voxtype-config"}},
        {"voxtypeModel", {"omarchy-voxtype-model"}},
        {"voiceSetup", {"omarchy-voice", "setup"}},
        {"voiceInstallLang", {"omarchy-voice", "language", "--install"}},
        {"voiceDoctor", {"omarchy-voice", "doctor"}},
        {"snapshotRestoreCurrent", {"omarchy-snapshot", "restore"}},
        {"factoryReset", {"omarchy-system-factory-reset"}},
        {"hybridGpu", {"omarchy-toggle-hybrid-gpu"}},
    };
    if (commands.contains(id))
        return commands.value(id);
    const QString kind = id.section(':', 0, 0), value = id.section(':', 1);
    if (kind == "kernel" && output("omarchy-kernel", {"list"}).split('\n').contains(value))
        return {"omarchy-kernel", "set", value};
    if (kind == "region" && (value == "global" || value == "cn"))
        return {"omarchy-region-set", value};
    if (kind == "topRow" && (value == "mediakeys" || value == "fnkeys"))
        return {"omarchy-device-keyboard-toprow", value};
    static const QRegularExpression digits("^[0-9]+$");
    if (kind == "snapshotBoot" && digits.match(value).hasMatch())
        return {"omarchy-snapshot", "boot", value};
    if (kind == "snapshotRestore" && digits.match(value).hasMatch())
        return {"omarchy-snapshot", "restore", value};
    if (kind == "font")
        for (const QStringList &f : fontCatalog())
            if (f[0] == value)
                return {"omarchy-install-font", f[1], f[2], f[3]};
    return {};
}

// --- The Omarchy menu ---------------------------------------------------------------
//
// Items are hidden the way Omarchy's menu extension documents: an entry in
// ~/.config/omarchy/extensions/omarchy-menu.jsonc whose "when" is "false".
// The menu reads that file as JSON once whole-line // comments are gone and
// trailing commas dropped, and a later entry for the same id replaces an
// earlier one, so edits are made line by line and checked the same way.

static QString stripJsonc(const QString &raw) {
    static const QRegularExpression comments(R"(^\s*//[^\n]*(\n|$))", QRegularExpression::MultilineOption);
    static const QRegularExpression trailing(R"(,(\s*[}\]]))");
    QString out = raw;
    out.replace(comments, "");
    out.replace(trailing, "\\1");
    return out;
}

static bool validMenuText(const QString &text) {
    const QString stripped = stripJsonc(text);
    if (stripped.trimmed().isEmpty())
        return true;
    QJsonParseError error;
    const QJsonDocument doc = QJsonDocument::fromJson(stripped.toUtf8(), &error);
    return error.error == QJsonParseError::NoError && doc.isObject();
}

// An entry written on one line: `  "id": {...},`.
static QRegularExpression oneLineEntry(const QString &id) {
    return QRegularExpression("^(\\s*)\"" + QRegularExpression::escape(id) + "\"\\s*:\\s*(\\{.*\\})\\s*(,?)\\s*$");
}

// The brace depth at the start of each line (outside strings), so only the
// top-level keys of the file are taken for menu entries.
static QList<int> lineDepths(const QStringList &lines) {
    QList<int> depths;
    int depth = 0;
    for (const QString &line : lines) {
        depths << depth;
        if (line.trimmed().startsWith("//"))
            continue;
        bool inString = false;
        for (int i = 0; i < line.size(); ++i) {
            const QChar c = line[i];
            if (inString) {
                if (c == '\\') ++i;
                else if (c == '"') inString = false;
            } else if (c == '"') {
                inString = true;
            } else if (c == '{' || c == '[') {
                ++depth;
            } else if (c == '}' || c == ']') {
                --depth;
            }
        }
    }
    return depths;
}

QString Store::menuFile() const {
    return m_paths.config + "/omarchy/extensions/omarchy-menu.jsonc";
}

// Omarchy's own menu as shipped, keyed by item id. Read-only: it belongs to
// the omarchy package.
QJsonObject Store::defaultMenuItems() const {
    const QString defaults = readText(m_paths.omarchy + "/default/omarchy/omarchy-menu.jsonc");
    return QJsonDocument::fromJson(stripJsonc(defaults).toUtf8()).object();
}

QVariant Store::listMenu() {
    // Omarchy's own items, in the order its file lists them (one per line).
    const QString defaults = readText(m_paths.omarchy + "/default/omarchy/omarchy-menu.jsonc");
    const QJsonObject defaultItems = QJsonDocument::fromJson(stripJsonc(defaults).toUtf8()).object();
    static const QRegularExpression key(R"re(^\s*"([a-z0-9][a-z0-9._-]*)"\s*:)re");
    QStringList order;
    const QStringList defaultLines = defaults.split('\n');
    const QList<int> defaultDepths = lineDepths(defaultLines);
    for (int i = 0; i < defaultLines.size(); ++i) {
        const auto m = key.match(defaultLines[i]);
        if (m.hasMatch() && defaultDepths[i] == 1 && !order.contains(m.captured(1)))
            order << m.captured(1);
    }

    // The user's entries: the last one-line entry for an id is the one in
    // force; an entry over several lines is theirs to edit by hand.
    const QStringList lines = readText(menuFile()).split('\n');
    QHash<QString, QJsonObject> user;
    QSet<QString> multiLine;
    QStringList userOrder;
    const QList<int> depths = lineDepths(lines);
    for (int i = 0; i < lines.size(); ++i) {
        const QString &line = lines[i];
        const auto m = key.match(line);
        if (!m.hasMatch() || depths[i] != 1)
            continue;
        const QString id = m.captured(1);
        if (!userOrder.contains(id))
            userOrder << id;
        const auto one = oneLineEntry(id).match(line);
        if (one.hasMatch())
            user.insert(id, QJsonDocument::fromJson(one.captured(2).toUtf8()).object());
        else
            multiLine.insert(id);
    }
    for (const QString &id : userOrder)
        if (!order.contains(id))
            order << id;

    QVariantList out;
    for (const QString &id : order) {
        const QJsonObject d = defaultItems.value(id).toObject();
        const QJsonObject u = user.value(id);
        QVariantMap item;
        item["id"] = id;
        item["label"] = u.value("label").toString(d.value("label").toString(id));
        item["icon"] = u.value("icon").toString(d.value("icon").toString());
        item["depth"] = id.count('.');
        item["parent"] = id.contains('.') ? id.section('.', 0, -2) : QString();
        item["hidden"] = u.value("when").toString() == "false";
        item["editable"] = !multiLine.contains(id);
        item["custom"] = !defaultItems.contains(id);
        out << item;
    }
    return out;
}

// Hides and shows menu items in one pass over the file: read once, every
// edit made in memory, the result checked as the menu will read it, written
// once. Items set over several lines are the user's and are left alone.
QString Store::editMenu(const QStringList &hide, const QStringList &show, QJsonObject &kept, QStringList &skipped) {
    const QString file = menuFile();
    QString text = readText(file);
    if (text.trimmed().isEmpty())
        text = "{\n}\n";
    QStringList lines = text.split('\n');
    static const QRegularExpression startsEntry(R"re(^\s*"([a-z0-9][a-z0-9._-]*)"\s*:)re");

    // Where each id's top-level entries are, found afresh after each edit
    // since edits move lines.
    auto entriesFor = [&](const QString &id, bool &multi) {
        QList<int> found;
        multi = false;
        const QList<int> depths = lineDepths(lines);
        for (int i = 0; i < lines.size(); ++i) {
            const auto m = startsEntry.match(lines[i]);
            if (!m.hasMatch() || m.captured(1) != id || depths[i] != 1)
                continue;
            if (!oneLineEntry(id).match(lines[i]).hasMatch())
                multi = true;
            found << i;
        }
        return found;
    };
    auto rewrite = [&](const QString &id, int i, const QJsonObject &entry) {
        const auto m = oneLineEntry(id).match(lines[i]);
        if (entry.isEmpty())
            lines.removeAt(i);
        else
            lines[i] = m.captured(1) + "\"" + id + "\": "
                       + QString::fromUtf8(QJsonDocument(entry).toJson(QJsonDocument::Compact)) + ",";
    };
    int brace = -1;
    for (int i = 0; i < lines.size() && brace < 0; ++i)
        if (lines[i].trimmed().startsWith('{'))
            brace = i;
    if (brace < 0)
        return tr("Your menu file isn't a JSON object; fix it by hand first");

    QStringList added;
    for (const QString &id : hide) {
        bool multi = false;
        const QList<int> entries = entriesFor(id, multi);
        if (multi) {
            skipped << id;
            continue;
        }
        if (entries.isEmpty()) {
            added << "  \"" + id + "\": {\"when\": \"false\"},";
            continue;
        }
        const int last = entries.last();
        QJsonObject entry = QJsonDocument::fromJson(oneLineEntry(id).match(lines[last]).captured(2).toUtf8()).object();
        const QString when = entry.value("when").toString();
        if (when == "false")
            continue;
        // A condition the user wrote is kept aside while hidden.
        if (!when.isEmpty())
            kept.insert(id, when);
        entry.insert("when", "false");
        rewrite(id, last, entry);
    }
    // New lines go together, straight after the opening brace; the menu
    // ignores a trailing comma.
    for (int k = added.size() - 1; k >= 0; --k)
        lines.insert(brace + 1, added[k]);

    for (const QString &id : show) {
        bool multi = false;
        const QList<int> entries = entriesFor(id, multi);
        if (multi) {
            skipped << id;
            continue;
        }
        // Every entry that hides it, from the bottom up so line numbers hold.
        for (int k = entries.size() - 1; k >= 0; --k) {
            const int i = entries[k];
            QJsonObject entry = QJsonDocument::fromJson(oneLineEntry(id).match(lines[i]).captured(2).toUtf8()).object();
            if (entry.value("when").toString() != "false")
                continue;
            if (kept.contains(id))
                entry.insert("when", kept.value(id));
            else
                entry.remove("when");
            rewrite(id, i, entry);
        }
        kept.remove(id);
    }

    const QString next = lines.join('\n');
    if (next == text)
        return {};
    if (!validMenuText(next))
        return tr("Changing the menu file would break it, so nothing was changed");
    // One backup a day keeps the hand-written version without piling up.
    const QString backup = file + ".bak.omasettings-" + QDateTime::currentDateTime().toString("yyyyMMdd");
    if (QFileInfo::exists(file) && !QFileInfo::exists(backup))
        QFile::copy(file, backup);
    QDir().mkpath(QFileInfo(file).absolutePath());
    QSaveFile out(file);
    const QByteArray data = next.toUtf8();
    if (!out.open(QIODevice::WriteOnly) || out.write(data) != data.size() || !out.commit())
        return tr("Could not write %1").arg(file);
    return {};
}

// The menu's search looks at every item, not only the ones a hidden
// section shows, so hiding a section hides what is in it too. Which
// children a section hid is remembered, so showing it again brings back
// those and leaves alone any the user had hidden one by one.
QString Store::menuAction(const QString &action, const QString &id) {
    static const QRegularExpression validId("^[a-z0-9][a-z0-9._-]*$");
    if (!id.isEmpty() && !validId.match(id).hasMatch())
        return tr("Unknown menu item %1").arg(id);

    QMutexLocker lock(&m_stateLock);
    QJsonObject state = managedState();
    QJsonObject kept = state.value("menuWhen").toObject();
    QJsonObject cascade = state.value("menuCascade").toObject();

    QHash<QString, bool> hiddenNow;
    QStringList all;
    for (const QVariant &v : listMenu().toList()) {
        const QVariantMap item = v.toMap();
        all << item.value("id").toString();
        hiddenNow.insert(item.value("id").toString(), item.value("hidden").toBool());
    }
    if (!id.isEmpty() && !all.contains(id))
        return tr("Unknown menu item %1").arg(id);
    auto visibleInside = [&](const QString &section) {
        QStringList out;
        for (const QString &other : all)
            if (other.startsWith(section + ".") && !hiddenNow.value(other))
                out << other;
        return out;
    };
    auto remember = [&](const QString &section, const QStringList &children) {
        QJsonArray list = cascade.value(section).toArray();
        for (const QString &c : children)
            if (!list.contains(c))
                list << c;
        if (!list.isEmpty())
            cascade.insert(section, list);
    };

    QStringList hide, show;
    if (action == "menu.hide") {
        const QStringList children = visibleInside(id);
        hide << id << children;
        remember(id, children);
    } else if (action == "menu.show") {
        show << id;
        for (const QJsonValue &c : cascade.value(id).toArray())
            show << c.toString();
        cascade.remove(id);
    } else if (action == "menu.hideInside") {
        // For sections hidden before this was done for them: each hidden
        // section's visible items, or every hidden section's when no id.
        QStringList sections;
        if (!id.isEmpty())
            sections << id;
        else
            for (const QString &other : all)
                if (hiddenNow.value(other))
                    sections << other;
        for (const QString &section : sections) {
            const QStringList children = visibleInside(section);
            hide << children;
            remember(section, children);
        }
        hide.removeDuplicates();
    } else if (action == "menu.showAll") {
        // Back to Omarchy's menu: every hidden item shown, conditions the
        // user wrote put back, and their own entries left as they are. A
        // copy of the file as it was is kept first, so the hiding can be
        // brought back by hand.
        for (const QString &other : all)
            if (hiddenNow.value(other))
                show << other;
        cascade = QJsonObject();
        const QString backup = menuFile() + ".bak.omasettings-" + QDateTime::currentDateTime().toString("yyyyMMdd-HHmmss");
        if (!show.isEmpty() && QFileInfo::exists(menuFile()) && !QFile::copy(menuFile(), backup))
            return tr("Could not back up %1").arg(menuFile());
    } else {
        return tr("Unknown action %1").arg(action);
    }

    QStringList skipped;
    if (QString error = editMenu(hide, show, kept, skipped); !error.isEmpty())
        return error;
    state.insert("menuWhen", kept);
    state.insert("menuCascade", cascade);
    // Menu bookkeeping has nothing to do with Hyprland, so it is saved
    // without regenerating or reloading anything.
    QSaveFile out(statePath());
    const QByteArray json = reindentJson(QJsonDocument(state).toJson(QJsonDocument::Indented)).toUtf8();
    if (!out.open(QIODevice::WriteOnly) || out.write(json) != json.size() || !out.commit())
        return tr("Could not write %1").arg(statePath());
    if (!skipped.isEmpty())
        return tr("Left as they are, being set over several lines in your menu file: %1").arg(skipped.join(", "));
    return {};
}

// --- The app's icon ------------------------------------------------------------------
//
// Launchers like Keystroke draw Omarchy's own entries as a Nerd Font glyph
// in the theme's text color on a faint tile of the same color, and an app's
// icon as-is. So the icon is drawn the same way, from the same font's
// "tune" glyph, in the current theme's colors, and drawn again whenever the
// theme changes.

// md-tune (U+F062E) from JetBrainsMono Nerd Font, moved to the origin and
// flipped to SVG's y-down; it is 750 font units square.
static const char *tuneGlyph = "M0 584V666H250V584ZM0 84V166H416V84ZM416 750V666H750V584H416V500H334V750ZM166 250V334H0V416H166V500H250V250ZM750 416V334H334V416ZM500 250H584V166H750V84H584V0H500Z";

QString Store::iconSvg(const QString &foreground, double rounding) {
    // The glyph is set at 72% of the icon's size, as Keystroke sets its
    // glyphs against the space it gives an app icon.
    const double scale = 0.72 * 256 / 1000, size = 750 * scale, offset = (256 - size) / 2;
    const double radius = qBound(0.0, rounding, 9.0) * 256 / 24;
    return QStringLiteral(
               "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 256 256\" width=\"256\" height=\"256\">\n"
               "  <rect width=\"256\" height=\"256\" rx=\"%1\" fill=\"%2\" fill-opacity=\"0.07\"/>\n"
               "  <path transform=\"translate(%3 %3) scale(%4)\" fill=\"%2\" fill-opacity=\"0.8\" d=\"%5\"/>\n"
               "</svg>\n")
        .arg(radius, 0, 'f', 1).arg(foreground).arg(offset, 0, 'f', 2).arg(scale, 0, 'f', 5).arg(QString::fromLatin1(tuneGlyph));
}

QString Store::iconPath() const {
    return m_paths.data + "/icons/hicolor/scalable/apps/omasettings.svg";
}

// The icon in the current theme's text color and window rounding, in the
// user's icon folder, which wins over the packaged one.
QString Store::writeThemedIcon() {
    const QVariantMap colors = Theme::readColors(m_paths.state + "/omarchy/current/theme/colors.toml");
    const QString foreground = colors.value("foreground", "#a9b1d6").toString();
    static const QRegularExpression hex("^#[0-9a-fA-F]{6}$");
    if (!hex.match(foreground).hasMatch())
        return tr("The theme's foreground color isn't a color");
    int rounding = 0;
    if (m_paths.hyprland)
        rounding = QJsonDocument::fromJson(run("hyprctl", {"-j", "getoption", "decoration:rounding"}, 2000).out)
                       .object().value("int").toInt(0);
    const QString svg = iconSvg(foreground, rounding);
    if (readText(iconPath()) == svg)
        return {};
    QDir().mkpath(QFileInfo(iconPath()).absolutePath());
    QSaveFile out(iconPath());
    if (!out.open(QIODevice::WriteOnly) || out.write(svg.toUtf8()) < 0 || !out.commit())
        return tr("Could not write %1").arg(iconPath());
    return {};
}

// A theme-set hook so the icon follows theme changes made anywhere, not only
// while Settings is open. Installed through `omarchy hook install`.
QString Store::ensureIconHook() {
    const QString hook = m_paths.config + "/omarchy/hooks/theme-set.d/omasettings-icon";
    if (QFileInfo::exists(hook))
        return {};
    QTemporaryDir dir;
    const QString script = dir.filePath("omasettings-icon");
    QFile file(script);
    if (!file.open(QIODevice::WriteOnly))
        return tr("Could not write %1").arg(script);
    file.write("#!/bin/bash\n"
               "# Draws the Settings app icon in the new theme's colors (installed by Settings).\n"
               "command -v omasettings >/dev/null && omasettings icon >/dev/null 2>&1\n"
               "exit 0\n");
    file.close();
    return runOk("omarchy-hook-install", {"theme-set", script}, 10000);
}

// --- Restore Defaults -------------------------------------------------------------------
//
// What Omarchy ships, from its own files: default/hypr/input.lua and
// looknfeel.lua, config/omarchy/shell.json, and its commands' resets.
// Settings that are personal (keyboard layouts, the computer's name, the
// theme) have no default here and are never reset.

static const QHash<QString, QVariant> &omarchyDefaults() {
    static const QHash<QString, QVariant> d{
        {"appearance.corners", "theme"}, {"appearance.transparency", "transparent"}, {"appearance.animations", true},
        {"appearance.font", "JetBrainsMono Nerd Font"}, {"appearance.textSize", 12}, {"fonts.cjk", "default"},
        {"desktop.barVisible", true}, {"bar.batteryPercentage", false},
        {"desktop.dockPosition", "bottom"}, {"desktop.dockVisibility", "first-app"}, {"desktop.dockBackground", "auto"},
        {"desktop.layout", "dwindle"},
        {"desktop.gaps", true}, {"desktop.gapsInner", 5}, {"desktop.gapsOuter", 10}, {"desktop.borderSize", 2},
        {"desktop.dimInactive", false}, {"desktop.cursorWarps", true},
        {"desktop.hideCursor", 0.0}, {"desktop.oneWindowRatio", false},
        {"lock.screensaverAfter", 150.0}, {"lock.lockAfter", 300.0}, {"lock.screensaver", true}, {"lock.stayAwake", false},
        {"power.suspendInMenu", true},
        {"notifications.doNotDisturb", false}, {"notifications.crashReports", true},
        {"display.nightLight", false}, {"display.nightSchedule", false}, {"display.nightStart", "20:00"},
        {"display.nightEnd", "07:00"}, {"display.nightTemperature", 4000},
        {"keyboard.repeatRate", 40}, {"keyboard.repeatDelay", 250}, {"keyboard.numlock", true},
        {"pointer.sensitivity", 0.0}, {"pointer.acceleration", "adaptive"}, {"pointer.naturalScroll", false},
        {"pointer.scrollSpeed", 1.0}, {"pointer.leftHanded", false}, {"pointer.touchpad", true}, {"pointer.touchscreen", true},
        {"trackpad.tapToClick", true}, {"trackpad.naturalScroll", false}, {"trackpad.twoFingerClick", true},
        {"trackpad.scrollSpeed", 0.4}, {"trackpad.disableWhileTyping", true}, {"trackpad.threeFingerDrag", false},
        {"trackpad.gestures", true},
        {"general.clockFormat", "dddd HH:mm"}, {"general.clockVerticalFormat", "HH\n—\nmm"}, {"general.autoTime", true},
        {"desktop.followMouse", 1}, {"desktop.resizeOnBorder", true}, {"desktop.focusOnActivate", true},
        {"desktop.preserveSplit", true}, {"desktop.columnWidth", 0.49}, {"desktop.hideOnKeyPress", true},
        {"desktop.warpOnWorkspace", true}, {"desktop.shadow", false}, {"desktop.fullscreenDesktop", false},
        {"appearance.backgroundIntros", true}, {"bar.scaleWithFont", true},
    };
    return d;
}

static bool sameValue(const QVariant &a, const QVariant &b) {
    if (!a.isValid() || !b.isValid())
        return false;
    bool okA = false, okB = false;
    const double x = a.toDouble(&okA), y = b.toDouble(&okB);
    if (okA && okB && a.typeId() != QMetaType::QString && b.typeId() != QMetaType::QString)
        return qAbs(x - y) < 1e-6;
    if (a.typeId() == QMetaType::Bool || b.typeId() == QMetaType::Bool)
        return a.toBool() == b.toBool();
    return a.toString() == b.toString();
}

// Omarchy's keyboard options for the layouts in use: Compose on Shift+Caps,
// and both Alt keys to switch layouts when one of them can't type Latin.
QString Store::defaultKbOptions() const {
    QString nonLatin = " af am ara bd bg by et ge gr il in iq ir kg kh kz la lk mk mm mn mv np rs ru sy th tj ua ";
    static const QRegularExpression listed(R"re(non_latin_layouts\s*=\s*"([^"]+)")re");
    const auto m = listed.match(readText(m_paths.omarchy + "/default/hypr/input.lua"));
    if (m.hasMatch())
        nonLatin = m.captured(1);
    QString options = "omarchy:shift_caps_compose";
    for (const QString &layout : hyprGet("input:kb_layout").toString().split(',', Qt::SkipEmptyParts))
        if (nonLatin.contains(" " + layout.trimmed() + " ")) {
            options += ",grp:alts_toggle";
            break;
        }
    return options;
}

QVariantList Store::defaultsFor(const QString &pane) {
    QVariantList out;
    const QHash<QString, QVariant> &d = omarchyDefaults();
    for (const Setting &s : m_settings) {
        if (s.pane != pane || !d.contains(s.id))
            continue;
        const QVariant now = s.read ? s.read() : QVariant();
        if (now.isValid() && !now.isNull() && !sameValue(now, d.value(s.id)))
            out << QVariantMap{{"id", s.id}, {"label", s.label}, {"value", now}, {"default", d.value(s.id)}};
    }
    // The parts that aren't single settings.
    if (pane == "keyboard" && hyprGet("input:kb_options").toString() != defaultKbOptions())
        out << QVariantMap{{"id", "keyboard.options"}, {"label", "Special keys"}, {"value", hyprGet("input:kb_options")},
                           {"default", defaultKbOptions()}};
    if (pane == "desktop") {
        const QJsonArray pinned = QJsonDocument::fromJson(readText(m_paths.omarchy + "/config/omarchy/shell.json").toUtf8())
                                      .object().value("dock").toObject().value("pinned").toArray();
        QStringList want;
        for (const QJsonValue &v : pinned)
            want << v.toString();
        const QStringList now = output("omarchy-dock", {"pinned"}).split('\n', Qt::SkipEmptyParts);
        if (!want.isEmpty() && now != want)
            out << QVariantMap{{"id", "desktop.dockPinned"}, {"label", "Pinned apps"},
                               {"value", now.isEmpty() ? QStringLiteral("none") : now.join(", ")}, {"default", want.join(", ")}};
    }
    if (pane == "bar")
        out << QVariantMap{{"id", "bar.layout"}, {"label", "Widgets, position, and background"}, {"value", ""},
                           {"default", "Omarchy's bar"}};
    if (pane == "displays") {
        const QJsonObject state = managedState();
        if (!state.value("monitors").toObject().isEmpty() || state.contains("workspaces") || state.contains("primary"))
            out << QVariantMap{{"id", "display.monitors"}, {"label", "Display layout, modes, and workspaces set here"},
                               {"value", ""}, {"default", "monitors.lua"}};
    }
    return out;
}

QString Store::resetPane(const QString &pane) {
    QStringList failed;
    const QHash<QString, QVariant> &d = omarchyDefaults();
    for (const QVariant &change : defaultsFor(pane)) {
        const QString id = change.toMap().value("id").toString();
        QString error;
        if (id == "keyboard.options") {
            error = hyprSet({{"input:kb_options", defaultKbOptions()}});
        } else if (id == "desktop.dockPinned") {
            error = runOk("omarchy-dock", QStringList{"pinned"} + change.toMap().value("default").toString().split(", "));
        } else if (id == "bar.layout") {
            // Omarchy's own reset for the bar: its widgets, position, and
            // background, in one write.
            error = runOk("omarchy-bar", {"defaults"}, 15000);
        } else if (id == "display.monitors") {
            error = updateState([](QJsonObject &state) {
                for (const char *key : {"monitors", "workspaces", "primary"})
                    state.remove(key);
                return QString();
            });
        } else if (d.contains(id)) {
            error = write(id, d.value(id));
        }
        if (!error.isEmpty())
            failed << change.toMap().value("label").toString() + ": " + error;
    }
    return failed.isEmpty() ? QString() : tr("Some settings were not restored: %1").arg(failed.join("; "));
}

// --- Your own menu items ----------------------------------------------------------------
//
// Items that aren't in Omarchy's menu, kept in the same extension file:
// listed with all their fields, added as one-line entries, and edited or
// deleted whether they were written on one line or several.

// The lines a top-level entry spans: from its key to where the brace
// depth comes back to the top, or {-1, -1}.
static QPair<int, int> entryRange(const QStringList &lines, const QString &id) {
    static const QRegularExpression key(R"re(^\s*"([a-z0-9][a-z0-9._-]*)"\s*:)re");
    const QList<int> depths = lineDepths(lines);
    for (int i = 0; i < lines.size(); ++i) {
        const auto m = key.match(lines[i]);
        if (!m.hasMatch() || m.captured(1) != id || depths[i] != 1)
            continue;
        int end = i;
        while (end + 1 < lines.size() && depths[end + 1] > 1)
            ++end;
        return {i, end};
    }
    return {-1, -1};
}

static QJsonObject entryObject(const QStringList &lines, QPair<int, int> range) {
    QString block = lines.mid(range.first, range.second - range.first + 1).join('\n');
    block = block.mid(block.indexOf(':') + 1).trimmed();
    if (block.endsWith(','))
        block.chop(1);
    return QJsonDocument::fromJson(stripJsonc(block).toUtf8()).object();
}

QVariant Store::listMenuCustom() {
    const QString defaults = readText(m_paths.omarchy + "/default/omarchy/omarchy-menu.jsonc");
    const QJsonObject defaultItems = QJsonDocument::fromJson(stripJsonc(defaults).toUtf8()).object();
    const QStringList lines = readText(menuFile()).split('\n');
    static const QRegularExpression key(R"re(^\s*"([a-z0-9][a-z0-9._-]*)"\s*:)re");
    const QList<int> depths = lineDepths(lines);
    QStringList ids;
    for (int i = 0; i < lines.size(); ++i) {
        const auto m = key.match(lines[i]);
        // Settings' own pages are switched in This App, not listed one by one.
        if (m.hasMatch() && depths[i] == 1 && !defaultItems.contains(m.captured(1)) && !ids.contains(m.captured(1))
            && !m.captured(1).startsWith("omasettings-search"))
            ids << m.captured(1);
    }
    QVariantList out;
    for (const QString &id : ids) {
        const QJsonObject e = entryObject(lines, entryRange(lines, id));
        out << QVariantMap{{"id", id}, {"label", e.value("label").toString(id)}, {"icon", e.value("icon").toString()},
                           {"action", e.value("action").toString()}, {"description", e.value("description").toString()},
                           {"parent", id.contains('.') ? id.section('.', 0, -2) : QString()},
                           // Settings' entry is only hidden while its pages' submenu stands in for it.
                           {"hidden", e.value("when").toString() == "false" && id != "setup.omasettings" && id != "omasettings"},
                           // The Settings menu entry is the switch in Changes & Backup.
                           {"managed", id == "setup.omasettings" || id == "omasettings"}};
    }
    return out;
}

// Writes the menu file after `change`, checked as the menu reads it, with a
// copy of the file as it was.
QString Store::rewriteMenu(const std::function<QString(QStringList &)> &change) {
    const QString file = menuFile();
    QString text = readText(file);
    if (text.trimmed().isEmpty())
        text = "{\n}\n";
    QStringList lines = text.split('\n');
    if (QString error = change(lines); !error.isEmpty())
        return error;
    const QString next = lines.join('\n');
    if (!validMenuText(next))
        return tr("Changing the menu file would break it, so nothing was changed");
    const QString backup = file + ".bak.omasettings-" + QDateTime::currentDateTime().toString("yyyyMMdd-HHmmss");
    if (QFileInfo::exists(file) && !QFileInfo::exists(backup))
        QFile::copy(file, backup);
    QDir().mkpath(QFileInfo(file).absolutePath());
    QSaveFile out(file);
    const QByteArray data = next.toUtf8();
    if (!out.open(QIODevice::WriteOnly) || out.write(data) != data.size() || !out.commit())
        return tr("Could not write %1").arg(file);
    return {};
}

QString Store::menuItemAction(const QString &action, const QVariantMap &item) {
    static const QRegularExpression validId("^[a-z0-9][a-z0-9._-]*$");
    const QString label = item.value("label").toString().trimmed();
    const QString icon = item.value("icon").toString().trimmed();
    const QString command = item.value("action").toString().trimmed();
    const QString description = item.value("description").toString().trimmed();
    for (const QString &field : {label, icon, command, description})
        if (field.contains('\n'))
            return tr("Keep each field on one line");

    auto entryFor = [&](QJsonObject base) {
        base.insert("label", label);
        if (icon.isEmpty()) base.remove("icon"); else base.insert("icon", icon);
        if (command.isEmpty()) base.remove("action"); else base.insert("action", command);
        if (description.isEmpty()) base.remove("description"); else base.insert("description", description);
        return base;
    };
    auto lineFor = [](const QString &id, const QJsonObject &entry) {
        return "  \"" + id + "\": " + QString::fromUtf8(QJsonDocument(entry).toJson(QJsonDocument::Compact)) + ",";
    };

    if (action == "menu.addItem") {
        if (label.isEmpty())
            return tr("Give the item a name");
        const QString parent = item.value("parent").toString();
        if (!parent.isEmpty() && !validId.match(parent).hasMatch())
            return tr("Unknown menu section %1").arg(parent);
        // The id comes from the name, under the section it goes in, and is
        // made unique against everything already in the menu.
        QString slug = label.toLower();
        slug.replace(QRegularExpression("[^a-z0-9]+"), "-");
        slug.remove(QRegularExpression("^-+|-+$"));
        if (slug.isEmpty())
            slug = "item";
        QStringList taken;
        for (const QVariant &v : listMenu().toList())
            taken << v.toMap().value("id").toString();
        const QString stem = (parent.isEmpty() ? QString() : parent + ".") + slug;
        QString id = stem;
        for (int n = 2; taken.contains(id); ++n)
            id = stem + "-" + QString::number(n);
        return rewriteMenu([&](QStringList &lines) {
            int brace = -1;
            for (int i = 0; i < lines.size() && brace < 0; ++i)
                if (lines[i].trimmed().startsWith('{'))
                    brace = i;
            if (brace < 0)
                return tr("Your menu file isn't a JSON object; fix it by hand first");
            // An empty object on one line is opened up so the entry has a line.
            if (lines[brace].trimmed() == "{}") {
                lines[brace] = "{";
                lines.insert(brace + 1, "}");
            }
            lines.insert(brace + 1, lineFor(id, entryFor(QJsonObject())));
            return QString();
        });
    }

    const QString id = item.value("id").toString();
    if (!validId.match(id).hasMatch())
        return tr("Unknown menu item %1").arg(id);
    if (action == "menu.editItem") {
        if (label.isEmpty())
            return tr("Give the item a name");
        return rewriteMenu([&](QStringList &lines) {
            const auto range = entryRange(lines, id);
            if (range.first < 0)
                return tr("Unknown menu item %1").arg(id);
            // Fields the window doesn't show (when, aliases, ...) are kept.
            const QJsonObject entry = entryFor(entryObject(lines, range));
            for (int i = range.second; i >= range.first; --i)
                lines.removeAt(i);
            lines.insert(range.first, lineFor(id, entry));
            return QString();
        });
    }
    if (action == "menu.removeItem") {
        // A submenu goes with everything inside it.
        return rewriteMenu([&](QStringList &lines) {
            bool removed = true, any = false;
            while (removed) {
                removed = false;
                static const QRegularExpression key(R"re(^\s*"([a-z0-9][a-z0-9._-]*)"\s*:)re");
                const QList<int> depths = lineDepths(lines);
                for (int i = 0; i < lines.size(); ++i) {
                    const auto m = key.match(lines[i]);
                    if (!m.hasMatch() || depths[i] != 1)
                        continue;
                    const QString found = m.captured(1);
                    if (found != id && !found.startsWith(id + "."))
                        continue;
                    const auto range = entryRange(lines, found);
                    for (int k = range.second; k >= range.first; --k)
                        lines.removeAt(k);
                    removed = any = true;
                    break;
                }
            }
            return any ? QString() : tr("Unknown menu item %1").arg(id);
        });
    }
    return tr("Unknown action %1").arg(action);
}

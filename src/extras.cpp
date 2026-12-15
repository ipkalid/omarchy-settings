// VPN connections, shell plugins, and the bar's layout: the parts of the
// Store that manage collections rather than single settings.

#include "store.h"

#include <QCoreApplication>
#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QThread>
#include <QVariantMap>

static QString tr(const char *text) { return QCoreApplication::translate("Store", text); }

static bool validId(const QString &id) {
    // The same rule omarchy plugin update applies to plugin ids.
    static const QRegularExpression valid("^[A-Za-z0-9][A-Za-z0-9._-]*$");
    return valid.match(id).hasMatch() && !id.contains("..");
}

static bool validUuid(const QString &uuid) {
    static const QRegularExpression valid("^[0-9a-fA-F-]{36}$");
    return valid.match(uuid).hasMatch();
}

static const QStringList barSections{"left", "centerBegin", "center", "centerEnd", "right", "tray"};

// --- VPN ------------------------------------------------------------------------

QVariant Store::listVpn() {
    QVariantList connections;
    for (const QString &line : output("nmcli", {"-t", "-f", "NAME,UUID,TYPE,DEVICE,ACTIVE", "connection", "show"}).split('\n')) {
        const QStringList f = splitTerse(line);
        if (f.size() < 5 || (f[2] != "vpn" && f[2] != "wireguard"))
            continue;
        QString kind = "wireguard";
        if (f[2] == "vpn") {
            const QString service = output("nmcli", {"-g", "vpn.service-type", "connection", "show", "uuid", f[1]});
            kind = service.contains("openvpn") ? "openvpn" : service.section('.', -1);
        }
        QVariantMap c;
        c["name"] = f[0];
        c["uuid"] = f[1];
        c["kind"] = kind;
        c["active"] = f[4] == "yes";
        connections << c;
    }
    QVariantMap tailscale;
    const bool tsInstalled = !QStandardPaths::findExecutable("tailscale").isEmpty();
    tailscale["installed"] = tsInstalled;
    if (tsInstalled) {
        const QJsonObject ts = QJsonDocument::fromJson(run("tailscale", {"status", "--json"}, 5000).out).object();
        const QString state = ts.value("BackendState").toString();
        tailscale["state"] = state;
        tailscale["running"] = state == "Running";
        tailscale["needsLogin"] = state == "NeedsLogin";
        const QJsonArray ips = ts.value("TailscaleIPs").toArray();
        if (!ips.isEmpty())
            tailscale["ip"] = ips.first().toString();
        tailscale["hostName"] = ts.value("Self").toObject().value("HostName").toString();
        const QString tailnet = ts.value("CurrentTailnet").toObject().value("Name").toString();
        tailscale["tailnet"] = tailnet.isEmpty() ? ts.value("MagicDNSSuffix").toString() : tailnet;
        tailscale["exitNode"] = !ts.value("ExitNodeStatus").toObject().value("ID").toString().isEmpty();
    }

    QVariantMap out;
    out["connections"] = connections;
    // NetworkManager speaks WireGuard itself; the tools add `wg` for status.
    // OpenVPN needs NetworkManager's plugin, not just the openvpn program.
    out["wireguard"] = !QStandardPaths::findExecutable("wg").isEmpty();
    out["openvpn"] = QFileInfo::exists("/usr/lib/NetworkManager/VPN/nm-openvpn-service.name");
    out["tailscale"] = tailscale;
    return out;
}

QString Store::actTailscale(const QString &action, const QVariantList &args) {
    if (action == "tailscale.up") {
        if (args.value(0).toBool())
            return launchTerminal({"tailscale", "up"});
        return runOk("tailscale", {"up"}, 30000);
    }
    if (action == "tailscale.down")
        return runOk("tailscale", {"down"}, 15000);
    if (action == "tailscale.admin")
        return launch("xdg-open", {"https://login.tailscale.com/admin/machines"});
    if (action == "tailscale.panel")
        return runOk("omarchy-shell", {"shell", "summon", "omarchy.tailscale"}, 5000);
    return tr("Unknown action %1").arg(action);
}

// --- Ethernet -------------------------------------------------------------------

static bool validEthTarget(const QString &s) {
    return !s.isEmpty() && s.size() <= 128 && !s.startsWith('-') && !s.contains('\n') && !s.contains('\r');
}

QVariant Store::listEthernet() {
    const QJsonObject status = QJsonDocument::fromJson(
        run("omarchy-network-ethernet", {"status", "--json"}, 10000).out).object();
    const QJsonDocument profilesDoc = QJsonDocument::fromJson(
        run("omarchy-network-ethernet", {"list", "--json"}, 10000).out);
    QVariantList profiles;
    if (profilesDoc.isArray())
        profiles = profilesDoc.array().toVariantList();
    else if (profilesDoc.isObject())
        profiles = profilesDoc.object().value("profiles").toArray().toVariantList();
    return QVariantMap{{"interfaces", status.value("interfaces").toArray().toVariantList()},
                       {"profiles", profiles}};
}

QString Store::actEthernet(const QString &action, const QVariantList &args) {
    const QString a0 = args.value(0).toString().trimmed();
    if (action == "ethernet.connect") {
        QStringList cmd{"connect"};
        if (!a0.isEmpty()) {
            if (!validEthTarget(a0))
                return tr("Unknown Ethernet interface %1").arg(a0);
            cmd << a0;
        }
        return runOk("omarchy-network-ethernet", cmd, 30000);
    }
    if (action == "ethernet.disconnect") {
        QStringList cmd{"disconnect"};
        if (!a0.isEmpty()) {
            if (!validEthTarget(a0))
                return tr("Unknown Ethernet interface %1").arg(a0);
            cmd << a0;
        }
        return runOk("omarchy-network-ethernet", cmd, 15000);
    }
    if (action == "ethernet.dhcp") {
        QStringList cmd{"dhcp"};
        if (!a0.isEmpty()) {
            if (!validEthTarget(a0))
                return tr("Unknown Ethernet interface %1").arg(a0);
            cmd << a0;
        }
        return runOk("omarchy-network-ethernet", cmd, 30000);
    }
    if (action == "ethernet.static") {
        // args: ip/prefix, gateway, dns (comma-separated, optional), interface/profile (optional)
        static const QRegularExpression cidr(R"(^\d{1,3}(\.\d{1,3}){3}/\d{1,2}$)");
        static const QRegularExpression ipv4(R"(^\d{1,3}(\.\d{1,3}){3}$)");
        static const QRegularExpression dnsList(R"(^\d{1,3}(\.\d{1,3}){3}(,\s*\d{1,3}(\.\d{1,3}){3})*$)");
        const QString gw = args.value(1).toString().trimmed();
        const QString dns = args.value(2).toString().trimmed();
        const QString target = args.value(3).toString().trimmed();
        if (!cidr.match(a0).hasMatch())
            return tr("Enter an IPv4 address with prefix, like 192.168.1.50/24");
        if (!ipv4.match(gw).hasMatch())
            return tr("Enter a gateway address, like 192.168.1.1");
        if (!dns.isEmpty() && !dnsList.match(dns).hasMatch())
            return tr("DNS servers are IPv4 addresses separated by commas");
        QStringList cmd{"static", a0, "--gateway", gw};
        if (!dns.isEmpty())
            cmd << "--dns" << QString(dns).remove(' ');
        if (!target.isEmpty()) {
            if (!validEthTarget(target))
                return tr("Unknown Ethernet interface %1").arg(target);
            cmd << target;
        }
        return runOk("omarchy-network-ethernet", cmd, 30000);
    }
    if (action == "ethernet.forget") {
        if (!validEthTarget(a0))
            return tr("Unknown Ethernet profile %1").arg(a0);
        return runOk("omarchy-network-ethernet", {"forget", a0}, 15000);
    }
    return tr("Unknown action %1").arg(action);
}

QString Store::actVpn(const QString &action, const QVariantList &args) {
    const QString a0 = args.value(0).toString();
    if (action == "vpn.import") {
        const QString kind = a0;
        if (kind != "wireguard" && kind != "openvpn")
            return tr("Unknown VPN type %1").arg(kind);
        // The desktop's file chooser, through the portal, as Omarchy picks
        // files everywhere else.
        const ProcResult picked = run("omarchy-file-select",
                                      {"--title", tr("Choose a VPN configuration"),
                                       "--extensions", kind == "wireguard" ? "conf" : "ovpn conf"}, 600000);
        const QString path = picked.text().section('\n', 0, 0);
        if (!picked.ok() || path.isEmpty())
            return {}; // Nothing chosen is not an error.
        if (!QFileInfo(path).isFile())
            return tr("Could not read %1").arg(path);
        const QString error = runOk("nmcli", {"connection", "import", "type", kind, "file", path}, 30000);
        if (!error.isEmpty() && kind == "wireguard" && QFileInfo(path).completeBaseName().size() > 15)
            return tr("%1 (WireGuard names the connection after the file; rename it to 15 characters or fewer)").arg(error);
        return error;
    }
    if (!validUuid(a0))
        return tr("Unknown VPN %1").arg(a0);
    if (action == "vpn.connect")
        return runOk("nmcli", {"--wait", "30", "connection", "up", "uuid", a0}, 40000);
    if (action == "vpn.disconnect")
        return runOk("nmcli", {"connection", "down", "uuid", a0}, 20000);
    if (action == "vpn.delete")
        return runOk("nmcli", {"connection", "delete", "uuid", a0}, 20000);
    if (action == "vpn.credentials") {
        const QString user = args.value(1).toString(), password = args.value(2).toString();
        if (user.contains('\n') || password.contains('\n') || user.contains(','))
            return tr("Names and passwords can't contain line breaks or commas");
        // Saved with the connection (password-flags 0), so connecting needs
        // no prompt.
        QString error = runOk("nmcli", {"connection", "modify", "uuid", a0, "+vpn.data", "username=" + user}, 15000);
        if (error.isEmpty() && !password.isEmpty())
            error = runOk("nmcli", {"connection", "modify", "uuid", a0, "+vpn.data", "password-flags=0"}, 15000);
        // The password itself never goes through nmcli.
        if (error.isEmpty() && !password.isEmpty())
            error = setNmSecret(a0, "vpn", "password", password);
        return error;
    }
    return tr("Unknown action %1").arg(action);
}

// --- Plugins ------------------------------------------------------------------------

QString Store::pluginDir(const QString &id) const {
    return m_paths.config + "/omarchy/plugins/" + id;
}

// Every manifest.json under Omarchy's plugins and the user's, by plugin id.
QHash<QString, QJsonObject> Store::manifests() const {
    QHash<QString, QJsonObject> out;
    for (const QString &root : {m_paths.omarchy + "/shell/plugins", m_paths.config + "/omarchy/plugins"}) {
        // Bar widgets built into the bar plugin keep theirs as
        // <Name>.manifest.json beside their QML (bar/widgets).
        QDirIterator it(root, {"manifest.json", "*.manifest.json"}, QDir::Files, QDirIterator::Subdirectories);
        while (it.hasNext()) {
            const QString path = it.next();
            // Plugins keep their manifest at their top or one level down
            // (panels/network); deeper ones belong to test fixtures.
            if (QDir(root).relativeFilePath(path).count('/') > 2)
                continue;
            QFile f(path);
            if (!f.open(QIODevice::ReadOnly))
                continue;
            QJsonObject m = QJsonDocument::fromJson(f.readAll()).object();
            if (m.value("id").isString())
                out.insert(m.value("id").toString(), m);
        }
    }
    return out;
}

QVariant Store::listPlugins() {
    const QHash<QString, QJsonObject> found = manifests();
    QVariantList out;
    for (const QJsonValue &v : QJsonDocument::fromJson(run("omarchy-plugin-list", {"--json"}, 15000).out).array()) {
        QVariantMap p = v.toObject().toVariantMap();
        const QString id = p.value("id").toString();
        const QJsonObject m = found.value(id);
        p["description"] = m.value("description").toString();
        p["version"] = m.value("version").toString();
        p["author"] = m.value("author").toString();
        p["git"] = !p.value("firstParty").toBool() && QFileInfo::exists(pluginDir(id) + "/.git");
        p["removable"] = !p.value("firstParty").toBool() && QFileInfo(pluginDir(id)).isDir();
        out << p;
    }
    std::sort(out.begin(), out.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value("name").toString().compare(b.toMap().value("name").toString(), Qt::CaseInsensitive) < 0;
    });
    return out;
}

// Which git-managed plugins have new commits upstream. Fetching is what
// omarchy plugin update does first, so this leaves nothing behind it would
// not.
QVariant Store::listPluginUpdates() {
    QVariantMap out;
    QDir dir(m_paths.config + "/omarchy/plugins");
    for (const QString &id : dir.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        if (!validId(id) || !QFileInfo::exists(pluginDir(id) + "/.git"))
            continue;
        if (!run("git", {"-C", pluginDir(id), "fetch", "--quiet", "origin", "HEAD"}, 30000).ok()) {
            out[id] = "unreachable";
            continue;
        }
        const QString head = output("git", {"-C", pluginDir(id), "rev-parse", "HEAD"});
        const QString fetched = output("git", {"-C", pluginDir(id), "rev-parse", "FETCH_HEAD"});
        out[id] = !fetched.isEmpty() && head != fetched ? "available" : "current";
    }
    out["checkedAt"] = QDateTime::currentDateTime().toString(Qt::ISODate);
    return out;
}

QString Store::actPlugin(const QString &action, const QVariantList &args) {
    const QString id = args.value(0).toString();
    if (action == "plugin.add") {
        static const QRegularExpression url(R"(^(https://[^\s'"]+|git@[A-Za-z0-9.-]+:[^\s'"]+)$)");
        if (!url.match(id).hasMatch())
            return tr("Enter a git URL, like https://github.com/someone/plugin");
        return runOk("omarchy-plugin-add", {id, "--enable", "--yes"}, 180000);
    }
    if (action == "plugin.updateAll")
        return runOk("omarchy-plugin-update", {"--yes"}, 300000);
    if (!validId(id))
        return tr("Unknown plugin %1").arg(id);
    if (action == "plugin.enable")
        return runOk("omarchy-plugin-enable", {id}, 15000);
    if (action == "plugin.disable")
        return runOk("omarchy-plugin-disable", {id}, 15000);
    if (action == "plugin.update")
        return runOk("omarchy-plugin-update", {id, "--yes"}, 120000);
    if (action == "plugin.remove")
        return runOk("omarchy-plugin-remove", {id, "--yes"}, 30000);
    return tr("Unknown action %1").arg(action);
}

// --- The bar --------------------------------------------------------------------------

static QString entryId(const QJsonValue &entry) {
    return entry.isString() ? entry.toString() : entry.toObject().value("id").toString();
}

QVariant Store::listBar() {
    QHash<QString, QVariantMap> plugins;
    for (const QVariant &p : listPlugins().toList())
        plugins.insert(p.toMap().value("id").toString(), p.toMap());

    const QHash<QString, QJsonObject> found = manifests();
    const QJsonObject layout = shellGet("bar.layout", QJsonObject()).toObject();
    QVariantMap sections;
    QStringList placed;
    for (const QString &section : barSections) {
        QVariantList widgets;
        const QJsonArray entries = layout.value(section).toArray();
        for (int i = 0; i < entries.size(); ++i) {
            const QString id = entryId(entries[i]);
            placed << id;
            QVariantMap w;
            w["id"] = id;
            w["index"] = i;
            w["name"] = plugins.value(id).value("name", id);
            w["description"] = plugins.value(id).value("description");
            // What can be set on it: its manifest's schema or own form, and
            // what this one on the bar has set.
            const QJsonObject bar = found.value(id).value("barWidget").toObject();
            w["schema"] = bar.value("schema").toArray().toVariantList();
            w["settingsForm"] = bar.value("settingsForm").toString();
            w["allowMultiple"] = bar.value("allowMultiple").toBool();
            QVariantMap options = entries[i].isObject() ? entries[i].toObject().toVariantMap() : QVariantMap();
            options.remove("id");
            w["options"] = options;
            widgets << w;
        }
        sections[section] = widgets;
    }
    // What can go on the bar: widgets that are not there yet.
    QVariantList available;
    for (const QVariantMap &p : plugins) {
        const QStringList kinds = p.value("kinds").toStringList();
        if (kinds.contains("bar-widget") && !placed.contains(p.value("id").toString()))
            available << QVariantMap{{"id", p.value("id")}, {"name", p.value("name")}, {"description", p.value("description")}};
    }
    std::sort(available.begin(), available.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value("name").toString().compare(b.toMap().value("name").toString(), Qt::CaseInsensitive) < 0;
    });
    // Custom bar plugins (kind "bar" or "bar-option"), besides Omarchy's own.
    QVariantList bars;
    for (const QVariantMap &p : plugins) {
        const QStringList kinds = p.value("kinds").toStringList();
        if (kinds.contains("bar") || kinds.contains("bar-option"))
            bars << QVariantMap{{"id", p.value("id")}, {"name", p.value("name")}, {"enabled", p.value("enabled")}};
    }
    std::sort(bars.begin(), bars.end(), [](const QVariant &a, const QVariant &b) {
        return a.toMap().value("name").toString().compare(b.toMap().value("name").toString(), Qt::CaseInsensitive) < 0;
    });
    QString activeBar = QStringLiteral("omarchy.bar");
    for (const QVariant &v : bars) {
        const QVariantMap b = v.toMap();
        if (b.value("enabled").toBool() && b.value("id").toString() != "omarchy.bar") {
            activeBar = b.value("id").toString();
            break;
        }
    }
    return QVariantMap{{"sections", sections}, {"available", available}, {"bars", bars}, {"activeBar", activeBar}};
}

// The shell saves shell.json a moment after it changes the layout; wait for
// that so the pane reads back what is really there.
void Store::waitForShellWrite(const QDateTime &before) {
    const QString file = m_paths.config + "/omarchy/shell.json";
    for (int i = 0; i < 20 && QFileInfo(file).lastModified() == before; ++i)
        QThread::msleep(50);
}

QString Store::actBar(const QString &action, const QVariantList &args) {
    const QDateTime before = QFileInfo(m_paths.config + "/omarchy/shell.json").lastModified();
    QString error;
    if (action == "bar.defaults") {
        error = runOk("omarchy-bar", {"defaults"}, 15000);
        if (error.isEmpty())
            waitForShellWrite(before);
        return error;
    }
    if (action == "bar.resetBar") {
        error = runOk("omarchy-bar", {"reset"}, 15000);
        if (error.isEmpty())
            waitForShellWrite(before);
        return error;
    }
    const QString id = args.value(0).toString();
    if (!validId(id))
        return tr("Unknown widget %1").arg(id);
    if (action == "bar.use") {
        error = runOk("omarchy-bar", {"use", id}, 15000);
    } else if (action == "bar.move") {
        // args: id, from section, from index, to section, to index
        const QString from = args.value(1).toString(), to = args.value(3).toString();
        if (!barSections.contains(from) || !barSections.contains(to))
            return tr("Unknown bar section");
        error = runOk("omarchy-bar", {"move", id, "--from-section", from, "--from-index", QString::number(args.value(2).toInt()),
                                      "--section", to, "--index", QString::number(qMax(0, args.value(4).toInt()))}, 15000);
    } else if (action == "bar.add") {
        const QString section = args.value(1).toString();
        if (!barSections.contains(section))
            return tr("Unknown bar section");
        error = runOk("omarchy-plugin-enable", {id, "--section", section}, 15000);
    } else if (action == "bar.remove") {
        // The shell takes a widget off the bar by disabling it; enabling it
        // again puts it back.
        error = runOk("omarchy-plugin-disable", {id}, 15000);
    } else {
        return tr("Unknown action %1").arg(action);
    }
    if (error.isEmpty())
        waitForShellWrite(before);
    return error;
}

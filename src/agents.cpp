// Coding agent subscription accounts, Open Models, Omarchy Voice, webcam
// controls and tuning, laptop speaker tuning, and Shure MV7+ onboard DSP.
#include "store.h"

#include <QCoreApplication>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QVariantMap>

static QString tr(const char *text) { return QCoreApplication::translate("Store", text); }

static QString readFileText(const QString &path) {
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
}

static QJsonObject readJsonObject(const QString &path) {
    return QJsonDocument::fromJson(readFileText(path).toUtf8()).object();
}

static bool validAgentProvider(const QString &p) {
    return p == "claude" || p == "codex" || p == "grok";
}

static bool validSimpleId(const QString &s) {
    static const QRegularExpression valid("^[A-Za-z0-9][A-Za-z0-9._-]{0,63}$");
    return valid.match(s).hasMatch() && !s.contains("..");
}

static QString formatFloat(double v) {
    QString s = QString::number(v, 'f', 2);
    while (s.contains('.') && (s.endsWith('0') || s.endsWith('.')))
        s.chop(1);
    return s;
}

void Store::buildAgents() {
    // ---- Omarchy Voice (edge / 4.7+) ------------------------------------------------
    {
        Setting s;
        s.id = "voice.voice"; s.pane = "agents"; s.type = "text"; s.label = "Voice";
        s.choicesList = "voiceVoices";
        s.read = [this] {
            if (!hasOmarchyCommand("omarchy-voice"))
                return QVariant();
            const QString v = readJsonObject(m_paths.config + "/omarchy/voice.json").value("voice").toString();
            return QVariant(v.isEmpty() ? QStringLiteral("woman") : v);
        };
        s.write = [this](const QVariant &v) {
            const QString name = v.toString().trimmed();
            if (!validSimpleId(name))
                return tr("Unknown voice %1").arg(name);
            return runOk("omarchy-voice", {"voice", name}, 15000);
        };
        add(s);
    }
    {
        Setting s;
        s.id = "voice.effect"; s.pane = "agents"; s.type = "choice"; s.label = "Voice HUD effect";
        s.choices = {QStringLiteral("halo"), QStringLiteral("ribbons")};
        s.read = [this] {
            if (!hasOmarchyCommand("omarchy-voice"))
                return QVariant();
            const QString v = readJsonObject(m_paths.config + "/omarchy/voice.json").value("effect").toString();
            return QVariant(v.isEmpty() ? QStringLiteral("halo") : v);
        };
        s.write = [this](const QVariant &v) {
            return runOk("omarchy-voice", {"effect", v.toString()}, 10000);
        };
        add(s);
    }
    {
        Setting s;
        s.id = "voice.language"; s.pane = "agents"; s.type = "text"; s.label = "Voice language";
        s.choicesList = "voiceLanguages";
        s.read = [this] {
            if (!hasOmarchyCommand("omarchy-voice"))
                return QVariant();
            const QString v = readJsonObject(m_paths.config + "/omarchy/voice.json").value("language").toString();
            return QVariant(v.isEmpty() ? QStringLiteral("auto") : v);
        };
        s.write = [this](const QVariant &v) {
            static const QRegularExpression valid("^(auto|[a-z]{2,3}(-[A-Za-z]{2})?)$");
            const QString code = v.toString().trimmed();
            if (!valid.match(code).hasMatch())
                return tr("Unknown language %1").arg(code);
            return runOk("omarchy-voice", {"language", code}, 15000);
        };
        add(s);
    }
    {
        Setting s;
        s.id = "voice.confirmDestructive"; s.pane = "agents"; s.type = "bool";
        s.label = "Confirm destructive voice commands";
        s.read = [this] {
            if (!hasOmarchyCommand("omarchy-voice"))
                return QVariant();
            const QJsonObject cfg = readJsonObject(m_paths.config + "/omarchy/voice.json");
            if (cfg.contains("confirm_destructive_actions"))
                return QVariant(cfg.value("confirm_destructive_actions").toBool(true));
            const QString out = output("omarchy-voice", {"confirm-destructive-actions"}, 5000).toLower();
            return QVariant(!out.contains("off") && !out.contains("false"));
        };
        s.write = [this](const QVariant &v) {
            return runOk("omarchy-voice", {"confirm-destructive-actions", v.toBool() ? "on" : "off"}, 10000);
        };
        add(s);
    }

    // ---- Camera tuning & live image controls ----------------------------------------
    {
        Setting s;
        s.id = "camera.tuning"; s.pane = "camera"; s.type = "bool"; s.label = "Laptop camera tuning";
        s.read = [this] {
            if (!hasOmarchyCommand("omarchy-camera-tuning") || output("omarchy-camera-tuning", {"match"}, 5000).isEmpty())
                return QVariant();
            const QString st = output("omarchy-camera-tuning", {"status"}, 5000).toLower();
            return QVariant(st.contains("active") || st.contains("running") || st.contains("enabled"));
        };
        s.write = [this](const QVariant &v) {
            return runOk("omarchy-camera-tuning", {v.toBool() ? "on" : "off"}, 20000);
        };
        add(s);
    }
    struct CameraControl { const char *id; const char *key; const char *label; double min, max, step; };
    const QList<CameraControl> camControls{
        {"camera.brightness", "brightness", QT_TRANSLATE_NOOP("Setting", "Camera brightness"), -1.0, 1.0, 0.05},
        {"camera.gamma", "gamma", QT_TRANSLATE_NOOP("Setting", "Camera gamma"), 0.5, 3.0, 0.05},
        {"camera.contrast", "contrast", QT_TRANSLATE_NOOP("Setting", "Camera contrast"), 0.0, 2.0, 0.05},
        {"camera.saturation", "saturation", QT_TRANSLATE_NOOP("Setting", "Camera saturation"), 0.0, 2.0, 0.05},
        {"camera.warmth", "warmth", QT_TRANSLATE_NOOP("Setting", "Camera warmth"), -1.0, 1.0, 0.05},
        {"camera.tint", "tint", QT_TRANSLATE_NOOP("Setting", "Camera tint"), -1.0, 1.0, 0.05},
    };
    for (const CameraControl &c : camControls) {
        Setting s;
        s.id = c.id; s.pane = "camera"; s.type = "real"; s.label = c.label;
        s.min = c.min; s.max = c.max; s.step = c.step;
        const QString key = c.key;
        s.read = [this, key] {
            if (!hasOmarchyCommand("omarchy-camera"))
                return QVariant();
            const ProcResult r = run("omarchy-camera", {"status", "--json"}, 5000);
            if (!r.ok())
                return QVariant();
            const QJsonObject o = QJsonDocument::fromJson(r.out).object();
            const QJsonValue val = o.contains(key) ? o.value(key) : o.value("controls").toObject().value(key);
            return val.isDouble() ? QVariant(val.toDouble()) : QVariant();
        };
        s.write = [this, key](const QVariant &v) {
            return runOk("omarchy-camera", {key, "--", formatFloat(v.toDouble())}, 10000);
        };
        add(s);
    }

    // ---- Laptop speaker tuning & Shure MV7+ onboard DSP -----------------------------
    {
        Setting s;
        s.id = "sound.speakerTuning"; s.pane = "sound"; s.type = "bool"; s.label = "Laptop speaker tuning";
        s.read = [this] {
            if (!hasOmarchyCommand("omarchy-audio-tuning") || output("omarchy-audio-tuning", {"match"}, 5000).isEmpty())
                return QVariant();
            const QString st = output("omarchy-audio-tuning", {"status"}, 5000).toLower();
            return QVariant(st.contains("active") || st.contains("running") || st.contains("enabled"));
        };
        s.write = [this](const QVariant &v) {
            return runOk("omarchy-audio-tuning", {v.toBool() ? "on" : "off"}, 20000);
        };
        add(s);
    }

    auto mv7Json = [this]() {
        if (!hasOmarchyCommand("omarchy-audio-mv7plus"))
            return QJsonObject();
        const ProcResult r = run("omarchy-audio-mv7plus", {"status", "--json"}, 5000);
        return r.ok() ? QJsonDocument::fromJson(r.out).object() : QJsonObject();
    };
    {
        Setting s;
        s.id = "sound.mv7Mode"; s.pane = "sound"; s.type = "choice"; s.label = "MV7+ level mode";
        s.choices = {QStringLiteral("auto"), QStringLiteral("manual")};
        s.read = [mv7Json] {
            const QJsonObject o = mv7Json();
            return o.isEmpty() ? QVariant() : QVariant(o.value("mode").toString());
        };
        s.write = [this](const QVariant &v) { return runOk("omarchy-audio-mv7plus", {"mode", v.toString()}, 10000); };
        add(s);
    }
    {
        Setting s;
        s.id = "sound.mv7Gain"; s.pane = "sound"; s.type = "int"; s.label = "MV7+ gain";
        s.min = 0; s.max = 36; s.step = 1;
        s.read = [mv7Json] {
            const QJsonObject o = mv7Json();
            return o.contains("gain") ? QVariant(o.value("gain").toInt()) : QVariant();
        };
        s.write = [this](const QVariant &v) { return runOk("omarchy-audio-mv7plus", {"gain", QString::number(v.toInt())}, 10000); };
        add(s);
    }
    {
        Setting s;
        s.id = "sound.mv7Tone"; s.pane = "sound"; s.type = "int"; s.label = "MV7+ tone";
        s.min = -100; s.max = 100; s.step = 5;
        s.read = [mv7Json] {
            const QJsonObject o = mv7Json();
            return o.contains("tone") ? QVariant(o.value("tone").toInt()) : QVariant();
        };
        s.write = [this](const QVariant &v) {
            return runOk("omarchy-audio-mv7plus", {"tone", "--", QString::number(v.toInt())}, 10000);
        };
        add(s);
    }
    {
        Setting s;
        s.id = "sound.mv7Hpf"; s.pane = "sound"; s.type = "choice"; s.label = "MV7+ high-pass filter";
        s.choices = {QStringLiteral("off"), QStringLiteral("75"), QStringLiteral("150")};
        s.read = [mv7Json] {
            const QJsonObject o = mv7Json();
            if (o.isEmpty())
                return QVariant();
            const QJsonValue v = o.value("hpf");
            return v.isDouble() ? QVariant(QString::number(v.toInt())) : QVariant(v.toString());
        };
        s.write = [this](const QVariant &v) { return runOk("omarchy-audio-mv7plus", {"hpf", v.toString()}, 10000); };
        add(s);
    }
    for (const QPair<QString, QPair<QString, QString>> &flagOpt : QList<QPair<QString, QPair<QString, QString>>>{
             {"sound.mv7Denoiser", {"denoiser", QT_TRANSLATE_NOOP("Setting", "MV7+ real-time denoiser")}},
             {"sound.mv7Popper", {"popper", QT_TRANSLATE_NOOP("Setting", "MV7+ popper stopper")}},
             {"sound.mv7Limiter", {"limiter", QT_TRANSLATE_NOOP("Setting", "MV7+ limiter")}}}) {
        Setting s;
        s.id = flagOpt.first; s.pane = "sound"; s.type = "bool"; s.label = flagOpt.second.second;
        const QString key = flagOpt.second.first;
        s.read = [mv7Json, key] {
            const QJsonObject o = mv7Json();
            return o.contains(key) ? QVariant(o.value(key).toBool()) : QVariant();
        };
        s.write = [this, key](const QVariant &v) {
            return runOk("omarchy-audio-mv7plus", {key, v.toBool() ? "on" : "off"}, 10000);
        };
        add(s);
    }
    {
        Setting s;
        s.id = "sound.mv7Compressor"; s.pane = "sound"; s.type = "choice"; s.label = "MV7+ compressor";
        s.choices = {QStringLiteral("off"), QStringLiteral("light"), QStringLiteral("medium"), QStringLiteral("heavy")};
        s.read = [mv7Json] {
            const QJsonObject o = mv7Json();
            return o.isEmpty() ? QVariant() : QVariant(o.value("compressor").toString());
        };
        s.write = [this](const QVariant &v) { return runOk("omarchy-audio-mv7plus", {"compressor", v.toString()}, 10000); };
        add(s);
    }
}

QVariant Store::listAgents(const QString &name) {
    if (name == "agentAccounts") {
        if (!hasOmarchyCommand("omarchy-agent-account-list"))
            return QVariantList();
        return QJsonDocument::fromJson(run("omarchy-agent-account-list", {"--json"}, 10000).out).array().toVariantList();
    }
    if (name == "voiceVoices") {
        QVariantList out{QStringLiteral("woman"), QStringLiteral("man")};
        if (hasOmarchyCommand("omarchy-voice")) {
            for (const QString &line : output("omarchy-voice", {"voice", "--list"}, 5000).split('\n', Qt::SkipEmptyParts)) {
                const QString id = line.section('\t', 0, 0).section(' ', 0, 0).trimmed();
                if (validSimpleId(id) && !out.contains(id))
                    out << id;
            }
        }
        return out;
    }
    if (name == "voiceLanguages") {
        QVariantList out{QStringLiteral("auto")};
        if (hasOmarchyCommand("omarchy-voice")) {
            for (const QString &line : output("omarchy-voice", {"language", "--list"}, 5000).split('\n', Qt::SkipEmptyParts)) {
                const QString code = line.section('\t', 0, 0).section(' ', 0, 0).trimmed();
                static const QRegularExpression valid("^[a-z]{2,3}(-[A-Za-z]{2})?$");
                if (valid.match(code).hasMatch() && !out.contains(code))
                    out << code;
            }
        }
        return out;
    }
    if (name == "agentInfo") {
        const QString instructionsPath = m_paths.home + "/.agents/AGENTS.md";
        const bool voiceAvailable = hasOmarchyCommand("omarchy-voice");
        QVariantMap voiceStatus;
        if (voiceAvailable)
            voiceStatus = QJsonDocument::fromJson(run("omarchy-voice", {"status", "--json"}, 5000).out).object().toVariantMap();
        const bool localModelsAvailable = hasOmarchyCommand("omarchy-models")
            && !QStandardPaths::findExecutable("omarchy-local-ai").isEmpty();
        QVariantList localModels;
        QString localModelsSummary;
        if (localModelsAvailable) {
            const ProcResult st = run("omarchy-models", {"status", "--json"}, 8000);
            if (st.ok()) {
                const QJsonDocument d = QJsonDocument::fromJson(st.out);
                if (d.isArray())
                    localModels = d.array().toVariantList();
                else if (d.isObject())
                    localModels = d.object().value("models").toArray().toVariantList();
            } else {
                localModelsSummary = output("omarchy-models", {"status"}, 8000);
            }
        }
        return QVariantMap{
            {"instructionsPath", instructionsPath},
            {"instructionsExists", QFileInfo(instructionsPath).isFile()},
            {"instructionsAvailable", hasOmarchyCommand("omarchy-agent-instructions")},
            {"voiceAvailable", voiceAvailable},
            {"voiceStatus", voiceStatus},
            {"localModelsAvailable", localModelsAvailable},
            {"localModels", localModels},
            {"localModelsSummary", localModelsSummary}};
    }
    if (name == "camera") {
        const QString match = hasOmarchyCommand("omarchy-camera-tuning")
            ? output("omarchy-camera-tuning", {"match"}, 5000) : QString();
        bool tuningActive = false;
        if (!match.isEmpty()) {
            const QString st = output("omarchy-camera-tuning", {"status"}, 5000).toLower();
            tuningActive = st.contains("active") || st.contains("running") || st.contains("enabled");
        }
        QString privacy;
        if (hasOmarchyCommand("omarchy-camera-privacy")) {
            const QString p = output("omarchy-camera-privacy", {"status"}, 5000).trimmed().toLower();
            if (p == "on" || p == "off")
                privacy = p;
        }
        QVariantMap controls;
        bool hasControls = false;
        if (hasOmarchyCommand("omarchy-camera")) {
            const ProcResult r = run("omarchy-camera", {"status", "--json"}, 5000);
            if (r.ok()) {
                const QJsonObject o = QJsonDocument::fromJson(r.out).object();
                controls = o.contains("controls") ? o.value("controls").toObject().toVariantMap() : o.toVariantMap();
                hasControls = !controls.isEmpty();
            }
        }
        return QVariantMap{
            {"webcam", hasOmarchyCommand("omarchy-hw-webcam") && run("omarchy-hw-webcam", {}).ok()},
            {"tuningMatch", match},
            {"tuningActive", tuningActive},
            {"privacy", privacy},
            {"hasControls", hasControls},
            {"controls", controls}};
    }
    if (name == "audioExtras") {
        const QString tuningMatch = hasOmarchyCommand("omarchy-audio-tuning")
            ? output("omarchy-audio-tuning", {"match"}, 5000) : QString();
        bool mv7Connected = false;
        if (hasOmarchyCommand("omarchy-audio-mv7plus")) {
            const ProcResult r = run("omarchy-audio-mv7plus", {"status", "--json"}, 5000);
            mv7Connected = r.ok() && !QJsonDocument::fromJson(r.out).object().isEmpty();
        }
        return QVariantMap{
            {"tuningMatched", !tuningMatch.isEmpty()},
            {"tuningName", tuningMatch},
            {"mv7Connected", mv7Connected}};
    }
    return {};
}

QString Store::actAgents(const QString &action, const QVariantList &args) {
    const QString a0 = args.value(0).toString().trimmed();
    if (action == "agent.accountUse") {
        const QString id = args.value(1).toString().trimmed();
        if (!validAgentProvider(a0) || !validSimpleId(id))
            return tr("Unknown account %1").arg(id.isEmpty() ? a0 : id);
        return runOk("omarchy-agent-account-use", {a0, id}, 15000);
    }
    if (action == "agent.accountThreshold") {
        const int pct = args.value(1).toInt();
        if (!validAgentProvider(a0) || pct < 50 || pct > 100)
            return tr("Choose a percentage between 50 and 100");
        return runOk("omarchy-agent-account-threshold", {a0, QString::number(pct)}, 15000);
    }
    if (action == "agent.accountAdd") {
        if (!a0.isEmpty() && !validAgentProvider(a0))
            return tr("Unknown provider %1").arg(a0);
        return launchTerminal(a0.isEmpty() ? QStringList{"omarchy-agent-account-add"}
                                           : QStringList{"omarchy-agent-account-add", a0});
    }
    if (action == "agent.accountRename") {
        const QString id = args.value(1).toString().trimmed();
        const QString label = args.value(2).toString().trimmed();
        if (!validAgentProvider(a0) || !validSimpleId(id))
            return tr("Unknown account %1").arg(id);
        if (label.isEmpty() || label.size() > 64 || label.contains('\n'))
            return tr("Enter a short name for this account");
        return runOk("omarchy-agent-account-rename", {a0, id, label}, 15000);
    }
    if (action == "agent.accountRemove") {
        const QString id = args.value(1).toString().trimmed();
        if (!validAgentProvider(a0) || !validSimpleId(id))
            return tr("Unknown account %1").arg(id);
        return launchTerminal({"omarchy-agent-account-remove", a0, id});
    }
    if (action == "agent.accountCopy")
        return launchTerminal({"omarchy-agent-account-copy"});
    if (action == "agent.instructionsEdit")
        return launch("omarchy-launch-editor", {m_paths.home + "/.agents/AGENTS.md"});
    if (action == "agent.instructionsLink")
        return runOk("omarchy-agent-instructions", {}, 15000);
    if (action == "models.stop")
        return runOk("omarchy-models", {"stop"}, 30000);
    if (action == "models.panel")
        return runOk("omarchy-shell", {"shell", "summon", "omarchy.agents"}, 5000);
    if (action == "voice.brainMenu")
        return launch("omarchy-voice", {"brain", "--menu"});
    if (action == "camera.reset")
        return runOk("omarchy-camera", {"reset"}, 10000);
    if (action == "camera.tuningReset")
        return runOk("omarchy-camera-tuning", {"reset"}, 15000);
    return tr("Unknown action %1").arg(action);
}

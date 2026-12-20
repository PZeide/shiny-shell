#include "screensaver.hpp"

#include "core.hpp"
#include <QCoreApplication>
#include <QDBusConnectionInterface>
#include <QDBusMessage>
#include <QDBusReply>

namespace Shiny::Session {

ScreenSaver* ScreenSaver::instance() {
    // Clients keep their cookies across QML reloads.
    static auto* service = new ScreenSaver(QCoreApplication::instance());
    return service;
}

ScreenSaver::ScreenSaver(QObject* parent) : QObject(parent) {
    auto bus = QDBusConnection::connectToBus(QDBusConnection::SessionBus, "shiny-screensaver");
    // Subscribe before publishing the service so even short-lived callers are accounted for.
    if (!bus.isConnected() ||
        !bus.connect("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "NameOwnerChanged", this,
                     SLOT(nameOwnerChanged(QString, QString, QString))) ||
        !bus.registerObject("/org/freedesktop/ScreenSaver", this, QDBusConnection::ExportScriptableSlots) ||
        !bus.registerObject("/ScreenSaver", this, QDBusConnection::ExportScriptableSlots)) {
        qCWarning(logSession) << "Could not export the ScreenSaver idle inhibitor:" << bus.lastError().message();
        return;
    }

    auto reply =
        bus.interface()->registerService("org.freedesktop.ScreenSaver", QDBusConnectionInterface::QueueService);
    if (!reply.isValid() || reply.value() == QDBusConnectionInterface::ServiceNotRegistered)
        qCWarning(logSession) << "Could not register org.freedesktop.ScreenSaver:" << reply.error().message();
    else if (reply.value() == QDBusConnectionInterface::ServiceQueued)
        qCInfo(logSession) << "Waiting for the current org.freedesktop.ScreenSaver provider to exit";
}

uint ScreenSaver::Inhibit(const QString&, const QString&) {
    do {
        ++m_nextCookie;
    } while (!m_nextCookie || m_owners.contains(m_nextCookie));

    m_owners.insert(m_nextCookie, message().service());
    if (m_owners.size() == 1)
        emit inhibitedChanged();
    return m_nextCookie;
}

void ScreenSaver::UnInhibit(uint cookie) {
    auto it = m_owners.find(cookie);
    if (it == m_owners.end() || it.value() != message().service()) {
        sendErrorReply(QDBusError::InvalidArgs, "No inhibitor with this cookie belongs to the caller");
        return;
    }

    m_owners.erase(it);
    if (!inhibited())
        emit inhibitedChanged();
}

void ScreenSaver::nameOwnerChanged(const QString& name, const QString& oldOwner, const QString& newOwner) {
    if (!newOwner.isEmpty() || name != oldOwner)
        return;

    const auto removed =
        m_owners.removeIf([&name](QHash<uint, QString>::iterator entry) { return entry.value() == name; });
    if (removed && !inhibited())
        emit inhibitedChanged();
}

} // namespace Shiny::Session

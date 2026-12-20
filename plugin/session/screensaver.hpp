#pragma once

#include <QDBusContext>
#include <QHash>
#include <QObject>

namespace Shiny::Session {

class ScreenSaver : public QObject, protected QDBusContext {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.ScreenSaver")

public:
    static ScreenSaver* instance();
    bool inhibited() const { return !m_owners.isEmpty(); }

public slots:
    Q_SCRIPTABLE uint Inhibit(const QString& application_name, const QString& reason_for_inhibit);
    Q_SCRIPTABLE void UnInhibit(uint cookie);

signals:
    void inhibitedChanged();

private slots:
    void nameOwnerChanged(const QString& name, const QString& oldOwner, const QString& newOwner);

private:
    explicit ScreenSaver(QObject* parent);
    QHash<uint, QString> m_owners;
    uint m_nextCookie = 0;
};

} // namespace Shiny::Session

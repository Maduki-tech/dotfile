pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root

    property var _refs: ({})
    readonly property alias activeModel: notifModel

    ListModel {
        id: notifModel
    }

    NotificationServer {
        id: server
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: false
        imageSupported: false
        keepOnReload: false

        onNotification: notif => {
            notif.tracked = true;
            const isCritical = notif.urgency === NotificationUrgency.Critical;
            const timeoutMs = isCritical ? 0 : (notif.expireTimeout > 0 ? notif.expireTimeout : 5000);
            root._refs[notif.id] = notif;
            notifModel.insert(0, {
                notifId: notif.id,
                summary: notif.summary || "",
                body: notif.body || "",
                appName: notif.appName || "Notification",
                appIcon: notif.appIcon || "",
                critical: isCritical,
                timeoutMs: timeoutMs
            });
            while (notifModel.count > 6) {
                const last = notifModel.get(notifModel.count - 1);
                if (last) root.dismiss(last.notifId);
            }
        }
    }

    function dismiss(id: int): void {
        const ref = root._refs[id];
        if (ref) {
            ref.dismiss();
            delete root._refs[id];
        }
        for (let i = 0; i < notifModel.count; i++) {
            if (notifModel.get(i).notifId === id) {
                notifModel.remove(i);
                break;
            }
        }
    }
}

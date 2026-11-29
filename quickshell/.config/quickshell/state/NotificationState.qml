pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root

    property var _refs: ({})
    property int _nextEntryId: 1
    property bool dnd: false
    property int unreadCount: 0

    readonly property int maxActive: 6
    readonly property int maxHistory: 50
    readonly property alias activeModel: toastModel
    readonly property alias historyModel: histModel
    readonly property int historyCount: histModel.count

    ListModel {
        id: toastModel
    }

    ListModel {
        id: histModel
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
            const nowMs = Date.now();
            const entryId = root._nextEntryId++;
            const summary = notif.summary || "";
            const body = notif.body || "";
            const appName = notif.appName || "Notification";
            const appIcon = notif.appIcon || "";
            const drawerOpen = DrawerState.notificationsOpen;

            histModel.insert(0, {
                entryId: entryId,
                notifId: notif.id,
                summary: summary,
                body: body,
                appName: appName,
                appIcon: appIcon,
                critical: isCritical,
                timestampMs: nowMs,
                read: drawerOpen
            });
            if (!drawerOpen)
                root.unreadCount += 1;

            while (histModel.count > root.maxHistory) {
                const oldest = histModel.get(histModel.count - 1);
                if (oldest && !oldest.read && root.unreadCount > 0)
                    root.unreadCount -= 1;
                histModel.remove(histModel.count - 1);
            }

            const showToast = (!root.dnd || isCritical) && !drawerOpen;
            if (showToast) {
                root._refs[notif.id] = notif;
                toastModel.insert(0, {
                    notifId: notif.id,
                    summary: summary,
                    body: body,
                    appName: appName,
                    appIcon: appIcon,
                    critical: isCritical,
                    timeoutMs: timeoutMs
                });
                while (toastModel.count > root.maxActive) {
                    const last = toastModel.get(toastModel.count - 1);
                    if (last)
                        root.dismissToast(last.notifId);
                }
            } else {
                notif.dismiss();
            }
        }
    }

    function toggleDnd(): void {
        root.dnd = !root.dnd;
    }

    function setDnd(enabled: bool): void {
        root.dnd = enabled;
    }

    function dismissToast(id: int): void {
        const ref = root._refs[id];
        if (ref) {
            ref.dismiss();
            delete root._refs[id];
        }
        for (let i = 0; i < toastModel.count; i++) {
            if (toastModel.get(i).notifId === id) {
                toastModel.remove(i);
                break;
            }
        }
    }

    function dismiss(id: int): void {
        dismissToast(id);
    }

    function removeFromHistory(entryId: int): void {
        for (let i = 0; i < histModel.count; i++) {
            const item = histModel.get(i);
            if (item.entryId === entryId) {
                if (!item.read && root.unreadCount > 0)
                    root.unreadCount -= 1;
                const nid = item.notifId;
                histModel.remove(i);
                dismissToast(nid);
                break;
            }
        }
    }

    function clearHistory(): void {
        while (toastModel.count > 0) {
            const item = toastModel.get(0);
            if (item)
                dismissToast(item.notifId);
            else
                toastModel.remove(0);
        }
        histModel.clear();
        root.unreadCount = 0;
    }

    function markAllRead(): void {
        for (let i = 0; i < histModel.count; i++) {
            if (!histModel.get(i).read)
                histModel.setProperty(i, "read", true);
        }
        root.unreadCount = 0;
    }
}

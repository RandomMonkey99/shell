
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

ShellRoot {
    id: root

    property var notifications: []

    
NotificationServer {
    id: notificationServer

    keepOnReload: true

    bodySupported: true
    bodyMarkupSupported: true
    bodyHyperlinksSupported: true
    bodyImagesSupported: true
    imageSupported: true

    actionsSupported: true
    actionIconsSupported: true
    inlineReplySupported: true

    onNotification: notification => {
        notification.tracked = true

        let updated = root.notifications.slice()
        updated.push(notification)
        root.notifications = updated
    }
}

    NotificationPopup {
        notifications: root.notifications
        onDismissed: id => {
            root.notifications = root.notifications.filter(
                notification => notification.id !== id
            )
        }
    }
}


import QtQuick 2.0
import Sailfish.Silica 1.0

// Asks before opening the server's page to deactivate or delete the account.
// The server does it, in the web browser, after the user logs in there and
// confirms with the password: PixelFish cannot delete an account itself.
Dialog {
    id: dialog

    // "deactivate" or "delete"
    property string mode: "delete"
    property string account: ""
    // The Pixelfed server, e.g. "https://pixelfed.social"
    property string instance: ""

    readonly property bool deleting: mode === "delete"

    allowedOrientations: Orientation.All
    acceptDestinationAction: PageStackAction.Pop

    onAccepted: Qt.openUrlExternally(instance + (deleting ? "/settings/remove/request/permanent"
                                                          : "/settings/remove/request/temporary"))

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        VerticalScrollDecorator {}

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingLarge

            DialogHeader {
                acceptText: qsTr("Open server")
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                text: dialog.deleting ? qsTr("Delete your Pixelfed account?") : qsTr("Deactivate your Pixelfed account?")
                color: Theme.highlightColor
                font.pixelSize: Theme.fontSizeLarge
                font.family: Theme.fontFamilyHeading
                wrapMode: Text.Wrap
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                text: dialog.account
                color: Theme.secondaryHighlightColor
                wrapMode: Text.WrapAnywhere
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                text: dialog.deleting
                      ? qsTr("Deleting removes your photos, videos, comments, followers and the people you follow from the server, for good. It cannot be undone.")
                      : qsTr("Deactivating hides your profile, photos and comments until you log in on the server again. Nothing is deleted.")
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                color: Theme.secondaryColor
                font.pixelSize: Theme.fontSizeSmall
                text: qsTr("Your server's settings page opens in the web browser. Log in there and confirm with your password. On newer servers you find it under Security.")
            }
        }
    }
}

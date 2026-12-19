import QtQuick 2.0
import Sailfish.Silica 1.0

// A box with one number about an account, and what it is below it.
// With clickable, a tap on it gives clicked
Rectangle {
    id: stat
    property alias value: valueLabel.text
    property alias label: nameLabel.text
    property bool clickable: false
    readonly property bool down: mouse.pressed && mouse.containsMouse
    signal clicked()

    height: content.height + 2 * Theme.paddingSmall
    radius: Theme.paddingSmall
    color: Theme.rgba(Theme.highlightBackgroundColor, down ? 0.4 : 0.2)

    MouseArea {
        id: mouse
        anchors.fill: parent
        enabled: stat.clickable
        onClicked: stat.clicked()
    }

    Column {
        id: content
        width: parent.width - 2 * Theme.paddingSmall
        anchors.centerIn: parent

        Label {
            id: valueLabel
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            color: Theme.highlightColor
            font.pixelSize: Theme.fontSizeMedium
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: Theme.fontSizeTiny
        }

        Label {
            id: nameLabel
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            color: Theme.secondaryHighlightColor
            font.pixelSize: Theme.fontSizeExtraSmall
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: Theme.fontSizeTiny
        }
    }
}

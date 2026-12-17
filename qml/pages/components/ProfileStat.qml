import QtQuick 2.0
import Sailfish.Silica 1.0

// A box with one number about an account, and what it is below it
Rectangle {
    property alias value: valueLabel.text
    property alias label: nameLabel.text

    height: content.height + 2 * Theme.paddingSmall
    radius: Theme.paddingSmall
    color: Theme.rgba(Theme.highlightBackgroundColor, 0.2)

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

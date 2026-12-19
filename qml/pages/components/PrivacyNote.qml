import QtQuick 2.0
import Sailfish.Silica 1.0

// Tells that photos are sent without location and camera data
Row {
    x: Theme.horizontalPageMargin
    width: parent ? parent.width - 2 * x : 0
    spacing: Theme.paddingMedium

    Image {
        id: lock
        source: "image://theme/icon-s-secure?" + Theme.highlightColor
        anchors.verticalCenter: parent.verticalCenter
    }

    Label {
        width: parent.width - lock.width - parent.spacing
        wrapMode: Text.Wrap
        font.pixelSize: Theme.fontSizeExtraSmall
        color: Theme.secondaryHighlightColor
        text: qsTr("Location and camera data (EXIF) are removed from the photos before they are uploaded.")
    }
}

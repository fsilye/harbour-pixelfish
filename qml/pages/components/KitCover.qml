import QtQuick 2.0
import Sailfish.Silica 1.0

// The cover of a Starter Kit: the newest photo of three of its people side
// by side, and up to four of their faces at the bottom left.
// covers and faces are lists of picture addresses.
Item {
    id: cover

    property var covers: []
    property var faces: []
    property real faceSize: Theme.iconSizeMedium
    property bool dimmed: false

    height: width / 3
    clip: true

    Row {
        anchors.fill: parent
        spacing: 1
        Repeater {
            model: 3
            Rectangle {
                width: (cover.width - 2) / 3
                height: cover.height
                color: Theme.rgba(Theme.highlightBackgroundColor, 0.15)
                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    clip: true
                    asynchronous: true
                    sourceSize.width: width
                    sourceSize.height: height
                    source: index < cover.covers.length ? cover.covers[index] : ""
                    opacity: cover.dimmed ? 0.6 : 1
                }
            }
        }
    }

    Row {
        anchors {
            left: parent.left
            leftMargin: Theme.paddingMedium
            bottom: parent.bottom
            bottomMargin: Theme.paddingMedium
        }
        spacing: -cover.faceSize / 3
        Repeater {
            model: Math.min(4, cover.faces.length)
            RoundAvatar {
                width: cover.faceSize
                source: cover.faces[index]
                ring: true
            }
        }
    }
}

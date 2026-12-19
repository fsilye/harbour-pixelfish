import QtQuick 2.0
import Sailfish.Silica 1.0
import "../../lib/API.js" as Logic

// One emoji: the Twemoji picture when Twemoji is on, else the system font
Item {
    id: cell

    property string glyph
    property real size: Theme.iconSizeMedium

    width: size
    height: size

    Image {
        id: picture
        visible: status === Image.Ready
        source: appWindow.twemoji ? Logic.emojiUrl(cell.glyph) : ""
        anchors.fill: parent
        sourceSize.width: width
        sourceSize.height: height
        asynchronous: true
    }

    Label {
        visible: !picture.visible
        text: cell.glyph
        font.pixelSize: cell.size * 0.8
        anchors.centerIn: parent
    }
}

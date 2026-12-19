import QtQuick 2.0
import Sailfish.Silica 1.0

// The photos of a post, over the whole width.
// In the feed: one photo, or the first two side by side with "+N" on the
// second; a tap opens the post. On the post page (carousel): all of them
// to swipe through, with "2/3", dots and the alt text; a tap shows the
// photo full screen.
Item {
    id: photoBlock

    property ListModel model
    property bool carousel: false
    property bool sensitive: false
    property string spoiler: ""
    property int count: model ? model.count : 0
    property int currentIndex: carousel ? slides.currentIndex : 0

    // Never taller than the phone is wide, also in landscape
    property real maxHeight: Math.min(Screen.width, Screen.height)

    height: {
        if (count === 0) return 0
        if (carousel) return Math.min(width, maxHeight) + dots.height
        if (count === 1) return Math.min(Math.round(width * 0.8), maxHeight)
        return Math.min(Math.round((width - gap) / 2 * 1.3), maxHeight)
    }

    readonly property int gap: 2

    function showFullScreen(index) {
        var m = model.get(index)
        pageStack.push(Qt.resolvedUrl("MediaFullScreen.qml"), {
                           "previewURL": String(m.preview_url || ""),
                           "mediaURL": String(m.url || ""),
                           "type": String(m.type || ""),
                           "description": String(m.description || ""),
                           "mediaModel": model,
                           "startIndex": index
                       })
    }

    // One photo, with a mark for a video
    Component {
        id: tile
        Item {
            property string previewUrl
            property string mediaUrl
            property string mediaType
            property string altText

            Rectangle {
                anchors.fill: parent
                color: Theme.rgba(Theme.highlightBackgroundColor, 0.1)
            }
            Image {
                anchors.centerIn: parent
                visible: img.status !== Image.Ready
                source: "image://theme/" + (mediaType === "video" || mediaType === "gifv"
                                            ? "icon-m-file-video" : "icon-m-image") + "?" + Theme.secondaryColor
            }
            Image {
                id: img
                anchors.fill: parent
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                clip: true
                source: previewUrl || (mediaType === "image" ? mediaUrl : "")
                opacity: status === Image.Ready ? 1 : 0
                Behavior on opacity { FadeAnimator {} }
            }
            Image {
                visible: mediaType === "video" || mediaType === "gifv"
                anchors.centerIn: parent
                source: "image://theme/icon-l-play?#ffffff"
            }
        }
    }

    // In the feed
    Row {
        visible: !carousel
        width: parent.width
        spacing: photoBlock.gap

        Repeater {
            model: carousel ? null : photoBlock.model
            Loader {
                visible: index < 2
                width: photoBlock.count > 1 ? (photoBlock.width - photoBlock.gap) / 2 : photoBlock.width
                height: photoBlock.height
                sourceComponent: tile
                onLoaded: {
                    item.previewUrl = Qt.binding(function() { return preview_url || "" })
                    item.mediaUrl = Qt.binding(function() { return url || "" })
                    item.mediaType = Qt.binding(function() { return type || "" })
                }

                Label {
                    visible: index === 1 && photoBlock.count > 2
                    anchors.centerIn: parent
                    text: "+" + (photoBlock.count - 2)
                    font.pixelSize: Theme.fontSizeHuge
                    color: "white"
                    style: Text.Raised
                    styleColor: Theme.rgba("black", 0.5)
                }
            }
        }
    }

    // On the post page
    SlideshowView {
        id: slides
        visible: carousel
        width: parent.width
        height: carousel ? Math.min(width, maxHeight) : 0
        itemWidth: width
        clip: true
        model: carousel ? photoBlock.model : null
        // Only swipes when there is something to swipe to
        interactive: photoBlock.count > 1

        delegate: MouseArea {
            width: slides.width
            height: slides.height
            onClicked: photoBlock.showFullScreen(index)

            Loader {
                anchors.fill: parent
                sourceComponent: tile
                onLoaded: {
                    item.previewUrl = Qt.binding(function() { return preview_url || "" })
                    item.mediaUrl = Qt.binding(function() { return url || "" })
                    item.mediaType = Qt.binding(function() { return type || "" })
                }
            }

            Rectangle {
                visible: typeof description !== "undefined" && description && description.length > 0
                anchors { left: parent.left; bottom: parent.bottom; margins: Theme.paddingMedium }
                width: altLabel.width + Theme.paddingSmall * 2
                height: altLabel.height + Theme.paddingSmall
                radius: Theme.paddingSmall / 2
                color: Theme.rgba("black", 0.6)

                Label {
                    id: altLabel
                    anchors.centerIn: parent
                    text: "ALT"
                    font.pixelSize: Theme.fontSizeTiny
                    font.bold: true
                    color: "white"
                }
            }
        }
    }

    // "2/3" at the top right
    Rectangle {
        visible: carousel && photoBlock.count > 1
        anchors { right: parent.right; top: parent.top; margins: Theme.paddingMedium }
        width: counter.width + 2 * Theme.paddingMedium
        height: counter.height + Theme.paddingSmall
        radius: height / 2
        color: Theme.rgba("black", 0.5)

        Label {
            id: counter
            anchors.centerIn: parent
            text: (slides.currentIndex + 1) + "/" + photoBlock.count
            font.pixelSize: Theme.fontSizeExtraSmall
            color: "white"
        }
    }

    // A dot for each photo
    Item {
        id: dots
        visible: carousel
        anchors.bottom: parent.bottom
        width: parent.width
        height: carousel ? Theme.paddingLarge * 2 : 0

        Row {
            anchors.centerIn: parent
            spacing: Theme.paddingSmall
            visible: photoBlock.count > 1
            Repeater {
                model: carousel ? photoBlock.count : 0
                Rectangle {
                    width: Theme.paddingSmall
                    height: width
                    radius: width / 2
                    color: index === slides.currentIndex ? Theme.highlightColor : Theme.secondaryColor
                }
            }
        }
    }

    // Sensitive photos are hidden until tapped
    Rectangle {
        id: cover
        visible: photoBlock.sensitive
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: parent.height - dots.height
        color: Theme.highlightDimmerColor

        Column {
            anchors.centerIn: parent
            width: parent.width - 2 * Theme.horizontalPageMargin
            spacing: Theme.paddingMedium
            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                source: "image://theme/icon-l-attention?" + Theme.highlightColor
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                color: Theme.highlightColor
                font.pixelSize: Theme.fontSizeSmall
                text: photoBlock.spoiler !== "" ? photoBlock.spoiler
                                                  //: Over a photo marked as sensitive, until it is tapped
                                                : qsTr("Sensitive content. Tap to show.")
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: cover.visible = false
        }
    }
}

import QtQuick 2.5
import Sailfish.Silica 1.0

// The description (alt text) of one photo, for people who cannot see it
Dialog {
    id: dialog

    property alias text: field.text
    property string source: ""
    property int number: 1

    allowedOrientations: Orientation.All

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        VerticalScrollDecorator {}

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingMedium

            DialogHeader {
                title: qsTr("Photo %1").arg(dialog.number)
            }

            Image {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                height: Math.min(width, dialog.height / 3)
                fillMode: Image.PreserveAspectFit
                sourceSize.width: width
                asynchronous: true
                autoTransform: true
                source: dialog.source
            }

            TextArea {
                id: field
                width: parent.width
                focus: true
                label: qsTr("Description (alt text)")
                placeholderText: qsTr("Describe the photo for people who cannot see it")
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryHighlightColor
                text: qsTr("Screen readers read the description aloud. Say what the photo shows, and what matters in it.")
            }
        }
    }
}

import QtQuick 2.5
import Sailfish.Silica 1.0
import "../lib/API.js" as Logic
import "components"

// A new post, step 2: the caption, who sees the post, its language and
// whether it is sensitive, with the uploads of step 1 going on below.
// "Publish" is possible when all the photos are on the server.
Dialog {
    id: details
    // A tap on the cover does not leave a post being written
    readonly property bool composer: true

    allowedOrientations: Orientation.All

    // Step 1, NewPostPage: the photos and where to go back to
    property var post
    property string language: Logic.postLanguage()

    readonly property int maxChars: appWindow.instanceMaxChars
    readonly property bool tooLong: caption.text.length > maxChars

    canAccept: post && post.allUploaded && !tooLong
    acceptDestination: Qt.resolvedUrl("PublishPage.qml")
    // Silica makes the next page as soon as this one is shown, so the page
    // reads the post from here when it publishes, see values()
    acceptDestinationProperties: ({ "post": post, "details": details })

    function values() {
        return {
            caption: caption.text,
            visibility: ["public", "unlisted", "private"][visibilityBox.currentIndex],
            language: language,
            sensitive: sensitiveSwitch.checked,
            spoilerText: sensitiveSwitch.checked ? warningField.text : ""
        }
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        VerticalScrollDecorator {}

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingSmall

            DialogHeader {
                acceptText: qsTr("Publish")
                cancelText: qsTr("Back")
            }

            // The photos, small, in their order
            Row {
                x: Theme.horizontalPageMargin
                spacing: Theme.paddingSmall
                Repeater {
                    model: details.post ? details.post.photos : null
                    Image {
                        width: Math.min(Theme.itemSizeMedium,
                                        (details.width - 2 * Theme.horizontalPageMargin) / Math.max(4, details.post.photos.count) - Theme.paddingSmall)
                        height: width
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: width
                        sourceSize.height: height
                        asynchronous: true
                        autoTransform: true
                        source: model.path
                    }
                }
            }

            Item { width: 1; height: Theme.paddingMedium }

            TextArea {
                id: caption
                width: parent.width
                text: details.post ? details.post.initialText : ""
                label: tooLong ? qsTr("%n character(s) too many", "", caption.text.length - maxChars)
                               : qsTr("Caption")
                placeholderText: qsTr("Write a caption …")
                color: tooLong ? Theme.errorColor : Theme.primaryColor
            }

            ComboBox {
                id: visibilityBox
                label: qsTr("Who can see it")
                menu: ContextMenu {
                    MenuItem { text: qsTr("Public") }
                    MenuItem { text: qsTr("Unlisted") }
                    MenuItem { text: qsTr("Followers only") }
                }
            }

            ValueButton {
                label: qsTr("Language")
                value: Logic.languageName(details.language)
                onClicked: {
                    var page = pageStack.push(Qt.resolvedUrl("LanguagePage.qml"), { current: details.language })
                    page.chosen.connect(function(code) {
                        details.language = code
                        Logic.setPostLanguage(code)
                    })
                }
            }

            TextSwitch {
                id: sensitiveSwitch
                text: qsTr("Sensitive content")
                description: qsTr("The photos are hidden behind a warning")
            }

            TextField {
                id: warningField
                visible: sensitiveSwitch.checked
                width: parent.width
                label: qsTr("Warning (optional)")
                placeholderText: qsTr("What the warning says")
            }

            SectionHeader {
                text: post && post.allUploaded ? qsTr("Uploaded") : qsTr("Uploading")
            }

            Repeater {
                model: details.post ? details.post.photos : null
                Item {
                    width: column.width
                    height: Theme.itemSizeExtraSmall

                    Label {
                        id: name
                        x: Theme.horizontalPageMargin
                        width: Theme.itemSizeLarge
                        anchors.verticalCenter: parent.verticalCenter
                        text: qsTr("Photo %1").arg(index + 1)
                        font.pixelSize: Theme.fontSizeExtraSmall
                    }

                    Rectangle {
                        id: track
                        anchors {
                            left: name.right; right: stateLabel.left
                            rightMargin: Theme.paddingMedium
                            verticalCenter: parent.verticalCenter
                        }
                        height: Theme.paddingSmall
                        radius: height / 2
                        color: Theme.rgba(Theme.highlightBackgroundColor, 0.2)

                        Rectangle {
                            height: parent.height
                            radius: parent.radius
                            width: parent.width * (model.status === "done" ? 1 : model.progress)
                            color: model.status === "failed" ? Theme.errorColor : Theme.highlightColor
                        }
                    }

                    Label {
                        id: stateLabel
                        anchors {
                            right: parent.right; rightMargin: Theme.horizontalPageMargin
                            verticalCenter: parent.verticalCenter
                        }
                        width: Theme.itemSizeMedium
                        horizontalAlignment: Text.AlignRight
                        font.pixelSize: Theme.fontSizeExtraSmall
                        color: model.status === "failed" ? Theme.errorColor : Theme.secondaryHighlightColor
                        text: model.status === "done" ? "✓"
                            : model.status === "uploading" ? qsTr("%1 %").arg(Math.round(model.progress * 100))
                            : model.status === "preparing" ? qsTr("preparing")
                            : model.status === "failed" ? qsTr("failed")
                            : qsTr("waiting")
                    }
                }
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: details.post && details.post.countStatus("failed", details.post.photos.revision) > 0
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.errorColor
                text: qsTr("A photo could not be uploaded. Go back to try it again or remove it.")
            }

            Item { width: 1; height: Theme.paddingMedium }

            PrivacyNote {}
        }
    }
}

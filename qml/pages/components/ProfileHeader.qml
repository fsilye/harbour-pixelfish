import QtQuick 2.0
import Sailfish.Silica 1.0
import "../../lib/API.js" as Logic

// The top of a profile: the banner image in its own colours, with the
// avatar on it and the name and the username to the right of it; under it
// the badges.
Item {
    id: profileHeader

    property int value: 0
    property string title: ""
    property string description: ""
    property string image: ""
    property string bg: ""

    width: parent.width
    height: banner.height + (infoLbl.visible ? infoColumn.height + Theme.paddingLarge * 2 : Theme.paddingLarge)

    // The banner: the image as it is, with no tint over it
    Item {
        id: banner
        width: parent.width
        height: isPortrait ? Math.round(width / 3) : Math.round(width / 6)
        clip: true

        // Shown only while there is no banner image
        Rectangle {
            anchors.fill: parent
            visible: bgImage.status !== Image.Ready
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.rgba(Theme.highlightBackgroundColor, 0.3) }
                GradientStop { position: 1.0; color: Theme.rgba(Theme.highlightDimmerColor, 0.3) }
            }
        }

        Image {
            id: bgImage
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            source: bg
            anchors.fill: parent
        }

        Image {
            id: avatarImage
            asynchronous: true
            source: if (avatarImage.status === Image.Error)
                        source = "../../images/icon-l-profile.svg?" + Theme.primaryColor
                    else image
            width: Math.min(Theme.iconSizeExtraLarge, banner.height - 2 * Theme.paddingMedium)
            height: width
            anchors {
                left: parent.left
                leftMargin: Theme.horizontalPageMargin
                verticalCenter: parent.verticalCenter
            }

            MouseArea {
                anchors.fill: parent
                onClicked: {
                    pageStack.push(Qt.resolvedUrl("ProfileImage.qml"), {
                                       "image": image
                                   })
                }
            }
        }

        // The name and the username, to the right of the avatar. On a
        // banner image they have a dark back, to be read on any picture
        Rectangle {
            id: nameBack
            visible: bgImage.status === Image.Ready
            anchors {
                left: nameColumn.left
                leftMargin: -Theme.paddingMedium
                verticalCenter: nameColumn.verticalCenter
            }
            width: Math.min(nameColumn.width, Math.max(profileTitle.contentWidth, profileDescription.contentWidth)) + 2 * Theme.paddingMedium
            height: nameColumn.height + 2 * Theme.paddingSmall
            radius: Theme.paddingSmall
            color: Theme.rgba("black", 0.45)
        }

        Column {
            id: nameColumn
            anchors {
                left: avatarImage.right
                leftMargin: Theme.paddingLarge + Theme.paddingMedium
                right: parent.right
                rightMargin: Theme.horizontalPageMargin + Theme.paddingMedium
                verticalCenter: parent.verticalCenter
            }

            Label {
                id: profileTitle
                text: Logic.emojifyText(title ? title : description.split('@')[0], font.pixelSize, appWindow.twemoji)
                textFormat: Text.StyledText
                font.pixelSize: Theme.fontSizeLarge
                font.family: Theme.fontFamilyHeading
                color: nameBack.visible ? "white" : Theme.highlightColor
                truncationMode: TruncationMode.Fade
                width: parent.width
            }

            Label {
                id: profileDescription
                text: "@" + description
                font.pixelSize: Theme.fontSizeSmall
                color: nameBack.visible ? Qt.rgba(1, 1, 1, 0.8) : Theme.secondaryHighlightColor
                truncationMode: TruncationMode.Fade
                width: parent.width
            }
        }
    }

    Column {
        id: infoColumn
        anchors {
            top: banner.bottom
            topMargin: Theme.paddingMedium
            left: parent.left
            leftMargin: Theme.horizontalPageMargin
            right: parent.right
            rightMargin: Theme.horizontalPageMargin
        }
        spacing: Theme.paddingSmall

        // Badges: group, follows you, locked, bot
        Row {
            id: infoLbl
            spacing: Theme.paddingMedium
            visible: followed_by || locked || bot || group
            height: visible ? Theme.iconSizeSmall + Theme.paddingSmall : 0

            Rectangle {
                id: groupBg
                visible: (group ? true : false)
                radius: Theme.paddingSmall
                color: Theme.secondaryHighlightColor
                width: groupLbl.width + 2*Theme.paddingLarge
                height: parent.height

                Label {
                    id: groupLbl
                    text: qsTr("Group")
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.primaryColor
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Rectangle {
                id: followingBg
                visible: (followed_by ? true : false)
                radius: Theme.paddingSmall
                color: Theme.secondaryHighlightColor
                width: followingLbl.width + 2*Theme.paddingLarge
                height: parent.height

                Label {
                    id: followingLbl
                    text: qsTr("Follows you")
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.primaryColor
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Rectangle {
                id: lockedBg
                visible: (locked ? true : false)
                radius: Theme.paddingSmall
                color: Theme.secondaryHighlightColor
                width: lockedImg.width + 2*Theme.paddingLarge
                height: parent.height

                HighlightImage {
                    id: lockedImg
                    source: "image://theme/icon-s-secure?"
                    width: Theme.fontSizeExtraSmall
                    height: width
                    color: Theme.primaryColor
                    anchors.horizontalCenter: lockedBg.horizontalCenter
                    anchors.verticalCenter: lockedBg.verticalCenter
                }
            }

            Rectangle {
                id: botBg
                visible: (bot ? true : false)
                radius: Theme.paddingSmall
                color: Theme.secondaryHighlightColor
                width: botLbl.width + 2*Theme.paddingLarge
                height: parent.height

                Label {
                    id: botLbl
                    text: qsTr("Bot")
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.primaryColor
                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        verticalCenter: parent.verticalCenter
                    }
                }
            }
        }
    }
}

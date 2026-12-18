import QtQuick 2.2
import Sailfish.Silica 1.0
import "../../lib/API.js" as Logic


// All likes and boosts on one toot as a single row in Notifications: the
// picture and name of the account that liked or boosted it last, how many
// others did the same, the start of the toot, and the numbers of likes and
// boosts. Tapping the row shows everyone who liked or boosted the toot.
BackgroundItem {
    id: likesRow

    readonly property bool isBoost: model.type === "reblog"
    readonly property int favourites: model.status_favourites_count || 0
    readonly property int reblogs: model.status_reblogs_count || 0
    // Liked and boosted: the row names both
    readonly property bool both: favourites > 0 && reblogs > 0
    // The toot's own counts also have the likes and boosts not loaded here.
    // With both, an account that liked and boosted the toot counts twice:
    // the server does not tell how many accounts did either.
    readonly property int others: Math.max(0, (both ? favourites + reblogs
                                                    : (isBoost ? reblogs : favourites)) - 1)
    readonly property string userName: "<b>@" + model.reblog_account_username + "</b>"
    readonly property string previewImage: {
        if (typeof model.attachments === "undefined" || !model.attachments || !model.attachments.count)
            return ""
        return model.attachments.get(0).preview_url || ""
    }

    // From the labels and not from the column, which gets its height too late
    // for the list to place the next row
    height: Math.max(avatar.height, title.height + info.spacing
                                    + Math.max(tootText.height + info.spacing + counts.height,
                                               preview.visible ? preview.height : 0))
            + 2 * Theme.paddingLarge

    Image {
        id: avatar
        width: Theme.iconSizeMedium
        height: width
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: width
        sourceSize.height: height
        source: model.reblog_account_avatar || ""
        anchors {
            left: parent.left
            leftMargin: Theme.horizontalPageMargin
            top: parent.top
            topMargin: Theme.paddingLarge
        }

        // Shown while the picture loads, or when there is none
        Icon {
            visible: avatar.status !== Image.Ready
            source: "image://theme/icon-m-person"
            anchors.centerIn: parent
        }

        MouseArea {
            anchors.fill: parent
            onClicked: pageStack.push(Qt.resolvedUrl("../ProfilePage.qml"), {
                                          "display_name": model.reblog_account_display_name,
                                          "username": model.reblog_account_acct,
                                          "user_id": model.reblog_account_id,
                                          "profileImage": model.reblog_account_avatar,
                                          "profileBackground": model.reblog_account_header,
                                          "note": model.reblog_account_note,
                                          "url": model.reblog_account_url,
                                          "followers_count": model.reblog_account_followers_count,
                                          "following_count": model.reblog_account_following_count,
                                          "statuses_count": model.reblog_account_statuses_count,
                                          "locked": model.reblog_account_locked,
                                          "bot": model.reblog_account_bot,
                                          "group": model.reblog_account_group
                                      })
        }
    }

    // Star at the corner of the picture
    Rectangle {
        width: star.width + Theme.paddingSmall
        height: width
        radius: width / 2
        color: Theme.highlightDimmerColor
        anchors {
            horizontalCenter: avatar.right
            verticalCenter: avatar.bottom
        }

        Icon {
            id: star
            width: Theme.iconSizeExtraSmall
            height: width
            source: likesRow.isBoost ? "image://theme/icon-s-retweet" : "image://theme/icon-s-favorite"
            color: Theme.highlightColor
            anchors.centerIn: parent
        }
    }

    Label {
        id: date
        text: Format.formatDate(model.created_at, Formatter.DurationElapsedShort)
        font.pixelSize: Theme.fontSizeExtraSmall
        color: likesRow.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
        anchors {
            right: parent.right
            rightMargin: Theme.horizontalPageMargin
            top: avatar.top
            topMargin: Theme.paddingSmall
        }
    }

    Column {
        id: info
        spacing: Theme.paddingSmall
        anchors {
            left: avatar.right
            leftMargin: Theme.paddingLarge
            right: parent.right
            rightMargin: Theme.horizontalPageMargin
            top: avatar.top
        }

        Label {
            id: title
            width: parent.width - date.width - Theme.paddingMedium
            text: {
                if (likesRow.both)
                    //: %1 is the name of the account that liked or boosted the toot last
                    return qsTr("%1 and %n other(s) favourited or boosted", "", likesRow.others).arg(likesRow.userName)
                if (likesRow.isBoost)
                    return likesRow.others > 0
                            //: %1 is the name of the account that boosted the toot last
                            ? qsTr("%1 and %n other(s) boosted", "", likesRow.others).arg(likesRow.userName)
                            //: %1 is the name of the only account that boosted the toot
                            : qsTr("%1 boosted").arg(likesRow.userName)
                return likesRow.others > 0
                        //: %1 is the name of the account that liked the toot last
                        ? qsTr("%1 and %n other(s) favourited", "", likesRow.others).arg(likesRow.userName)
                        //: %1 is the name of the only account that liked the toot
                        : qsTr("%1 favourited").arg(likesRow.userName)
            }
            textFormat: Text.StyledText
            font.pixelSize: Theme.fontSizeSmall
            color: likesRow.highlighted ? Theme.highlightColor : Theme.primaryColor
            wrapMode: Text.Wrap
        }

        Row {
            width: parent.width
            spacing: Theme.paddingMedium

            Column {
                width: parent.width - (preview.visible ? preview.width + parent.spacing : 0)
                spacing: info.spacing

                Label {
                    id: tootText
                    width: parent.width
                    text: Logic.plainPreview(model.content, model.status_spoiler_text)
                    textFormat: Text.StyledText
                    font.pixelSize: Theme.fontSizeExtraSmall * appWindow.fontScale
                    color: likesRow.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }

                // Numbers of likes and boosts
                Row {
                    id: counts
                    height: Theme.iconSizeExtraSmall
                    spacing: Theme.paddingSmall

                    Icon {
                        width: Theme.iconSizeExtraSmall
                        height: width
                        source: "image://theme/icon-s-favorite"
                        color: Theme.secondaryHighlightColor
                    }
                    Label {
                        text: likesRow.favourites
                        font.pixelSize: Theme.fontSizeExtraSmall
                        color: Theme.secondaryHighlightColor
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Item {
                        width: Theme.paddingLarge
                        height: 1
                    }
                    Icon {
                        width: Theme.iconSizeExtraSmall
                        height: width
                        source: "image://theme/icon-s-retweet"
                        color: Theme.secondaryHighlightColor
                    }
                    Label {
                        text: likesRow.reblogs
                        font.pixelSize: Theme.fontSizeExtraSmall
                        color: Theme.secondaryHighlightColor
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            // First picture of the toot
            Image {
                id: preview
                visible: likesRow.previewImage.length > 0 && !model.status_sensitive
                width: Theme.iconSizeMedium
                height: width
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                clip: true
                sourceSize.height: height * 2
                source: visible ? likesRow.previewImage : ""
            }
        }
    }

    onClicked: {
        var m = Qt.createQmlObject('import QtQuick 2.0; ListModel { dynamicRoles:true }', myList, 'InternalQmlObject')
        m.append(Logic.copyRow(mdl.get(index)))
        pageStack.push(Qt.resolvedUrl("../FavouritedByPage.qml"), {
                           "statusId": model.status_id,
                           "statusUrl": model.status_url || "",
                           "statusUri": model.status_uri || "",
                           "username": "@" + model.account_acct,
                           "preview": Logic.plainPreview(model.content, model.status_spoiler_text),
                           "favouritesCount": likesRow.favourites,
                           "reblogsCount": likesRow.reblogs,
                           "list": likesRow.isBoost ? "reblogged_by" : "favourited_by",
                           "tootModel": m
                       })
    }
}

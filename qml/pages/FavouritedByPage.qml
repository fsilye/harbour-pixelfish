import QtQuick 2.2
import Sailfish.Silica 1.0
import "../lib/API.js" as Logic

// Everyone who liked or boosted one toot, as one timeline, newest first: the
// profile picture, whether they follow the user, when it happened, and a
// star or boost icon. Opened from the likes and boosts in Notifications; the
// toot itself is at the top and opens the thread. See "statusReactions" in
// Worker.js for where the accounts and times come from.
Page {
    id: favouritedByPage

    property string statusId: ""
    property string statusUrl: ""
    property string statusUri: ""
    property string username: ""
    property string preview: ""
    // When the toot was made: older notifications are not looked at
    property var statusCreatedAt
    property int favouritesCount: 0
    property int reblogsCount: 0
    property ListModel tootModel

    property bool loading: false
    property bool loadFailed: false
    // Answers to an earlier load are left out
    property int request: 0

    allowedOrientations: Orientation.All

    // "5 min" for a time in milliseconds, "" when it is not known
    function timeText(time) {
        return time > 0 ? Format.formatDate(new Date(time), Formatter.DurationElapsedShort) : ""
    }

    SilicaListView {
        id: accountList
        anchors.fill: parent
        model: ListModel { id: eventModel }

        header: Column {
            width: accountList.width

            PageHeader {
                title: qsTr("Favourited and boosted")
                description: {
                    var parts = []
                    if (favouritedByPage.favouritesCount > 0)
                        parts.push(qsTr("%n favourited", "", favouritedByPage.favouritesCount))
                    if (favouritedByPage.reblogsCount > 0)
                        parts.push(qsTr("%n boosted", "", favouritedByPage.reblogsCount))
                    return parts.join(" · ")
                }
            }

            BackgroundItem {
                id: tootItem
                width: parent.width
                height: tootColumn.height + 2 * Theme.paddingMedium
                onClicked: pageStack.push(Qt.resolvedUrl("ConversationPage.qml"), {
                                              headerTitle: qsTr("Conversation"),
                                              "status_id": favouritedByPage.statusId,
                                              "status_url": favouritedByPage.statusUrl,
                                              "status_uri": favouritedByPage.statusUri,
                                              "username": favouritedByPage.username,
                                              mdl: favouritedByPage.tootModel,
                                              type: "reply"
                                          })

                Rectangle {
                    anchors.fill: parent
                    color: Theme.rgba(Theme.highlightBackgroundColor, 0.15)
                }

                Column {
                    id: tootColumn
                    spacing: Theme.paddingSmall
                    anchors {
                        left: parent.left
                        leftMargin: Theme.horizontalPageMargin
                        right: parent.right
                        rightMargin: Theme.horizontalPageMargin
                        verticalCenter: parent.verticalCenter
                    }

                    Label {
                        width: parent.width
                        visible: text.length > 0
                        text: favouritedByPage.preview
                        textFormat: Text.StyledText
                        font.pixelSize: Theme.fontSizeSmall * appWindow.fontScale
                        color: tootItem.highlighted ? Theme.highlightColor : Theme.primaryColor
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                        elide: Text.ElideRight
                    }

                    Label {
                        width: parent.width
                        text: qsTr("Open toot")
                        horizontalAlignment: Text.AlignRight
                        font.pixelSize: Theme.fontSizeExtraSmall
                        color: Theme.highlightColor
                    }
                }
            }

            Item {
                width: 1
                height: Theme.paddingMedium
            }
        }

        PullDownMenu {
            MenuItem {
                text: qsTr("Reload")
                onClicked: favouritedByPage.load()
            }
        }

        delegate: ListItem {
            id: delegate

            contentHeight: Math.max(avatar.height, accountInfo.height) + Theme.paddingMedium * 2

            Image {
                id: avatar
                width: Theme.iconSizeMedium
                height: width
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: width
                sourceSize.height: height
                source: model.account_avatar
                anchors {
                    left: parent.left
                    leftMargin: Theme.horizontalPageMargin
                    verticalCenter: parent.verticalCenter
                }

                // Shown while the picture loads, or when there is none
                Icon {
                    visible: avatar.status !== Image.Ready
                    source: "image://theme/icon-m-person"
                    anchors.centerIn: parent
                }
            }

            Column {
                id: accountInfo
                anchors {
                    left: avatar.right
                    leftMargin: Theme.paddingLarge
                    right: reactionIcon.left
                    rightMargin: Theme.paddingMedium
                    verticalCenter: parent.verticalCenter
                }

                Label {
                    width: parent.width
                    text: Logic.emojifyText(model.account_display_name ? model.account_display_name : model.account_username, font.pixelSize, appWindow.twemoji)
                    textFormat: Text.StyledText
                    color: delegate.highlighted ? Theme.highlightColor : Theme.primaryColor
                    font.pixelSize: Theme.fontSizeSmall
                    truncationMode: TruncationMode.Fade
                }

                Label {
                    width: parent.width
                    text: "@" + model.account_acct
                    color: delegate.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeExtraSmall
                    truncationMode: TruncationMode.Fade
                }

                // Whether the account follows the user (left out for the
                // user's own account), and when it liked or boosted
                Row {
                    width: parent.width
                    spacing: Theme.paddingSmall
                    visible: followsLabel.visible || timeLabel.text.length > 0

                    Label {
                        id: followsLabel
                        visible: model.follows_you !== ""
                        text: model.follows_you === "yes" ? qsTr("Follows you") : qsTr("Does not follow you")
                        color: model.follows_you === "yes" || delegate.highlighted
                               ? Theme.highlightColor : Theme.secondaryColor
                        font.pixelSize: Theme.fontSizeExtraSmall
                    }
                    Label {
                        visible: followsLabel.visible && timeLabel.text.length > 0
                        text: "·"
                        color: Theme.secondaryColor
                        font.pixelSize: Theme.fontSizeExtraSmall
                    }
                    Label {
                        id: timeLabel
                        text: favouritedByPage.timeText(model.reaction_time)
                        color: delegate.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
                        font.pixelSize: Theme.fontSizeExtraSmall
                    }
                }
            }

            // Liked or boosted
            Icon {
                id: reactionIcon
                source: model.reaction === "reblog" ? "image://theme/icon-s-retweet" : "image://theme/icon-s-favorite"
                color: Theme.highlightColor
                anchors {
                    right: parent.right
                    rightMargin: Theme.horizontalPageMargin
                    verticalCenter: parent.verticalCenter
                }
            }

            onClicked: pageStack.push(Qt.resolvedUrl("ProfilePage.qml"), {
                                          "display_name": model.account_display_name,
                                          "username": model.account_acct,
                                          "user_id": model.account_id,
                                          "profileImage": model.account_avatar,
                                          "profileBackground": model.account_header,
                                          "note": model.account_note,
                                          "url": model.account_url,
                                          "followers_count": model.account_followers_count,
                                          "following_count": model.account_following_count,
                                          "statuses_count": model.account_statuses_count,
                                          "locked": model.account_locked,
                                          "bot": model.account_bot,
                                          "group": model.account_group
                                      })
        }

        ViewPlaceholder {
            enabled: accountList.count === 0 && !favouritedByPage.loading
            text: favouritedByPage.loadFailed ? qsTr("Could not load accounts") : qsTr("No favourites or boosts")
        }

        BusyIndicator {
            size: BusyIndicatorSize.Large
            anchors.centerIn: parent
            running: favouritedByPage.loading && accountList.count === 0
        }

        VerticalScrollDecorator {}
    }

    WorkerScript {
        id: reactionsWorker
        source: "../lib/Worker.js"
        onMessage: {
            if (messageObject.request !== favouritedByPage.request) return
            // Still loading: give it more time
            if (messageObject.action === "statusReactionsProgress") {
                loadTimeout.restart()
                return
            }
            if (messageObject.action !== "statusReactions") return
            loadTimeout.stop()
            favouritedByPage.loading = false
            favouritedByPage.loadFailed = !messageObject.success
            if (!messageObject.success) return
            eventModel.clear()
            for (var i = 0; i < messageObject.events.length; i++)
                eventModel.append(messageObject.events[i])
            // All are loaded: the numbers are then exact
            if (messageObject.complete) {
                favouritedByPage.favouritesCount = messageObject.favourites
                favouritedByPage.reblogsCount = messageObject.reblogs
            }
        }
    }

    function load() {
        request++
        loading = true
        loadTimeout.restart()
        reactionsWorker.sendMessage({
                                        "action": "statusReactions",
                                        "request": request,
                                        "statusId": statusId,
                                        "createdAt": statusCreatedAt ? new Date(statusCreatedAt).getTime() : 0,
                                        "conf": Logic.conf
                                    })
    }

    // The worker sends no answer when no account is logged in
    Timer {
        id: loadTimeout
        interval: 30 * 1000
        onTriggered: favouritedByPage.loading = false
    }

    Component.onCompleted: load()
}

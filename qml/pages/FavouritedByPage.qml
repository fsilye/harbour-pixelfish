import QtQuick 2.2
import Sailfish.Silica 1.0
import "../lib/API.js" as Logic

// Everyone who liked one toot (GET /api/v1/statuses/:id/favourited_by), with
// their profile picture and whether they follow the user. Opened from the
// likes in Notifications; the toot itself is at the top and opens the thread.
Page {
    id: favouritedByPage

    property string statusId: ""
    property string statusUrl: ""
    property string statusUri: ""
    property string username: ""
    property string preview: ""
    property int favouritesCount: 0
    property ListModel tootModel

    property bool loading: false
    property bool loadFailed: false
    // Where the next page of accounts starts, "" when all are loaded
    property string nextMaxId: ""

    allowedOrientations: Orientation.All

    SilicaListView {
        id: accountList
        anchors.fill: parent
        model: ListModel { id: accountModel }

        header: Column {
            width: accountList.width

            PageHeader {
                title: qsTr("Favourited by")
                description: favouritedByPage.favouritesCount > 0
                             ? qsTr("%n account(s)", "", favouritedByPage.favouritesCount) : ""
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
                onClicked: favouritedByPage.load(false)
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
                    right: parent.right
                    rightMargin: Theme.horizontalPageMargin
                    verticalCenter: parent.verticalCenter
                }

                Label {
                    width: parent.width
                    text: model.account_display_name ? model.account_display_name : model.account_username
                    textFormat: Text.PlainText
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

                // Left out when the server did not tell, and for the user's own account
                Label {
                    width: parent.width
                    visible: model.follows_you !== ""
                    text: model.follows_you === "yes" ? qsTr("Follows you") : qsTr("Does not follow you")
                    color: model.follows_you === "yes" || delegate.highlighted
                           ? Theme.highlightColor : Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeExtraSmall
                    truncationMode: TruncationMode.Fade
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

        footer: Item {
            width: accountList.width
            height: Theme.itemSizeMedium

            BusyIndicator {
                size: BusyIndicatorSize.Small
                anchors.centerIn: parent
                running: favouritedByPage.loading && accountList.count > 0
            }
        }

        // Load the next accounts when the end of the list is reached
        onAtYEndChanged: if (atYEnd && count > 0 && favouritedByPage.nextMaxId !== "") favouritedByPage.load(true)

        ViewPlaceholder {
            enabled: accountList.count === 0 && !favouritedByPage.loading
            text: favouritedByPage.loadFailed ? qsTr("Could not load accounts") : qsTr("No favourites")
        }

        BusyIndicator {
            size: BusyIndicatorSize.Large
            anchors.centerIn: parent
            running: favouritedByPage.loading && accountList.count === 0
        }

        VerticalScrollDecorator {}
    }

    WorkerScript {
        id: likesWorker
        source: "../lib/Worker.js"
        onMessage: {
            if (messageObject.action !== "favouritedBy") return
            loadTimeout.stop()
            favouritedByPage.loading = false
            favouritedByPage.loadFailed = !messageObject.success
            if (messageObject.success) {
                favouritedByPage.nextMaxId = messageObject.nextMaxId
                // All are loaded: the number is then exact
                if (messageObject.nextMaxId === "")
                    favouritedByPage.favouritesCount = accountModel.count
            }
        }
    }

    function load(more) {
        if (loading) return
        loading = true
        loadTimeout.restart()
        likesWorker.sendMessage({
                                    "action": "favouritedBy",
                                    "statusId": statusId,
                                    "maxId": more ? nextMaxId : "",
                                    "model": accountModel,
                                    "conf": Logic.conf
                                })
    }

    // The worker sends no answer when no account is logged in
    Timer {
        id: loadTimeout
        interval: 30 * 1000
        onTriggered: favouritedByPage.loading = false
    }

    Component.onCompleted: load(false)
}

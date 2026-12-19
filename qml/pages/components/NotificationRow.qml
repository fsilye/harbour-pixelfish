import QtQuick 2.2
import Sailfish.Silica 1.0
import "../../lib/API.js" as Logic

// One notification as a row: the picture of who did it, with a small mark
// for what happened; a line such as "Kari and 4 others liked your photo";
// the time; and on the right the photo it is about, or a button to follow
// back or to accept a follow request.
// Tap: who liked it (likes, shares), the post (comments, mentions) or the
// profile (followers). The picture opens the profile.
ListItem {
    id: row

    readonly property string kind: model.type
    readonly property bool isLike: kind === "favourite"
    readonly property bool isShare: kind === "reblog"
    readonly property bool isFollow: kind === "follow"
    readonly property bool isRequest: kind === "follow_request"
    readonly property bool hasPost: typeof model.status_id !== "undefined" && model.status_id !== null
                                    && String(model.status_id) !== ""
    // A reply to one of the user's posts is a comment; other mentions name them
    readonly property bool isComment: kind === "mention" && !!model.status_in_reply_to_id
                                      && String(model.status_in_reply_to_account_id) === myId
    readonly property string myId: {
        var a = Logic.getActiveAccount()
        return a && a.accountId ? String(a.accountId) : ""
    }

    readonly property string actorId: model.n_account_id || model.account_id || ""
    readonly property string actorAcct: model.n_account_acct || model.account_acct || ""
    readonly property string actorName: model.n_account_name || model.account_display_name || actorAcct
    readonly property string actorAvatar: model.n_account_avatar || model.account_avatar || ""

    // The likes and shares on a post are one row: the others who did the same
    readonly property int others: isLike ? Math.max(0, (model.status_favourites_count || 0) - 1)
                                         : isShare ? Math.max(0, (model.status_reblogs_count || 0) - 1) : 0

    // The photo on the right: of the post, or for a comment of the post
    // commented on, which is fetched
    property string thumb: {
        if (!hasPost || isComment) return parentThumb
        if (typeof model.attachments === "undefined" || !model.attachments || !model.attachments.count) return ""
        return String(model.attachments.get(0).preview_url || "")
    }
    property string parentThumb: ""

    // For followers: whether the user follows them already; for requests:
    // whether it was accepted or declined
    property string followState: ""     // "", "following", "requested"
    property string requestState: ""    // "", "accepted", "declined"
    property bool busy: false

    contentHeight: Math.max(Theme.itemSizeLarge, label.height + 2 * Theme.paddingMedium)
    menu: isRequest && requestState === "" ? requestMenu : null

    function plain(html) {
        return String(html || "").replace(/<br\s*\/?>/gi, " ").replace(/<[^>]*>/g, "")
                .replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">")
                .replace(/&quot;/g, "\"").replace(/&#39;/g, "'").replace(/\s+/g, " ").trim()
    }

    function esc(s) {
        return String(s || "").replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
    }

    // The time since, short: "5 min", "3 h", "2 d", or the date
    function since(date) {
        var d = new Date(date)
        var mins = Math.floor((new Date() - d) / 60000)
        //: Time since a notification, in minutes. Keep it short
        if (mins < 60) return qsTr("%1 min").arg(Math.max(1, mins))
        //: Time since a notification, in hours. Keep it short
        if (mins < 1440) return qsTr("%1 h").arg(Math.floor(mins / 60))
        //: Time since a notification, in days. Keep it short
        if (mins < 7 * 1440) return qsTr("%1 d").arg(Math.floor(mins / 1440))
        return Qt.formatDate(d, Qt.DefaultLocaleShortDate)
    }

    function sentence() {
        var who = "<b>" + Logic.emojifyText(esc(actorName), Theme.fontSizeSmall, appWindow.twemoji) + "</b>"
        //: In a notification: "Kari and 4 others liked your photo"
        if (others > 0) who = qsTr("%1 and %n other(s)", "", others).arg(who)
        var text = plain(model.content)
        if (text.length > 120) text = text.substring(0, 120) + "…"
        text = esc(text)
        //: Notification. %1 is who, in bold
        if (isLike) return qsTr("%1 liked your photo").arg(who)
        //: Notification. %1 is who, in bold
        if (isShare) return qsTr("%1 shared your photo").arg(who)
        //: Notification. %1 is who, in bold; %2 is the start of the comment
        if (isComment) return qsTr("%1 commented: %2").arg(who).arg(text)
        //: Notification. %1 is who, in bold; %2 is the start of the post
        if (kind === "mention") return qsTr("%1 mentioned you: %2").arg(who).arg(text)
        //: Notification. %1 is who, in bold
        if (isFollow) return qsTr("%1 started following you").arg(who)
        //: Notification. %1 is who, in bold
        if (isRequest) return qsTr("%1 wants to follow you").arg(who)
        //: Notification: a poll the user voted in or made has ended
        if (kind === "poll") return qsTr("A poll has ended")
        //: Notification. %1 is who, in bold: they edited a post the user shared or liked
        if (kind === "update") return qsTr("%1 edited a post").arg(who)
        //: Notification. %1 is who, in bold: someone the user follows posted
        if (kind === "status") return qsTr("%1 posted").arg(who)
        //: Notification of a kind the app does not know. %1 is who, in bold
        return qsTr("%1 sent a notification").arg(who)
    }

    function kindIcon() {
        if (isLike) return "image://theme/icon-s-favorite"
        if (isShare) return "image://theme/icon-s-retweet"
        if (kind === "mention") return "image://theme/icon-s-chat"
        if (isFollow || isRequest) return "image://theme/icon-s-installed"
        return "image://theme/icon-s-alarm"
    }

    function openProfile() {
        if (!actorId && !actorAcct) return
        pageStack.push(Qt.resolvedUrl("../ProfilePage.qml"), {
                           "display_name": actorName,
                           "username": actorAcct,
                           "user_id": String(actorId),
                           "profileImage": actorAvatar,
                           "profileBackground": model.n_account_header || ""
                       })
    }

    function openPost() {
        var m = Qt.createQmlObject('import QtQuick 2.0; ListModel { dynamicRoles:true }', myList, 'InternalQmlObject')
        m.append(Logic.copyRow(mdl.get(index)))
        pageStack.push(Qt.resolvedUrl("../ConversationPage.qml"), {
                           headerTitle: qsTr("Conversation"),
                           "status_id": model.status_id,
                           "status_url": model.status_url || "",
                           "status_uri": model.status_uri || "",
                           "username": "@" + (model.account_acct || ""),
                           mdl: m,
                           type: "reply"
                       })
    }

    function openLikes() {
        var m = Qt.createQmlObject('import QtQuick 2.0; ListModel { dynamicRoles:true }', myList, 'InternalQmlObject')
        m.append(Logic.copyRow(mdl.get(index)))
        pageStack.push(Qt.resolvedUrl("../FavouritedByPage.qml"), {
                           "statusId": model.status_id,
                           "statusUrl": model.status_url || "",
                           "statusUri": model.status_uri || "",
                           "username": "@" + model.account_acct,
                           "preview": Logic.plainPreview(model.content, model.status_spoiler_text),
                           "favouritesCount": model.status_favourites_count || 0,
                           "reblogsCount": model.status_reblogs_count || 0,
                           "statusCreatedAt": model.status_created_at,
                           "tootModel": m
                       })
    }

    function follow() {
        busy = true
        Logic.api.post("accounts/" + actorId + "/follow", {}, function(r) {
            busy = false
            followState = r && r.following ? "following" : (r && r.requested ? "requested" : "")
        }, function() { busy = false })
    }

    function answerRequest(accept) {
        busy = true
        Logic.api.post("follow_requests/" + actorId + (accept ? "/authorize" : "/reject"), {}, function() {
            busy = false
            requestState = accept ? "accepted" : "declined"
        }, function() { busy = false })
    }

    onClicked: {
        if ((isLike || isShare) && hasPost) openLikes()
        else if (isFollow || isRequest || !hasPost) openProfile()
        else openPost()
    }

    Component.onCompleted: {
        if (isFollow && actorId) {
            Logic.api.get("accounts/relationships", [{ name: "id[]", data: actorId }], function(data) {
                var r = data && data.length ? data[0] : null
                if (r) followState = r.following ? "following" : (r.requested ? "requested" : "")
            })
        }
        if (isComment && model.status_in_reply_to_id) {
            var id = String(model.status_in_reply_to_id)
            if (Logic.parentThumbs[id] !== undefined) {
                parentThumb = Logic.parentThumbs[id]
            } else {
                Logic.api.get("statuses/" + id, [], function(s) {
                    var m = s && s.media_attachments && s.media_attachments.length ? s.media_attachments[0] : null
                    var url = m ? (m.preview_url || m.url || "") : ""
                    Logic.parentThumbs[id] = url
                    parentThumb = url
                })
            }
        }
    }

    Component {
        id: requestMenu
        ContextMenu {
            MenuItem {
                //: In the menu of a follow request
                text: qsTr("Accept")
                onClicked: row.answerRequest(true)
            }
            MenuItem {
                //: In the menu of a follow request
                text: qsTr("Decline")
                onClicked: row.answerRequest(false)
            }
        }
    }

    // The picture of who did it, with the mark for what happened
    Image {
        id: avatar
        x: Theme.horizontalPageMargin
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.iconSizeMedium
        height: width
        asynchronous: true
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: width
        sourceSize.height: height
        source: status === Image.Error ? "../../images/icon-m-profile.svg?" + Theme.primaryColor : row.actorAvatar

        MouseArea {
            anchors.fill: parent
            onClicked: row.openProfile()
        }

        Rectangle {
            anchors { right: parent.right; bottom: parent.bottom; margins: -Theme.paddingSmall }
            width: Theme.iconSizeExtraSmall + Theme.paddingSmall
            height: width
            radius: width / 2
            color: Theme.highlightDimmerColor

            Image {
                anchors.centerIn: parent
                width: Theme.iconSizeExtraSmall
                height: width
                sourceSize.width: width
                sourceSize.height: height
                source: row.kindIcon().indexOf("image://") === 0 ? row.kindIcon() + "?" + Theme.highlightColor : row.kindIcon()
            }
        }
    }

    Label {
        id: label
        anchors {
            left: avatar.right
            leftMargin: Theme.paddingLarge
            right: side.left
            rightMargin: Theme.paddingMedium
            verticalCenter: parent.verticalCenter
        }
        wrapMode: Text.Wrap
        maximumLineCount: 3
        elide: Text.ElideRight
        textFormat: Text.StyledText
        font.pixelSize: Theme.fontSizeSmall
        color: row.highlighted ? Theme.highlightColor : Theme.primaryColor
        text: row.sentence() + " <font color='" + Theme.secondaryColor + "'>· " + row.since(model.created_at) + "</font>"
    }

    // The photo, or the button
    Item {
        id: side
        anchors {
            right: parent.right
            rightMargin: Theme.horizontalPageMargin
            verticalCenter: parent.verticalCenter
        }
        height: Theme.itemSizeMedium
        width: row.thumb !== "" ? Theme.itemSizeMedium
                                : (followButton.visible || requestButton.visible || stateLabel.visible)
                                  ? Math.max(followButton.visible ? followButton.width : 0,
                                             requestButton.visible ? requestButton.width : 0,
                                             stateLabel.visible ? stateLabel.width : 0)
                                  : 0

        Image {
            anchors.fill: parent
            visible: row.thumb !== ""
            asynchronous: true
            fillMode: Image.PreserveAspectCrop
            clip: true
            sourceSize.width: width
            sourceSize.height: height
            source: row.thumb
        }

        Button {
            id: followButton
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            visible: row.isFollow && row.followState === "" && row.actorId !== ""
            enabled: !row.busy
            preferredWidth: Theme.buttonWidthTiny
            //: Button in a notification about a new follower. Keep it short
            text: qsTr("Follow")
            onClicked: row.follow()
        }

        Button {
            id: requestButton
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            visible: row.isRequest && row.requestState === "" && row.actorId !== ""
            enabled: !row.busy
            preferredWidth: Theme.buttonWidthTiny
            //: Button in a follow request. Keep it short
            text: qsTr("Accept")
            onClicked: row.answerRequest(true)
        }

        Label {
            id: stateLabel
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            visible: (row.isFollow && row.followState !== "") || (row.isRequest && row.requestState !== "")
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.secondaryHighlightColor
            text: row.isRequest ? (row.requestState === "accepted"
                                   //: A follow request after it was accepted
                                   ? qsTr("Accepted")
                                   //: A follow request after it was declined
                                   : qsTr("Declined"))
                                : (row.followState === "following"
                                   //: A new follower the user follows too
                                   ? qsTr("Following")
                                   //: Follow sent, waiting for the other to accept
                                   : qsTr("Requested"))
        }
    }
}

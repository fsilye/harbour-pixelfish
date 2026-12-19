import QtQuick 2.2
import Sailfish.Silica 1.0
import "../lib/API.js" as Logic
import "./components/"

// One Starter Kit (GET /api/v1.2/starter-kits/:id): its cover, name, who
// made it and what it is about, a button that follows everyone in it at
// once (POST /api/v1.2/starter-kits/:id/follow-all), and its people, each
// with a follow button and their three newest photos.
Page {
    id: kitPage

    property string kitId: ""
    property string kitName: ""
    property int itemCount: 0
    property var covers: []
    property var faces: []

    property string description: ""
    property string ownerName: ""
    property string ownerAcct: ""
    property string kitUrl: ""
    property string tagName: ""
    property bool isOwner: false
    property int followAllCount: 0

    property bool loading: false
    property bool failed: false
    property bool followingAll: false

    allowedOrientations: Orientation.All

    ListModel { id: membersModel }

    function load() {
        loading = true
        failed = false
        Logic.api.get("v1.2/starter-kits/" + kitId, [], function(k) {
            loading = false
            if (!k || !k.id) { failed = true; return }
            kitName = k.name || kitName
            description = k.description || ""
            kitUrl = k.url || ""
            tagName = k.tag && k.tag.name ? String(k.tag.name) : ""
            isOwner = k.is_owner === true
            followAllCount = k.follow_all_count || 0
            if (k.account) {
                ownerName = k.account.display_name || k.account.username || ""
                ownerAcct = k.account.acct || ""
            }
            var members = k.members || []
            membersModel.clear()
            var newCovers = []
            var newFaces = []
            for (var i = 0; i < members.length; i++) {
                var m = members[i]
                var a = m ? m.account : null
                if (!a || !a.id) continue
                var previews = []
                var p = m.previews || []
                for (var j = 0; j < p.length && previews.length < 3; j++) {
                    if (!p[j] || p[j].sensitive) continue
                    var u = p[j].preview_url || p[j].url
                    if (u) previews.push(String(u))
                }
                if (previews.length && newCovers.length < 3 && k.sensitive !== true) newCovers.push(previews[0])
                if (a.avatar && newFaces.length < 4) newFaces.push(String(a.avatar))
                membersModel.append({
                                        "accountId": String(a.id),
                                        "acct": a.acct || a.username || "",
                                        "name": a.display_name || a.username || a.acct || "",
                                        "avatar": a.avatar || "",
                                        "header": a.header || "",
                                        "note": a.note || "",
                                        "url": a.url || "",
                                        "followers": a.followers_count || 0,
                                        "followingCount": a.following_count || 0,
                                        "statuses": a.statuses_count || 0,
                                        "locked": a.locked === true,
                                        "pending": m.state !== "accepted",
                                        "follow": m.following ? "following" : (m.requested ? "requested" : "none"),
                                        "busy": false,
                                        "previews": previews.join("\n")
                                    })
            }
            itemCount = membersModel.count
            if (newCovers.length) covers = newCovers
            faces = newFaces
        }, function() {
            loading = false
            failed = true
        })
    }

    function rowFor(accountId) {
        for (var i = 0; i < membersModel.count; i++)
            if (membersModel.get(i).accountId === String(accountId)) return i
        return -1
    }

    function followAll() {
        followingAll = true
        Logic.api.post("v1.2/starter-kits/" + kitId + "/follow-all", {}, function(r) {
            followingAll = false
            var followed = r && r.followed ? r.followed : []
            var requested = r && r.requested ? r.requested : []
            for (var i = 0; i < followed.length; i++) {
                var f = rowFor(followed[i])
                if (f >= 0) membersModel.setProperty(f, "follow", "following")
            }
            for (var j = 0; j < requested.length; j++) {
                var q = rowFor(requested[j])
                if (q >= 0) membersModel.setProperty(q, "follow", "requested")
            }
            followAllCount = 0
            if (r && r.limit_reached)
                //: Follow all stopped at the server's limit of accounts one may follow
                notice.show(qsTr("You follow as many accounts as your server allows"))
            else
                //: After Follow all in a Starter Kit
                notice.show(qsTr("You now follow %n people", "", followed.length + requested.length))
        }, function() {
            followingAll = false
            //: Follow all in a Starter Kit failed
            notice.show(qsTr("Could not follow everyone"))
        })
    }

    function toggleFollow(index) {
        var row = membersModel.get(index)
        var unfollow = row.follow === "following" || row.follow === "requested"
        membersModel.setProperty(index, "busy", true)
        Logic.api.post("accounts/" + row.accountId + (unfollow ? "/unfollow" : "/follow"), {}, function(r) {
            membersModel.setProperty(index, "busy", false)
            membersModel.setProperty(index, "follow", r && r.following ? "following" : (r && r.requested ? "requested" : "none"))
            updateFollowAllCount()
        }, function() {
            membersModel.setProperty(index, "busy", false)
            //: Following someone failed
            notice.show(qsTr("Could not follow %1").arg("@" + row.acct))
        })
    }

    // The people Follow all would follow now
    property string myId: ""
    function updateFollowAllCount() {
        var n = 0
        for (var i = 0; i < membersModel.count; i++) {
            var m = membersModel.get(i)
            if (!m.pending && m.follow === "none" && m.accountId !== myId) n++
        }
        followAllCount = n
    }

    function openProfile(index) {
        var m = membersModel.get(index)
        pageStack.push(Qt.resolvedUrl("ProfilePage.qml"), {
                           "display_name": m.name,
                           "username": m.acct,
                           "user_id": m.accountId,
                           "profileImage": m.avatar,
                           "profileBackground": m.header,
                           "note": m.note,
                           "url": m.url,
                           "followers_count": m.followers,
                           "following_count": m.followingCount,
                           "statuses_count": m.statuses,
                           "locked": m.locked
                       })
    }

    Component.onCompleted: {
        load()
        Logic.api.get("accounts/verify_credentials", [], function(me) {
            if (me && me.id) myId = String(me.id)
        })
    }

    // A short message at the bottom
    Rectangle {
        id: notice
        z: 10
        function show(text) { noticeLabel.text = text; opacity = 1; noticeTimer.restart() }
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: noticeLabel.height + 2 * Theme.paddingLarge
        color: Theme.rgba(Theme.highlightDimmerColor, 0.9)
        opacity: 0
        visible: opacity > 0
        Behavior on opacity { FadeAnimator {} }
        Label {
            id: noticeLabel
            anchors.centerIn: parent
            width: parent.width - 2 * Theme.horizontalPageMargin
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            color: Theme.highlightColor
        }
        Timer { id: noticeTimer; interval: 4000; onTriggered: notice.opacity = 0 }
    }

    SilicaListView {
        id: list
        anchors.fill: parent
        model: membersModel

        PullDownMenu {
            MenuItem {
                visible: kitPage.kitUrl !== ""
                //: Pulley menu of a Starter Kit
                text: qsTr("Copy link")
                onClicked: {
                    Clipboard.text = kitPage.kitUrl
                    //: The link to a Starter Kit is copied
                    notice.show(qsTr("Link copied"))
                }
            }
            MenuItem {
                visible: kitPage.kitUrl !== ""
                //: Pulley menu of a Starter Kit
                text: qsTr("Open in browser")
                onClicked: Qt.openUrlExternally(kitPage.kitUrl)
            }
            MenuItem {
                text: qsTr("Reload")
                onClicked: kitPage.load()
            }
        }

        header: Column {
            width: list.width
            spacing: Theme.paddingSmall

            KitCover {
                width: parent.width
                height: Math.min(width / 3, kitPage.height / 3)
                covers: kitPage.covers
                faces: kitPage.faces
                faceSize: Theme.iconSizeMedium * 1.2
            }

            Item { width: 1; height: Theme.paddingSmall }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                text: kitPage.kitName
                font.pixelSize: Theme.fontSizeLarge
                font.bold: true
                color: Theme.highlightColor
                wrapMode: Text.Wrap
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                text: (kitPage.ownerName !== ""
                       //: Who made a Starter Kit
                       ? qsTr("by %1").arg(kitPage.ownerName) + " · "
                       : "") + qsTr("%n people", "", kitPage.itemCount)
                      + (kitPage.tagName !== "" ? " · #" + kitPage.tagName : "")
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryHighlightColor
                wrapMode: Text.Wrap
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                visible: text !== ""
                text: kitPage.description
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.highlightColor
            }

            Item { width: 1; height: Theme.paddingSmall }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: kitPage.followAllCount > 0
                enabled: !kitPage.followingAll
                preferredWidth: Theme.buttonWidthLarge
                //: Follows everyone in a Starter Kit one does not follow yet
                text: qsTr("Follow all %1").arg(kitPage.followAllCount)
                onClicked: kitPage.followAll()
            }

            Item { width: 1; height: Theme.paddingMedium }
        }

        delegate: Item {
            id: member
            width: list.width
            height: personRow.height + photos.height + Theme.paddingLarge

            BackgroundItem {
                id: personRow
                width: parent.width
                height: Theme.itemSizeMedium
                onClicked: kitPage.openProfile(index)

                RoundAvatar {
                    id: face
                    width: Theme.iconSizeMedium * 1.2
                    anchors { left: parent.left; leftMargin: Theme.horizontalPageMargin; verticalCenter: parent.verticalCenter }
                    source: model.avatar
                    name: model.name
                }
                Column {
                    anchors {
                        left: face.right
                        leftMargin: Theme.paddingMedium
                        right: followButton.visible ? followButton.left : (waiting.visible ? waiting.left : parent.right)
                        rightMargin: Theme.paddingMedium
                        verticalCenter: parent.verticalCenter
                    }
                    Label {
                        width: parent.width
                        text: Logic.emojifyText(model.name, font.pixelSize, appWindow.twemoji)
                        textFormat: Text.StyledText
                        font.bold: true
                        truncationMode: TruncationMode.Fade
                        color: personRow.highlighted ? Theme.highlightColor : Theme.primaryColor
                    }
                    Label {
                        width: parent.width
                        text: "@" + model.acct
                        font.pixelSize: Theme.fontSizeExtraSmall
                        color: Theme.secondaryHighlightColor
                        truncationMode: TruncationMode.Fade
                    }
                }
                Button {
                    id: followButton
                    visible: !model.pending && model.accountId !== kitPage.myId
                    enabled: !model.busy
                    preferredWidth: Theme.buttonWidthExtraSmall
                    anchors { right: parent.right; rightMargin: Theme.horizontalPageMargin; verticalCenter: parent.verticalCenter }
                    text: model.follow === "following" ? qsTr("Following ✓")
                                                       : model.follow === "requested" ? qsTr("Requested")
                                                                                      : qsTr("Follow")
                    onClicked: kitPage.toggleFollow(index)
                }
                // Asked to be in the kit, and has not said yes yet
                Label {
                    id: waiting
                    visible: model.pending
                    anchors { right: parent.right; rightMargin: Theme.horizontalPageMargin; verticalCenter: parent.verticalCenter }
                    //: Someone asked to be in a Starter Kit who has not said yes yet
                    text: qsTr("Waiting")
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryColor
                }
            }

            // The three newest photos, a tap opens the profile
            Row {
                id: photos
                anchors { top: personRow.bottom; left: parent.left; leftMargin: face.x + face.width + Theme.paddingMedium }
                readonly property real cell: (member.width - anchors.leftMargin - Theme.horizontalPageMargin - 2 * spacing) / 3
                spacing: Theme.paddingSmall / 2
                height: model.previews !== "" ? Math.min(cell, Theme.itemSizeHuge) : 0
                visible: model.previews !== ""
                Repeater {
                    model: member.previewList === "" ? [] : member.previewList.split("\n")
                    BackgroundItem {
                        width: photos.cell
                        height: photos.height
                        onClicked: kitPage.openProfile(member.memberIndex)
                        Rectangle {
                            anchors.fill: parent
                            color: Theme.rgba(Theme.highlightBackgroundColor, 0.15)
                        }
                        Image {
                            anchors.fill: parent
                            fillMode: Image.PreserveAspectCrop
                            clip: true
                            asynchronous: true
                            sourceSize.width: width
                            sourceSize.height: height
                            source: modelData
                            opacity: parent.highlighted ? 0.6 : 1
                        }
                    }
                }
            }
            property int memberIndex: index
            property string previewList: model.previews
        }

        footer: Item {
            width: list.width
            height: kitPage.loading ? Theme.itemSizeMedium : Theme.paddingLarge
            BusyIndicator {
                anchors.centerIn: parent
                size: BusyIndicatorSize.Small
                running: kitPage.loading
            }
        }

        ViewPlaceholder {
            enabled: !kitPage.loading && (kitPage.failed || membersModel.count === 0)
            text: kitPage.failed
                  //: A Starter Kit could not be fetched
                  ? qsTr("Could not load the Starter Kit")
                  //: A Starter Kit with nobody in it
                  : qsTr("Nobody in this Starter Kit yet")
            hintText: kitPage.failed ? qsTr("Pull down to try again") : ""
        }

        VerticalScrollDecorator {}
    }
}

import QtQuick 2.0
import Sailfish.Silica 1.0
import QtGraphicalEffects 1.0
import "../lib/API.js" as Logic
import "./components/"


Page {
    id: profilePage

    property ListModel tweets
    property string display_name: ""
    property string username: ""
    property string profileImage: ""
    property string profileBackground: ""
    property string note: ""
    property string url: ""
    property string user_id: ""
    property int statuses_count
    property int following_count
    property int followers_count
    property bool locked: false
    property bool bot: false
    property bool group: false
    property bool following: false
    property bool followed_by: false
    property bool requested: false
    property bool blocking: false
    property bool muting: false
    property bool domain_blocking: false
    property date created_at
    // The year the account was made, 0 until known
    property int created_year: 0
    property bool debug: false


    // The effective value will be restricted by ApplicationWindow.allowedOrientations
    allowedOrientations: Orientation.All
    WorkerScript {
        id: worker
        source: "../lib/Worker.js"
        onMessage: {

            if (debug) console.log(JSON.stringify(messageObject.action))

            // Some messages from the worker have no action
            if (!messageObject.action) return

            // The account was looked up by name: the action is the whole
            // request, "accounts/search?limit=1&q=..."
            if (messageObject.action.indexOf("accounts/search") === 0 && messageObject.data) {
                user_id = messageObject.data.id
                followers_count = messageObject.data.followers_count
                following_count = messageObject.data.following_count
                username = messageObject.data.acct
                display_name = messageObject.data.display_name
                profileImage = messageObject.data.avatar_static
                profileBackground = messageObject.data.header_static

                var msg = {
                    'action'    : "accounts/relationships/",
                    'params'    : [ {name: "id[]", data: user_id}],
                    'conf'      : Logic.conf
                };
                worker.sendMessage(msg);
                loadAccount()
                // The list's own first load may still be waiting, and will do it
                if (!list.initialLoadPending) list.loadData("prepend")
            }

            if(messageObject.action === "accounts/relationships/"){
                following = messageObject.data.following
                requested = messageObject.data.requested
                followed_by = messageObject.data.followed_by
                blocking = messageObject.data.blocking
                muting = messageObject.data.muting
                domain_blocking = messageObject.data.domain_blocking
            }
            switch (messageObject.key) {
            case 'followers_count':
                followers_count = messageObject.data
                break;
            case 'following_count':
                following_count = messageObject.data
                break;
            /* case 'acct':
                username = messageObject.data
                break; */
            case 'created_at':
                created_at = messageObject.data
                // From the text, so the time zone cannot move it to another year
                created_year = parseInt(String(messageObject.data).substring(0, 4), 10) || 0
                break;
            case 'statuses_count':
                statuses_count = messageObject.data
                break;
            case 'note':
                note = messageObject.data
                break;
            case 'url':
                url = messageObject.data
                break;
            case 'following':
                following = messageObject.data
                followers_count = followers_count + (following ? 1 : - 1)
                break;
            case 'muting':
                muting = messageObject.data
                break;
            case 'blocking':
                blocking = messageObject.data
                // followers_count = followers_count + (blocking ? -1 : 0)
                break;
            }
        }
    }

    // Fetch the whole account: fresh numbers, and when it was made. The
    // worker sends one message for each property, see the keys above
    function loadAccount() {
        worker.sendMessage({
            'action'    : "accounts/" + user_id,
            'conf'      : Logic.conf
        })
    }

    // A number with the separators of the phone's language, e.g. 12 345
    function formatCount(count) {
        return Number(count).toLocaleString(Qt.locale(), 'f', 0)
    }

    Component.onCompleted: {
        if (user_id) {
            loadAccount()
            worker.sendMessage({
                'action'    : "accounts/relationships/",
                'params'    : [ {name: "id[]", data: user_id} ],
                'conf'      : Logic.conf
            })

        } else {
            var user = username
            if (user.indexOf('@') == 0)
                user = user.slice(1)
            user = user.replace('@'+Logic.getActiveAccount().instance.split('//')[1], "")
            var resolve = user.indexOf('@') > -1

            if (resolve && Logic.getActiveAccount().type === 1)
                // With Pixelfed and "@" in q parameter, it returns 404 and crashes, so we disable this for now
                return

            worker.sendMessage({
                'action'    : "accounts/search?limit=1&q=" + user + '&resolve=' + resolve,
                'conf'      : Logic.conf
            })
        }
    }

    // Grid of pictures, or the posts as a list
    property bool gridMode: true
    // The user's own profile: no follow, mention, mute or block
    readonly property bool isMe: user_id !== "" && Logic.getActiveAccount()
                                 && String(Logic.getActiveAccount().accountId) === String(user_id)

    function send(action) {
        worker.sendMessage({
            'method'    : 'POST',
            'params'    : [],
            'action'    : "accounts/" + user_id + action,
            'conf'      : Logic.conf
        })
    }

    // Loads the next page when the end of the grid or the list is near.
    // Also after each load: a page of only replies adds nothing, and then
    // nothing scrolls to ask again
    property int emptyLoads: 0
    property int countBefore: 0
    function loadMoreIfNear() {
        if (list.mdl.count === 0 || list.loadStarted || list.deduping || list.reachedEnd) return
        var view = gridMode ? grid : list
        var margin = gridMode ? 2 * grid.cellHeight : list.height / 2
        if (view.contentY + view.height <= view.originY + view.contentHeight - margin) return
        // Pages that keep adding nothing: stop after a few
        emptyLoads = list.mdl.count === countBefore ? emptyLoads + 1 : 0
        if (emptyLoads > 5) return
        countBefore = list.mdl.count
        list.loadStarted = true
        list.loadData("append")
    }

    Connections {
        target: list
        onLoadStartedChanged: if (!list.loadStarted) moreTimer.restart()
    }
    Timer {
        id: moreTimer
        interval: 300
        onTriggered: loadMoreIfNear()
    }

    function refresh() {
        if (user_id === "") return
        loadAccount()
        list.loadData("prepend")
    }

    // Opens one post from the grid, as a tap on it in the list does
    // The accounts that follow this one, or that it follows
    function openAccounts(kind) {
        pageStack.push(Qt.resolvedUrl("AccountListPage.qml"), {
                           "userId": String(user_id),
                           "kind": kind,
                           "acct": username
                       })
    }

    function openPost(index) {
        var item = list.mdl.get(index)
        var m = Qt.createQmlObject('import QtQuick 2.0; ListModel { dynamicRoles:true }', Qt.application, 'InternalQmlObject')
        m.append(item)
        pageStack.push(Qt.resolvedUrl("ConversationPage.qml"), {
                           headerTitle: qsTr("Conversation"),
                           "status_id": item.status_id,
                           "status_url": item.status_url,
                           "status_uri": item.status_uri,
                           "username": '@' + item.account_acct,
                           mdl: m,
                           type: "reply"
                       })
    }

    function noteLink(link) {
        var test = link.split("/")
        if (test.length === 5 && (test[3] === "tags" || test[3] === "tag") ) {
            pageStack.pop(pageStack.find(function(page) {
                var check = page.isFirstPage === true
                if (check)
                    page.onLinkActivated(link)
                return check
            }))
        } else if (test.length === 4 && test[3][0] === "@" ) {
            pageStack.pop(pageStack.find(function(page) {
                var check = page.isFirstPage === true
                if (check)
                    page.onLinkActivated(link)
                return check
            }))
        } else {
            Qt.openUrlExternally(link)
        }
    }

    // The same pulley menu for the grid and the list
    Component {
        id: profileMenu
        PullDownMenu {
            MenuItem {
                text: qsTr("Open in Browser")
                visible: url !== ""
                onClicked: Qt.openUrlExternally(url)
            }
            MenuItem {
                visible: !isMe && user_id !== ""
                text: blocking ?
                          //: In the pulley menu of a profile
                          qsTr("Unblock") :
                          //: In the pulley menu of a profile
                          qsTr("Block")
                onClicked: send(blocking ? '/unblock' : '/block')
            }
            MenuItem {
                visible: !isMe && user_id !== ""
                text: muting ?
                          //: In the pulley menu of a profile
                          qsTr("Unmute") :
                          //: In the pulley menu of a profile
                          qsTr("Mute")
                onClicked: send(muting ? '/unmute' : '/mute')
            }
            MenuItem {
                text: qsTr("Reload")
                onClicked: refresh()
            }
        }
    }

    // Everything above the posts: banner, numbers, about text, buttons
    // and the tabs. Both views have one at the top
    Component {
        id: profileTop
        Column {
            width: profilePage.width
            spacing: Theme.paddingMedium

            ProfileHeader {
                title: display_name
                description: username
                image: profileImage
                bg: profileBackground
            }

            Row {
                id: statsRow
                property real boxWidth: (width - 2 * spacing) / 3
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                spacing: Theme.paddingMedium

                ProfileStat {
                    width: statsRow.boxWidth
                    value: profilePage.formatCount(statuses_count)
                    label:
                        //: Will show as: "115 Posts"
                        qsTr("Posts")
                }
                ProfileStat {
                    width: statsRow.boxWidth
                    value: profilePage.formatCount(followers_count)
                    label:
                        //: Will show as: "35 Followers"
                        qsTr("Followers")
                    clickable: user_id !== ""
                    onClicked: profilePage.openAccounts("followers")
                }
                ProfileStat {
                    width: statsRow.boxWidth
                    value: profilePage.formatCount(following_count)
                    label:
                        //: Will show as: "23 Following"
                        qsTr("Following")
                    clickable: user_id !== ""
                    onClicked: profilePage.openAccounts("following")
                }
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                visible: note !== "" && note !== "<p></p>"
                text: Logic.emojify(note, font.pixelSize, appWindow.twemoji)
                textFormat: Text.StyledText
                color: Theme.highlightColor
                font.pixelSize: Theme.fontSizeSmall
                linkColor: Theme.primaryColor
                wrapMode: Text.Wrap
                onLinkActivated: profilePage.noteLink(link)
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                visible: created_year > 0 || followed_by
                text: {
                    var parts = []
                    //: Below the about text. Will show as: "Joined 2022"
                    if (created_year > 0) parts.push(qsTr("Joined %1").arg(created_year))
                    //: Below the about text, when this account follows the user
                    if (followed_by && !isMe) parts.push(qsTr("Follows you"))
                    return parts.join(" · ")
                }
                color: Theme.secondaryHighlightColor
                font.pixelSize: Theme.fontSizeExtraSmall
            }

            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: Theme.paddingLarge
                visible: !isMe && user_id !== ""

                Button {
                    preferredWidth: Theme.buttonWidthSmall
                    text: (following ?
                               //: Is a button. Keep it as short as possible.
                               qsTr("Unfollow") : (requested ?
                                                       //: Is a button. Keep it as short as possible.
                                                       qsTr("Requested") :
                                                       //: Is a button. Keep it as short as possible.
                                                       qsTr("Follow")))
                    color: (following ? highlightColor : (requested ? palette.errorColor : palette.primaryColor))
                    onClicked: send(following ? '/unfollow' : '/follow')
                }

                Button {
                    preferredWidth: Theme.buttonWidthSmall
                    text: qsTr("Mention")
                    onClicked: {
                        pageStack.push(Qt.resolvedUrl("ConversationPage.qml"), {
                                           headerTitle: qsTr("Mention"),
                                           username: "@" + username,
                                           type: "new"
                                       })
                    }
                }
            }

            // Grid or list
            Row {
                width: parent.width

                Repeater {
                    model: 2
                    BackgroundItem {
                        property bool chosen: (index === 0) === gridMode
                        width: parent.width / 2
                        height: Theme.itemSizeSmall
                        highlighted: down
                        onClicked: gridMode = (index === 0)

                        Image {
                            anchors.centerIn: parent
                            source: "image://theme/" + (index === 0 ? "icon-m-month-view" : "icon-m-day-view")
                                    + "?" + (chosen || parent.down ? Theme.highlightColor : Theme.primaryColor)
                        }
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: Math.max(2, Math.round(Theme.paddingSmall / 2))
                            color: Theme.highlightColor
                            visible: chosen
                        }
                    }
                }
            }
        }
    }

    // The posts as a list. It also loads the posts for the grid
    MyList {
        id: list
        anchors.fill: parent
        visible: !gridMode
        header: profileTop
        menu: profileMenu
        clip: true
        mdl: ListModel {}
        // Nothing to ask for until the account is known
        type: user_id !== "" ? "accounts/" + user_id + "/statuses" : ""
        // Only the user's own posts: their replies to others have no photos
        params: [ { name: "exclude_replies", data: "true" } ]
        vars: {}
        conf: Logic.conf
    }

    // The pictures, three in a row
    SilicaGridView {
        id: grid
        anchors.fill: parent
        visible: gridMode
        header: profileTop
        model: list.mdl
        cellWidth: Math.floor(width / (profilePage.isPortrait ? 3 : 5))
        cellHeight: cellWidth

        Loader { sourceComponent: profileMenu }

        delegate: BackgroundItem {
            id: tile
            // Only plain values from the media: the list behind them is made
            // anew when more posts come, and the old one is then gone
            property int mediaCount: typeof attachments !== "undefined" && attachments ? attachments.count : 0
            property string firstType: mediaCount > 0 ? String(attachments.get(0).type) : ""
            property string thumbUrl: {
                if (mediaCount === 0) return ""
                var a = attachments.get(0)
                return a.preview_url ? String(a.preview_url) : (a.type === "image" ? String(a.url) : "")
            }
            property bool isVideo: firstType === "video" || firstType === "gifv"

            width: grid.cellWidth
            height: grid.cellHeight
            onClicked: profilePage.openPost(index)

            Rectangle {
                anchors { fill: parent; margins: 1 }
                color: Theme.rgba(Theme.highlightBackgroundColor, 0.1)

                // A post with no picture shows its text
                Label {
                    visible: tile.mediaCount === 0
                    anchors { fill: parent; margins: Theme.paddingSmall }
                    text: typeof content !== "undefined" ? content.replace(/<[^>]*>/g, " ") : ""
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    elide: Text.ElideRight
                    font.pixelSize: Theme.fontSizeTiny
                    color: Theme.secondaryColor
                }

                Image {
                    id: thumb
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    clip: true
                    sourceSize.width: width
                    sourceSize.height: height
                    source: tile.thumbUrl
                    opacity: tile.highlighted ? 0.6 : 1
                }

                // An album, or a video
                Image {
                    visible: tile.mediaCount > 1 || tile.isVideo
                    source: "image://theme/" + (tile.isVideo ? "icon-m-play" : "icon-m-media-albums") + "?#ffffff"
                    width: Theme.iconSizeSmall
                    height: width
                    sourceSize.width: width
                    anchors { right: parent.right; top: parent.top; margins: Theme.paddingSmall }
                }
            }
        }

        // The next page of posts near the end
        onContentYChanged: if (gridMode) loadMoreIfNear()

        ViewPlaceholder {
            enabled: list.mdl.count === 0 && !list.initialLoadPending && !emptyTimer.running
            text: qsTr("No posts yet")
            Timer { id: emptyTimer; interval: 5000; running: true }
        }

        footer: Item {
            width: grid.width
            height: list.loadStarted ? Theme.itemSizeMedium : Theme.paddingLarge
            BusyIndicator {
                anchors.centerIn: parent
                size: BusyIndicatorSize.Small
                running: list.loadStarted
            }
        }

        VerticalScrollDecorator {}
    }
}

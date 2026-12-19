import QtQuick 2.2
import Sailfish.Silica 1.0
import "../../lib/API.js" as Logic

// The Stories tab: the user's own story first, with + for a new one, then
// the people they follow with stories of the last 24 hours, the new ones
// first with a coloured ring, the seen ones with a grey ring (Pixelfed,
// GET /api/v1.1/stories/carousel). A tap shows them, and goes on to the
// next person after the last story.
SilicaListView {
    id: storiesList

    property string title: qsTr("Stories")
    property bool loading: false
    // The server answered 404: stories are not turned on there
    property bool notEnabled: false
    property bool loadFailed: false
    property double lastLoaded: 0
    // The user's own story: { name, acct, avatar, nodes: [...] }, or null
    property var own: null

    signal openDrawer (bool setDrawer)

    model: ListModel { id: peopleModel }

    // People as the viewer takes them: name, acct, avatar, profileId, nodes
    function person(entry) {
        var u = entry.user || {}
        var nodes = []
        for (var i = 0; entry.nodes && i < entry.nodes.length; i++) {
            var n = entry.nodes[i]
            if (!n || !n.src) continue
            nodes.push({ "id": String(n.id), "type": n.type || "photo", "src": String(n.src),
                         "duration": n.duration > 0 ? n.duration : 3, "seen": n.seen === true,
                         "created_at": n.created_at || "" })
        }
        return { "name": u.username_acct ? String(u.username).split("@")[0] : String(u.username || ""),
                 "acct": String(u.username_acct || u.username || ""),
                 "avatar": String(u.avatar || ""), "profileId": String(u.id || ""),
                 "nodes": nodes }
    }

    function reload() {
        if (loading) return
        loading = true
        Logic.api.get("v1.1/stories/carousel", [], function(data) {
            loading = false
            loadFailed = false
            notEnabled = false
            lastLoaded = Date.now()
            own = data && data.self && data.self.nodes && data.self.nodes.length ? person(data.self) : null
            peopleModel.clear()
            var list = data && Array.isArray(data.nodes) ? data.nodes : []
            for (var i = 0; i < list.length; i++) {
                var p = person(list[i])
                if (!p.nodes.length) continue
                var unseen = 0
                for (var j = 0; j < p.nodes.length; j++) if (!p.nodes[j].seen) unseen++
                var last = p.nodes[p.nodes.length - 1]
                peopleModel.append({ "name": p.name, "acct": p.acct, "avatar": p.avatar,
                                     "profileId": p.profileId, "count": p.nodes.length,
                                     "unseen": unseen > 0, "lastSrc": last.type === "photo" ? last.src : "",
                                     "lastAt": last.created_at, "json": JSON.stringify(p) })
            }
        }, function(status) {
            loading = false
            notEnabled = status === 404
            loadFailed = status !== 404
            peopleModel.clear()
            own = null
        })
    }

    function reloadIfStale() {
        if (Date.now() - lastLoaded > 60 * 1000)
            reload()
    }

    // The people from index on, for the viewer to go through
    function peopleFrom(index) {
        var list = []
        for (var i = index; i < peopleModel.count; i++) list.push(JSON.parse(peopleModel.get(i).json))
        return list
    }

    // "2 h", "15 min": how long ago
    function since(date) {
        var mins = Math.floor((new Date() - new Date(date)) / 60000)
        //: How long ago a story was posted, in minutes. Keep it short
        if (mins < 60) return qsTr("%1 min").arg(Math.max(1, mins))
        //: How long ago a story was posted, in hours. Keep it short
        return qsTr("%1 h").arg(Math.floor(mins / 60))
    }

    Connections {
        target: appWindow
        onStoriesChanged: { storiesList.lastLoaded = 0; storiesList.reload() }
    }

    PullDownMenu {
        MenuItem {
            //: Opens the page to post a story
            text: qsTr("New story")
            visible: !storiesList.notEnabled
            onClicked: pageStack.push(Qt.resolvedUrl("../NewStoryPage.qml"))
        }
        MenuItem {
            text: qsTr("Reload")
            onClicked: storiesList.reload()
        }
    }

    header: Column {
        width: storiesList.width

        PageHeader {
            title: storiesList.title
        }

        // The user's own story
        BackgroundItem {
            visible: !storiesList.notEnabled
            width: parent.width
            height: Theme.itemSizeLarge
            onClicked: {
                if (storiesList.own) pageStack.push(Qt.resolvedUrl("../StoryViewerPage.qml"),
                                                    { "people": [storiesList.own], "isOwn": true })
                else pageStack.push(Qt.resolvedUrl("../NewStoryPage.qml"))
            }

            StoryAvatar {
                id: ownAvatar
                x: Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                source: {
                    var a = Logic.getActiveAccount()
                    return a && a.userInfo ? String(a.userInfo.account_avatar || "") : ""
                }
                ring: storiesList.own ? "seen" : "none"
            }
            // + for a new one
            IconButton {
                anchors { right: ownAvatar.right; bottom: ownAvatar.bottom; margins: -Theme.paddingSmall }
                width: Theme.iconSizeSmallPlus
                height: width
                icon.source: "image://theme/icon-s-add?" + Theme.highlightColor
                onClicked: pageStack.push(Qt.resolvedUrl("../NewStoryPage.qml"))
            }

            Column {
                anchors {
                    left: ownAvatar.right
                    leftMargin: Theme.paddingLarge
                    right: parent.right
                    rightMargin: Theme.horizontalPageMargin
                    verticalCenter: parent.verticalCenter
                }
                Label {
                    //: The user's own story in the Stories tab
                    text: qsTr("Your story")
                    font.bold: true
                    color: Theme.primaryColor
                }
                Label {
                    width: parent.width
                    text: storiesList.own
                          //: Under the user's own story: how many photos it has
                          ? qsTr("%n photo(s)", "", storiesList.own.nodes.length)
                          //: Under the user's own story when there is none
                          : qsTr("Tap to post one")
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryColor
                    truncationMode: TruncationMode.Fade
                }
            }
        }
    }

    section.property: "unseen"
    section.delegate: SectionHeader {
        text: section === "true"
              //: Stories in the Stories tab not seen yet
              ? qsTr("New")
              //: Stories in the Stories tab seen already
              : qsTr("Seen")
    }

    delegate: BackgroundItem {
        id: row
        height: Theme.itemSizeLarge
        onClicked: pageStack.push(Qt.resolvedUrl("../StoryViewerPage.qml"),
                                  { "people": storiesList.peopleFrom(index), "isOwn": false })

        StoryAvatar {
            id: avatar
            x: Theme.horizontalPageMargin
            anchors.verticalCenter: parent.verticalCenter
            source: model.avatar
            ring: model.unseen ? "new" : "seen"
        }

        Column {
            anchors {
                left: avatar.right
                leftMargin: Theme.paddingLarge
                right: lastImage.left
                rightMargin: Theme.paddingMedium
                verticalCenter: parent.verticalCenter
            }
            Label {
                width: parent.width
                text: model.name
                font.bold: model.unseen
                truncationMode: TruncationMode.Fade
                color: row.down ? Theme.highlightColor : (model.unseen ? Theme.primaryColor : Theme.secondaryColor)
            }
            Label {
                width: parent.width
                text: model.count + " · " + storiesList.since(model.lastAt)
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
            }
        }

        // The newest of the person's stories
        Image {
            id: lastImage
            anchors { right: parent.right; rightMargin: Theme.horizontalPageMargin; verticalCenter: parent.verticalCenter }
            height: Theme.itemSizeLarge - 2 * Theme.paddingMedium
            width: Math.round(height * 3 / 4)
            fillMode: Image.PreserveAspectCrop
            clip: true
            asynchronous: true
            sourceSize.width: width
            sourceSize.height: height
            source: model.lastSrc
        }
    }

    ViewPlaceholder {
        enabled: peopleModel.count === 0 && !storiesList.loading
        text: storiesList.notEnabled
              //: The server does not have stories
              ? qsTr("Stories are not turned on on your server")
              : storiesList.loadFailed
                //: The stories could not be fetched
                ? qsTr("Could not load stories")
                //: No one the user follows has a story now
                : qsTr("No new stories")
        hintText: storiesList.notEnabled || storiesList.loadFailed ? ""
                                                                   //: Hint when no one has a story now
                                                                   : qsTr("Stories from people you follow show here for 24 hours")
    }

    BusyIndicator {
        size: BusyIndicatorSize.Large
        anchors.centerIn: parent
        running: storiesList.loading && peopleModel.count === 0
    }

    VerticalScrollDecorator {}

    // Hide and show the navigation panel while scrolling, like the other tabs
    property real scrollOffset: 0
    onContentYChanged: {
        if (Math.abs(contentY - scrollOffset) > Theme.itemSizeMedium) {
            openDrawer(contentY - scrollOffset > 0 ? false : true)
            scrollOffset = contentY
        }
    }

    Timer {
        interval: 500
        running: true
        onTriggered: storiesList.reload()
    }
}

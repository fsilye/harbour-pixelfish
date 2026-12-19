import QtQuick 2.2
import Sailfish.Silica 1.0
import "../lib/API.js" as Logic
import "./components/"

// One collection: its title, who made it, its description, and its posts
// three in a row (Pixelfed, GET /api/v1.1/collections/items/:id, 10 at a
// time). The owner can edit it, delete it, and take a post out of it
// (press and hold the photo). A collection cannot be left empty: the last
// post cannot be taken out.
Page {
    id: collectionPage

    property string collectionId: ""
    property string collectionTitle: ""
    property string collectionDescription: ""
    property string visibility: "public"
    property int postCount: 0
    property string collectionUrl: ""
    property string username: ""
    property bool isOwner: false

    property bool loading: false
    property bool atEnd: false
    property int page: 1

    allowedOrientations: Orientation.All

    ListModel { id: postsModel }

    // Answers to an older request (before Reload) are left out
    property int loadToken: 0

    function load() {
        if (loading || atEnd || collectionId === "") return
        loading = true
        worker.sendMessage({
                               "action": "v1.1/collections/items/" + collectionId,
                               "method": "GET",
                               "mode": "mediaPosts",
                               "token": loadToken,
                               "params": [{ "name": "page", "data": page }],
                               "conf": Logic.conf
                           })
    }

    function reload() {
        postsModel.clear()
        loadToken++
        page = 1
        atEnd = false
        loading = false
        load()
        loadInfo()
    }

    // The title, the description and the count as the server has them now
    function loadInfo() {
        Logic.api.get("v1.1/collections/view/" + collectionId, [], function(c) {
            if (!c || !c.id) return
            collectionTitle = c.title || ""
            collectionDescription = c.description || ""
            visibility = c.visibility || visibility
            if (typeof c.post_count !== "undefined") postCount = c.post_count
            if (c.url) collectionUrl = c.url
            if (c.username) username = c.username
        })
    }

    function openPost(index) {
        var item = postsModel.get(index)
        var m = Qt.createQmlObject('import QtQuick 2.0; ListModel { dynamicRoles:true }', Qt.application, 'InternalQmlObject')
        m.append(Logic.copyRow(item))
        pageStack.push(Qt.resolvedUrl("ConversationPage.qml"), {
                           headerTitle: qsTr("Conversation"),
                           "status_id": item.status_id,
                           "status_url": item.status_url || "",
                           "status_uri": item.status_uri || "",
                           "username": "@" + (item.account_acct || ""),
                           mdl: m,
                           type: "reply"
                       })
    }

    function removePost(index) {
        var item = postsModel.get(index)
        var postId = String(item.status_id)
        Logic.api.post("v1.1/collections/remove", { "collection_id": collectionId, "post_id": postId }, function() {
            for (var i = 0; i < postsModel.count; i++) {
                if (String(postsModel.get(i).status_id) === postId) { postsModel.remove(i); break }
            }
            postCount = Math.max(0, postCount - 1)
            appWindow.collectionsChanged()
        }, function(status) {
            notice.show(status === 400
                        //: A collection's last post cannot be taken out of it
                        ? qsTr("The last post of a collection cannot be taken out")
                        //: Taking a post out of a collection failed
                        : qsTr("The post could not be taken out"))
        })
    }

    function deleteCollection() {
        Logic.api.delete("v1.1/collections/delete/" + collectionId, function(data, status) {
            if (status === 200) {
                appWindow.collectionsChanged()
                pageStack.pop()
            } else {
                //: Deleting a collection failed
                notice.show(qsTr("The collection could not be deleted"))
            }
        })
    }

    Component.onCompleted: { load(); loadInfo() }

    WorkerScript {
        id: worker
        source: "../lib/Worker.js"
        onMessage: {
            if (messageObject.mode !== "mediaPosts" || messageObject.token !== collectionPage.loadToken) return
            collectionPage.loading = false
            var posts = messageObject.posts || []
            for (var i = 0; i < posts.length; i++) postsModel.append(posts[i])
            // 10 come at a time; fewer means there are no more
            if (!messageObject.success || messageObject.serverCount < 10) collectionPage.atEnd = true
            else collectionPage.page++
        }
    }

    RemorsePopup { id: remorse }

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

    SilicaGridView {
        id: grid
        anchors.fill: parent
        model: postsModel
        cellWidth: Math.floor(width / (collectionPage.isPortrait ? 3 : 5))
        cellHeight: cellWidth

        PullDownMenu {
            MenuItem {
                visible: collectionPage.isOwner
                //: Pulley menu of a collection
                text: qsTr("Edit")
                onClicked: {
                    var dialog = pageStack.push(Qt.resolvedUrl("CollectionEditPage.qml"), {
                                                    "collectionId": collectionPage.collectionId,
                                                    "collectionTitle": collectionPage.collectionTitle,
                                                    "collectionDescription": collectionPage.collectionDescription,
                                                    "visibility": collectionPage.visibility
                                                })
                    dialog.saved.connect(function(t, d, v) {
                        collectionPage.collectionTitle = t
                        collectionPage.collectionDescription = d
                        collectionPage.visibility = v
                        appWindow.collectionsChanged()
                    })
                }
            }
            MenuItem {
                visible: collectionPage.isOwner
                //: Pulley menu of a collection
                text: qsTr("Delete")
                //: While a collection is about to be deleted
                onClicked: remorse.execute(qsTr("Deleting the collection"), collectionPage.deleteCollection)
            }
            MenuItem {
                visible: collectionPage.collectionUrl !== ""
                //: Pulley menu of a collection
                text: qsTr("Copy link")
                onClicked: {
                    Clipboard.text = collectionPage.collectionUrl
                    //: The link to a collection is copied
                    notice.show(qsTr("Link copied"))
                }
            }
            MenuItem {
                visible: collectionPage.collectionUrl !== ""
                //: Pulley menu of a collection
                text: qsTr("Open in browser")
                onClicked: Qt.openUrlExternally(collectionPage.collectionUrl)
            }
            MenuItem {
                text: qsTr("Reload")
                onClicked: collectionPage.reload()
            }
        }

        header: Column {
            width: grid.width
            PageHeader {
                title: collectionPage.collectionTitle !== "" ? collectionPage.collectionTitle : qsTr("Untitled")
                description: (collectionPage.username !== "" ? "@" + collectionPage.username + " · " : "")
                             + qsTr("%n post(s)", "", collectionPage.postCount)
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                visible: text !== ""
                text: (collectionPage.visibility === "draft"
                       //: A collection that is not published
                       ? qsTr("Draft") + (collectionPage.collectionDescription !== "" ? " · " : "")
                       : collectionPage.visibility === "private"
                         //: A collection only followers see
                         ? qsTr("Followers only") + (collectionPage.collectionDescription !== "" ? " · " : "")
                         : "") + collectionPage.collectionDescription
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.highlightColor
            }
            Item { width: 1; height: Theme.paddingLarge }
        }

        delegate: BackgroundItem {
            id: tile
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
            onClicked: collectionPage.openPost(index)
            // The owner: press and hold takes the post out, after a moment to undo
            onPressAndHold: {
                if (!collectionPage.isOwner) return
                var i = index
                //: While a post is about to be taken out of a collection
                remorse.execute(qsTr("Taking the post out"), function() { collectionPage.removePost(i) })
            }

            Rectangle {
                width: grid.cellWidth
                height: grid.cellHeight
                color: Theme.rgba(Theme.highlightBackgroundColor, 0.1)
                border.width: 1
                border.color: "transparent"

                Image {
                    anchors { fill: parent; margins: 1 }
                    fillMode: Image.PreserveAspectCrop
                    clip: true
                    asynchronous: true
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

        // The next posts near the end
        onContentYChanged: {
            if (!collectionPage.atEnd && !collectionPage.loading && contentHeight > 0
                    && contentY + height > contentHeight - cellHeight * 3)
                collectionPage.load()
        }

        footer: Item {
            width: grid.width
            height: collectionPage.loading ? Theme.itemSizeMedium : Theme.paddingLarge
            BusyIndicator {
                anchors.centerIn: parent
                size: BusyIndicatorSize.Small
                running: collectionPage.loading
            }
        }

        ViewPlaceholder {
            enabled: postsModel.count === 0 && !collectionPage.loading && collectionPage.atEnd
            //: A collection with no posts to show
            text: qsTr("No posts to show")
        }

        VerticalScrollDecorator {}
    }
}

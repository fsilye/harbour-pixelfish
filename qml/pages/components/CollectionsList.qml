import QtQuick 2.2
import Sailfish.Silica 1.0
import "../../lib/API.js" as Logic

// The Collections tab: the user's own collections (Pixelfed,
// GET /api/v1.1/collections/self, 9 at a time), two in a row, each with
// its first photos, its title and how many posts it has. A tap opens it.
// The server has no API to make a collection: "New collection" opens the
// server's web page for it.
SilicaGridView {
    id: collectionsList

    property string title: qsTr("Collections")
    property bool loading: false
    property bool loadFailed: false
    property bool atEnd: false
    property int page: 1
    property double lastLoaded: 0

    signal openDrawer (bool setDrawer)

    readonly property int columns: width > height ? 4 : 2
    cellWidth: Math.floor(width / columns)
    cellHeight: cellWidth + Theme.itemSizeSmall

    model: ListModel { id: collectionModel }

    header: PageHeader {
        title: collectionsList.title
    }

    PullDownMenu {
        MenuItem {
            //: Opens the server's web page to make a collection
            text: qsTr("New collection")
            onClicked: Qt.openUrlExternally(appWindow.serverUrl("/i/collections/create"))
        }
        MenuItem {
            text: qsTr("Reload")
            onClicked: collectionsList.reload()
        }
    }

    // The first photo of each of the first three posts. The collection's
    // own thumb is the first post's photo again, at another address: it is
    // used only when no posts came with the collection
    function previews(items, thumb) {
        var urls = []
        for (var i = 0; items && i < items.length && urls.length < 3; i++) {
            var m = items[i] && items[i].media_attachments
            var u = m && m.length ? String(m[0].preview_url || m[0].url || "") : ""
            if (u !== "" && urls.indexOf(u) === -1) urls.push(u)
        }
        if (urls.length === 0 && thumb) urls.push(String(thumb))
        return urls
    }

    function addCollections(list) {
        for (var i = 0; i < list.length; i++) {
            var c = list[i]
            if (!c || !c.id) continue
            var urls = previews(c.items, c.thumb)
            collectionModel.append({
                                       "cid": String(c.id),
                                       "ctitle": c.title || "",
                                       "cdescription": c.description || "",
                                       "visibility": c.visibility || "public",
                                       "postCount": c.post_count || (c.items ? c.items.length : 0),
                                       "url": c.url || "",
                                       "username": c.username || "",
                                       "thumb0": urls[0] || "",
                                       "thumb1": urls[1] || "",
                                       "thumb2": urls[2] || ""
                                   })
        }
    }

    function load() {
        if (loading || atEnd) return
        loading = true
        Logic.api.get("v1.1/collections/self", [{ "name": "page", "data": page }], function(data) {
            loading = false
            loadFailed = false
            lastLoaded = Date.now()
            var list = Array.isArray(data) ? data : (data && Array.isArray(data.data) ? data.data : [])
            if (page === 1) collectionModel.clear()
            addCollections(list)
            // 9 come at a time; fewer means there are no more
            if (list.length < 9) atEnd = true
            else page++
        }, function() {
            loading = false
            loadFailed = collectionModel.count === 0
            atEnd = true
        })
    }

    function reload() {
        if (loading) return
        page = 1
        atEnd = false
        load()
    }

    function reloadIfStale() {
        if (Date.now() - lastLoaded > 60 * 1000)
            reload()
    }

    Connections {
        target: appWindow
        onCollectionsChanged: { collectionsList.lastLoaded = 0; collectionsList.reload() }
    }

    delegate: BackgroundItem {
        id: card
        width: collectionsList.cellWidth
        height: collectionsList.cellHeight
        onClicked: pageStack.push(Qt.resolvedUrl("../CollectionPage.qml"), {
                                      "collectionId": model.cid,
                                      "collectionTitle": model.ctitle,
                                      "collectionDescription": model.cdescription,
                                      "visibility": model.visibility,
                                      "postCount": model.postCount,
                                      "collectionUrl": model.url,
                                      "username": model.username,
                                      "isOwner": true
                                  })

        // One big photo and two small ones
        Item {
            id: mosaic
            x: Theme.paddingMedium
            y: Theme.paddingMedium
            width: parent.width - 2 * Theme.paddingMedium
            height: width
            opacity: card.down ? 0.6 : 1

            Rectangle {
                anchors.fill: parent
                color: Theme.rgba(Theme.highlightBackgroundColor, 0.1)
            }
            Image {
                width: model.thumb1 !== "" ? Math.round(parent.width * 2 / 3) - 1 : parent.width
                height: parent.height
                fillMode: Image.PreserveAspectCrop
                clip: true
                asynchronous: true
                sourceSize.width: width
                sourceSize.height: height
                source: model.thumb0
            }
            Image {
                visible: model.thumb1 !== ""
                x: Math.round(parent.width * 2 / 3)
                width: parent.width - x
                // With two posts the second fills the right side
                height: model.thumb2 !== "" ? Math.round(parent.height / 2) - 1 : parent.height
                fillMode: Image.PreserveAspectCrop
                clip: true
                asynchronous: true
                sourceSize.width: width
                sourceSize.height: height
                source: model.thumb1
            }
            Image {
                visible: model.thumb2 !== ""
                x: Math.round(parent.width * 2 / 3)
                y: Math.round(parent.height / 2)
                width: parent.width - x
                height: parent.height - y
                fillMode: Image.PreserveAspectCrop
                clip: true
                asynchronous: true
                sourceSize.width: width
                sourceSize.height: height
                source: model.thumb2
            }
        }

        Label {
            id: nameLabel
            anchors { top: mosaic.bottom; topMargin: Theme.paddingSmall; left: mosaic.left; right: mosaic.right }
            text: model.ctitle !== "" ? model.ctitle
                                      //: A collection with no title
                                      : qsTr("Untitled")
            font.pixelSize: Theme.fontSizeSmall
            font.bold: true
            truncationMode: TruncationMode.Fade
            color: card.down ? Theme.highlightColor : Theme.primaryColor
        }
        Label {
            anchors { top: nameLabel.bottom; left: mosaic.left; right: mosaic.right }
            //: Under a collection: how many posts it has
            text: qsTr("%n post(s)", "", model.postCount)
                  + (model.visibility === "draft"
                     //: Under a collection that is not published
                     ? " · " + qsTr("draft")
                     : model.visibility === "private"
                       //: Under a collection only followers see
                       ? " · " + qsTr("followers only") : "")
            font.pixelSize: Theme.fontSizeExtraSmall
            truncationMode: TruncationMode.Fade
            color: card.down ? Theme.secondaryHighlightColor : Theme.secondaryColor
        }
    }

    // More near the end
    onContentYChanged: {
        if (!atEnd && !loading && contentHeight > 0 && contentY + height > contentHeight - cellHeight * 2)
            load()
        if (Math.abs(contentY - scrollOffset) > Theme.itemSizeMedium) {
            openDrawer(contentY - scrollOffset > 0 ? false : true)
            scrollOffset = contentY
        }
    }
    // Hide and show the navigation panel while scrolling, like the other tabs
    property real scrollOffset: 0

    ViewPlaceholder {
        enabled: collectionModel.count === 0 && !collectionsList.loading
        text: collectionsList.loadFailed
              //: The collections could not be fetched
              ? qsTr("Could not load collections")
              //: The user has no collections
              : qsTr("No collections yet")
        hintText: collectionsList.loadFailed ? ""
                                             //: Hint when the user has no collections
                                             : qsTr("Pull down to make one on your server's web page")
    }

    BusyIndicator {
        size: BusyIndicatorSize.Large
        anchors.centerIn: parent
        running: collectionsList.loading && collectionModel.count === 0
    }

    VerticalScrollDecorator {}

    Timer {
        id: initialLoadTimer
        interval: 400
        running: true
        onTriggered: collectionsList.reload()
    }
}

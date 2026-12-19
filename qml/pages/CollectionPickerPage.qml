import QtQuick 2.2
import Sailfish.Silica 1.0
import "../lib/API.js" as Logic

// Which of the user's collections a post of theirs is in: a tap puts it in
// or takes it out (Pixelfed, POST /api/v1.1/collections/add and /remove).
// Only the user's own photos and videos can be in a collection, and a
// collection cannot be left empty.
Page {
    id: pickerPage

    property string statusId: ""
    property string preview: ""

    property bool loading: false
    property bool loadFailed: false
    property bool atEnd: false
    property int page: 1

    allowedOrientations: Orientation.All

    ListModel { id: collectionModel }

    function load() {
        if (loading || atEnd) return
        loading = true
        Logic.api.get("v1.1/collections/self", [{ "name": "page", "data": page }], function(data) {
            loading = false
            var list = Array.isArray(data) ? data : (data && Array.isArray(data.data) ? data.data : [])
            for (var i = 0; i < list.length; i++) {
                var c = list[i]
                if (!c || !c.id) continue
                var inIt = false
                var thumb = c.thumb ? String(c.thumb) : ""
                for (var j = 0; c.items && j < c.items.length; j++) {
                    if (c.items[j] && String(c.items[j].id) === statusId) inIt = true
                }
                collectionModel.append({
                                           "cid": String(c.id),
                                           "ctitle": c.title || "",
                                           "thumb": thumb,
                                           "postCount": c.post_count || (c.items ? c.items.length : 0),
                                           "inIt": inIt,
                                           "busy": false
                                       })
            }
            if (list.length < 9) atEnd = true
            else { page++; load() }
        }, function() {
            loading = false
            loadFailed = collectionModel.count === 0
            atEnd = true
        })
    }

    function toggle(index) {
        var c = collectionModel.get(index)
        if (c.busy) return
        var wasIn = c.inIt
        var id = c.cid
        collectionModel.setProperty(index, "busy", true)
        var find = function() {
            for (var i = 0; i < collectionModel.count; i++)
                if (collectionModel.get(i).cid === id) return i
            return -1
        }
        Logic.api.post("v1.1/collections/" + (wasIn ? "remove" : "add"),
                       { "collection_id": id, "post_id": statusId }, function() {
            var i = find()
            if (i === -1) return
            collectionModel.setProperty(i, "busy", false)
            collectionModel.setProperty(i, "inIt", !wasIn)
            collectionModel.setProperty(i, "postCount", Math.max(0, collectionModel.get(i).postCount + (wasIn ? -1 : 1)))
            appWindow.collectionsChanged()
        }, function(status, answer) {
            var i = find()
            if (i !== -1) collectionModel.setProperty(i, "busy", false)
            var reason = ""
            try { reason = JSON.parse(answer).error || "" } catch (e) {}
            errorLabel.text = wasIn && status === 400
                    //: A collection's last post cannot be taken out of it
                    ? qsTr("The last post of a collection cannot be taken out")
                    : (reason !== "" ? reason
                                     //: Putting a post in a collection, or taking it out, failed
                                     : qsTr("The collection could not be changed"))
        })
    }

    Component.onCompleted: load()

    SilicaListView {
        id: list
        anchors.fill: parent
        model: collectionModel

        PullDownMenu {
            MenuItem {
                //: Opens the dialog to make a collection, with this post chosen
                text: qsTr("New collection")
                onClicked: pageStack.push(Qt.resolvedUrl("NewCollectionDialog.qml"), { "chosen": [pickerPage.statusId] })
            }
            MenuItem {
                text: qsTr("Reload")
                onClicked: {
                    collectionModel.clear()
                    pickerPage.page = 1
                    pickerPage.atEnd = false
                    pickerPage.load()
                }
            }
        }

        header: Column {
            width: list.width
            PageHeader {
                //: The heading of the page to put a post in collections
                title: qsTr("Add to collection")
            }
            Image {
                visible: pickerPage.preview !== ""
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                height: visible ? Math.round(width / 2) : 0
                fillMode: Image.PreserveAspectCrop
                clip: true
                asynchronous: true
                source: pickerPage.preview
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                topPadding: Theme.paddingMedium
                bottomPadding: Theme.paddingMedium
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryHighlightColor
                //: Above the list of the user's collections, to put a post in
                text: qsTr("Choose the collections for this post")
            }
            Label {
                id: errorLabel
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                visible: text !== ""
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.errorColor
                bottomPadding: Theme.paddingMedium
            }
        }

        delegate: BackgroundItem {
            id: row
            height: Theme.itemSizeMedium
            onClicked: pickerPage.toggle(index)

            Image {
                id: thumbImage
                x: Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.itemSizeSmall
                height: width
                fillMode: Image.PreserveAspectCrop
                clip: true
                asynchronous: true
                sourceSize.width: width
                sourceSize.height: height
                source: model.thumb
            }

            Column {
                anchors {
                    left: thumbImage.right
                    leftMargin: Theme.paddingLarge
                    right: mark.left
                    rightMargin: Theme.paddingMedium
                    verticalCenter: parent.verticalCenter
                }
                Label {
                    width: parent.width
                    text: model.ctitle !== "" ? model.ctitle : qsTr("Untitled")
                    truncationMode: TruncationMode.Fade
                    color: model.inIt || row.down ? Theme.highlightColor : Theme.primaryColor
                }
                Label {
                    width: parent.width
                    text: qsTr("%n post(s)", "", model.postCount)
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryColor
                }
            }

            // In the collection or not
            Item {
                id: mark
                anchors { right: parent.right; rightMargin: Theme.horizontalPageMargin; verticalCenter: parent.verticalCenter }
                width: Theme.iconSizeMedium
                height: width
                Rectangle {
                    anchors.centerIn: parent
                    visible: !model.busy
                    width: Theme.iconSizeSmall
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: Math.max(2, Math.round(Theme.paddingSmall / 2))
                    border.color: model.inIt ? Theme.highlightColor : Theme.secondaryColor
                    Rectangle {
                        anchors.centerIn: parent
                        visible: model.inIt
                        width: parent.width / 2
                        height: width
                        radius: width / 2
                        color: Theme.highlightColor
                    }
                }
                BusyIndicator {
                    anchors.centerIn: parent
                    size: BusyIndicatorSize.ExtraSmall
                    running: model.busy
                }
            }
        }

        BusyIndicator {
            anchors.centerIn: parent
            size: BusyIndicatorSize.Large
            running: pickerPage.loading && collectionModel.count === 0
        }

        ViewPlaceholder {
            enabled: !pickerPage.loading && collectionModel.count === 0
            text: pickerPage.loadFailed
                  ? qsTr("Could not load collections")
                  : qsTr("No collections yet")
            hintText: qsTr("Pull down to make one")
        }

        VerticalScrollDecorator {}
    }
}

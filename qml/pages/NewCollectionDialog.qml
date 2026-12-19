import QtQuick 2.2
import Sailfish.Silica 1.0
import "../lib/API.js" as Logic

// A new collection: its title, description and who sees it, and the
// user's own photos to put in it, in the order they are tapped (at most
// 40). Create sends it all at once (Pixelfed, POST /api/v1.2/collections),
// see appWindow.createCollection. When that fails, this dialog comes back
// with what was filled in and why (errorText); a server too old for it
// (serverTooOld) gets a button to its web page instead.
Dialog {
    id: newCollection

    property string collectionTitle: ""
    property string collectionDescription: ""
    property string visibility: "public"
    // The ids of the posts chosen, in order; e.g. the post this was opened from
    property var chosen: []
    property string errorText: ""
    property bool serverTooOld: false

    readonly property var visibilities: ["public", "private", "draft"]
    readonly property int maxPosts: 40

    property bool loading: false
    property bool atEnd: false
    property string maxId: ""

    allowedOrientations: Orientation.All
    canAccept: collectionTitle.trim() !== ""

    ListModel { id: photosModel }

    function toggle(id) {
        var list = chosen.slice()
        var i = list.indexOf(id)
        if (i !== -1) list.splice(i, 1)
        else if (list.length < maxPosts) list.push(id)
        chosen = list
    }

    // The user's own posts with a photo or a video, 40 at a time
    function load() {
        var me = Logic.getActiveAccount().accountId
        if (loading || atEnd || !me) { if (!me) atEnd = true; return }
        loading = true
        var params = [{ "name": "limit", "data": 40 }, { "name": "only_media", "data": "true" },
                      { "name": "exclude_replies", "data": "true" }]
        if (maxId !== "") params.push({ "name": "max_id", "data": maxId })
        Logic.api.get("accounts/" + me + "/statuses", params, function(data) {
            loading = false
            var list = Array.isArray(data) ? data : []
            for (var i = 0; i < list.length; i++) {
                var s = list[i]
                if (!s || !s.id) continue
                maxId = String(s.id)
                var m = s.media_attachments
                if (!m || !m.length || s.reblog) continue
                photosModel.append({
                                       "postId": String(s.id),
                                       "thumb": String(m[0].preview_url || m[0].url || ""),
                                       "count": m.length,
                                       "isVideo": m[0].type === "video" || m[0].type === "gifv"
                                   })
            }
            if (list.length === 0) atEnd = true
        }, function() {
            loading = false
            atEnd = true
        })
    }

    onAccepted: appWindow.createCollection({
                                               "title": collectionTitle.trim(),
                                               "description": collectionDescription.trim(),
                                               "visibility": visibility,
                                               "status_ids": chosen
                                           })

    Component.onCompleted: load()

    SilicaGridView {
        id: grid
        anchors.fill: parent
        model: photosModel
        cellWidth: Math.floor(width / (newCollection.isPortrait ? 3 : 5))
        cellHeight: cellWidth

        header: Column {
            width: grid.width

            DialogHeader {
                //: Accepts the dialog for a new collection
                acceptText: qsTr("Create")
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                horizontalAlignment: Text.AlignRight
                //: The heading of the dialog to make a collection
                text: qsTr("New collection")
                font.pixelSize: Theme.fontSizeLarge
                font.family: Theme.fontFamilyHeading
                color: Theme.highlightColor
                bottomPadding: Theme.paddingLarge
            }

            // Why the last try failed
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                visible: newCollection.errorText !== ""
                text: newCollection.errorText
                wrapMode: Text.Wrap
                color: Theme.errorColor
                bottomPadding: Theme.paddingMedium
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: newCollection.serverTooOld
                //: Opens the server's web page to make a collection
                text: qsTr("Open the web page")
                onClicked: Qt.openUrlExternally(appWindow.serverUrl("/i/collections/create"))
            }
            Item { width: 1; height: newCollection.serverTooOld ? Theme.paddingLarge : 0 }

            TextField {
                width: parent.width
                //: The title of a collection
                label: qsTr("Title")
                placeholderText: label
                text: newCollection.collectionTitle
                maximumLength: 50
                onTextChanged: newCollection.collectionTitle = text
                EnterKey.iconSource: "image://theme/icon-m-enter-next"
                EnterKey.onClicked: descriptionField.focus = true
            }

            TextArea {
                id: descriptionField
                width: parent.width
                //: The description of a collection
                label: qsTr("Description")
                placeholderText: label
                text: newCollection.collectionDescription
                onTextChanged: {
                    if (text.length > 500) text = text.substring(0, 500)
                    newCollection.collectionDescription = text
                }
            }

            ComboBox {
                width: parent.width
                //: Who sees a collection
                label: qsTr("Visible to")
                currentIndex: Math.max(0, newCollection.visibilities.indexOf(newCollection.visibility))
                onCurrentIndexChanged: newCollection.visibility = newCollection.visibilities[currentIndex]
                menu: ContextMenu {
                    //: A collection everyone sees
                    MenuItem { text: qsTr("Everyone") }
                    //: A collection only followers see
                    MenuItem { text: qsTr("Followers only") }
                    //: A collection that is not published
                    MenuItem { text: qsTr("Draft") }
                }
            }

            SectionHeader {
                //: Above the user's photos in the dialog for a new collection; %n is how many are chosen
                text: qsTr("Your photos · %n chosen", "", newCollection.chosen.length)
            }
        }

        delegate: BackgroundItem {
            id: tile
            readonly property int number: newCollection.chosen.indexOf(model.postId) + 1
            width: grid.cellWidth
            height: grid.cellHeight
            onClicked: newCollection.toggle(model.postId)

            Image {
                anchors { fill: parent; margins: 1 }
                fillMode: Image.PreserveAspectCrop
                clip: true
                asynchronous: true
                sourceSize.width: width
                sourceSize.height: height
                source: model.thumb
                opacity: tile.down ? 0.6 : 1
            }

            // Chosen: a frame
            Rectangle {
                anchors.fill: parent
                visible: tile.number > 0
                color: "transparent"
                border.width: Math.max(3, Math.round(Theme.paddingSmall))
                border.color: Theme.highlightColor
            }

            // The number in the order chosen, or an empty circle
            Rectangle {
                anchors { right: parent.right; top: parent.top; margins: Theme.paddingMedium }
                width: Theme.iconSizeSmall
                height: width
                radius: width / 2
                color: tile.number > 0 ? Theme.highlightColor : Qt.rgba(0, 0, 0, 0.4)
                border.width: 2
                border.color: "white"
                Label {
                    anchors.centerIn: parent
                    visible: tile.number > 0
                    text: tile.number
                    font.pixelSize: Theme.fontSizeExtraSmall
                    font.bold: true
                    color: Theme.highlightDimmerColor
                }
            }

            // An album, or a video
            Image {
                visible: model.count > 1 || model.isVideo
                source: "image://theme/" + (model.isVideo ? "icon-m-play" : "icon-m-media-albums") + "?#ffffff"
                width: Theme.iconSizeSmall
                height: width
                sourceSize.width: width
                anchors { left: parent.left; bottom: parent.bottom; margins: Theme.paddingSmall }
            }
        }

        // More near the end
        onContentYChanged: {
            if (!newCollection.atEnd && !newCollection.loading && contentHeight > 0
                    && contentY + height > contentHeight - cellHeight * 3)
                newCollection.load()
        }

        footer: Item {
            width: grid.width
            height: newCollection.loading ? Theme.itemSizeMedium : Theme.itemSizeSmall
            BusyIndicator {
                anchors.centerIn: parent
                size: BusyIndicatorSize.Small
                running: newCollection.loading
            }
            Label {
                anchors.centerIn: parent
                visible: !newCollection.loading
                //: Under the photos in the dialog for a new collection
                text: qsTr("Tap to choose · at most %1").arg(newCollection.maxPosts)
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
            }
        }

        VerticalScrollDecorator {}
    }
}

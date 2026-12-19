import QtQuick 2.5
import Sailfish.Silica 1.0
import Sailfish.Pickers 1.0
import harbour.pixelfish.Uploader 1.0
import "../lib/API.js" as Logic
import "components"

// A new post, step 1: the photos, in their order, each with its description
// (alt text). They are uploaded one after the other as soon as they are
// chosen, without location and camera data. Step 2 is NewPostDetailsDialog.
Dialog {
    id: newPost
    // A tap on the cover does not leave a post being written
    readonly property bool composer: true

    allowedOrientations: Orientation.All

    // A caption to start with, e.g. "@name " for a mention
    property string initialText: ""
    // The most photos in one post on the user's server
    property int maxPhotos: appWindow.instanceMaxMedia
    // The page to go back to when the post is published
    property Item originPage: null

    // path, mimeType, uid, status (waiting, preparing, uploading, done,
    // failed), progress, mediaId, description, error
    property alias photos: photoModel
    readonly property int doneCount: countStatus("done", photoModel.revision)
    readonly property bool allUploaded: photoModel.count > 0 && doneCount === photoModel.count
    // The uid of the photo being uploaded, or -1
    property int uploadingUid: -1
    property int nextUid: 1

    canAccept: photoModel.count > 0
    acceptDestination: Qt.resolvedUrl("NewPostDetailsDialog.qml")
    acceptDestinationProperties: ({ "post": newPost })

    ListModel {
        id: photoModel
        // Bumped on each change, so that bindings over the model update
        property int revision: 0
    }

    function countStatus(status, revision) {
        var n = 0
        for (var i = 0; i < photoModel.count; i++)
            if (photoModel.get(i).status === status) n++
        return n
    }

    function indexOfUid(uid) {
        for (var i = 0; i < photoModel.count; i++)
            if (photoModel.get(i).uid === uid) return i
        return -1
    }

    function setPhoto(uid, values) {
        var i = indexOfUid(uid)
        if (i === -1) return
        for (var k in values) photoModel.setProperty(i, k, values[k])
        photoModel.revision++
    }

    // files: [{ url, mimeType }], from the picker
    function addPhotos(files) {
        for (var i = 0; i < files.length && photoModel.count < maxPhotos; i++) {
            photoModel.append({ path: String(files[i].url), mimeType: files[i].mimeType || "image/jpeg",
                                uid: nextUid++, status: "waiting", progress: 0, mediaId: "",
                                description: "", error: "" })
        }
        photoModel.revision++
        uploadNext()
    }

    function removePhoto(index) {
        var uid = photoModel.get(index).uid
        if (uid === uploadingUid) {
            uploader.stop()
            uploadingUid = -1
        }
        photoModel.remove(index)
        photoModel.revision++
        uploadNext()
    }

    function retry(index) {
        photoModel.setProperty(index, "status", "waiting")
        photoModel.setProperty(index, "error", "")
        photoModel.revision++
        uploadNext()
    }

    // Starts the next waiting photo when none is being uploaded
    function uploadNext() {
        if (uploadingUid !== -1) return
        for (var i = 0; i < photoModel.count; i++) {
            var p = photoModel.get(i)
            if (p.status !== "waiting") continue
            uploadingUid = p.uid
            setPhoto(p.uid, { status: "preparing", progress: 0 })
            var account = Logic.getActiveAccount()
            uploader.setUploadUrl(String(account.instance).replace(/\/+$/, "") + "/api/v1/media")
            uploader.setAuthorizationHeader(account.api_user_token)
            uploader.setFile(p.path)
            uploader.setMime(p.mimeType)
            uploader.upload()
            return
        }
    }

    // The limits of the user's server: photos per post, characters per caption
    function loadLimits() {
        if (!Logic.api) return
        function apply(data) {
            var s = data && data.configuration && data.configuration.statuses
            if (!s) return false
            if (s.max_media_attachments > 0) appWindow.instanceMaxMedia = s.max_media_attachments
            if (s.max_characters > 0) appWindow.instanceMaxChars = s.max_characters
            return true
        }
        Logic.api.get("v2/instance", [], function(data) {
            if (!apply(data)) Logic.api.get("instance", [], apply)
        }, function() {
            Logic.api.get("instance", [], apply)
        })
    }

    Component.onCompleted: loadLimits()

    function openPicker() {
        var picker = pageStack.push(multiPicker)
        picker.accepted.connect(function() {
            var files = []
            for (var i = 0; i < picker.selectedContent.count; i++) {
                var item = picker.selectedContent.get(i)
                files.push({ url: item.url, mimeType: item.mimeType })
            }
            addPhotos(files)
        })
    }

    ImageUploader {
        id: uploader
        onPreparingChanged: if (!preparing && newPost.uploadingUid !== -1)
                                newPost.setPhoto(newPost.uploadingUid, { status: "uploading" })
        onProgressChanged: if (newPost.uploadingUid !== -1)
                               newPost.setPhoto(newPost.uploadingUid, { progress: progress })
        onSuccess: {
            var media = {}
            try { media = JSON.parse(replyData) } catch (e) {}
            if (media.id)
                newPost.setPhoto(newPost.uploadingUid, { status: "done", progress: 1, mediaId: String(media.id) })
            else
                newPost.setPhoto(newPost.uploadingUid, { status: "failed", error: qsTr("The server did not take the photo") })
            newPost.uploadingUid = -1
            newPost.uploadNext()
        }
        onFailure: {
            newPost.setPhoto(newPost.uploadingUid, { status: "failed",
                                 error: status > 0 ? qsTr("%1 (error %2)").arg(statusText).arg(status) : statusText })
            newPost.uploadingUid = -1
            newPost.uploadNext()
        }
    }

    Component {
        id: multiPicker
        MultiImagePickerDialog {}
    }

    Component {
        id: altDialog
        AltTextDialog {}
    }

    onStatusChanged: {
        if (status !== PageStatus.Active) return
        if (!originPage) originPage = pageStack.previousPage(newPost)
        // Straight to the photos when the post has none yet
        if (photoModel.count === 0 && !pickerShown) {
            pickerShown = true
            openPicker()
        }
    }
    property bool pickerShown: false

    onRejected: uploader.stop()

    SilicaListView {
        id: list
        anchors.fill: parent
        model: photoModel

        header: Column {
            width: list.width

            DialogHeader {
                acceptText: qsTr("Next")
                title: qsTr("New post")
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeSmall
                color: Theme.secondaryHighlightColor
                text: photoModel.count === 0
                      ? qsTr("Choose up to %n photo(s).", "", newPost.maxPhotos)
                      : qsTr("%1 of %2 photos. Tap a photo to describe it; press and hold to move or remove it.")
                        .arg(photoModel.count).arg(newPost.maxPhotos)
            }

            Item { width: 1; height: Theme.paddingMedium }
        }

        delegate: ListItem {
            id: row
            contentHeight: Theme.itemSizeExtraLarge + Theme.paddingMedium
            ListView.onRemove: animateRemoval(row)

            onClicked: {
                var dialog = pageStack.push(altDialog, { source: model.path, text: model.description,
                                                         number: index + 1 })
                var uid = model.uid
                dialog.accepted.connect(function() { newPost.setPhoto(uid, { description: dialog.text }) })
            }

            Label {
                id: number
                x: Theme.horizontalPageMargin
                width: Theme.paddingLarge * 2
                anchors.verticalCenter: parent.verticalCenter
                text: index + 1
                color: Theme.highlightColor
                font.pixelSize: Theme.fontSizeLarge
            }

            Image {
                id: thumb
                anchors { left: number.right; verticalCenter: parent.verticalCenter }
                width: Theme.itemSizeExtraLarge
                height: width
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: width
                sourceSize.height: height
                asynchronous: true
                autoTransform: true
                source: model.path
                clip: true

                // Not on the server yet: dimmed, with the progress at the bottom
                Rectangle {
                    anchors.fill: parent
                    visible: model.status !== "done"
                    color: Theme.rgba("black", model.status === "failed" ? 0.6 : 0.4)
                }
                BusyIndicator {
                    anchors.centerIn: parent
                    size: BusyIndicatorSize.Small
                    running: model.status === "preparing" || model.status === "waiting"
                }
                Image {
                    anchors.centerIn: parent
                    visible: model.status === "failed"
                    source: "image://theme/icon-m-warning?" + Theme.highlightColor
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    visible: model.status === "uploading"
                    height: Theme.paddingSmall
                    width: parent.width * model.progress
                    color: Theme.highlightColor
                }
            }

            Label {
                anchors {
                    left: thumb.right; leftMargin: Theme.paddingLarge
                    right: parent.right; rightMargin: Theme.horizontalPageMargin
                    verticalCenter: parent.verticalCenter
                }
                wrapMode: Text.Wrap
                maximumLineCount: 3
                elide: Text.ElideRight
                font.pixelSize: Theme.fontSizeSmall
                font.italic: model.status === "failed" || model.description === ""
                color: model.status === "failed" ? Theme.errorColor
                     : (model.description !== "" ? (row.highlighted ? Theme.highlightColor : Theme.primaryColor)
                                                 : Theme.secondaryHighlightColor)
                text: model.status === "failed" ? model.error
                    : (model.description !== "" ? model.description : qsTr("Add a description"))
            }

            menu: Component {
                ContextMenu {
                    MenuItem {
                        visible: model.status === "failed"
                        text: qsTr("Try again")
                        onClicked: newPost.retry(index)
                    }
                    MenuItem {
                        visible: index > 0
                        text: qsTr("Move up")
                        onClicked: { photoModel.move(index, index - 1, 1); photoModel.revision++ }
                    }
                    MenuItem {
                        visible: index < photoModel.count - 1
                        text: qsTr("Move down")
                        onClicked: { photoModel.move(index, index + 1, 1); photoModel.revision++ }
                    }
                    MenuItem {
                        text: qsTr("Remove")
                        onClicked: newPost.removePhoto(index)
                    }
                }
            }
        }

        footer: Column {
            width: list.width

            BackgroundItem {
                width: parent.width
                height: Theme.itemSizeMedium
                visible: photoModel.count < newPost.maxPhotos
                onClicked: newPost.openPicker()

                Row {
                    x: Theme.horizontalPageMargin
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.paddingMedium
                    Image {
                        source: "image://theme/icon-m-add?" + Theme.highlightColor
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                        text: qsTr("Add photos")
                        color: Theme.highlightColor
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
            }

            PrivacyNote {}

            Item { width: 1; height: Theme.paddingLarge }
        }

        VerticalScrollDecorator {}
    }
}

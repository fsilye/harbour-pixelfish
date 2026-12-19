import QtQuick 2.0
import Sailfish.Silica 1.0
import "../lib/API.js" as Logic

// Publishes the post made in NewPostPage and NewPostDetailsDialog: first the
// descriptions of the photos, then the post. The steps stay below this page
// until the server has answered, so nothing is lost when it fails; trying
// again is safe, as the server ignores a post with the same idempotency key.
Page {
    id: publish
    // A tap on the cover does not leave a post being written
    readonly property bool composer: true

    property var post
    // Step 2, NewPostDetailsDialog: the caption and the options
    property var details
    property var values: ({})
    property bool started: false

    property string idempotencyKey: Date.now().toString(36) + Math.random().toString(36).substring(2)
    property bool busy: false
    property string error: ""
    property string step: ""
    // Bumped by each try, so that a late answer of an earlier one is ignored
    property int attempt: 0

    allowedOrientations: Orientation.All
    backNavigation: !busy

    function start() {
        values = details.values()
        attempt++
        busy = true
        error = ""
        timeout.restart()
        saveDescription(0, attempt)
    }

    function fail(text, tryNumber) {
        if (tryNumber !== attempt) return
        timeout.stop()
        busy = false
        error = text
    }

    // The descriptions are saved one after the other, before the post
    function saveDescription(i, tryNumber) {
        if (tryNumber !== attempt) return
        var photos = post.photos
        while (i < photos.count && photos.get(i).description === "") i++
        if (i >= photos.count) {
            sendPost(tryNumber)
            return
        }
        step = qsTr("Saving the description of photo %1 …").arg(i + 1)
        var photo = photos.get(i)
        Logic.api.put("media/" + photo.mediaId, { description: photo.description }, function(data, status) {
            if (!data) {
                fail(qsTr("The description of photo %1 could not be saved (error %2).").arg(i + 1).arg(status), tryNumber)
                return
            }
            saveDescription(i + 1, tryNumber)
        })
    }

    function sendPost(tryNumber) {
        step = qsTr("Publishing …")
        var ids = []
        for (var i = 0; i < post.photos.count; i++) ids.push(post.photos.get(i).mediaId)
        var params = { status: values.caption, media_ids: ids, visibility: values.visibility }
        if (values.language) params.language = values.language
        if (values.sensitive) {
            params.sensitive = true
            if (values.spoilerText) params.spoiler_text = values.spoilerText
        }
        Logic.api.post("statuses", params, function(data) {
            if (tryNumber !== attempt) return
            timeout.stop()
            busy = false
            // Not inside the request's own callback: going back destroys
            // the pages, and the request with them
            finish.start()
        }, function(status, body) {
            var reason = ""
            try { reason = JSON.parse(body).error || "" } catch (e) {}
            fail(reason ? reason : (status ? qsTr("The server answered %1.").arg(status)
                                           : qsTr("Could not reach the server.")), tryNumber)
        }, { "Idempotency-Key": idempotencyKey })
    }

    // Published: the home feed fetches it, and PixelFish goes back to
    // where the post was started
    function done() {
        var main = pageStack.find(function(page) { return page.isFirstPage === true })
        if (main && main.feedItem) {
            var home = main.feedItem("home")
            if (home && home.loadData) home.loadData("prepend")
        }
        if (post.originPage)
            pageStack.pop(post.originPage)
        else
            pageStack.pop(pageStack.previousPage(post))
    }

    Timer {
        id: finish
        interval: 1
        onTriggered: publish.done()
    }

    // No answer: the post may still have been published
    Timer {
        id: timeout
        interval: 60000
        onTriggered: publish.fail(qsTr("No answer from the server. Trying again is safe: the post will not be published twice."), publish.attempt)
    }

    // Silica makes this page as soon as step 2 is shown; it publishes only
    // when the user has accepted step 2 and it is shown itself
    onStatusChanged: {
        if (status === PageStatus.Active && !started) {
            started = true
            start()
        }
    }

    Column {
        width: parent.width
        spacing: Theme.paddingLarge
        anchors.verticalCenter: parent.verticalCenter

        BusyIndicator {
            anchors.horizontalCenter: parent.horizontalCenter
            size: BusyIndicatorSize.Large
            running: publish.busy
            visible: running
        }

        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !publish.busy && publish.error !== ""
            source: "image://theme/icon-l-attention?" + Theme.highlightColor
        }

        Label {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            color: Theme.highlightColor
            font.pixelSize: Theme.fontSizeLarge
            text: publish.busy ? publish.step : (publish.error !== "" ? qsTr("Not published") : "")
        }

        Label {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            visible: !publish.busy && publish.error !== ""
            text: publish.error
        }

        Button {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !publish.busy && publish.error !== ""
            text: qsTr("Try again")
            onClicked: publish.start()
        }

        Label {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            visible: !publish.busy && publish.error !== ""
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.secondaryHighlightColor
            text: qsTr("Or go back to change the post. Nothing is lost.")
        }
    }
}

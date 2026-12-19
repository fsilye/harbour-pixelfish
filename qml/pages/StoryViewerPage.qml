import QtQuick 2.2
import Sailfish.Silica 1.0
import QtMultimedia 5.6
import "../lib/API.js" as Logic
import "./components/"

// Stories full screen, one person after the other (people: name, acct,
// avatar, profileId, nodes: id, type, src, duration, seen, created_at).
// A line per story at the top fills while it shows. Tap: the next one; tap
// on the left third: the one before; press and hold: pause; drag down:
// close. Each story is marked seen (Pixelfed, POST /api/v1.1/stories/seen).
// Others' stories can be answered (POST /api/v1.1/stories/comment); the
// user's own can be deleted (POST /api/v1.1/stories/self-expire/:id).
Page {
    id: viewer

    property var people: []
    property bool isOwn: false

    property int personIndex: 0
    property int storyIndex: 0
    property real progress: 0
    property bool held: false
    property bool changed: false
    // The countdown before the user's story is deleted
    property bool deleting: false

    readonly property var person: people.length > personIndex ? people[personIndex] : null
    readonly property var story: person && person.nodes.length > storyIndex ? person.nodes[storyIndex] : null
    readonly property bool isVideo: story !== null && story.type === "video"
    readonly property bool paused: held || replyField.activeFocus || !Qt.application.active || deleting
    readonly property bool ready: story !== null && (isVideo ? video.playbackState === MediaPlayer.PlayingState
                                                               : photo.status === Image.Ready)

    allowedOrientations: Orientation.Portrait
    showNavigationIndicator: false

    function show(p, s) {
        personIndex = p
        storyIndex = s
        progress = 0
        timer.restart()
        markSeen()
    }

    function next() {
        if (!person) return pageStack.pop()
        if (storyIndex + 1 < person.nodes.length) show(personIndex, storyIndex + 1)
        else if (personIndex + 1 < people.length) show(personIndex + 1, 0)
        else pageStack.pop()
    }

    function previous() {
        if (storyIndex > 0) show(personIndex, storyIndex - 1)
        else if (personIndex > 0) show(personIndex - 1, people[personIndex - 1].nodes.length - 1)
        else show(personIndex, 0)
    }

    function markSeen() {
        if (isOwn || !story || story.seen) return
        story.seen = true
        changed = true
        Logic.api.post("v1.1/stories/seen", { "id": story.id }, function() {}, function() {})
    }

    function reply() {
        var text = replyField.text.trim()
        if (text === "" || !story) return
        var sid = story.id
        replyField.text = ""
        replyField.focus = false
        Logic.api.post("v1.1/stories/comment", { "sid": sid, "caption": text }, function() {
            //: An answer to a story was sent
            notice.show(qsTr("Sent"))
        }, function(status, answer) {
            var reason = ""
            try { reason = JSON.parse(answer).error || "" } catch (e) {}
            //: An answer to a story could not be sent
            notice.show(reason !== "" ? reason : qsTr("The answer could not be sent"))
        })
    }

    function deleteStory() {
        if (!story) return
        var id = story.id
        Logic.api.post("v1.1/stories/self-expire/" + id, {}, function() {
            changed = true
            var list = people.slice()
            var p = list[personIndex]
            p.nodes = p.nodes.filter(function(n) { return n.id !== id })
            if (p.nodes.length === 0) return pageStack.pop()
            people = list
            show(personIndex, Math.min(storyIndex, p.nodes.length - 1))
        }, function() {
            //: The user's story could not be deleted
            notice.show(qsTr("The story could not be deleted"))
        })
    }

    // "2 h", "15 min": how long ago
    function since(date) {
        var mins = Math.floor((new Date() - new Date(date)) / 60000)
        if (mins < 60) return qsTr("%1 min").arg(Math.max(1, mins))
        return qsTr("%1 h").arg(Math.floor(mins / 60))
    }

    Component.onCompleted: show(0, 0)
    Component.onDestruction: if (changed) appWindow.storiesChanged()

    // The time of a photo: it runs only while the photo is there and not paused
    Timer {
        id: timer
        interval: 50
        repeat: true
        running: viewer.ready && !viewer.paused && !viewer.isVideo
        onTriggered: {
            viewer.progress += interval / ((viewer.story ? viewer.story.duration : 3) * 1000)
            if (viewer.progress >= 1) viewer.next()
        }
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
    }

    Image {
        id: photo
        anchors.fill: parent
        visible: !viewer.isVideo
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        source: viewer.story && !viewer.isVideo ? viewer.story.src : ""
    }

    Video {
        id: video
        anchors.fill: parent
        visible: viewer.isVideo
        fillMode: VideoOutput.PreserveAspectFit
        source: viewer.isVideo ? viewer.story.src : ""
        autoPlay: true
        onPositionChanged: if (duration > 0) viewer.progress = position / duration
        onStopped: if (viewer.isVideo && position > 0 && position >= duration - 200) viewer.next()
    }
    onPausedChanged: {
        if (!isVideo) return
        if (paused) video.pause()
        else video.play()
    }

    BusyIndicator {
        anchors.centerIn: parent
        size: BusyIndicatorSize.Large
        running: viewer.story !== null && !viewer.ready && !viewer.paused
    }

    // Taps and drags
    MouseArea {
        id: touch
        anchors.fill: parent
        property real startY: 0
        property bool wasHeld: false
        onPressed: { startY = mouse.y; wasHeld = false }
        onPressAndHold: { viewer.held = true; wasHeld = true }
        onReleased: {
            viewer.held = false
            if (mouse.y - startY > Theme.itemSizeLarge) return pageStack.pop()
            if (wasHeld) return
            if (mouse.x < width / 3) viewer.previous()
            else viewer.next()
        }
    }

    // A dark band at the top, for the lines and the name
    Rectangle {
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: header.y + header.height + Theme.paddingLarge
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.5) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    // A line per story, filled while it shows
    Row {
        id: bars
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.paddingMedium }
        spacing: Theme.paddingSmall
        Repeater {
            model: viewer.person ? viewer.person.nodes.length : 0
            Rectangle {
                width: (bars.width - bars.spacing * (viewer.person.nodes.length - 1)) / viewer.person.nodes.length
                height: Math.max(3, Math.round(Theme.paddingSmall / 2))
                radius: height / 2
                color: Qt.rgba(1, 1, 1, 0.4)
                Rectangle {
                    height: parent.height
                    radius: parent.radius
                    color: "white"
                    width: index < viewer.storyIndex ? parent.width
                                                     : index === viewer.storyIndex ? parent.width * Math.min(1, viewer.progress) : 0
                }
            }
        }
    }

    // Who, and when
    Item {
        id: header
        anchors { left: parent.left; right: parent.right; top: bars.bottom; topMargin: Theme.paddingMedium }
        height: Theme.itemSizeSmall

        StoryAvatar {
            id: face
            x: Theme.paddingMedium
            anchors.verticalCenter: parent.verticalCenter
            size: Theme.iconSizeMedium
            source: viewer.person ? viewer.person.avatar : ""
            ring: "none"
        }
        Column {
            anchors {
                left: face.right
                leftMargin: Theme.paddingMedium
                right: buttons.left
                verticalCenter: parent.verticalCenter
            }
            Label {
                width: parent.width
                text: viewer.isOwn ? qsTr("Your story") : (viewer.person ? viewer.person.name : "")
                font.bold: true
                font.pixelSize: Theme.fontSizeSmall
                color: "white"
                truncationMode: TruncationMode.Fade
            }
            Label {
                text: viewer.story ? viewer.since(viewer.story.created_at) : ""
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Qt.rgba(1, 1, 1, 0.8)
            }
        }
        Row {
            id: buttons
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            IconButton {
                visible: viewer.isOwn
                icon.source: "image://theme/icon-m-delete?#ffffff"
                //: While the user's story is about to be deleted
                onClicked: {
                    viewer.deleting = true
                    remorse.execute(qsTr("Deleting the story"), function() { viewer.deleting = false; viewer.deleteStory() })
                }
            }
            IconButton {
                icon.source: "image://theme/icon-m-dismiss?#ffffff"
                onClicked: pageStack.pop()
            }
        }
    }

    RemorsePopup {
        id: remorse
        onCanceled: viewer.deleting = false
    }

    // An answer to someone's story
    TextField {
        id: replyField
        visible: !viewer.isOwn
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: Theme.paddingLarge }
        //: The field to answer a story; %1 is the name of whose it is
        placeholderText: qsTr("Answer %1…").arg(viewer.person ? viewer.person.name : "")
        labelVisible: false
        color: "white"
        placeholderColor: Qt.rgba(1, 1, 1, 0.7)
        EnterKey.iconSource: "image://theme/icon-m-enter-accept"
        EnterKey.enabled: text.trim().length > 0
        EnterKey.onClicked: viewer.reply()
    }

    // A short message
    Rectangle {
        id: notice
        function show(text) { noticeLabel.text = text; opacity = 1; noticeTimer.restart() }
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter }
        height: noticeLabel.height + 2 * Theme.paddingLarge
        color: Qt.rgba(0, 0, 0, 0.7)
        opacity: 0
        visible: opacity > 0
        Behavior on opacity { FadeAnimator {} }
        Label {
            id: noticeLabel
            anchors.centerIn: parent
            width: parent.width - 2 * Theme.horizontalPageMargin
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            color: "white"
        }
        Timer { id: noticeTimer; interval: 3000; onTriggered: notice.opacity = 0 }
    }
}

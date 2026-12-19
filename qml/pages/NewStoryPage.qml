import QtQuick 2.2
import Sailfish.Silica 1.0
import Sailfish.Pickers 1.0
import harbour.pixelfish.Uploader 1.0
import "../lib/API.js" as Logic

// A new story: a photo from the gallery, how many seconds it shows, and
// whether others may answer and react. Share uploads it without location
// and camera data (Pixelfed, POST /api/v1.1/stories/add, field "file"),
// then publishes it (POST /api/v1.1/stories/publish). It is gone after
// 24 hours.
Page {
    id: newStory

    property string path: ""
    property string mime: ""
    property bool busy: false
    property string errorText: ""
    property bool pickerShown: false

    allowedOrientations: Orientation.All

    function choose() {
        pickerShown = true
        pageStack.push(picker)
    }

    function share() {
        if (path === "" || busy) return
        busy = true
        errorText = ""
        var account = Logic.getActiveAccount()
        uploader.setUploadUrl(String(account.instance).replace(/\/+$/, "") + "/api/v1.1/stories/add")
        uploader.setAuthorizationHeader(account.api_user_token)
        uploader.setFile(path)
        uploader.setMime(mime)
        uploader.upload()
    }

    function failed(status, reason) {
        busy = false
        errorText = status === 418
                //: The server's daily limit of stories is reached
                ? qsTr("You have posted as many stories as your server allows today")
                : (reason !== "" ? reason
                                 //: Posting a story failed; %1 is the error number
                                 : qsTr("The story could not be posted (error %1)").arg(status))
    }

    ImageUploader {
        id: uploader
        onSuccess: {
            var answer = {}
            try { answer = JSON.parse(replyData) } catch (e) {}
            if (!answer.media_id) return newStory.failed(0, qsTr("The server did not take the photo"))
            Logic.api.post("v1.1/stories/publish", {
                               "media_id": String(answer.media_id),
                               "duration": Math.round(durationSlider.value),
                               "can_reply": replySwitch.checked,
                               "can_react": reactSwitch.checked
                           }, function() {
                newStory.busy = false
                appWindow.storiesChanged()
                pageStack.pop()
            }, function(status, text) {
                var reason = ""
                try { var a = JSON.parse(text); reason = a.error || a.message || "" } catch (e) {}
                newStory.failed(status, reason)
            })
        }
        onFailure: {
            var reason = ""
            try { var a = JSON.parse(statusText); reason = a.error || a.message || "" } catch (e) { reason = status > 0 ? "" : statusText }
            newStory.failed(status, reason)
        }
    }

    Component {
        id: picker
        ImagePickerPage {
            onSelectedContentPropertiesChanged: {
                var url = String(selectedContentProperties.url || "")
                var file = String(selectedContentProperties.filePath || "")
                newStory.path = file !== "" ? file : decodeURIComponent(url.replace(/^file:\/\//, ""))
                newStory.mime = String(selectedContentProperties.mimeType || "image/jpeg")
                newStory.errorText = ["image/jpeg", "image/jpg", "image/png"].indexOf(newStory.mime) === -1
                        //: A story takes only JPEG and PNG photos
                        ? qsTr("Choose a JPEG or PNG photo") : ""
                if (newStory.errorText !== "") newStory.path = ""
            }
        }
    }

    // Straight to the gallery the first time
    onStatusChanged: if (status === PageStatus.Active && !pickerShown && path === "") choose()

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        PullDownMenu {
            enabled: !newStory.busy
            MenuItem {
                //: Chooses another photo for the story
                text: qsTr("Choose another photo")
                onClicked: newStory.choose()
            }
        }

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingMedium

            PageHeader {
                //: The heading of the page to post a story
                title: qsTr("New story")
            }

            // The photo as it shows, 9:16
            BackgroundItem {
                anchors.horizontalCenter: parent.horizontalCenter
                height: Math.min(newStory.height * 0.5, (parent.width - 2 * Theme.horizontalPageMargin) * 16 / 9)
                width: Math.round(height * 9 / 16)
                onClicked: if (!newStory.busy) newStory.choose()

                Rectangle {
                    anchors.fill: parent
                    color: "black"
                }
                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    source: newStory.path !== "" ? "file://" + newStory.path : ""
                    sourceSize.width: width
                }
                Label {
                    anchors.centerIn: parent
                    visible: newStory.path === ""
                    width: parent.width - 2 * Theme.paddingLarge
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    //: In the empty photo box of a new story
                    text: qsTr("Tap to choose a photo")
                    color: Theme.secondaryColor
                }
            }

            Slider {
                id: durationSlider
                width: parent.width
                minimumValue: 1
                maximumValue: 30
                stepSize: 1
                value: 5
                //: How many seconds a story shows
                label: qsTr("Duration")
                //: Seconds, for the duration of a story
                valueText: qsTr("%1 s").arg(Math.round(value))
                enabled: !newStory.busy
            }

            TextSwitch {
                id: replySwitch
                //: Whether others may answer the story
                text: qsTr("Allow answers")
                checked: true
                enabled: !newStory.busy
            }

            TextSwitch {
                id: reactSwitch
                //: Whether others may react to the story
                text: qsTr("Allow reactions")
                checked: true
                enabled: !newStory.busy
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                visible: newStory.errorText !== ""
                text: newStory.errorText
                wrapMode: Text.Wrap
                color: Theme.errorColor
            }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                //: Posts the story
                text: qsTr("Share")
                enabled: newStory.path !== "" && !newStory.busy
                onClicked: newStory.share()
            }

            ProgressBar {
                width: parent.width
                visible: newStory.busy
                minimumValue: 0
                maximumValue: 1
                value: uploader.progress
                indeterminate: uploader.preparing || uploader.progress >= 1
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
                //: Under the page to post a story
                text: qsTr("A story is gone after 24 hours")
            }
        }
    }
}

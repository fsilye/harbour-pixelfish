import QtQuick 2.6
import Sailfish.Silica 1.0
import Sailfish.Pickers 1.0
import harbour.pixelfish.Uploader 1.0
import "../lib/API.js" as Logic
import "./components/"


Page {
    id: conversationPage
    property string key: "conversationPage"
    property bool debug: false
    property ListModel suggestedModel
    property ListModel mdl
    property int tootMaxChar: appWindow.instanceMaxChars
    property bool bot: false //otherwise ReferenceError ProfileHeader.qml
    property bool followed_by: false //otherwise ReferenceError ProfileHeader.qml
    property bool locked: false //otherwise ReferenceError ProfileHeader.qml
    property bool group: false //otherwise ReferenceError ProfileHeader.qml
    property string type
    property string username: ""
    property string headerTitle: ""
    property string suggestedUser: ""
    property string status_id: ""
    property bool editMode: false
    property string editSpoilerText: ""
    property string status_url: ""
    property string status_uri: ""
    property string quoted_status_id: ""
    property string quoted_account_acct: ""
    property string quoted_content: ""
    property bool openReplyPanel: false  // Set to true to auto-open reply panel
    // Edit: the list the toot was edited from, to show the new text there
    property var sourceModel
    // Shown when the page opens, e.g. "Toot sent!" after a new toot
    property string notice: ""
    // A toot is being sent: the text stays until the server has answered
    property bool sending: false
    property int sendRequest: 0
    // Sent along with a toot, so the server ignores it when it is sent again
    property string idempotencyKey: ""
    // The language of the toot (ISO 639-1)
    property string language: Logic.postLanguage()
    readonly property int tootLength: Logic.tootLength(toot.text)
    readonly property bool tooLong: tootLength > tootMaxChar
    // this looks completely wrong
    property string status_link:
        if (status_url !== "") {
            var test = status_uri.split("/")
            if (debug) {
                console.log(status_uri)
                console.log(JSON.stringify(test))
                console.log(JSON.stringify(test.length))
            }
            if (test.length === 8 && (test[7] === "activity")) {
                var urialt = status_uri.replace("activity", "")
                status_link = urialt
            }
            else status_link = status_uri
        } else status_link = status_url



    // This function is used by the upload Pickers
    function fileUpload(file,mime) {
        imageUploader.setUploadUrl(Logic.getActiveAccount().instance + "/api/v1/media")
        imageUploader.setFile(file)
        imageUploader.setMime(mime)
        imageUploader.setAuthorizationHeader(Logic.getActiveAccount().api_user_token)
        imageUploader.upload()
    }

    allowedOrientations: Orientation.All
    onSuggestedUserChanged: {
        //console.log(suggestedUser)
        suggestedModel = Qt.createQmlObject( 'import QtQuick 2.0; ListModel {   }', Qt.application, 'InternalQmlObject' )
        predictionList.visible = false
        if (suggestedUser.length > 0) {
            var msg = {
                "action": 'accounts/search',
                "method": 'GET',
                "model": suggestedModel,
                "mode": "append",
                "params": [{
                        "name": "q",
                        "data": suggestedUser
                    }],
                "conf": Logic.conf
            }
            worker.sendMessage(msg)
            predictionList.visible = true
        }
    }

    ListModel {
        id: mediaModel
        onCountChanged: {
            btnAddImage.enabled = mediaModel.count < 4
        }
    }

    WorkerScript {
        id: worker
        source: "../lib/Worker.js"
        onMessage: {
            if (messageObject.request !== sendRequest || !sending) return
            if (messageObject.action === "statuses" && messageObject.method === "POST")
                conversationPage.posted(messageObject)
            else if (messageObject.method === "PUT" && messageObject.action === "statuses/" + status_id)
                conversationPage.edited(messageObject)
        }
    }

    // The reason a toot was not sent or edited, for a banner
    function sendError(answer) {
        if (!answer.status)
            return qsTr("Could not reach the server. Your text is kept.")
        var reason = answer.error ? answer.error : qsTr("The server answered %1.").arg(answer.status)
        if (!/[.!?]$/.test(reason)) reason += "."
        return reason + " " + qsTr("Your text is kept.")
    }

    // A new toot or reply was posted
    function posted(answer) {
        sendTimeout.stop()
        sending = false
        if (!answer.success) {
            sentBanner.showText(sendError(answer))
            return
        }
        idempotencyKey = ""
        warningContent.text = ""
        toot.text = ""
        mediaModel.clear()
        if (type === "reply" && mdl) {
            // A reply: show it in the thread
            mdl.append(answer.item)
            panel.open = false
            myList.positionViewAtEnd()
            sentBanner.showText(qsTr("Toot sent!"))
        } else {
            // A new toot: back to where it was written, it shows in the feeds
            pageStack.pop()
        }
    }

    // An edited toot was saved: show the new text, and go back
    function edited(answer) {
        sendTimeout.stop()
        sending = false
        if (!answer.success) {
            sentBanner.showText(sendError(answer))
            return
        }
        if (answer.item) Logic.updateStatus(answer.item, [sourceModel, mdl])
        pageStack.pop()
    }

    // The limit of characters per toot on the user's server
    function loadMaxChars() {
        if (!Logic.api) return
        Logic.api.get("v2/instance", [], function(data) {
            var max = data && data.configuration && data.configuration.statuses
                      ? data.configuration.statuses.max_characters : 0
            if (max > 0) appWindow.instanceMaxChars = max
        }, function() {
            // Servers without v2 (e.g. older Mastodon, Pleroma)
            Logic.api.get("instance", [], function(data) {
                var max = data && data.configuration && data.configuration.statuses
                          ? data.configuration.statuses.max_characters : (data ? data.max_toot_chars : 0)
                if (max > 0) appWindow.instanceMaxChars = max
            })
        })
    }

    // No answer: the toot may still have been sent. Sending again is safe,
    // the server ignores a toot with the same idempotency key
    Timer {
        id: sendTimeout
        interval: 60 * 1000
        onTriggered: {
            sending = false
            sentBanner.showText(qsTr("No answer from the server. Your text is kept; sending it again will not post it twice."))
        }
    }

    SilicaListView {
        id: myList
        property string type: "conversation"
        property string mainStatusId: status_id  // The clicked toot that should not be truncated

        header: PageHeader {
            title: headerTitle // pageTitle pushed from MainPage.qml or VisualContainer.qml
        }
        clip: true
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: if (panel.open == true) {
                            panel.top
                        } else {
                            hiddenPanel.top
                        }
        model: mdl
        section {
            property: 'section'
            delegate: SectionHeader {
                height: Theme.itemSizeExtraSmall
                text: Format.formatDate(section, Formatter.DateMedium)
            }
        }
        delegate: VisualContainer { conversationPage:true }
        onCountChanged: {
            // Scroll to the clicked status after a brief delay to ensure layout is complete
            scrollTimer.restart()
        }

        Timer {
            id: scrollTimer
            interval: 50
            repeat: false
            onTriggered: {
                if (mdl) {
                    for (var i = 0; i < mdl.count; i++) {
                        if (mdl.get(i).status_id === status_id) {
                            if (debug) console.log("Scrolling to status_id: " + status_id + " at index " + i)
                            myList.positionViewAtIndex(i, ListView.Center)
                            break
                        }
                    }
                }
            }
        }

        PullDownMenu {
            id: pulleyConversation
            visible: type === "reply"

            MenuItem {
                text: qsTr("Open in Browser")
                onClicked: {
                    Qt.openUrlExternally(status_link)
                }
            }

            MenuItem {
                //: Use the translation of "Copy Link" for a shorter PullDownMenu label
                text: qsTr("Copy Link to Clipboard")
                onClicked: Clipboard.text = status_link
            }

            // The post shown, when it has a photo or a video
            MenuItem {
                property string preview: {
                    if (!mdl) return ""
                    for (var i = 0; i < mdl.count; i++) {
                        var row = mdl.get(i)
                        if (String(row.status_id) !== String(status_id)) continue
                        if (!row.attachments || !row.attachments.count) return ""
                        var a = row.attachments.get(0)
                        return String(a.preview_url || a.url || "")
                    }
                    return ""
                }
                visible: preview !== "" && status_id !== ""
                //: In the pulley menu of a post
                text: qsTr("Add to collection")
                onClicked: pageStack.push(Qt.resolvedUrl("CollectionPickerPage.qml"), {
                                              "statusId": String(status_id),
                                              "preview": preview
                                          })
            }

        }
    }

    Rectangle {
        id: predictionList
        visible: false
        color: Theme.highlightDimmerColor
        height: parent.height - panel.height - (Theme.paddingLarge * 4.5)
        anchors {
            left: panel.left
            right: panel.right
            bottom: panel.open == true ? panel.top : hiddenPanel.top
        }

        SilicaListView {
            id: predictionResults
            rotation: 180 // shows best matching result on the bottom
            anchors.fill: parent
            model: suggestedModel
            clip: true
            quickScroll: false
            delegate: ItemUser {
                rotation: 180
                onClicked: {
                    var start = toot.cursorPosition
                    while (toot.text[start] !== "@" && start > 0) {
                        start--
                    }
                    textOperations.text = toot.text
                    textOperations.cursorPosition = toot.cursorPosition
                    textOperations.moveCursorSelection(start - 1, TextInput.SelectWords)
                    toot.text = textOperations.text.substring(0, textOperations.selectionStart)
                            + ' @'
                            + model.account_acct
                            + ' '
                            + textOperations.text.substring(textOperations.selectionEnd).trim()
                    toot.cursorPosition = toot.text.indexOf('@' + model.account_acct)
                }
            }
            onCountChanged: {
                if (count > 0) {
                    positionViewAtBeginning(suggestedModel.count - 1, ListView.Beginning)
                }
            }

            VerticalScrollDecorator {}
        }
    }

    // Quote preview when composing a quote post - positioned above panel
    Rectangle {
        id: quotePreview
        visible: quoted_status_id.length > 0
        width: parent.width - Theme.horizontalPageMargin * 2
        height: visible ? quotePreviewColumn.implicitHeight + Theme.paddingMedium * 2 : 0
        color: Theme.rgba(Theme.highlightDimmerColor, 0.95)
        border.color: Theme.rgba(Theme.highlightColor, 0.3)
        border.width: 1
        radius: Theme.paddingSmall
        anchors {
            bottom: panel.open ? panel.top : hiddenPanel.top
            bottomMargin: Theme.paddingSmall
            horizontalCenter: parent.horizontalCenter
        }

        Column {
            id: quotePreviewColumn
            anchors {
                left: parent.left
                right: closeQuoteBtn.left
                top: parent.top
                margins: Theme.paddingMedium
            }
            spacing: Theme.paddingSmall / 2

            Label {
                text: qsTr("Quoting @%1").arg(quoted_account_acct)
                font.pixelSize: Theme.fontSizeExtraSmall
                font.bold: true
                color: Theme.highlightColor
                truncationMode: TruncationMode.Fade
                width: parent.width
            }

            Label {
                text: {
                    var content = quoted_content || ""
                    content = content.replace(/<[^>]*>/g, ' ').replace(/\s+/g, ' ').trim()
                    return content
                }
                font.pixelSize: Theme.fontSizeTiny
                color: Theme.secondaryHighlightColor
                wrapMode: Text.Wrap
                maximumLineCount: 2
                truncationMode: TruncationMode.Elide
                width: parent.width
            }
        }

        IconButton {
            id: closeQuoteBtn
            icon.source: "image://theme/icon-s-clear-opaque-cross?" + Theme.highlightColor
            anchors {
                right: parent.right
                rightMargin: Theme.paddingSmall
                verticalCenter: parent.verticalCenter
            }
            onClicked: {
                quoted_status_id = ""
                quoted_account_acct = ""
                quoted_content = ""
            }
        }
    }

    DockedPanel {
        id: panel
        width: parent.width
        height: progressBar.height + toot.height + (mediaModel.count ? uploadedImages.height : 0) + btnContentWarning.height + Theme.paddingMedium + (warningContent.visible ? warningContent.height : 0) + privacyMenu.height
        dock: Dock.Bottom
        // The buttons under the text: narrow enough for all of them to fit on a phone
        readonly property real buttonWidth: Theme.iconSizeMedium + Theme.paddingSmall
        open: type === "new" || editMode || quoted_status_id.length > 0 || openReplyPanel  // Auto-open for new toots, edits, quotes, and replies

        Rectangle {
            id: progressBarBg
            width: parent.width
            height: progressBar.height
            color: Theme.highlightBackgroundColor
            opacity: 0.2
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
            }
        }

        Rectangle {
            id: progressBar
            width: toot.text.length ? panel.width * Math.min(1, tootLength / tootMaxChar) : 0
            height: Theme.itemSizeSmall * 0.08
            // Red when the toot is too long
            color: tooLong ? Theme.errorColor : Theme.highlightBackgroundColor
            opacity: tooLong ? 1 : 0.7
            anchors {
                left: parent.left
                top: parent.top
            }
        }

        TextField {
            id: warningContent
            visible: false
            height: visible ? implicitHeight : 0
            autoScrollEnabled: true
            labelVisible: false
            font.pixelSize: Theme.fontSizeSmall
            //: placeholderText in Toot content warning panel
            placeholderText: qsTr("Write your warning here")
            placeholderColor: palette.highlightColor
            color: palette.highlightColor
            horizontalAlignment: Text.AlignLeft
            EnterKey.onClicked: {}
            anchors {
                top: parent.top
                topMargin: Theme.paddingMedium
                left: parent.left
                right: parent.right
            }
        }

        TextInput {
            id: textOperations
            visible: false
        }

        TextArea {
            id: toot
            autoScrollEnabled: true
            labelVisible: false
            //: placeholderText in Toot text panel
            placeholderText: qsTr("What's on your mind?")
            font.pixelSize: Theme.fontSizeSmall
            text: username !== "" && (username.charAt(0) === '@'
                                         || username.charAt(
                                             0) === '#') ? username + ' ' : ''
            height: if (type !== "reply") {
                        isPortrait ? Math.max(conversationPage.height / 3, Math.min(conversationPage.height * 0.65, implicitHeight)) : Math.max(conversationPage.height / 2, Math.min(conversationPage.height * 0.65, implicitHeight))
                    }
                    else {
                        isPortrait ? Math.max(conversationPage.height / 4, Math.min(conversationPage.height * 0.65, implicitHeight)) : Math.max(conversationPage.height / 2.5, Math.min(conversationPage.height * 0.65, implicitHeight))
                    }
            horizontalAlignment: Text.AlignLeft
            anchors {
                top: warningContent.bottom
                topMargin: Theme.paddingMedium
                left: parent.left
                right: parent.right
                rightMargin: Theme.paddingLarge * 2
            }
            EnterKey.onClicked: {}
            onTextChanged: {
                textOperations.text = toot.text
                textOperations.cursorPosition = toot.cursorPosition
                textOperations.selectWord()
                textOperations.select(
                            textOperations.selectionStart ? textOperations.selectionStart - 1 : 0,
                            textOperations.selectionEnd)
                //console.log(toot.text.length)
                suggestedUser = ""
                if (textOperations.selectedText.charAt(0) === "@") {
                    suggestedUser = textOperations.selectedText.trim().substring(1)
                }
            }
        }

        IconButton {
            id: btnSmileys

            property string selection

            opacity: 0.7
            icon {
                source: "../../qml/images/icon-m-emoji.svg?"
                color: Theme.secondaryColor
                width: Theme.iconSizeSmallPlus
                fillMode: Image.PreserveAspectFit
            }
            anchors {
                top: warningContent.bottom
                bottom: bottom.top
                right: parent.right
                rightMargin: Theme.paddingSmall
            }
            onSelectionChanged: {
                //console.log(selection)
            }
            onClicked: pageStack.push(Qt.resolvedUrl("components/EmojiSelect.qml"), { "textField": toot })
        }

        SilicaGridView {
            id: uploadedImages
            width: parent.width
            anchors.top: bottom.toot
            anchors.bottom: parent.bottom
            height: mediaModel.count ? Theme.itemSizeExtraLarge * 2 : 0
            model: mediaModel
            cellWidth: uploadedImages.width / 4
            cellHeight: isPortrait ? cellWidth : Theme.itemSizeExtraLarge
            delegate: ListItem {
                id: myDelegate
                width: uploadedImages.cellWidth
                height: uploadedImages.cellHeight
                contentHeight: height

                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    source: model.preview_url
                    onStatusChanged: {
                        if (status === Image.Error) {
                            if (debug) console.log("Image load error for: " + model.preview_url)
                        }
                    }
                }

                // ALT badge indicator
                Rectangle {
                    visible: model.description && model.description.length > 0
                    color: Theme.rgba(Theme.highlightBackgroundColor, 0.9)
                    radius: Theme.paddingSmall / 2
                    width: altLabel.width + Theme.paddingSmall
                    height: altLabel.height + Theme.paddingSmall / 2
                    anchors {
                        left: parent.left
                        bottom: parent.bottom
                        margins: Theme.paddingSmall / 2
                    }
                    Label {
                        id: altLabel
                        text: "ALT"
                        font.pixelSize: Theme.fontSizeTiny
                        font.bold: true
                        color: Theme.primaryColor
                        anchors.centerIn: parent
                    }
                }

                onClicked: {
                    // Open full-size image viewer
                    pageStack.push(Qt.resolvedUrl("./components/MediaFullScreen.qml"), {
                        "previewURL": model.preview_url,
                        "mediaURL": model.url,
                        "type": model.type || "image",
                        "description": model.description || ''
                    })
                }

                menu: Component {
                    ContextMenu {
                        MenuItem {
                            text: qsTr("Edit Alt Text")
                            onClicked: {
                                var idx = index
                                var currentDesc = mediaModel.get(idx).description || ''
                                pageStack.push(altTextDialog, {
                                    altText: currentDesc,
                                    mediaIndex: idx
                                })
                            }
                        }
                        MenuItem {
                            text: qsTr("Remove")
                            onClicked: {
                                var idx = index
                                myDelegate.remorseAction(qsTr("Removing"), function() {
                                    mediaModel.remove(idx)
                                })
                            }
                        }
                    }
                }
            }
            add: Transition {
                NumberAnimation {
                    property: "opacity"
                    from: 0
                    to: 1.0
                    duration: 800
                }
            }
            remove: Transition {
                NumberAnimation {
                    property: "opacity"
                    from: 1.0
                    to: 0
                    duration: 800
                }
            }
            displaced: Transition {
                NumberAnimation {
                    properties: "x,y"
                    duration: 800
                    easing.type: Easing.InOutBack
                }
            }
        }

        IconButton {
            id: btnContentWarning
            width: panel.buttonWidth
            icon.source: "image://theme/icon-m-warning?" + ( pressed ? Theme.highlightColor : (warningContent.visible ? Theme.secondaryHighlightColor : Theme.primaryColor) )
            onClicked: warningContent.visible = !warningContent.visible
            anchors {
                top: toot.bottom
                topMargin: -Theme.paddingSmall * 1.5
                left: btnLanguage.right
            }
        }

        IconButton {
            id: btnAddImage
            width: panel.buttonWidth
            enabled: mediaModel.count < 4
            icon.source: "image://theme/icon-m-file-image?" + ( pressed ? Theme.highlightColor : (warningContent.visible ? Theme.secondaryHighlightColor : Theme.primaryColor) )
            anchors {
                top: toot.bottom
                topMargin: -Theme.paddingSmall * 1.5
                left: btnContentWarning.right
            }
            onClicked: {
                btnAddImage.enabled = false
                var once = true
                pageStack.push(imagePickerPage)
            }
        }

        IconButton {
            id: btnAddMusic
            width: panel.buttonWidth
            visible: Logic.getActiveAccount().type !== 1
            enabled: mediaModel.count < 4
            icon.source: "image://theme/icon-m-file-audio?" + ( pressed ? Theme.highlightColor : (warningContent.visible ? Theme.secondaryHighlightColor : Theme.primaryColor) )
            anchors {
                top: toot.bottom
                topMargin: -Theme.paddingSmall * 1.5
                left: btnAddImage.right
            }
            onClicked: {
                btnAddMusic.enabled = false
                var once = true
                pageStack.push(musicPickerPage)
            }
        }
        IconButton {
            id: btnAddVideo
            width: panel.buttonWidth
            enabled: mediaModel.count < 4
            icon.source: "image://theme/icon-m-file-video?" + ( pressed ? Theme.highlightColor : (warningContent.visible ? Theme.secondaryHighlightColor : Theme.primaryColor) )
            anchors {
                top: toot.bottom
                topMargin: -Theme.paddingSmall * 1.5
                left: btnAddMusic.visible ? btnAddMusic.right : btnAddMusic.left
            }
            onClicked: {
                btnAddVideo.enabled = false
                var once = true
                pageStack.push(videoPickerPage)
            }
        }
        Component {
            id: musicPickerPage
            MusicPickerPage {
                onSelectedContentPropertiesChanged: {
                    var imagePath = selectedContentProperties.url
                    var mimeType = selectedContentProperties.mimeType
                    fileUpload(imagePath,mimeType)
                    /*
                    imageUploader.setUploadUrl(Logic.getActiveAccount().instance + "/api/v1/media")
                    imageUploader.setFile(imagePath)
                    imageUploader.setMime(mimeType)
                    imageUploader.setAuthorizationHeader(Logic.getActiveAccount().api_user_token)
                    imageUploader.upload()
                    */
                }
            }
        }
        Component {
            id: imagePickerPage
            ImagePickerPage {
                onSelectedContentPropertiesChanged: {
                    var imagePath = selectedContentProperties.url
                    var mimeType = selectedContentProperties.mimeType
                    fileUpload(imagePath,mimeType)
                }
            }
        }
        Component {
            id: videoPickerPage
            VideoPickerPage {
                onSelectedContentPropertiesChanged: {
                    var imagePath = selectedContentProperties.url
                    var mimeType = selectedContentProperties.mimeType
                    fileUpload(imagePath,mimeType)
                }
            }
        }
        ImageUploader {
            id: imageUploader
            onProgressChanged: {
                // console.log("progress " + progress)
                uploadProgress.width = parent.width * progress
            }
            onSuccess: {
                uploadProgress.width = 0
                //console.log(replyData)
                mediaModel.append(JSON.parse(replyData))
            }
            onFailure: {
                uploadProgress.width = 0
                btnAddImage.enabled = true
                btnAddMusic.enabled = true
                btnAddVideo.enabled = true
                //console.log(status)
                //console.log(statusText)
            }
        }

        // Who can see the toot
        IconButton {
            id: privacy
            width: panel.buttonWidth
            property int currentIndex: 0
            readonly property var icons: ["region", "moon", "device-lock", "mail"]
            icon.source: "image://theme/icon-m-" + icons[currentIndex] + "?" + (pressed || privacyMenu.active ? Theme.highlightColor : Theme.primaryColor)
            anchors {
                top: toot.bottom
                topMargin: -Theme.paddingSmall * 1.5
                left: btnAddVideo.right
            }
            onClicked: privacyMenu.open(privacyMenuHolder)
        }

        // The visibility menu opens here, under the buttons
        Item {
            id: privacyMenuHolder
            width: parent.width
            height: privacyMenu.height
            anchors.top: btnContentWarning.bottom
        }

        ContextMenu {
            id: privacyMenu
            MenuItem {
                text: qsTr("Public")
                onClicked: privacy.currentIndex = 0
            }
            MenuItem {
                text: qsTr("Unlisted")
                onClicked: privacy.currentIndex = 1
            }
            MenuItem {
                text: qsTr("Followers-only")
                onClicked: privacy.currentIndex = 2
            }
            MenuItem {
                text: qsTr("Direct")
                onClicked: privacy.currentIndex = 3
            }
        }

        // The language of the toot, first in the row: tap to choose another
        BackgroundItem {
            id: btnLanguage
            width: Math.max(panel.buttonWidth, languageBox.width + Theme.paddingMedium)
            height: btnSend.height
            // Far from the send button, so it is not tapped by mistake
            anchors {
                verticalCenter: btnSend.verticalCenter
                left: parent.left
                leftMargin: Theme.paddingMedium
            }
            Rectangle {
                id: languageBox
                width: languageLabel.width + 2 * Theme.paddingSmall
                height: languageLabel.height + Theme.paddingSmall
                radius: Theme.paddingSmall / 2
                color: "transparent"
                border.width: Math.max(1, Theme.paddingSmall / 4)
                border.color: languageLabel.color
                anchors.centerIn: parent
            }
            Label {
                id: languageLabel
                text: language.toUpperCase()
                font.pixelSize: Theme.fontSizeExtraSmall
                font.bold: true
                color: btnLanguage.highlighted ? Theme.highlightColor : Theme.primaryColor
                anchors.centerIn: parent
            }
            onClicked: {
                var page = pageStack.push(Qt.resolvedUrl("LanguagePage.qml"), { current: language })
                page.chosen.connect(function(code) {
                    language = code
                    Logic.setPostLanguage(code)
                })
            }
        }

        // Sending: the server has not answered yet
        BusyIndicator {
            size: BusyIndicatorSize.Small
            running: sending
            anchors.centerIn: btnSend
        }

        IconButton {
            id: btnSend
            width: panel.buttonWidth
            visible: !sending
            icon.source: "image://theme/icon-m-send?" + (pressed ? Theme.highlightColor : Theme.primaryColor)
            // A toot that is too long can be tapped: it then says why it is not sent
            enabled: !sending && (toot.text !== "" || mediaModel.count > 0) && uploadProgress.width == 0 && ((Logic.getActiveAccount().type === 1 && type !== "reply") ? (mediaModel.count > 0) : true)
            anchors {
                top: toot.bottom
                topMargin: -Theme.paddingSmall * 1.5
                right: parent.right
                rightMargin: Theme.paddingSmall
            }
            onClicked: {
                if (tooLong) {
                    sentBanner.showText(qsTr("%n character(s) too many. Your server allows %1.", "",
                                             tootLength - tootMaxChar).arg(tootMaxChar))
                    return
                }
                var visibility = ["public", "unlisted", "private", "direct"]
                var media_ids = []
                for (var k = 0; k < mediaModel.count; k++) {
                    // console.log(mediaModel.get(k).id)
                    media_ids.push(mediaModel.get(k).id)
                }

                var msg
                if (editMode) {
                    // Build media_attributes array with descriptions (alt-text)
                    var media_attributes = []
                    for (var j = 0; j < mediaModel.count; j++) {
                        var mediaItem = mediaModel.get(j)
                        media_attributes.push({
                            "id": mediaItem.id,
                            "description": mediaItem.description || ''
                        })
                    }

                    // Edit existing status with PUT
                    msg = {
                        "action": 'statuses/' + status_id,
                        "method": 'PUT',
                        "params": {
                            "status": toot.text,
                            "visibility": visibility[privacy.currentIndex],
                            "media_ids": media_ids,
                            "media_attributes": media_attributes,
                            "language": language
                        },
                        "conf": Logic.conf
                    }
                } else {
                    // Create new status with POST

                    // first update attachments descriptoin
                    //PUT /api/v1/media/:id HTTP/1.1
                    for (var j = 0; j < mediaModel.count; j++) {
                        var mediaItem = mediaModel.get(j)
                        msg = {
                            "action": 'media/' + mediaItem.id,
                            "method": 'PUT',
                            "params": { 'id': mediaItem.id, 'description': mediaItem.description || '' },
                            "conf": Logic.conf
                        }
                        if (debug) console.log(mediaItem.id)
                        if (debug) console.log(mediaItem.description)
                        worker.sendMessage(msg)
                    }
                    // now create new post and media desc attributes should be returned
                    msg = {
                        "action": 'statuses',
                        "method": 'POST',
                        "params": {
                            "status": toot.text,
                            "visibility": visibility[privacy.currentIndex],
                            "media_ids": media_ids,
                            "language": language
                        },
                        "conf": Logic.conf
                    }
                    if (status_id)
                        msg.params['in_reply_to_id'] = (status_id) + ""
                    if (quoted_status_id)
                        msg.params['quoted_status_id'] = quoted_status_id
                }

                if (warningContent.visible && warningContent.text.length > 0) {
                    msg.params['sensitive'] = 1
                    msg.params['spoiler_text'] = warningContent.text
                }

                // The text is cleared when the server has answered, see posted() and edited()
                if (!idempotencyKey)
                    idempotencyKey = Date.now().toString(36) + Math.random().toString(36).substring(2)
                sendRequest++
                msg.request = sendRequest
                msg.idempotencyKey = idempotencyKey
                sending = true
                sendTimeout.restart()
                worker.sendMessage(msg)
            }
        }

        Rectangle {
            id: uploadProgress
            color: Theme.highlightBackgroundColor
            height: Theme.itemSizeSmall * 0.05
            anchors {
                bottom: parent.bottom
                left: parent.left
            }
        }
    }

    Component.onCompleted: {
        toot.cursorPosition = toot.text.length
        if (notice) sentBanner.showText(notice)
        loadMaxChars()
        // Nothing chosen yet: start with the language set in the account on the server
        if (!editMode && !Logic.conf.postLanguage && Logic.api) {
            Logic.api.get("accounts/verify_credentials", [], function(data) {
                if (data && data.source && data.source.language && !Logic.conf.postLanguage)
                    language = data.source.language
            })
        }

        if (editMode && status_id) {
            // Fetch source text for editing
            Logic.api.get('statuses/' + status_id + '/source', [], function(data) {
                if (data && data.text) {
                    toot.text = data.text
                    toot.cursorPosition = toot.text.length
                }
                if (data && data.spoiler_text && data.spoiler_text.length > 0) {
                    warningContent.visible = true
                    warningContent.text = data.spoiler_text
                }
            })
            // Also fetch full status to get media attachments and visibility
            Logic.api.get('statuses/' + status_id, [], function(data) {
                console.log("Edit mode: fetched status data")
                if (data) {
                    // Set visibility
                    var visibilityMap = {"public": 0, "unlisted": 1, "private": 2, "direct": 3}
                    if (data.visibility && visibilityMap[data.visibility] !== undefined) {
                        privacy.currentIndex = visibilityMap[data.visibility]
                    }
                    // Keep the toot's own language
                    if (data.language) language = data.language
                    // Load existing media attachments
                    if (data.media_attachments && data.media_attachments.length > 0) {
                        console.log("Edit mode: found " + data.media_attachments.length + " attachments")
                        for (var i = 0; i < data.media_attachments.length; i++) {
                            var attachment = data.media_attachments[i]
                            console.log("Attachment " + i + ": id=" + attachment.id + ", preview_url=" + attachment.preview_url)
                            mediaModel.append({
                                id: attachment.id,
                                type: attachment.type,
                                url: attachment.url,
                                preview_url: attachment.preview_url || attachment.url,
                                description: attachment.description || ''
                            })
                        }
                        console.log("Edit mode: mediaModel.count = " + mediaModel.count)
                    }
                }
            })
            return
        }

        if (mdl && mdl.count > 0) {
            var setIndex = 0
            switch (mdl.get(0).status_visibility) {
            case "unlisted":
                setIndex = 1
                break
            case "private":
                setIndex = 2
                break
            case "direct":
                privacy.enabled = false
                setIndex = 3
                break
            default:
                privacy.enabled = true
                setIndex = 0
            }
            privacy.currentIndex = setIndex

            // console.log(JSON.stringify())

            worker.sendMessage({
                                   "action": 'statuses/' + mdl.get(0).status_id + '/context',
                                   "method": 'GET',
                                   "model": mdl,
                                   "params": { },
                                   "conf": Logic.conf
                               })
        } else if (status_id && status_id.length > 0) {
            // Model is empty but we have a status_id - fetch the status first
            if (debug) console.log("Fetching status: " + status_id)
            worker.sendMessage({
                                   "action": 'statuses/' + status_id,
                                   "method": 'GET',
                                   "model": mdl,
                                   "mode": "append",
                                   "params": { },
                                   "conf": Logic.conf
                               })
            // Then fetch context
            worker.sendMessage({
                                   "action": 'statuses/' + status_id + '/context',
                                   "method": 'GET',
                                   "model": mdl,
                                   "params": { },
                                   "conf": Logic.conf
                               })
        }
    }

    BackgroundItem {
        id: hiddenPanel
        visible: false
        height: Theme.paddingLarge
        width: parent.width
        opacity: 0
        Behavior on opacity { FadeAnimator { duration: 400 } }
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
        }

        Timer {
            interval: 280
            running: !panel.open
            repeat: false
            onTriggered: {
                hiddenPanel.visible = true
                hiddenPanel.opacity = 0.6
            }
        }

        Timer {
            interval: 10
            running: panel.open
            repeat: false
            onTriggered: {
                hiddenPanel.visible = false
                hiddenPanel.opacity = 0
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: panel.open = !panel.open
        }

        Rectangle {
            id: hiddenPanelBackground
            width: parent.width
            height: parent.height
            color: Theme.highlightBackgroundColor
            opacity: 0.4
            anchors.fill: parent
        }

        Rectangle {
            id: progressBarBackground
            width: parent.width
            height: progressBarHiddenPanel.height
            color: Theme.highlightBackgroundColor
            opacity: 0.2
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
            }
        }

        Rectangle {
            id: progressBarHiddenPanel
            width: toot.text.length ? panel.width * Math.min(1, tootLength / tootMaxChar) : 0
            height: Theme.itemSizeSmall * 0.08
            color: tooLong ? Theme.errorColor : Theme.highlightBackgroundColor
            opacity: tooLong ? 1 : 0.7
            anchors {
                top: parent.top
                left: parent.left
            }
        }

    }

    InfoBanner {
        id: sentBanner
    }

    Component {
        id: altTextDialog
        Dialog {
            id: altDialog
            property string altText: ""
            property int mediaIndex

            canAccept: true
            acceptDestination: conversationPage
            acceptDestinationAction: PageStackAction.Pop

            Column {
                width: parent.width
                spacing: Theme.paddingMedium

                DialogHeader {
                    title: qsTr("Edit Alt Text")
                    acceptText: qsTr("Save")
                }

                TextArea {
                    id: altTextArea
                    width: parent.width
                    placeholderText: qsTr("Describe this media for visually impaired users")
                    text: altText
                    font.pixelSize: Theme.fontSizeSmall
                    wrapMode: Text.Wrap
                }

                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * Theme.horizontalPageMargin
                    text: qsTr("Alt text helps make content accessible to people who are blind or have low vision.")
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryHighlightColor
                    wrapMode: Text.Wrap
                }
            }

            onAccepted: {
                mediaModel.setProperty(mediaIndex, "description", altTextArea.text)
            }
        }
    }
}

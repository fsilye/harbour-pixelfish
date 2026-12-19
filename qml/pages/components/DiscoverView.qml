import QtQuick 2.2
import Sailfish.Silica 1.0
import "../../lib/API.js" as Logic

// Discover: hashtags that are popular now, accounts to follow, and the
// photos people like most today, this month or this year.
// The search field of the Discover tab is put at the top (searchHeader).
// The pulley menu opens Starter Kits.
// A tap on a hashtag gives tagClicked: the tab opens its page.
SilicaFlickable {
    id: discover

    property Item searchHeader
    signal tagClicked(string tag)

    // Today, this month, this year: the server's names for them
    readonly property var ranges: ["daily", "monthly", "yearly"]
    property int range: 0

    property bool loadingPosts: false
    property bool loadingTags: false
    property bool loadingAccounts: false

    ListModel { id: postsModel }
    ListModel { id: tagsModel }
    ListModel { id: accountsModel }

    contentHeight: column.height + Theme.paddingLarge
    clip: true

    // Each request has its own number: an answer to an older one (another
    // range chosen meanwhile) is left out
    property int postsToken: 0

    function loadPosts() {
        postsModel.clear()
        loadingPosts = true
        postsToken++
        worker.sendMessage({
                               "action": "v1.1/discover/posts/trending",
                               "method": "GET",
                               "mode": "discover",
                               "token": postsToken,
                               "params": [{ "name": "range", "data": ranges[range] }],
                               "conf": Logic.conf
                           })
    }

    function loadTags() {
        loadingTags = true
        Logic.api.get("v1.1/discover/posts/hashtags", [], function(data) {
            loadingTags = false
            tagsModel.clear()
            for (var i = 0; data && i < data.length && tagsModel.count < 12; i++) {
                var name = String(data[i].hashtag || data[i].name || "").replace(/^#/, "")
                if (name !== "") tagsModel.append({ "tag": name })
            }
        }, function() { loadingTags = false; tagsModel.clear() })
    }

    function loadAccounts() {
        loadingAccounts = true
        Logic.api.get("v1.1/discover/accounts/popular", [], function(data) {
            loadingAccounts = false
            accountsModel.clear()
            for (var i = 0; data && i < data.length && accountsModel.count < 20; i++) {
                var a = data[i]
                if (!a || !a.id) continue
                accountsModel.append({
                                         "accountId": String(a.id),
                                         "acct": a.acct || a.username || "",
                                         "name": a.display_name || a.username || a.acct || "",
                                         "avatar": a.avatar || "",
                                         "header": a.header || ""
                                     })
            }
        }, function() { loadingAccounts = false; accountsModel.clear() })
    }

    function reload() {
        loadTags()
        loadAccounts()
        loadPosts()
    }

    function openPost(index) {
        var m = Qt.createQmlObject('import QtQuick 2.0; ListModel { dynamicRoles:true }', Qt.application, 'InternalQmlObject')
        var item = postsModel.get(index)
        m.append(Logic.copyRow(item))
        pageStack.push(Qt.resolvedUrl("../ConversationPage.qml"), {
                           headerTitle: qsTr("Conversation"),
                           "status_id": item.status_id,
                           "status_url": item.status_url || "",
                           "status_uri": item.status_uri || "",
                           "username": "@" + (item.account_acct || ""),
                           mdl: m,
                           type: "reply"
                       })
    }

    function openProfile(a) {
        pageStack.push(Qt.resolvedUrl("../ProfilePage.qml"), {
                           "display_name": a.name,
                           "username": a.acct,
                           "user_id": a.accountId,
                           "profileImage": a.avatar,
                           "profileBackground": a.header
                       })
    }

    Component.onCompleted: reload()
    onVisibleChanged: if (visible && postsModel.count === 0 && !loadingPosts) loadPosts()

    WorkerScript {
        id: worker
        source: "../../lib/Worker.js"
        onMessage: {
            if (messageObject.mode !== "discover" || messageObject.token !== discover.postsToken) return
            discover.loadingPosts = false
            var posts = messageObject.posts || []
            for (var i = 0; i < posts.length; i++) postsModel.append(posts[i])
        }
    }

    PullDownMenu {
        MenuItem {
            //: Pulley menu in Discover: opens the lists of people to follow (Starter Kits)
            text: qsTr("View Starter Kits")
            onClicked: pageStack.push(Qt.resolvedUrl("../StarterKitsPage.qml"))
        }
        MenuItem {
            //: Pulley menu in Discover: fetch it all again
            text: qsTr("Reload")
            onClicked: discover.reload()
        }
    }

    Column {
        id: column
        width: parent.width

        // The search field of the tab
        Item {
            id: slot
            width: parent.width
            height: discover.searchHeader ? discover.searchHeader.height : 0
            Component.onCompleted: if (discover.searchHeader) discover.searchHeader.parent = slot
        }

        // Hashtags
        SectionHeader {
            //: Heading in Discover
            text: qsTr("Popular hashtags")
            visible: tagsModel.count > 0
        }

        Flow {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * Theme.horizontalPageMargin
            spacing: Theme.paddingMedium
            visible: tagsModel.count > 0

            Repeater {
                model: tagsModel
                BackgroundItem {
                    id: chip
                    width: tagLabel.implicitWidth + 2 * Theme.paddingLarge
                    height: Theme.itemSizeExtraSmall
                    onClicked: discover.tagClicked(model.tag)

                    Rectangle {
                        anchors.fill: parent
                        radius: height / 2
                        color: Theme.rgba(Theme.highlightBackgroundColor, chip.down ? 0.3 : 0.15)
                    }
                    Label {
                        id: tagLabel
                        anchors.centerIn: parent
                        text: "#" + model.tag
                        font.pixelSize: Theme.fontSizeSmall
                        color: chip.down ? Theme.highlightColor : Theme.primaryColor
                    }
                }
            }
        }

        // Accounts
        SectionHeader {
            //: Heading in Discover
            text: qsTr("Accounts to follow")
            visible: accountsModel.count > 0
        }

        SilicaListView {
            id: accountsView
            width: parent.width
            height: visible ? Theme.itemSizeExtraLarge + Theme.paddingLarge + Theme.fontSizeSmall * 1.5 : 0
            visible: accountsModel.count > 0
            orientation: ListView.Horizontal
            model: accountsModel
            spacing: Theme.paddingMedium
            leftMargin: Theme.horizontalPageMargin
            rightMargin: Theme.horizontalPageMargin
            clip: true

            delegate: BackgroundItem {
                id: person
                width: Theme.itemSizeExtraLarge
                height: accountsView.height
                onClicked: discover.openProfile(model)

                Image {
                    id: face
                    anchors { top: parent.top; topMargin: Theme.paddingSmall; horizontalCenter: parent.horizontalCenter }
                    width: Theme.itemSizeLarge
                    height: width
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: width
                    sourceSize.height: height
                    source: status === Image.Error ? "../../images/icon-m-profile.svg?" + Theme.primaryColor : model.avatar
                    opacity: person.down ? 0.6 : 1
                }
                Label {
                    anchors { top: face.bottom; topMargin: Theme.paddingSmall; left: parent.left; right: parent.right }
                    horizontalAlignment: Text.AlignHCenter
                    truncationMode: TruncationMode.Fade
                    text: model.name
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: person.down ? Theme.highlightColor : Theme.primaryColor
                }
            }
        }

        // Photos
        SectionHeader {
            //: Heading in Discover: the photos people like most
            text: qsTr("Popular photos")
        }

        Row {
            width: parent.width
            Repeater {
                //: Discover: the most liked photos of today, this month, this year
                model: [qsTr("Today"), qsTr("This month"), qsTr("This year")]
                BackgroundItem {
                    width: column.width / 3
                    height: Theme.itemSizeSmall
                    onClicked: if (discover.range !== index) { discover.range = index; discover.loadPosts() }
                    Label {
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - Theme.paddingSmall)
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: Theme.fontSizeTiny
                        text: modelData
                        font.pixelSize: Theme.fontSizeSmall
                        color: index === discover.range || parent.down ? Theme.highlightColor : Theme.primaryColor
                    }
                    Rectangle {
                        visible: index === discover.range
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: Math.max(2, Math.round(Theme.paddingSmall / 2))
                        color: Theme.highlightColor
                    }
                }
            }
        }

        Grid {
            id: grid
            readonly property int columnsWanted: discover.width > discover.height ? 5 : 3
            readonly property real cell: Math.floor(width / columnsWanted)
            width: parent.width
            columns: columnsWanted

            Repeater {
                model: postsModel
                BackgroundItem {
                    id: tile
                    property int mediaCount: typeof attachments !== "undefined" && attachments ? attachments.count : 0
                    property string firstType: mediaCount > 0 ? String(attachments.get(0).type) : ""
                    property string thumbUrl: {
                        if (mediaCount === 0) return ""
                        var a = attachments.get(0)
                        return a.preview_url ? String(a.preview_url) : (a.type === "image" ? String(a.url) : "")
                    }
                    property bool isVideo: firstType === "video" || firstType === "gifv"

                    width: grid.cell
                    height: grid.cell
                    onClicked: discover.openPost(index)

                    Rectangle {
                        anchors { fill: parent; margins: 1 }
                        color: Theme.rgba(Theme.highlightBackgroundColor, 0.1)

                        Image {
                            anchors.fill: parent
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
            }
        }

        Item {
            width: parent.width
            height: Theme.itemSizeLarge
            visible: discover.loadingPosts || postsModel.count === 0

            BusyIndicator {
                anchors.centerIn: parent
                size: BusyIndicatorSize.Medium
                running: discover.loadingPosts
            }
            Label {
                anchors.centerIn: parent
                visible: !discover.loadingPosts && postsModel.count === 0
                //: Discover: the server sent no popular photos
                text: qsTr("No photos to show")
                color: Theme.secondaryHighlightColor
            }
        }
    }

    VerticalScrollDecorator {}
}

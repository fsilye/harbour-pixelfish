import QtQuick 2.2
import Sailfish.Silica 1.0
import Nemo.DBus 2.0

import "../lib/API.js" as Logic
import "./components/"


Page {
    id: mainPage
    property bool debug: false
    property bool isFirstPage: true
    // Set by the first login: the welcome page comes once this page is in place
    property bool showWelcome: false
    property bool isTablet: true //Screen.sizeCategory >= Screen.Large
    // for people search
    property string suggestedUser: ""
    property ListModel suggestedModel
    // incoming from dbus openUrl
    property string externalId:""
    property bool quickAccountSwitchHintActive: !Logic.conf.multipleAccountsHintCompleted && Logic.conf.accounts.length > 1
    
    allowedOrientations: Orientation.All

    // Notifications in view: they are seen, and the fish on the cover is grey
    function checkNotificationsSeen() {
        if (currentFeed() === "notifications" && Qt.application.active && status === PageStatus.Active)
            appWindow.markNotificationsSeen()
    }

    Connections {
        target: appWindow
        onNewNotificationsChanged: if (appWindow.newNotifications) mainPage.checkNotificationsSeen()
    }

    onStatusChanged: {
        if (status === PageStatus.Active) checkNotificationsSeen()
        if (status === PageStatus.Active && showWelcome) {
            showWelcome = false
            pageStack.push(Qt.resolvedUrl("WelcomePage.qml"))
        }
    }


/*
    DBusAdaptor {
        id: dbus
        bus: DBus.SessionBus
        service: 'io.github.fsilye.pixelfish'
        iface: 'io.github.fsilye.pixelfish'
        path: '/io/github/fsilye/pixelfish'
        xml: '<interface name="io.github.fsilye.pixelfish">
               <method name="openUrl">
                 <arg name="url" type="s" direction="in">
                   <doc:doc><doc:summary>url to open</doc:summary></doc:doc>
                 </arg>
               </method>
               <method name="Open">
                 <arg name="url" type="s" direction="in">
                   <doc:doc><doc:summary>url to open</doc:summary></doc:doc>
                 </arg>
               </method>
             </interface>'

        function openUrl(u) {
            console.log("openUrl called via DBus:" + u)
            // Use the URL parser to detect Mastodon resource types
            var url = u.toString()
            var username
            var searchUrl
            if (url.indexOf("?uri") !== -1) {
                url = url.split("?")[1]
                url = url.split("=")[1]
                searchUrl = Logic.seqDecode(url)
            }
            var parsed = Logic.parseMastodonUrl(searchUrl)
            username = parsed.username

            // For recognized Mastodon URLs (tag, profile, status), delegate to MainPage
            if (parsed.type === "status"){
                resolveStatusUrl(url,true)
                //loader.sourceComponent = loading
                //searchField.text = '@' + username
                //tlSearch.search = searchField.text
                // slideshow.positionViewAtIndex(7, ListView.SnapToItem)
            } else if (parsed.type !== "unknown") {
                pageStack.pop(pageStack.find(function(page) {
                    var check = page.isFirstPage === true
                    if (check)
                        page.onLinkActivated(u.toString())
                    return check
                }))
            }
        }
        function open(u) {
          openUrl(u)
        }
    }
*/
    onSuggestedUserChanged:  {
        //console.log(suggestedUser)
        suggestedModel = Qt.createQmlObject( 'import QtQuick 2.0; ListModel {   }', Qt.application, 'InternalQmlObject' )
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
        }
    }

    // Docked Navigation panel
    DockedPanel {
        id: infoPanel
        open: true
        width: isPortrait ? parent.width : Theme.itemSizeLarge
        height: isPortrait ? (Theme.itemSizeLarge + navigation.menuHeight) : parent.height
        dock: isPortrait ? Dock.Bottom : Dock.Right

        NavigationPanel {
            id: navigation
            isPortrait: mainPage.isPortrait
            dockedPanelMouseArea: parent
            onSlideshowShow: {
                if (debug) console.log(vIndex)

                slideshow.positionViewAtIndex(vIndex, ListView.SnapToItem)
            }
            onScrollToTop: {
                // Scroll the corresponding list to top
                var list = feedItem(shownFeeds[vIndex])
                if (list && list.positionViewAtBeginning) {
                    list.positionViewAtBeginning()
                }
            }
        }
    }

    InteractionHintLabel {
        z: 1
        anchors.bottom: parent.bottom
        anchors.bottomMargin: infoPanel.visibleSize
        text: qsTr("Press and hold the home tab to switch account")
        opacity: navigation.showInteractionHintLabel && infoPanel.visible ? 1 : 0
        Behavior on opacity { FadeAnimator {} }
    }

    VisualItemModel {
        id: visualModel

        MyList {
            id: tlHome
            title: qsTr("Home")
            type: "timelines/home"
            mdl: Logic.modelTLhome
            width: isPortrait ? slideshow.itemWidth : slideshow.itemWidth - Theme.itemSizeLarge
            height: slideshow.itemHeight
            onOpenDrawer: isPortrait ? infoPanel.open = setDrawer : infoPanel.open = true

            onCountChanged: if (count == 0) worker.verifyCredentials()
        }

        MyList {
            id: tlNotifications
            title: qsTr("Notifications")
            type: "notifications"
            notifier: true
            mdl: Logic.modelTLnotifications
            width: isPortrait ? slideshow.itemWidth : slideshow.itemWidth - Theme.itemSizeLarge
            height: slideshow.itemHeight
            onOpenDrawer: isPortrait ? infoPanel.open = setDrawer : infoPanel.open = true
        }

        MyList {
            id: tlLocal
            title: qsTr("Local")
            type: "timelines/public?local=true"
            //params: ["local", true]
            mdl: Logic.modelTLlocal
            width: isPortrait ? slideshow.itemWidth : slideshow.itemWidth - Theme.itemSizeLarge
            height: slideshow.itemHeight
            onOpenDrawer: isPortrait ? infoPanel.open = setDrawer : infoPanel.open = true
        }

        MyList {
            id: tlPublic
            title: qsTr("Federated")
            type: "timelines/public"
            mdl: Logic.modelTLpublic
            width: isPortrait ? slideshow.itemWidth : slideshow.itemWidth - Theme.itemSizeLarge
            height: slideshow.itemHeight
            onOpenDrawer: isPortrait ? infoPanel.open = setDrawer : infoPanel.open = true
        }

        MyList {
            id: tlBookmarks
            title: qsTr("Bookmarks")
            type: "bookmarks"
            mdl: Logic.modelTLbookmarks
            width: isPortrait ? slideshow.itemWidth : slideshow.itemWidth - Theme.itemSizeLarge
            height: slideshow.itemHeight
            onOpenDrawer: isPortrait ? infoPanel.open = setDrawer : infoPanel.open = true
        }

        HashtagList {
            id: tlHashtags
            width: isPortrait ? slideshow.itemWidth : slideshow.itemWidth - Theme.itemSizeLarge
            height: slideshow.itemHeight
            onOpenDrawer: isPortrait ? infoPanel.open = setDrawer : infoPanel.open = true
        }

        CollectionsList {
            id: tlCollections
            width: isPortrait ? slideshow.itemWidth : slideshow.itemWidth - Theme.itemSizeLarge
            height: slideshow.itemHeight
            onOpenDrawer: isPortrait ? infoPanel.open = setDrawer : infoPanel.open = true
        }

        StoriesList {
            id: tlStories
            width: isPortrait ? slideshow.itemWidth : slideshow.itemWidth - Theme.itemSizeLarge
            height: slideshow.itemHeight
            onOpenDrawer: isPortrait ? infoPanel.open = setDrawer : infoPanel.open = true
        }

        Item {
            id: tlSearch

            property ListModel mdl: ListModel {}
            property string search

            width:  slideshow ? (isPortrait ? slideshow.itemWidth : slideshow.itemWidth - Theme.itemSizeLarge) : 0
            height: slideshow ? slideshow.itemHeight : 0
            // No search: Discover. The search field goes back to the tab
            // before each view; a view with room for it at its top takes it
            function showView(component) {
                headerContainer.parent = tlSearch
                loader.sourceComponent = component
            }
            onSearchChanged: {
                if (debug) console.log(search)
                if (search === "") {
                    showView(discoverComponent)
                    return
                }
                showView(loading)
                if (search.charAt(0) === "@") {
                    suggestedUser = tlSearch.search.substring(1)
                    showView(userListComponent)
                } else if (search.charAt(0) === "#") {
                    showView(tagListComponent)
                } else showView(wordListComponent)
            }
            Component.onCompleted: showView(discoverComponent)

            Component {
                id: discoverComponent
                DiscoverView {
                    anchors.fill: parent
                    searchHeader: headerContainer
                    // The newest posts with the hashtag, on a page of their own
                    onTagClicked: pageStack.push(Qt.resolvedUrl("HashtagPage.qml"), { "tag": tag })
                }
            }

            Loader {
                id: loader
                anchors.fill: parent
            }

            Column {
                id: headerContainer
                width: tlSearch.width
                PageHeader {
                    //: The tab to find photos, people and hashtags
                    title: qsTr("Discover")
                }

                SearchField {
                    id: searchField
                    width: parent.width
                    anchors {
                        bottomMargin: 100
                    }

                    placeholderText: qsTr("@user or #term")
                    text: tlSearch.search
                    // Cleared: back to Discover
                    onTextChanged: if (text === "" && tlSearch.search !== "") tlSearch.search = ""
                    EnterKey.iconSource: "image://theme/icon-m-enter-close"
                    //onTextChanged: {
                    EnterKey.onClicked: {
                        tlSearch.search = text.toLowerCase().trim()
                        focus = false
                        if (debug) console.log(text)
                    }
                }
            }

            Component {
                id: loading
                BusyIndicator {
                    size: BusyIndicatorSize.Large
                    anchors.centerIn: parent
                    running: true
                }
            }

            Component {
                id: tagListComponent
                MyList {
                    id: view
                    mdl: ListModel {}
                    // Tag search results: offer "Follow #tag" and hide composer/browser items
                    isTagSearch: true
                    width: parent.width
                    height: parent.height
                    onOpenDrawer: isPortrait ? infoPanel.open = setDrawer : infoPanel.open = true
                    anchors.fill: parent
                    currentIndex: -1 // otherwise currentItem will steal focus
                    header:  Item {
                        id: header
                        width: headerContainer.width
                        height: headerContainer.height
                        Component.onCompleted: headerContainer.parent = header
                    }

                    delegate: VisualContainer
                    Component.onCompleted: {
                        view.type = "timelines/tag/"+tlSearch.search.substring(1)
                        if (mdl.count) {
                            view.loadData("append")
                        } else {
                            view.loadData("prepend")
                        }
                    }
                }
            }

            Component {

                id: userListComponent
                    SilicaListView {
                        anchors {
                            rightMargin: isPortrait ? 0 : infoPanel.visibleSize
                            bottomMargin: isPortrait ? infoPanel.visibleSize : 0
                        }
                        y: 300
                        width: tlSearch.width
                        height: tlSearch.height
                        id: predictionResults
                        rotation: 0 // shows best matching result on the bottom
                        model: suggestedModel
                        clip: true
                        quickScroll: false
                        // Ids of the accounts in the results that the user follows
                        property var followingIds: ({})

                        // Ask which of the results the user follows, once the results have come in
                        onCountChanged: relationshipTimer.restart()
                        Timer {
                            id: relationshipTimer
                            interval: 500
                            onTriggered: {
                                var params = []
                                for (var i = 0; i < suggestedModel.count; i++)
                                    params.push({ "name": "id[]", "data": suggestedModel.get(i).account_id })
                                if (params.length === 0) return
                                relationshipWorker.sendMessage({
                                                                   "action": "accounts/relationships",
                                                                   "method": "GET",
                                                                   "mode": "relationships",
                                                                   "params": params,
                                                                   "conf": Logic.conf
                                                               })
                            }
                        }
                        WorkerScript {
                            id: relationshipWorker
                            source: "../lib/Worker.js"
                            onMessage: {
                                if (messageObject.mode !== "relationships" || !messageObject.success) return
                                var ids = {}
                                for (var i = 0; i < messageObject.following.length; i++)
                                    ids[messageObject.following[i]] = true
                                predictionResults.followingIds = ids
                            }
                        }

                        delegate: ItemUser {
                            id: userItem
                            rotation: 0
                            onClicked: {
                                pageStack.push(Qt.resolvedUrl("ProfilePage.qml"), {
                                                   "display_name": model.account_display_name,
                                                   "username": model.account_acct,
                                                   "user_id": model.account_id,
                                                   "profileImage": model.account_avatar,
                                                   "profileBackground": model.account_header,
                                                   "note": model.account_note,
                                                   "url": model.account_url,
                                                   "followers_count": model.account_followers_count,
                                                   "following_count": model.account_following_count,
                                                   "statuses_count": model.account_statuses_count,
                                                   "locked": model.account_locked,
                                                   "bot": model.account_bot,
                                                   "group": model.account_group
                                               })
                            }
                        }
                        /*onCountChanged: {
                            if (count > 0) {
                                positionViewAtBeginning(suggestedModel.count - 1, ListView.Beginning)
                            }
                        }*/
                        VerticalScrollDecorator {}
                    }
            }

            Component {
                id: wordListComponent
                MyList {
                    id: view3
                    mdl: ListModel {}
                    // Word search results render a tag timeline as well, so the
                    // same "Follow #tag" / hidden items apply
                    isTagSearch: true
                    width: parent.width
                    height: parent.height
                    onOpenDrawer:  infoPanel.open = setDrawer
                    anchors.fill: parent
                    currentIndex: -1 // otherwise currentItem will steal focus
                    header:  Item {
                        id: header
                        width: headerContainer.width
                        height: headerContainer.height
                        Component.onCompleted: headerContainer.parent = header
                    }

                    delegate: VisualContainer
                    Component.onCompleted: {
                        view3.type = "timelines/tag/"+tlSearch.search
                        if (mdl.count) {
                            view3.loadData("append")
                        } else {
                            view3.loadData("prepend")
                        }
                    }
                }
            }
        }
    }

    SlideshowView {
        id: slideshow
        width: parent.width
        height: parent.height
        itemWidth: isTablet ? Math.round(parent.width) : parent.width
        itemHeight: height
        clip: true
        model: visualModel
        onCurrentIndexChanged: {
            navigation.slideshowIndexChanged(currentIndex)
            // Hashtags: pick up hashtags followed elsewhere
            if (currentFeed() === "hashtags") tlHashtags.reloadIfStale()
            if (currentFeed() === "collections") tlCollections.reloadIfStale()
            if (currentFeed() === "stories") tlStories.reloadIfStale()
            mainPage.checkNotificationsSeen()
        }
        anchors {
            fill: parent
            top: parent.top
            rightMargin: isPortrait ? 0 : infoPanel.visibleSize
            bottomMargin: isPortrait ? infoPanel.visibleSize : 0
        }
        Component.onCompleted: applyFeeds()
    }

    // Feeds hidden in Settings are kept here, out of the slideshow
    Item {
        id: hiddenFeeds
        visible: false
    }

    // The slugs of the feeds shown, in their order (see Logic.feeds)
    property var shownFeeds: []

    function feedItem(slug) {
        return { "home": tlHome, "notifications": tlNotifications, "local": tlLocal,
                 "federated": tlPublic, "bookmarks": tlBookmarks, "hashtags": tlHashtags, "collections": tlCollections, "stories": tlStories,
                 "search": tlSearch }[slug] || null
    }

    function currentFeed() {
        return shownFeeds[slideshow.currentIndex] || "home"
    }

    function showFeed(slug) {
        var index = shownFeeds.indexOf(slug)
        if (index === -1) return
        slideshow.positionViewAtIndex(index, ListView.SnapToItem)
        navigation.navigateTo(slug)
    }

    // Shows the feeds chosen in Settings, and stays on the feed shown before
    // when it is still there
    function applyFeeds() {
        var current = shownFeeds.length ? currentFeed() : "home"
        var slugs = Logic.shownFeeds()
        var items = []
        for (var i = 0; i < Logic.feeds.length; i++) {
            var item = feedItem(Logic.feeds[i])
            var shown = slugs.indexOf(Logic.feeds[i]) !== -1
            if (typeof item.paused !== "undefined") {
                item.paused = !shown
                if (shown && item.count === 0) item.loadData("prepend")
            }
            if (shown) {
                items.push(item)
                item.visible = true
            } else {
                item.parent = hiddenFeeds
            }
        }
        shownFeeds = slugs
        visualModel.children = items
        if (slugs.indexOf(current) === -1) current = "home"
        navigation.setFeeds(slugs, slugs.indexOf(current))
        slideshow.positionViewAtIndex(slugs.indexOf(current), ListView.SnapToItem)
    }

    IconButton {
        id: newToot
        width: Theme.iconSizeLarge
        height: width
        visible: ( !isPortrait ? true : !infoPanel.open ) &&
                 ["hashtags", "collections", "stories", "search"].indexOf(currentFeed()) === -1
        icon.source: "image://theme/icon-l-add"
        anchors {
            right: (mainPage.isPortrait ? parent.right : infoPanel.left)
            rightMargin: isPortrait ? Theme.paddingLarge : Theme.paddingLarge * 0.8
            bottom: (mainPage.isPortrait ? infoPanel.top : parent.bottom)
            bottomMargin: Theme.paddingLarge
        }
        onClicked: pageStack.push(Qt.resolvedUrl("NewPostPage.qml"))
    }
/*
    function onLinkActivated(href) {
        var test = href.split("/")
        debug = true
        if (debug) {
                console.log(href)
                console.log(JSON.stringify(test))
                console.log(JSON.stringify(test.length))
        }
        if (test.length === 5 && (test[3] === "tags" || test[3] === "tag") ) {
            tlSearch.search = "#"+decodeURIComponent(test[4])
            showFeed("search")
            if (debug) console.log("search tag")

        } else if (test.length === 4 && test[3][0] === "@" ) {
            tlSearch.search = decodeURIComponent("@"+test[3].substring(1)+"@"+test[2])
            showFeed("search")

        } else {
            Qt.openUrlExternally(href)
        }

    }*/
    function onLinkActivated(href) {
        if (debug) console.log("onLinkActivated: " + href)

        // Use the URL parser to detect Mastodon resource types
        var parsed = Logic.parseMastodonUrl(href)
        if (debug) console.log("Parsed URL: " + JSON.stringify(parsed))

        switch (parsed.type) {
        case "tag":
            // The newest posts with the hashtag, on a page of their own
            pageStack.push(Qt.resolvedUrl("HashtagPage.qml"), { "tag": parsed.tag })
            break

        case "profile":
            // Search for profile with full acct
            tlSearch.search = "@" + parsed.acct
            showFeed("search")
            break

        case "status":
            // Resolve status URL via search API and open in ConversationPage
            resolveStatusUrl(href,false)
            break

        default:
            // Unknown URL - open externally
            Qt.openUrlExternally(href)
        }
    }
    // Resolve a status URL and open it in ConversationPage
    function resolveStatusUrl(url,encoded) {
        if ( ! encoded) url = encodeURIComponent(url)
        if (debug) console.log("Resolving status URL: " + url)
        worker.sendMessage({
            action: "v2/search",
            mode: "resolveUrl",
            params: [
                { name: "q", data: url },
                { name: "resolve", data: "true" },
                { name: "type", data: "statuses" },
                { name: "limit", data: "1" }
            ],
            conf: Logic.conf,
            originalUrl: url
        })
    }

    WorkerScript {
        id: worker
        source: "../lib/Worker.js"
        onMessage: {
            if (debug) console.log(JSON.stringify(messageObject))
            if (messageObject.action === "accounts/verify_credentials") {
                Logic.getActiveAccount().userInfo = messageObject.data
                Logic.getActiveAccount().userInfo.account_acct += "@" + (Logic.getActiveAccount()['instance'].split("//")[1])
                // Only valid on the account's own server, so kept apart from userInfo
                Logic.getActiveAccount().accountId = messageObject.data.account_id
                delete Logic.getActiveAccount().userInfo.account_id
            }
            // Handle URL resolution results
            else if (messageObject.action === "v2/search" && messageObject.mode === "resolveUrl") {
                if (messageObject.statuses && messageObject.statuses.length > 0) {
                    var status = messageObject.statuses[0]
                    if (debug) console.log("Resolved status: " + status.status_id)
                    // Open in ConversationPage
                    var m = Qt.createQmlObject('import QtQuick 2.0; ListModel { dynamicRoles:true }', Qt.application, 'InternalQmlObject')
                    pageStack.push(Qt.resolvedUrl("ConversationPage.qml"), {
                        headerTitle: qsTr("Conversation"),
                        "status_id": status.status_id,
                        "status_url": status.status_url,
                        "status_uri": status.status_uri,
                        mdl: m,
                        type: "reply"
                    })
                } else {
                    // Status not found - open URL externally
                    if (debug) console.log("Status not found, opening externally: " + messageObject.originalUrl)
                    Qt.openUrlExternally(messageObject.originalUrl)
                }
            }
        }

        function verifyCredentials() {
            sendMessage({action: "accounts/verify_credentials", conf: Logic.conf})
        }

        Component.onCompleted: verifyCredentials()
    }

    Component.onCompleted: {
        //console.log("aaa")
    }
}

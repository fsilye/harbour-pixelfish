import QtQuick 2.2
import Sailfish.Silica 1.0
import "../lib/API.js" as Logic
import "./components/"

// Starter Kits: lists of people to follow that others have put together
// (Pixelfed 0.16 and newer). Opened from the pulley menu of Discover.
// Three lists: the most followed (GET /api/v1.2/starter-kits?sort=popular),
// the newest (sort=new), and the user's own
// (GET /api/v1.2/accounts/:id/starter-kits). Servers without Starter Kits
// answer 404 to /api/v1.2/starter-kits/explore, and the page says so.
Page {
    id: kitsPage

    allowedOrientations: Orientation.All

    // checking, ready, missing (the server has no Starter Kits),
    // off (turned off on the server) or error
    property string serverState: "checking"

    // 0 popular, 1 new, 2 the user's own
    property int tab: 0
    readonly property var sorts: ["popular", "new", "mine"]

    property bool loading: false
    property var nextOffset: 0
    property string myId: ""
    property string myAcct: ""

    // Answers to an older request (another tab chosen meanwhile) are left out
    property int loadToken: 0

    ListModel { id: kitsModel }

    // A row of the list from a kit as the server sends it
    function kitRow(k, ownerAcct) {
        var hide = k.sensitive === true || k.sensitive_by_staff === true
        var covers = []
        var list = k.covers || []
        for (var i = 0; !hide && i < list.length && covers.length < 3; i++) {
            if (!list[i] || list[i].sensitive) continue
            var u = list[i].preview_url || list[i].url
            if (u) covers.push(String(u))
        }
        var faces = []
        var f = k.faces || []
        for (var j = 0; j < f.length && faces.length < 4; j++)
            if (f[j] && f[j].avatar) faces.push(String(f[j].avatar))
        return {
            "kitId": String(k.id),
            "name": k.name || "",
            "acct": k.account && k.account.acct ? String(k.account.acct) : (ownerAcct || ""),
            "itemCount": k.item_count || 0,
            "covers": covers.join("\n"),
            "faces": faces.join("\n"),
            "sensitive": hide
        }
    }

    function checkServer() {
        serverState = "checking"
        Logic.api.get("v1.2/starter-kits/explore", [], function(data) {
            if (data && data.enabled === false) {
                serverState = "off"
                return
            }
            serverState = "ready"
            reload()
        }, function(status) {
            serverState = status === 404 || status === 405 ? "missing" : "error"
        })
    }

    function reload() {
        kitsModel.clear()
        loadToken++
        nextOffset = 0
        loading = false
        load()
    }

    function load() {
        if (serverState !== "ready" || loading || nextOffset === null) return
        var token = loadToken
        loading = true
        if (tab === 2) {
            loadMine(token)
            return
        }
        Logic.api.get("v1.2/starter-kits", [
                          { "name": "sort", "data": sorts[tab] },
                          { "name": "offset", "data": nextOffset },
                          { "name": "limit", "data": 20 }
                      ], function(data) {
            if (token !== loadToken) return
            loading = false
            var list = data && data.data ? data.data : []
            for (var i = 0; i < list.length; i++) if (list[i] && list[i].id) kitsModel.append(kitRow(list[i]))
            var next = data && data.meta ? data.meta.next_offset : null
            nextOffset = (next === null || typeof next === "undefined" || list.length === 0) ? null : next
        }, function() {
            if (token !== loadToken) return
            loading = false
            nextOffset = null
        })
    }

    // The user's own kits: all at once
    function loadMine(token) {
        function fetch() {
            Logic.api.get("v1.2/accounts/" + myId + "/starter-kits", [], function(data) {
                if (token !== loadToken) return
                loading = false
                nextOffset = null
                var list = data && data.data ? data.data : []
                for (var i = 0; i < list.length; i++) if (list[i] && list[i].id) kitsModel.append(kitRow(list[i], myAcct))
            }, function() {
                if (token !== loadToken) return
                loading = false
                nextOffset = null
            })
        }
        if (myId !== "") { fetch(); return }
        Logic.api.get("accounts/verify_credentials", [], function(me) {
            if (token !== loadToken) return
            if (me && me.id) {
                myId = String(me.id)
                myAcct = String(me.acct || me.username || "")
                fetch()
            } else {
                loading = false
                nextOffset = null
            }
        }, function() {
            if (token !== loadToken) return
            loading = false
            nextOffset = null
        })
    }

    function openKit(index) {
        var k = kitsModel.get(index)
        pageStack.push(Qt.resolvedUrl("StarterKitPage.qml"), {
                           "kitId": k.kitId,
                           "kitName": k.name,
                           "itemCount": k.itemCount,
                           "covers": k.covers === "" ? [] : k.covers.split("\n"),
                           "faces": k.faces === "" ? [] : k.faces.split("\n")
                       })
    }

    function instanceUrl() {
        return String(Logic.api.getConfig("instance") || "").replace(/\/+$/, "")
    }

    Component.onCompleted: checkServer()

    SilicaGridView {
        id: grid
        anchors.fill: parent
        model: kitsModel
        readonly property int columns: kitsPage.isPortrait ? 1 : 2
        cellWidth: Math.floor(width / columns)
        cellHeight: (cellWidth - 2 * Theme.horizontalPageMargin) / 3 + Theme.paddingMedium
                    + Theme.fontSizeMedium * 1.3 + Theme.fontSizeExtraSmall * 1.4 + Theme.paddingLarge * 2

        PullDownMenu {
            MenuItem {
                visible: kitsPage.serverState === "ready" || kitsPage.serverState === "off"
                //: Pulley menu of Starter Kits: the server's own page, where kits are made
                text: qsTr("Open in browser")
                onClicked: Qt.openUrlExternally(kitsPage.instanceUrl() + "/kits")
            }
            MenuItem {
                //: Pulley menu of Starter Kits
                text: qsTr("Reload")
                onClicked: kitsPage.serverState === "ready" ? kitsPage.reload() : kitsPage.checkServer()
            }
        }

        header: Column {
            width: grid.width
            PageHeader {
                //: The name of Pixelfed's lists of people to follow
                title: qsTr("Starter Kits")
            }

            // Popular, New, Mine
            Row {
                width: parent.width
                visible: kitsPage.serverState === "ready"
                Repeater {
                    //: Starter Kits: the most followed, the newest, the user's own
                    model: [qsTr("Popular"), qsTr("New"), qsTr("Mine")]
                    BackgroundItem {
                        width: grid.width / 3
                        height: Theme.itemSizeSmall
                        onClicked: if (kitsPage.tab !== index) { kitsPage.tab = index; kitsPage.reload() }
                        Label {
                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, parent.width - Theme.paddingSmall)
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: Theme.fontSizeTiny
                            text: modelData
                            font.pixelSize: Theme.fontSizeSmall
                            color: index === kitsPage.tab || parent.down ? Theme.highlightColor : Theme.primaryColor
                        }
                        Rectangle {
                            visible: index === kitsPage.tab
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: Math.max(2, Math.round(Theme.paddingSmall / 2))
                            color: Theme.highlightColor
                        }
                    }
                }
            }
            Item { width: 1; height: Theme.paddingMedium }
        }

        delegate: BackgroundItem {
            id: card
            width: grid.cellWidth
            height: grid.cellHeight
            onClicked: kitsPage.openKit(index)

            KitCover {
                id: kitCover
                x: Theme.horizontalPageMargin
                y: Theme.paddingMedium
                width: parent.width - 2 * Theme.horizontalPageMargin
                covers: model.covers === "" ? [] : model.covers.split("\n")
                faces: model.faces === "" ? [] : model.faces.split("\n")
                dimmed: card.highlighted
            }
            Label {
                id: kitName
                anchors { top: kitCover.bottom; topMargin: Theme.paddingSmall; left: kitCover.left; right: kitCover.right }
                text: model.name
                font.bold: true
                truncationMode: TruncationMode.Fade
                color: card.highlighted ? Theme.highlightColor : Theme.primaryColor
            }
            Label {
                anchors { top: kitName.bottom; left: kitCover.left; right: kitCover.right }
                text: (model.acct !== "" ? "@" + model.acct + " · " : "")
                      //: The number of people in a Starter Kit
                      + qsTr("%n people", "", model.itemCount)
                      //: A Starter Kit marked as sensitive: its photos are not shown
                      + (model.sensitive ? " · " + qsTr("Sensitive") : "")
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryHighlightColor
                truncationMode: TruncationMode.Fade
            }
        }

        // The next kits near the end
        onContentYChanged: {
            if (kitsPage.nextOffset !== null && !kitsPage.loading && contentHeight > 0
                    && contentY + height > contentHeight - cellHeight * 2)
                kitsPage.load()
        }

        footer: Item {
            width: grid.width
            height: kitsPage.loading || kitsPage.serverState === "checking" ? Theme.itemSizeMedium : Theme.paddingLarge
            BusyIndicator {
                anchors.centerIn: parent
                size: BusyIndicatorSize.Small
                running: kitsPage.loading || kitsPage.serverState === "checking"
            }
        }

        ViewPlaceholder {
            enabled: kitsPage.serverState === "missing" || kitsPage.serverState === "off"
                     || kitsPage.serverState === "error"
                     || (kitsPage.serverState === "ready" && kitsModel.count === 0 && !kitsPage.loading)
            text: kitsPage.serverState === "missing"
                  //: The server is too old for Starter Kits
                  ? qsTr("Your server does not have Starter Kits yet")
                  : kitsPage.serverState === "off"
                    //: The server has Starter Kits turned off
                    ? qsTr("Starter Kits are turned off on your server")
                    : kitsPage.serverState === "error"
                      //: Starter Kits could not be fetched
                      ? qsTr("Could not load Starter Kits")
                      : kitsPage.tab === 2
                        //: The user has made no Starter Kits
                        ? qsTr("You have no Starter Kits")
                        //: The server sent no Starter Kits
                        : qsTr("No Starter Kits to show")
            hintText: kitsPage.serverState === "missing"
                      //: Starter Kits came with Pixelfed 0.16
                      ? qsTr("Starter Kits came with Pixelfed 0.16")
                      : kitsPage.serverState === "ready" && kitsPage.tab === 2
                        //: Where to make a Starter Kit, for now
                        ? qsTr("Make one on the server's web page: pull down and choose Open in browser")
                        : kitsPage.serverState === "error" ? qsTr("Pull down to try again") : ""
        }

        VerticalScrollDecorator {}
    }
}

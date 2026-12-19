/*
  Copyright (C) 2013 Jolla Ltd.
  Contact: Thomas Perl <thomas.perl@jollamobile.com>
  All rights reserved.

  You may use this file under the terms of BSD license as follows:

  Redistribution and use in source and binary forms, with or without
  modification, are permitted provided that the following conditions are met:
    * Redistributions of source code must retain the above copyright
      notice, this list of conditions and the following disclaimer.
    * Redistributions in binary form must reproduce the above copyright
      notice, this list of conditions and the following disclaimer in the
      documentation and/or other materials provided with the distribution.
    * Neither the name of the Jolla Ltd nor the
      names of its contributors may be used to endorse or promote products
      derived from this software without specific prior written permission.

  THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
  ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
  WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
  DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDERS OR CONTRIBUTORS BE LIABLE FOR
  ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
  (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
  LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
  ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
  (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
  SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
*/

import QtQuick 2.0
import Sailfish.Silica 1.0
import Nemo.DBus 2.0
import "pages"
import "./lib/API.js" as Logic

ApplicationWindow {
    id: appWindow
    allowedOrientations: defaultAllowedOrientations
    cover: Qt.resolvedUrl("cover/CoverPage.qml")
    property bool debug: false
    // Global font scale property - reactive, updates UI immediately
    // Global quick scroll setting - reactive
    property bool quickScrollEnabled: true
    // Global quick scroll setting - reactive
    property bool conMen: false
    // Global notify setting - reactive
    property bool notify: false
    // Global notificationIds
    property var notificationIds: []

    // New notifications since the user last looked: the fish on the cover
    // is in colour. Seen: the newest notification id the user has seen, per
    // account, in conf.notificationSeen
    property bool newNotifications: false
    // A hashtag was followed or unfollowed: the Hashtags tab reloads
    signal followedTagsChanged()
    // A collection was changed, deleted or got a post: the Collections tab reloads
    signal collectionsChanged()
    // A story was posted, seen or deleted: the Stories tab reloads
    signal storiesChanged()

    // Makes a collection with the posts chosen (Pixelfed, POST /api/v1.2/
    // collections), then opens it. On failure the dialog comes back with what
    // was filled in and why; a server without this API (404, 405) gets a
    // button to its web page. fields: title, description, visibility,
    // status_ids (strings: the ids are too long for numbers)
    function createCollection(fields) {
        var body = { "title": fields.title, "description": fields.description, "visibility": fields.visibility }
        if (fields.status_ids && fields.status_ids.length) body.status_ids = fields.status_ids
        Logic.api.post("v1.2/collections", body, function(c) {
            collectionsChanged()
            if (!c || !c.id) return
            pushWhenIdle(Qt.resolvedUrl("pages/CollectionPage.qml"), {
                             "collectionId": String(c.id),
                             "collectionTitle": c.title || fields.title,
                             "collectionDescription": c.description || "",
                             "visibility": c.visibility || fields.visibility,
                             "postCount": c.post_count || 0,
                             "collectionUrl": c.url || "",
                             "username": c.account && c.account.acct ? c.account.acct : "",
                             "isOwner": true
                         })
        }, function(status, answer) {
            var reason = ""
            try {
                var a = JSON.parse(answer)
                reason = a.error || a.message || ""
            } catch (e) {}
            var tooOld = status === 404 || status === 405
            pushWhenIdle(Qt.resolvedUrl("pages/NewCollectionDialog.qml"), {
                             "collectionTitle": fields.title,
                             "collectionDescription": fields.description,
                             "visibility": fields.visibility,
                             "chosen": fields.status_ids || [],
                             "serverTooOld": tooOld,
                             "errorText": tooOld
                                          //: The server is too old to make collections from the app
                                          ? qsTr("Your server cannot make collections from apps yet. Use its web page instead.")
                                          //: Making a collection failed; %1 is the server's reason, may be empty
                                          : qsTr("The collection could not be made. %1").arg(reason)
                         })
        })
    }

    // Pushes a page once the page stack is not moving, e.g. after a dialog closed
    function pushWhenIdle(url, props) {
        pendingPush = { "url": url, "props": props }
        pushTimer.restart()
    }
    property var pendingPush: null
    Timer {
        id: pushTimer
        interval: 100
        repeat: true
        onTriggered: {
            if (pageStack.busy || !appWindow.pendingPush) return
            stop()
            var p = appWindow.pendingPush
            appWindow.pendingPush = null
            pageStack.push(p.url, p.props)
        }
    }

    // The user's server, for its web pages (e.g. a new collection)
    function serverUrl(path) {
        var a = Logic.getActiveAccount()
        var base = String(a.instance || "")
        if (base !== "" && base.indexOf("http") !== 0) base = "https://" + base
        return base.replace(/\/$/, "") + path
    }

    // The app was in the background: a tap on the cover brings it back
    property bool wasInBackground: false

    function notificationsKey() {
        var a = Logic.getActiveAccount()
        return (a.instance || "") + "/" + Logic.conf.activeAccount
    }

    // Ids are numbers as text, too long for a number
    function idNewer(a, b) {
        a = String(a); b = String(b)
        if (a.length !== b.length) return a.length > b.length
        return a > b
    }

    function newestNotificationId() {
        var m = Logic.modelTLnotifications
        var newest = ""
        for (var i = 0; i < m.count; i++) {
            var id = m.get(i).id
            if (id && (newest === "" || idNewer(id, newest))) newest = String(id)
        }
        return newest
    }

    function updateNewNotifications() {
        if (!Logic.conf) return
        var newest = newestNotificationId()
        if (newest === "") { newNotifications = false; return }
        if (!Logic.conf.notificationSeen) Logic.conf.notificationSeen = {}
        var seen = Logic.conf.notificationSeen[notificationsKey()]
        // The first time: what is there already is not new
        if (typeof seen === "undefined") {
            Logic.conf.notificationSeen[notificationsKey()] = newest
            seen = newest
        }
        newNotifications = idNewer(newest, seen)
    }

    function markNotificationsSeen() {
        var newest = newestNotificationId()
        if (newest === "" || !Logic.conf) return
        if (!Logic.conf.notificationSeen) Logic.conf.notificationSeen = {}
        Logic.conf.notificationSeen[notificationsKey()] = newest
        newNotifications = false
    }

    Connections {
        target: Logic.modelTLnotifications
        onCountChanged: appWindow.updateNewNotifications()
    }

    // Back from the background: to Notifications when the fish was in
    // colour, else to Home. A post being written stays open
    onApplicationActiveChanged: {
        if (!applicationActive) {
            wasInBackground = true
            return
        }
        if (!wasInBackground) return
        wasInBackground = false
        var main = pageStack.find(function(page) { return page.isFirstPage === true })
        if (!main) return
        if (pageStack.find(function(page) { return page.composer === true })) return
        var target = newNotifications && main.shownFeeds.indexOf("notifications") !== -1
                ? "notifications" : "home"
        if (pageStack.currentPage !== main) pageStack.pop(main, PageStackAction.Immediate)
        main.showFeed(target)
        main.checkNotificationsSeen()
    }

    // Emoji as Twemoji pictures: turned on in Settings, and installed
    property bool twemojiWanted: false
    readonly property bool twemoji: twemojiWanted && TwemojiManager.installed

    // Instance max characters - fetched from server, default to 500
    property int instanceMaxChars: 500
    // The most photos in one post on the user's server (Pixelfed's album length)
    property int instanceMaxMedia: 4

    // For requests that must finish after the page that made them is closed
    // (e.g. saving list changes when leaving the page)
    function sendInBackground(msg) {
        worker.sendMessage(msg)
    }

    WorkerScript {
        id: worker
        source: "./lib/Worker.js"
        onMessage: {

            if (debug) console.log(JSON.stringify(messageObject))

            if (messageObject.action === "v2/search" && messageObject.mode === "resolveUrl") {
                if (messageObject.statuses && messageObject.statuses.length > 0) {
                    var status = messageObject.statuses[0]
                    if (debug) console.log("Resolved status: " + status.status_id)
                    // Open in ConversationPage
                    var m = Qt.createQmlObject('import QtQuick 2.0; ListModel { dynamicRoles:true }', Qt.application, 'InternalQmlObject')
                    pageStack.push(Qt.resolvedUrl("./pages/ConversationPage.qml"), {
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
    }
    Component.onCompleted: {
        var obj = {}
        Logic.mediator.installTo(obj)
        obj.subscribe('confLoaded', function() {
            //console.log('confLoaded');
            //console.log(JSON.stringify(Logic.conf))
            if (!Logic.conf['notificationLastID'])
                Logic.conf['notificationLastID'] = 0
            if (!Logic.conf['accounts'])
                Logic.conf['accounts'] = []
            // The text follows the size in the phone's settings (Display >
            // Text size); the app's own font size is gone
            delete Logic.conf['fontScale']
            // Photos always show: the setting to hide them is gone
            delete Logic.conf['loadImages']
            appWindow.twemojiWanted = Logic.conf['twemoji'] === true
            if (typeof Logic.conf['quickScroll'] !== "undefined")
                appWindow.quickScrollEnabled = Logic.conf['quickScroll']
            if (typeof Logic.conf['notify'] !== "undefined")
                appWindow.notify = Logic.conf['notify']
            if (typeof Logic.conf['conMen'] !== "undefined")
                appWindow.notify = Logic.conf['conMen']

            var oldAccountParameters = ['api_user_token', 'instance', 'login']
            if (oldAccountParameters.every(function(el) { return el in Logic.conf })) {
                if (!('type' in Logic.conf))
                    Logic.conf.type = 0
                oldAccountParameters.push('type')

                var account = {}
                oldAccountParameters.forEach(function(el) {
                    account[el] = Logic.conf[el]
                    Logic.conf[el] = null
                })
                Logic.conf.accounts.push(account)
                Logic.conf.activeAccount = Logic.conf.accounts.length - 1
            }

            var currentAccount = Logic.getActiveAccount()
            // Logged in before the welcome page came (1.13): not shown to them
            if (typeof Logic.conf['welcomeShown'] === "undefined" && currentAccount && currentAccount.login)
                Logic.conf['welcomeShown'] = true

            if (currentAccount.instance) {
                Logic.api = Logic.mastodonAPI({
                                                  "instance": currentAccount.instance,
                                                  "api_user_token": ""
                                              })
            }

            if (currentAccount.login) {
                //Logic.conf['notificationLastID'] = 0
                Logic.api.setConfig('api_user_token', currentAccount['api_user_token'])
                pageStack.push(Qt.resolvedUrl("./pages/MainPage.qml"))
            } else {
                pageStack.clear() // FIXME: is this really needed?
                pageStack.push(Qt.resolvedUrl("./pages/LoginPage.qml"))
            }
        })
        Logic.init()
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
    function openUrl(u) {
        console.log("openUrl called via DBus:" + u)
        // Use the URL parser to detect Mastodon resource types
        var url = u.toString()
        var username
        var searchUrl = url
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
        //activate()
    }

    Component.onDestruction: {
        //Logic.conf.notificationLastID = 0;
        Logic.saveData()
    }

}

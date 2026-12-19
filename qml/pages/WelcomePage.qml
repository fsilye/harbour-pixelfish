import QtQuick 2.0
import Sailfish.Silica 1.0
import "components"
import "../lib/API.js" as Logic

// Shown once, after the first login: who made PixelFish, and accounts to follow
Page {
    id: welcomePage

    allowedOrientations: Orientation.All

    // The host of the user's own server, e.g. "fosstodon.org"
    readonly property string ownHost: {
        var instance = Logic.api ? Logic.api.getConfig("instance") : ""
        return String(instance || "").split("//").pop().split("/")[0].toLowerCase()
    }
    // The domain in the server's handles, e.g. "babb.no" for a server on
    // mastodon.babb.no. Often the same as ownHost
    property string ownDomain: ""
    // The user's own account, which has no follow button
    property string myId: ""

    // acct is "name" for accounts on the user's own server
    function sameAccount(acct, handle) {
        acct = String(acct || "").toLowerCase()
        handle = String(handle || "").toLowerCase()
        if (acct.indexOf("@") !== -1) return acct === handle
        return handle === acct + "@" + ownHost || (ownDomain !== "" && handle === acct + "@" + ownDomain)
    }

    // The handle domain of the user's server, then the accounts
    function loadDomain(done) {
        Logic.api.get("v2/instance", [], function(data) {
            if (data && data.domain) ownDomain = String(data.domain).toLowerCase()
            done()
        }, function() {
            // Servers without v2 (e.g. older Mastodon, Pleroma)
            Logic.api.get("instance", [], function(data) {
                if (data && data.uri) ownDomain = String(data.uri).split("//").pop().split("/")[0].toLowerCase()
                done()
            }, done)
        })
    }

    function addPeople(mdl, people) {
        people.forEach(function(p) {
            mdl.append({ handle: p[0], displayName: p[1], acct: p[0], accountId: "", avatar: "", header: "",
                         note: "", url: "", locked: false, bot: false, followers: 0, following: 0,
                         statuses: 0, state: "loading", busy: false })
        })
    }

    // The account as the user's server knows it, by its handle
    function findAccount(mdl, index) {
        var handle = mdl.get(index).handle
        Logic.api.get("v2/search", [
                          { name: "q", data: encodeURIComponent("@" + handle) },
                          { name: "resolve", data: "true" },
                          { name: "type", data: "accounts" },
                          { name: "limit", data: "5" }
                      ], function(data) {
            var found = null
            var accounts = data && data.accounts ? data.accounts : []
            for (var i = 0; i < accounts.length && !found; i++)
                if (sameAccount(accounts[i].acct, handle)) found = accounts[i]
            if (!found) {
                mdl.setProperty(index, "state", "missing")
                return
            }
            mdl.set(index, {
                accountId: String(found.id),
                displayName: found.display_name || found.username,
                acct: found.acct,
                avatar: found.avatar || "",
                header: found.header || "",
                note: found.note || "",
                url: found.url || "",
                locked: found.locked === true,
                bot: found.bot === true,
                followers: found.followers_count || 0,
                following: found.following_count || 0,
                statuses: found.statuses_count || 0,
                state: "loaded"
            })
            loadRelationship(mdl, index)
        }, function() {
            mdl.setProperty(index, "state", "missing")
        })
    }

    function loadRelationship(mdl, index) {
        Logic.api.get("accounts/relationships", [{ name: "id[]", data: mdl.get(index).accountId }], function(data) {
            var r = data && data.length ? data[0] : null
            if (r) mdl.setProperty(index, "state", followState(r))
        })
    }

    function followState(r) {
        return r && r.following ? "following" : (r && r.requested ? "requested" : "loaded")
    }

    function isMe(accountId) {
        return !!(accountId && myId && accountId === myId)
    }

    function toggleFollow(mdl, index) {
        var row = mdl.get(index)
        var unfollow = row.state === "following" || row.state === "requested"
        mdl.setProperty(index, "busy", true)
        Logic.api.post("accounts/" + row.accountId + (unfollow ? "/unfollow" : "/follow"), {}, function(r) {
            mdl.setProperty(index, "busy", false)
            mdl.setProperty(index, "state", followState(r))
        }, function() {
            mdl.setProperty(index, "busy", false)
            banner.showText(qsTr("Could not follow %1").arg("@" + row.handle))
        })
    }

    function openProfile(mdl, index) {
        var row = mdl.get(index)
        if (row.state === "missing" || row.state === "loading") return
        pageStack.push(Qt.resolvedUrl("ProfilePage.qml"), {
                           "display_name": row.displayName,
                           "username": row.acct,
                           "user_id": row.accountId,
                           "profileImage": row.avatar,
                           "profileBackground": row.header,
                           "note": row.note,
                           "url": row.url,
                           "followers_count": row.followers,
                           "following_count": row.following,
                           "statuses_count": row.statuses,
                           "locked": row.locked,
                           "bot": row.bot
                       })
    }

    ListModel { id: developers }
    ListModel { id: tooterPeople }
    ListModel { id: others }

    Component.onCompleted: {
        addPeople(developers, [["frankps@babb.no", "frankps"]])
        addPeople(tooterPeople, [["poetaster@mastodon.gamedev.place", "poetaster"],
                                 ["molan@fosstodon.org", "molan"]])
        addPeople(others, [["pixelfed@pixelfed.social", "Pixelfed"],
                           ["jolla@techhub.social", "Jolla"]])
        if (!Logic.api) return
        Logic.api.get("accounts/verify_credentials", [], function(me) {
            if (me && me.id) myId = String(me.id)
        })
        loadDomain(function() {
            for (var i = 0; i < developers.count; i++) findAccount(developers, i)
            for (var t = 0; t < tooterPeople.count; t++) findAccount(tooterPeople, t)
            for (var j = 0; j < others.count; j++) findAccount(others, j)
        })
    }

    // The elephant of the cover, in the bottom right corner
    Image {
        source: "../images/pixelfish-cover.svg"
        width: Math.min(parent.width, parent.height) * 0.6
        height: width * 220 / 244
        sourceSize.width: width
        sourceSize.height: height
        opacity: 0.4
        anchors {
            right: parent.right
            bottom: parent.bottom
        }
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        Column {
            id: column
            width: parent.width
            spacing: Theme.paddingMedium

            Item { width: 1; height: Theme.paddingLarge }

            Row {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                spacing: Theme.paddingLarge

                Image {
                    id: appIcon
                    source: "../images/harbour-pixelfish.svg"
                    width: Theme.iconSizeLarge
                    height: width
                    sourceSize.width: width
                    sourceSize.height: height
                    anchors.verticalCenter: parent.verticalCenter
                }

                Label {
                    width: parent.width - appIcon.width - parent.spacing
                    text: qsTr("Welcome to Pixelfed and the Fediverse")
                    color: Theme.highlightColor
                    font.pixelSize: Theme.fontSizeLarge
                    font.family: Theme.fontFamilyHeading
                    wrapMode: Text.Wrap
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                text: qsTr("Thank you for choosing PixelFish.")
                wrapMode: Text.Wrap
            }

            SectionHeader { text: qsTr("PixelFish is developed by") }

            Repeater {
                model: developers
                delegate: PersonRow {
                    me: isMe(model.accountId)
                    onProfileClicked: openProfile(developers, index)
                    onFollowClicked: toggleFollow(developers, index)
                }
            }

            SectionHeader { text: qsTr("Built on Tooter by") }

            Repeater {
                model: tooterPeople
                delegate: PersonRow {
                    me: isMe(model.accountId)
                    onProfileClicked: openProfile(tooterPeople, index)
                    onFollowClicked: toggleFollow(tooterPeople, index)
                }
            }

            SectionHeader { text: qsTr("Follow also") }

            Repeater {
                model: others
                delegate: PersonRow {
                    me: isMe(model.accountId)
                    onProfileClicked: openProfile(others, index)
                    onFollowClicked: toggleFollow(others, index)
                }
            }

            Item { width: 1; height: Theme.paddingLarge }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                preferredWidth: Theme.buttonWidthLarge
                text: qsTr("Get started")
                onClicked: pageStack.pop()
            }
        }

        VerticalScrollDecorator {}
    }

    InfoBanner {
        id: banner
    }
}

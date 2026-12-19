import QtQuick 2.0
import Sailfish.Silica 1.0
import "../lib/API.js" as Logic
import "./components/"

// The accounts that follow an account (kind "followers"), or that it
// follows (kind "following"). More come near the end of the list: the
// server's Link header says where the next page starts.
Page {
    id: accountsPage

    property string userId: ""
    property string kind: "followers"
    property string acct: ""

    property bool loading: false
    property bool failed: false
    property bool atEnd: false
    // The query of the next page, as the server gave it ("max_id=..."), or
    // a page number for a server that sends no Link header
    property string nextQuery: ""
    property int page: 1
    property var seen: ({})

    allowedOrientations: Orientation.All

    ListModel { id: accounts }

    function nextFromLink(link) {
        if (!link) return ""
        var parts = String(link).split(",")
        for (var i = 0; i < parts.length; i++) {
            if (parts[i].indexOf('rel="next"') === -1) continue
            var m = parts[i].match(/<([^>]+)>/)
            if (m && m[1].indexOf("?") !== -1) return m[1].split("?")[1]
        }
        return ""
    }

    function load() {
        if (loading || atEnd || userId === "") return
        loading = true
        var params = [{ "name": "limit", "data": 40 }]
        if (nextQuery !== "") params.push(nextQuery)
        else if (page > 1) params.push({ "name": "page", "data": page })
        Logic.api.get("accounts/" + userId + "/" + kind, params, function(data, status, link) {
            loading = false
            var added = 0
            for (var i = 0; Array.isArray(data) && i < data.length; i++) {
                var a = data[i]
                if (!a || !a.id || seen[a.id]) continue
                seen[a.id] = true
                accounts.append({
                                    "account_id": String(a.id),
                                    "account_acct": a.acct || a.username || "",
                                    "account_username": a.username || a.acct || "",
                                    "account_display_name": a.display_name || "",
                                    "account_avatar": a.avatar || "",
                                    "account_header": a.header || "",
                                    "account_note": a.note || "",
                                    "account_url": a.url || "",
                                    "account_followers_count": a.followers_count || 0,
                                    "account_following_count": a.following_count || 0,
                                    "account_statuses_count": a.statuses_count || 0,
                                    "account_locked": a.locked === true,
                                    "account_bot": a.bot === true,
                                    "account_group": a.group === true
                                })
                added++
            }
            var next = nextFromLink(link)
            if (next !== "") {
                atEnd = next === nextQuery
                nextQuery = next
            } else if (nextQuery === "" && added > 0) {
                page++
            } else {
                atEnd = true
            }
            if (added === 0) atEnd = true
        }, function() {
            loading = false
            failed = accounts.count === 0
            atEnd = true
        })
    }

    Component.onCompleted: load()

    SilicaListView {
        id: list
        anchors.fill: parent
        model: accounts

        header: PageHeader {
            title: kind === "followers"
                   //: The heading of the list of the accounts that follow someone
                   ? qsTr("Followers")
                   //: The heading of the list of the accounts someone follows
                   : qsTr("Following")
            description: acct !== "" ? "@" + acct : ""
        }

        delegate: ItemUser {
            onClicked: pageStack.push(Qt.resolvedUrl("ProfilePage.qml"), {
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

        // The next page near the end
        onContentYChanged: {
            if (!atEnd && !loading && contentHeight > 0
                    && contentY + height > contentHeight - Theme.itemSizeMedium * 6)
                accountsPage.load()
        }

        footer: Item {
            width: list.width
            height: loading ? Theme.itemSizeMedium : Theme.paddingLarge
            BusyIndicator {
                anchors.centerIn: parent
                size: BusyIndicatorSize.Small
                running: loading && accounts.count > 0
            }
        }

        BusyIndicator {
            anchors.centerIn: parent
            size: BusyIndicatorSize.Large
            running: loading && accounts.count === 0
        }

        ViewPlaceholder {
            enabled: !loading && accounts.count === 0
            text: failed
                  //: The list of followers or followed accounts could not be fetched
                  ? qsTr("The list could not be shown")
                  : (kind === "followers"
                     //: An account that no one follows
                     ? qsTr("No followers yet")
                     //: An account that follows no one
                     : qsTr("Follows no one yet"))
        }

        VerticalScrollDecorator {}
    }
}

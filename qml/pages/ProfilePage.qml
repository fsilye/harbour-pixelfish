import QtQuick 2.0
import Sailfish.Silica 1.0
import QtGraphicalEffects 1.0
import "../lib/API.js" as Logic
import "./components/"


Page {
    id: profilePage

    property ListModel tweets
    property string display_name: ""
    property string username: ""
    property string profileImage: ""
    property string profileBackground: ""
    property string note: ""
    property string url: ""
    property string user_id: ""
    property int statuses_count
    property int following_count
    property int followers_count
    property bool locked: false
    property bool bot: false
    property bool group: false
    property bool following: false
    property bool followed_by: false
    property bool requested: false
    property bool blocking: false
    property bool muting: false
    property bool domain_blocking: false
    property date created_at
    // The year the account was made, 0 until known
    property int created_year: 0
    property bool debug: false


    // The effective value will be restricted by ApplicationWindow.allowedOrientations
    allowedOrientations: Orientation.All
    WorkerScript {
        id: worker
        source: "../lib/Worker.js"
        onMessage: {

            if (debug) console.log(JSON.stringify(messageObject.action))

            // Some messages from the worker have no action
            if (!messageObject.action) return

            // The account was looked up by name: the action is the whole
            // request, "accounts/search?limit=1&q=..."
            if (messageObject.action.indexOf("accounts/search") === 0 && messageObject.data) {
                user_id = messageObject.data.id
                followers_count = messageObject.data.followers_count
                following_count = messageObject.data.following_count
                username = messageObject.data.acct
                display_name = messageObject.data.display_name
                profileImage = messageObject.data.avatar_static
                profileBackground = messageObject.data.header_static

                var msg = {
                    'action'    : "accounts/relationships/",
                    'params'    : [ {name: "id[]", data: user_id}],
                    'conf'      : Logic.conf
                };
                worker.sendMessage(msg);
                loadAccount()
                // The list's own first load may still be waiting, and will do it
                if (!list.initialLoadPending) list.loadData("prepend")
            }

            if(messageObject.action === "accounts/relationships/"){
                following = messageObject.data.following
                requested = messageObject.data.requested
                followed_by = messageObject.data.followed_by
                blocking = messageObject.data.blocking
                muting = messageObject.data.muting
                domain_blocking = messageObject.data.domain_blocking
            }
            switch (messageObject.key) {
            case 'followers_count':
                followers_count = messageObject.data
                break;
            case 'following_count':
                following_count = messageObject.data
                break;
            /* case 'acct':
                username = messageObject.data
                break; */
            case 'created_at':
                created_at = messageObject.data
                // From the text, so the time zone cannot move it to another year
                created_year = parseInt(String(messageObject.data).substring(0, 4), 10) || 0
                break;
            case 'statuses_count':
                statuses_count = messageObject.data
                break;
            case 'note':
                note = messageObject.data
                break;
            case 'url':
                url = messageObject.data
                break;
            case 'following':
                following = messageObject.data
                followers_count = followers_count + (following ? 1 : - 1)
                break;
            case 'muting':
                muting = messageObject.data
                break;
            case 'blocking':
                blocking = messageObject.data
                // followers_count = followers_count + (blocking ? -1 : 0)
                break;
            }
        }
    }

    // Fetch the whole account: fresh numbers, and when it was made. The
    // worker sends one message for each property, see the keys above
    function loadAccount() {
        worker.sendMessage({
            'action'    : "accounts/" + user_id,
            'conf'      : Logic.conf
        })
    }

    // A number with the separators of the phone's language, e.g. 12 345
    function formatCount(count) {
        return Number(count).toLocaleString(Qt.locale(), 'f', 0)
    }

    Component.onCompleted: {
        if (user_id) {
            loadAccount()
            worker.sendMessage({
                'action'    : "accounts/relationships/",
                'params'    : [ {name: "id[]", data: user_id} ],
                'conf'      : Logic.conf
            })

        } else {
            var user = username
            if (user.indexOf('@') == 0)
                user = user.slice(1)
            user = user.replace('@'+Logic.getActiveAccount().instance.split('//')[1], "")
            var resolve = user.indexOf('@') > -1

            if (resolve && Logic.getActiveAccount().type === 1)
                // With Pixelfed and "@" in q parameter, it returns 404 and crashes, so we disable this for now
                return

            worker.sendMessage({
                'action'    : "accounts/search?limit=1&q=" + user + '&resolve=' + resolve,
                'conf'      : Logic.conf
            })
        }
    }

    MyList {
        id: list
        header: ProfileHeader {
            id: profileHeader
            title: display_name
            description: username
            image: profileImage
            bg: profileBackground
        }
        clip: true
        mdl: ListModel {}
        // Nothing to ask for until the account is known
        type: user_id !== "" ? "accounts/" + user_id + "/statuses" : ""
        vars: {}
        conf: Logic.conf
        // Only accounts the user follows can be added to a list
        canAddToList: profilePage.following && profilePage.user_id !== ""
        listAccountId: profilePage.user_id
        listAccountName: "@" + profilePage.username
        anchors {
            top: parent.top
            bottom: profileExpander.top
            left: parent.left
            right: parent.right
        }
    }

    // ProfilePage ExpandingSection
    ExpandingSectionGroup {
        id: profileExpander
        anchors.bottom: parent.bottom

        ExpandingSection {
            id: expandingSection1
            title:
                //: If there's no good translation for "About", use "Details" (in details about profile).
                qsTr("About")
            content.sourceComponent: Column {
                spacing: Theme.paddingLarge

                // The numbers in boxes: two on each row, or all four on one
                // row in landscape, where there is little height
                Grid {
                    id: statsGrid
                    property real boxWidth: (width - (columns - 1) * spacing) / columns

                    columns: profilePage.isPortrait ? 2 : 4
                    spacing: Theme.paddingMedium
                    width: parent.width - 2 * Theme.horizontalPageMargin
                    anchors.horizontalCenter: parent.horizontalCenter

                    ProfileStat {
                        width: statsGrid.boxWidth
                        value: profilePage.formatCount(followers_count)
                        label:
                            //: Will show as: "35 Followers"
                            qsTr("Followers")
                    }

                    ProfileStat {
                        width: statsGrid.boxWidth
                        value: profilePage.formatCount(following_count)
                        label:
                            //: Will show as: "23 Following"
                            qsTr("Following")
                    }

                    ProfileStat {
                        width: statsGrid.boxWidth
                        value: profilePage.formatCount(statuses_count)
                        label:
                            //: Will show as: "115 Statuses"
                            qsTr("Statuses")
                    }

                    ProfileStat {
                        width: statsGrid.boxWidth
                        value: created_year > 0 ? created_year : "…"
                        label:
                            //: Below the year the account was made. Will show as: "2022 Joined"
                            qsTr("Joined")
                    }
                }

                Item {
                    id: txtContainer
                    width: parent.width
                    height: profilePage.isPortrait ? Math.min( txtNote.height, parent.height * 0.5 ) :  Math.min( txtNote.height, parent.height * 0.2 )
                    /*visible: {
                        if ((note.text === "") || ( note.text === "<p></p>" )) {
                            false
                        } else {
                            true
                        }
                    }*/

                    SilicaFlickable {
                        id: txtFlickable
                        contentWidth: parent.width
                        contentHeight: txtNote.height
                        anchors.fill: parent
                        clip: true

                        VerticalScrollDecorator {}

                        Label {
                            id: txtNote
                            text: Logic.emojify(note, font.pixelSize, appWindow.twemoji)
                            textFormat: Text.StyledText
                            color: Theme.secondaryHighlightColor
                            font.pixelSize: Theme.fontSizeExtraSmall
                            linkColor: Theme.secondaryColor
                            wrapMode: Text.Wrap
                            width: parent.width - ( 2 * Theme.horizontalPageMargin )
                            anchors.horizontalCenter: parent.horizontalCenter
                            onLinkActivated: {
                                var test = link.split("/")
                                if (debug) console.log(link)
                                if (debug) console.log(JSON.stringify(test))
                                if (debug) console.log(JSON.stringify(test.length))
                                if (test.length === 5 && (test[3] === "tags" || test[3] === "tag") ) {
                                    pageStack.pop(pageStack.find(function(page) {
                                        var check = page.isFirstPage === true;
                                        if (check)
                                            page.onLinkActivated(link)
                                        return check;
                                    }));
                                    send(link)
                                } else if (test.length === 4 && test[3][0] === "@" ) {
                                    pageStack.pop(pageStack.find(function(page) {
                                        var check = page.isFirstPage === true;
                                        if (check)
                                            page.onLinkActivated(link)
                                        return check;
                                    }));
                                } else {
                                    Qt.openUrlExternally(link);
                                }
                            }
                        }
                    }
                }

                Item {  // dummy item for spacing
                    height: Theme.paddingSmall
                }

                ButtonLayout {
                    id: btnLayout
                    Button {
                        id: btnMention
                        preferredWidth: Theme.buttonWidthSmall
                        text: qsTr("Mention")
                        onClicked: {
                            pageStack.push(Qt.resolvedUrl("ConversationPage.qml"), {
                                               headerTitle: qsTr("Mention"),
                                               username: "@"+username,
                                               type: "new"
                                           })
                        }
                    }

                    Button {
                        id: btnFollow
                        preferredWidth: Theme.buttonWidthSmall
                        text: (following ?
                                   //: Is a button. Keep it as short as possible.
                                   qsTr("Unfollow") : (requested ?
                                                           //: Is a button. Keep it as short as possible.
                                                           qsTr("Requested") :
                                                           //: Is a button. Keep it as short as possible.
                                                           qsTr("Follow")))
                        color: (following ? highlightColor : (requested ? palette.errorColor : palette.primaryColor))
                        onClicked: {
                            var msg = {
                                'method'    : 'POST',
                                'params'    : [],
                                'action'    : "accounts/" + user_id + (following ? '/unfollow':'/follow'),
                                'conf'      : Logic.conf
                            };
                            worker.sendMessage(msg);
                        }
                    }

                    Button {
                        id: btnMute
                        preferredWidth: Theme.buttonWidthSmall
                        text: (muting ?
                                   //: Is a button. Keep it as short as possible.
                                   qsTr("Unmute") :
                                   //: Is a button. Keep it as short as possible.
                                   qsTr("Mute"))
                        color: (muting ? palette.errorColor : palette.primaryColor)
                        onClicked: {
                            var msg = {
                                'method'    : 'POST',
                                'params'    : [],
                                'action'    : "accounts/" + user_id + (muting ? '/unmute':'/mute'),
                                'conf'      : Logic.conf
                            };
                            worker.sendMessage(msg);
                        }
                    }

                    Button {
                        id: btnBlock
                        preferredWidth: Theme.buttonWidthSmall
                        text: (blocking ?
                                   //: Is a button. Keep it as short as possible.
                                   qsTr("Unblock") :
                                   //: Is a button. Keep it as short as possible.
                                   qsTr("Block") )
                        color: (blocking ? palette.errorColor : palette.primaryColor)
                        onClicked: {
                            var msg = {
                                'method'    : 'POST',
                                'params'    : [],
                                'action'    : "accounts/" + user_id + (blocking ? '/unblock':'/block'),
                                'conf'      : Logic.conf
                            }
                            worker.sendMessage(msg)
                        }
                    }
                }

                Rectangle { // dummy item for spacing
                    height: Theme.paddingSmall
                    width: parent.width
                    opacity: 0
                }
            }
        }
    }
}

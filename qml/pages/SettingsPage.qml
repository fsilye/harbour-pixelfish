import QtQuick 2.0
import Sailfish.Silica 1.0
import "components"
import "../lib/API.js" as Logic


Page {
    id: settingsPage
    allowedOrientations: Orientation.All

    Component.onCompleted: {
        // Just so translations are not lost in case we will need them again
        qsTr("Remove Account")
        qsTr("Deauthorize this app from using your account and remove account data from phone")
    }

    SilicaFlickable {
        contentHeight: column.height + Theme.paddingLarge
        contentWidth: parent.width
        anchors.fill: parent

        PullDownMenu {
            MenuItem {
                text: qsTr("About", "About the app")
                onClicked: pageStack.push(Qt.resolvedUrl("AboutPage.qml"))
            }
        }

        VerticalScrollDecorator {}

        Column {
            id: column
            spacing: Theme.paddingMedium
            width: parent.width

            PageHeader {
                title: qsTr("Settings")
            }

            SectionHeader { text: qsTr("Options")}

            IconTextSwitch {
                text: qsTr("Quick Scroll Arrows")
                description: qsTr("Show arrows to jump to top/bottom when scrolling fast")
                icon.source: "image://theme/icon-m-page-down"
                // The same size for the Sailfish icons and the app's own SVG icons,
                // which are otherwise drawn at their own 64 points
                icon.sourceSize.width: Theme.iconSizeMedium
                icon.sourceSize.height: Theme.iconSizeMedium
                checked: typeof Logic.conf['quickScroll'] === "undefined" || Logic.conf['quickScroll']
                onClicked: {
                    Logic.conf['quickScroll'] = checked
                    appWindow.quickScrollEnabled = checked
                    Logic.saveData()
                }
            }
            IconTextSwitch {
                text: qsTr("Notification")
                description: qsTr("Show notifications and create alerts")
                icon.source: "image://theme/icon-m-browser-notifications"
                // The same size for the Sailfish icons and the app's own SVG icons,
                // which are otherwise drawn at their own 64 points
                icon.sourceSize.width: Theme.iconSizeMedium
                icon.sourceSize.height: Theme.iconSizeMedium
                checked: typeof Logic.conf['notify'] === "undefined" || Logic.conf['notify']
                onClicked: {
                    Logic.conf['notify'] = checked
                    appWindow.notify = checked
                }
            }
            IconTextSwitch {
                text: qsTr("Context Menu")
                description: qsTr("Use context menu instead of button row.")
                icon.source: "image://theme/icon-m-menu"
                // The same size for the Sailfish icons and the app's own SVG icons,
                // which are otherwise drawn at their own 64 points
                icon.sourceSize.width: Theme.iconSizeMedium
                icon.sourceSize.height: Theme.iconSizeMedium
                checked: typeof Logic.conf['conMen'] === "undefined" || Logic.conf['conMen']
                onClicked: {
                    Logic.conf['conMen'] = checked
                    console.log(Logic.conf['conMen'])
                    Logic.saveData()
                }
            }

            // Twemoji: downloaded and installed when turned on
            IconTextSwitch {
                id: twemojiSwitch
                text: qsTr("Enable emoji in PixelFish")
                description: qsTr("Downloads the Twemoji emoji icon set (about 6 MB) and installs it on the phone, so emoji look the same and show quickly, also offline.")
                icon.source: "../images/icon-m-emoji.svg"
                // The same size for the Sailfish icons and the app's own SVG icons,
                // which are otherwise drawn at their own 64 points
                icon.sourceSize.width: Theme.iconSizeMedium
                icon.sourceSize.height: Theme.iconSizeMedium
                automaticCheck: false
                checked: appWindow.twemojiWanted
                busy: TwemojiManager.busy
                onClicked: {
                    var on = !appWindow.twemojiWanted
                    appWindow.twemojiWanted = on
                    Logic.conf['twemoji'] = on
                    Logic.saveData()
                    if (!on) TwemojiManager.remove()
                    else if (!TwemojiManager.installed) TwemojiManager.install()
                }
            }

            Column {
                visible: appWindow.twemojiWanted
                width: parent.width
                spacing: Theme.paddingSmall

                ProgressBar {
                    visible: TwemojiManager.busy
                    width: parent.width
                    minimumValue: 0
                    maximumValue: 1
                    value: TwemojiManager.progress
                    label: qsTr("Downloading … %1 %").arg(Math.round(TwemojiManager.progress * 100))
                }

                Label {
                    visible: !TwemojiManager.busy
                    x: Theme.horizontalPageMargin + Theme.itemSizeExtraSmall
                    width: parent.width - x - Theme.horizontalPageMargin
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: TwemojiManager.error ? Theme.errorColor : Theme.highlightColor
                    text: TwemojiManager.installed
                          ? qsTr("Installed · Twemoji %1 · %2 MB").arg(TwemojiManager.version)
                                .arg(Math.max(1, Math.round(TwemojiManager.size / 1048576)))
                          : TwemojiManager.error
                            ? qsTr("Could not install Twemoji: %1").arg(TwemojiManager.error)
                            : qsTr("Not installed")
                }

                Button {
                    visible: !TwemojiManager.busy && !TwemojiManager.installed
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: qsTr("Try again")
                    onClicked: TwemojiManager.install()
                }
            }

            SectionHeader {
                //: Section in Settings: which feeds the bottom navigation shows
                text: qsTr("Show in Bottom Navigation")
            }

            // The feeds on the main page; Home, Notifications, Local and
            // Search are always shown
            Repeater {
                model: [
                    { "slug": "home", "name": qsTr("Home"), "icon": "image://theme/icon-m-home" },
                    { "slug": "notifications", "name": qsTr("Notifications"), "icon": "image://theme/icon-m-alarm" },
                    { "slug": "local", "name": qsTr("Local"), "icon": "image://theme/icon-m-whereami" },
                    { "slug": "federated", "name": qsTr("Federated"), "icon": "image://theme/icon-m-website" },
                    { "slug": "bookmarks", "name": qsTr("Bookmarks"), "icon": "../images/icon-m-bookmark.svg" },
                    { "slug": "hashtags", "name": qsTr("Hashtags"), "icon": "../images/icon-m-hashtag.svg" },
                    //: The tab with the user's collections of posts
                    { "slug": "collections", "name": qsTr("Collections"), "icon": "../images/icon-m-collections.svg" },
                    //: The tab with the stories of the last 24 hours
                    { "slug": "stories", "name": qsTr("Stories"), "icon": "../images/icon-m-stories.svg" },
                    { "slug": "search", "name": qsTr("Discover"), "icon": "image://theme/icon-m-search" }
                ]

                IconTextSwitch {
                    readonly property bool required: Logic.requiredFeeds.indexOf(modelData.slug) !== -1
                    text: modelData.name
                    description: required ? qsTr("Always shown") : ""
                    icon.source: modelData.icon
                    // The same size for the Sailfish icons and the app's own SVG icons,
                    // which are otherwise drawn at their own 64 points
                    icon.sourceSize.width: Theme.iconSizeMedium
                    icon.sourceSize.height: Theme.iconSizeMedium
                    // The app's own SVG icons in the same colour as the Sailfish ones
                    icon.color: Theme.primaryColor
                    enabled: !required
                    checked: Logic.feedShown(modelData.slug)
                    onClicked: {
                        Logic.setFeedShown(modelData.slug, checked)
                        var main = pageStack.find(function(page) { return page.isFirstPage === true })
                        if (main) main.applyFeeds()
                    }
                }
            }

            SectionHeader { text: qsTr("Account") }

            signal activeAccountChanged
            function setActiveAccount(index, removing) {
                if (!removing && Logic.conf.activeAccount === index) return
                Logic.setActiveAccount(index)

                if (removing)
                    accountsList.model = Logic.conf.accounts
                else activeAccountChanged()
            }

            Repeater {
                id: accountsList
                model: Logic.conf.accounts
                ItemUser {
                    id: userItem
                    property var model: modelData.userInfo
                    textHighlighted: index === Logic.conf.activeAccount

                    Connections {
                        target: column
                        onActiveAccountChanged: textHighlighted = index === Logic.conf.activeAccount
                    }

                    onClicked: column.setActiveAccount(index)

                    // Logs out: the account and its access token are removed
                    // from PixelFish, and saved at once
                    function logOut() {
                        remorseAction(qsTr("Logging out"), function() {
                            Logic.conf.accounts.splice(index, 1)
                            if (Logic.conf.accounts.length) {
                                column.setActiveAccount(0, true)
                                Logic.saveData()
                            } else {
                                Logic.conf.activeAccount = null
                                Logic.clearModels()
                                Logic.saveData()
                                pageStack.clear()
                                pageStack.push(Qt.resolvedUrl("LoginPage.qml"))
                            }
                        })
                    }

                    menu: Component {
                        ContextMenu {
                            MenuItem {
                                text: qsTr("Log out")
                                onClicked: logOut()
                            }
                        }
                    }
                }
            }

            Item {
                id: addAccount
                width: parent.width
                height: clnAddAccount.height + Theme.paddingLarge
                anchors {
                    left: parent.left
                    leftMargin: Theme.horizontalPageMargin
                    right: parent.right
                    rightMargin: Theme.paddingLarge
                }

                Column {
                    id: clnAddAccount
                    spacing: Theme.paddingMedium
                    width: parent.width
                    anchors.horizontalCenter: parent.horizontalCenter

                    Button {
                        id: btnAddAccount
                        text: qsTr("Add Account")
                        icon.source: "image://theme/icon-m-add"
                        preferredWidth: Theme.buttonWidthMedium
                        anchors.horizontalCenter: parent.horizontalCenter
                        onClicked: {
                            pageStack.push(Qt.resolvedUrl("LoginPage.qml"))
                        }

                        Timer {
                            interval: 4700
                            onTriggered: parent.busy = false
                        }
                    }

                    Label {
                        id: txtAddAccount
                        text: qsTr("Authorize this app to access your Pixelfed account")
                        font.pixelSize: Theme.fontSizeExtraSmall
                        wrapMode: Text.Wrap
                        color: Theme.highlightColor
                        width: parent.width - Theme.paddingMedium
                        anchors.horizontalCenter: parent.horizontalCenter
                    }

                    Label {
                        text: qsTr("Press and hold an account to log out.")
                        font.pixelSize: Theme.fontSizeExtraSmall
                        wrapMode: Text.Wrap
                        color: Theme.secondaryHighlightColor
                        width: parent.width - Theme.paddingMedium
                        anchors.horizontalCenter: parent.horizontalCenter
                    }
                }
            }

            // The active account on its Pixelfed server: what only the server can do
            SectionHeader {
                text: qsTr("Account on the server")
                visible: serverAccount.instance !== ""
            }

            Column {
                id: serverAccount
                width: parent.width
                spacing: Theme.paddingMedium
                visible: instance !== ""

                property string instance: String(Logic.getActiveAccount().instance || "").replace(/\/+$/, "")
                property string account: {
                    var info = Logic.getActiveAccount().userInfo
                    return info && info.account_acct ? "@" + info.account_acct : instance.split("//").pop()
                }

                Connections {
                    target: column
                    onActiveAccountChanged: {
                        serverAccount.instance = String(Logic.getActiveAccount().instance || "").replace(/\/+$/, "")
                        var info = Logic.getActiveAccount().userInfo
                        serverAccount.account = info && info.account_acct ? "@" + info.account_acct : serverAccount.instance.split("//").pop()
                    }
                }

                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    text: qsTr("Logging out removes %1 from PixelFish only. To take away PixelFish's access, or to deactivate or delete the account, use your server's settings in the web browser.").arg(serverAccount.account)
                    font.pixelSize: Theme.fontSizeExtraSmall
                    wrapMode: Text.Wrap
                    color: Theme.highlightColor
                }

                Button {
                    text: qsTr("App access")
                    preferredWidth: Theme.buttonWidthLarge
                    anchors.horizontalCenter: parent.horizontalCenter
                    onClicked: Qt.openUrlExternally(serverAccount.instance + "/settings/applications")
                }

                Button {
                    text: qsTr("Deactivate account")
                    preferredWidth: Theme.buttonWidthLarge
                    anchors.horizontalCenter: parent.horizontalCenter
                    onClicked: pageStack.push(Qt.resolvedUrl("ServerAccountDialog.qml"),
                                              { mode: "deactivate", instance: serverAccount.instance, account: serverAccount.account })
                }

                Button {
                    text: qsTr("Delete account")
                    preferredWidth: Theme.buttonWidthLarge
                    anchors.horizontalCenter: parent.horizontalCenter
                    color: Theme.errorColor
                    onClicked: pageStack.push(Qt.resolvedUrl("ServerAccountDialog.qml"),
                                              { mode: "delete", instance: serverAccount.instance, account: serverAccount.account })
                }

                Item { width: 1; height: Theme.paddingLarge }
            }
        }
    }
}

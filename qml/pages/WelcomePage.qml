import QtQuick 2.0
import Sailfish.Silica 1.0
import "components"
import "../lib/API.js" as Logic

// Shown once, after the first login: Starter Kits from the server (when it
// has them), a word for Tooter (Mastodon), and Get started.
// When the server has Starter Kits picked by its staff (Pixelfed 0.16,
// GET /api/v1.2/starter-kits/welcome), they come first, each with Follow all.
// Get started then tells the server the welcome is seen
// (POST /api/v1.2/starter-kits/welcome/seen).
Page {
    id: welcomePage

    allowedOrientations: Orientation.All

    // The Starter Kits the server's staff picked for new people
    ListModel { id: kitsModel }

    function loadKits() {
        Logic.api.get("v1.2/starter-kits/welcome", [], function(data) {
            var list = data && data.data ? data.data : []
            kitsModel.clear()
            for (var i = 0; i < list.length; i++) {
                if (!list[i] || !list[i].id) continue
                var row = Logic.starterKitRow(list[i])
                row.followAllCount = list[i].follow_all_count || 0
                // Follow all is done when there is nobody left to follow
                row.done = row.followAllCount === 0
                row.busy = false
                kitsModel.append(row)
            }
        }, function() {
            // Servers without Starter Kits: the page is as before
            kitsModel.clear()
        })
    }

    function followKit(index) {
        var kit = kitsModel.get(index)
        kitsModel.setProperty(index, "busy", true)
        Logic.api.post("v1.2/starter-kits/" + kit.kitId + "/follow-all", {}, function(r) {
            kitsModel.setProperty(index, "busy", false)
            kitsModel.setProperty(index, "done", true)
            var n = (r && r.followed ? r.followed.length : 0) + (r && r.requested ? r.requested.length : 0)
            banner.showText(r && r.limit_reached
                            //: Follow all stopped at the server's limit of accounts one may follow
                            ? qsTr("You follow as many accounts as your server allows")
                            //: After Follow all in a Starter Kit
                            : qsTr("You now follow %n people", "", n))
        }, function() {
            kitsModel.setProperty(index, "busy", false)
            //: Follow all in a Starter Kit failed
            banner.showText(qsTr("Could not follow everyone"))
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

    // Get started: the server is told the welcome is seen, so its web page
    // does not show the same kits again
    function getStarted() {
        if (kitsModel.count > 0) Logic.api.post("v1.2/starter-kits/welcome/seen", {}, function() {}, function() {})
        pageStack.pop()
    }

    Component.onCompleted: {
        if (Logic.api) loadKits()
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

            // Starter Kits from the server, when it has picked some
            SectionHeader {
                visible: kitsModel.count > 0
                //: Welcome page: heading above the server's Starter Kits
                text: qsTr("Get started with people to follow")
            }
            Label {
                visible: kitsModel.count > 0
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                //: Welcome page: the Starter Kits below are chosen by the server's staff
                text: qsTr("Starter Kits picked by your server")
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryHighlightColor
                wrapMode: Text.Wrap
            }

            Repeater {
                model: kitsModel
                delegate: BackgroundItem {
                    id: kitItem
                    width: column.width
                    height: kitCover.height + Theme.paddingMedium
                    onClicked: openKit(index)

                    KitCover {
                        id: kitCover
                        x: Theme.horizontalPageMargin
                        anchors.verticalCenter: parent.verticalCenter
                        height: Theme.itemSizeLarge * 1.2
                        width: height * 1.45
                        faceSize: Theme.iconSizeSmall
                        covers: model.covers === "" ? [] : model.covers.split("\n")
                        faces: model.faces === "" ? [] : model.faces.split("\n")
                        dimmed: kitItem.highlighted
                    }
                    Column {
                        anchors {
                            left: kitCover.right
                            leftMargin: Theme.paddingLarge
                            right: parent.right
                            rightMargin: Theme.horizontalPageMargin
                            verticalCenter: parent.verticalCenter
                        }
                        spacing: Theme.paddingSmall
                        Label {
                            width: parent.width
                            text: model.name
                            font.bold: true
                            truncationMode: TruncationMode.Fade
                            color: kitItem.highlighted ? Theme.highlightColor : Theme.primaryColor
                        }
                        Label {
                            width: parent.width
                            //: Who made a Starter Kit, and how many people are in it
                            text: (model.acct !== "" ? qsTr("by %1").arg("@" + model.acct) + " · " : "")
                                  + qsTr("%n people", "", model.itemCount)
                            font.pixelSize: Theme.fontSizeExtraSmall
                            color: Theme.secondaryHighlightColor
                            truncationMode: TruncationMode.Fade
                        }
                        Button {
                            preferredWidth: Theme.buttonWidthSmall
                            enabled: !model.done && !model.busy
                            text: model.done ? qsTr("Following ✓")
                                             //: Follows everyone in a Starter Kit one does not follow yet
                                             : qsTr("Follow all %1").arg(model.followAllCount)
                            onClicked: followKit(index)
                        }
                    }
                }
            }

            BackgroundItem {
                visible: kitsModel.count > 0
                width: parent.width
                height: Theme.itemSizeExtraSmall
                onClicked: pageStack.push(Qt.resolvedUrl("StarterKitsPage.qml"))
                Label {
                    anchors { right: parent.right; rightMargin: Theme.horizontalPageMargin; verticalCenter: parent.verticalCenter }
                    //: Welcome page: opens the page with all Starter Kits
                    text: qsTr("See all Starter Kits") + " ›"
                    font.pixelSize: Theme.fontSizeSmall
                    color: parent.down ? Theme.highlightColor : Theme.secondaryHighlightColor
                }
            }

            // Tooter, for Mastodon: a tap opens its page on OpenRepos
            BackgroundItem {
                width: parent.width
                height: tooterRow.height + 2 * Theme.paddingMedium
                onClicked: Qt.openUrlExternally("https://openrepos.net/content/molan/tooter-v")

                Row {
                    id: tooterRow
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * Theme.horizontalPageMargin
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.paddingLarge

                    Image {
                        id: tooterIcon
                        source: "../images/tooter.png"
                        width: Theme.iconSizeLarge
                        height: width
                        sourceSize.width: width
                        sourceSize.height: height
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                        width: parent.width - tooterIcon.width - parent.spacing
                        anchors.verticalCenter: parent.verticalCenter
                        //: Welcome page, beside Tooter's icon
                        text: qsTr("We recommend Tooter as your Mastodon client.")
                        wrapMode: Text.Wrap
                        color: parent.parent.down ? Theme.highlightColor : Theme.primaryColor
                    }
                }
            }

            Item { width: 1; height: Theme.paddingLarge }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                preferredWidth: Theme.buttonWidthLarge
                text: qsTr("Get started")
                onClicked: getStarted()
            }
        }

        VerticalScrollDecorator {}
    }

    InfoBanner {
        id: banner
    }
}

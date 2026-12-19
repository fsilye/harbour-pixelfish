import QtQuick 2.0
import Sailfish.Silica 1.0
import '../modules/Opal/About'

AboutPageBase {
    id: root
    allowedOrientations: Orientation.All
    appName: "PixelFish"
    appIcon: Qt.resolvedUrl('../images/harbour-pixelfish.svg')
    appVersion: APP_VERSION
    appRelease: APP_RELEASE
    description: qsTr("PixelFish is a Pixelfed client for Sailfish OS, built on Tooter.")

    // Fix icon scaling
    _iconItem.sourceSize.width: _iconItem.width
    _iconItem.sourceSize.height: _iconItem.height

    authors: 'Frank Paul Silye'
    licenses: License { spdxId: 'GPL-3.0-or-later' }
    sourcesUrl: 'https://github.com/fsilye/harbour-pixelfish'
    //translationsUrl: 'https://www.transifex.com/molan-git/tooter-b'
    homepageUrl: 'https://github.com/fsilye/harbour-pixelfish'
    donations.services: [
        DonationService {
            name: qsTr("SFOS Community Liberapay")
            url: "https://liberapay.com/SailfishOScommunityTeam"
        }
    ]

    function openMastodonUrl(mastodon) {
        pageStack.push(Qt.resolvedUrl("ConversationPage.qml"), {
                           headerTitle: qsTr("Mention"),
                           username: '@'+mastodon,
                           type: 'new'
                       })
    }

    // The emoji pictures (CC-BY 4.0 asks for this credit), when installed,
    // and the emoji names and groups of the emoji picker
    property Attribution twemojiAttribution: Attribution {
        name: "Twemoji"
        entries: ["Twitter, Inc and other contributors", "Jason Sofonia & Justine De Caires (jdecked/twemoji)"]
        licenses: License { spdxId: 'CC-BY-4.0' }
        homepage: 'https://github.com/jdecked/twemoji'
    }
    property Attribution unicodeAttribution: Attribution {
        name: qsTr("Unicode emoji data (emoji picker)")
        entries: ["1991-2025 Unicode, Inc."]
        licenses: License { spdxId: 'Unicode-3.0' }
        homepage: 'https://www.unicode.org/emoji/'
    }
    attributions: appWindow.twemoji ? [twemojiAttribution, unicodeAttribution] : [unicodeAttribution]

    // for now, we use a custom contributors list, as the one Opal provides doesn't work well with links
    extraSections: [
        InfoSection {
            title: qsTr("Welcome")
            text: qsTr("The page shown after the first login, with the people behind PixelFish and accounts to follow.")
            buttons: [
                InfoButton {
                    text: qsTr("Show the welcome page")
                    onClicked: pageStack.push(Qt.resolvedUrl("WelcomePage.qml"))
                }
            ]
        },
        InfoSection {
            visible: appWindow.twemoji
            title: qsTr("Emoji")
            text: qsTr("Emoji are shown with Twemoji, downloaded and installed on the phone. The graphics are by Twitter, Inc and other contributors, kept up by the jdecked/twemoji project, and licensed under CC-BY 4.0.")
            buttons: [
                InfoButton {
                    text: qsTr("Twemoji")
                    onClicked: Qt.openUrlExternally("https://github.com/jdecked/twemoji")
                },
                InfoButton {
                    text: qsTr("License (CC-BY 4.0)")
                    onClicked: Qt.openUrlExternally("https://creativecommons.org/licenses/by/4.0/")
                }
            ]
        },
        InfoSection {
            title: qsTr("Built on Tooter")
            text: qsTr("PixelFish is a fork of Tooter, the Mastodon client for Sailfish OS, and keeps its GPL-3.0 license. Thank you to everyone who made Tooter.")
            buttons: [
                InfoButton {
                    text: qsTr("Tooter")
                    onClicked: Qt.openUrlExternally("https://github.com/poetaster/harbour-tooter")
                }
            ]
        },
        InfoSection {
            title: qsTr("Credits")
            Column {
                width: parent.width
                Repeater {
                    model: ListModel {
                        ListElement {
                            name: "Frank Paul Silye"
                            desc: qsTr("PixelFish: development, icon")
                            mastodon: "frankps@babb.no"
                            mail: ""
                        }

                        ListElement {
                            name: "Duško Angirević"
                            desc: qsTr("UI/UX design and development")
                            mastodon: "dysko@mastodon.social"
                            mail: ""
                        }

                        ListElement {
                            name: "molan"
                            desc: qsTr("Development and translations")
                            mastodon: "molan@fosstodon.org"
                            mail: "mol_an@sunrise.ch"
                        }

                        ListElement {
                            name: "poetaster"
                            desc: qsTr("Development")
                            mastodon: "postaster@mastodon.gamedev.place"
                            mail: "blueprint@poetaster.de"
                        }
                        ListElement {
                            name: "Miodrag Nikolić"
                            desc: qsTr("Visual identity")
                            mastodon: ""
                            mail: "micotakis@gmail.com"
                        }
                        ListElement {
                            name: "Jozef Mlich"
                            desc: qsTr("Documentation")
                            mastodon: "@jmlich@fosstodon.org"
                            mail: ""
                        }

                        ListElement {
                            name: "Quentin PAGÈS / Quenti ♏"
                            desc: qsTr("Occitan & French translation")
                            mastodon: "Quenti@framapiaf.org"
                            mail: ""
                        }

                        ListElement {
                            name: "Luchy Kon / dashinfantry"
                            desc: qsTr("Chinese translation")
                            mastodon: ""
                            mail: "dashinfantry@gmail.com"
                        }

                        ListElement {
                            name: "André Koot"
                            desc: qsTr("Dutch translation")
                            mastodon: "meneer@mastodon.social"
                            mail: "https://twitter.com/meneer"
                        }

                        ListElement {
                            name: "CarmenFdez"
                            desc: qsTr("Spanish translation")
                            mastodon: ""
                            mail: ""
                        }

                        ListElement {
                            name: "roundedrectangle"
                            desc: qsTr("Development, Russian translation")
                            mastodon: "roundedrectangle@techhub.social"
                            mail: ""
                        }
                        ListElement {
                            name: "Frank Paul Silye"
                            desc: qsTr("Tooter: Norwegian Translation")
                            mastodon: "frankps@babb.no"
                            mail: ""
                        }
                        ListElement {
                            name: "Lari Lohikoski"
                            desc: qsTr("Development")
                            mastodon: "lari@suomi.social"
                            mail: ""
                        }
                        ListElement {
                            name: "Mejans"
                            desc: qsTr("French Translation")
                            mastodon: "lari@suomi.social"
                            mail: ""
                        }
                        ListElement {
                            name: "Åke Engelbrektson"
                            desc: qsTr("Swedish Translation")
                            mastodon: "https://github.com/eson57"
                            mail: ""
                        }
                        ListElement {
                            name: "legacychimera247"
                            desc: qsTr("Italian Translation")
                            mastodon: ""
                            mail: "luca247@vivaldi.net"
                        }
                    }

                    Item {
                        width: parent.width
                        height: Theme.itemSizeMedium

                        Column {
                            anchors {
                                verticalCenter: parent.verticalCenter
                                left: parent.left
                                right: btn.left
                                rightMargin: Theme.paddingMedium
                            }

                            Label {
                                id: lblName
                                text: model.name
                                color: Theme.highlightColor
                                font.pixelSize: Theme.fontSizeSmall
                            }

                            Label {
                                text: model.desc
                                color: Theme.secondaryHighlightColor
                                font.pixelSize: Theme.fontSizeExtraSmall
                            }
                        }

                        IconButton {
                            id: btn
                            icon.source: "image://theme/" + (model.mastodon !== "" ? "icon-m-outline-chat" : "icon-m-mail") + "?" + (pressed
                                                                                                                                     ? Theme.highlightColor                                                                                                                                : Theme.primaryColor)
                            anchors {
                                verticalCenter: parent.verticalCenter
                                right: parent.right
                            }
                            onClicked: {
                                if (model.mastodon) {
                                    pageStack.push(Qt.resolvedUrl("ConversationPage.qml"), {
                                                       headerTitle: qsTr("Mention"),
                                                       username: '@'+model.mastodon,
                                                       type: 'new'
                                                   })
                                } else
                                    Qt.openUrlExternally('mailto:' + model.mail)
                            }
                        }
                    }
                }
            }
        }

    ]
}

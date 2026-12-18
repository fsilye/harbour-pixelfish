import QtQuick 2.0
import Sailfish.Silica 1.0
import "../lib/API.js" as Logic

// Choosing the language of a toot
Page {
    id: languagePage

    property string current: ""
    property var all: Logic.languages
    property string filter: ""

    signal chosen(string code)

    allowedOrientations: Orientation.All

    // The current language and the recently used ones first, then all by name
    function build() {
        var f = filter.toLowerCase()
        var recent = [current].concat(Logic.conf.recentLanguages || [])
        var top = [], rest = []
        all.forEach(function(l) {
            if (f && l.name.toLowerCase().indexOf(f) === -1 && l.code.toLowerCase().indexOf(f) !== 0) return
            if (recent.indexOf(l.code) !== -1) top.push(l)
            else rest.push(l)
        })
        top.sort(function(a, b) { return recent.indexOf(a.code) - recent.indexOf(b.code) })
        rest.sort(function(a, b) { return a.name.localeCompare(b.name) })
        languageModel.clear()
        top.forEach(function(l) {
            languageModel.append({ code: l.code, name: l.name, group: qsTr("Recently used") })
        })
        rest.forEach(function(l) {
            languageModel.append({ code: l.code, name: l.name, group: qsTr("All languages") })
        })
    }

    ListModel { id: languageModel }

    SilicaListView {
        id: list
        anchors.fill: parent
        model: languageModel

        header: Column {
            width: list.width
            PageHeader {
                title: qsTr("Language of the toot")
            }
            SearchField {
                width: parent.width
                placeholderText: qsTr("Search")
                inputMethodHints: Qt.ImhNoPredictiveText
                EnterKey.iconSource: "image://theme/icon-m-enter-close"
                EnterKey.onClicked: focus = false
                onTextChanged: {
                    languagePage.filter = text.trim()
                    build()
                }
            }
        }

        section {
            property: "group"
            delegate: SectionHeader { text: section }
        }

        delegate: ListItem {
            id: item
            contentHeight: Theme.itemSizeSmall
            highlighted: down || model.code === current

            Label {
                text: model.name
                color: item.highlighted ? Theme.highlightColor : Theme.primaryColor
                truncationMode: TruncationMode.Fade
                anchors {
                    left: parent.left
                    leftMargin: Theme.horizontalPageMargin
                    right: codeLabel.left
                    rightMargin: Theme.paddingMedium
                    verticalCenter: parent.verticalCenter
                }
            }
            Label {
                id: codeLabel
                text: model.code
                font.pixelSize: Theme.fontSizeSmall
                color: item.highlighted ? Theme.secondaryHighlightColor : Theme.secondaryColor
                anchors {
                    right: parent.right
                    rightMargin: Theme.horizontalPageMargin
                    verticalCenter: parent.verticalCenter
                }
            }
            onClicked: {
                chosen(model.code)
                pageStack.pop()
            }
        }

        ViewPlaceholder {
            enabled: languageModel.count === 0
            text: qsTr("No language found")
        }

        VerticalScrollDecorator {}
    }

    Component.onCompleted: {
        build()
        // The languages the server knows (Mastodon 4.0 and later)
        if (!Logic.api) return
        Logic.api.get("instance/languages", [], function(data) {
            if (!data || !data.length) return
            all = data.filter(function(l) { return l && l.code }).map(function(l) {
                return { code: l.code, name: Logic.languageName(l.code) !== l.code
                                             ? Logic.languageName(l.code) : (l.name || l.code) }
            })
            build()
        })
    }
}

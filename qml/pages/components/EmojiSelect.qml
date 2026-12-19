import QtQuick 2.0
import Sailfish.Silica 1.0
import "../../lib/API.js" as Logic
import "../../lib/EmojiData.js" as EmojiData

// Choosing an emoji: search, the recently used ones, then all by group
Dialog {
    id: emojiDialog

    // The text field the emoji is put into, at the cursor
    property Item textField

    // Emoji per row
    readonly property int columns: isPortrait ? 6 : 10
    property string filter: ""
    property var all: []
    // The first row of each group in the list, for the group buttons
    property var firstRows: ({})

    // The groups of EmojiData, in the same order
    readonly property var groupNames: [
        qsTr("Smileys & Emotion"), qsTr("People & Body"), qsTr("Animals & Nature"),
        qsTr("Food & Drink"), qsTr("Travel & Places"), qsTr("Activities"),
        qsTr("Objects"), qsTr("Symbols"), qsTr("Flags")
    ]
    readonly property var groupButtons: [
        { key: "recent", glyph: "🕘" },
        { key: 0, glyph: "😀" }, { key: 1, glyph: "👋" }, { key: 2, glyph: "🐻" },
        { key: 3, glyph: "🍔" }, { key: 4, glyph: "✈️" }, { key: 5, glyph: "⚽" },
        { key: 6, glyph: "💡" }, { key: 7, glyph: "❤️" }, { key: 8, glyph: "🏁" }
    ]

    allowedOrientations: Orientation.All
    canAccept: false

    function load() {
        all = EmojiData.data.split("\n").map(function(line) {
            var f = line.split("\t")
            var words = []
            f[2].split("|").forEach(function(phrase) {
                phrase.split(" ").forEach(function(w) { if (w) words.push(w) })
            })
            return { glyph: f[0], group: parseInt(f[1], 10), words: words }
        })
    }

    // A word in the emoji's names that starts with the search, e.g. "katt" for 🐱
    function matches(emoji, search) {
        if (emoji.glyph === search) return true
        for (var i = 0; i < emoji.words.length; i++)
            if (emoji.words[i].indexOf(search) === 0) return true
        return false
    }

    function addRows(section, glyphs) {
        for (var i = 0; i < glyphs.length; i += columns)
            rowModel.append({ section: section, cells: glyphs.slice(i, i + columns).join(" ") })
    }

    function build() {
        var rows = {}
        rowModel.clear()
        if (filter) {
            addRows(qsTr("Results"), all.filter(function(e) { return matches(e, filter) })
                                        .map(function(e) { return e.glyph }))
        } else {
            var recent = (Logic.conf['recentEmojis'] || []).slice(0, columns * 2)
            if (recent.length) {
                rows["recent"] = 0
                addRows(qsTr("Recently used"), recent)
            }
            for (var g = 0; g < groupNames.length; g++) {
                rows[g] = rowModel.count
                addRows(groupNames[g], glyphsOf(g))
            }
        }
        firstRows = rows
    }

    function glyphsOf(group) {
        return all.filter(function(e) { return e.group === group }).map(function(e) { return e.glyph })
    }

    function jump(key) {
        if (typeof firstRows[key] !== "undefined")
            list.positionViewAtIndex(firstRows[key], ListView.Beginning)
    }

    function insert(glyph) {
        Logic.conf['recentEmojis'] = [glyph].concat((Logic.conf['recentEmojis'] || []).filter(function(g) {
            return g !== glyph
        })).slice(0, 20)
        Logic.saveData()
        if (textField) {
            var cursorPosition = textField.cursorPosition
            textField.text = textField.text.substring(0, cursorPosition) + glyph
                    + textField.text.substring(cursorPosition)
            textField.cursorPosition = cursorPosition + glyph.length
        }
        canAccept = true
        accept()
    }

    onColumnsChanged: if (all.length) build()

    Component.onCompleted: {
        load()
        build()
    }

    ListModel { id: rowModel }

    SilicaListView {
        id: list
        anchors.fill: parent
        model: rowModel
        // The width of one emoji
        readonly property real cell: (width - 2 * Theme.horizontalPageMargin) / columns

        header: Column {
            width: list.width

            PageHeader {
                title: qsTr("Emojis")
                description: qsTr("Tap to insert")
            }

            SearchField {
                width: parent.width
                placeholderText: qsTr("Search for emoji")
                inputMethodHints: Qt.ImhNoPredictiveText
                EnterKey.iconSource: "image://theme/icon-m-enter-close"
                EnterKey.onClicked: focus = false
                onTextChanged: {
                    emojiDialog.filter = text.trim().toLowerCase()
                    build()
                }
            }

            // Jump to a group
            Row {
                visible: !emojiDialog.filter
                x: Theme.horizontalPageMargin
                Repeater {
                    model: groupButtons
                    BackgroundItem {
                        width: (list.width - 2 * Theme.horizontalPageMargin) / groupButtons.length
                        height: width
                        enabled: typeof firstRows[modelData.key] !== "undefined"
                        opacity: enabled ? 1 : 0.4
                        EmojiCell {
                            glyph: modelData.glyph
                            size: parent.width * 0.75
                            anchors.centerIn: parent
                        }
                        onClicked: jump(modelData.key)
                    }
                }
            }
        }

        section {
            property: "section"
            delegate: SectionHeader { text: section }
        }

        delegate: Row {
            x: Theme.horizontalPageMargin
            Repeater {
                model: cells.split(" ")
                BackgroundItem {
                    width: list.cell
                    height: list.cell
                    EmojiCell {
                        glyph: modelData
                        size: list.cell * 0.7
                        anchors.centerIn: parent
                    }
                    onClicked: insert(modelData)
                }
            }
        }

        ViewPlaceholder {
            enabled: rowModel.count === 0 && emojiDialog.filter !== ""
            text: qsTr("No emoji found")
        }

        VerticalScrollDecorator {}
    }
}

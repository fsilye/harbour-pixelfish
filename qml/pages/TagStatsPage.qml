import QtQuick 2.2
import Sailfish.Silica 1.0
import "../lib/API.js" as Logic

// Statistics for one hashtag: a bar chart of toots per day for the last
// 7 days, today on the right, in three layers that overlap from left to
// right. At the back all toots with the hashtag (the server's own
// figures), in the middle the toots by people the user follows, in
// front the user's own toots. The days are UTC days, as the server's.
// The vertical axis scales to the numbers; the colours come from the
// theme, so the chart follows the ambience.
Page {
    id: tagStatsPage

    property string tag: ""
    readonly property int days: 7

    // Toots per day, oldest first (the last one is today)
    property var totals: []
    property var follows: []
    property var own: []

    property bool loading: true
    property bool loadFailed: false
    property bool followsLoaded: false
    property bool followsComplete: true
    property bool followsFailed: false
    property int followsToots: 0
    property bool ownLoaded: false
    // The day the line under the chart tells about
    property int selectedIndex: days - 1

    property int maxCount: maxOf(totals)
    property int axisTop: Math.max(maxCount, Math.max(maxOf(follows), maxOf(own)))
    property int axisStep: niceStep(axisTop)
    property int axisMax: Math.max(axisStep, Math.ceil(axisTop / axisStep) * axisStep)

    allowedOrientations: Orientation.All

    function zeros() {
        var z = []
        for (var i = 0; i < days; i++) z.push(0)
        return z
    }

    function maxOf(list) {
        var m = 0
        for (var i = 0; i < list.length; i++) m = Math.max(m, list[i])
        return m
    }

    function sum(list) {
        var t = 0
        for (var i = 0; i < list.length; i++) t += list[i]
        return t
    }

    // A round step (1, 2, 5, 10, 20, 50, ...) giving about four grid lines
    function niceStep(max) {
        if (max <= 4) return 1
        var raw = max / 4
        var magnitude = Math.pow(10, Math.floor(Math.log(raw) / Math.LN10))
        var n = raw / magnitude
        var nice = n <= 1 ? 1 : (n <= 2 ? 2 : (n <= 5 ? 5 : 10))
        return Math.max(1, Math.round(nice * magnitude))
    }

    // Today's date in UTC, as milliseconds
    function utcToday() {
        var now = new Date()
        return Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate())
    }

    // The date of the bar at index i (0 = oldest), for showing
    function dayOf(i) {
        var d = new Date(utcToday() - (days - 1 - i) * 24 * 60 * 60 * 1000)
        return new Date(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate())
    }

    function busiestDay() {
        var best = -1
        for (var i = 0; i < totals.length; i++)
            if (best < 0 || totals[i] > totals[best]) best = i
        return best
    }

    // Counts from the worker come today first; the chart wants oldest first
    function oldestFirst(todayFirst) {
        var c = []
        for (var i = days - 1; i >= 0; i--) c.push(todayFirst && todayFirst[i] ? todayFirst[i] : 0)
        return c
    }

    // The server's figures: each day a UTC timestamp in seconds, newest first
    function setHistory(history) {
        var today = utcToday()
        var todayFirst = zeros()
        for (var i = 0; i < history.length; i++) {
            var idx = Math.round((today - parseInt(history[i].day, 10) * 1000) / (24 * 60 * 60 * 1000))
            if (idx >= 0 && idx < days) todayFirst[idx] = parseInt(history[i].uses, 10) || 0
        }
        totals = oldestFirst(todayFirst)
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: content.height + Theme.paddingLarge

        PullDownMenu {
            MenuItem {
                text: qsTr("Reload")
                enabled: !tagStatsPage.loading
                onClicked: tagStatsPage.load()
            }
        }

        Column {
            id: content
            width: parent.width
            visible: !tagStatsPage.loading && !tagStatsPage.loadFailed

            PageHeader {
                title: "#" + tagStatsPage.tag
                description: qsTr("Statistics")
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                text: qsTr("Toots per day, the last 7 days")
                color: Theme.highlightColor
                wrapMode: Text.Wrap
            }

            Item {
                width: parent.width
                height: Theme.paddingLarge
            }

            // The bar chart
            Item {
                id: chart

                // Room on the left for the axis numbers, at the bottom for the dates
                property real axisWidth: axisMeasure.contentWidth + Theme.paddingMedium
                property real dateHeight: Theme.fontSizeExtraSmall * 2.6
                property real topRoom: Theme.fontSizeExtraSmall * 1.4
                property real plotLeft: Theme.horizontalPageMargin + axisWidth
                property real plotWidth: width - plotLeft - Theme.horizontalPageMargin
                property real plotHeight: height - dateHeight - topRoom
                property real slot: plotWidth / tagStatsPage.days
                // Three bars per day, each moved a little to the right of the one behind it
                property real barWidth: slot * 0.44
                property real barShift: slot * 0.16
                property real barStart: (slot - barWidth - 2 * barShift) / 2

                width: parent.width
                height: tagStatsPage.isPortrait ? width * 0.8 : tagStatsPage.height * 0.6

                function barHeight(value) {
                    return tagStatsPage.axisMax > 0 ? plotHeight * value / tagStatsPage.axisMax : 0
                }

                Label {
                    id: axisMeasure
                    visible: false
                    text: tagStatsPage.axisMax
                    font.pixelSize: Theme.fontSizeTiny
                }

                // Grid lines with their numbers; the axis follows the highest count
                Repeater {
                    model: Math.round(tagStatsPage.axisMax / tagStatsPage.axisStep) + 1

                    Item {
                        property int value: index * tagStatsPage.axisStep
                        y: chart.topRoom + chart.plotHeight * (1 - value / tagStatsPage.axisMax)
                        width: chart.width
                        height: 1

                        Rectangle {
                            x: chart.plotLeft
                            width: chart.plotWidth
                            height: 1
                            color: Theme.rgba(Theme.primaryColor, index === 0 ? 0.4 : 0.15)
                        }

                        Label {
                            text: parent.value
                            font.pixelSize: Theme.fontSizeTiny
                            color: Theme.secondaryColor
                            x: chart.plotLeft - width - Theme.paddingSmall
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                // One day: three overlapping bars, the total on top, the date below
                Repeater {
                    model: tagStatsPage.days

                    Item {
                        id: column
                        property int total: tagStatsPage.totals[index] || 0
                        property int followed: tagStatsPage.follows[index] || 0
                        property int mine: tagStatsPage.own[index] || 0
                        property bool isToday: index === tagStatsPage.days - 1
                        property bool selected: index === tagStatsPage.selectedIndex
                        property var date: tagStatsPage.dayOf(index)

                        x: chart.plotLeft + index * chart.slot
                        width: chart.slot
                        height: chart.height

                        // Marks the day the line under the chart tells about
                        Rectangle {
                            visible: column.selected
                            y: chart.topRoom
                            width: parent.width
                            height: chart.plotHeight
                            color: Theme.rgba(Theme.highlightBackgroundColor, 0.15)
                        }

                        // At the back: all toots with the hashtag
                        Rectangle {
                            id: totalBar
                            x: chart.barStart
                            width: chart.barWidth
                            height: chart.barHeight(column.total)
                            anchors {
                                bottom: parent.bottom
                                bottomMargin: chart.dateHeight
                            }
                            radius: Theme.paddingSmall / 2
                            color: Theme.rgba(Theme.highlightColor, 0.3)
                            Behavior on height { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                        }

                        // In the middle: toots by people the user follows
                        Rectangle {
                            x: chart.barStart + chart.barShift
                            width: chart.barWidth
                            height: chart.barHeight(column.followed)
                            visible: column.followed > 0
                            anchors {
                                bottom: parent.bottom
                                bottomMargin: chart.dateHeight
                            }
                            radius: Theme.paddingSmall / 2
                            color: Theme.secondaryHighlightColor
                            Behavior on height { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                        }

                        // In front: the user's own toots
                        Rectangle {
                            x: chart.barStart + 2 * chart.barShift
                            width: chart.barWidth
                            height: chart.barHeight(column.mine)
                            visible: column.mine > 0
                            anchors {
                                bottom: parent.bottom
                                bottomMargin: chart.dateHeight
                            }
                            radius: Theme.paddingSmall / 2
                            color: Theme.highlightColor
                            Behavior on height { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                        }

                        // The total over the highest of the three bars
                        Label {
                            text: column.total
                            font.pixelSize: Theme.fontSizeTiny
                            color: Theme.highlightColor
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height - chart.dateHeight
                               - chart.barHeight(Math.max(column.total, Math.max(column.followed, column.mine)))
                               - height - Theme.paddingSmall / 2
                        }

                        Column {
                            anchors {
                                horizontalCenter: parent.horizontalCenter
                                bottom: parent.bottom
                            }

                            Label {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: Qt.formatDate(column.date, "ddd")
                                font.pixelSize: Theme.fontSizeTiny
                                color: column.selected || column.isToday ? Theme.highlightColor : Theme.secondaryColor
                            }
                            Label {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: column.date.getDate()
                                font.pixelSize: Theme.fontSizeTiny
                                color: column.selected || column.isToday ? Theme.highlightColor : Theme.secondaryColor
                            }
                        }

                        // Tap a day to see its three numbers
                        MouseArea {
                            anchors.fill: parent
                            onClicked: tagStatsPage.selectedIndex = index
                        }
                    }
                }
            }

            Item {
                width: parent.width
                height: Theme.paddingLarge * 2
            }

            // What the three layers are
            Flow {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                spacing: Theme.paddingLarge

                Repeater {
                    model: [
                        { "label": qsTr("All toots"), "color": Theme.rgba(Theme.highlightColor, 0.3) },
                        { "label": qsTr("People you follow"), "color": Theme.secondaryHighlightColor },
                        { "label": qsTr("Your toots"), "color": Theme.highlightColor }
                    ]

                    Row {
                        spacing: Theme.paddingSmall
                        Rectangle {
                            width: Theme.fontSizeExtraSmall
                            height: width
                            radius: Theme.paddingSmall / 2
                            color: modelData.color
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Label {
                            text: modelData.label
                            font.pixelSize: Theme.fontSizeExtraSmall
                            color: Theme.secondaryHighlightColor
                        }
                    }
                }
            }

            Item {
                width: parent.width
                height: Theme.paddingLarge
            }

            // The numbers for the chosen day
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                text: {
                    var i = tagStatsPage.selectedIndex
                    return qsTr("%1: %2 in all, %3 from people you follow, %4 by you")
                           .arg(Qt.formatDate(tagStatsPage.dayOf(i), "ddd d. MMM"))
                           .arg(tagStatsPage.totals[i] || 0)
                           .arg(tagStatsPage.followsLoaded || tagStatsPage.follows.length ? (tagStatsPage.follows[i] || 0) : "…")
                           .arg(tagStatsPage.ownLoaded ? (tagStatsPage.own[i] || 0) : "…")
                }
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.highlightColor
                wrapMode: Text.Wrap
            }

            Item {
                width: parent.width
                height: Theme.paddingLarge
            }

            // Figures under the chart
            DetailItem {
                label: qsTr("Toots in all")
                value: tagStatsPage.sum(tagStatsPage.totals)
            }
            DetailItem {
                label: qsTr("People you follow")
                value: tagStatsPage.followsLoaded ? tagStatsPage.sum(tagStatsPage.follows) : "…"
            }
            DetailItem {
                label: qsTr("Your toots")
                value: tagStatsPage.ownLoaded ? tagStatsPage.sum(tagStatsPage.own) : "…"
            }
            DetailItem {
                label: qsTr("Average per day")
                value: (Math.round(tagStatsPage.sum(tagStatsPage.totals) / tagStatsPage.days * 10) / 10)
                       .toLocaleString(Qt.locale(), 'f', 1)
            }
            DetailItem {
                visible: tagStatsPage.maxCount > 0
                label: qsTr("Busiest day")
                value: tagStatsPage.busiestDay() >= 0
                       ? Format.formatDate(tagStatsPage.dayOf(tagStatsPage.busiestDay()), Formatter.DateMedium)
                         + " (" + tagStatsPage.maxCount + ")"
                       : ""
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                text: {
                    var t = qsTr("All toots are the server's own figures for the toots it knows about with this hashtag. The days follow UTC, and today is not over yet.")
                    if (tagStatsPage.followsFailed)
                        t += " " + qsTr("The toots from people you follow could not be counted.")
                    else if (tagStatsPage.followsLoaded && !tagStatsPage.followsComplete)
                        t += " " + qsTr("This hashtag has many toots, so the toots from people you follow are counted among the newest %n toots only.", "", tagStatsPage.followsToots)
                    return t
                }
                wrapMode: Text.Wrap
                font.pixelSize: Theme.fontSizeExtraSmall
                color: Theme.secondaryColor
            }
        }

        ViewPlaceholder {
            enabled: !tagStatsPage.loading && tagStatsPage.loadFailed
            text: qsTr("Could not load statistics")
        }
    }

    // While the server's figures are coming
    BusyIndicator {
        anchors.centerIn: parent
        size: BusyIndicatorSize.Large
        running: tagStatsPage.loading
    }

    WorkerScript {
        id: statsWorker
        source: "../lib/Worker.js"
        onMessage: {
            if (!messageObject.action) return
            // The server's figures: the back layer
            if (messageObject.action === "tags/" + encodeURIComponent(tagStatsPage.tag)) {
                // No figures: the server failed or does not know the tag
                if (messageObject.success === false) tagStatsPage.loadFailed = true
                else tagStatsPage.setHistory(messageObject.history || [])
                tagStatsPage.loading = false
                return
            }
            if (messageObject.tag !== tagStatsPage.tag) return
            // Toots by people the user follows: the middle layer, filled in page by page
            if (messageObject.action === "tagStats") {
                if (!messageObject.success) {
                    tagStatsPage.followsFailed = true
                    tagStatsPage.followsLoaded = true
                    return
                }
                tagStatsPage.follows = tagStatsPage.oldestFirst(messageObject.counts)
                tagStatsPage.followsToots = messageObject.toots || 0
                if (messageObject.mode === "tagStatsProgress") return
                tagStatsPage.followsComplete = messageObject.complete === true
                tagStatsPage.followsLoaded = true
                return
            }
            // The user's own toots: the front layer
            if (messageObject.action === "myTagStats") {
                if (messageObject.mode === "myTagStatsProgress") return
                tagStatsPage.own = messageObject.success ? tagStatsPage.oldestFirst(messageObject.counts) : []
                tagStatsPage.ownLoaded = true
            }
        }
    }

    function load() {
        loading = true
        loadFailed = false
        totals = []
        follows = []
        own = []
        followsLoaded = false
        followsComplete = true
        followsFailed = false
        followsToots = 0
        ownLoaded = false
        selectedIndex = days - 1
        statsWorker.sendMessage({
                                    "action": "tags/" + encodeURIComponent(tag),
                                    "method": "GET",
                                    "params": [],
                                    "conf": Logic.conf
                                })
        statsWorker.sendMessage({
                                    "action": "tagStats",
                                    "tag": tag,
                                    "days": days,
                                    "maxPages": 25,
                                    "conf": Logic.conf
                                })
        statsWorker.sendMessage({
                                    "action": "myTagStats",
                                    "tag": tag,
                                    "days": days,
                                    "maxPages": 10,
                                    "conf": Logic.conf
                                })
    }

    Component.onCompleted: load()
}

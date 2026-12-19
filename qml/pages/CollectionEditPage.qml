import QtQuick 2.2
import Sailfish.Silica 1.0
import "../lib/API.js" as Logic

// Edit a collection: its title (at most 50 characters), its description
// (at most 500) and who sees it (Pixelfed,
// POST /api/v1.1/collections/update/:id). Save gives saved when the server
// took it, and goes back.
Page {
    id: editDialog

    property string collectionId: ""
    property string collectionTitle: ""
    property string collectionDescription: ""
    property string visibility: "public"

    property bool busy: false
    property bool failed: false
    readonly property var visibilities: ["public", "private", "draft"]

    signal saved(string title, string description, string visibility)

    allowedOrientations: Orientation.All

    function save() {
        busy = true
        failed = false
        var t = titleField.text.trim()
        var d = descriptionArea.text.trim()
        var v = visibilities[visibilityBox.currentIndex]
        Logic.api.post("v1.1/collections/update/" + collectionId,
                       { "title": t, "description": d, "visibility": v }, function() {
            busy = false
            editDialog.saved(t, d, v)
            pageStack.pop()
        }, function() {
            busy = false
            failed = true
        })
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: column.height + Theme.paddingLarge

        Column {
            id: column
            width: parent.width

            PageHeader {
                //: The heading of the dialog to edit a collection
                title: qsTr("Edit collection")
            }

            TextField {
                id: titleField
                width: parent.width
                //: The title of a collection
                label: qsTr("Title")
                placeholderText: label
                text: editDialog.collectionTitle
                maximumLength: 50
                EnterKey.iconSource: "image://theme/icon-m-enter-next"
                EnterKey.onClicked: descriptionArea.focus = true
            }

            TextArea {
                id: descriptionArea
                width: parent.width
                //: The description of a collection
                label: qsTr("Description")
                placeholderText: label
                text: editDialog.collectionDescription
                // The server takes at most 500 characters
                onTextChanged: if (text.length > 500) text = text.substring(0, 500)
            }

            ComboBox {
                id: visibilityBox
                width: parent.width
                //: Who sees a collection
                label: qsTr("Visible to")
                currentIndex: Math.max(0, editDialog.visibilities.indexOf(editDialog.visibility))
                menu: ContextMenu {
                    //: A collection everyone sees
                    MenuItem { text: qsTr("Everyone") }
                    //: A collection only followers see
                    MenuItem { text: qsTr("Followers only") }
                    //: A collection that is not published
                    MenuItem { text: qsTr("Draft") }
                }
            }

            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                //: Saves the changes to a collection
                text: qsTr("Save")
                enabled: !editDialog.busy
                onClicked: editDialog.save()
            }

            Item { width: 1; height: Theme.paddingLarge }

            BusyIndicator {
                anchors.horizontalCenter: parent.horizontalCenter
                size: BusyIndicatorSize.Small
                running: editDialog.busy
                visible: running
            }

            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * Theme.horizontalPageMargin
                visible: editDialog.failed
                wrapMode: Text.Wrap
                color: Theme.errorColor
                //: Saving the changes to a collection failed
                text: qsTr("The changes could not be saved")
            }
        }
    }
}

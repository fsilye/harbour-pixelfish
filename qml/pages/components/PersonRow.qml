import QtQuick 2.0
import Sailfish.Silica 1.0
import "../../lib/API.js" as Logic

// An account on the welcome page: avatar, name, handle and a follow button.
// Roles: displayName, handle, avatar, state (loading, loaded, following,
// requested, missing) and busy.
BackgroundItem {
    id: rowItem

    // The user's own account: no follow button
    property bool me: false

    signal profileClicked()
    signal followClicked()

    width: parent ? parent.width : 0
    height: Theme.itemSizeLarge
    onClicked: profileClicked()

    // The avatar, or the first letter while it loads
    Rectangle {
        id: avatarBox
        width: Theme.iconSizeLarge
        height: width
        radius: width / 2
        color: Theme.rgba(Theme.highlightBackgroundColor, 0.4)
        anchors {
            left: parent.left
            leftMargin: Theme.horizontalPageMargin
            verticalCenter: parent.verticalCenter
        }
        Label {
            visible: avatar.status !== Image.Ready
            text: model.displayName.charAt(0).toUpperCase()
            font.pixelSize: Theme.fontSizeLarge
            font.bold: true
            anchors.centerIn: parent
        }
        Image {
            id: avatar
            source: model.avatar
            anchors.fill: parent
            sourceSize.width: width
            sourceSize.height: height
            fillMode: Image.PreserveAspectCrop
            visible: false
        }
        // The avatar as a circle
        ShaderEffect {
            visible: avatar.status === Image.Ready
            anchors.fill: parent
            property variant source: avatar
            fragmentShader: "
                varying highp vec2 qt_TexCoord0;
                uniform sampler2D source;
                uniform lowp float qt_Opacity;
                void main() {
                    highp float d = distance(qt_TexCoord0, vec2(0.5));
                    gl_FragColor = texture2D(source, qt_TexCoord0) * qt_Opacity * (1.0 - smoothstep(0.48, 0.5, d));
                }"
        }
    }

    Column {
        anchors {
            left: avatarBox.right
            leftMargin: Theme.paddingLarge
            right: followButton.visible ? followButton.left : parent.right
            rightMargin: followButton.visible ? Theme.paddingMedium : Theme.horizontalPageMargin
            verticalCenter: parent.verticalCenter
        }
        Label {
            width: parent.width
            text: Logic.emojifyText(model.displayName, font.pixelSize, appWindow.twemoji)
            textFormat: Text.StyledText
            font.bold: true
            color: rowItem.highlighted ? Theme.highlightColor : Theme.primaryColor
            truncationMode: TruncationMode.Fade
        }
        // Breaks before the server when it is long: @name / @server
        Label {
            width: parent.width
            text: "@" + model.handle.replace("@", "\u200b@")
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.highlightColor
            wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            maximumLineCount: 2
            truncationMode: TruncationMode.Fade
        }
    }

    Button {
        id: followButton
        visible: model.state !== "missing" && !rowItem.me
        enabled: model.state !== "loading" && !model.busy
        preferredWidth: Theme.buttonWidthExtraSmall
        text: model.state === "following" ? qsTr("Following ✓")
                                          : model.state === "requested" ? qsTr("Requested")
                                                                         : qsTr("Follow")
        anchors {
            right: parent.right
            rightMargin: Theme.horizontalPageMargin
            verticalCenter: parent.verticalCenter
        }
        onClicked: rowItem.followClicked()
    }
}

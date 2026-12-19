import QtQuick 2.0
import Sailfish.Silica 1.0

// A profile picture as a circle, with the first letter of the name while it
// loads or when there is none. A ring in the background colour can be put
// around it, for pictures that overlap (the faces of a Starter Kit).
Item {
    id: round

    property string source: ""
    property string name: ""
    property bool ring: false
    property color ringColor: Theme.overlayBackgroundColor

    width: Theme.iconSizeLarge
    height: width

    Rectangle {
        visible: round.ring
        anchors.centerIn: parent
        width: parent.width + 2 * Math.max(2, Math.round(Theme.paddingSmall / 2))
        height: width
        radius: width / 2
        color: round.ringColor
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Theme.rgba(Theme.highlightBackgroundColor, 0.4)
        Label {
            visible: picture.status !== Image.Ready
            anchors.centerIn: parent
            text: round.name.charAt(0).toUpperCase()
            font.pixelSize: Math.max(Theme.fontSizeTiny, round.width / 2)
            font.bold: true
        }
    }

    Image {
        id: picture
        anchors.fill: parent
        source: round.source
        asynchronous: true
        sourceSize.width: width
        sourceSize.height: height
        fillMode: Image.PreserveAspectCrop
        visible: false
    }

    ShaderEffect {
        visible: picture.status === Image.Ready
        anchors.fill: parent
        property variant source: picture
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

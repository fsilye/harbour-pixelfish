import QtQuick 2.2
import Sailfish.Silica 1.0

// A round picture of someone in Stories, with a ring: "new" in the colours
// of the app icon for stories not seen yet, "seen" grey, "none" no ring.
Item {
    id: storyAvatar

    property string source: ""
    property string ring: "none"
    // The size of the picture, without the ring
    property real size: Theme.iconSizeLarge

    width: size + 2 * Theme.paddingSmall
    height: width

    // The ring
    Canvas {
        id: ringCanvas
        anchors.fill: parent
        visible: storyAvatar.ring !== "none"
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            var w = Math.max(3, Math.round(Theme.paddingSmall * 0.8))
            var r = width / 2 - w / 2
            if (storyAvatar.ring === "new") {
                var colours = ["#ffc857", "#ff7a59", "#e2553a"]
                for (var i = 0; i < 3; i++) {
                    ctx.beginPath()
                    ctx.strokeStyle = colours[i]
                    ctx.lineWidth = w
                    ctx.arc(width / 2, height / 2, r, (i * 120 - 90) * Math.PI / 180, (i * 120 + 30) * Math.PI / 180)
                    ctx.stroke()
                }
            } else {
                ctx.beginPath()
                ctx.strokeStyle = Theme.rgba(Theme.secondaryColor, 0.6)
                ctx.lineWidth = Math.max(2, Math.round(w / 2))
                ctx.arc(width / 2, height / 2, r, 0, 2 * Math.PI)
                ctx.stroke()
            }
        }
    }
    onRingChanged: ringCanvas.requestPaint()

    Rectangle {
        id: placeholder
        anchors.centerIn: parent
        width: storyAvatar.size - Theme.paddingSmall
        height: width
        radius: width / 2
        color: Theme.rgba(Theme.highlightBackgroundColor, 0.3)
    }

    Image {
        id: picture
        anchors.fill: placeholder
        source: storyAvatar.source
        sourceSize.width: width
        sourceSize.height: height
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        visible: false
    }

    // The picture as a circle
    ShaderEffect {
        anchors.fill: placeholder
        visible: picture.status === Image.Ready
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

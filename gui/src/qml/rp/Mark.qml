import QtQuick
import QtQuick.Shapes

// The rounded play triangle: the Play button and the floating shapes behind the screens.
Item {
    id: mark
    property color tint: "white"
    property bool hollow: false
    // Set when the mark is see-through, so its outline and fill blend as one
    property bool blend: false
    layer.enabled: blend && width > 0
    layer.smooth: true
    Shape {
        width: 40
        height: 40
        scale: mark.width / 40
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: mark.tint
            strokeWidth: mark.hollow ? 3 : 6
            fillColor: mark.hollow ? "transparent" : mark.tint
            joinStyle: ShapePath.RoundJoin
            startX: 11; startY: 7
            PathLine { x: 11; y: 33 }
            PathLine { x: 32; y: 20 }
            PathLine { x: 11; y: 7 }
        }
    }
}

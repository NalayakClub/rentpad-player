import QtQuick
import QtQuick.Shapes

Shape {
    property color tint: "#06281a"
    width: 16; height: 16
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeColor: tint; strokeWidth: 2.6; fillColor: "transparent"
        capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
        startX: 3; startY: 8.5
        PathLine { x: 6.5; y: 12 }
        PathLine { x: 13; y: 4.5 }
    }
}

import QtQuick
import QtQuick.Shapes

// A rounded shape with a smooth-edged gradient. Rectangle's own gradients have rough corners.
Shape {
    id: glaze
    property real radius: height / 2
    property color from: "#ff8a3c"
    property color mid: "#ff3d7e"
    property color to: "#d94dff"
    property bool upright: false
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeWidth: -1
        fillGradient: LinearGradient {
            x1: 0; y1: 0
            x2: glaze.upright ? 0 : glaze.width
            y2: glaze.upright ? glaze.height : 0
            GradientStop { position: 0; color: glaze.from }
            GradientStop { position: 0.55; color: glaze.mid }
            GradientStop { position: 1; color: glaze.to }
        }
        PathRectangle { width: glaze.width; height: glaze.height; radius: glaze.radius }
    }
}

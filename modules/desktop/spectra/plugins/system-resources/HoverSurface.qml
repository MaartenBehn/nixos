import QtQuick
import QtQuick.Shapes
import Spectra

Shape {
    id: root

    property bool atRight: false
    property real bodyY: Spectra.look.radiusNormal
    property real bodyHeight: 0
    property real radius: Spectra.look.radiusNormal
    property real fillet: Spectra.look.radiusNormal
    property color color: Spectra.look.surfaceColor(Spectra.look.barLevel)

    preferredRendererType: Shape.CurveRenderer

    readonly property string path: {
        if (width <= 0 || bodyHeight <= 0)
            return "";
        const x0 = 0;
        const y0 = bodyY;
        const x1 = width;
        const y1 = bodyY + bodyHeight;
        const c = Math.max(0, Math.min(radius, width / 2, bodyHeight / 2));
        const f = Math.max(0, Math.min(fillet, width / 2, bodyHeight / 2));
        const corners = [
            {
                inP: [x0, y0 - f],
                outP: [x0 + f, y0],
                r: f,
                sweep: 0
            },
            {
                inP: [x1 - c, y0],
                outP: [x1, y0 + c],
                r: c,
                sweep: 1
            },
            {
                inP: [x1, y1 - c],
                outP: [x1 - c, y1],
                r: c,
                sweep: 1
            },
            {
                inP: [x0 + f, y1],
                outP: [x0, y1 + f],
                r: f,
                sweep: 0
            }
        ];
        const p = q => q[0] + " " + q[1];
        let d = "M " + p(corners[0].outP);
        for (const k of [1, 2, 3, 0]) {
            const e = corners[k];
            d += " L " + p(e.inP);
            if (e.r > 0)
                d += " A " + e.r + " " + e.r + " 0 0 " + e.sweep + " " + p(e.outP);
        }
        return d + " Z";
    }

    transform: Scale {
        origin.x: root.width / 2
        xScale: root.atRight ? -1 : 1
    }

    ShapePath {
        fillColor: root.color
        strokeWidth: -1
        PathSvg {
            path: root.path
        }
    }
}

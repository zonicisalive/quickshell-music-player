import QtQuick
import "folio.js" as Folio

// A flat piece in a FolioSpace, placed by the matrix `place` with its own
// middle (or the point pivotX, pivotY, as shares of its size) at the origin.
Item {
    id: plane
    required property var space
    property var place: Folio.moved(0, 0, 0)
    property real pivotX: 0.5
    property real pivotY: 0.5
    // Kept apart from the view, which is what changes on every frame.
    readonly property var stand: Folio.chain([plane.place, Folio.moved(-plane.width * plane.pivotX, -plane.height * plane.pivotY, 0)])
    transform: Matrix4x4 {
        // The view times the stand, written out because it runs for every plane
        // on every frame. The plane is flat, so its own depth is left alone:
        // Qt Quick clips depth, and works out how wide to draw a letter's edge
        // from the matrix as a whole.
        matrix: {
            const v = plane.space?.view, m = plane.stand;
            if (!v)
                return Qt.matrix4x4();
            const a = m[0], b = m[1], c = m[3], d = m[4], e = m[5], f = m[7], g = m[8], h = m[9], i = m[11];
            return Qt.matrix4x4(
                v[0] * a + v[1] * d + v[2] * g, v[0] * b + v[1] * e + v[2] * h, 0, v[0] * c + v[1] * f + v[2] * i + v[3],
                v[4] * a + v[5] * d + v[6] * g, v[4] * b + v[5] * e + v[6] * h, 0, v[4] * c + v[5] * f + v[6] * i + v[7],
                0, 0, 1, 0,
                v[12] * a + v[13] * d + v[14] * g, v[12] * b + v[13] * e + v[14] * h, 0, v[12] * c + v[13] * f + v[14] * i + v[15]);
        }
    }
}

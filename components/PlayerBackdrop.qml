pragma ComponentBehavior: Bound

import QtQuick
import "../common"

// The cover filling its area. Another one fades in over the last once it has
// loaded. Hosts blur it with a layer, which is only drawn again during a fade.
Item {
    id: root
    property string source: ""
    property int pixels: 96

    property Image _front: null

    function _load(): void {
        fade.complete();
        if (root.source === "") {
            if (root._front)
                gone.restart();
            return;
        }
        gone.stop();
        const next = root._front === first ? second : first;
        next.opacity = 0;
        next.source = root.source;
        // It may have been there already.
        root._show(next);
    }
    function _show(image: Image): void {
        if (image === root._front || image.status !== Image.Ready || String(image.source) === "")
            return;
        image.z = 1;
        if (root._front)
            root._front.z = 0;
        fade.target = image;
        root._front = image;
        if (Appearance.animationsEnabled)
            fade.start();
        else
            image.opacity = 1;
    }
    onSourceChanged: root._load()
    Component.onCompleted: if (root.source !== "" && !root._front && String(first.source) === "") root._load()

    NumberAnimation {
        id: fade
        property: "opacity"; to: 1; duration: 900; easing.type: Easing.InOutSine
        onFinished: {
            const old = root._front === first ? second : first;
            old.opacity = 0;
            old.source = "";
        }
    }
    NumberAnimation {
        id: gone
        target: root._front
        property: "opacity"; to: 0; duration: 500; easing.type: Easing.InOutSine
        onFinished: {
            if (root._front)
                root._front.source = "";
            root._front = null;
        }
    }

    component Cover: Image {
        id: cover
        anchors.fill: parent
        opacity: 0
        visible: opacity > 0
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        smooth: true
        sourceSize.width: root.pixels
        sourceSize.height: root.pixels
        onStatusChanged: root._show(cover)
    }
    Cover { id: first }
    Cover { id: second }
}

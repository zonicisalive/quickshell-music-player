import QtQuick
import "../../common"

// Sings one word: stretches it for as long as it is held, throws it down and
// shakes it when it is shouted, brings it in slowly when it is soft.
QtObject {
    id: actor
    required property var page
    // One of the page's words; without one nothing moves.
    property var sungWord: null

    // 0..1 through the stretch.
    property real pull: 0
    // The snap back as a held word is let go: 1, then rings out.
    property real snap: 0
    // A shout: 1 as it lands, settling to 0, and how long it goes on shaking.
    property real hit: 0
    property real shake: 0
    property real force: 0
    // 0..1 as a soft word comes in; 1 for all others.
    property real veil: 1
    property real soft: 0

    readonly property real wide: 1 + ((actor.sungWord?.wide ?? 1) - 1) * actor.pull
    readonly property real tremble: actor.shake <= 0 ? 0 : Math.sin(actor.shake * 46) * actor.shake * actor.force
    // A long note wavers a little.
    readonly property real waver: holding.running ? Math.sin(actor.page.clock * 26) * 0.018 * (actor.sungWord?.hold ?? 0) : 0

    readonly property bool reached: actor.sungWord !== null && actor.page.pos + 0.03 >= actor.sungWord.t
    onReachedChanged: actor.act()
    Component.onCompleted: actor.act()

    function act(): void {
        const word = actor.sungWord;
        holding.stop();
        letGo.stop();
        landing.stop();
        shaking.stop();
        coming.stop();
        actor.snap = 0;
        actor.hit = 0;
        actor.shake = 0;
        actor.veil = 1;
        actor.pull = actor.reached ? 1 : 0;
        actor.soft = 0;
        if (!actor.reached || !actor.page.acting || !Appearance.animationsEnabled)
            return;
        const late = actor.page.pos - word.t;
        // Already sung when the page was opened here.
        if (late > Math.max(0.4, word.d))
            return;
        if (word.hold > 0) {
            holding.from = Math.min(1, late / word.d);
            holding.duration = Math.max(200, Math.min(4000, (word.d - late) * 950));
            holding.start();
        }
        if (late > 0.4)
            return;
        actor.force = Math.max(word.shout, actor.page.shoutNow());
        actor.soft = actor.force > 0 ? 0 : Math.max(word.soft, actor.page.softNow());
        if (actor.force > 0.15 && actor.page.moveStrength > 0) {
            landing.start();
            shaking.start();
            actor.page.knock(actor.force);
        }
        if (actor.soft > 0.15)
            coming.start();
    }

    property NumberAnimation holding: NumberAnimation {
        target: actor; property: "pull"; to: 1
        easing.type: Easing.OutSine
        onFinished: if (actor.page.moveStrength > 0) actor.letGo.start()
    }
    property SpringAnimation letGo: SpringAnimation {
        target: actor; property: "snap"; from: 1; to: 0
        spring: 5; damping: 0.16; epsilon: 0.01
    }
    property SpringAnimation landing: SpringAnimation {
        target: actor; property: "hit"; from: 1; to: 0
        spring: 4.5; damping: 0.24; epsilon: 0.005
    }
    property NumberAnimation shaking: NumberAnimation {
        target: actor; property: "shake"; from: 1; to: 0; duration: 420
    }
    property NumberAnimation coming: NumberAnimation {
        target: actor; property: "veil"; from: 0; to: 1; duration: 850
        easing.type: Easing.OutSine
    }
}

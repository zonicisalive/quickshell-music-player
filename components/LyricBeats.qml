import QtQuick
import "../common"

// What the lyric views hear, from the shared Cava spectrum: beats (a sudden jump
// of the bass above its recent average) and, when asked to follow the music, how
// strong this moment is for this song.
Item {
    id: beats

    // 0 stops the beats; otherwise scales how hard one hits.
    property real strength: 0
    // Also work out energy, tension and drops.
    property bool follow: false
    // Off while the view can't be seen.
    property bool awake: true
    onAwakeChanged: beats.forget()
    readonly property bool on: beats.awake && Appearance.animationsEnabled && (beats.strength > 0 || beats.follow)
    // 0..1, snaps up on a beat and decays.
    property real pulse: 0
    signal hit(real force)

    // 0 quiet .. 1 loud next to the last while of this song; 0.5 until known.
    property real energy: 0.5
    // Enough heard to go by.
    property bool heard: false
    // 0..1 while the level keeps climbing.
    property real tension: 0

    // Both are told anew four times a second and ease over to that.
    property real _energyTo: 0.5
    property real _tensionTo: 0
    // How often what is heard moves on, in ms. By a timer: with animations, which
    // in music never come to an end, everything would be drawn anew on every
    // refresh of the screen.
    property int pace: 16
    // Whoever has a timer going already calls step() from it instead: two timers
    // that take turns would have everything drawn twice as often.
    property bool led: false
    property double _struck: 0
    property real _from: 0
    property real _peak: 0
    readonly property bool _moving: beats._struck > 0 || (beats.on && (beats.energy !== beats._energyTo || beats.tension !== beats._tensionTo))
    property double _stepped: 0
    on_MovingChanged: beats._stepped = Date.now()
    Timer {
        interval: beats.pace
        repeat: true
        running: beats._moving && !beats.led
        onTriggered: beats.step(Date.now())
    }
    function step(now: double): void {
        if (beats._moving) {
            const share = 1 - Math.exp(-Math.max(0, Math.min(0.1, (now - beats._stepped) / 1000)) / 0.16);
            beats._stepped = now;
            const ease = (from, to) => Math.abs(to - from) < 0.004 ? to : from + (to - from) * share;
            beats.energy = ease(beats.energy, beats._energyTo);
            beats.tension = ease(beats.tension, beats._tensionTo);
            if (beats._struck > 0) {
                // Up in 40 ms, down in 280.
                const since = now - beats._struck, up = 1 - Math.min(1, since / 40), down = 1 - Math.min(1, Math.max(0, since - 40) / 280);
                beats.pulse = since < 40 ? beats._peak + (beats._from - beats._peak) * up * up : beats._peak * down * down * down;
                if (since >= 320)
                    beats._struck = 0;
            }
        }
    }
    // The bands a voice sits in, next to their own last few seconds: 1 is
    // usual, well over 1 is belted out, well under is hushed.
    property real voice: 1
    // The music has come back hard after holding back.
    signal drop()

    property real _average: 0
    property double _last: 0
    // The level, smoothed over ever longer times.
    property var _level: null
    property double _heardAt: 0
    property double _droppedAt: 0
    property double _toldAt: 0

    // A new song starts from nothing.
    function forget(): void {
        beats._level = null;
        beats.heard = false;
        beats._energyTo = beats.energy = 0.5;
        beats._tensionTo = beats.tension = 0;
        beats.voice = 1;
        beats._droppedAt = 0;
    }

    CavaProcess {
        id: source
        active: beats.on
    }

    Connections {
        target: source
        enabled: beats.on
        function onPointsChanged(): void {
            beats.read(source.points);
        }
    }

    function read(points: var): void {
        const count = points.length;
        if (count < 4)
            return;
        // Stereo output mirrors the left channel, so the lowest bands meet in
        // the middle; in mono they lead the list.
        const stereo = Config.options?.appearance?.cava?.stereo ?? true;
        const from = stereo ? Math.floor(count / 2) - 2 : 0;
        let sum = 0;
        for (let i = from; i < from + 4; i++)
            sum += points[Math.max(0, Math.min(count - 1, i))];
        const bass = sum / 4 / 1000;
        const average = beats._average;
        beats._average = average * 0.94 + bass * 0.06;
        const now = Date.now();
        // A real kick, well over the running level, and no faster than ~300 bpm.
        if (beats.strength > 0 && bass > 0.16 && bass > average * 1.3 + 0.04 && now - beats._last > 200) {
            beats._last = now;
            beats.strike(Math.min(1, (bass - average) * 2.5) * beats.strength);
        }
        if (beats.follow)
            beats.weigh(points, now);
    }

    function weigh(points: var, now: double): void {
        let sum = 0;
        for (let i = 0; i < points.length; i++)
            sum += points[i];
        const level = sum / points.length / 1000;
        const dt = Math.min(0.2, (now - beats._heardAt) / 1000);
        beats._heardAt = now;
        const had = beats._level;
        if (!had) {
            // Nothing to compare with until there is some sound.
            if (level > 0.02)
                beats._level = { age: 0, sing: 0, sung: 0, short: level, mid: level, long: level, slot: 0, sum: 0, count: 0, past: [] };
            return;
        }
        const age = had.age + dt;
        // Early on a "long" average is only as long as what has been heard.
        const ease = (value, time) => value + (level - value) * (1 - Math.exp(-dt / Math.min(time, Math.max(0.2, age))));
        const heard = { age: age, short: ease(had.short, 1.2), mid: ease(had.mid, 5), long: ease(had.long, 24),
                        slot: had.slot, sum: had.sum + level, count: had.count + 1, past: had.past };
        // The last 4.5 s as a list of eighths of a second.
        const slot = Math.floor(now / 125);
        if (slot !== had.slot) {
            heard.past = had.past.concat([heard.sum / heard.count]).slice(-36);
            heard.slot = slot;
            heard.sum = 0;
            heard.count = 0;
        }
        // About 300 to 3500 Hz.
        const stereo = Config.options?.appearance?.cava?.stereo ?? true;
        const middle = (points.length - 1) / 2;
        let voice = 0, bands = 0;
        for (let i = 0; i < points.length; i++) {
            const height = stereo ? Math.abs(i - middle) / (middle + 0.5) : i / points.length;
            if (height > 0.35 && height < 0.8) {
                voice += points[i];
                bands++;
            }
        }
        voice = voice / Math.max(1, bands) / 1000;
        heard.sing = had.sing + (voice - had.sing) * (1 - Math.exp(-dt / 0.1));
        heard.sung = had.sung + (voice - had.sung) * (1 - Math.exp(-dt / Math.min(6, Math.max(0.2, age))));
        beats.voice = heard.sung > 0.02 ? heard.sing / heard.sung : 1;
        beats._level = heard;

        // A drop: the last 3/4 s far above the seconds before it, which were
        // themselves below this song's usual level. Tuned on recorded music so
        // an ordinary loud bar doesn't count.
        const mean = list => list.reduce((sum, value) => sum + value, 0) / Math.max(1, list.length);
        const lately = slot !== had.slot && heard.past.length === 36 ? mean(heard.past.slice(-6)) : 0;
        const before = lately > 0 ? mean(heard.past.slice(0, 28)) : 0;
        if (age > 8 && now - beats._droppedAt > 12000 && lately > before * 1.65
                && before < heard.long * 0.9 && lately > heard.long * 1.15) {
            beats._droppedAt = now;
            beats._tensionTo = 0;
            beats._energyTo = 1;
            beats._toldAt = now;
            beats.drop();
            return;
        }
        if (now - beats._toldAt < 250 || age < 4)
            return;
        beats._toldAt = now;
        beats.heard = age > 8;
        const share = heard.short / Math.max(0.02, heard.long);
        beats._energyTo = heard.short < 0.015 ? 0 : Math.max(0, Math.min(1, 0.5 + (share - 1) * 1.3));
        beats._tensionTo = Math.max(0, Math.min(1, (heard.short / Math.max(0.02, heard.mid) - 1.12) * 3));
    }

    function strike(force: real): void {
        beats.hit(force);
        beats._from = beats.pulse;
        beats._peak = force;
        beats._struck = Date.now();
    }
}

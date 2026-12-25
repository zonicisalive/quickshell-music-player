pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property var options: ({
        media: {
            filterDuplicatePlayers: true,
            // Look of the lyrics: "folio" | "reel" | "cinematic" | "default"; see
            // components/lyricsProfiles.js. The style button steps through them.
            lyricsStyle: "folio",
            // Listen to the song and move its lyrics to where they are sung
            // (needs pw-record and numpy)
            lyricsAutoSync: true,
            lyricsCustomStyle: ({}),
            // Reel settings (see components/lyricsProfiles.js for the look ids):
            // camera strength "off" | "subtle" | "normal" | "strong"
            reelCamera: "normal",
            // react to the music's beats (needs cava): "off" | "light" | "strong"
            reelBeats: "light",
            // each look's own transitions, or "mixed" to vary them every line
            reelTransitions: "look",
            // lines per look; 0 changes only at pauses between sections
            reelLookChange: 4,
            // look ids to leave out of the rotation, e.g. ["follow", "comic"]
            reelDisabledLooks: [],
            // Folio settings. Page: "auto" turns dark for choruses | "light" | "dark"
            folioPage: "auto",
            // scene ids to leave out (see components/folio/folio.js)
            folioDisabledScenes: [],
            // how many lines a scene lasts at most
            folioSceneChange: 3,
            // "off" | "subtle" | "normal" | "strong"
            folioCamera: "normal",
            // react to the beat (needs cava): "off" | "light" | "strong"
            folioBeats: "light",
            // let how loud the music is move the page (needs cava)
            folioFollow: true,
            // carry a word over from one scene to the next
            folioJoins: true,
            // something to watch where nobody sings
            folioInterludes: true,
            // words act out how they are sung, with one accent colour
            folioActing: true,
            // Some words show what they mean, like "fire", "fall" and "heart"; the list
            // is at the top of components/folio/feel.js. Part of folioActing.
            folioFeelings: true,
            folioAccent: true,
            // paper grain and motion blur
            folioGrain: true,
            folioBlur: true,
            // Performance mode, for slow computers: 30 steps a second, no blur, less
            // trimming. "auto" (from the start with four processor threads or fewer,
            // else once it is seen not to keep up) | "on" | "off"
            folioLight: "auto",
            // Size of the lyrics in the full view: 0.4 to 2. The A- and A+ buttons
            // change it, and what they were left at is remembered.
            fullViewTextScale: 1.0
        },
        // The standalone runs cava in mono, lowest bands first.
        appearance: {
            cava: { stereo: false }
        },
        background: {
            widgets: {
                mediaControls: {
                    lyricsExpanded: false,
                    visualizerType: "wave",
                    visualizerPosition: "bottom"
                }
            }
        }
    })

    property bool ready: true
    // Bumped on every change, so bindings that read settings re-evaluate.
    property int revision: 0
    signal configChanged()

    // The settings the player itself remembers, by path. The rest is as set above.
    readonly property var remembered: ["media.fullViewTextScale"]
    property var _kept: ({})
    FileView {
        id: keptFile
        path: Quickshell.statePath("settings.json")
        blockLoading: true
        printErrors: false
    }
    Timer {
        id: keepSoon
        interval: 1000
        onTriggered: keptFile.setText(JSON.stringify(root._kept))
    }
    Component.onDestruction: if (keepSoon.running) keptFile.setText(JSON.stringify(root._kept))
    Component.onCompleted: {
        let kept = {};
        try {
            kept = JSON.parse(keptFile.text()) ?? {};
        } catch (e) {}
        for (const path of root.remembered) {
            if (typeof kept[path] === "number")
                root.setNestedValue(path, kept[path]);
        }
        keepSoon.stop();
    }

    function getNestedValue(path: string, defaultValue: var): var {
        void root.revision;
        const parts = path.split(".");
        let curr = root.options;
        for (const p of parts) {
            if (curr && typeof curr === "object" && p in curr) {
                curr = curr[p];
            } else {
                return defaultValue;
            }
        }
        return curr !== undefined ? curr : defaultValue;
    }

    function setNestedValue(path: string, value: var): void {
        const parts = path.split(".");
        let curr = root.options;
        for (let i = 0; i < parts.length - 1; i++) {
            const p = parts[i];
            if (!(p in curr) || typeof curr[p] !== "object") {
                curr[p] = {};
            }
            curr = curr[p];
        }
        curr[parts[parts.length - 1]] = value;
        if (root.remembered.includes(path)) {
            root._kept[path] = value;
            keepSoon.restart();
        }
        // The object was changed in place; tell the bindings that read it.
        root.revision++;
        root.optionsChanged();
        root.configChanged();
    }
}

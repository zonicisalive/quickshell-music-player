pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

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
            folioAccent: true,
            // paper grain and motion blur
            folioGrain: true,
            folioBlur: true,
            // Performance mode, for slow computers: 30 steps a second, no blur, less
            // trimming. "auto" (from the start with four processor threads or fewer,
            // else once it is seen not to keep up) | "on" | "off"
            folioLight: "auto"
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
        // The object was changed in place; tell the bindings that read it.
        root.revision++;
        root.optionsChanged();
        root.configChanged();
    }
}

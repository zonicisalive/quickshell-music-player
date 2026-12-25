# Quickshell Music Player

An animated MPRIS music player for Quickshell with synced lyrics set as moving type, from slow ballads to fast rap.

[![Folio lyrics playing in the player](assets/preview.webp)](assets/preview.mp4)

*Folio lyrics on a made-up song. Click for the full-quality video.*

## What it does

**Lyrics that keep time.** Lyrics are fetched from four sources at once: AMLL (word-by-word timing, matched by Spotify track ID), [lrcmux](https://lrcmux.dev) (Deezer, KuGou and YouTube Music, mostly word by word), LRCLIB and NetEase. The best answer wins. When LRCLIB holds several uploads of a song with different timings, the timing most of them agree on is used. Click any line to seek to it.

**Timing that fixes itself.** Many lyrics are the right words slightly early or late. The player listens to the song as it plays, works out how far off the lyrics are, and moves them to where they are sung. It takes up to a minute or so of singing, or about 20 seconds with the optional speech model, and the next time it starts from what it found. Nothing it hears is kept or sent anywhere. To set it by ear, point at the timer button in the lyrics or the full view: buttons for 0.1 s earlier, reset and 0.1 s later come out beside it (`[` and `]` in the full view, or scroll on the button). That counts for the song that is playing only.

**Folio.** Each part of a song gets a scene to suit how fast it is sung: words climbing stairs, standing on a horizon, printed, stamped, thrown or folding away. There are 124 scenes: 63 are in 3D, 46 of them small stories that build themselves as the line is sung (a train, a cable car, a roller coaster, a typewriter, a jack-in-the-box, a town that grows), 14 move letter by letter, 12 bend the ink like glass or water, and seven are made for fast rap, where the whole line is there early and stays readable. A line keeps its scene to the end. A chorus turns the page from paper to ink, and words act out how they are sung. About 250 of them also show what they mean: "fire" throws sparks, "falling" drops, "rain" rains (the list is at the top of `components/folio/feel.js`).

**Reel.** Lyrics play like a lyric edit, in 27 looks that rotate through each song: letters slammed down, scattered in, typed on or decoded, with a highlight that sweeps through each word at the speed it is sung.

**Cinematic and Theme.** Two scrolling sheets, one with a giant word behind the lines, one in the colours of the album art.

![Folio, Reel, Cinematic and Theme](assets/styles.webp)

**A full view.** The arrows button on the player puts the lyrics over the whole screen, with a player bar that leaves when nobody is using it.

![The full view](assets/full-view.webp)

**Light on slow computers.** Folio's lyrics take about 4 to 6% of one core on a Ryzen 5 7600X, and the player's small window about 160 MB of memory, half of it for graphics. Only the scene on screen is kept, with the next one built just before it is needed. If a computer can't keep up, a performance mode turns itself on; see [Slow computers](#slow-computers).

**It hears the beat.** With `cava` installed, Folio and Reel react to the kick, and Folio follows how loud the song is.

**A player that adapts.** The card takes its colours from the album art, morphs smoothly between the compact bar and the lyrics sheet, and its volume control adjusts the player's own audio stream rather than the whole system.

**Any MPRIS player.** Spotify, MPV, Firefox, Chrome, Brave, Amberol, Cider and anything else that speaks MPRIS2. Browser and video streams are recognised, so the player doesn't go looking for lyrics to a YouTube tutorial.

## Player layouts

| Preset | Layout |
|---|---|
| `ExpandingLyricsPlayer` | Compact card that expands into the lyrics (the one in the video) |
| `CompactPlayer` | Horizontal bar with track info and controls |
| `MinimalPlayer` | Low-profile widget for tight setups |
| `ClassicPlayer` | Traditional layout with volume and timeline |
| `VisualizerPlayer` | Audio visualizer built into the card |
| `AlbumArtPlayer` | Large artwork with track details over it |
| `LyricsPlayer` | Card given over to the lyrics |
| `LyricsSplitPlayer` | Artwork and controls beside the lyrics |
| `FullPlayer` | Everything at once |

## Requirements

- Quickshell 0.3.0 or later
- Qt 6 (`qt6-declarative`, `qt6-5compat`, `qt6-svg`)
- `playerctl`
- Python 3 (standard library only, for the lyrics fetcher)
- Material Symbols font, for the icons
- `cava` (optional, for the beat reaction)
- `python-numpy` and PipeWire's `pw-record` (optional, for lyrics that correct their own timing)
- A speech model on the graphics card (optional, finds the timing sooner): `python3 scripts/lyrics/letters.py install` downloads about 150 MB to `~/.local/share/qs-music-player-voice`. It needs [uv](https://docs.astral.sh/uv/), `curl` and a card with Vulkan

The display fonts the lyric themes use are bundled in `assets/fonts/lyrics/`, each with its licence file (SIL Open Font License, or Apache 2.0 for Permanent Marker).

## Install and run

```bash
git clone https://github.com/zonicisalive/quickshell-music-player.git
cd quickshell-music-player
qs -p .
```

The player opens in the top-right corner of the screen and follows whichever player is active. Click the cover to show or hide the lyrics; the buttons in the corner of the lyrics change the style and open the full view.

In the full view:

| Key | Does |
|---|---|
| Space | Play or pause |
| ← → | Seek |
| Shift + ← → | Previous or next song |
| + − 0 | Lyrics larger, smaller, normal |
| Esc | Close |

### Using it in your own Quickshell config

Copy `components/`, `presets/`, `services/`, `scripts/`, `common/` and `assets/` into your config, then:

```qml
import QtQuick
import Quickshell
import "presets"
import "services"

Item {
    width: 420
    height: player.lyricsExpanded ? 420 : 144

    ExpandingLyricsPlayer {
        id: player
        anchors.fill: parent
        player: MprisController.activePlayer
    }

    // Only needed for the full-view button
    MediaFullView {}
}
```

## Configuration

Settings live in `common/Config.qml`, under `media`:

| Option | Values | What it changes |
|---|---|---|
| `lyricsStyle` | `"folio"`, `"reel"`, `"cinematic"`, `"default"` | Lyric style at start (the style button steps through them) |
| `lyricsAutoSync` | `true`, `false` | Listen to the song and correct the lyrics' timing |
| `folioPage` | `"auto"`, `"light"`, `"dark"` | Page colour; `"auto"` turns dark for choruses |
| `folioSceneChange` | a number of lines | How long a scene lasts at most |
| `folioDisabledScenes` | list of scene ids | Scenes left out, for example `["ribbon", "drum"]` |
| `folioCamera` | `"off"`, `"subtle"`, `"normal"`, `"strong"` | How much the page moves |
| `folioBeats` | `"off"`, `"light"`, `"strong"` | How hard Folio reacts to the beat |
| `folioFollow`, `folioJoins`, `folioInterludes`, `folioActing`, `folioFeelings`, `folioAccent`, `folioGrain`, `folioBlur` | `true`, `false` | Parts of Folio to switch off; `common/Config.qml` says what each does |
| `fullViewTextScale` | `0.4` to `2` | Size of the lyrics in the full view. The A− and A+ buttons change it, and it is remembered |
| `folioLight` | `"auto"`, `"on"`, `"off"` | Performance mode for slow computers: 30 steps a second, no motion blur and less trimming. `"auto"` turns it on from the start on processors with four threads or fewer, and elsewhere within seconds of the page not keeping up |
| `reelCamera` | `"off"`, `"subtle"`, `"normal"`, `"strong"` | How much the Reel camera pushes and punches |
| `reelBeats` | `"off"`, `"light"`, `"strong"` | How hard Reel reacts to the beat |
| `reelTransitions` | `"look"`, `"mixed"` | Each look's own transitions, or a different entrance and exit every line |
| `reelLookChange` | a number of lines, or `0` | How long a look lasts; `0` changes it only at pauses between sections |
| `reelDisabledLooks` | list of look ids | Looks left out of the rotation, for example `["follow", "comic"]` |

Folio scene ids are in `components/folio/folio.js` and `components/folio/kit.js`. The scenes in `kit.js` are recipes of a line or two, and the 3D stories in `components/folio/stage.js` and `plays.js` are two short functions each, so a new one needs no new QML. Between two 3D scenes one camera goes from the first to the second; the ways it can take are in `components/folio/cross.js`. Only the scene on screen is loaded, and the next one is built about a second before it is needed. Reel look ids, and everything else a look is made of, are in `components/lyricsProfiles.js`. The file documents every field, so a new theme or Reel look only needs an entry there.

### Slow computers

`folioLight` is `"auto"` to begin with: performance mode is on from the start on processors with four threads or fewer, such as a laptop i3. If it still can't keep up, the page is also drawn at two thirds of its size and without grain. If playback still isn't smooth, set these in `common/Config.qml`:

- `folioLight: "on"` for performance mode from the start.
- `folioBeats: "off"` and `folioFollow: false` so that Folio doesn't react to the sound.
- `lyricsAutoSync: false` to stop listening for the lyrics' timing.

The optional speech model isn't needed, and is best left out on a computer with little memory.

Colours, rounding, type sizes and animation speed are set in `common/Appearance.qml`:

- `fontSizeScale` scales all text.
- `animationsEnabled` turns every transition off.
- `colors` is the fallback palette for when there's no album art to take colours from.

## Project layout

```
quickshell-music-player/
├── shell.qml                  Standalone launcher
├── presets/                   The nine player layouts and the full view
├── components/
│   ├── PlayerBase.qml         Player state, artwork and seeking
│   ├── PlayerLyrics.qml       Synced lyric sheet and the lyric themes
│   ├── KineticLyrics.qml      Reel lyric view
│   ├── FolioLyrics.qml        Folio lyric view
│   ├── folio/                 The Folio scenes and their shaders
│   ├── lyricsProfiles.js      Lyric themes and Reel looks
│   └── ...                    Artwork, info, controls, progress
├── services/
│   ├── LyricsService.qml      Lyrics lookup and timing
│   └── MprisController.qml    Active player and stream volume
├── scripts/lyrics/
│   ├── lyrics.py              AMLL, lrcmux, LRCLIB and NetEase fetcher
│   ├── sync.py, voices.py     Hears how early or late the lyrics are
│   └── letters.py             The optional speech model
├── common/                    Theme tokens, shared widgets, settings, cava
└── assets/                    Preview video and lyric fonts
```

## License

MIT. See [LICENSE](LICENSE). Bundled fonts keep their own licences, next to each font in `assets/fonts/lyrics/`.

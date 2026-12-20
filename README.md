# thOnk_0+2 for macOS

An independent reconstruction of the granular audio processor by Arjen van der Schoot / Audio Ease, with the original interface by =cw4t7abs. See [Copyright and reuse](NOTICE.md) for attribution and licensing status.

## Using thOnk

1. Click **Load a sound file**, choose **File → Load** (⌘O), or click either Thonk button before loading a source. **Play** auditions the source.
2. Choose a score and click **Thonk** (Return). The original console displays render progress. **Stop** or Escape finishes early and keeps the rendered portion.
3. **Play** or Space plays and pauses the result. Click the In file or Out file name to switch between the two. Each remembers its position. Drag in the time field to seek, use the arrow keys to move ten seconds, or press Escape to rewind.
4. **Save** (⌘S) copies the exact result to a stereo 16-bit AIFF. Cancelling the save leaves playback and the result intact.

The current result is temporary. Save it before loading another file, completing a new render or quitting. Thonk can produce a different result on every run. The app stays open after rendering and saving.

Core Audio decodes the input at its native rate. The app averages channels to mono using floating point and renders stereo 16-bit AIFF at the source rate. The original wrapping mix can distort on loud input. A temporary mono file and a temporary output file need free space on disk. Saving copies the finished file and only replaces the destination when copying succeeds. The app refuses to replace the source.

## Build and verification

Run `./build.sh` on a Mac with Apple command line tools. The ad hoc signed universal app targets macOS 11 and later. It has no third-party runtime dependencies. Run `bash test.sh` for full score renders using generated mono audio. Run `python3 formats.py` afterward for stereo format checks with ffmpeg, afconvert and Rosetta on Apple silicon.

The original application is © 1996–1999 Arjen van der Schoot / Audio Ease. Interface by =cw4t7abs. This is an independent reconstruction from the supplied compiled application. The original PICT graphics, menu and strings are in art. AppKit draws the classic frame, text and popup face. The original Quit, About and Thonk are part of the main photograph and use their separate pressed pictures. Play and Save reuse the original Quit frame. The upper Thonk uses PICT 1004 and 1005. The time field uses the original description box texture. The open and save panels and menu tracking use macOS.

The generated scores.inc contains native C++ translations of the PowerPC score, breakpoint, interpolation and grain scheduling routines. Engine.hpp implements the memory and math helpers, random source, resampling, cosine envelopes, stereo mix and file handling. Results are randomized. Sample-for-sample equivalence to the 1999 app has not been established.

The recovery directory holds the one-time extraction and translation tools. They are unnecessary for regular builds. Run them from that directory if regenerating, with an art directory there. Copy regenerated art and scores.inc to the project root. Extraction uses The Unarchiver's XADMaster, Capstone 5 and ImageMagick.

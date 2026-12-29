#!/usr/bin/env python3
"""Gets the free songs of the repository: audio/free_music/*.ogg and CREDITS.md beside them.

    python tools/make_free_music.py [folder for the downloads]

Every song was put on OpenGameArt by its artist under CC0 or Creative Commons Attribution (CC BY), so it may be passed
on, also in a build of the game, as long as the credits go with it. Not in this list: anything "non-commercial",
"no derivatives" (setting the loudness is a change) or uploaded by somebody other than the artist.

Needs ffmpeg. Songs already made are skipped; delete one to make it again.
"""
import re
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

import make_music

OUT = Path(__file__).resolve().parent.parent / "audio" / "free_music"
PAGE = "https://opengameart.org/content/"
FILES = "https://opengameart.org/sites/default/files/"
BOX = "of_far_different_nature_-_loop_box_4_cc-by_-_ogg_files.zip"
BOX_PAGE = "funky-house-bass-heavy-dnb-orchestral-dreamy-pads-hard-electro-loop-box-4"
CC0 = ("CC0 1.0", "https://creativecommons.org/publicdomain/zero/1.0/")
BY3 = ("CC BY 3.0", "https://creativecommons.org/licenses/by/3.0/")
BY4 = ("CC BY 4.0", "https://creativecommons.org/licenses/by/4.0/")

# (title, artist, licence, page, file, start of its name in a zip or "", seconds of intro a race skips)
SONGS = [
    ("Another Step Back", "Of Far Different Nature", BY4, BOX_PAGE, BOX, "Another Step Back", 8),
    ("Liquid Flame", "Of Far Different Nature", BY4, BOX_PAGE, BOX, "Liquid Flame", 14),
    ("Windfish", "Of Far Different Nature", BY4, BOX_PAGE, BOX, "Windfish", 0),
    ("Null Function", "congusbongus", BY4, "null-function", "null_function.ogg", "", 14),
    ("System Daemon", "congusbongus", BY3, "system-daemon", "system_daemon.ogg", "", 22),
    ("Subterrain", "congusbongus", CC0, "subterrain", "subterrain.mp3", "", 22),
    ("Krull Dimension", "1thermidor226", BY3, "1thermidor226-krull-dimension-instrumental-0", "krull_dimension_instrumental.mp3", "", 46),
    ("Hyper Ultra-Racing", "cynicmusic", CC0, "hyper-ultra-racing", "AugustUltraAmbience.mp3", "", 6),
    ("Hypnotic Chill", "cynicmusic", CC0, "hypnotic-chill-extended-4-minute-mix", "2010_June_HypnoticChill_17.mp3", "", 62),
    ("Sounds of Wales", "3k m", BY3, "music-for-video-games",
        "Drum%26Bass%20chill%20out%20sounds%20of%20wales%20%28Proyecto%20de%20Drum%26Bass%206%29.mp3", "", 6),
    ("Yesterday's Future", "aoka", BY4, "yesterdays-future", "balls.ogg", "", 30),
    ("Passing Timeline", "Tricks & Traps", CC0, "free-rhythm-game-music-pack-1", "8_passing_timeline.wav", "", 38),
    ("Final Hour", "isaiah658", CC0, "final-hour", "Final-Hour-isaiah658.ogg", "", 0),
    ("Black Diamond", "Joth", CC0, "black-diamond", "Black%20Diamond.mp3", "", 0),
]


def fetch(song, folder):
    file, inside = song[4], song[5]
    path = folder / re.sub(r"%[0-9A-F]{2}", "_", file)
    if not path.exists():
        part = path.with_name(path.name + ".part")
        subprocess.run(["curl", "-sSf", "--retry", "4", "-C", "-", "-o", str(part), FILES + file], check=True)
        part.replace(path)
    if not inside:
        return path
    with zipfile.ZipFile(path) as z:
        name = next(n for n in z.namelist() if f"- {inside}" in n)
        out = folder / (inside + Path(name).suffix)
        out.write_bytes(z.read(name))
    return out


def credits():
    lines = ["# The songs in this folder", "",
             "Each was published on OpenGameArt by its artist. Changed here: loudness and file format. "
             "`tools/make_free_music.py` makes this folder.", "",
             "| Song | Artist | Licence |", "|---|---|---|"]
    for title, artist, licence, page, *_ in SONGS:
        lines.append(f"| [{title}]({PAGE}{page}) | {artist} | [{licence[0]}]({licence[1]}) |")
    (OUT / "CREDITS.md").write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def main():
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(tempfile.mkdtemp())
    folder.mkdir(parents=True, exist_ok=True)
    OUT.mkdir(parents=True, exist_ok=True)
    for song in SONGS:
        title, artist, licence, page, _file, _inside, skip = song
        out = OUT / (make_music.file_name(artist, title) + ".ogg")
        if out.exists():
            print("there     ", out.name)
            continue
        gain = make_music.convert(fetch(song, folder), out, title, artist, skip, {"license": licence[1], "contact": PAGE + page})
        print(f"made       {out.name}  ({gain:+.1f} dB)", flush=True)
    credits()


if __name__ == "__main__":
    main()

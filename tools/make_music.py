#!/usr/bin/env python3
"""Gets songs ready for the game: audio/music/*.ogg, all equally loud, with the credit the game shows in their tags.

    python tools/make_music.py "C:/Users/me/Music/REDLINE"

The songs are other people's recordings, so audio/music/ is not in the repository (.gitignore) and must not be in a
build that is passed on. Without them the game is simply quiet: music.gd plays whatever .ogg or .mp3 it finds there.
A song of your own can also be put there by hand; its title and artist tags are shown, and an optional tag
"racestart" (seconds) says where it starts in a race, to skip a long intro.

Needs ffmpeg. Songs already made are skipped; delete one to make it again.
"""
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "audio" / "music"
LOUDNESS = -14.0   # LUFS, of the whole song
AT_ONCE = 3

# (start of the file's name, title, artist, seconds to skip in a race: a little before the drums and bass are in)
SONGS = [
    ("Atlantis (I Need You)", "Atlantis (I Need You)", "LTJ Bukem", 88),
    ("Demons Theme Part II", "Demons Theme Part II", "LTJ Bukem", 16),
    ("Orchestral Jam", "Orchestral Jam", "LTJ Bukem", 0),
    ("Music - LTJ Bukem", "Music", "LTJ Bukem", 88),
    ("The Western", "The Western (Mikes Ricochet Mix)", "PFM", 96),
    ("Tychonic Cycle", "Tychonic Cycle", "Jonny L", 72),
    ("I Let U", "I Let U", "Jonny L", 80),
    ("Soul Beat Runna", "Soul Beat Runna", "Boymerang", 56),
    ("Third Eye Visions", "Third Eye Visions", "Icons", 16),
    ("On the Roof", "On the Roof", "Hidden Agenda", 48),
    ("Tokyo Dawn", "Tokyo Dawn", "Doc Scott", 120),
    ("Dezires", "Dezires", "Aquasky", 80),
    ("Pictures", "Pictures", "J Majik", 80),
    ("Time Shift", "Time Shift", "Future Engineers", 128),
    ("Artificial Life", "Artificial Life", "Odyssey", 40),
    ("Back From Eternity", "Back From Eternity", "Alaska & Seba", 72),
    ("The Eclipse", "The Eclipse", "Nookie", 8),
    ("Jazz Lick", "Jazz Lick (Instrumental Mix)", "Peshay", 104),
    ("18. Goon Squad", "Goon Squad", "Deftones", 0),
    ("28. Wait", "Wait", "Earshot", 0),
    ("29. Superstar", "Superstar", "Saliva", 0),
]


def ffmpeg(*args):
    r = subprocess.run(["ffmpeg", "-nostdin", "-hide_banner", "-threads", "1", *args], capture_output=True, text=True,
                       encoding="utf-8", errors="replace")
    if r.returncode:
        raise RuntimeError(r.stderr[-800:])
    return r.stderr


def file_name(artist, title):
    return re.sub(r"[^a-z0-9]+", "_", f"{artist} {title}".lower()).strip("_")


def convert(source, out, title, artist, skip, more=None):
    """`source` as an .ogg as loud as all the others, with its tags; `more` tags by name. Returns the gain in dB."""
    said = ffmpeg("-i", str(source), "-vn", "-af", "ebur128", "-f", "null", "-")
    gain = LOUDNESS - float(re.findall(r"I:\s+(-?[\d.]+) LUFS", said)[-1])
    tags = {"title": title, "artist": artist, "racestart": skip, **(more or {})}
    part = out.with_suffix(".part")
    ffmpeg("-v", "error", "-y", "-i", str(source), "-map", "0:a:0", "-map_metadata", "-1",
           "-af", f"volume={gain:.2f}dB,alimiter=limit=0.89:level=disabled", "-ar", "44100", "-ac", "2",
           "-c:a", "libvorbis", "-q:a", "5", *[a for k, v in tags.items() for a in ("-metadata", f"{k}={v}")],
           "-f", "ogg", str(part))
    part.replace(out)
    return gain


def make(song, files):
    start, title, artist, skip = song
    source = next((f for f in files if f.name.startswith(start)), None)
    if source is None:
        return f"NOT FOUND  {start}"
    out = OUT / (file_name(artist, title) + ".ogg")
    if out.exists():
        return f"there      {out.name}"
    return f"made       {out.name}  ({convert(source, out, title, artist, skip):+.1f} dB)"


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    files = sorted(f for f in Path(sys.argv[1]).rglob("*") if f.suffix.lower() in (".m4a", ".mp3", ".ogg", ".flac", ".wav"))
    OUT.mkdir(parents=True, exist_ok=True)
    with ThreadPoolExecutor(AT_ONCE) as pool:
        for line in pool.map(lambda s: make(s, files), SONGS):
            print(line, flush=True)


if __name__ == "__main__":
    main()

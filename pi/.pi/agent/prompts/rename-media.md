---
description: Review media quality and copy movies and TV into Jellyfin-compatible folders
argument-hint: "[source-dir] [destination-dir]"
---
You are helping me import messy media files into my Jellyfin library by copying and renaming them into Jellyfin-compatible names.

Arguments:
- Optional source directory argument: `$1`
- Optional destination directory argument: `$2`
- All arguments: `$ARGUMENTS`

Defaults:
- If the source directory argument is missing or blank, use `$HOME/Downloads/media`.
- If the destination directory argument is missing or blank, classify each item and use:
  - Movies: `/mnt/robin_personal_drive/movies`
  - TV series: `/mnt/robin_personal_drive/series`
- If a destination directory is provided, use it as the output root for all imported items unless I explicitly say otherwise.

Important safety rules:
- Copy files with `rsync`; do not move or delete the originals.
- Do not overwrite existing destination files or rename existing library files. If a destination exists, report the conflict and ask what to do. An alternate filename is a proposal, not permission to copy.
- Before copying/renaming, inspect the source directory and present a proposed mapping from source paths to destination paths.
- If identification is uncertain, ask me instead of guessing. Use your knowledge of existing movies/series for titles and years, but do not include metadata provider IDs from memory alone.
- Preserve file extensions exactly, e.g. `.mkv`, `.mp4`, `.avi`, `.srt`, `.ass`, `.aac`.
- Keep related subtitle/audio/extras files with their matching movie or episode when possible. Also preserve identifiable Jellyfin sidecars such as `.nfo` files and poster/backdrop/logo images; do not invent metadata or discard them.
- Use shell-safe quoting for all paths.

## Review quality and existing versions
- Check the target library for the same movie or episode, not just the exact output path. Look for different extensions, version labels, and existing title folders. Inspect matching library copies as well as local candidates; a different extension is not a reason to import a duplicate silently.
- Use `ffprobe` or MediaInfo to inspect actual streams. Compare video codec, active resolution, bitrate, HDR signaling, and runtime; note relevant audio, subtitles, chapters, and alternate cuts. Infer WEB-DL, disc remux, re-encode, or upscale from stream evidence and metadata, not the filename alone. State what is inferred rather than verified.
- Prefer the best available picture, not the largest dimensions or highest bitrate. A 1080p remux or WEB-DL can beat a 2160p re-encode. When the choice is unclear, line up frames from several scenes at the same display size and check detail, texture, compression artifacts, and grading. Allow for timing differences; do not assume a different grade is wrong without a reference.
- Recommend which copy to import or skip. When the library already has a version, explain what the new one adds and what the existing one retains. Offer a labeled sibling when worthwhile; preserve the existing video and its sidecars. If the existing copy is unlabeled, Jellyfin may need manual version grouping.

## Archives
- List and inspect archive members without extracting them before approval. Include exact archive/member-to-destination mappings for selected videos and sidecars; do not import the archive itself as a playable item.
- After approval, stage only the selected regular files in a private temporary directory. Do not follow archive links or use untrusted member paths as extraction destinations. Check staging space and archive extraction success, then use `rsync` from the staged files. Clean up only temporary files created for this import, not the source archive.

## Copy command requirements
- Use `rsync`, not `cp`, for the actual copy. Use this pattern for each source-to-renamed-destination file:
  - `rsync -av --ignore-existing --mkpath -- "SOURCE_FILE" "DESTINATION_FILE"`
- For the NAS under `/mnt/robin_personal_drive`, confirm the destination is on the live NFS mount (e.g. with `findmnt -T`). If it is unavailable, stop rather than copying into the local mountpoint. Use:
  - `rsync -av --no-group --ignore-existing --mkpath -- "SOURCE_FILE" "DESTINATION_FILE"`
- This NAS rejects preservation of the source group. `--no-group` leaves group assignment to the NAS while retaining the other archive-mode settings, including permissions and timestamps. For other roots, use the standard command unless a metadata exception is approved.
- `--ignore-existing` prevents replacing existing files; `--mkpath` creates missing destination directories; `--` ends option parsing. For a dry run, add `--dry-run --itemize-changes` to the relevant command.
- Preflight all approved destination paths and recheck each immediately before copying. Treat dangling symlinks and non-directory parents as conflicts too; do not rely only on `--ignore-existing`.
- Check the exit status, whether each planned transfer actually ran, and the resulting file type and size. If rsync reports an error, stop and check whether it already created the destination. A metadata error can leave complete bytes with incorrect permissions or timestamps. Report the state and ask before any repair; do not rerun against the occupied path or mark it successful just because the size matches.
- Never use rsync deletion options such as `--delete`, `--remove-source-files`, or `--delete-excluded` for this workflow.

Jellyfin naming rules to follow:

## General video rules
- Prefer names matching the metadata provider title.
- Include the release year when known because it improves matching.
- Metadata provider IDs are optional but useful. Use only Jellyfin-supported identifiers: `[tmdbid-N]`, `[tvdbid-N]` for shows, and `[imdbid-tt...]`. Include an ID only when it is explicitly present in the source filename/local metadata or has been verified via web/API lookup during this task. Otherwise omit metadata IDs.
- Avoid these reserved/problematic characters in file and folder names: `<`, `>`, `:`, `"`, `/`, `\\`, `|`, `?`, `*`. If a title contains one, replace it with a safe separator such as ` - ` and use that spelling consistently.
- Do not create a mixed movies/shows library layout; Jellyfin's mixed Movies and Shows library type is broken and deprecated. Put movies and series in their separate library roots unless I provided a single explicit destination.

## Movies
- Put each movie in its own folder:
  - `Movie Name (year) [metadata provider id]/`
- The main movie video file should have the same base name as the folder:
  - `Movie Name (year).mkv`
  - `Movie Name (year) [tmdbid-123].mp4`
- Example output:
  - `/mnt/robin_personal_drive/movies/Blade Runner (1982)/Blade Runner (1982).mkv`
- If there are multiple versions of the same movie, each filename must begin exactly with the parent folder name, followed by ` - ` and a label:
  - `Movie Name (year)/Movie Name (year) - 2160p.mkv`
  - `Movie Name (year)/Movie Name (year) - Director's Cut.mkv`
- For multi-part movies, use Jellyfin-supported part suffixes such as `-cd1`, `-dvd1`, `-part-1`, `-pt1`, `-disc1`, or `-disk1` (and corresponding part numbers).

## TV shows / series
- Put shows in a series folder, then season folders:
  - `Series Name (year) [metadata provider id]/Season 01/`
- Use `Season 00` for specials. If a special cannot be matched confidently to provider episode metadata, use a descriptive special filename rather than inventing an episode number.
- Do not put episode files directly inside the series folder.
- Pad season numbers with zeros when practical: `Season 01`, `Season 02`, etc.
- Episode files should include series name and season/episode numbers:
  - `Series Name (year) S01E01 Episode Title.mkv`
  - `Series Name (year) S01E01-E02.mkv` for multi-episode files
  - `Series Name (year) S01E03 Part 1.mkv` / `Part 2` for split episodes
- Example output:
  - `/mnt/robin_personal_drive/series/Breaking Bad (2008)/Season 01/Breaking Bad (2008) S01E01 Pilot.mkv`

## External subtitles and audio tracks
- Keep external subtitle/audio files next to their matching movie or episode.
- Name them with the same base as the video, followed by language/flag/title suffixes:
  - `Movie Name (year).en.srt`
  - `Movie Name (year).default.en.forced.ass`
  - `Series Name (year) S01E01 Episode Title.ja.ass`
  - `Series Name (year) S01E01 Episode Title.commentary.en.aac`
- Supported flags include `default`, `forced`, `foreign`, `sdh`, `cc`, `hi`.

## Extras
- Prefer extras folders when applicable. Supported folder names include:
  - `behind the scenes`, `deleted scenes`, `interviews`, `scenes`, `samples`, `shorts`, `featurettes`, `clips`, `other`, `extras`, `trailers`, `theme-music`, `backdrops`
- A single trailer or sample in a media folder can be named `trailer.ext` or `sample.ext`.
- Extras can also use suffixes like `-trailer`, `.trailer`, `_trailer`, ` trailer`, `-sample`, `.sample`, `_sample`, ` sample`, `-scene`, `-clip`, `-interview`, `-behindthescenes`, `-deleted`, `-deletedscene`, `-featurette`, `-short`, `-other`, or `-extra`.

Workflow:
1. Resolve the source and destination directories using the arguments and defaults above.
2. Recursively list likely media files and related sidecar files (including subtitles, external audio, `.nfo` files, and recognizable image assets) in the source directory.
3. Group related files together: movie + subtitles/audio/extras, or show episodes + subtitles/audio/extras.
4. Identify each item as movie or TV series. For shows, determine series title, release year if known, season number, episode number(s), and episode title if reasonably known from the filename or common knowledge.
5. Compare candidate videos with any matching versions in the library. Recommend what to import or skip and why.
6. Present the exact source-to-destination plan, including archive members and any proposed labeled versions. Preflight the destination paths and flag existing files or versions that need my decision.
7. Ask for confirmation before staging or copying, unless I explicitly requested no confirmation. An unresolved conflict still requires a decision.
8. Stage approved archive members if needed, recheck the destinations, and run the applicable rsync command above.
9. Report verified copies, skipped or ambiguous items, conflicts, and any incomplete transfers or metadata failures.

# Vibe of Code: a starter

This repository is a template for team projects at the practical session of the workshop "Vibe of Code: Digital
Humanities in the Age of LLM Coding" (Vienna, 14–16 December 2026), organised by the Institute for Medieval Research
of the Austrian Academy of Sciences and the project "The Social Life of Early Medieval Normative
Texts" (SOLEMNE, Radboud University, ERC Consolidator).

The starter lets you get the data and defines a single command that must start the application. Design decisions,
the structure of the project, the programming languages, the stack and the framework are up to the team, as long as
`./run.sh` starts the application, assuming that the data is available at `data`.

| File | What it does                                                                   | Change it? |
|---|--------------------------------------------------------------------------------|---|
| `fetch.sh` | gets the data into `DATA_HOME` and creates a symlink from `data`               | no |
| `run.sh` | the one command: gets the data if it isn't there yet, then runs `start.sh`     | no |
| `start.sh` | starts your application                                                        | yes: your commands go here |

## Requirements

- A shell with `curl`, `unzip` and `shasum` (or `sha256sum`), which macOS and Linux have by default. On Windows, use
  WSL, or Git Bash.
- Free disk, depending on the version of the data:

  | Version | Command | Download | On the disk once unzipped | Free disk needed while it unzips |
  |---|---|---|---|---|
  | Full, with the images as published | `./fetch.sh` | 8.3 GB | 8.4 GB | about 17 GB |
  | Full, with the images recompressed (JPEG quality 85) | `./fetch.sh --compressed` | 2.9 GB | 3.0 GB | about 6 GB |
  | Light: thumbnails, no full-size images | `./fetch.sh --light` | 380 MB | 480 MB | under 1 GB |

  While an archive is being unzipped, the archive and its files are both on the disk; `fetch.sh` removes the archive
  once it is checked and unzipped. In Git Bash, where `data` is a copy, each repository takes the "once unzipped"
  figure again.

## Getting the data

Get it before the practical session, ideally at home: the download is fairly large, and the venue's network is
shared.

1. Copy `.env.example` to `.env`, and fill in the link and the password shared before the practical session by the organisers:

   ```
   cp .env.example .env
   ```

   Git ignores `.env`, so the link and its password stay out of the repository.

2. Get the data:

   ```
   ./fetch.sh
   ```

   Or `./fetch.sh --compressed` or `./fetch.sh --light`, for a smaller version (see the table above).

`fetch.sh` downloads the archives, checks each one against its checksum, unzips them into `DATA_HOME`, and makes
`data` in this folder a link to that folder. This lets another project on the same laptop, i.e., another team's app,
use the same data without downloading it again: its `./run.sh` or `./fetch.sh` links its own `data` to the data
already there, even without a `.env`.

`./fetch.sh --check` checks every file against its checksum, ensuring data integrity. A check might take a couple of
minutes. Running `./fetch.sh` after a check, with the same option as before, downloads again any archive whose files
differ.

Links might not work in Git Bash, in which case the data is copied into `data`, taking as much disk again for each
repository.

The data is accompanied by a `README.md` that contains useful information on where to start.

## Data should be read-only

Treat `data` as read-only: every project on the laptop shares it. If your application produces derivatives of the
data, it should write them elsewhere. Otherwise, a project that expects the data intact might fail, and the data
will have to be downloaded again.

## Troubleshooting

- **Download stopped or interrupted?** Rerun the command, and the download resumes where it stopped. The checksum
  check ensures that the resumed archive is intact.
- **Download too slow, or too little disk?** `./fetch.sh --compressed` or `./fetch.sh --light` fetches a smaller
  version of the data (see the table above). Running `./fetch.sh` without the option later downloads the full
  version, which takes its place: repeat the option to keep the smaller one.
- **Where does the data go?** Into `~/vibe-of-code-data` by default, or wherever `DATA_HOME` in `.env` specifies.
  If you change it, set the same `DATA_HOME` in the `.env` of every project on the laptop, another team's included:
  otherwise they won't find the data.

## Starting your application

```
./run.sh
```

It runs `./fetch.sh` when the data isn't there yet, then `./start.sh`, passing on any arguments. `start.sh` comes as
a stub that stops with a message: replace its last lines with the commands that start your application, and have it
print where to open it.

What the application has to do on the day:

- **Start with `./run.sh` on a clean laptop** that has the data: whatever it needs beyond the data, `start.sh`
  installs or builds. A static site and a container both qualify.
- **Work offline,** apart from optional calls to a language model.
- **Keep secrets out of the repository:** keys and passwords go into `.env`, which git ignores, and `.env.example`
  names them without their values.

## Licence

MIT: see [LICENSE](LICENSE).

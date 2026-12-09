# Vibe of Code: a starter

This repository is a template for team projects at the practical session of the workshop "Vibe of Code: Digital Humanities in the Age of LLM Coding" (Vienna, 14–16 December 2026), organised by the Institute for Medieval Research of the Austrian Academy of Sciences and the ERC Consolidator project "The Social Life of Early Medieval Normative Texts" (SOLEMNE, Radboud University).

The starter allows to get the data and defines a single command that must strat the application. Design decisions, the structure of the project, programming languages used, the stack and framework are up to the team as long as `./run.sh` starts the application assuming that the data is available at `data`. 

| File | What it does                                                                   | Change it? |
|---|--------------------------------------------------------------------------------|---|
| `fetch.sh` | gets the data into `DATA_HOME` and creates a symlink from `data`               | no |
| `run.sh` | the one command: gets the data if it not isn't there yet, then runs `start.sh` | no |
| `start.sh` | starts your application                                                        | yes: your commands go here |

## Requirements

- A shell with `curl`, `unzip` and `shasum` (or `sha256sum`), by default in macOS and Linux. On Windows, use WSL, or Git
  Bash.
- Free disk: the data takes about 8.5 GB once unzipped, and as much again while an archive is being unzipped, so
  about 18 GB free. The light version (below) needs less than 1 GB.

## Getting the data

The download is fairly large, and the venue's network is shared.

1. Copy `.env.example` to `.env`, and fill in the link and the password from the organisers' mail:

```
cp .env.example .env
```

   Git ignores `.env`, so the link and its password stay out of the repository.

2. Get the data:

```
./fetch.sh
```

`fetch.sh` downloads the archives, checks each one against its checksum, unzips them into `DATA_HOME`, and makes `data` in this folder a link to that folder. This configuration allows to run another project, which uses the same data, without redownloading it: `./run.sh` or
  `./fetch.sh` check whether the data is linked to `data` wherever it is stored physically. 

`./fetch.sh --check` checks every file against its checksum ensuring data integrity. A check might take a couple of minutes. Running another `./fetch.sh` after a check downloads whatever data differs.

Links might not work in Git Bash, in which case the data will be copied taking double the space.

The data is accompanied by a `README.md` that contains useful information on where to start.

## Data should be read-only
Treat `data` as read-only. If your application changes data files or produces derivatives of the data, they should be written elsewhere. Otherwise, you might be unable to run the project that expects the data intact and will have to redownload it.

## Troubleshooting
- **Download stopped or interrupted?** Rerun the command, and the download resumes where it stopped. Checksum check ensures data integrity. 
- **Download is too slow?** `./fetch.sh --light` fetches a smaller version of the data. Running `./fetch.sh` later will add a full version beside it.
- **Where does the data go by default?** Wherever the `DATA_HOME` in `.env` specifies. Default `~/vibe-of-code-data`.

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

# Vibe of Code: the starter

Each team's repository at the workshop "Vibe of Code: Digital Humanities in the Age of LLM Coding" (Vienna, 14–16
December 2026) starts from this one. The workshop is organised by the Institute for Medieval Research of the Austrian
Academy of Sciences and the ERC Consolidator project "The Social Life of Early Medieval Normative Texts" (SOLEMNE,
Radboud University).

The starter gets the workshop's data and gives your application one command to start with. It prescribes nothing
else: no language, no framework, no folder layout. What you build, and how, is up to your team.

| File | What it does | Change it? |
|---|---|---|
| `fetch.sh` | gets the data into `data` | no |
| `run.sh` | the one command: gets the data when it isn't there yet, then runs `start.sh` | no |
| `start.sh` | starts your application | yes: your commands go here |

## What you need

- A shell with `curl`, `unzip` and `shasum` (or `sha256sum`). macOS and Linux have them; on Windows, use WSL, or Git
  Bash.
- Free disk: the data takes about 8.5 GB once unzipped, and as much again while an archive is being unzipped, so
  about 18 GB free. The light version (below) needs less than 1 GB.

## Getting the data

Do it at home, before Wednesday: the download is large, and the venue's network is shared.

1. Copy `.env.example` to `.env`, and fill in the link and the password from the organisers' mail:

   ```
   cp .env.example .env
   ```

   Git ignores `.env`, so the link and its password stay out of the repository.

2. Get the data:

   ```
   ./fetch.sh
   ```

`fetch.sh` downloads the archives, checks each one against its checksum, unzips them into `~/vibe-of-code-data`, and
makes `data` in this folder a link to that folder. The data comes with a `README.md`, which describes it: start
there.

- **It stopped halfway?** Run it again: the download resumes where it stopped.
- **A slow line?** `./fetch.sh --light` gets the smaller version of the data where there is one. A plain
  `./fetch.sh` later adds the rest.
- **Another repository on the same laptop,** such as another team's, uses the same folder: its `./run.sh` or
  `./fetch.sh` links its `data` there and downloads nothing, even without a `.env`.
- **Checking again:** `./fetch.sh --check` checks every file against its checksum, which takes a minute or two. The
  next `./fetch.sh` downloads again whatever differs.
- **Another place for the data:** set `DATA_HOME` in `.env`.
- **In Git Bash,** links don't work, so `data` is a copy, which takes as much disk again. WSL avoids that.

Treat `data` as read-only: every repository on the laptop shares it. Your application writes its own files
elsewhere.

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

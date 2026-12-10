#!/usr/bin/env bash
# Gets the workshop's data. It downloads the archives in the SURFdrive folder that the link shares, checks each one
# against the folder's SHA256SUMS, unzips it into one folder for this laptop, and makes ./data a link to that folder.
# Every repository on the laptop shares that folder, and an archive that is already there isn't downloaded again.

set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./fetch.sh [--compressed | --light] [LINK [PASSWORD]]
       ./fetch.sh --check

  (no link)          the link and its password from .env (DATA_LINK, DATA_PASSWORD); without them, ./data is
                     linked to the data already on this laptop
  LINK [PASSWORD]    a link and its password given here, in place of those in .env
  --compressed       the version of an archive with its images recompressed, where the folder has one (its name
                     ends in -compressed): all the data, in less disk
  --light            the smaller version of an archive where the folder has one (its name ends in -light)

Without either option, an archive's full version, which also replaces a compressed or light one fetched before.
  --check            checks every unzipped file against its package's checksums.tsv; downloads nothing

The data goes into ~/vibe-of-code-data, or the folder DATA_HOME names in .env.
EOF
}

say() { printf '%s\n' "$*"; }
die() { printf 'fetch.sh: %s\n' "$*" >&2; exit 1; }

cd "$(dirname "$0")"

# A setting: from the environment, else from the last line of .env that sets it, without quotes around it.
setting() {
  local value
  value=$(printenv "$1" || true)
  if [ -z "$value" ] && [ -f .env ]; then
    value=$(tr -d '\r' < .env | sed -n "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*//p" | tail -n 1)
    value=${value%"${value##*[![:space:]]}"}
    case $value in
      \"*\") value=${value#\"}; value=${value%\"} ;;
      \'*\') value=${value#\'}; value=${value%\'} ;;
    esac
  fi
  printf '%s' "$value"
}

if command -v shasum >/dev/null 2>&1; then
  sha256() { shasum -a 256 "$@"; }
elif command -v sha256sum >/dev/null 2>&1; then
  sha256() { sha256sum "$@"; }
else
  die "needs shasum or sha256sum"
fi
for tool in curl unzip; do
  command -v "$tool" >/dev/null 2>&1 || die "needs $tool"
done

version=
check=no
link=
password=
from_command_line=no
while [ $# -gt 0 ]; do
  case $1 in
    --compressed | --light)
      [ -z "$version" ] || [ "$version" = "-${1#--}" ] || die "choose --compressed or --light, not both"
      version=-${1#--}
      ;;
    --check) check=yes ;;
    -h | --help) usage; exit 0 ;;
    -*) die "unknown option $1 (see ./fetch.sh --help)" ;;
    *)
      if [ $from_command_line = no ]; then
        link=$1
        from_command_line=yes
      elif [ -z "$password" ]; then
        password=$1
      else
        die "too many arguments (see ./fetch.sh --help)"
      fi
      ;;
  esac
  shift
done
if [ $from_command_line = no ]; then
  link=$(setting DATA_LINK)
  password=$(setting DATA_PASSWORD)
fi

home=$(setting DATA_HOME)
home=${home:-$HOME/vibe-of-code-data}
case $home in
  "~") home=$HOME ;;
  "~/"*) home=$HOME/${home#"~/"} ;;
esac
records=$home/.fetched
downloads=$home/.downloads

# Each archive unzipped here has a record in $records: its checksum and the folders it unzipped into.
has_records() { [ -n "$(ls -A "$records" 2>/dev/null)" ]; }
record_of() { printf '%s/%s' "$records" "$(printf '%s' "$1" | tr '/' '%')"; }

# Makes ./data a link to $home. Where links don't work (Git Bash on Windows), ln makes a copy instead; such a copy is
# replaced when the data has changed.
link_data() {
  if [ -L data ]; then
    [ "$(readlink data)" = "$home" ] && return 0
    rm data
  elif [ -d data ]; then
    [ -d data/.fetched ] || die "./data is a folder of its own: move it away, then run ./fetch.sh again"
    diff -r -q "$records" data/.fetched >/dev/null 2>&1 && return 0
    say "Replacing ./data, a copy of $home, with the current data."
    rm -rf data
  elif [ -e data ]; then
    die "./data is a file: move it away, then run ./fetch.sh again"
  fi
  ln -s "$home" data
  if [ ! -L data ]; then
    say "Links don't work here, so ./data is a copy of $home: it takes as much disk again."
  fi
}

# Checks the files of every package unzipped here against the package's checksums.tsv (its columns path and sha256).
# A package that fails loses its record, so that the next ./fetch.sh downloads it again.
check_packages() {
  local record sum folders folder failed=no output
  has_records || die "nothing to check in $home: run ./fetch.sh first"
  for record in "$records"/*; do
    read -r sum folders < "$record"
    for folder in $folders; do
      if [ ! -f "$home/$folder/checksums.tsv" ]; then
        say "$folder: no checksums.tsv, so not checked"
        continue
      fi
      if output=$(cd "$home/$folder" && tr -d '\r' < checksums.tsv | awk -F'\t' '
            NR == 1 { for (i = 1; i <= NF; i++) { if ($i == "path") p = i; if ($i == "sha256") s = i }; next }
            p && s { print $s "  " $p }' | sha256 -c --quiet 2>&1); then
        say "$folder: every file matches its checksum"
      else
        say "$folder: some files differ from their checksums:"
        printf '%s\n' "$output" | head -n 5
        rm -f "$record"
        failed=yes
      fi
    done
  done
  if [ $failed = yes ]; then
    die "run ./fetch.sh to download what differs again"
  fi
}

if [ $check = yes ]; then
  check_packages
  exit 0
fi

if [ -z "$link" ]; then
  if has_records; then
    link_data
    say "No link in .env: ./data is linked to the data already on this laptop, in $home."
    exit 0
  fi
  die "no link: copy .env.example to .env and fill in DATA_LINK and DATA_PASSWORD from the organisers' mail"
fi

# The link is https://<site>/s/<token> (or .../index.php/s/<token>); the folder it shares is read over WebDAV, with
# the token as the user name and the link's password as the password.
link=${link%/}
case $link in
  http://*/s/* | https://*/s/*) ;;
  *) die "the link should look like https://surfdrive.surf.nl/s/<token>, not $link" ;;
esac
token=${link##*/s/}
token=${token%%[?#]*}
case $token in
  "" | *[!A-Za-z0-9]*) die "the link should look like https://surfdrive.surf.nl/s/<token>, not $link" ;;
esac
site=${link%/s/*}
site=${site%/index.php}
dav=$site/public.php/webdav

# Downloads a file of the shared folder into OUTPUT, and prints the HTTP status. With a third argument, it resumes
# a partial download and shows its progress. The token and password reach curl on its standard input, so they don't
# show in the list of processes.
get() {
  local login
  login=$(printf '%s' "$token:$password" | sed 's/[\\"]/\\&/g')
  if [ $# -gt 2 ]; then
    printf 'user = "%s"\n' "$login" | curl --config - --location --retry 3 --progress-bar \
      --continue-at - --write-out '%{http_code}' --output "$2" "$dav/$1"
  else
    printf 'user = "%s"\n' "$login" | curl --config - --location --retry 3 --silent --show-error \
      --write-out '%{http_code}' --output "$2" "$dav/$1"
  fi
}

refused() {
  case $1 in
    401 | 403) die "SURFdrive refused the link or its password: check them (DATA_LINK and DATA_PASSWORD in .env)" ;;
    404) die "SURFdrive has no $2 behind this link: check the link, or tell the organisers" ;;
    *) die "SURFdrive answered $1 for $2" ;;
  esac
}

mkdir -p "$records" "$downloads"
sums=$downloads/SHA256SUMS
status=$(get SHA256SUMS "$sums") || die "could not reach $site: check the network"
[ "$status" = 200 ] || refused "$status" SHA256SUMS

zips=$(tr -d '\r' < "$sums" | awk 'NF != 2 { exit 1 } $2 ~ /\.zip$/ { print $2 }') ||
  die "SHA256SUMS has lines it can't read: tell the organisers"
[ -n "$zips" ] || die "the shared folder lists no archives in its SHA256SUMS: tell the organisers"
for zip in $zips; do
  case $zip in
    /* | *..* | *[!A-Za-z0-9._/-]*) die "unexpected name in SHA256SUMS: $zip" ;;
  esac
done

listed() { printf '%s\n' "$zips" | grep -Fqx -- "$1"; }
expected() { tr -d '\r' < "$sums" | awk -v name="$1" '$2 == name { print $1 }' | tail -n 1; }
# Whether the archive, as SHA256SUMS has it now, is unzipped here.
fetched() { [ -f "$(record_of "$1")" ] && [ "$(cut -d' ' -f1 < "$(record_of "$1")")" = "$(expected "$1")" ]; }
matches() { [ "$(sha256 "$2" | cut -d' ' -f1)" = "$(expected "$1")" ]; }

# Downloads an archive and checks it. A download that stopped is resumed; when a resumed one doesn't match (the
# archive changed meanwhile), it is downloaded once more from the start.
download() {
  local zip=$1 file=$2 resumed=no status
  [ -s "$file" ] && resumed=yes
  say "Downloading $zip"
  status=$(get "$zip" "$file" resume) || die "the download of $zip stopped: run ./fetch.sh again to resume it"
  case $status in
    200 | 206 | 416) ;;
    *) rm -f "$file"; refused "$status" "$zip" ;;
  esac
  matches "$zip" "$file" && return 0
  rm -f "$file"
  if [ $resumed = yes ]; then
    say "$zip has changed since the download began: downloading it again from the start"
    download "$zip" "$file"
    return
  fi
  die "$zip differs from its checksum in SHA256SUMS, so it was removed: run ./fetch.sh again"
}

# An archive can come in versions that unzip into the same folder, from the most complete: <name>.zip, the full one;
# <name>-compressed.zip, its images recompressed; <name>-light.zip, without the full-size images. This laptop takes one
# version of each: the one --compressed or --light asks for where the folder has it, else the full one. A version that
# isn't listed with its full one is an archive of its own.
versions() { printf '%s\n' "$1.zip" "$1-compressed.zip" "$1-light.zip"; }

for zip in $zips; do
  stem=${zip%.zip}
  name=$stem
  case $stem in
    *-compressed | *-light)
      if listed "${stem%-*}.zip"; then
        name=${stem%-*}
      fi
      ;;
  esac
  wanted=$name$version.zip
  listed "$wanted" || wanted=$name.zip
  [ "$zip" = "$wanted" ] || continue
  more_complete=
  for other in $(versions "$name"); do
    [ "$other" = "$zip" ] && break
    if fetched "$other"; then
      more_complete=$other
      break
    fi
  done
  if [ -n "$more_complete" ]; then
    case $more_complete in
      *-compressed.zip) say "$zip: not needed, the compressed archive is here" ;;
      *) say "$zip: not needed, the full archive is here" ;;
    esac
    continue
  fi
  if fetched "$zip"; then
    say "$zip: already here"
    continue
  fi
  file=$downloads/$(basename "$zip")
  download "$zip" "$file"
  folders=$(unzip -Z1 "$file" | awk -F/ 'NF > 1 { print $1 }' | sort -u | tr '\n' ' ')
  unzip -q -o "$file" -d "$home" || die "could not unzip $zip: is there enough free disk?"
  printf '%s %s\n' "$(expected "$zip")" "$folders" > "$(record_of "$zip")"
  rm -f "$file"
  for other in $(versions "$name"); do
    [ "$other" = "$zip" ] || rm -f "$(record_of "$other")"
  done
  say "$zip: checked and unzipped into $home"
done

link_data
say "The data is in ./data, a link to $home."

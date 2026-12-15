#!/usr/bin/env bash
# Gets the workshop's data. The link is to files.tsv in a folder on Google Drive, which lists the folder's files with
# their checksums and Drive IDs. It downloads the archives listed there, checks each one against its checksum, unzips
# it into one folder for this laptop, and makes ./data a link to that folder. Every repository on the laptop shares
# that folder, and an archive that is already there isn't downloaded again. A SURFdrive link, with its password
# (DATA_PASSWORD, or after the link), works the same way, with the folder's SHA256SUMS.

set -euo pipefail

usage() {
  cat <<'EOF'
Usage: ./fetch.sh [--small] [LINK]
       ./fetch.sh --check

  (no link)          the link from .env (DATA_LINK); without it, ./data is linked to the data already on this
                     laptop
  LINK               a link given here, in place of the one in .env
  --small            the small version of an archive, without the full-size images, where the folder has one
                     (its name ends in -small)
  --check            checks every unzipped file against its package's checksums.tsv; downloads nothing

Without --small, the full version, which also replaces a small one fetched before.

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

small=no
check=no
link=
password=
from_command_line=no
while [ $# -gt 0 ]; do
  case $1 in
    --small) small=yes ;;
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
  die "no link: copy .env.example to .env and fill in DATA_LINK from the organisers' mail"
fi

link=${link%/}
not_this_link() {
  die "the link should look like https://drive.google.com/file/d/<ID>/view, as in the organisers' mail, not $link"
}
case $link in
  https://drive.google.com/*/folders/*)
    die "this is the link to a whole folder on Google Drive: put the link from the organisers' mail in DATA_LINK"
    ;;
  https://drive.google.com/*/file/d/* | https://drive.google.com/file/d/*)
    route=google
    file_id=${link#*/file/d/}
    file_id=${file_id%%[/?#]*}
    ;;
  https://drive.google.com/*'?id='* | https://drive.google.com/*'&id='*)
    route=google
    file_id=$(printf '%s' "$link" | sed -n 's/.*[?&]id=\([^&#]*\).*/\1/p')
    ;;
  http://*/s/* | https://*/s/*) route=surfdrive ;;
  *) not_this_link ;;
esac

if [ $route = google ]; then
  # A file on Google Drive is downloaded by its ID from Google's public address, without signing in; confirm=t skips
  # the page that warns of files too large for a virus scan. The tests point GOOGLE_DRIVE_DOWNLOAD at localhost.
  case $file_id in
    "" | *[!A-Za-z0-9_-]*) not_this_link ;;
  esac
  drive=$(printenv GOOGLE_DRIVE_DOWNLOAD || true)
  drive=${drive:-https://drive.usercontent.google.com/download}
  site="Google Drive"
  list=files.tsv
else
  # The link is https://<site>/s/<token> (or .../index.php/s/<token>); the folder it shares is read over WebDAV, with
  # the token as the user name and the link's password as the password.
  token=${link##*/s/}
  token=${token%%[?#]*}
  case $token in
    "" | *[!A-Za-z0-9]*) not_this_link ;;
  esac
  site=${link%/s/*}
  site=${site%/index.php}
  dav=$site/public.php/webdav
  list=SHA256SUMS
fi

# Downloads a file of the SURFdrive folder into OUTPUT, and prints the HTTP status. With a third argument, it resumes
# a partial download and shows its progress. The token and password reach curl on its standard input, so they don't
# show in the list of processes.
surfdrive_get() {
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

# Whether a download is a web page: Google answers a file it won't give with one, and the status 200.
web_page() {
  local start
  case $2 in
    text/html*) return 0 ;;
  esac
  start=$(LC_ALL=C head -c 64 "$1" 2>/dev/null | LC_ALL=C tr -d '\000-\040' | LC_ALL=C tr 'A-Z' 'a-z')
  case $start in
    '<!doctype'* | '<html'*) return 0 ;;
  esac
  return 1
}

# The same for the folder on Google Drive: files.tsv by the link's ID, the other files by theirs in files.tsv. A web
# page in place of a file is removed, so that it isn't resumed, and its status is "quota" when Google limits the
# file's downloads, else "page". When a resumed download gets the whole file again, not its rest, it starts over.
google_get() {
  local id=$file_id address answer status type
  [ "$1" = files.tsv ] || id=$(id_of "$1")
  case $id in
    "" | *[!A-Za-z0-9_-]*) die "files.tsv gives no usable ID for $1: tell the organisers" ;;
  esac
  address="$drive?id=$id&export=download&confirm=t"
  if [ $# -gt 2 ]; then
    answer=$(curl --location --retry 3 --progress-bar --continue-at - \
      --write-out '%{http_code} %{content_type}' --output "$2" "$address") || {
      status=$?
      [ $status = 33 ] || return $status
      rm -f "$2"
      answer=$(curl --location --retry 3 --progress-bar --write-out '%{http_code} %{content_type}' \
        --output "$2" "$address") || return $?
    }
  else
    answer=$(curl --location --retry 3 --silent --show-error --write-out '%{http_code} %{content_type}' \
      --output "$2" "$address") || return $?
  fi
  status=${answer%% *}
  type=${answer#* }
  case $status in
    206 | 416) ;;
    *)
      if [ -f "$2" ] && web_page "$2" "$type"; then
        if grep -i -q -e quota -e 'too many users have viewed or downloaded' "$2"; then
          status=quota
        else
          status=page
        fi
        rm -f "$2"
      fi
      ;;
  esac
  printf '%s' "$status"
}

get() {
  if [ $route = google ]; then
    google_get "$@"
  else
    surfdrive_get "$@"
  fi
}

refused() {
  if [ $route = google ]; then
    case $1 in
      page) die "Google Drive gave a web page, not $2: the file isn't shared with everyone who has the link, or is" \
        "gone. Check the link, or tell the organisers" ;;
      quota) die "Google Drive won't give $2 now: it has been downloaded too often for today. Try again later," \
        "or ask the organisers" ;;
      404) die "Google Drive has no $2 behind this link: check the link, or tell the organisers" ;;
      *) die "Google Drive answered $1 for $2" ;;
    esac
  fi
  case $1 in
    401 | 403) die "SURFdrive refused the link or its password: check them (DATA_LINK and DATA_PASSWORD in .env)" ;;
    404) die "SURFdrive has no $2 behind this link: check the link, or tell the organisers" ;;
    *) die "SURFdrive answered $1 for $2" ;;
  esac
}

mkdir -p "$records" "$downloads"
# The folder's checksums, in SHA256SUMS's form whichever the route. On Google Drive they come from files.tsv, whose
# columns are name, sha256 and id; its checksums are those of SHA256SUMS on SURFdrive.
sums=$downloads/SHA256SUMS
table=$downloads/files.tsv
id_of() {
  tr -d '\r' < "$table" | awk -F'\t' -v name="$1" '
    NR == 1 { for (i = 1; i <= NF; i++) if ($i == "id") c = i; next }
    c && $1 == name { print $c }' | tail -n 1
}
if [ $route = google ]; then
  status=$(get files.tsv "$table") || die "could not reach Google Drive: check the network"
  [ "$status" = 200 ] || refused "$status" files.tsv
  tr -d '\r' < "$table" | awk -F'\t' '
    NR == 1 {
      for (i = 1; i <= NF; i++) { if ($i == "name") n = i; if ($i == "sha256") s = i }
      if (!n || !s) exit 1
      next
    }
    NF { print $s "  " $n }' > "$sums" || die "files.tsv has lines it can't read: tell the organisers"
else
  status=$(get SHA256SUMS "$sums") || die "could not reach $site: check the network"
  [ "$status" = 200 ] || refused "$status" SHA256SUMS
fi

zips=$(tr -d '\r' < "$sums" | awk 'NF != 2 { exit 1 } $2 ~ /\.zip$/ { print $2 }') ||
  die "$list has lines it can't read: tell the organisers"
[ -n "$zips" ] || die "the shared folder lists no archives in its $list: tell the organisers"
for zip in $zips; do
  case $zip in
    /* | *..* | *[!A-Za-z0-9._/-]*) die "unexpected name in $list: $zip" ;;
  esac
done

listed() { printf '%s\n' "$zips" | grep -Fqx -- "$1"; }
expected() { tr -d '\r' < "$sums" | awk -v name="$1" '$2 == name { print $1 }' | tail -n 1; }
# Whether the archive, as the folder's checksums have it now, is unzipped here.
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
  die "$zip differs from its checksum in $list, so it was removed: run ./fetch.sh again"
}

# An archive can come in two versions that unzip into the same folder: <name>.zip, the full one, and
# <name>-small.zip, without the full-size images. This laptop takes one of them: the small one with --small, where
# the folder has it, else the full one. A small version that isn't listed with its full one is an archive of its own.
versions() { printf '%s\n' "$1.zip" "$1-small.zip"; }

for zip in $zips; do
  stem=${zip%.zip}
  name=$stem
  case $stem in
    *-small)
      if listed "${stem%-small}.zip"; then
        name=${stem%-small}
      fi
      ;;
  esac
  wanted=$name.zip
  if [ $small = yes ] && listed "$name-small.zip"; then
    wanted=$name-small.zip
  fi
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
    say "$zip: not needed, the full archive is here"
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

#!/usr/bin/env bash
# Your team's part: the commands that start your application. ./run.sh runs this file once the data is in ./data.
#
# Replace the two lines at the end with whatever your application needs: install what it uses, build it, start it,
# and print where to open it. For instance, for a static site:
#
#   echo "Open http://localhost:8000"
#   python3 -m http.server 8000 --directory site
#
# README.md says what the application may rely on.

set -euo pipefail
cd "$(dirname "$0")"

echo "start.sh doesn't start anything yet: put the commands that start your application into it." >&2
exit 1

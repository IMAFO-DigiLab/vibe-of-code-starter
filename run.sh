#!/usr/bin/env bash
# The one command that starts the application: it gets the data first when ./data doesn't hold it yet (./fetch.sh),
# then runs ./start.sh, the team's part. Leave this file as it is; the commands that start the application go into
# start.sh.

set -euo pipefail
cd "$(dirname "$0")"

if [ -z "$(ls -A data/.fetched 2>/dev/null)" ]; then
  ./fetch.sh
fi
exec ./start.sh "$@"

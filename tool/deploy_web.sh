#!/usr/bin/env bash
# Builds the MediConnect web app and publishes it at
#   https://mediconnect-4d773.web.app/app/
# next to the privacy, delete-account and verify pages.
# Run from the project folder in Git Bash:   bash tool/deploy_web.sh
set -e
SITE="../medi_connect_verify_site"

# Git Bash turns "/app/" into "C:/Program Files/Git/app/" unless told not to.
MSYS_NO_PATHCONV=1 flutter build web --release --base-href /app/

rm -rf "$SITE/public/app"
mkdir -p "$SITE/public/app"
cp -r build/web/. "$SITE/public/app/"

cd "$SITE"
firebase deploy --only hosting
echo
echo "Live at: https://mediconnect-4d773.web.app/app/"

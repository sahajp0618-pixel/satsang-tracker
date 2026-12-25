#!/bin/bash
# Prints guide.html to dist/How-to-install-Antardrashti.pdf (needs Google Chrome).
set -euo pipefail; cd "$(dirname "$0")/../.."; mkdir -p dist; T="$(mktemp -d)"
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --user-data-dir="$T" --allow-file-access-from-files --no-pdf-header-footer --print-to-pdf="$PWD/dist/How-to-install-Antardrashti.pdf" "file://${PWD// /%20}/mac/guide/guide.html" 2>/dev/null
rm -rf "$T"; echo "Built dist/How-to-install-Antardrashti.pdf"

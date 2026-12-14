#!/bin/bash
# Copies the web export into docs/ (GitHub Pages serves main:/docs).
set -e
cd "$(dirname "$0")"
rm -rf docs && mkdir docs && cp export/web/index.* docs/ && touch docs/.nojekyll
rm -f docs/*.import

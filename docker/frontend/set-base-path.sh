#!/bin/sh
#
# Lets the VUE frontend run below a path prefix, e.g. https://example.org/ad-dev/.
# The frontend uses root paths (/ad/, /exist/apps/, /image-proxy, /temple,
# /socket.io/); this prefixes them. Fails if a path is no longer found, so a
# changed frontend breaks the build instead of the site.
#
# Usage, in the frontend source directory: set-base-path.sh <prefix>
#   prefix: empty (site root) or /path without trailing slash
set -eu

base=$1
case "$base" in
    "" | /*[!/]) ;;
    *) echo "Base path must be empty or start with / and not end with /: '$base'" >&2; exit 1 ;;
esac

# $1 file, $2 text to find, $3 replacement (both literal; must not contain #)
replace() {
    if ! grep -qF -- "$2" "$1"; then
        echo "set-base-path: '$2' not found in $1" >&2
        exit 1
    fi
    find=$(printf '%s' "$2" | sed 's/[][\.*^$/]/\\&/g')
    sed -i "s#$find#$3#g" "$1"
}

replace vue.config.js "'/ad/'" "'$base/ad/'"
replace src/services/Api.js "baseURL: '/exist/apps/'" "baseURL: '$base/exist/apps/'"
replace src/components/Utilities/TextEditor/Plugins/ImagePlugin.js "'/exist/apps'" "'$base/exist/apps'"
replace src/components/Utilities/TextEditor/Plugins/ImagePlugin.js '`/image-proxy' "\`$base/image-proxy"
replace src/components/Utilities/AdTempleButton.vue '}/temple/views/' "}$base/temple/views/"
replace .env "VUE_APP_SOCKET_PATH=/socket.io/" "VUE_APP_SOCKET_PATH=$base/socket.io/"

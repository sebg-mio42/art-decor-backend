#!/bin/sh
# Builds the images with podman build instead of compose, with the build
# settings from .env (ARTDECOR_BASE_PATH, BUILD_*_PROXY, ARTDECOR_REPOSITORY,
# ARTDECOR_PACKAGES):
#   sh build.sh               # extra options go to each build, e.g. --no-cache
# Images: art-decor-exist, art-decor-proxy, art-decor-web, the images that
# docker-compose.yml starts (podman-compose up -d, without --build).

# Individual commands:
# podman build --network host --target exist -t art-decor-exist .
# podman build --network host --target proxy -t art-decor-proxy .
# podman build --network host --target web --build-arg ARTDECOR_BASE_PATH=/ad-dev -t art-decor-web .

set -eu
cd "$(dirname "$0")"

# value of a setting in .env, empty if not set
setting() {
    if [ -f .env ]; then sed -n "s/^$1=//p" .env | tr -d '\r' | tail -n 1; fi
}

# as in docker-compose.yml: host network, and the build proxy from .env
# replaces the shell's proxy settings (empty = direct)
build() {
    http=$(setting BUILD_HTTP_PROXY)
    https=$(setting BUILD_HTTPS_PROXY)
    no=$(setting BUILD_NO_PROXY)
    podman build --network host \
        --build-arg "http_proxy=$http" --build-arg "HTTP_PROXY=$http" \
        --build-arg "https_proxy=$https" --build-arg "HTTPS_PROXY=$https" \
        --build-arg "no_proxy=$no" --build-arg "NO_PROXY=$no" \
        "$@" .
}

# package settings only when set, otherwise the Dockerfile defaults apply
build_exist() {
    repository=$(setting ARTDECOR_REPOSITORY)
    packages=$(setting ARTDECOR_PACKAGES)
    if [ -n "$repository" ]; then set -- "$@" --build-arg "ARTDECOR_REPOSITORY=$repository"; fi
    if [ -n "$packages" ]; then set -- "$@" --build-arg "ARTDECOR_PACKAGES=$packages"; fi
    build --target exist -t art-decor-exist "$@"
}

build_exist "$@"
build --target proxy -t art-decor-proxy "$@"
build --target web -t art-decor-web --build-arg "ARTDECOR_BASE_PATH=$(setting ARTDECOR_BASE_PATH)" "$@"

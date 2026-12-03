# syntax=docker/dockerfile:1
#
# ART-DECOR Release 3 server, set up as in
# https://docs.art-decor.org/administration/setupmaintain/ ("Release 3 only").
# Build context: this directory (docker/).
#
# Build targets, used by docker-compose.yml:
#   exist  eXist-db from the ART-DECOR installer, with the ART-DECOR packages
#          installed and the scheduler jobs configured
#   proxy  ART-DECOR HTTP proxy (Node.js, port 3000)
#   web    nginx serving the VUE frontend and routing to proxy and exist,
#          below ARTDECOR_BASE_PATH (e.g. /ad-dev; empty = site root)
#
# Behind a TLS-intercepting proxy, put its CA certificates (PEM, *.crt) into
# certs/. They are trusted by the build steps only, not by the images.

ARG JAVA_VERSION=11
ARG NODE_VERSION=22

# ---------------------------------------------------------------- eXist-db

FROM eclipse-temurin:${JAVA_VERSION}-jre AS exist-build

# extra CAs for curl and for Java (eXist-db downloads the packages)
RUN --mount=type=bind,source=certs,target=/tmp/certs \
    for cert in /tmp/certs/*.crt; do \
        [ -f "$cert" ] || continue; \
        cp "$cert" /usr/local/share/ca-certificates/; \
        keytool -importcert -noprompt -cacerts -storepass changeit -alias "$(basename "$cert")" -file "$cert"; \
    done \
 && update-ca-certificates

RUN apt-get update \
 && apt-get install -y --no-install-recommends curl expect \
 && rm -rf /var/lib/apt/lists/*

# ART-DECOR's build of the eXist-db installer
# (art-decor-exist-db-installer.tar.gz contains the same jar)
ARG EXIST_INSTALLER_URL=https://bitbucket.org/art-decor/art-decor-external-tools/raw/master/art-decor-exist-db-installer/6.4.1/exist-installer-6.4.1_20260310_artdecor.jar
ARG EXIST_INSTALLER_SHA256=0ccb2196adb38c95ba5116dea2270fc454a1c1fbff71007a7b655ea125c5f44c
RUN curl -fsSL -o /tmp/exist-installer.jar "$EXIST_INSTALLER_URL" \
 && if [ -n "$EXIST_INSTALLER_SHA256" ]; then \
        echo "$EXIST_INSTALLER_SHA256  /tmp/exist-installer.jar" | sha256sum -c -; \
    fi

# Install with a random admin password; docker-entrypoint.sh replaces it with
# EXIST_ADMIN_PASSWORD when a new database starts for the first time.
COPY exist/install-exist.exp /tmp/
RUN mkdir -p /opt/exist \
 && EXIST_ADMIN_PASSWORD="$(tr -dc 'A-Za-z0-9' < /dev/urandom | head -c 32)" \
 && export EXIST_ADMIN_PASSWORD \
 && expect /tmp/install-exist.exp /tmp/exist-installer.jar /opt/exist \
 && test -x /opt/exist/bin/startup.sh \
 && printf '%s' "$EXIST_ADMIN_PASSWORD" > /opt/exist/.bootstrap-password

# The packages from the docs, in an order that installs on an empty database:
# ART creates the data collections the API's dependencies expect, and the
# post-install scripts of DECOR core and the examples use API and ART modules.
# Then the extras the KBV production server has: DECOR services, ICD-10-GM and
# ATC data, and the HL7 International OID registry.
# More from the same repository, e.g. http://art-decor.org/ns/temple,
# http://art-decor.org/ns/fhir/4.0, LOINC:
# http://art-decor.org/ns/terminology-data/terminology-stable-loinc-data
ARG EXIST_REPOSITORY=https://exist-db.org/exist/apps/public-repo
ARG EXIST_PACKAGES="http://exist-db.org/apps/shared http://existsolutions.com/ns/jwt http://e-editiones.org/roaster"
ARG ARTDECOR_REPOSITORY=https://repository.art-decor.org/stable3
ARG ARTDECOR_PACKAGES="http://art-decor.org/ns/art http://art-decor.org/ns/api http://art-decor.org/ns/decor/core http://art-decor.org/ns/ada http://art-decor.org/ns/art-decor/system-services http://art-decor.org/ns/examples http://art-decor.org/ns/decor/services http://art-decor.org/ns/terminology-data/icd10-de-data http://art-decor.org/ns/terminology-data/atc-data http://art-decor.org/ns/tools/oids/hl7org"
COPY exist/install-packages.sh /tmp/
RUN EXIST_ADMIN_PASSWORD="$(cat /opt/exist/.bootstrap-password)" \
    EXIST_REPOSITORY="$EXIST_REPOSITORY" EXIST_PACKAGES="$EXIST_PACKAGES" \
    ARTDECOR_REPOSITORY="$ARTDECOR_REPOSITORY" ARTDECOR_PACKAGES="$ARTDECOR_PACKAGES" \
    sh /tmp/install-packages.sh \
 && rm -rf /opt/exist/logs/*

FROM eclipse-temurin:${JAVA_VERSION}-jre AS exist

RUN apt-get update \
 && apt-get install -y --no-install-recommends curl \
 && rm -rf /var/lib/apt/lists/* \
 && useradd --system --home-dir /opt/exist --shell /usr/sbin/nologin existdb

COPY --from=exist-build --chown=existdb:existdb /opt/exist /opt/exist

COPY exist/scheduler-jobs.xml /tmp/
RUN sed -i -e '/ART-DECOR Release 3 Jobs BEGIN/,/ART-DECOR Release 3 Jobs END/{' \
           -e '/ART-DECOR Release 3 Jobs END/r /tmp/scheduler-jobs.xml' \
           -e 'd' -e '}' /opt/exist/etc/conf.xml \
 && grep -q 'name="scheduled-refreshs"' /opt/exist/etc/conf.xml \
 && rm /tmp/scheduler-jobs.xml

COPY --chmod=755 exist/docker-entrypoint.sh /usr/local/bin/

# Heap and caches; the docs suggest cacheSize ~1/3 and collectionCache ~1/6 of the heap
ENV JAVA_OPTS="-Xmx4g -Dorg.exist.db-connection.cacheSize=1280M -Dorg.exist.db-connection.collectionCache=640M"

USER existdb
WORKDIR /opt/exist
EXPOSE 8877
ENTRYPOINT ["docker-entrypoint.sh"]
CMD ["/opt/exist/bin/startup.sh"]

# ---------------------------------------------------------------- sources

# HTTP proxy and VUE frontend from Bitbucket (branch or tag names). Cloned in a
# RUN step rather than with ADD, so the build proxy and the CA certificates
# apply. The clone is cached: rebuild with --no-cache to get newer commits.
FROM node:${NODE_VERSION} AS sources

ARG PROXY_GIT_REF=main
ARG FRONTEND_GIT_REF=master
RUN --mount=type=bind,source=certs,target=/tmp/certs \
    for cert in /tmp/certs/*.crt; do \
        [ -f "$cert" ] && cp "$cert" /usr/local/share/ca-certificates/; \
    done; \
    update-ca-certificates > /dev/null \
 && git clone --depth 1 --branch "$PROXY_GIT_REF" \
        https://bitbucket.org/art-decor/art-decor-http-proxy.git /src/http-proxy \
 && git clone --depth 1 --branch "$FRONTEND_GIT_REF" \
        https://bitbucket.org/art-decor/art-decor.git /src/frontend \
 && rm -rf /src/http-proxy/.git /src/frontend/.git

# ---------------------------------------------------------------- HTTP proxy

FROM node:${NODE_VERSION}-alpine AS proxy

WORKDIR /opt/art-decor-http-proxy
COPY --from=sources /src/http-proxy .
RUN --mount=type=bind,source=certs,target=/tmp/certs \
    if ls /tmp/certs/*.crt > /dev/null 2>&1; then \
        cat /tmp/certs/*.crt > /tmp/extra-ca.pem && export NODE_EXTRA_CA_CERTS=/tmp/extra-ca.pem; \
    fi \
 && npm ci --omit=dev \
 && rm -f /tmp/extra-ca.pem \
 && mkdir -p logs \
 && chown node:node logs

ENV NODE_ENV=production \
    PORT=3000 \
    TARGET_BASE_URL=http://exist:8877
USER node
EXPOSE 3000
CMD ["node", "server.js"]

# ---------------------------------------------------------------- VUE frontend

FROM sources AS frontend-build

ARG ARTDECOR_BASE_PATH=
WORKDIR /src/frontend
COPY frontend/set-base-path.sh /tmp/
# .env as written by vue_patch_env.sh from the official installer, then the
# path prefix
RUN --mount=type=bind,source=certs,target=/tmp/certs \
    if ls /tmp/certs/*.crt > /dev/null 2>&1; then \
        cat /tmp/certs/*.crt > /tmp/extra-ca.pem && export NODE_EXTRA_CA_CERTS=/tmp/extra-ca.pem; \
    fi \
 && cp .env.example .env \
 && sed -i \
        -e 's/VUE_APP_FEATURE_SHOW_DESIGN_MENU_ITEMS=.*/VUE_APP_FEATURE_SHOW_DESIGN_MENU_ITEMS=false/' \
        -e 's/VUE_APP_FEATURE_TESTING_TERMINOLOGY_ONLY=.*/VUE_APP_FEATURE_TESTING_TERMINOLOGY_ONLY=false/' \
        -e 's/VUE_APP_FEATURE_SHOW_DEVELOPMENT_FEATURES=.*/VUE_APP_FEATURE_SHOW_DEVELOPMENT_FEATURES=false/' \
        -e 's/VUE_APP_SOCKET_URL=.*/# VUE_APP_SOCKET_URL=unused/' \
        .env \
 && sh /tmp/set-base-path.sh "$ARTDECOR_BASE_PATH" \
 && npm ci \
 && npm run build

FROM nginx:stable-alpine AS web

ARG ARTDECOR_BASE_PATH=
COPY nginx/default.conf /etc/nginx/conf.d/default.conf
RUN sed -i "s#@BASE_PATH@#${ARTDECOR_BASE_PATH}#g" /etc/nginx/conf.d/default.conf
COPY --from=frontend-build /src/frontend/dist /usr/share/nginx/html${ARTDECOR_BASE_PATH}/ad

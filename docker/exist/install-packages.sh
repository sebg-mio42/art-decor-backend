#!/bin/sh
#
# Runs once while the image is built: starts eXist-db, installs the packages
# from step 9 of https://docs.art-decor.org/administration/setupmaintain/backend/
# and stops eXist-db again.
#
# Environment: EXIST_ADMIN_PASSWORD, EXIST_REPOSITORY, EXIST_PACKAGES,
#              ARTDECOR_REPOSITORY, ARTDECOR_PACKAGES (space separated, in install order)
set -eu

EXIST_HOME=/opt/exist

# A port of its own: the build runs on the host network (for a build proxy on
# the host's 127.0.0.1), where a running ART-DECOR server may have 8877.
PORT=18877
REST=http://localhost:$PORT/exist/rest/db
JAVA_OPTS="${JAVA_OPTS:-} -Djetty.port=$PORT"
export JAVA_OPTS
if curl -s --noproxy '*' -o /dev/null "http://localhost:$PORT/"; then
    echo "Port $PORT is in use on the build host" >&2
    exit 1
fi

# eXist-db downloads the packages; Java ignores http(s)_proxy, so pass the
# build proxy (if any) as system properties
proxy=${https_proxy:-${http_proxy:-}}
if [ -n "$proxy" ]; then
    hostport=${proxy#*://}
    hostport=${hostport#*@}
    hostport=${hostport%%/*}
    case "$hostport" in *:*) ;; *) hostport="$hostport:80" ;; esac
    host=${hostport%:*}
    port=${hostport##*:}
    echo "Using proxy $host:$port for package downloads"
    JAVA_OPTS="${JAVA_OPTS:-} -Dhttps.proxyHost=$host -Dhttps.proxyPort=$port -Dhttp.proxyHost=$host -Dhttp.proxyPort=$port -Dhttp.nonProxyHosts=localhost|127.0.0.1"
    export JAVA_OPTS
fi

xquery() {
    curl --fail-with-body -sS --noproxy '*' --user "admin:${EXIST_ADMIN_PASSWORD}" -G \
        --data-urlencode "_query=$1" --data-urlencode "_wrap=no" "$REST"
}

# $1 package name, $2 XQuery that installs it; fails the build unless the result is "ok"
run_install() {
    result=$(xquery "$2") || true
    echo "  $result"
    case "$result" in
        *'result="ok"'* | true) ;;
        *)
            echo "Installing $1 failed. Last lines of exist.log:" >&2
            tail -n 40 "$EXIST_HOME/logs/exist.log" >&2
            exit 1
            ;;
    esac
}

# $1 package name, $2 repository
install_package() {
    if [ "$(xquery "repo:list() = '$1'")" = "true" ]; then
        echo "Already installed: $1"
        return
    fi
    if [ "$1" = "http://art-decor.org/ns/api" ]; then
        install_api "$2"
        return
    fi
    echo "Installing $1 from $2"
    run_install "$1" "repo:install-and-deploy('$1', '$2/find')"
}

# The API depends on the terminology and oids packages, whose post-install
# scripts import API modules, while the API's post-install imports terminology
# modules. So none of them deploys on an empty database. Install all three
# without deploying, put the API files in place, then deploy them.
# Needs ART first: it creates the collections terminology expects.
install_api() {
    for package in http://art-decor.org/ns/terminology http://art-decor.org/ns/tools/oids http://art-decor.org/ns/api; do
        echo "Installing (without deploying) $package from $1"
        run_install "$package" "repo:install('$1/find?name=' || encode-for-uri('$package') || '&amp;processor=' || system:get-version())"
    done
    api_dir=$(ls -d "$EXIST_HOME"/data/expathrepo/ART-DECOR-API-* | tail -n 1)
    echo "Copying $api_dir to /db/apps/api"
    xquery "xmldb:create-collection('/db/apps', 'api'),
            count(xmldb:store-files-from-pattern('/db/apps/api', '$api_dir', '**/*', (), true()))"
    echo
    for package in http://art-decor.org/ns/terminology http://art-decor.org/ns/tools/oids http://art-decor.org/ns/api; do
        echo "Deploying $package"
        run_install "$package" "repo:deploy('$package')"
    done
}

"$EXIST_HOME/bin/startup.sh" > /tmp/exist-startup.log 2>&1 &
pid=$!

echo "Waiting for eXist-db to start"
tries=0
until xquery "1" > /dev/null 2>&1; do
    tries=$((tries + 1))
    if [ "$tries" -gt 120 ] || ! kill -0 "$pid" 2> /dev/null; then
        cat /tmp/exist-startup.log
        echo "eXist-db did not start" >&2
        exit 1
    fi
    sleep 5
done

for package in $EXIST_PACKAGES; do
    install_package "$package" "$EXIST_REPOSITORY"
done

# The package manager (and the ART-DECOR post-install scripts, which install
# their own dependencies from it) must use the ART-DECOR repository.
echo "Setting package manager repository to $ARTDECOR_REPOSITORY"
xquery "update replace doc('/db/apps/packageservice/configuration.xml')//repositories with
  <repositories>
    <repository active=\"true\" default=\"true\">$ARTDECOR_REPOSITORY</repository>
    <!--<repository active=\"true\" default=\"true\">$EXIST_REPOSITORY</repository>-->
  </repositories>"

for package in $ARTDECOR_PACKAGES; do
    install_package "$package" "$ARTDECOR_REPOSITORY"
done

echo "Installed packages:"
xquery "string-join(repo:list(), '&#10;')"
echo

echo "Stopping eXist-db"
kill -TERM "$pid"
wait "$pid" || true

#!/bin/sh
#
# On the first start of a new database:
# - replaces the random admin password set during the image build with
#   EXIST_ADMIN_PASSWORD
# - points the ART-DECOR server URLs (API, deep links, services, FHIR) to
#   ARTDECOR_PUBLIC_URL, e.g. https://dev.mio42.de/ad-dev, if set
# Then runs the command (eXist-db). Later changes: eXist-db dashboard (password)
# and ART-DECOR server management (URLs).
set -eu

marker=/opt/exist/data/.admin-password-set

# quote for an XQuery string literal
xq_string() {
    printf '%s' "$1" | sed -e "s/'/''/g" -e 's/&/\&amp;/g'
}

if [ ! -f "$marker" ]; then
    if [ -z "${EXIST_ADMIN_PASSWORD:-}" ]; then
        echo "EXIST_ADMIN_PASSWORD is not set" >&2
        exit 1
    fi
    echo "Setting the eXist-db admin password"
    public_url=${ARTDECOR_PUBLIC_URL:-}
    public_url=${public_url%/}
    [ -z "$public_url" ] || echo "Setting the ART-DECOR server URLs to $public_url/..."

    query=$(mktemp)
    cat > "$query" <<EOF
declare function local:set(\$name as xs:string, \$value as xs:string) {
    let \$info := doc('/db/apps/art-data/server-info.xml')/server-info
    return
        if (\$info/*[local-name() = \$name])
        then update value \$info/*[local-name() = \$name] with \$value
        else update insert element { \$name } { \$value } into \$info
};
let \$url := '$(xq_string "$public_url")'
return (
    sm:passwd('admin', '$(xq_string "$EXIST_ADMIN_PASSWORD")'),
    if (\$url = '') then () else (
        local:set('url-art-decor-api', \$url || '/exist/apps/api'),
        local:set('url-art-decor3-deeplinkprefix', \$url || '/ad/'),
        local:set('url-art-decor-services', \$url || '/decor/services/'),
        local:set('url-fhir-services', \$url || '/fhir/')
    )
)
EOF
    /opt/exist/bin/client.sh --no-gui --local --quiet --user admin \
        --password "$(cat /opt/exist/.bootstrap-password)" --file "$query"
    rm -f "$query"
    touch "$marker"
fi

exec "$@"

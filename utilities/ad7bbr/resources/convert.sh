#!/bin/bash

export saxon=~/Development/lib/SaxonHE10-1J/saxon-he-10.1.jar
export project=ad7bbr-

if [ ! -e "${saxon:?"Parameter saxon not set. Example: export saxon=~/Development/lib/SaxonHE10-1J/saxon-he-10.1.jar"}" ]; then
    echo "Parameter saxon does not lead to saxon jar"
    exit 1
fi

start=$SECONDS

echo `date '+%Y-%m-%dT%H:%M:%S'` Installing npm packages into node_modules ...
npm --registry https://packages.simplifier.net install

# npm install
npm ls

echo `date '+%Y-%m-%dT%H:%M:%S'` Building DECOR project ${project} as ../${project}decor.xml
java -cp "${saxon}" net.sf.saxon.Query -o:../${project}decor.xml ./create-project.xquery

elapsed=$(( SECONDS - start ))
echo `date '+%Y-%m-%dT%H:%M:%S'`
printf 'Elapsed: %d seconds\n' "$elapsed"
#!/bin/bash

export saxon=~/Development/lib/SaxonHE10-1J/saxon-he-10.1.jar
export project=ad6bbr-

if [ ! -e "${saxon:?"Parameter saxon not set. Example: export saxon=~/Development/lib/SaxonHE10-1J/saxon-he-10.1.jar"}" ]; then
    echo "Parameter saxon does not lead to saxon jar"
    exit 1
fi

start=$SECONDS

# Dirty hack ... HL7 DR depends on IPS 1.1.0 and HL7 PS on IPS 2.0.0 ... 
# want them both included so we get one, set it aside and move the node_modules folder into the other
# npm doesn't like it ... we do. 

if [ -e node_modules ]; then
    rm -rf node_modules
fi
if [ -e package.json ]; then
    rm -f package.json
fi
if [ -e node_modules_1 ]; then
    rm -rf node_modules_1
fi

echo `date '+%Y-%m-%dT%H:%M:%S'` Installing npm packages into node_modules ...
cp package-1.1.0.json package.json
npm --registry https://packages.simplifier.net install

mv node_modules node_modules_1
rm package.json
cp package-2.0.0.json package.json
npm --registry https://packages.simplifier.net install
mv node_modules_1/hl7.fhir.uv.ips node_modules/hl7.fhir.uv.ips-1.1.0
rm -rf node_modules_1

# npm install
npm ls

echo `date '+%Y-%m-%dT%H:%M:%S'` Building DECOR project ${project} as ../${project}decor.xml
java -cp "${saxon}" net.sf.saxon.Query -o:../${project}decor.xml ./create-project.xquery

elapsed=$(( SECONDS - start ))
echo `date '+%Y-%m-%dT%H:%M:%S'`
printf 'Elapsed: %d seconds\n' "$elapsed"
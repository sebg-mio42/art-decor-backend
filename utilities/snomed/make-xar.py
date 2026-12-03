#!/usr/bin/env python3
"""Packages the output of convert-files.sh as the ART-DECOR 3 terminology data
package terminology-stable-snomed-data, which installs SNOMED-decor.xml into
/db/apps/terminology-data/codesystem-stable-data/external/snomed.

    python make-xar.py <conversion dir> <extra files dir> [<output dir>]

<conversion dir>   contains SNOMED-decor.xml and fileListSnapshot.xml
<extra files dir>  added to the package as they are: icon.png and meta/
                   (refsetsDisplay.xml etc., which convert-files.sh does not
                   create; take them from an installed package)

Version: release date + build timestamp, e.g. 2026-11-15+202612031530.
"""
import datetime
import os
import sys
import xml.etree.ElementTree as ET
import zipfile
from xml.sax.saxutils import escape

NAME = 'terminology-data/codesystem-stable-data/external/snomed'
ABBREV = 'terminology-stable-snomed-data'
TITLE = 'Terminology Data - Systematized Nomenclature of Medicine - Clinical Terms'
EDITIONS = {'DE': 'Germany Edition', 'NL': 'Netherlands Edition', 'INT': 'International Edition'}
LICENSE = (
    '© International Health Terminology Standards Development Organisation 2002-{year}. '
    'All rights reserved. SNOMED CT® was originally created by the College of American Pathologists. '
    '"SNOMED" and "SNOMED CT" are registered trademarks of International Health Terminology Standards '
    'Development Organisation, trading as SNOMED International. This package contains the {edition} release '
    '{date} of SNOMED CT® and is subject to the SNOMED CT® Affiliate License, details of which may be '
    'found at https://www.snomed.org/snomed-ct/get-snomed.'
)


def main(conversion_dir, extra_dir, output_dir='.'):
    file_list = ET.parse(os.path.join(conversion_dir, 'fileListSnapshot.xml')).getroot()
    raw_date = file_list.get('date')
    date = f'{raw_date[:4]}-{raw_date[4:6]}-{raw_date[6:8]}'
    edition = EDITIONS.get(file_list.get('releaseType'), 'Edition')
    build = datetime.datetime.now().strftime('%Y%m%d%H%M')
    version = f'{date}+{build}'
    title = f'{TITLE} ({edition})'
    license_text = LICENSE.format(year=raw_date[:4], edition=edition, date=date)

    expath_pkg = (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        f'<package xmlns="http://expath.org/ns/pkg" name="{NAME}" abbrev="{ABBREV}" version="{version}" spec="1.0">\n'
        f'    <title>{escape(title)}</title>\n'
        '</package>\n'
    )
    repo = (
        '<?xml version="1.0" encoding="UTF-8"?>\n'
        '<meta xmlns="http://exist-db.org/xquery/repo">\n'
        f'    <description>{escape(title)}</description>\n'
        '    <author>SNOMED International</author>\n'
        '    <website>http://www.snomed.org</website>\n'
        '    <status>stable</status>\n'
        f'    <license>{escape(license_text)}</license>\n'
        '    <copyright>true</copyright>\n'
        '    <type>library</type>\n'
        f'    <target>{NAME}</target>\n'
        '    <finish/>\n'
        '</meta>\n'
    )
    readme = (
        '---\n'
        'short: SNOMED CT\n'
        f'title: {title}\n'
        'publisher: SNOMED International\n'
        f'version: {date}\n'
        f'dir: {ABBREV}\n'
        'type: codesystemcard\n'
        '---\n'
        f'# {title}\n\n'
        f'## Supported recent Version\n\n{date}\n\n'
        '## Description\n\n'
        'SNOMED CT (Systematized Nomenclature of Medicine - Clinical Terms) is a standardized, multilingual '
        'clinical terminology owned, maintained and distributed by [SNOMED International](http://www.snomed.org).\n\n'
        '## Publisher\n\nSNOMED International\n\n'
        '## Website\n\nhttp://www.snomed.org\n\n'
        f'## Signature\n\n{ABBREV} - v{date} [build {build}]\n\n'
        f'## License\n\n{license_text}\n'
    )

    xar = os.path.join(output_dir, f'{ABBREV}-{date}-{build}.xar')
    with zipfile.ZipFile(xar, 'w', zipfile.ZIP_DEFLATED, allowZip64=True) as z:
        z.writestr('expath-pkg.xml', expath_pkg)
        z.writestr('repo.xml', repo)
        z.writestr('README.md', readme)
        z.write(os.path.join(conversion_dir, 'SNOMED-decor.xml'), 'SNOMED-decor.xml')
        for root, _, files in os.walk(extra_dir):
            for name in files:
                path = os.path.join(root, name)
                z.write(path, os.path.relpath(path, extra_dir).replace(os.sep, '/'))
    print(f'{xar} ({version}, {edition})')


if __name__ == '__main__':
    if len(sys.argv) not in (3, 4):
        sys.exit(__doc__)
    main(*sys.argv[1:])

xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
(:declare option exist:serialize "method=xml media-type=text/xml";:)
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";
import module namespace utillib     = "http://art-decor.org/ns/api/util" at "../../../api/modules/library/util-lib.xqm";

let $release            := util:unescape-uri(request:get-parameter('release',('')),'UTF-8')
(:let $release := '20140331_135546':)
let $releases           := collection(concat($setlib:strTerminologyData,'/ica-data/meta'))//release

let $dtmpicture         := '[Y0001][M01][D01]_[H01][m01][s01]'
let $xml                :=
    if (string-length($release) gt 0 and doc-available(concat($setlib:strTerminologyData,'/ica-data/releases/',$release,'.xml'))) then
        doc(concat($setlib:strTerminologyData,'/ica-data/releases/',$release,'.xml'))
    else if (string-length($release) = 0 and $releases) then
        let $latestRelease := max($releases/xs:dateTime(@effectiveTime))
        return
        doc(concat($setlib:strTerminologyData,'/ica-data/releases/', format-dateTime($latestRelease, $dtmpicture),'.xml'))
    else(<cics/>)

return
<cics>
{
    for $ci in $xml/cics/ci
    order by lower-case($ci/text)
    return
    $ci
}
</cics>
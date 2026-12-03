xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";
import module namespace utillib     = "http://art-decor.org/ns/api/util" at "../../../api/modules/library/util-lib.xqm";

let $release := request:get-data()/release


let $storedProject      := collection(concat($setlib:strTerminologyData,'/ica-data/meta'))/project
let $user               := setlib:strCurrentUserName()
(:check if user is admin:)
let $admin              := $storedProject/author[@username=$user][@admin='true']

let $dtmpicture         := '[Y0001][M01][D01]_[H01][m01][s01]'
let $collectionRemove   :=
   (
   if (xmldb:collection-available(concat($setlib:strTerminologyData,'/ica-data/releases/', format-dateTime($release/@effectiveTime, $dtmpicture))) and $admin) then
        xmldb:remove(concat($setlib:strTerminologyData,'/ica-data/releases/', format-dateTime($release/@effectiveTime, $dtmpicture)))
   else(),
   if (doc-available(concat($setlib:strTerminologyData,'/ica-data/releases/', format-dateTime($release/@effectiveTime, $dtmpicture),'.xml')) and $admin) then
        xmldb:remove(concat($setlib:strTerminologyData,'/ica-data/releases/'),concat(format-dateTime($release/@effectiveTime, $dtmpicture),'.xml'))
   else()
   )
let $projectUpdate :=
   if ($admin) then
       let $update := update delete $storedProject/release[@effectiveTime=$release/@effectiveTime]
       return
       'OK'
   else('NO PERMISSION')


return
<data-safe>{if ($projectUpdate='OK') then 'true' else 'false'}</data-safe>
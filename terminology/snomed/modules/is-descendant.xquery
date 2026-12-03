xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";

let $conceptId :=util:unescape-uri(request:get-parameter('id',('')),'UTF-8')
let $ancestorId :=util:unescape-uri(request:get-parameter('ancestorId',('')),'UTF-8')

let $concept := collection(concat($setlib:strTerminologyData,'/snomed-data/en-GB'))//concept[@conceptId=$conceptId]

return
<response>{$concept/ancestors/id=$ancestorId}</response>
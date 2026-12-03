xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)

import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";
import module namespace snomed              = "http://art-decor.org/ns/terminology/snomed" at "../../snomed/api/api-snomed.xqm";

let $descriptions :=collection(concat($setlib:strTerminologyData,'/nictiz-demo-data/import'))//description

for $description in $descriptions
let $multiConcept :=collection(concat($setlib:strTerminologyData,'/nictiz-demo-data/import'))//concept[@conceptId=$description/@conceptId]
let $acceptability   :=  collection(concat($setlib:strTerminologyData,'/nictiz-demo-data/import'))//language[@referencedComponentId=$description/@id]/@acceptabilityId
let $type            := if ($acceptability='900000000000548007') then 'pref' else 'syn'
let $desc :=
   <desc type="{$type}" languageCode="{$description/@languageCode}">{$description/@term/string()}</desc>

return
if ($multiConcept) then
   update insert $desc into $multiConcept
else
   let $snomedConcept := $snomed:colDataBase//concept[@conceptId=$description/@conceptId]
   let $newConcept :=
              <concept>
        {
            $snomedConcept[1]/@*,
            $snomedConcept[1]/desc,
            $desc

        }
        </concept>
    return
    update insert $newConcept into collection(concat($setlib:strTerminologyData,'/nictiz-demo-data/import'))//concepts
    
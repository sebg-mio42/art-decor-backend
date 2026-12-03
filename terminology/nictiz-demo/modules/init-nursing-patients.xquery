xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)

import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";
declare namespace       json     =  "http://www.json.org";
declare namespace output = "http://www.w3.org/2010/xslt-xquery-serialization";
declare option output:method "json";
declare option output:media-type "application/json";

let $patients := collection(concat($setlib:strTerminologyData,'/nictiz-demo-data/zib'))/patients


for $patient in $patients/patient
let $record := <record patientId="{$patient/@bsn}" name="{$patient/name/last}"><description/></record>
return
try {
   xmldb:store(concat($setlib:strTerminologyData,'/nictiz-demo-data/zib/nursing-problems'),concat($patient/@id,'.xml'),$record)
}
catch * {('error')}
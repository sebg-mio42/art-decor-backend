xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";
import module namespace utillib     = "http://art-decor.org/ns/api/util" at "../../../api/modules/library/util-lib.xqm";
(:let $language := request:get-parameter('lang','nl-NL'):)
(:let $language := 'nl-NL':)



let $icaMapping := request:get-data()/cics

let $storedMapping := collection(concat($setlib:strTerminologyData,'/ica-data/concepts'))//cics

let $preparedUpdate :=
   <cics>
      {
      for $ci in $icaMapping/ci
      order by $ci/text
      return
      <ci>
         {
         $ci/@*,
         for $desc in $ci/description
         return
         utillib:parseNode($desc)
         ,
         $ci/text,
         $ci/icd-9,
         $ci/icd-10,
         $ci/snomed
         }
      </ci>
      }
   </cics>

return
update value $storedMapping with $preparedUpdate/*
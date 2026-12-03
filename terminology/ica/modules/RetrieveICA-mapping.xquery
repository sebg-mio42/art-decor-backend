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
(:let $language := request:get-parameter('lang','nl-NL'):)
(:let $language := 'nl-NL':)
let $icaMapping := collection(concat($setlib:strTerminologyData,'/ica-data/concepts'))//cics

return
<cics>
   <project>
   {
   $icaMapping/project/@*,
   $icaMapping/project/name,
   for $desc in $icaMapping/project/description
      return
      utillib:serializeNode($desc)
      ,
   $icaMapping/project/author
   }
   
   </project>
   {
   
   for $ci in $icaMapping/ci
   order by $ci/text
   return
   <ci>
      {
      $ci/@*,
      for $desc in $ci/description
      return
      utillib:serializeNode($desc)
      ,
      for $rationale in $ci/rationale
      return
      utillib:serializeNode($rationale)
      ,
      $ci/text,
      $ci/cic,
      $ci/icd-9,
      $ci/icd-10,
      $ci/snomed,
      $ci/other
      }
   </ci>
   }
</cics>
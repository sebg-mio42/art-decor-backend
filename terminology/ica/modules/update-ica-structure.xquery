xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
import module namespace utillib     = "http://art-decor.org/ns/api/util" at "../../../api/modules/library/util-lib.xqm";
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";
(:let $language := request:get-parameter('lang','nl-NL'):)
(:let $language := 'nl-NL':)
let $icaMapping := collection(concat($setlib:strTerminologyData,'/ica-data/concepts'))//cics

let $updatedMapping := 
<cics>
{
for $ci in $icaMapping/ci
   return
   <ci id="{$ci/@id}" statusCode="{if ($ci/@statusCode='deprecated') then 'retired' else $ci/@statusCode}" effectiveDate="" expirationDate="" editDate="">
      {
      $ci/text,
      $ci/description,
      $ci/rationale
      ,
      for $cic in $ci/cic
      return
      <cic id="{util:uuid()}" code="{$cic/@code}" statusCode="draft" effectiveDate="" expirationDate="" editDate="">
         <desc>{$cic/text()}</desc>
      </cic>
      ,
      for $icpc in $ci/icpc
      return
      <icpc id="{util:uuid()}" code="{$icpc/@code}" statusCode="draft" effectiveDate="" expirationDate="" editDate="">
         <desc>{$icpc/text()}</desc>
      </icpc>
            ,
      for $icd-9 in $ci/icd-9
      return
      <icd-9 id="{util:uuid()}" code="{$icd-9/@code}" statusCode="draft" effectiveDate="" expirationDate="" editDate="">
         <desc>{$icd-9/text()}</desc>
      </icd-9>
            ,
      for $icd-10 in $ci/icd-10
      return
      <icd-10 id="{util:uuid()}" code="{$icd-10/@code}" statusCode="draft" effectiveDate="" expirationDate="" editDate="">
         <desc>{$icd-10/text()}</desc>
      </icd-10>
      ,
      for $snomed in $ci/snomed
      return
      <snomed id="{util:uuid()}" code="{$snomed/@code}" statusCode="draft" effectiveDate="" expirationDate="" editDate="">
         <desc>{$snomed/text()}</desc>
      </snomed>
      ,
      for $other in $ci/other
      return
      <shb-ci id="{util:uuid()}" code="{$other/@code}" statusCode="draft" effectiveDate="" expirationDate="" editDate="">
         <desc>{$other/text()}</desc>
      </shb-ci>
      }
   </ci>
}
</cics>
return
$updatedMapping
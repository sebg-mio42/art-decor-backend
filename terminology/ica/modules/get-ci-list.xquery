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

(:let $version := '':)
let $language := 'nl-NL'
let $list := collection(concat($setlib:strTerminologyData,'/ica-data/concepts'))//cics

return
<list>
   {
   $list/@*,
   for $ci in $list/ci
   order by lower-case($ci/text)
   return
   <ci>
      {
      $ci/@*,
      $ci/text
      }
   </ci>
   }
</list>
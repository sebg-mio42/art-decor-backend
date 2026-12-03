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
let $project := collection(concat($setlib:strTerminologyData,'/ica-data/meta'))/project
let $ciList := collection(concat($setlib:strTerminologyData,'/ica-data/concepts'))/cics
return
<project>
   <concepts count="{count($ciList/ci)}" draft="{count($ciList/ci[@statusCode='draft'])}" update="{count($ciList/ci[@statusCode='update'])}" review="{count($ciList/ci[@statusCode='review'])}"/>
   {
   $project/author,
   for $release in $project/release
   order by xs:dateTime($release/@effectiveTime) descending
   return
   <release>
   {
   $release/@*,
   for $comment in $release/comment
   return
   utillib:serializeNode($comment)
   }
   </release>
   }
</project>

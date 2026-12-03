xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";

declare namespace request        = "http://exist-db.org/xquery/request";
declare namespace response       = "http://exist-db.org/xquery/response";
declare namespace sm             = "http://exist-db.org/xquery/securitymanager";
declare namespace output         = "http://www.w3.org/2010/xslt-xquery-serialization";
declare namespace fn             = "http://www.w3.org/2005/xpath-functions";

declare option    output:method "json";
declare option    output:media-type "application/json";


(:let $restore := request:get-parameter('type','default'):)
let $restore := 'default'
let $restoreCollection :=
   if ($restore='default') then
      'episodes-A'
   else 'episodes-B'

let $delete :=

   for $episode in collection(concat($setlib:strTerminologyData,'/nictiz-demo-data/zib/',$restoreCollection))//episode[@context=$restore]
   let $file := util:document-name($episode)
   return
   xmldb:remove(concat($setlib:strTerminologyData,'/nictiz-demo-data/zib/',$restoreCollection),$file)

let $restoreEpisodes := 
   for $episode in collection(concat($setlib:strTerminologyData,'/nictiz-demo-data/zib/episodes'))//episode[@context=$restore]
   let $file := util:document-name($episode)
   return
   xmldb:copy-resource(concat($setlib:strTerminologyData,'/nictiz-demo-data/zib/episodes'),$file,concat($setlib:strTerminologyData,'/nictiz-demo-data/zib/',$restoreCollection),$file,xs:boolean('true'))
   



  
return
<result>
   {$restoreEpisodes}
</result>
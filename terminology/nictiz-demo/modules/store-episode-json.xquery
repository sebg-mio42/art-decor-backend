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

let $inputData := util:binary-to-string(request:get-data())

let $nodes := json-to-xml($inputData)/fn:map
let $episode := 
   <episode createDate="{current-dateTime()}">
      {
      for $string in $nodes/fn:string
      return
      attribute {$string/@key} {
         $string/text()
      }
      }
      <test/>
      </episode>

let $store := xmldb:store(concat($setlib:strTerminologyData,'/nictiz-demo-data/zib/episodes'),concat($episode/@id,'.xml'),$episode)
  
return
<result>
   {$store}
</result>
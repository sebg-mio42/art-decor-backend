xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
import module namespace utillib     = "http://art-decor.org/ns/api/util" at "../../../api/modules/library/util-lib.xqm";
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";
import module namespace utillibx       = "http://art-decor.org/ns/api/util-xpath" at "../../../api/modules/library/util-xpath-lib.xqm";

declare namespace request   = "http://exist-db.org/xquery/request";
declare namespace response  = "http://exist-db.org/xquery/response";
declare namespace hl7       = "urn:hl7-org:v3";
declare namespace util      = 'http://exist-db.org/xquery/util';
declare option exist:serialize "indent=no";
declare option exist:serialize "omit-xml-declaration=no";

let $collection := collection($setlib:strDecorData)

let $format         := if (request:exists()) then request:get-parameter('format','xml') else 'xml'
let $transactionId  := if (request:exists()) then request:get-parameter('id','') else '2.16.840.1.113883.2.4.3.36.77.4.701'
let $version        := if (request:exists()) then request:get-parameter('version','') else ()

let $decor := 
    if ($version)
    then $setlib:colDecorVersion//decor[descendant::*[@id=$transactionId]][@versionDate=$version][1]
    else $setlib:colDecorData//decor[descendant::*[@id=$transactionId]]

let $assert :=  if (count($decor) = 1) then () 
    else error(QName('http://art-decor.org/ns/error', 'MoreOrLessThanOneDecor'), 'Parameters id and version point to zero or more than one decor file.')

(: For a version, get the stored xpaths from release, else calculate them for current decor :)
let $xpaths :=
    if ($version)
    then collection(concat(util:collection-name($decor), '/resources'))//xpaths[1]/transactionXpaths[@ref=$transactionId][1]
    else utillibx:getXpaths($decor, $decor//transaction[@id=$transactionId]/representingTemplate)
return $xpaths
(:return utillib:getFullDatasetTree($transactionId, (), $xpaths):)
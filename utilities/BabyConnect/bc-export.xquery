xquery version "3.1";

(:
- De output van RetrieveTransaction voor alle transacties die aan dataset 3.2 zitten en waarvan de statuscode final, draft, of pending is. Dat zijn er 31.
- RetrieveTransaction maakt iedere transactie tot een datasetobject waarin alleen de concepten overblijven die in de transactie thuishoren. Elk concept wordt “uitgepakt” en terminologiekoppelingen worden erin getrokken - dus ook waardelijsten
- Uitzondering zijn concepten die zijn opgezet als verwijzing (concept/contains). Deze hebben wel een naam, maar de inhoud zit er nietbij. Dat is by design omdat verwijzingen meestal een circulaire referentie inhouden

Dit bestand had je in principe ook kunnen maken met de output van alle RetrieveTransaction linkjes op de ProjectIndex van peri20-, maar performance zit daar in sommige gevallen in de weg. Het script heb ik intussen zo gemaakt dat hij 
de output naar de database schrijft. Zolang hij nog niet klaar is zal iedere volgende call zeggen dat hij nog bezig is, en als hij klaar is, kun je hem zo vaak ophalen als je wilt. Als het project nieuwer is dan het eerdere gemaakte 
bestand dan maakt hij het bestand opnieuw; er is ook een parameter om dat te forceren.
:)

import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "/db/apps/api/modules/library/settings-lib.xqm";
import module namespace utillib     = "http://art-decor.org/ns/api/util" at "/db/apps/api/modules/library/util-lib.xqm";
import module namespace decorlib    = "http://art-decor.org/ns/api/decor" at "/db/apps/api/modules/library/decor-lib.xqm";

declare function local:do($periDoc as document-node(), $transactionList as element(transaction)*, $lang as xs:string, $projectId as xs:string?, $comm as xs:string*) {
    try {
        for $tr at $i in $transactionList
        let $u                      := update value $periDoc/*/@progress with 'Processing transaction ' || $i || ' of ' || count($transactionList) || ' - ' || $tr/@id || ' ' || $tr/name[1]
        let $u                      := update value $periDoc/*/@progress-percentage with round((100 div count($transactionList)) * $i)
        let $fullDatasetTree        := utillib:getFullDatasetTree($tr, (), (), $lang, (), false(), (), ())
        let $community              := 
            if (empty($projectId)) then () else if ($fullDatasetTree//community) then () else (
                decorlib:getDecorCommunity($comm, $projectId, ())
            )
        
        let $xml            := if ($community) then utillib:mergeDatasetTreeWithCommunity($fullDatasetTree, $community, map {}) else ($fullDatasetTree)
        
        (: add-in usage of dataset for xml/json only. It is likely too much info to cram into html, so don't bother generating the info :)
        let $xml            := 
            if ($xml[@transactionId]) then $xml else (
                let $latestVersion  := utillib:getDataset($tr/@id, ())/@effectiveDate = $tr/@effectiveDate
                let $transactions   := $tr/ancestor::decor//transaction[representingTemplate[@sourceDataset = $fullDatasetTree/@id][@sourceDatasetFlexibility = $fullDatasetTree/@effectiveDate]]
                let $transactions   := 
                    if ($latestVersion) then 
                        $transactions | $tr/ancestor::decor//transaction[representingTemplate[@sourceDataset = $fullDatasetTree/@id][not(@sourceDatasetFlexibility castable as xs:dateTime)]] 
                    else $transactions
                return
                    utillib:mergeDatasetWithUsage($fullDatasetTree, $transactions, $tr/ancestor::decor/project/@prefix)
            )
        return (
            update insert $xml into $periDoc/*
        )
        ,
        update delete $periDoc/*/@busy,
        update delete $periDoc/*/@progress,
        update delete $periDoc/*/@progress-percentage
    }
    catch * {
        let $message        := 'ERROR. ' || $err:code || ': ' || $err:description || ' ' || $err:module || ' ' || $err:line-number || ':' || $err:column-number
        let $log            := util:log('ERROR', 'bc-export: error +++ ' || $message)
        let $progress       := update value $periDoc/*/@progress with $message
        let $busy           := update value $periDoc/*/@busy with 'error'
        return ()
    }
};

(: peri20- Dataset Geboortezorg 3.2:)
let $ds3.2id  := '2.16.840.1.113883.2.4.3.11.60.90.77.1.12'
let $ds3.2ed  := '2020-04-22T00:00:00'
let $periTrxs := 'peri20-transactions.xml'
let $periDoc  := if (doc-available('/db/apps/tmp/' || $periTrxs)) then doc('/db/apps/tmp/' || $periTrxs) else ()

let $dsid     := if (request:exists()) then request:get-parameter('id',$ds3.2id)[not(.='')]                                                   else $ds3.2id
let $dsed     := if (request:exists()) then request:get-parameter('effectiveDate', if ($dsid = $ds3.2id) then $ds3.2ed else ())[not(. = '')]  else $ds3.2ed
let $force    := if (request:exists()) then request:get-parameter('force', 'false') = 'true' else false()
let $format   := if (request:exists()) then request:get-parameter('format', 'html') else 'xml'
let $comm     := if (request:exists()) then request:get-parameter('community',())[not(. = '')] else ()

let $decor              := utillib:getDecorByPrefix('peri20-')
let $projectPrefix      := $decor/project/@prefix
let $projectId          := $decor/project/@id

let $lang       := if (request:exists()) then request:get-parameter('language', $decor/project/@defaultLanguage) else 'nl-NL'

let $lastModifiedDateProject  := if ($decor) then xmldb:last-modified(util:collection-name($decor), util:document-name($decor)) else xs:dateTime('2000-01-01T00:00:00')
let $lastModifiedDateOutput   := if ($periDoc) then xmldb:last-modified(util:collection-name($periDoc), util:document-name($periDoc)) else xs:dateTime('2000-01-01T00:00:00')

(: should we do a new output document or not? either force or if the project has been changed since the last output document :)
let $doNewFile  := empty($periDoc/*/@busy) and ($force or $lastModifiedDateProject > $lastModifiedDateOutput)

let $trxs       := if ($doNewFile) then utillib:getTransactionsByDataset($dsid, $dsed)[@statusCode = ('final', 'draft', 'pending', 'review')] else ()
let $periDoc    := 
    if ($doNewFile) then 
        doc(xmldb:store('/db/apps/tmp/', $periTrxs, 
            <transactions prefix="{$projectPrefix}" creationDate="{current-dateTime()}" projectLastModifiedDate="{$lastModifiedDateProject}" force="{$force}" busy="true" progress="Added to process queue ..." progress-percentage="0"/>
        )) 
    else (
        $periDoc
    )

let $do         := if ($doNewFile) then local:do($periDoc, $trxs, $lang, $projectId, $comm) else ()

return
    if ($format = 'html') then (
        <html>
        <head><title>Geboortezorg export</title></head>
        <body>
        {
            if ($periDoc/*/@busy) then <p>Verwerking op {data($periDoc/*/@progress-percentage)}%. Bezig sinds {data($periDoc/*/@creationDate)}. Laatste melding: {data($periDoc/*/@progress)}</p> else <p>Export gereed. Gebruik format=xml om op te halen</p>
        }
        </body>
        </html>
    )
    else
    if ($format = 'json') then (
        if (response:exists()) then response:set-header('Content-Type','application/json; charset=utf-8') else (),
        let $xml  := 
                element {'transactions'} {
                    namespace {"json"} {"http://www.json.org"},
                    $periDoc/*/@*,
                    
                    if ($periDoc/*/@busy) then () else utillib:addJsonArrayToElements($periDoc/*/*)
                }
            
        return
            fn:serialize($xml,
                <output:serialization-parameters xmlns:output="http://www.w3.org/2010/xslt-xquery-serialization">
                    <output:method>json</output:method>
                    <output:encoding>UTF-8</output:encoding>
                </output:serialization-parameters>
            )
    )
    else (
        if (response:exists()) then response:set-header('Content-Type','application/xml; charset=utf-8') else (),
        if ($periDoc/*/@busy) then element {'transactions'} {$periDoc/*/@*} else $periDoc
    )
xquery version "3.1";

import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";
import module namespace utillib      = "http://art-decor.org/ns/api/util" at "../../../api/modules/library/util-lib.xqm";

declare variable $storeCollection   := $setlib:strDecorTemp;
declare variable $serverUrl2        := 'https://decor.nictiz.nl/art-decor/';
declare variable $serverUrl3        := 'https://decor.nictiz.nl/ad/#/';
declare variable $language          := if (request:exists()) then (request:get-parameter('language', 'nl-NL'), 'nl-NL')[string-length(normalize-space()) gt 0][1] else ('nl-NL');

declare function local:details($concepts as element(concept)*, $language as xs:string, $inputConcept as element(concept)) {
for $sub in $concepts
let $subPrefix  := $sub/ancestor::decor/project/@prefix
group by $subPrefix
order by $subPrefix
return (
    <project>
    {
        $subPrefix/../@*,
        $subPrefix/../../@repository,
        $subPrefix/../../@private,
        $subPrefix/../name
    }
    {
        for $subDS in $sub
        let $subDSID  := $subDS/ancestor::dataset/@id
        let $subDSED  := $subDS/ancestor::dataset/@effectiveDate
        group by $subDSID, $subDSED
        order by ($subDSID[1]/../name[@language = $language], $subDSID[1]/../name[@language = 'en-US'], $subDSID[1]/../name)[1]
        return
            <dataset>
            {
                $subDSID/../@*,
                attribute iddisplay {utillib:getNameForOID($subDSID/../@id, (), $subDS/ancestor::decor)},
                $subDSID/../name
            }
            {
                for $c in $subDS
                return
                    <concept>
                    {
                        $c/@*,
                        attribute iddisplay {utillib:getNameForOID($c/@id, (), $c/ancestor::decor)},
                        $c/name,
                        $c/inherit,
                        $c/contains,
                        $c/relationship
                    }
                    </concept>
            }
            </dataset>
    }
    </project>
)
};
declare %private function local:recurse($concept as element(concept), $results as element(concept)*) as element(concept)* {
    (:
        When you search on id, it might find inherited concepts. 
        This does not happen for search by name as inherited concepts do not have a name
    :)
    let $newresults     := 
        for $result in ($setlib:colDecorData//concept[inherit[@ref = $concept/@id][@effectiveDate = $concept/@effectiveDate] | 
                                                      contains[@ref = $concept/@id][@flexibility = $concept/@effectiveDate] | 
                                                      relationship[@ref = $concept/@id][@flexibility = $concept/@effectiveDate]] except $results)
        return
            local:recurse($result, $concept | $results | $result)

    return
        ($concept | $results | $newresults)
};

declare function local:stripPrivateProjects($elements as element()*, $focusPrefixes as xs:string*) as element()* {
    for $xml in $elements
    return
        switch (name($xml))
        case 'concept' return 
            <concept>
            {
                $xml/@*, 
                if (empty($focusPrefixes)) then $xml/(* except project[@private = 'true']) else $xml/(* except project) | $xml/project[@prefix = $focusPrefixes]
            }
            </concept>
        default return 
            element {name($xml)} {
                $xml/@*, 
                local:stripPrivateProjects($xml/*, $focusPrefixes)
            }
};

declare function local:doInitialDoc($p as element(decor)) {
    doc(xmldb:store($storeCollection, 'tmp_' || $p/project/@prefix || util:uuid() || '.xml', 
        <overview prefix="{$p/project/@prefix}">
            <meta>
                <creationDate value="{current-dateTime()}"/>
                <lastUpdated value="{current-dateTime()}"/>
                <sourceAD2 value="{$serverUrl2}"/>
                <sourceAD3 value="{$serverUrl3}"/>
            </meta>
            <project>
            {
                $p/project/@*, $p/@repository, $p/@private, $p/project/name
            }
            {
                for $ds in $p//dataset
                order by ($ds/name[@language = $language], $ds/name[@language = 'en-US'], $ds/name)[1]
                return
                    <dataset>
                    {
                        $ds/@*, attribute iddisplay {utillib:getNameForOID($ds/@id, (), $ds/ancestor::decor)}, $ds/name
                    }
                    {
                        for $concept in $ds/concept
                        return
                            <concept>
                            {
                                $concept/@*,
                                if ($concept[@versionLabel]) then () else $ds/@versionLabel, 
                                attribute iddisplay {utillib:getNameForOID($concept/@id, (), $concept/ancestor::decor)},
                                $concept/name
                            }
                            </concept>
                    }
                    </dataset>
            }
            </project>
        </overview>
    ))
};

(:~ return a filename as zibreporter-[prefix]xml.xml :) 
declare function local:storeName($projectPrefix as xs:string) as xs:string {
    'zibreporter-' || $projectPrefix || 'xml.xml'
};

let $acceptHeaders      := if (request:exists()) then (request:get-header('Accept'), request:get-header('accept'))[1] else 'application/xml'
let $accept             := 
    if (request:exists()) then
        if (request:get-parameter('format', 'html') = 'xml') then 'xml' else
        if (request:get-parameter('format', 'html') = 'json') then 'json' else
        if (contains(tokenize($acceptHeaders, '[;,]')[1], 'xml')) then 'xml' else
        if (contains(tokenize($acceptHeaders, '[;,]')[1], 'json')) then 'json' else (
            'html'
        )
    else (
        'html'
    )

(: parameter that determines whether or not we are going to generate data or not. default false :)
let $generate           := if (request:exists()) then request:get-parameter('generate', 'false') else ('true')

(: projects to use as a basis for reuse. By default those would be the Nictiz zib projects but you could use others :)
let $projectPrefixes    := ('zib2015bbr-', 'zib2016bbr-', 'zib2017bbr-', 'zib2020bbr-')
let $projectPrefixes    := if (request:exists()) then request:get-parameter('project', $projectPrefixes) else ($projectPrefixes)

(: do we generate HTML for all projects with relationships or just these. This parameter may repeat with exactly one project id or prefix per parameter occurence :)
let $focusPrefixes      := if (request:exists()) then request:get-parameter('focus', ())[string-length() gt 0] else ()
let $decor              :=
    for $projectPrefix in tokenize(normalize-space(string-join($projectPrefixes, ' ')), '[\s,]')[not(. = ('', '*'))]
    return
        utillib:getDecor($projectPrefix)

let $genmap             :=
    map:merge( 
        for $p in $decor
        let $do         := 
            if (sm:is-dba(setlib:strCurrentUserName())) then 
                if ($generate = 'true') then true() else not(doc-available($storeCollection || '/' || local:storeName($p/project/@prefix)))
            else (
                false()
            )
        order by ($p/name[@language = $language], $p/name[@language = 'en-US'], $p/name)[1]
        return
            map:entry($p/project/@prefix, $do) 
    )

(: use top level dataset concepts as basis for comparison, not just every concept in the dataset which would be too costly and not likely serve a purpose :)
let $zibs               := $decor//dataset/concept

(: ==1== first pass, set up stuff in temp file. Contains just the projects with zibs to calculate inherits, contains and relationships for :)
let $xml                :=
    for $p in $decor
    order by ($p/name[@language = $language], $p/name[@language = 'en-US'], $p/name)[1]
    return
        if (map:get($genmap, $p/project/@prefix)) then local:doInitialDoc($p) else ()

(: ==2== second pass, add in inherits, contains, relationships :)
let $updatexml          :=
    for $concept in $xml/overview/project/dataset/concept
    let $inheritance        := $setlib:colDecorData//concept[inherit[@ref = $concept/@id][@effectiveDate = $concept/@effectiveDate] | 
                                                            contains[@ref = $concept/@id][@flexibility = $concept/@effectiveDate] | 
                                                            relationship[@ref = $concept/@id][@flexibility = $concept/@effectiveDate]]
    let $results            := for $concept in $inheritance return local:recurse($concept, ())
    let $results            := local:details($results, $language, $concept)
    return
        if ($results) then update insert $results into $concept else (update insert <done/> into $concept)

(: ==3== final pass, rename uuid based temp stuff to final name :)
let $renamexml          :=
    for $p in $xml/overview
    let $res                := local:storeName($p/project/@prefix)
    let $removeCurrent      := if (doc-available($storeCollection || '/' || $res)) then xmldb:remove($storeCollection, $res) else ()
    let $renameNewToCurrent := xmldb:rename($storeCollection, util:document-name($p), $res)
    let $doc                := doc($storeCollection || '/' || $res)
    let $update             := update value $doc/overview/meta/creationDate/@value with xmldb:created($storeCollection, $res)
    let $update             := update value $doc/overview/meta/lastUpdated/@value with xmldb:last-modified($storeCollection, $res)
    order by ($p/name[@language = $language], $p/name[@language = 'en-US'], $p/name)[1]
    return
        ()

let $xml                :=
    for $p in $decor
    order by ($p/name[@language = $language], $p/name[@language = 'en-US'], $p/name)[1]
    return
        if (doc-available($storeCollection || '/' || local:storeName($p/project/@prefix))) then
            doc($storeCollection || '/' || local:storeName($p/project/@prefix))/*
        else (
            <overview prefix="{$p/project/@prefix}">
                <meta>
                    <creationDate value="{current-dateTime()}"/>
                    <lastUpdated value="{current-dateTime()}"/>
                    <sourceAD2 value="{$serverUrl2}"/>
                    <sourceAD3 value="{$serverUrl3}"/>
                </meta>
                <project>
                {
                    $p/project/@*, $p/@repository, $p/@private, $p/project/name
                }
                </project>
            </overview>
        )
let $xml                := local:stripPrivateProjects($xml, $focusPrefixes)

let $xslt               := xs:anyURI(concat('xmldb:exist://',$setlib:strDecorServices, '/resources/stylesheets/zibreporter.xsl'))
let $xsltParameters     :=
    <parameters>
        <param name="focusProjects"    value="{$focusPrefixes}"/>
    </parameters>

return (
    switch ($accept)
    case 'xml'  return <projects generate="{$generate}">{$xml}</projects>
    case 'json' return (
        if (response:exists()) then response:set-header('Content-Type', 'text/json') else (),
        <projects xmlns:json="http://www.json.org">{utillib:addJsonArrayToElements($xml)}</projects> => serialize(map{"method": "json"})
    )
    default return (
        if (response:exists()) then response:set-header('Content-Type', 'text/html') else (),
        transform:transform(<projects>{$xml}</projects>, doc($xslt), $xsltParameters)
    )
)
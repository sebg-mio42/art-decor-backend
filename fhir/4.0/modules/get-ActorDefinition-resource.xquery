xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
import module namespace adfhir      = "http://art-decor.org/ns/fhir/4.0" at "../api/api-fhir.xqm";
import module namespace adfhirac    = "http://art-decor.org/ns/fhir/4.0/actordefinition" at "../api/api-fhir-actordefinition.xqm";
import module namespace getf        = "http://art-decor.org/ns/fhir-settings" at "../api/fhir-settings.xqm";
import module namespace utillib     = "http://art-decor.org/ns/api/util" at "../../../api/modules/library/util-lib.xqm";
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";

declare namespace http              = "http://expath.org/ns/http-client";
declare namespace f                 = "http://hl7.org/fhir";

let $requestParts       := request:get-attribute('request.parts')
let $doSearch           := request:get-attribute('request.subtype')=($getf:RFINT_SEARCH_TYPE, $getf:RFINT_SEARCH_SYSTEM)
let $doMetadata         := request:get-attribute('request.subtype')=$getf:RFINT_CAPABILITIES
let $doOperation        := $requestParts/(@oper1|@oper2|@oper3)[starts-with(.,'$')][1]/string()
let $resourcePath       := request:get-attribute('request.path')
let $projectprefix      := request:get-attribute('request.projectprefix')[string-length() gt 0]
let $projectversion     := request:get-attribute('request.projectversion')[string-length() gt 0]
let $resourceName       := request:get-attribute('request.resource')[string-length() gt 0]
let $basePath           := if (empty($resourceName)) then ('body/f:*') else (concat('body/f:',$resourceName))
let $id                 := request:get-attribute('request.id')[string-length() gt 0]
let $version            := request:get-attribute('request.version')[string-length() gt 0]
let $offset             := request:get-attribute('response.offset')
let $offset             := 
    if ($offset castable as xs:integer) then 
        if (xs:integer($offset) gt 0) then xs:integer($offset) else 1
    else ()
let $count              := request:get-attribute('response.count')
let $count              := 
    if ($count castable as xs:integer) then 
        if (xs:integer($count) gt 0) then xs:integer($count) else 0
    else 50
let $since              := request:get-parameter('_since',())[. castable as xs:dateTime]
let $sort               := request:get-parameter('_sort',())[string-length() gt 0]
let $_now               := current-dateTime()
let $response-extension := adfhir:getResponseExtension(request:get-attribute('response.format'))
let $headers            := ()
let $fhirLinkItemStyle  := request:get-parameter('fhirLinkItemStyle', 'idDisplay')

(:
5.11.5 Search Parameters 
Search parameters for this resource. See also the full list of search parameters for this resource, and check the Extensions registry for search parameters on extensions related to this resource. The common parameters also apply. See Searching for more information about searching in REST, messaging, and services.

Name	Type	Description	Expression	In Common
context	token	A use context assigned to the Actor Definition	(ActorDefinition.useContext.value.ofType(CodeableConcept))	30 Resources
context-quantity	quantity	A quantity- or range-valued use context assigned to the Actor Definition	(ActorDefinition.useContext.value.ofType(Quantity)) | (ActorDefinition.useContext.value.ofType(Range))	30 Resources
context-type	token	A type of use context assigned to the Actor Definition	ActorDefinition.useContext.code	30 Resources
context-type-quantity	composite	A use context type and quantity- or range-based value assigned to the Actor Definition	On ActorDefinition.useContext:
  context-type: code
  context-quantity: value.ofType(Quantity) | value.ofType(Range)	30 Resources
context-type-value	composite	A use context type and value assigned to the Actor Definition	On ActorDefinition.useContext:
  context-type: code
  context: value.ofType(CodeableConcept)	30 Resources
date	date	The Actor Definition publication date	ActorDefinition.date	30 Resources
description	string	The description of the Actor Definition	ActorDefinition.description	28 Resources
identifier	token	External identifier for the Actor Definition	ActorDefinition.identifier	34 Resources
jurisdiction	token	Intended jurisdiction for the Actor Definition	ActorDefinition.jurisdiction	26 Resources
publisher	string	Name of the publisher of the Actor Definition	ActorDefinition.publisher	30 Resources
status	token	The current status of the Actor Definition	ActorDefinition.status	35 Resources
title	string	The human-friendly name of the Actor Definition	ActorDefinition.title	27 Resources
type	token	The type of actor	ActorDefinition.type	
url	uri	The uri that identifies the Actor Definition	ActorDefinition.url	34 Resources
version	token	The business version of the Actor Definition	ActorDefinition.version	30 Resources
:)


let $result             := 
    try {
        let $language   := request:get-parameter('language', ())[string-length() gt 0][1]
        let $supportedParameterNames    
                        := ('_id', 'url', 'identifier', 'publisher', 'title', 'description', 'version', 'type', 'reference', '_count', '_sort', '_format')
        let $unsupportedParameterNames
                        := request:get-parameter-names()[not(. = $supportedParameterNames)]
        let $operationOutcomeEntry
                        := if (not($doSearch) or count($unsupportedParameterNames) = 0) then () else (
                let $operationOutcome   :=
                    adfhir:operationOutCome($getf:OPERATIONOUTCOME_SEVERITY_WARNING,(),'MSG_PARAM_UNKNOWN', concat('Unsupported search parameters "',string-join($unsupportedParameterNames,', '),'"'), concat('Supported parameters: "',string-join($supportedParameterNames,', '),'"'),())
                return
                <entry type="OperationOutcome" id="{$operationOutcome/f:id/@value}" version="1" original-mime-type="{$getf:CT_FHIR_XML}" created="{$_now}" lastupdated="{$_now}" fhirVersion="{$getf:strFhirVersion}">
                    <body>{$operationOutcome}</body>
                </entry>
            )
        
        let $objects            := 
            if (empty($projectprefix)) then 
                $setlib:colDecorData//actor[@type] | $setlib:colDecorCache//actor[@type]
            else (
                let $decor := utillib:getDecorByPrefix($projectprefix, $projectversion, $language)
                return
                    utillib:getBuildingBlockRepositories($decor, (), $utillib:strDecorServicesURL)//actor
            )
        
        (: id :)
        let $objects            :=
            if (empty($id)) then ($objects) else (
                let $searchId       := substring-before($id,$getf:PARAMDECOR_ID_VERSION_SEPCHARS)[not(. = '')]
                let $searchEff      := substring-after($id, $getf:PARAMDECOR_ID_VERSION_SEPCHARS)[not(. = '')]
                (: FHIR id may not have colons. This affects using @effectiveDate as part of the StructureDefinition.id
                   Reset the colons if omitted so 2016-10-26T123456 is reset to 2016-10-26T12:34:56
                   Decided to support every variation so even 20161026123456 is supported
                :)
                let $searchEff      := adfhir:hl7TS2dateTime($searchEff)
                return
                    if (empty($searchId)) then (
                        let $o    := $objects[@id = $id]
                        return
                            if ($o[@effectiveDate]) then $o[@effectiveDate = string(max($o/xs:dateTime(@effectiveDate)))] else $o
                    ) else 
                    if (empty($searchEff)) then (
                        let $o    := $objects[@id = $searchId]
                        return
                            if ($o[@effectiveDate]) then $o[@effectiveDate = string(max($o/xs:dateTime(@effectiveDate)))] else $o
                    )
                    else (
                        $objects[@id = $searchId][@effectiveDate = $searchEff]
                    )
            )
        
        (: _id :)
        let $objects            :=
            if (count(request:get-parameter('_id',())[string-length() gt 0]) = 0) then ($objects) else (
                for $p in request:get-parameter('_id',())[string-length() gt 0]
                let $searchId       := substring-before($p,$getf:PARAMDECOR_ID_VERSION_SEPCHARS)[not(. = '')]
                let $searchEff      := substring-after($p, $getf:PARAMDECOR_ID_VERSION_SEPCHARS)[not(. = '')]
                (: FHIR id may not have colons. This affects using @effectiveDate as part of the StructureDefinition.id
                   Reset the colons if omitted so 2016-10-26T123456 is reset to 2016-10-26T12:34:56
                   Decided to support every variation so even 20161026123456 is supported
                :)
                let $searchEff      := adfhir:hl7TS2dateTime($searchEff)
                return
                    if (empty($searchId)) then $objects[@id = $p] else 
                    if (empty($searchEff)) then $objects[@id = $searchId] else (
                        $objects[@id = $searchId][@effectiveDate = $searchEff]
                    )
            )
        
        (: type :)
        let $objects            :=
            if (count(request:get-parameter('type',())[string-length() gt 0]) = 0) then ($objects) else (
                let $s    := 
                    for $type in request:get-parameter('type',())[string-length() gt 0]
                    let $type := if (contains($type, 'system')) then $type || ',organization' else $type
                    let $type := tokenize($type, ',') ! tokenize(., '\|')[last()] ! replace(., '''', '''''')
                    return
                        '[@type = (''' || string-join($type, ''',''') ||  ''')]'
                return
                    util:eval('$objects' || string-join($s, ''))
            )
        
        (: url :)
        let $objects            :=
            if (count(request:get-parameter('url',())[string-length() gt 0]) = 0) then ($objects) else (
                for $p in xmldb:decode-uri(xs:anyURI(request:get-parameter('url',())[string-length() gt 0]))
                let $csurl      := tokenize($p, '\|')[1]
                let $version    := tokenize($p, '\|')[2]
                let $csid       := 
                    if (starts-with($csurl, concat($getf:strFhirServices,'ActorDefinition/'))) then (
                        let $csided := substring-after($csurl, concat($getf:strFhirServices,'ActorDefinition/'))
                        return
                            if (contains($csided, $getf:PARAMDECOR_ID_VERSION_SEPCHARS)) then 
                                substring-before($csided, $getf:PARAMDECOR_ID_VERSION_SEPCHARS) 
                            else $csided
                    )
                    else (
                        utillib:getOIDForCanonicalUri($csurl, (), $projectprefix, $setlib:strKeyFHIRR4)
                    )
                let $csed       := 
                    if (empty($version)) then 
                        if (starts-with($csurl, concat($getf:strFhirServices,'ActorDefinition/'))) then (
                            let $csided := substring-after($csurl, concat($getf:strFhirServices,'ActorDefinition/'))
                            return
                                if (contains($csided, $getf:PARAMDECOR_ID_VERSION_SEPCHARS)) then
                                    adfhir:hl7TS2dateTime(substring-after($csided, $getf:PARAMDECOR_ID_VERSION_SEPCHARS))
                                else ()
                        )
                        else ()
                    else (adfhir:hl7TS2dateTime($version))
                let $byId       := 
                    if (empty($csid)) then () else 
                    if (empty($csed)) then (
                        $objects[@canonicalUri = $csurl] | $objects[@id = $csid]
                    )
                    else (
                        $objects[@id = $csid][@effectiveDate = $csed]
                    )
                return
                    if (empty($version) and count($byId[@effectiveDate]) gt 1) then $byId[@effectiveDate = max($byId/xs:dateTime(@effectiveDate))] else $byId
            )
        
        (: reference :)
        let $objects            :=
            if (count(request:get-parameter('reference',())[string-length() gt 0]) = 0) then ($objects) else (
                for $p in request:get-parameter('reference',())[string-length() gt 0]
                let $csurl      := tokenize($p, '\|')[1]
                let $version    := tokenize($p, '\|')[2]
                let $csid       := 
                    if (starts-with($csurl, concat($getf:strFhirServices,'ActorDefinition/'))) then (
                        let $csided := substring-after($csurl, concat($getf:strFhirServices,'ActorDefinition/'))
                        return
                            if (contains($csided, $getf:PARAMDECOR_ID_VERSION_SEPCHARS)) then 
                                substring-before($csided, $getf:PARAMDECOR_ID_VERSION_SEPCHARS) 
                            else $csided
                    )
                    else (
                        utillib:getOIDForCanonicalUri($csurl, (), $projectprefix, $setlib:strKeyFHIRR4)
                    )
                let $csed       := 
                    if (empty($version)) then 
                        if (starts-with($csurl, concat($getf:strFhirServices,'ActorDefinition/'))) then (
                            let $csided := substring-after($csurl, concat($getf:strFhirServices,'ActorDefinition/'))
                            return
                                if (contains($csided, $getf:PARAMDECOR_ID_VERSION_SEPCHARS)) then
                                    adfhir:hl7TS2dateTime(substring-after($csided, $getf:PARAMDECOR_ID_VERSION_SEPCHARS))
                                else ()
                        )
                        else ()
                    else (adfhir:hl7TS2dateTime($version))
                let $byId       := 
                    if (empty($csid)) then () else 
                    if (empty($csed)) then (
                        $objects[@canonicalUri = $csurl] | $objects[relationship/@ref = $csid]
                    )
                    else (
                        $objects[relationship[@ref = $csid][@flexibility = $csed]]
                    )
                return
                    if (empty($version) and count($byId[relationship/@flexibility]) gt 1) then $byId[relationship[@flexibility = max($byId/relationship/xs:dateTime(@flexibility))]] else $byId
            )
        
        (: identifier :)
        let $objects            :=
            if (count(request:get-parameter('identifier',())[string-length()>0]) = 0) then ($objects) else (
                $objects[@id=request:get-parameter('identifier',())[string-length()>0]]
            )
        (: version :)
        let $objects            :=
            if (count(request:get-parameter('version',())[string-length()>0]) = 0) then ($objects) else (
                $objects[@effectiveDate=request:get-parameter('version',())[string-length()>0]]
            )
        (: lucene - title :)
        let $objects            :=
            if (count(request:get-parameter('name',())[string-length()>0]) = 0) then ($objects) else (
                let $luceneQry  := adfhir:getSimpleLuceneQuery(tokenize(normalize-space(request:get-parameter('name',())[string-length()>0][1]),'[\s\-]'), 'wildcard')
                return
                $objects[ft:query(name, $luceneQry)]
            )
        (: lucene - description :)
        let $objects            :=
            if (count(request:get-parameter('description',())[string-length()>0]) = 0) then ($objects) else (
                let $luceneQry  := adfhir:getSimpleLuceneQuery(tokenize(normalize-space(request:get-parameter('description',())[string-length()>0][1]),'[\s\-]'), 'wildcard')
                return
                $objects[ft:query(desc, $luceneQry)]
            )
        (: publisher :)
        let $objects            :=
            if (count(request:get-parameter('publisher',())[string-length()>0]) = 0) then ($objects) else (
                $objects[ancestor::decor/project/@prefix=request:get-parameter('publisher',())[string-length() gt 0]]
            )
        
        let $objects            :=
            for $actor in $objects[@id]
            let $id     := $actor/@id
            let $ed     := $actor/@effectiveDate
            group by $id, $ed
            return $actor[1]
        
        (:let $expr               := string-join(($expr-identifier, $expr-jurisdiction, $expr-name, $expr-status, $expr-source, $expr-source-system, $expr-source-code, $expr-target, $expr-target-system, $expr-target-code, $expr-url, $expr-version), '')
        let $objects            := if (string-length($expr) = 0) then $objects else util:eval(concat('$objects', $expr)):)
                
        let $hdrs               := 
            if ($doSearch) then
                $headers(: | <header name="X-Search-Expression" value="{$expr}"/>:) | <header name="{$getf:HEADER_CONTENT_DISPOSITION}" value="attachment; filename=Bundle-searchset-{$resourceName}{$response-extension}"/>
            else ()
        let $r                  := request:set-attribute('response.headers', $hdrs)
        
        let $subs               := (
            $operationOutcomeEntry,
            for $sub in subsequence($objects, 1, $count)
            return
                <entry type="ActorDefinition" id="{$id}" version="1" original-mime-type="{$getf:CT_FHIR_XML}" created="{$_now}" lastupdated="{$_now}" fhirVersion="{$getf:strFhirVersion}">
                    <body>{
                        adfhirac:convertDecorActorFHIRActorDefinition($sub,
                            map:merge((
                                map:entry("fhirCanonicalBase", $utillib:strFhirCanonicalBaseURL),
                                map:entry("publisher", ($sub/publishingAuthority, $sub/ancestor::decor/project/copyright[empty(@type) or @type='author'])[1]), 
                                map:entry("language",  ($language, $sub/ancestor::decor/project/@defaultLanguage)[1]),
                                map:entry("projectPrefix", ($projectprefix, $sub/ancestor::decor/project/@prefix)[1]),
                                map:entry("projectVersion", ($projectversion, $sub/ancestor::decor/@versionDate)[1])
                            ))
                        )
                    }</body>
                </entry>
        )
        
        let $r              := 
            if ($doSearch) then 200
            else (
                switch (count($objects))
                case 0 return 404
                case 1 return 200
                default return (
                    error(QName('http://art-decor.org/ns/fhir/error','ResourceAmbiguous'),concat('Resource occurred ',count($objects),' times. Read is ambiguous. type=',$resourceName,' _id=',$id))
                )
            )
        
        let $r              := request:set-attribute('response.http-status', $r)
        
        return
            if ($doSearch) then (
                let $results        := adfhir:saveBundle($subs, $getf:BUNDLE_SEARCHSET, $count, $sort)
                return
                    adfhir:getResourceSnapshot($results/@type, $results/@id, $offset, $count)/descendant-or-self::f:*[1]
            )
            else (
                $subs/descendant-or-self::f:*[1]
            )
    }
    (: Occurs when util:eval() fails. This might be due our own programming errors, but let's not go there :-) :)
    catch java:org.exist.xquery.StaticXQueryException {
        let $desc   := $err:code || '. Could not retrieve result(s) using ' || string-join(($resourcePath,request:get-query-string()), '?') || '''. Please check your parameters.'
        let $r      := request:set-attribute('response.http-status', $getf:STATUS_HTTP_400_BAD_REQUEST)
        
        return adfhir:operationOutCome('error', (), $desc, ())
    }
    catch * {
        let $desc   := $err:code || ' ' || $err:description || '. URL: ' || string-join(($resourcePath,request:get-query-string()), '?') 
        let $r      := request:set-attribute('response.http-status', $getf:STATUS_HTTP_500_INTERNAL_ERROR)
        
        return adfhir:operationOutCome('error', (), $desc, ())
    }

let $r                  := if (empty($result)) then () else request:set-attribute('response.contents', $result)

(:return single result. either single Resource, or a Bundle we've created:)
return
    $result
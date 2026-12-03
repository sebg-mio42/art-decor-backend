xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
import module namespace adfhir      = "http://art-decor.org/ns/fhir/4.0" at "../api/api-fhir.xqm";
import module namespace adfhirvs    = "http://art-decor.org/ns/fhir/4.0/valueset" at "../api/api-fhir-valueset.xqm";
import module namespace getf        = "http://art-decor.org/ns/fhir-settings" at "../api/fhir-settings.xqm";
import module namespace utillib     = "http://art-decor.org/ns/api/util" at "../../../api/modules/library/util-lib.xqm";
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";
import module namespace tcsapi      = "http://art-decor.org/ns/api/terminology/codesystem" at "../../../api/modules/terminology-codesystem-api.xqm";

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

let $result             := 
    try {
        let $language   := request:get-parameter('language', ())[string-length() gt 0][1]
        let $supportedParameterNames    := ('_id', 'url', 'identifier', 'version', 'effective', 'status', 'publisher', 'name', 'title', 'description', 'reference', '_count', '_sort', '_format', 'filter')
        let $unsupportedParameterNames  := request:get-parameter-names()[not(. = $supportedParameterNames)]
        let $operationOutcomeEntry1     := if ($doSearch and count($unsupportedParameterNames) gt 0) then (
                let $operationOutcome   :=
                    adfhir:operationOutCome($getf:OPERATIONOUTCOME_SEVERITY_WARNING,(),'MSG_PARAM_UNKNOWN', concat('Unsupported search parameters "',string-join($unsupportedParameterNames,', '),'"'), concat('Supported parameters: "',string-join($supportedParameterNames,', '),'"'),())
                return
                <entry type="OperationOutcome" id="{$operationOutcome/f:id/@value}" version="1" original-mime-type="{$getf:CT_FHIR_XML}" created="{$_now}" lastupdated="{$_now}" fhirVersion="{$getf:strFhirVersion}">
                    <body>{$operationOutcome}</body>
                </entry>
            ) else ()
            
        (: Where the content of the parameter is syntactically incorrect, servers SHOULD return an error. However, where the issue is a logical condition (e.g. unknown subject or code), the server 
           SHOULD process the search, including processing the parameter - with the result of returning an empty search set, since the parameter cannot be satisfied.

           In such cases, the search process MAY include an OperationOutcome in the search set that contains additional hints and warnings about the search process. This is included in the search 
           results as an entry with a search mode of outcome. Clients can use this information to improve future searches.
        :)
        let $operationOutcomeEntry2     := 
            if ($doSearch) then
                if (empty(request:get-parameter('status',())[string-length() gt 0])) then () else (
                    for $p in request:get-parameter('status',())[string-length() gt 0]
                    let $p    := if (contains($p, '|')) then substring-after($p, '|') else $p
                    let $pf   := adfhirvs:fhirStatus2decorStatuses($p)
                    return
                        if (empty($pf)) then (
                            let $operationOutcome := 
                                adfhir:operationOutCome($getf:OPERATIONOUTCOME_SEVERITY_WARNING,(),'MSG_PARAM_UNKNOWN', concat('Unsupported search parameter value for ''status'': "',$p,'"'), 'Supported parameter values: active, draft, or deprecated', ())
                            return
                            <entry type="OperationOutcome" id="{$operationOutcome/f:id/@value}" version="1" original-mime-type="{$getf:CT_FHIR_XML}" created="{$_now}" lastupdated="{$_now}" fhirVersion="{$getf:strFhirVersion}">
                                <body>{$operationOutcome}</body>
                            </entry>
                        )
                        else ()
                    
                )
            else ()
        let $operationOutcomeEntry      := $operationOutcomeEntry1 | $operationOutcomeEntry2
        
        let $objects      := 
            if (empty($projectprefix) or empty($projectversion)) then 
                $setlib:colDecorData//valueSet | $setlib:colDecorCache//valueSet 
            else (
                let $decor := utillib:getDecorByPrefix($projectprefix, $projectversion, $language)
                return
                    utillib:getBuildingBlockRepositories($decor, (), $utillib:strDecorServicesURL)//valueSet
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
                            $o[@effectiveDate = string(max($o/xs:dateTime(@effectiveDate)))]
                    ) else 
                    if (empty($searchEff)) then (
                        let $o    := $objects[@id = $searchId]
                        return
                            $o[@effectiveDate = string(max($o/xs:dateTime(@effectiveDate)))]
                    )
                    else (
                        $objects[@id = $searchId][@effectiveDate = $searchEff]
                    )
            )
        
        (: _id :)
        let $objects            :=
            if (empty(request:get-parameter('_id',())[string-length() gt 0])) then ($objects) else (
                for $p in request:get-parameter('_id',())[string-length() gt 0]
                let $searchId       := substring-before($p,$getf:PARAMDECOR_ID_VERSION_SEPCHARS)[not(. = '')]
                let $searchEff      := substring-after($p, $getf:PARAMDECOR_ID_VERSION_SEPCHARS)[not(. = '')]
                (: FHIR id may not have colons. This affects using @effectiveDate as part of the StructureDefinition.id
                   Reset the colons if omitted so 2016-10-26T123456 is reset to 2016-10-26T12:34:56
                   Decided to support every variation so even 20161026123456 is supported
                :)
                let $searchEff      := adfhir:hl7TS2dateTime($searchEff)
                return
                    $objects[@id = $searchId][@effectiveDate = $searchEff]
                    
                    (: this is not right ... the Resource.id will always be id--effectiveDate so cannot match on id only :)
                    (:if (empty($searchId)) then $objects[@id = $p] else 
                    if (empty($searchEff)) then $objects[@id = $searchId] else (
                        $objects[@id = $searchId][@effectiveDate = $searchEff]
                    ):)
            )
        
        (: identifier as token. Expect: urn:oid:1.2.3, urn:ietf:rfc:3986|urn:oid:1.2.3, |urn:oid:1.2.3 or urn:ietf:rfc:3986|
        Note that only sending a system (the last example above) will not yield anything ...
        :)
        let $objects      :=
            if (empty(request:get-parameter('identifier',())[string-length() gt 0])) then ($objects) else (
                let $paramt   := request:get-parameter('identifier',())[string-length() gt 0]
                let $param    := 
                    for $p in $paramt
                    let $p := if (contains($p, '|')) then substring-after($p, '|') else $p
                    return
                        replace($p, '^urn:oid:', '')
                
                return
                    if (empty($param)) then 
                        (: if the identifier is "any oid" then nothing to select else it cannot be any object in decor as they all have an oid for id :)
                        if (starts-with($paramt, 'urn:ietf:rfc:3986')) then $objects else () 
                    else (
                        $objects[@id = $param]
                    )
            )
        
        (: version as token - but expect string :)
        let $objects      :=
            if (empty(request:get-parameter('version',())[string-length() gt 0])) then ($objects) else (
                $objects[@effectiveDate = request:get-parameter('version',())[string-length() gt 0]]
            )
        
        (: status as token :)
        let $objects      :=
            if (empty(request:get-parameter('status',())[string-length() gt 0])) then ($objects) else (
                let $paramt   := request:get-parameter('status',())[string-length() gt 0]
                let $param    := 
                    for $p in $paramt
                    let $p    := if (contains($p, '|')) then substring-after($p, '|') else $p
                    return
                        adfhirvs:fhirStatus2decorStatuses($p)
                
                return
                    if (empty($param)) then () else (
                        $objects[@statusCode = $param]
                    )
            )
        
        (: effective as date - Cannot repeat or have multiple values. Allowed: eq, ne, gt, ge, lt, le, sa, eb, ap :)
        let $objects      :=
            if (empty(request:get-parameter('effective',())[string-length() gt 0])) then ($objects) else (
                let $param  := request:get-parameter('effective',())
                (: get prefix if any :)
                let $ppfx   := if (matches($param, '^[a-z]{2}')) then substring($param, 1, 2) else ()
                (: get value maybe after prefix :)
                let $pval   := if (matches($param, '^[a-z]{2}')) then substring($param, 3) else $param
                let $pval   := 
                    if ($pval castable as xs:dateTime) then substring($pval, 1, 19) else
                    if ($pval castable as xs:date) then substring($pval, 1, 10) || 'T00:00:00' else (
                        let $mval := replace($pval, '^(\d{4}(-\d{2}(-\d{2}(T\d{2}(:\d{2}(:\d{2})?)?)?)?)?).*', '$1')
                        return
                            $pval || substring('0000-01-01T00:00:00', string-length($pval) + 1)
                    )
                return
                    switch ($ppfx)
                    case 'ne' return $objects[not(@effectiveDate = $pval)]
                    case 'gt'
                    case 'sa' return $objects[xs:dateTime(@effectiveDate) gt xs:dateTime($pval)]
                    case 'ge' return $objects[xs:dateTime(@effectiveDate) ge xs:dateTime($pval)]
                    case 'lt'
                    case 'eb' return $objects[xs:dateTime(@effectiveDate) lt xs:dateTime($pval)]
                    case 'le' return $objects[xs:dateTime(@effectiveDate) le xs:dateTime($pval)]
                    (: bizarre use case ... chose +/- 3 day range until we have data that convinces otherwise. don't expect that day will ever come :)
                    case 'ap' return $objects[xs:dateTime(@effectiveDate) ge xs:dateTime($pval) - xs:dayTimeDuration('P3D')][xs:dateTime(@effectiveDate) le xs:dateTime($pval) + xs:dayTimeDuration('P3D')]
                    (:case 'eq':)
                    default return $objects[@effectiveDate = $pval] 
            )
        
        (: url :)
        (: a Resource url could be "this servers default url"
           1. concat($getf:strFhirServices,'ValueSet/',$object/@id,$getf:PARAMDECOR_ID_VERSION_SEPCHARS,encode-for-uri(replace($object/@effectiveDate,'[^\d]','')))
              or
           2. some url that was assigned through a URI property of type "HL7-FHIR-System-URI-Preferred"
           
           The first URL actually would contain the version that FHIR also allows you to attach through the pipe character. So the ValueSet URL could contain
           and possibly even contradict the version trailing the pipe symbol. Prefer a version trailing the pipe, fallback to URL parsing.
        :)
        let $objects            :=
            if (empty(request:get-parameter('url',())[string-length() gt 0])) then ($objects) else (
                for $p in request:get-parameter('url',())[string-length() gt 0]
                let $vsurl      := tokenize($p, '\|')[1]
                let $version    := tokenize($p, '\|')[2]
                let $vss        := $objects[@canonicalUri = $vsurl]
                
                return
                    if ($vss[@id]) then
                        (: no version: get any, version as xs:dateTime: get match based on effectiveDate, other: assume it is a versionLabel :)
                        if (empty($version)) then $vss else if ($version castable as xs:dateTime) then $vss[@effectiveDate = $version] else $vss[@versionLabel = $version]
                    else (
                        let $vsided := substring-after($vsurl, 'ValueSet/')
                        let $vsid   := 
                            if (contains($vsided, $getf:PARAMDECOR_ID_VERSION_SEPCHARS)) then substring-before($vsided, $getf:PARAMDECOR_ID_VERSION_SEPCHARS) else $vsided
                        let $vsid   := $vsid[utillib:isOid(.)]
                        (: Example: http://terminology.hl7.org/ValueSet/v3-AdministrativeGender would not contain an @id, 
                                    but can be resolved into 2.16.840.1.113883.1.11.1 :)
                        let $vsid     := 
                            if (empty($vsid)) then utillib:getOIDForCanonicalUri($vsurl, $version, (), $setlib:strKeyFHIRR4) else ($vsid)
                        
                        let $vsed   := 
                            if (empty($version)) then
                                if (empty($vsid)) then () else (
                                    let $vsedstring :=
                                        if (contains($vsided, $getf:PARAMDECOR_ID_VERSION_SEPCHARS)) then substring-after($vsided, $getf:PARAMDECOR_ID_VERSION_SEPCHARS) else ()
                                    
                                    return adfhir:hl7TS2dateTime($vsedstring)
                                )
                            else (
                                $version
                            )

                        let $vss    := 
                            if (empty($vsid)) then () else (
                                if (empty($vsed)) then (
                                    let $allbyid  := $objects[@id = $vsid]
                                    return
                                        $allbyid[@effectiveDate = max($allbyid/xs:dateTime(@effectiveDate))]
                                ) 
                                else 
                                if ($vsed castable as xs:dateTime) then ( 
                                    $objects[@id = $vsid][@effectiveDate = $vsed] 
                                )
                                else (
                                    $objects[@id = $vsid][@versionLabel = $vsed]
                                )
                            )
                        return
                            $vss
                    )
            )
        
        (: lucene - name :)
        let $objects            :=
            if (empty(request:get-parameter('name',())[string-length() gt 0])) then ($objects) else (
                let $luceneQry  := adfhir:getSimpleLuceneQuery(tokenize(lower-case(normalize-space(request:get-parameter('name',())[string-length() gt 0][1])),'[\s\-]'), 'wildcard')
                return
                    $objects/@name[ft:query(., $luceneQry)]/..
            )
        
        (: lucene - title :)
        let $objects            :=
            if (empty(request:get-parameter('title',())[string-length() gt 0])) then ($objects) else (
                let $luceneQry  := adfhir:getSimpleLuceneQuery(tokenize(lower-case(normalize-space(request:get-parameter('title',())[string-length() gt 0][1])),'[\s\-]'), 'wildcard')
                return
                    $objects/@displayName[ft:query(., $luceneQry)]/..
            )
        
        (: lucene - description :)
        let $objects            :=
            if (empty(request:get-parameter('description',())[string-length() gt 0])) then ($objects) else (
                let $luceneQry  := adfhir:getSimpleLuceneQuery(tokenize(lower-case(normalize-space(request:get-parameter('description',())[string-length() gt 0][1])),'[\s\-]'), 'wildcard')
                return
                    $objects/desc[ft:query(., $luceneQry)]/..
            )
        
        (: lucene - publisher :)
        let $objects            :=
            if (empty(request:get-parameter('publisher',())[string-length() gt 0])) then ($objects) else (
                let $param      := request:get-parameter('publisher',())[string-length() gt 0]
                return
                    $objects[ancestor::decor[project[@prefix = $param]]]
            )
        
        (: project :)
        let $objects            :=
            if (empty($projectprefix)) then $objects else if (not(empty($projectversion))) then $objects else (
                let $decorProject   := utillib:getDecorByPrefix($projectprefix)
                let $vsids          := $decorProject//valueSet/@id | $decorProject//valueSet/@ref
                
                return
                $objects[@id = $vsids] 
            )
        
        (: reference as uri :)
        (: A code system included or excluded in the value set or an imported value set
            strategy:
              - urn:oid:1.2.3 look for //@codeSystem = '1.2.3'
              - urn:uuid:... not supported in decor - cannot process
              - http://...CodeSystem/id--effectiveDate look for codeSystem[@canonicalUri = 'http://...CodeSystem/id--effectiveDate'] 
                if found: stop. 
                if not found: look for codeSystem[@id = X][@effectiveDate = Y]
        :)
        let $objects            :=
            if (empty(request:get-parameter('reference',())[string-length() gt 0])) then ($objects) else (
                for $p in request:get-parameter('reference',())[string-length() gt 0]
                let $refurl     := tokenize($p, '\|')[1][string-length() gt 0]
                let $refvers    := tokenize($p, '\|')[2][string-length() gt 0]
                let $refoid      := 
                    if (starts-with($refurl, 'urn:oid:')) then
                        substring-after($refurl, 'urn:oid:')[utillib:isOid(.)]
                    else (
                        utillib:getOIDForCanonicalUri($refurl, $refvers, (), $getf:strFhirVersionShort)
                    )
                let $res1        := if (empty($refvers)) then $objects//*[@codeSystem = $refoid] else $objects//*[@codeSystem = $refoid][@codeSystemVersion = $refvers]
                let $res2        := if (empty($refvers)) then $objects//include[@ref = $refoid] else $objects//include[@ref = $refoid][@flexibility = $refvers]
                return
                    ($res1 | $res2)/ancestor::valueSet
            )
        
        let $objects      :=
            for $valueSet in $objects[@id]
            let $id     := $valueSet/@id
            let $ed     := $valueSet/@effectiveDate
            group by $id, $ed
            return $valueSet[1]
        
        let $check      :=
            if ($doOperation = '$expand') then (
                switch (count($objects))
                case 0 return (
                    error(QName('http://art-decor.org/ns/fhir/error','UnsupportedRequest'), 'ValueSet to expand not found. This server does not support expansion of value sets supplied in a request. Please use this operation on readily saved value sets.')
                )
                case 1 return ()
                default return (
                    error(QName('http://art-decor.org/ns/fhir/error','UnsupportedRequest'), 'This server does not support expansion of more than one ValueSet at a time. Found: ' || count($objects) || '. doSearch: ' || $doSearch || '.')
                )
            )
            else ()
        
        let $expandParams   :=
            if ($doOperation = '$expand') then (
                let $expandFilter       := normalize-space(lower-case(request:get-parameter('filter',())))[string-length() gt 0]
                let $expandCount        := request:get-parameter('count',())[string-length() gt 0][. castable as xs:integer]
                (: these 4 are not supported in the tcsapi function just yet, but could be useful :)
                let $expandDesignations := not(request:get-parameter('includeDesignations', 'true') = 'false')
                let $includeDefinition  := not(request:get-parameter('includeDefinition', 'true') = 'false')
                let $designation        := array:flatten(for $d in request:get-parameter('designation',())[not(. = '')] return tokenize($d, ','))
                let $displayLanguage    := request:get-parameter('displayLanguage',())[not(. = '')][1]
                (:let $check              := error(xs:QName('adfhirvs:check'), 'Count is ' || $expandCount):)
                return
                    map {
                        "maxResults": xs:integer(($expandCount, 1000)[1]),
                        "expand": true(),
                        "debug": false(),
                        "searchString": $expandFilter,
                        "expandDesignations": $expandDesignations,
                        "includeDefinition": $includeDefinition,
                        "designation": $designation,
                        "displayLanguage": $displayLanguage
                    }
            )
            else ()
            
        let $subs           := (
            $operationOutcomeEntry,
            if (count($objects) le $count) then () else (
                let $operationOutcome   :=
                    adfhir:operationOutCome($getf:OPERATIONOUTCOME_SEVERITY_WARNING,(),concat('More results than maximum of ',$count,' found: "',count($objects),'". Only the first ',$count,' are returned.'),())
                return
                <entry type="OperationOutcome" id="{$operationOutcome/f:id/@value}" version="1" original-mime-type="{$getf:CT_FHIR_XML}" created="{$_now}" lastupdated="{$_now}" fhirVersion="{$getf:strFhirVersion}">
                    <body>{$operationOutcome}</body>
                </entry>
            )
            ,
            (:let $vss            := if ($count gt 0) then subsequence($objects[@id], 1, $count) else ():)
            for $valueSet in $objects[@id]
            let $lang           := $valueSet/ancestor::decor/project/@defaultLanguage
            let $rawValueSet    := utillib:getRawValueSet($valueSet, (), $lang, true())
            return
                <entry type="ValueSet" id="{$id}" version="1" original-mime-type="{$getf:CT_FHIR_XML}" created="{$_now}" lastupdated="{$_now}" fhirVersion="{$getf:strFhirVersion}">
                    <body>
                    {
                        if ($doOperation = '$expand') then (
                            adfhirvs:convertDecorExpandedValueSet2FHIRValueSet(tcsapi:getValueSetExpansionSet($rawValueSet, $expandParams), $expandParams)
                        )
                        else (
                            adfhirvs:convertDecorValueSet2FHIRValueSet($rawValueSet)
                        )
                    }
                    </body>
                </entry>
        )
        
        let $hdrs               := 
            if ($doSearch) then
                $headers (:| <header name="X-Search-Expression" value="{$expr}"/>:) | <header name="{$getf:HEADER_CONTENT_DISPOSITION}" value="attachment; filename=Bundle-searchset-{$resourceName}{$response-extension}"/>
            else ()
        let $r                  := request:set-attribute('response.headers', $hdrs)
                
        let $r              := 
            if ($doSearch) then 200
            else (
                switch (count($objects))
                case 0 return 404
                case 1 return 200
                default return (
                    error(QName('http://art-decor.org/ns/fhir/error','ResourceAmbiguous'), concat('Resource occurred ',count($objects),' times. Read is ambiguous. type=',$resourceName,' _id=',$id))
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
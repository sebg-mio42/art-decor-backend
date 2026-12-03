xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
(:~
:   /decor/services/ValidateCode?prefix=demo1-&id=2.16.840.1.113883.3.1937.99.62.3.11.5&effectiveDate=2011-07-25T15:22:56&code=P&codeSystem=2.16.840.1.113883.3.1937.99.62.3.5.1
:   /decor/services/ValidateCode?prefix=demo1-&id=2.16.840.1.113883.2.4.3.11.60.40.2.0.1.2&code=OR
:)
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";
import module namespace utillib     = "http://art-decor.org/ns/api/util" at "../../../api/modules/library/util-lib.xqm";
import module namespace tcsapi      = "http://art-decor.org/ns/api/terminology/codesystem" at "../../../api/modules/terminology-codesystem-api.xqm";

declare variable $artDeepLinkServices   := utillib:getServerURLServices();
declare variable $useLocalAssets        := if (request:exists()) then request:get-parameter('useLocalAssets','false') else 'false';
declare variable $download              := if (request:exists()) then request:get-parameter('download','false') else '';
(:When called with localAssets=true then we need relative local paths, else 
    we need our server services URL, but with matching scheme (http or https)
    If the scheme is https and servicesUrl is http this leads to a security 
    problem in some browsers
:)
declare variable $resourcePath          := if ($download='true') then ('https://assets.art-decor.org/ADAR/rv/assets') else if ($useLocalAssets = 'true') then ('../assets') else ('../core/assets');

let $format             := if (request:exists()) then request:get-parameter('format','html')[string-length() gt 0][1] else ('html')
let $language           := if (request:exists()) then request:get-parameter('language',$setlib:strArtLanguage)[string-length() gt 0][1] else ($setlib:strArtLanguage)

let $id                 := if (request:exists()) then request:get-parameter('id',())[string-length() gt 0][1] else ()
let $effectiveDate      := if (request:exists()) then request:get-parameter('effectiveDate','dynamic')[string-length() gt 0][1] else ()

let $check              :=
    if (empty($id)) then
        error(xs:QName('utillib:MissingParameter'), 'Missing required parameter id. This parameter should contain a value set id')
    else ()

let $code               := if (request:exists()) then request:get-parameter('code',())[string-length() gt 0][1] else ()
let $codeSystem         := if (request:exists()) then request:get-parameter('codeSystem',())[string-length() gt 0][1] else ()

let $check              :=
    if (empty($id)) then
        error(xs:QName('utillib:MissingParameter'), 'Missing required parameter code. Without a code, there''s nothing to do')
    else ()


let $projectPrefix      := if (request:exists()) then request:get-parameter('prefix',())[string-length() gt 0][1] else ()
let $projectVersion     := if (request:exists()) then request:get-parameter('version',())[string-length() gt 0][1] else ()

let $expandCount        := ()
let $expandFilter       := ()
let $expandDesignations := false()
let $includeDefinition  := false()
let $designation        := ()
let $displayLanguage    := $language
let $expandParams       :=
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

let $valueSets          := 
    if (empty($projectPrefix)) then 
        utillib:getValueSetById($id, $effectiveDate)
    else (
        utillib:getValueSetById($id, $effectiveDate, $projectPrefix, $projectVersion, $language)
    )
let $valueSets          :=
    switch (count($valueSets))
    case 0 return error(xs:QName('utillib:NotFound'), concat('Value set not found. Parameters: ', if (request:exists()) then request:get-query-string() else ()))
    case 1 return tcsapi:getValueSetExpansionSet(utillib:getRawValueSet($valueSets, (), $language, true()), $expandParams)/expansion
    default return error(xs:QName('utillib:MultipleFound'), concat('Multiple value sets found. Please use exact version of the value set, or inform your system administrator. Parameters: ', if (request:exists()) then request:get-query-string() else ()))

let $result             := 
    if (empty($codeSystem)) then
        $valueSets//*[@code = $code]
    else (
        $valueSets//*[@code = $code][@codeSystem = $codeSystem] | $valueSets//include[@codeSystem = $codeSystem]
    )
    
return
    <result>{$result}</result>
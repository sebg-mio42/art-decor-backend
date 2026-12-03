xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
import module namespace utillib     = "http://art-decor.org/ns/api/util" at "../../../api/modules/library/util-lib.xqm";
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";

import module namespace utilhtml    = "http://art-decor.org/ns/api/util-html" at "../../../api/modules/library/util-html-lib.xqm";

declare namespace hl7   = "urn:hl7-org:v3";
declare namespace xs    = "http://www.w3.org/2001/XMLSchema";

declare option exist:timeout "180000";  (: see https://art-decor.atlassian.net/browse/AD30-2071 :)

declare variable $artDeepLinkServices   := utillib:getServerURLServices();
declare variable $useLocalAssets        := if (request:exists()) then request:get-parameter('useLocalAssets','false') else 'false';
declare variable $download              := if (request:exists()) then request:get-parameter('download','false') else '';
(:When called with localAssets=true then we need relative local paths, else 
    we need our server services URL, but with matching scheme (http or https)
    If the scheme is https and servicesUrl is http this leads to a security 
    problem in some browsers
:)
declare variable $resourcePath          := if ($download='true') then ('https://assets.art-decor.org/ADAR/rv/assets') else if ($useLocalAssets = 'true') then ('../assets') else ('../core/assets');

declare variable $docMessages           := $utilhtml:docHtmlNames;

let $inline  := if (request:exists()) then request:get-parameter('inline', ())='true' else false()
let $xslFile := xs:anyURI(concat('xmldb:exist://',$setlib:root,'decor/services/resources/stylesheets/decor-transaction-group-2-svg.xsl'))

(: let $projectId := request:get-parameter('id','') :)
(: let $projectName := request:get-parameter('name','') :)
let $projectPrefix          := 
    if (request:exists()) then 
        if (request:get-parameter-names()[. = 'project']) then 
            request:get-parameter('project', ())
        else (
            request:get-parameter('prefix', ())
        )
    else ()
let $language      := request:get-parameter('language',$setlib:strArtLanguage)
let $xsltOptions   := 
    <parameters>
        <param name="doFunctionalView" value="true"/>
        <param name="doTechnicalView" value="false"/>
        <param name="language" value="{$language}"/>
        <param name="transactionGroupId" value="{request:get-parameter('id','')}"/>
        <param name="transactionGroupEffectiveDate" value="{request:get-parameter('effectiveDate','')}"/>
        <param name="inline" value="{$inline}"/>
        <param name="textFunctionalPerspective" value="{utilhtml:getMessage($docMessages,'textFunctionalPerspective',$language)}"/>
        <param name="textTechnicalPerspective" value="{utilhtml:getMessage($docMessages,'textTechnicalPerspective',$language)}"/>
    </parameters>

let $html := 
    if (string-length($projectPrefix)>0) then
        let $decorProject   := $setlib:colDecorData//decor[project/@prefix=$projectPrefix]
        return
        transform:transform($decorProject, $xslFile, $xsltOptions)
    else (
        <html>
            <head>
                <title>{utilhtml:getMessage($docMessages,'titleError',$language)}</title>
                <link href="{$resourcePath}/css/default.css" rel="stylesheet" type="text/css"/>
            </head>
            <body>
                <h1>{utilhtml:getMessage($docMessages,'errorRetrieveTransactionGroupDiagramNotEnoughParameters',$language)}</h1>
            </body>
        </html>
    )
return
    if ($html[local-name()='html']) then (
        response:set-header('Content-Type','text/html'),
        $html
    ) else (
        response:set-header('Content-Type','image/svg+xml'),
        if (empty($html)) then (<svg xmlns="http://www.w3.org/2000/svg" version="1.1" height="16px" width="16px" style="fill:#ffffff;fill-opacity:1;stroke:#000000;stroke-width:0"/>) else ($html)
    )
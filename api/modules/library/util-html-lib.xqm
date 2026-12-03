xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)

module namespace utilhtml               = "http://art-decor.org/ns/api/util-html";

import module namespace utillib         = "http://art-decor.org/ns/api/util" at "util-lib.xqm";
import module namespace setlib          = "http://art-decor.org/ns/api/settings" at "settings-lib.xqm";
import module namespace adterm          = "http://art-decor.org/ns/terminology" at "/db/apps/terminology/api/api-terminology.xqm";

(: order is important!! :)
declare variable $utilhtml:columnNamesConcept   := (
    'columnName', 
    'columnID', 
    'columnMandatory',
    'columnConformance',
    'columnCardinality', 
    'columnMax',
    'columnCCD',
    'columnDatatype',
    'columnProperty',
    'columnExample',
    'columnCodes',
    'columnDescription',
    'columnObligation',
    'columnContext',
    'columnSource',
    'columnRationale',
    'columnOperationalization',
    'columnComment',
    'columnMapping', 
    'columnCondition',
    'columnEnableWhen',
    'columnStatus',
    'columnCommunity',
    'columnTerminology',
    'columnIdentifier',
    'columnValueSet',
    'columnType',
    'columnParent',
    'columnInherit'
);

declare variable $utilhtml:STATUSCODES-INACTIVE := ('cancelled','rejected','deprecated');
declare variable $utilhtml:STATUSCODES-DRAFT    := ('new','draft','pending');
declare variable $utilhtml:seetype              := 'live-services-vue';
declare variable $utilhtml:strAD3ServerURL      := $utillib:strAD3ServerURL || '#/';
declare variable $utilhtml:strArtURL            := utillib:getServerURLArt();
declare variable $utilhtml:strServicesURL       := utillib:getServerURLServices();
declare variable $utilhtml:serverLogo           := utillib:getServerLogo();
declare variable $utilhtml:strServerURLArtApi   := utillib:getServerURLArtApi();
declare variable $utilhtml:docHtmlNames         := utilhtml:getHtmlNames(); 

(: Build the main HTML view for valueset :)

declare function utilhtml:convertObject2Html(
    $objects as node()*, 
    $language as xs:string,
    $header as xs:boolean, 
    $collapsable as xs:boolean, 
    $version as xs:string?,
    $decor as element(decor)?,
    $seetype as xs:string?
    )  as node() {
    
    let $language                       := if (empty($language[not(. = '')]) or $language = '*') then ($decor/project/@defaultLanguage)[1] else $language
    let $seetype                        := if (empty($seetype)) then $utilhtml:seetype else $seetype
    let $projectPrefix                  := if ($decor) then $decor/project/@prefix else $objects//@ident[1]
    
    (: set all generic variables :)
    let $bindingBehaviorValueSetsURL    := $utilhtml:strServerURLArtApi || '/valueset/$view?project=' || $projectPrefix || '&amp;release=' || $version || '&amp;language=' || $language
    
    let $xsltParameters                 :=  
    <parameters>
        <param name="useLatestDecorVersionString"   value="{not(empty($version))}"/>
        <param name="latestVersion"                 value="{$version}"/>
        <param name="projectDefaultLanguage"        value="{$language}"/>
        <param name="artdecordeeplinkprefix"        value="{$utilhtml:strArtURL}"/>
        <param name="seeThisUrlLocation"            value="{$seetype}"/>
        <param name="displayHeader"                 value="{$header}"/>
        <param name="bindingBehaviorValueSetsURL"   value="{$bindingBehaviorValueSetsURL}"/>
        <param name="switchCreateTreeTableHtml"     value="{$collapsable}"/>
    </parameters>

    let $logo                           := utilhtml:getLogo($projectPrefix)

    let $url                            := if ($decor) then $decor/project/reference[@url castable as xs:anyURI]/@url else ()       
    
    let $strCollapse                    := utilhtml:getMessage($utilhtml:docHtmlNames, 'collapse', $language)
    let $strExpand                      := utilhtml:getMessage($utilhtml:docHtmlNames, 'expand', $language)
    let $strGoTo                        := utilhtml:getMessage($utilhtml:docHtmlNames, 'goTo', $language)
    
    let $resourcePath                   := if(contains($utillib:strDecorServicesURL,'localhost')) then '/exist/apps/decor/core/assets' else '/decor/core/assets'
    
    (: set all object dependent variables - we have ValusSet, CodeSystem  and Template using a stylesheet for transforming to an html-view:)
    let $objectName                     := 
        if (exists($objects/descendant-or-self::valueSet)) then 'ValueSet'
        else if (exists($objects/descendant-or-self::codeSystem)) then 'CodeSystem'
        else if (exists($objects/descendant-or-self::template)) then 'Template'
        else if (exists($objects/descendant-or-self::conceptMap)) then 'ConceptMap'
        else ()
     
    let $objectCount                          := 
        switch ($objectName)
        case 'ValueSet' return count($objects/descendant-or-self::valueSet[@id])
        case 'CodeSystem' return count($objects/descendant-or-self::codeSystem[@id])
        case 'Template' return count($objects/template/template[@id])
        case 'ConceptMap' return count($objects/descendant-or-self::conceptMap[@id])
        default return 0
    
    let $strHeader                      := utilhtml:getMessage($utilhtml:docHtmlNames, $objectName, $language)
    let $strHeaders                     := utilhtml:getMessage($utilhtml:docHtmlNames, $objectName || 's', $language)
    
    let $title                          := 
        if ($objectCount=1) then $strHeader || ' ' || $objects//@name[1]/string() else $strHeaders

    let $href                           := 
        (:if ($objectName = 'ConceptMap') then 
            $utilhtml:strAD3ServerURL || $projectPrefix || '/project/project-index/conceptmaps'
        else 
        :)    $utilhtml:strAD3ServerURL || $projectPrefix || '/project/project-index/' || lower-case($objectName || 's')

    let $xslt                           := 'xmldb:exist://' || $setlib:strDecorCore || '/' || $objectName || '2html.xsl'
    
    (:this preserves configuration like @deeplinkprefix, and project/restURI for FHIR:)
    let $inputPackage            := 
            <decor>
            {
                $decor/@*, 
                if ($decor/@deeplinkprefix) then () else if ($utilhtml:strArtURL) then 
                    attribute deeplinkprefix {$utilhtml:strArtURL}
                else (),
                if ($decor/@deeplinkprefixservices) then () else if ($utillib:strDecorServicesURL) then 
                    attribute deeplinkprefixservices {$utillib:strDecorServicesURL}
                else (),
                if ($decor/@deeplinkprefixservicesfhir) then () else if ($utillib:strFhirServicesURL) then 
                    attribute deeplinkprefixservicesfhir {$utillib:strFhirServicesURL}
                else (),
                $decor/project
            }
            {
                if ($objectName = 'Template') then <template>{$objects/template/template[@id]}</template> else <terminology>{$objects}</terminology>
            }
            </decor>

    return 
        <html xmlns="http://www.w3.org/1999/xhtml" xml:lang="{substring($language,1,2)}" lang="{substring($language,1,2)}">
            <head>
                <meta http-equiv="Content-Type" content="text/xhtml; charset=utf-8"/>
                <title>{$title}</title>
                {
                if ($collapsable) then (
                    <link href="{$resourcePath}/css/retrieve-template.css" rel="stylesheet" type="text/css"></link>, 
                    <link href="{$resourcePath}/decor.css" rel="stylesheet" type="text/css"></link>, 
                    <style type="text/css">body {{ background-color: white; }}</style>,
                    <script type="text/javascript" src="{$resourcePath}/scripts/jquery-1.11.3.min.js">jquery-1.11.3.min.js</script>, 
                    <script type="text/javascript" src="{$resourcePath}/scripts/jquery.treetable.js">jquery.treetable.js</script>, 
                    <script type="text/javascript" src="{$resourcePath}/scripts/retrieve-transaction.js">retrieve-transaction.js</script>, 
                    <script type="text/javascript">
                        window.treeTableCollapsed = true;
                        window.treeTableStringCollapse = '{$strCollapse/string()}';
                        window.treeTableStringExpand = '{$strExpand/string()}';
                        window.treeTableColumn = 0;
                    </script> 
                    )
                else <link href="{$resourcePath}/decor.css" rel="stylesheet" type="text/css"/>
                }
            </head>    
            <body>
            {
                if ($header) then (     
                 <table width="100%">
                    <tr>
                        <td align="left">
                            <h1>
                            {
                                if ($objectCount = 1) then $strHeader/string() else $strHeaders/string()                                      
                            }
                            </h1>
                        </td>
                        <td align="right">
                        {if ($logo and $url) then 
                            <a href="{$url}">
                                <img src="{$logo}" alt="" title="{$url}" height="50px"/>
                            </a>
                         else if ($logo) then
                            <img src="{$logo}" alt="" height="50px"/>
                         else ()
                        }
                        </td>
                    </tr>
                    <tr>
                        <td colspan="2">
                            {$strGoTo/string()}
                            <a href="{$href}" target="_blank" alt="">index</a> 
                        </td>
                    </tr>
                </table>
                )
                else ()
            }
            {
                transform:transform($inputPackage, $xslt, $xsltParameters)
            }
            </body>
        </html>

};    


(: Build the main HTML view for dataset or transaction
Accepts hidecolumns string, i.e.: '123456789a' or '54'
Hides columns based on (hex) number. 
:)
declare function utilhtml:convertTransactionOrDataset2Html(
    $fullDatasetTree as node(), 
    $language as xs:string?,
    $ui-lang as xs:string?,
    $hidecolumns as xs:string?, 
    $showonlyactiveconcepts as xs:boolean, 
    $collapsed as xs:boolean, 
    $draggable as xs:boolean, 
    $version as xs:string?,
    $url as xs:anyURI?,
    $projectPrefix as xs:string,
    $templateChain as element()*,
    $doSubConcept as xs:boolean,
    $fileNameforDownload as xs:string,
    $download as xs:boolean,
    $header as xs:boolean
    )  as node() {
    
    let $language                       := if (empty($language[not(. = '')]) or $language = '*') then ($fullDatasetTree/name/@language)[1] else $language
    let $ui-lang                        := if (empty($ui-lang)) then $setlib:strArtLanguage else $ui-lang
    let $hidecolumns                    := if (empty($hidecolumns)) then '' else $hidecolumns
    let $docommunity                    := exists($fullDatasetTree//community)
    let $isTransaction                  := exists($fullDatasetTree/@transactionId)
    let $displayTitle                   := ' ' || $fullDatasetTree/name[@language=$language][1]/string() || ' ' || $fullDatasetTree/@versionLabel || ' '
    let $title                          := 
        if ($isTransaction) then utilhtml:getMessage($utilhtml:docHtmlNames, 'transaction', $ui-lang) || $displayTitle
        else utilhtml:getMessage($utilhtml:docHtmlNames, 'dataset', $ui-lang) || $displayTitle
     
    let $title                          := 
        if ($doSubConcept) then $title || ' - ' || utilhtml:getMessage($utilhtml:docHtmlNames, 'concept', $ui-lang) || ' ' || $fullDatasetTree/concept[1]/name[@language=$language][1]/string()
        else $title
        
    let $logo                           := utilhtml:getLogo($projectPrefix)
    
    let $columnmap                      := 
        map:merge((
            map:entry('columnName', '') , (: column name can't be hidden :)
            map:entry('columnID', if (contains($hidecolumns, '2'))                      then true() else false()) ,
            if ($isTransaction) then (
            
                map:entry('columnMandatory', if (contains($hidecolumns, '3'))           then true() else false()) ,
                map:entry('columnConformance', if (contains($hidecolumns, '4'))         then true() else false()) ,
                map:entry('columnCardinality', if (contains($hidecolumns, '5'))         then true() else false()) ,
                map:entry('columnMax', if (contains($hidecolumns, '6'))                 then true() else false()) ,
                map:entry('columnCCD', if (contains($hidecolumns, '0'))                 then true() else false())
            
            ) else (),
            map:entry('columnDatatype', if (contains($hidecolumns, '7'))                then true() else false()) ,
            map:entry('columnProperty', if (contains($hidecolumns, '8'))                then true() else false()) ,
            map:entry('columnExample', if (contains($hidecolumns, '9'))                 then true() else false()) ,
            map:entry('columnCodes', if (contains($hidecolumns, 'a'))                   then true() else false()) ,
            map:entry('columnDescription', if (contains($hidecolumns, 'b'))             then true() else false()) ,
            if ($isTransaction) then (
                map:entry('columnObligation', if (contains($hidecolumns, 'v'))          then true() else false()) ,
                map:entry('columnContext', if (contains($hidecolumns, 'p'))             then true() else false())
            
            ) else (),
            map:entry('columnSource', if (contains($hidecolumns, 'c'))                  then true() else false()) ,
            map:entry('columnRationale', if (contains($hidecolumns, 'd'))               then true() else false()) ,
            map:entry('columnOperationalization', if (contains($hidecolumns, 'e'))      then true() else false()) ,
            map:entry('columnComment', if (contains($hidecolumns, 'f'))                 then true() else false()) ,
            if ($isTransaction) then (
            
                map:entry('columnMapping', if (contains($hidecolumns, 'o'))             then true() else false()) ,
                map:entry('columnCondition', if (contains($hidecolumns, 'g'))           then true() else false()) ,
                map:entry('columnEnableWhen', if (contains($hidecolumns, 'q'))          then true() else false())
            
            ) else (),
            map:entry('columnStatus', if (contains($hidecolumns, 'h'))                  then true() else false()) ,
            if (not($docommunity)) then () else (
            
                map:entry('columnCommunity', if (contains($hidecolumns, 'i'))           then true() else false())
            
            ),
            map:entry('columnTerminology', if (contains($hidecolumns, 'j'))             then true() else false()) ,
            map:entry('columnIdentifier', if (contains($hidecolumns, 'r'))              then true() else false()) ,
            map:entry('columnValueSet', if (contains($hidecolumns, 'k'))                then true() else false()) ,
            map:entry('columnType', if (contains($hidecolumns, 'l'))                    then true() else false()) ,
            map:entry('columnParent', if (contains($hidecolumns, 'm'))                  then true() else false()) ,
            map:entry('columnInherit', if (contains($hidecolumns, 'n'))                 then true() else false())
        ))

    (: for testing only :)
    (:let $linkroot := 'http://localhost:8877':)
    let $resourcePath                   :=  
        if ($download) then 'https://assets.art-decor.org/ADAR/rv/assets' else if(contains($utillib:strDecorServicesURL,'localhost')) then '/exist/apps/decor/core/assets' else '/decor/core/assets'
    let $html                           := 
    <html>
        <head>
            <meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
            <title>{$title}</title>
            <link href="{$resourcePath}/css/default.css" rel="stylesheet" type="text/css"></link>
            <link href="{$resourcePath}/css/retrieve-transaction.css" rel="stylesheet" type="text/css"></link>
            <script type="text/javascript">window.treeTableCollapsed={if ($collapsed) then 'true' else 'false'};</script>
            <script src="{$resourcePath}/scripts/jquery-1.11.3.min.js" type="text/javascript">jquery-1.11.3.min.js</script>
            <script src="{$resourcePath}/scripts/jquery.treetable.js" type="text/javascript">jquery.treetable.js</script>
            <script src="{$resourcePath}/scripts/retrieve-transaction.js" type="text/javascript">retrieve-transaction.js</script>
            <script src="{$resourcePath}/scripts/jquery.cookie.js" type="text/javascript">jquery.cookie.js</script>
            {if ($draggable) then <script src="{$resourcePath}/scripts/dragtable.js" type="text/javascript">dragtable.js</script> else ()}
        </head>
        {
        if ($header) then
        (
            <body>
                <table style="width: 100%;">
                    <tbody class="list">
                        <tr>
                            <td style="text-align: left;">
                                <h1>{$title}</h1>
                                <p>
                                    <span style="margin-right: 1em;">{utilhtml:getMessage($utilhtml:docHtmlNames, 'columnID', $ui-lang)}: {if ($isTransaction) then ($fullDatasetTree/@transactionId/string()) else ($fullDatasetTree/@id/string())}</span>
                                    <span style="margin-right: 1em;">{utilhtml:getMessage($utilhtml:docHtmlNames, 'columnVersionLabel', $ui-lang)}: {if ($version) then $version else utilhtml:getMessage($utilhtml:docHtmlNames, 'columnLiveVersion', $ui-lang)}</span>
                                    <span style="margin-right: 1em;">
                                    {
                                        string-join((
                                            utilhtml:getMessage($utilhtml:docHtmlNames, 'concepts', $ui-lang), ': ', count($fullDatasetTree//concept[@type][not(ancestor::conceptList)]), 
                                            ' (', 
                                            utilhtml:getMessage($utilhtml:docHtmlNames, 'groups', $ui-lang), ': ', count($fullDatasetTree//concept[@type = 'group']),
                                            ' - ',
                                            utilhtml:getMessage($utilhtml:docHtmlNames, 'items', $ui-lang), ': ', count($fullDatasetTree//concept[@type = 'item']),
                                            ')'
                                        ), '')
                                    }
                                    </span>
                                </p>
                            </td>
                            <td style="text-align: right;">
                            {if ($logo and $url) then 
                                <a href="{$url}">
                                    <img src="{$logo}" alt="" title="{$url}" style="max-height: 50px;"/>
                                </a>
                             else if ($logo) then
                                <img src="{$logo}" alt="" style="max-height: 50px;"/>
                             else ()
                            }
                            </td>
                        </tr>
                    </tbody>
                </table>
                
                <div id="concepts">
                    <button id="expandAll" type="button">{utilhtml:getMessage($utilhtml:docHtmlNames, 'buttonExpandAll', $ui-lang)}</button> 
                    <button id="collapseAll" type="button">{utilhtml:getMessage($utilhtml:docHtmlNames, 'buttonCollapseAll', $ui-lang)}</button> 
                    <input id="nameSearch" placeholder="{utilhtml:getMessage($utilhtml:docHtmlNames, 'textSearch', $ui-lang)}" />
                    <button id="nameSort" type="button">{utilhtml:getMessage($utilhtml:docHtmlNames, 'buttonSortByName', $ui-lang)}</button> 
                    <select id="hiddenColumns"> 
                        <option value="title">{utilhtml:getMessage($utilhtml:docHtmlNames, 'showColumn', $ui-lang)}</option>
                    {
                        for $column in $utilhtml:columnNamesConcept[not(. = 'columnName')]
                        let $columnName := utilhtml:getMessage($utilhtml:docHtmlNames, $column, $ui-lang)
                        return 
                            if (map:keys($columnmap)[. = $column]) then (
                                <option value="{$column}">
                                {
                                    if (map:get($columnmap, $column)) then () else (attribute disabled {'disabled'}), 
                                    $columnName
                                }
                                </option>
                            ) else ()
                    }
                    </select> 
                    <button id="noTree" type="button">{utilhtml:getMessage($utilhtml:docHtmlNames, 'buttonListView', $ui-lang)}</button> 
                    <button id="resetToDefault" type="button">{utilhtml:getMessage($utilhtml:docHtmlNames, 'resetToDefault', $ui-lang)}</button>
                    <button id="download" type="button" onclick="javascript:location.href=window.location.href+'&amp;download=true';" title="{utilhtml:getMessage($utilhtml:docHtmlNames, 'buttonDownloadHelp', $ui-lang)}">{utilhtml:getMessage($utilhtml:docHtmlNames, 'buttonDownload', $ui-lang)}</button>
                    <button id="excelExport" onclick="exportTableToExcel('transactionTable', '{$fileNameforDownload}')" title="{utilhtml:getMessage($utilhtml:docHtmlNames, 'buttonExportTableToExcelHelp', $ui-lang)}">{utilhtml:getMessage($utilhtml:docHtmlNames, 'buttonExportTableToExcel', $ui-lang)}</button>
                    <p class="helptext" style="font-size:x-small;">{utilhtml:getMessage($utilhtml:docHtmlNames, 'helpText', $ui-lang)}</p>
                    <table id="transactionTable" class="draggable treetable">
                        <thead>
                            <tr>
                                <th class="columnName">
                                    <b>{utilhtml:getMessage($utilhtml:docHtmlNames, 'columnName', $ui-lang)}</b>
                                </th>
                                {
                                    for $column in $utilhtml:columnNamesConcept[not(. = 'columnName')]
                                    let $columnName := utilhtml:getMessage($utilhtml:docHtmlNames, $column, $ui-lang)
                                    return
                                    if (map:keys($columnmap)[. = $column]) then (
                                        <th class="{$column}">
                                            {if (map:get($columnmap, $column)) then (attribute style {'display:none;'}) else ()}
                                            <b>{$columnName}</b>
                                            <span class="hideMe" type="button">[&#8209;]</span>
                                        </th>
                                    ) else ()
                                }
                            </tr>
                        </thead>
                        <tbody class="list">
                        {
                            let $children := 
                                if ($showonlyactiveconcepts) then (
                                    for $concept in $fullDatasetTree/concept 
                                    return if ($concept[@statusCode = $utilhtml:STATUSCODES-INACTIVE]) then () else ($concept)
                                )
                                else $fullDatasetTree/concept
                            for $concept in $children
                            return 
                                utilhtml:getConceptRows($concept, '', $language, $ui-lang, $columnmap, $showonlyactiveconcepts, $docommunity, $isTransaction, $version, $projectPrefix, $templateChain, $download)
                        }
                        </tbody>
                    </table>
                </div>

                <script>
                function exportTableToExcel(tableID, filename = ''){{
                    var downloadLink;
                    var dataType = 'application/vnd.ms-excel';
                    var tableSelect = document.getElementById(tableID);
                    var tableHTML = tableSelect.outerHTML.replace(/ /g, '%20').replace(/#/g, '%23');
                    
                    // Specify file name
                    filename = filename?filename+'.xls':'excel_data.xls';
                    
                    // Create download link element
                    downloadLink = document.createElement("a");
                    
                    document.body.appendChild(downloadLink);
                    
                    if (navigator.msSaveOrOpenBlob) {{
                        var blob = new Blob(['\ufeff', tableHTML], {{
                            type: dataType
                        }});
                        navigator.msSaveOrOpenBlob( blob, filename);
                    }} else {{
                        // Create a link to the file
                        downloadLink.href = 'data:' + dataType + ', ' + tableHTML;
                    
                        // Setting the file name
                        downloadLink.download = filename;
                        
                        //triggering the function
                        downloadLink.click();
                    }}
                }}
                </script>
            </body>
        )
        else
        (
            <body>
                <div id="concepts">
                    <table id="transactionTable" class="draggable treetable">
                        <thead>
                            <tr>
                                <th class="columnName">
                                    <b>{utilhtml:getMessage($utilhtml:docHtmlNames, 'columnName', $ui-lang)}</b>
                                </th>
                                {
                                    for $column in $utilhtml:columnNamesConcept[not(. = 'columnName')]
                                    let $columnName := utilhtml:getMessage($utilhtml:docHtmlNames, $column, $ui-lang)
                                    return
                                    if (map:keys($columnmap)[. = $column]) then (
                                        <th class="{$column}">
                                            {if (map:get($columnmap, $column)) then (attribute style {'display:none;'}) else ()}
                                            <b>{$columnName}</b>
                                            <span class="hideMe" type="button">[&#8209;]</span>
                                        </th>
                                    ) else ()
                                }
                            </tr>
                        </thead>
                        <tbody class="list">
                        {
                            let $children := 
                                if ($showonlyactiveconcepts) then (
                                    for $concept in $fullDatasetTree/concept 
                                    return if ($concept[@statusCode = $utilhtml:STATUSCODES-INACTIVE]) then () else ($concept)
                                )
                                else $fullDatasetTree/concept
                            for $concept in $children
                            return 
                                utilhtml:getConceptRows($concept, '', $language, $ui-lang, $columnmap, $showonlyactiveconcepts, $docommunity, $isTransaction, $version, $projectPrefix, $templateChain, $download)
                        }
                        </tbody>
                    </table>
                </div>
            </body>
        )
        }
    </html>
    return 
        element {QName(namespace-uri($html), name($html))} { $html/node() }
};

(: 
    Build a hierarchical list view in HTML
    old style with built-in HTML generating xquery code
    see https://art-decor.atlassian.net/browse/AD30-2038
:)
declare function utilhtml:convertTransactionOrDataset2SimpleHtml(
    $fullDatasetTree as node(), 
    $language as xs:string?,
    $ui-lang as xs:string?,
    $hidecolumns as xs:string?, 
    $showonlyactiveconcepts as xs:boolean,
    $version as xs:string?,
    $url as xs:anyURI?,
    $projectPrefix as xs:string,
    $doSubConcept as xs:boolean,
    $download as xs:boolean
    )  as node() {
    
    let $language                       := if (empty($language[not(. = '')]) or $language = '*') then ($fullDatasetTree/name/@language)[1] else $language
    let $ui-lang                        := if (empty($ui-lang)) then $setlib:strArtLanguage else $ui-lang
    let $hidecolumns                    := if (empty($hidecolumns)) then '' else $hidecolumns
    let $isTransaction                  := exists($fullDatasetTree/@transactionId)
    let $displayTitle                   := ' ' || $fullDatasetTree/name[@language=$language][1]/string() || ' ' 
    let $title                          := 
        if ($isTransaction) then utilhtml:getMessage($utilhtml:docHtmlNames, 'transaction', $ui-lang) || $displayTitle
        else utilhtml:getMessage($utilhtml:docHtmlNames, 'dataset', $ui-lang) || $displayTitle
     
    let $title                          := 
        if ($doSubConcept) then $title || ' - ' || utilhtml:getMessage($utilhtml:docHtmlNames, 'concept', $ui-lang) || ' ' || $fullDatasetTree/concept[1]/name[@language=$language][1]/string()
        else $title

    let $logo                           := utilhtml:getLogo($projectPrefix)
    
    let $columnmap      := map:merge((
        map:entry('columnDescription', if (contains($hidecolumns, 'b'))             then true() else false()),
        map:entry('columnMapping',     if (contains($hidecolumns, 'o'))             then true() else false())
    ))
 
    let $resourcePath                   :=  
        if ($download) then 'https://assets.art-decor.org/ADAR/rv/assets' else if(contains($utillib:strDecorServicesURL,'localhost')) then '/exist/apps/decor/core/assets' else '/decor/core/assets'
    let $html := 
    <html>
        <head>
            <meta http-equiv="Content-Type" content="text/html; charset=utf-8" />
            <title>{$title}</title>
            <link href="{$resourcePath}/css/default.css" rel="stylesheet" type="text/css"></link>
            <style type="text/css">
                <![CDATA[
                 ol.ad-dataset-group { list-style-type: none;}
                 li.ad-dataset-group { font-weight: bold; padding: 7px 0 0 0;}
                 li.ad-dataset-item, li.ad-template { font-weight: normal; list-style-type: none; padding: 7px 0 0 0; }
                 ul.ad-terminology-code { list-style-position: inside; font-weight: normal; padding: 7px 0 3px 20px; border: 0px; list-style-type: disc;  }
                 ul.ad-transaction-condition { padding: 7px 0 3px 20px; list-style-position: inside;}
                 li.ad-transaction-condition { font-style: italic; font-weight: normal; list-style-type: circle; padding: 0 3px 0 5px; border-left: 5px solid #ddd; }
                 div.ad-dataset-itemnumber, div.ad-templatetype { margin: -2px 0 5px 6px; display: inline-block; border: 1px solid #c0c0c0; 
                    background-color: #eee; border-radius: 3px 3px 3px 3px; -moz-border-radius: 3px 3px 3px 3px; -webkit-border-radius: 3px 3px 3px 3px; 
                    width: auto !important; padding: 1px 5px 1px 5px;}
                 div.ad-dataset-level1 { font-size: 2ex; font-weight: bold; border-bottom: 2px solid #ddd;}
                 table.ad-transaction-table, table.ad-template-table {border: 1px solid #888; border-collapse: collapse; width:100%;}
                 div.cdadocumentlevel { background-color: #eef; }
                 div.cdaheaderlevel { background-color: #ffe; }
                 div.cdasectionlevel { background-color: #efe; }
                 div.cdaentrylevel { background-color: #fef; }
                 div.ad-itemnumber-green { background-color: #efe; }
                 div.ad-itemnumber-blue { background-color: #cef; }
                 div.ad-itemnumber-yellow { background-color: #ffe; }
                 div.description, div.context {font-weight: normal; font-size: 12px; color: #aaa;}
                 ul.tmap {list-style-type: none; padding: 0; margin: 0; color:#8b0000; font-weight: normal; font-size: 10px; }
                 ]]>
            </style>
        </head>
        <body>
            <table style="width: 100%;">
                <tbody class="list">
                    <tr>
                        <td style="text-align: left;">
                            <h1>{$title}</h1>
                        </td>
                        <td style="text-align: right;">
                        {if ($logo and $url) then 
                            <a href="{$url}">
                                <img src="{$logo}" alt="" title="{$url}" style="max-height: 50px;"/>
                            </a>
                         else if ($logo) then
                            <img src="{$logo}" alt="" style="max-height: 50px;"/>
                         else ()
                        }
                        </td>
                    </tr>
                </tbody>
            </table>
            <p>
                <span style="margin-right: 1em;">{utilhtml:getMessage($utilhtml:docHtmlNames, 'columnID', $ui-lang)}: {if ($isTransaction) then ($fullDatasetTree/@transactionId/string()) else ($fullDatasetTree/@id/string())}</span>
                <span style="margin-right: 1em;">{utilhtml:getMessage($utilhtml:docHtmlNames, 'columnVersionLabel', $ui-lang)}: {if ($version) then $version else utilhtml:getMessage($utilhtml:docHtmlNames, 'columnLiveVersion', $ui-lang)}</span>
                <span style="margin-right: 1em;">
                {
                    string-join((
                        utilhtml:getMessage($utilhtml:docHtmlNames, 'concepts', $ui-lang), ': ', count($fullDatasetTree//concept[@type][not(ancestor::conceptList)]), 
                        ' (', 
                        utilhtml:getMessage($utilhtml:docHtmlNames, 'groups', $ui-lang), ': ', count($fullDatasetTree//concept[@type = 'group']),
                        ' - ',
                        utilhtml:getMessage($utilhtml:docHtmlNames, 'items', $ui-lang), ': ', count($fullDatasetTree//concept[@type = 'item']),
                        ')'
                    ), '')
                }
                </span>
            </p>
        <table class="ad-transaction-table">
            <tr>
            <td style="padding: 7px 7px 7px 7px;">
            {
                let $children := 
                    if ($showonlyactiveconcepts) then (
                        for $concept in $fullDatasetTree/concept 
                        return if ($concept[@statusCode = $utilhtml:STATUSCODES-INACTIVE]) then () else ($concept)
                    )
                    else $fullDatasetTree/concept
                for $concept in $children
                    return utilhtml:getSimpleConceptRows($concept, $language, $ui-lang, $projectPrefix, $columnmap, $showonlyactiveconcepts, 1, $isTransaction)
            }
            </td>
            </tr>
            </table>
        </body>
    </html>
    return $html
};


(: 
    Build a hierarchical list view in HTML new style
    new style with built-in HTML generating xslt transformation
    see https://art-decor.atlassian.net/browse/AD30-2038
:)
declare function utilhtml:convertTransactionOrDataset2SimpleHierarchicalList(
    $fullDatasetTree as node(), 
    $language as xs:string?,
    $ui-lang as xs:string?,
    $hidecolumns as xs:string?, 
    $showonlyactiveconcepts as xs:boolean,
    $version as xs:string?,
    $url as xs:anyURI?,
    $projectPrefix as xs:string,
    $doSubConcept as xs:boolean,
    $download as xs:boolean
    )  as node() {
    
    let $language                       := if (empty($language[not(. = '')]) or $language = '*') then ($fullDatasetTree/name/@language)[1] else $language
    let $ui-lang                        := if (empty($ui-lang)) then $setlib:strArtLanguage else $ui-lang
    let $hidecolumns                    := if (empty($hidecolumns)) then '' else $hidecolumns
    let $isTransaction                  := exists($fullDatasetTree/@transactionId)
    let $displayTitle                   := ' ' || $fullDatasetTree/name[@language=$language][1]/string() || ' ' 
    let $title                          := 
        if ($isTransaction) then utilhtml:getMessage($utilhtml:docHtmlNames, 'transaction', $ui-lang) || $displayTitle
        else utilhtml:getMessage($utilhtml:docHtmlNames, 'dataset', $ui-lang) || $displayTitle
     
    let $title                          := 
        if ($doSubConcept) then $title || ' - ' || utilhtml:getMessage($utilhtml:docHtmlNames, 'concept', $ui-lang) || ' ' || $fullDatasetTree/concept[1]/name[@language=$language][1]/string()
        else $title

    let $logo                           := utilhtml:getLogo($projectPrefix)
    
    (:
    
        Parameter hideColumns determines what is not shown.
        Default is that all implemented features / data is shown.
        If hideColumns contains a letter associated with the feature
        denoted in () it is hidden
        
        p_indent: indent to reflect hierarchy (u)
        p_show_item_numbers: show item numbers (2)
        p_show_multiplicity_tags: show multiplicity with tags instead of numbers (3)
        p_show_synonym: show synonym (s)
        p_show_valueDomain: show valueDomain (7)
        p_show_property: show property (8)
        p_show_example: show example (9)
        p_show_description: show description (b)
        p_show_source: show source (c)
        p_show_rationale: show rationale (d)
        p_show_operationalization: show operationalization (e)
        p_show_comment: show comment (f)
        p_show_terminologyassociations: show terminologyassociations (j)
        p_show_relationships: show relationships (n)
        p_show_bluestatus: show items with status 'cancelled','rejected','deprecated' (t)
        
        missing: codes (a), valueset (k), identifier (r), status (h), community (i), type (l), parent (m), inherit (n)
        missing for transaction: mapping (o), condition (g), enableWhen (q), context (p)
        
    :)
 
    let $xslt                           := 'xmldb:exist://' || $setlib:strDecorCore || '/DECOR-dstr2simplehtmllist.xsl'
    let $xsltParameters                 :=  
        <parameters>
            <param name="useLatestDecorVersionString"    value="{not(empty($version))}"/>
            <param name="language"                       value="{$language}"/>
            <param name="defaultLanguage"                value="{$language}"/>
            <param name="projectDefaultLanguage"         value="{$language}"/>
            <param name="artdecordeeplinkprefix"         value="{$utilhtml:strArtURL}"/>
            <param name="title"                          value="{$title}"/>
            <param name="p_indent"                       value="{if (contains($hidecolumns, 'u')) then "false" else "true"}"/>
            <param name="p_show_item_numbers"            value="{if (contains($hidecolumns, '2')) then "false" else "true"}"/>
            <param name="p_show_multiplicity_tags"       value="false"/> (: later {if (contains($hidecolumns, '3')) then "false" else "true"} :)
            <param name="p_show_synonym"                 value="{if (contains($hidecolumns, 's')) then "false" else "true"}"/>
            <param name="p_show_valueDomain"             value="{if (contains($hidecolumns, '7')) then "false" else "true"}"/>
            <param name="p_show_property"                value="{if (contains($hidecolumns, '8')) then "false" else "true"}"/>
            <param name="p_show_example"                 value="{if (contains($hidecolumns, '9')) then "false" else "true"}"/>
            <param name="p_show_description"             value="{if (contains($hidecolumns, 'b')) then "false" else "true"}"/>
            <param name="p_show_source"                  value="{if (contains($hidecolumns, 'c')) then "false" else "true"}"/>
            <param name="p_show_rationale"               value="{if (contains($hidecolumns, 'd')) then "false" else "true"}"/>
            <param name="p_show_operationalization"      value="{if (contains($hidecolumns, 'e')) then "false" else "true"}"/>
            <param name="p_show_comment"                 value="{if (contains($hidecolumns, 'f')) then "false" else "true"}"/>
            <param name="p_show_terminologyassociations" value="{if (contains($hidecolumns, 'j')) then "false" else "true"}"/>
            <param name="p_show_relationships"           value="{if (contains($hidecolumns, 'n')) then "false" else "true"}"/>
            <param name="p_show_bluestatus"              value="{if (contains($hidecolumns, 't')) then "false" else "true"}"/>
            (: confluence like rendering :)
            <param name="adram"                          value="confluence"/>
        </parameters>

    let $html := transform:transform($fullDatasetTree, $xslt, $xsltParameters)

    return $html

};
    
(: 
    Build HTML rows for concept 
:)
declare %private function utilhtml:getConceptRows(
    $concept as element(), 
    $parentId as xs:string, 
    $language as xs:string,
    $ui-lang as xs:string,
    $columnmap as item()?, 
    $showonlyactiveconcepts as xs:boolean,
    $docommunity as xs:boolean,
    $isTransaction as xs:boolean,
    $version as xs:string?,
    $projectPrefix as xs:string,
    $templateChain as element()*,
    $download as xs:boolean
    ) as element()* {
    let $rowId                          := concat('id_', replace($concept/@id, '\.', '_'))
    (: gather all names for display in the right language :)
    let $nameLabel                      := utilhtml:getMessage($utilhtml:docHtmlNames, 'columnName', $ui-lang)
    let $nameStatic                     := utilhtml:getMessage($utilhtml:docHtmlNames, 'static', $ui-lang)
    let $nameDynamic                    := utilhtml:getMessage($utilhtml:docHtmlNames, 'dynamic', $ui-lang)
    let $nameValueSet                   := utilhtml:getMessage($utilhtml:docHtmlNames, 'ValueSet', $ui-lang)
    let $columnCodeSystemWithFilters    := utilhtml:getMessage($utilhtml:docHtmlNames, 'columnCodeSystemWithFilters', $ui-lang)
    let $columnCodeSystem               := utilhtml:getMessage($utilhtml:docHtmlNames, 'columnCodeSystem', $ui-lang)
    let $nameLength                     := utilhtml:getMessage($utilhtml:docHtmlNames, 'length', $ui-lang)
    let $nameFractionDigits             := utilhtml:getMessage($utilhtml:docHtmlNames, 'fractionDigits', $ui-lang)
    let $nameRange                      := utilhtml:getMessage($utilhtml:docHtmlNames, 'range', $ui-lang)
    let $nameTimeStampPrecision         := utilhtml:getMessage($utilhtml:docHtmlNames, 'timeStampPrecision', $ui-lang)
    let $nameUnit                       := utilhtml:getMessage($utilhtml:docHtmlNames, 'unit', $ui-lang)
    let $nameGroup                      := utilhtml:getMessage($utilhtml:docHtmlNames, 'group', $ui-lang)
    let $nameItem                       := utilhtml:getMessage($utilhtml:docHtmlNames, 'item', $ui-lang)
    let $nameCurrency                   := utilhtml:getMessage($utilhtml:docHtmlNames, 'currency', $ui-lang)
    let $nameDefaultValue               := utilhtml:getMessage($utilhtml:docHtmlNames, 'defaultValue', $ui-lang)
    let $nameFixedValue                 := utilhtml:getMessage($utilhtml:docHtmlNames, 'fixedValue', $ui-lang)
    let $nameOrWord                     := utilhtml:getMessage($utilhtml:docHtmlNames, 'orWord', $ui-lang)
    let $nameElse                       := utilhtml:getMessage($utilhtml:docHtmlNames, 'else', $ui-lang)
    let $msgUndefined                   := utilhtml:getMessage($utilhtml:docHtmlNames, 'undefined', $ui-lang)
    
    let $decortypes                     := utillib:getDecorTypes()
    let $decorDataSetValueType          := 
    map:merge(
        for $node in $decortypes//DataSetValueType/enumeration
        return map:entry($node/@value,
            if ($node/label[@language = $ui-lang]) 
            then string-join($node/label[@language = $ui-lang]/string(), $nameOrWord)
            else string-join($node/label[@language = 'en-US']/string(), $nameOrWord)
        )
    )
    let $decorCodingStrength            :=
    map:merge(
        for $node in $decortypes//(CodingStrengthType, AdditionalCodingStrengthType)/enumeration
        let $code := $node/@value
        group by $code
        return map:entry($code,
            if ($node/label[@language = $ui-lang]) 
            then string-join(($node/label[@language = $ui-lang])[1]/string(), $nameOrWord)
            else string-join(($node/label[@language = 'en-US'])[1]/string(), $nameOrWord)
        )
    )
    
    let $decorDataSetTimeStampPrecision := $decortypes//DataSetTimeStampPrecision/enumeration | $decortypes//DataSetTimePrecision/enumeration
    
    (: assemble termlist from terminologyAssociations on the concept, and conceptList(s) :)
    let $termList                       := 
        for $item in $concept/(terminologyAssociation[@conceptId = $concept/@id][@code][@codeSystem], additionalAssociation[@conceptId = $concept/@id][@code][@codeSystem]) 
        let $codeSystemName             := if ($item/@codeSystemName) then $item/@codeSystemName else utillib:getNameForOID($item/@codeSystem, $language, ())
        let $codeSystemName             := if (string-length($codeSystemName)=0) then $item/@codeSystem else $codeSystemName
        (: Quite often the displayName is not present on terminologyAssociation, but is there in $concept/valueSet/concept
        If it is, we pick it up there to avoid hitting the expensive adterm:getConceptForLanguages :)
        let $displayName                := $item/@displayName
        (:let $displayName    := if (empty($displayName)) then (utilhtml:getDisplayNameFromCodesystem($item/@code, $item/@codeSystem, $language)) else $displayName:)
        let $displayName                := if (empty($displayName)) then adterm:getConceptForLanguages($item/@code, $item/@codeSystem, $language, (), (), ())//designation/text() else $displayName
        
        let $deeplinktocode             := $utilhtml:strAD3ServerURL || $projectPrefix || '/terminology/browser/' || $item/@codeSystem || '/concept/' || encode-for-uri($item/@code)
        
        (: Don't cast displayName with $displayName/string(), since it already may be as string :)
        let $name                       := if ($displayName) then xs:string($displayName) else $item/@code/string()
        let $cidlevel                   := ($concept/@level, 0)[1]
        let $cidtype                    := ($item/@type, 'L')[1]
        let $css-margin                 := concat('margin-left: ', (0 + number($cidlevel)) * 15,'px;')
        return 
        <div class="concepttype{$cidtype}" style="{$css-margin}">
        {
            if ($deeplinktocode) then (<a href="{$deeplinktocode}">{$name}</a>, concat(' (',$codeSystemName,': ', $item/@code, ')'))
            else concat($name, ' (',$codeSystemName,': ', $item/@code, ')')
        }
        </div>
    let $termList                       := 
    (
        $termList |
        <ul>
        {
            for $cid at $i in $concept/valueDomain/conceptList/concept/@id
            for $item in $concept/(terminologyAssociation[@conceptId = $cid][@code][@codeSystem], additionalAssociation[@conceptId = $cid][@code][@codeSystem])
            let $codeSystemName         := if ($item/@codeSystemName) then $item/@codeSystemName else utillib:getNameForOID($item/@codeSystem, $language, ())
            let $codeSystemName         := if (string-length($codeSystemName)=0) then $item/@codeSystem else $codeSystemName
            (: Quite often the displayName is not present on terminologyAssociation, but is there in $concept/valueSet/concept
            If it is, we pick it up there to avoid hitting the expensive adterm:getConceptForLanguages :)
            let $displayName            := $item/@displayName
            (:let $displayName          := if (empty($displayName)) then (utilhtml:getDisplayNameFromCodesystem($item/@code, $item/@codeSystem, $language)) else $displayName:)
            let $displayName            := if (empty($displayName)) then adterm:getConceptForLanguages($item/@code, $item/@codeSystem, $language, (), (), ())//designation/text() else $displayName
            let $deeplinktocode             := $utilhtml:strAD3ServerURL || $projectPrefix || '/terminology/browser/' || $item/@codeSystem || '/concept/' || encode-for-uri($item/@code)
            
            (: Don't cast displayName with $displayName/string(), since it already may be as string :)
            let $name                   := if ($displayName) then xs:string($displayName) else $item/@code/string()
            let $cidlevel               := ($cid/../@level, 0)[1]
            let $cidtype                := ($item/@type, 'L')[1]
            let $css-margin             := concat('margin-left: ', (0 + number($cidlevel)) * 15,'px;')
            return 
            <li class="concepttype{$cidtype}" style="{$css-margin}">
            {
                if ($deeplinktocode) then (<a href="{$deeplinktocode}" target="_blank">{$name}</a>, concat(' (',$codeSystemName,': ', $item/@code, ')'))
                else concat($name, ' (',$codeSystemName,': ', $item/@code, ')')
            }
            </li>
        }
        </ul>
     )
     
     let $identifierList :=
        for $identifierAssociation in $concept/identifierAssociation
        let $iaid           := $identifierAssociation/@ref
        let $iadn           := $identifierAssociation/(@refdisplay, @ref)[1]
        return
            <div>
                <a href="{$utilhtml:strServicesURL}OIDIndex?id={$iaid}&amp;format=html&amp;language={$language}">{data($iadn)}</a>
            </div>
     
     let $valueSetList                  :=
        for $valueSet in $concept/valueSet[@id]
        let $vsid                       := $valueSet/@id/string()
        let $vsnm                       := $valueSet/@name/string()
        let $vsef                       := $valueSet/@effectiveDate/string()
        let $vsdn                       := if ($valueSet/@displayName) then ($valueSet/@displayName/string()) else ($valueSet/@name/string())
        let $ta                         := $valueSet/(terminologyAssociation, additionalAssociation)[1]
        let $tatype                     := if ($ta[@flexibility castable as xs:dateTime]) then $nameStatic else $nameDynamic
        let $theStrength                := $ta/@strength[not(.='')]
        let $tastrength                 := if ($theStrength) then map:get($decorCodingStrength, $theStrength) else ()
        let $tastrength                 := ($tastrength, $theStrength)[1]
        let $vshref                     := $utilhtml:strServerURLArtApi || '/valueset/' || $vsid || '/' || encode-for-uri($vsef) || '/$view?project=' || $projectPrefix || '&amp;release=' || $version || '&amp;language=' || $language
        order by $ta/name() descending
        return
            <div>
            {
                if ($ta[self::additionalAssociation]) then <b title="additional">+ </b> else ()
            }
                <a href="{$vshref}">{$vsdn}</a>
            {
                ' ', $vsef, ' (', $tatype,
                if ($tastrength) then (' / ', <a href="https://docs.art-decor.org/documentation/terminology/#associations-with-a-value-set" target="_new">{data($tastrength)}</a>) else (),
                ')'
            }
            </div>
    (: assemble codelist :)
    let $codeList                       := 
        if ($concept/valueSet/conceptList/concept) then (
            let $vscnt                  := count($concept/valueSet) >= 1
            
            for $valueSet in $concept/valueSet
            let $vsid                   := $valueSet/@id/string()
            let $vsnm                   := $valueSet/@name/string()
            let $vsef                   := $valueSet/@effectiveDate/string()
            let $vsdn                   := if ($valueSet/@displayName) then ($valueSet/@displayName/string()) else ($valueSet/@name/string())
            let $ta                     := $valueSet/(terminologyAssociation, additionalAssociation)[1]
            let $tatype                 := if ($ta[@flexibility castable as xs:dateTime]) then $nameStatic else $nameDynamic
            let $list-style             := if ($vscnt) then ('margin-bottom: 10px;') else ()
            let $list-style             := if ($valueSet[following-sibling::valueSet]) then ('margin-bottom: 10px;') else ()
            let $list-title             := if ($vscnt) then if ($valueSet/@displayName) then ($valueSet/@displayName) else ($valueSet/@name) else ()
            let $list-effdt             := if ($vscnt) then if ($valueSet/@effectiveDate) then ($valueSet/@effectiveDate) else () else ()
            let $vshref                 := $utilhtml:strServerURLArtApi || '/valueset/' || $vsid || '/' || encode-for-uri($vsef) || '/$view?project=' || $projectPrefix || '&amp;release=' || $version || '&amp;language=' || $language
            order by $ta/name() descending
            return (
            <div style="font-style: italic;">
            {
                if ($ta[self::additionalAssociation]) then <b title="additional">+ </b> else ()
            }
                <a href="{$vshref}">
                {
                    if (string-length($list-title)>0) then concat($nameValueSet, ': ', $list-title) else (),
                    if (string-length($list-effdt)>0) then concat(' (', $list-effdt, ')') else ()
                }
                </a>
            </div>
            ,
            <ul style="{$list-style}" title="{$list-title}">
            {
                for $item in $valueSet/conceptList/*
                let $code               := $item/@code/string()
                let $codeSystemName     := if ($item/@codeSystemName) then $item/@codeSystemName/string() else utillib:getNameForOID($item/@codeSystem/string(),$language,'')
                let $name               := if ($item/name[@language=$language]) then $item/name[@language=$language] else $item/name[1]
                let $synonym            := if ($item/synonym[string-length(.)>0]) then concat(' (', string-join($item/synonym, ', '), ')') else ()
                let $ordinal            := if ($item/@ordinal[string-length(.)>0]) then concat('(', string-join($item/@ordinal, ', '), ') :') else ()
                let $css-margin         := concat('margin-left: ',$item/number(@level) * 15,'px;')
                return
                <li class="concepttype{$item/@type}" style="{$css-margin}">{$codeSystemName, ': ',$ordinal, $code, ' - ', $name/string(), $synonym}</li>
            }
            {
                for $item in $valueSet/completeCodeSystem | $valueSet/conceptList/include[@codeSystem][not(@code)]
                let $csid               := $item/@codeSystem
                return 
                <li class="concepttype{$item/@type}">{concat(if ($item[filter]) then $columnCodeSystemWithFilters else $columnCodeSystem,': ', if ($item/@codeSystemName/string()) then $item/@codeSystemName/string() else utillib:getNameForOID($csid,$language,''))}</li>
            }
            </ul>
            )
        ) else 
        if ($concept/valueDomain/conceptList/concept) then (
            <ul>
            {
                for $item in $concept/valueDomain/conceptList/concept
                let $name               := if ($item/name[@language=$language]) then $item/name[@language=$language] else $item/name[1]
                let $synonym            := if ($item/synonym) then concat(' (', string-join($item/synonym, ', '), ')') else ()
                let $ordinal            := if ($item/@ordinal[string-length(.)>0]) then concat('(', string-join($item/@ordinal, ', '), ') :') else ()
                let $css-margin         := concat('margin-left: ',$item/number(@level) * 15,'px;')
                return 
                <li class="concepttype{$item/@type}" style="{$css-margin}">{$ordinal, $name/string(), $synonym}</li>
            }
            </ul>
        ) else ()
    (: assemble the data content for table details :)
    let $cardinality    := 
        if ($isTransaction) then (
            let $min                    := utillib:getMinimumMultiplicity($concept)
            let $max                    := utillib:getMaximumMultiplicity($concept)
            
            return
                string-join((if ($min = '*' or $min castable as xs:integer) then $min else ('?'), '…', if ($max = '*' or $max castable as xs:integer) then $max else ('?')), ' ')
        ) else ()
    let $conformance                    := $concept/@conformance/string()
    
    let $dtkey                          := ($concept/valueDomain/@type)[1]
    let $datatype                       := if (empty($dtkey)) then () else map:get($decorDataSetValueType, $dtkey)
        
    let $tr                             :=
            <tr class="bg-{$concept/@type}" data-tt-id="{$rowId}" id="{$rowId}">
                {if (empty($parentId)) then () else attribute data-tt-parent-id {$parentId}}
                <td class="columnName node-s{$concept/@statusCode}">
                {   
                    if ($download) then for $i in (1 to count($concept/ancestor::concept)) return '&#160;&#160;&#160;&#160;' else (),
                    if ($concept/contains/localname[@language=$language]) then (
                        $concept/contains/localname[@language=$language][1]/string() || utilhtml:getMessage($utilhtml:docHtmlNames, 'as', $language)
                    ) else
                    if ($concept/inherit/localname[@language=$language]) then (
                        $concept/inherit/localname[@language=$language][1]/string() || utilhtml:getMessage($utilhtml:docHtmlNames, 'as', $language)
                    )
                    else (),
                    $concept/name[@language=$language][1]/string(), if ($concept/synonym) then concat(' (', string-join($concept/synonym[@language=$language], ', '), ')') else ()
                    (:,
                    if ($concept/containedTransaction) then (
                        let $i18nTransaction          := utilhtml:getMessage($utilhtml:docHtmlNames, 'transaction', $ui-lang)
                        let $ctrid                    := $concept/containedTransaction/(@id | @ref)[1]
                        let $ctred                    := $concept/containedTransaction/(@effectiveDate | @flexibility)[1]
                        let $containedTransactionUrl  := $utilhtml:strServerURLArtApi || '/transaction/' || $ctrid || '/' || encode-for-uri($ctred) || '/$view'
                        let $containedTransactionUrl  := if (empty($version)) then $containedTransactionUrl else $containedTransactionUrl || '?project=' || $projectPrefix || '&amp;release=' || $version || '&amp;language=' || $language
                        return (
                            (\: FIXME ... when we get to overrides, we cannot just link to the other transaction, but we need to also take the overrides into account :\)
                            '→ ', <a href="{$containedTransactionUrl}" title="{$i18nTransaction, $concept/containedTransaction/(name[@language = $language], name)[1],string-join(for $att in $concept/containedTransaction/@* return concat(name($att), '="', $att, '"'), ' ')}">{$i18nTransaction}</a>
                        )
                    ) else ():)
                }
                </td>
                <td class="columnID" style="{if (map:get($columnmap, 'columnID')) then ('display:none;') else ()}">
                {
                    if ($concept/@iddisplay) then data($concept/@iddisplay) else if ($concept/@refdisplay) then data($concept/@refdisplay) else data($concept/(@id|@ref))
                }
                </td>
                {
                    if ($isTransaction) then (
                    <td class="columnMandatory" style="{if (map:get($columnmap, 'columnMandatory')) then ('display:none;') else ()}">
                    {
                        if ($concept[@isMandatory="true"]) then "+" else "-"
                    }
                    </td>
                    ,
                    <td class="columnConformance" style="{if (map:get($columnmap, 'columnConformance')) then ('display:none;') else ()}">
                    {
                        $conformance
                    }
                    </td>
                    ,
                    <td class="columnCardinality" style="{if (map:get($columnmap, 'columnCardinality')) then ('display:none;') else ()}">
                    {
                        $cardinality
                    }
                    </td>
                    ,
                    <td class="columnMax" style="{if (map:get($columnmap, 'columnMax')) then ('display:none;') else ()}">
                    {
                        if ($concept/@conformance='NP') then () else replace($concept/@maximumMultiplicity, '\*', 'n')
                    }
                    </td>
                    ,
                    (: Single column with: 0..1 R Datetime etc. :)
                    <td class="columnCCD" style="{if (map:get($columnmap, 'columnCCD')) then ('display:none;') else ()}">
                    {
                        $cardinality, $conformance, ' ', <a href="https://docs.art-decor.org/introduction/dataset/#{$dtkey}">{$datatype}</a>
                    }
                    </td>
                    ) else ()
                }
                <td class="columnDatatype" style="{if (map:get($columnmap, 'columnDatatype')) then ('display:none;') else ()}">
                    <a href="https://docs.art-decor.org/introduction/dataset/#{$dtkey}">{$datatype}</a>
                </td>
                <td class="columnProperty" style="{if (map:get($columnmap, 'columnProperty')) then ('display:none;') else ()}">
                {
                    (:<property currency="" default="" fixed="" fractionDigits="" minInclude="" maxInclude="" minLength="" maxLength="" timeStampPrecision="" unit=""/>:)
                    for $property in $concept/valueDomain/property
                    return
                        <ul style="margin-bottom: 10px;">
                        {
                            if ($property/@minLength | $property/@maxLength) then
                                <li>{concat($nameLength,': ',$property/@minLength,'…',$property/@maxLength)}</li>
                            else ()
                        }
                        {
                            if ($property/@minInclude | $property/@maxInclude) then
                                <li>{concat($nameRange,': ',$property/@minInclude,'…',$property/@maxInclude)}</li>
                            else ()
                        }
                        {
                            if ($property/@fractionDigits) then
                                <li>{concat($nameFractionDigits,': ',$property/@fractionDigits)}</li>
                            else ()
                        }
                        {
                            if ($property/@default) then
                                <li>{concat($nameDefaultValue,': ',$property/@default)}</li>
                            else ()
                        }
                        {
                            if ($property/@fixed) then
                                <li>{concat($nameFixedValue,': ',$property/@fixed)}</li>
                            else ()
                        }
                        {
                            if ($property/@timeStampPrecision) then
                                <li>{concat($nameTimeStampPrecision,': ',$decorDataSetTimeStampPrecision[@value=$property/@timeStampPrecision]/label[@language=$ui-lang]/string())}</li>
                            else ()
                        }
                        {
                            if ($property/@currency) then
                                <li>{concat($nameCurrency,': ',$property/@currency)}</li>
                            else ()
                        }
                        {
                            if ($property/@unit) then
                                <li>{concat($nameUnit,': ',$property/@unit)}</li>
                            else ()
                        }
                        {
                            for $att in $property/(@* except (@currency|@default|@fixed|@fractionDigits|@minInclude|@maxInclude|@minLength|@maxLength|@timeStampPrecision|@unit))
                            return
                                <li>{concat($att/name(),': ',$att/string())}</li>
                        }
                        </ul>
                }
                </td>
                <td class="columnExample" style="{if (map:get($columnmap, 'columnExample')) then ('display:none;') else ()}">
                {
                    string-join($concept/valueDomain/example, '; ')
                }
                </td>
                <td class="columnCodes" style="{if (map:get($columnmap, 'columnCodes')) then ('display:none;') else ()}">
                {
                    $codeList
                }
                </td>
                <td class="columnDescription" style="{if (map:get($columnmap, 'columnDescription')) then ('display:none;') else ()}">
                {
                    (:utillib:parseNode($concept/desc)/node():)
                    $concept/desc[@language=$language][1]/node()
                }
                </td>
                {
                    if ($isTransaction) then (
                    <td class="columnObligation" style="{if (map:get($columnmap, 'columnObligation')) then ('display:none;') else ()}">
                    {
                        if ($concept/obligation) then (
                            let $doName   := $concept/obligation/name
                            let $doUsage  := $concept/obligation/@applicableNumber | $concept/obligation/usage
                            let $cols     := if ($doName and $doUsage) then 4 else if ($doName or $doUsage) then 3 else 2
                            return
                            <table style="border-spacing: 0; border: 0">
                            <tr style="border-spacing: 0; border: 0">{if ($doName) then <th>{$nameLabel}</th> else ()}<th>Obligation</th><th>Actor</th>{if ($doUsage) then <th>Context</th> else ()}</tr>
                            {
                                for $o in $concept/obligation
                                let $cs     := $o/code
                                let $us     := $o/usage
                                let $an     := $o/@applicableNumber
                                return (
                                    <tr style="border-spacing: 0; border: 0">
                                    {
                                        if ($doName) then
                                        <td style="border: 0; border-top: 1px solid black;">{$o/(name[@language = $ui-lang], name)[1]/node()}</td>
                                        else ()
                                    }
                                        <td style="border: 0; border-top: 1px solid black;">
                                        {
                                            let $codes  := for $c in $cs return <li>{data($c/@code)}</li>
                                            return
                                                switch (count($codes))
                                                case 0 return ()
                                                case 1 return $codes/node()
                                                default return <ul>{$codes}</ul>
                                        }
                                        </td>
                                        <td style="border: 0; border-top: 1px solid black;">
                                        {
                                            let $actors :=
                                                if ($o/actor) then
                                                    for $actor in $o/actor return <li>{string-join($actor/name[1], ', ')}</li>
                                                else (
                                                    <li>{$utilhtml:docHtmlNames[@key = 'all']/text[@language = $ui-lang]/node()}</li>
                                                )
                                        
                                            return
                                                switch (count($actors))
                                                case 0 return ()
                                                case 1 return $actors/node()
                                                default return <ul>{$actors}</ul>
                                        }
                                        </td>
                                    {
                                        if ($doUsage) then
                                        <td style="border: 0; border-top: 1px solid black;">
                                        {
                                            let $usages := (
                                                if ($an) then
                                                    <li>{$utilhtml:docHtmlNames[@key = 'Min # repetitions']/text[@language = $ui-lang]/node() || ': ' || $an}</li>
                                                else ()
                                                ,
                                                for $u in $us
                                                return
                                                    <li>
                                                    {
                                                        data($u/code/(@displayName, @code)[1]) || ': '
                                                        ,
                                                        if ($u/valueCoding) then
                                                            data($u/valueCoding/(@displayName, @code)[1])
                                                        else
                                                        if ($u/valueQuantity) then
                                                            $u/valueQuantity/string-join((@comparator, @value, (@unit, @code)[1]), ' ')
                                                        else
                                                        if ($u/valueRange) then (
                                                            let $vl := $u/valueRange/low
                                                            let $vh := $u/valueRange/high
                                                            return
                                                            if ($vl/@code = $vh/@code or $vl/@unit = $vh/@unit) then 
                                                                string-join(($vl/string-join((@comparator, @value), ' ')[not(. = '')], $vh/string-join((@comparator, @value, (@unit, @code)[1]), ' ')[not(. = '')]), ' - ')
                                                            else (
                                                                string-join(($vl/string-join((@comparator, @value, (@unit, @code)[1]), ' ')[not(. = '')], $vh/string-join((@comparator, @value, (@unit, @code)[1]), ' ')[not(. = '')]), ' - ')
                                                            )
                                                        )
                                                        else ()
                                                    }
                                                    </li>
                                                )
                                            return
                                                switch (count($usages))
                                                case 0 return ()
                                                case 1 return $usages/node()
                                                default return <ul>{$usages}</ul>
                                        }
                                        </td>
                                        else ()
                                    }
                                    </tr>
                                    ,
                                    if ($o/desc) then
                                        <tr style="border: 0"><td style="border: 0; border-bottom: 1px solid black;"> </td><td style="border: 0; border-bottom: 1px solid black;" colspan="{$cols - 1}">{$o/(desc[@language = $ui-lang], desc)[1]/node()}</td></tr>
                                    else ()
                                 )
                            }
                            </table>
                        )
                        else ()
                    }
                    </td>,
                    <td class="columnContext" style="{if (map:get($columnmap, 'columnContext')) then ('display:none;') else ()}">
                    {
                        $concept/context[@language=$language][1]/node()
                    }
                    </td>
                    ) else ()
                }
                <td class="columnSource" style="{if (map:get($columnmap, 'columnSource')) then ('display:none;') else ()}">
                {
                    $concept/source[@language=$language][1]/string()
                }
                </td>
                <td class="columnRationale" style="{if (map:get($columnmap, 'columnRationale')) then ('display:none;') else ()}">
                {
                    $concept/rationale[@language=$language][1]/string()
                }
                </td>
                <td class="columnOperationalization" style="{if (map:get($columnmap, 'columnOperationalization')) then ('display:none;') else ()}">
                {
                    $concept/operationalization[@language=$language][1]/string()
                }
                </td>
                <td class="columnComment" style="{if (map:get($columnmap, 'columnComment')) then ('display:none;') else ()}">
                    <ul>
                    {
                        for $comment in $concept/comment[@language = $language] return <li>{$comment/string()}</li>
                    }
                    </ul>
                </td>
                {
                    if ($isTransaction) then (
                    <td class="columnMapping" style="{if (map:get($columnmap, 'columnMapping')) then ('display:none;') else ()}">
                    {
                        (:get mappings from templates in or connected to the current representingTemplate:)
                        if ($templateChain) then (
                            let $decor      := utillib:getDecor($projectPrefix)
                            for $templateAssociation in $decor//templateAssociation/concept[@ref=$concept/@id][@effectiveDate=$concept/@effectiveDate]
                            let $tmid       := $templateAssociation/../@templateId
                            let $tmed       := $templateAssociation/../@effectiveDate
                            let $elid       := $templateAssociation/@elementId
                            (:check decor templates first as those are indexed:)
                            let $tm         := $decor//template[@id = $tmid][@effectiveDate = $tmed]
                            (:check templateChain next which is in memory and as such slower:)
                            let $tm         := if ($tm) then $tm else ($templateChain[@id = $tmid][@effectiveDate = $tmed])
                            let $element    := $tm[1]//*[@id = $elid]
                            return (
                                for $e in $element 
                                let $d      := if ($e/desc[@language = $language]) then concat(' (',$e/desc[@language = $language],')') else if ($e[desc]) then concat(' (',$e/desc[1],')') else ()
                                let $cf     := if ($e/@isMandatory='true') then 'M' else ($e/@conformance)
                                let $mc     := concat(utillib:getMinimumMultiplicity($e),' … ',utillib:getMaximumMultiplicity($e),' ',$cf)
                                let $tmhref := $utilhtml:strServerURLArtApi || '/template/' || $tmid || '/' || encode-for-uri($tmed) || '/$view?project=' || $projectPrefix || '&amp;release=' || $version || '&amp;language=' || $language
                                return 
                                    <div><a href="{$tmhref}">{replace($e/@name,'hl7v2:','')}</a>{concat(' - ', $mc, $d)}</div>
                            )
                        ) else ()
                    }
                    </td>
                    ,
                    <td class="columnCondition" style="{if (map:get($columnmap, 'columnCondition')) then ('display:none;') else ()}">
                    {
                        if ($concept/condition) then (
                            <ul>
                            {
                                for $condition in $concept/condition
                                let $cf := if ($condition/@isMandatory='true') then 'M' else ($condition/@conformance)
                                return
                                if ($condition[desc]) then (
                                <li>{   $condition/@minimumMultiplicity/string(), '…', $condition/@maximumMultiplicity/string(), 
                                        data($cf), ' ', data($condition/desc[1])}</li>
                                )
                                else
                                if ($condition[position()=last()]) then (
                                <li>{   $condition/@minimumMultiplicity/string(), '…', $condition/@maximumMultiplicity/string(), 
                                        data($cf), ' ', $nameElse}</li>
                                )
                                else (
                                <li>{   $condition/@minimumMultiplicity/string(), '…', $condition/@maximumMultiplicity/string(), 
                                        data($cf), ': ', data($condition)}</li>
                                )
                            }
                            </ul>
                        ) else ()
                    }
                    </td>
                    ,
                    <td class="columnEnableWhen" style="{if (map:get($columnmap, 'columnEnableWhen')) then ('display:none;') else ()}">
                    {
                        if ($concept/enableWhen) then (
                            if (count($concept/enableWhen) gt 1) then
                                <div>{$msgUndefined}</div>
                            else ()
                            ,
                            <ul>
                            {
                                for $condition in $concept/enableWhen
                                let $question         := $condition/@question
                                let $theReffedConcept := $concept/../concept[@id = $question]
                                return
                                    <li>
                                    {
                                        '"',
                                        <a href="#{concat('id_', replace($question, '\.', '_'))}" title="{string-join($theReffedConcept/ancestor-or-self::concept/name[1], ' / '), ' - ', $question}">{data(($theReffedConcept/name, $question)[1])}</a>,
                                        '"',
                                        data($condition/@operator),
                                        ' ',
                                        for $dt in $condition/*
                                        let $theCSN   := 
                                                if ($dt/@codeSystemName) then $dt/@codeSystemName else ()
                                                (:if ($dt/@codeSystem) then utillib:getNameForOID($dt/@codeSystem, $language, ()) else $dt/@codeSystem:)
                                        return
                                        switch (name($dt))
                                        case 'answerCoding' return (
                                                data($dt/@code),
                                                ' ',
                                                <span title="{$theCSN}">{data($dt/@codeSystem)}</span>,
                                                if ($dt/@displayName) then ( 
                                                    ' "' || data($dt/@displayName) || '"'
                                                ) else ()
                                                ,
                                                if ($dt/@canonicalUri) then ( 
                                                    ' - FHIR: ', <i>{data($dt/@canonicalUri)}</i>
                                                ) else ()
                                        )
                                        case 'answerQuantity' return (
                                            data($dt/@comparator),
                                            ' ',
                                            data($dt/@value),
                                            ' ',
                                            data($dt/@unit),
                                            if ($dt/@code) then (
                                                ' (',
                                                data($dt/@code),
                                                ' ',
                                                <span title="{$theCSN}">{data($dt/@codeSystem)}</span>,
                                                if ($dt/@canonicalUri) then ( 
                                                    ' - FHIR: ', <i>{data($dt/@canonicalUri)}</i>
                                                ) else ()
                                                ,
                                                ')'
                                            ) else ()
                                        )
                                        default return data($dt/@value)
                                    }
                                    </li>
                            }
                            </ul>
                        ) else ()
                    }
                    </td>
                    ) else ()
                }
                <td class="columnStatus" style="{if (map:get($columnmap, 'columnStatus')) then ('display:none;') else ()}">
                {
                    $concept/@statusCode/string()
                }
                </td>
                {
                    if ($docommunity) then (
                        <td class="columnCommunity" style="{if (map:get($columnmap, 'columnCommunity')) then ('display:none;') else ()}">
                        {
                            for $commInfo in $concept/community
                            return (
                                <div><b>{data($commInfo/@name)}</b></div>,
                                <ul title="{$commInfo/@name}">
                                {
                                    for $association in $commInfo/data
                                    return
                                        <li>
                                            <span title="{$association/@label}" style="padding: inherit;">{data($association/@type)}</span>: {$association/node()}
                                        </li>
                                }
                                </ul>
                            )
                        }
                        </td>
                    ) else ()
                }
                <td class="columnTerminology" style="{if (map:get($columnmap, 'columnTerminology')) then ('display:none;') else ()}">
                {
                    $termList
                }
                </td>
                <td class="columnIdentifier" style="{if (map:get($columnmap, 'columnIdentifier')) then ('display:none;') else ()}">
                {
                    $identifierList
                }
                </td>
                <td class="columnValueSet" style="{if (map:get($columnmap, 'columnValueSet')) then ('display:none;') else ()}">
                {
                    $valueSetList
                }
                </td>
                <td class="columnType" style="{if (map:get($columnmap, 'columnType')) then ('display:none;') else ()}">
                {
                    if ($concept[@type = 'group']) then $nameGroup else $nameItem
                }
                </td>
                <td class="columnParent" style="{if (map:get($columnmap, 'columnParent')) then ('display:none;') else ()}">
                {
                    $concept/parent::concept/name[@language=$language][1]/string()
                }
                </td>
                <td class="columnInherit" style="{if (map:get($columnmap, 'columnInherit')) then ('display:none;') else ()}">
                {   
                    if ($concept/inherit or  $concept/contains) then 
                    (
                        let $conceptId      := ($concept/inherit/@ref | $concept/contains/@ref)[1]
                        let $conceptEd      := ($concept/inherit/@effectiveDate | $concept/contains/@flexibility)[1]
                        let $concepthref    := $utilhtml:strServerURLArtApi || '/concept/' || $conceptId || '/' || encode-for-uri($conceptEd) || '/$view?project=' || $projectPrefix || '&amp;release=' || $version || '&amp;language=' || $language
                        let $conceptDisplay :=
                            if ($concept/inherit/@refdisplay) then 
                                $concept/inherit/@refdisplay/string()
                            else
                            if ($concept/contains/@refdisplay) then 
                                $concept/contains/@refdisplay/string()
                            else
                            if ($concept/inherit/@ref) then 
                                utillib:getNameForOID($concept/inherit/@ref,$language,$projectPrefix)
                            else
                            if ($concept/contains/@ref) then 
                                utillib:getNameForOID($concept/contains/@ref,$language,$projectPrefix)
                            else ()
                      return 
                        <a href="{$concepthref}">{$conceptDisplay}</a>
                    )
                    else ()
                }
                    
                </td>
            </tr>
    
    let $tr2                            :=
        for $trx in $concept/containedTransaction
        return
            <tr class="bg-item" data-tt-id="{$rowId}_trx" id="{$rowId}_trx">
                {attribute data-tt-parent-id {$rowId}}
                <td class="columnName node-s{$trx/@transactionStatusCode}">
                {
                    let $i18nTransaction          := utilhtml:getMessage($utilhtml:docHtmlNames, 'transaction', $ui-lang)
                    let $ctrid                    := $trx/(@id | @ref)[1]
                    let $ctred                    := $trx/(@effectiveDate | @flexibility)[1]
                    let $containedTransactionUrl  := $utilhtml:strServerURLArtApi || '/transaction/' || $ctrid || '/' || encode-for-uri($ctred) || '/$view'
                    let $containedTransactionUrl  := if (empty($version)) then $containedTransactionUrl else $containedTransactionUrl || '?project=' || $projectPrefix || '&amp;release=' || $version || '&amp;language=' || $language
                    return (
                        (: FIXME ... when we get to overrides, we cannot just link to the other transaction, but we need to also take the overrides into account :)
                        '→ ', 
                        <a href="{$containedTransactionUrl}" title="{$i18nTransaction, $trx/(name[@language = $ui-lang], name)[1],string-join(for $att in $trx/@* return concat(name($att), '="', $att, '"'), ' ')}">{$i18nTransaction}</a>,
                        <span class="repobox">
                            <div class="repo ref sspacing">ref</div>
                            <div class="repo refvalue sspacing">
                            {
                                data(($trx/@ident, '?')[1])
                            }
                            </div>
                        </span>
                    )
                }
                </td>
                <td class="columnID" style="{if (map:get($columnmap, 'columnID')) then ('display:none;') else ()}">
                {
                    data($trx/(@refdisplay, @iddisplay, @ref, @id)[1])
                }
                </td>
                {
                    if ($isTransaction) then (
                    <td class="columnMandatory" style="{if (map:get($columnmap, 'columnMandatory')) then ('display:none;') else ()}"/>
                    ,
                    <td class="columnConformance" style="{if (map:get($columnmap, 'columnConformance')) then ('display:none;') else ()}"/>
                    ,
                    <td class="columnCardinality" style="{if (map:get($columnmap, 'columnCardinality')) then ('display:none;') else ()}"/>
                    ,
                    <td class="columnMax" style="{if (map:get($columnmap, 'columnMax')) then ('display:none;') else ()}"/>
                    ,
                    (: Single column with: 0..1 R Datetime etc. :)
                    <td class="columnCCD" style="{if (map:get($columnmap, 'columnCCD')) then ('display:none;') else ()}"/>
                    ) else ()
                }
                <td class="columnDatatype" style="{if (map:get($columnmap, 'columnDatatype')) then ('display:none;') else ()}"/>
                <td class="columnProperty" style="{if (map:get($columnmap, 'columnProperty')) then ('display:none;') else ()}"/>
                <td class="columnExample" style="{if (map:get($columnmap, 'columnExample')) then ('display:none;') else ()}"/>
                <td class="columnCodes" style="{if (map:get($columnmap, 'columnCodes')) then ('display:none;') else ()}"/>
                <td class="columnDescription" style="{if (map:get($columnmap, 'columnDescription')) then ('display:none;') else ()}">
                {
                    <div>{$trx/(name[@language = $ui-lang], name)[1]/node()}</div>,
                    $trx/(desc[@language = $ui-lang], desc)[1]/node()
                }
                </td>
                {
                    if ($isTransaction) then (
                    <td class="columnContext" style="{if (map:get($columnmap, 'columnContext')) then ('display:none;') else ()}"/>
                    ) else ()
                }
                <td class="columnSource" style="{if (map:get($columnmap, 'columnSource')) then ('display:none;') else ()}"/>
                <td class="columnRationale" style="{if (map:get($columnmap, 'columnRationale')) then ('display:none;') else ()}"/>
                <td class="columnOperationalization" style="{if (map:get($columnmap, 'columnOperationalization')) then ('display:none;') else ()}"/>
                <td class="columnComment" style="{if (map:get($columnmap, 'columnComment')) then ('display:none;') else ()}"/>
                {
                    if ($isTransaction) then (
                    <td class="columnMapping" style="{if (map:get($columnmap, 'columnMapping')) then ('display:none;') else ()}"/>
                    ,
                    <td class="columnCondition" style="{if (map:get($columnmap, 'columnCondition')) then ('display:none;') else ()}"/>
                    ,
                    <td class="columnEnableWhen" style="{if (map:get($columnmap, 'columnEnableWhen')) then ('display:none;') else ()}"/>
                    ) else ()
                }
                <td class="columnStatus" style="{if (map:get($columnmap, 'columnStatus')) then ('display:none;') else ()}">
                {
                    data($trx/@transactionStatusCode)
                }
                </td>
                {
                    if ($docommunity) then (
                        <td class="columnCommunity" style="{if (map:get($columnmap, 'columnCommunity')) then ('display:none;') else ()}"/>
                    ) else ()
                }
                <td class="columnTerminology" style="{if (map:get($columnmap, 'columnTerminology')) then ('display:none;') else ()}"/>
                <td class="columnIdentifier" style="{if (map:get($columnmap, 'columnIdentifier')) then ('display:none;') else ()}"/>
                <td class="columnValueSet" style="{if (map:get($columnmap, 'columnValueSet')) then ('display:none;') else ()}"/>
                <td class="columnType" style="{if (map:get($columnmap, 'columnType')) then ('display:none;') else ()}">
                {
                    data($trx/@transactionType)
                }
                </td>
                <td class="columnParent" style="{if (map:get($columnmap, 'columnParent')) then ('display:none;') else ()}"/>
                <td class="columnInherit" style="{if (map:get($columnmap, 'columnInherit')) then ('display:none;') else ()}"/>
            </tr>
    
    return ($tr, $tr2,
        let $children := 
            if ($showonlyactiveconcepts) then (
                for $concept in $concept/concept 
                return if ($concept[@statusCode = $utilhtml:STATUSCODES-INACTIVE]) then () else ($concept)
            )
            else $concept/concept
        for $conceptChild in $children
        return utilhtml:getConceptRows($conceptChild, $rowId, $language, $ui-lang, $columnmap, $showonlyactiveconcepts, $docommunity, $isTransaction, $version, $projectPrefix, $templateChain, $download)) 
};

declare %private function utilhtml:getSimpleConceptRows(
    $concept as element(), 
    $language as xs:string,
    $ui-lang as xs:string,
    $projectPrefix as xs:string,
    $columnmap as item()?, 
    $showonlyactiveconcepts as xs:boolean,
    $level as xs:integer,
    $isTransaction as xs:boolean
    ) as element()* {
    
    let $columnCodeSystemWithFilters    := utilhtml:getMessage($utilhtml:docHtmlNames, 'columnCodeSystemWithFilters', $ui-lang)
    let $columnCodeSystem               := utilhtml:getMessage($utilhtml:docHtmlNames, 'columnCodeSystem', $ui-lang)
    let $nameOrWord                     := utilhtml:getMessage($utilhtml:docHtmlNames, 'orWord', $ui-lang)
    let $nameElse                       := utilhtml:getMessage($utilhtml:docHtmlNames, 'else', $ui-lang)
    
    let $decortypes                     := utillib:getDecorTypes()
    let $decorDataSetValueType          := 
    map:merge(
        for $node in $decortypes//DataSetValueType/enumeration
        return map:entry($node/@value,
            if ($node/label[@language = $ui-lang]) 
            then string-join($node/label[@language = $ui-lang]/string(), $nameOrWord)
            else string-join($node/label[@language = 'en-US']/string(), $nameOrWord)
        )
    )
    
    (: assemble codelist :)
    let $codeList := 
        if ($concept/valueSet/conceptList/concept) then (
            <ul class="ad-terminology-code">
            {
            for $item in $concept/valueSet/conceptList/*
            return <li>{$item/name[1]/string()}</li>
            }
            {
            for $item in $concept/valueSet/completeCodeSystem | $concept/valueSet/conceptList/include[@codeSystem][not(@code)]
            let $csid := $item/@codeSystem
            return 
            <li>{concat(if ($item[filter]) then $columnCodeSystemWithFilters else $columnCodeSystem, ': ', if ($item/@codeSystemName/string()) then $item/@codeSystemName/string() else utillib:getNameForOID($csid,$language,''))}</li>
            }
            </ul>
        ) else if ($concept/valueDomain/conceptList/concept) then (
            <ul class="ad-terminology-code">
            {
            for $item in $concept/valueDomain/conceptList/concept
            return 
            <li>
            {
                if ($item/@type='D') then (attribute {'style'} {'text-decoration: line-through; font-style: italic; opacity: 0.5;'}) else (),
                $item/name[1]/string()
            }
            </li>
            }
            </ul>
        ) else ()
    let $condition := 
        if ($concept/condition) then (
            <ul class="ad-transaction-condition">
            {
                for $condition at $x in $concept/condition 
                return
                    <li class="ad-transaction-condition"> 
                    {
                        if ($condition[$x=count($concept/condition)]) then
                            concat($condition/@minimumMultiplicity, '..', $condition/@maximumMultiplicity, ' ', $condition/@conformance, ' ', $nameElse)
                        else (
                            concat($condition/@minimumMultiplicity, '..', $condition/@maximumMultiplicity, ' ', $condition/@conformance, ': ', $condition)
                        )
                    }
                    </li>
            }
            </ul>
        ) else ()
    
    let $children       := 
        if ($showonlyactiveconcepts) then (
            for $c in $concept/concept 
            return if ($c[@statusCode = $utilhtml:STATUSCODES-INACTIVE]) then () else ($c)
        )
        else $concept/concept
    
    let $dtkey          := ($concept/valueDomain/@type)[1]
    let $datatype       := if (empty($dtkey)) then () else map:get($decorDataSetValueType, $dtkey)
    
    let $ci             := 
        concat(
            data($concept/(name[@language=$language], name)[1]), 
            if ($concept/synonym) then concat(' (', string-join($concept/synonym, ', '), ')') else(), ' ',
            if ($concept/@type='group') then '' else concat(' (', $datatype, ') '),
            if ($isTransaction)
            then (
                if ($concept/@conformance='NP') 
                then 'NP' 
                else concat($concept/@minimumMultiplicity/string(), '..', $concept[1]/@maximumMultiplicity/string(), ' ')
            ) else '', 
            $concept/@conformance/string()
        )
            
    let $statusColor := 
        if ($concept/@statusCode = $utilhtml:STATUSCODES-INACTIVE) then 'ad-itemnumber-blue'
        else 
        if ($concept/@statusCode = $utilhtml:STATUSCODES-DRAFT) then 'ad-itemnumber-yellow'
        else (
            'ad-itemnumber-green'
        )
    
    let $cdesc    := $concept/(desc[@language = $language], desc)[1]
    let $ccontext := $concept/(context[@language = $language], $concept/context)[1]
    
    let $decor    := utillib:getDecor($projectPrefix)
    let $mappings :=
        if (map:get($columnmap, 'columnMapping')) then () else (
            for $templateAssociation in $decor//templateAssociation/concept[@ref=$concept/@id][@effectiveDate=$concept/@effectiveDate]
            let $tmid       := $templateAssociation/../@templateId
            let $tmed       := $templateAssociation/../@effectiveDate
            (:check decor templates first as those are indexed:)
            let $tm         := $decor//template[@id=$tmid][@effectiveDate=$tmed]
            (: get the template by ref if nothing else found so far :)
            let $tm         := if ($tm) then $tm else utillib:getTemplateById($tmid, $tmed)
            let $element    := $tm[1]//*[@id=$templateAssociation/@elementId]
            return (
                for $e in $element 
                let $cf := if ($e/@isMandatory='true') then 'M' else ($e/@conformance)
                let $d  := ($e/desc[@language = $language], $e/desc)[1]
                let $d  := if ($d) then concat(' (',normalize-space(string-join($d, ' ')),')') else ()
                let $mc := concat(utillib:getMinimumMultiplicity($e),' … ',utillib:getMaximumMultiplicity($e), ' ', $cf)
                return
                    <li>
                    {
                        <i>{concat('&#x21a6; ', string($tm/@displayName))}</i>,
                        <div class="nowrapinline ad-templatetype {string(($tm[1]//classification/@type)[1])}">{string($tmid)}</div>,
                        concat(' ', replace($e/@name,'hl7v2:',''),' - ', $mc, $d)
                    }
                    </li>
                )
        )
    let $maps := <ul class="tmap">{$mappings}</ul>
    
    let $html := 
        if ($level = 1) 
        then (
            <div class="ad-dataset-level1">{$ci}
              <div class="{concat('ad-dataset-itemnumber ', $statusColor)}">{tokenize($concept/@id,'\.')[last()]}</div>
              {if (map:get($columnmap, 'columnDescription')) then () else <div class="description"><i>{$cdesc/node()}</i></div>}
              {if ($isTransaction) then (
                  if (map:get($columnmap, 'columnObligation')) then () else <div class="context"><i>{$concept/obligation/string-join((string-join(code/@code, ', '), string-join(actor/name[1], ', ')), ' :: ')}</i></div>,
                  if (map:get($columnmap, 'columnContext')) then () else <div class="context"><i>{$ccontext/node()}</i></div>
              ) else ()}
              {if (empty($mappings)) then () else $maps}
            </div>,
            $condition,
            $codeList,
            for $conceptChild in $children
            return utilhtml:getSimpleConceptRows($conceptChild, $language, $ui-lang, $projectPrefix, $columnmap, $showonlyactiveconcepts, $level+1, $isTransaction)
        )
        else (
            <ol class="ad-dataset-group">
                <li class="{if ($concept/@type='group') then 'ad-dataset-group' else 'ad-dataset-item'}">
                {
                    $ci
                } 
                <div class="ad-dataset-itemnumber {$statusColor}">{tokenize($concept/@id,'\.')[last()]}</div>
                {
                    if (map:get($columnmap, 'columnDescription')) then () else <div class="description"><i>{$cdesc/node()}</i></div>
                }
                {
                    if ($isTransaction) then (
                        if (map:get($columnmap, 'columnObligation')) then () else <div class="context"><i>{$concept/obligation/string-join((string-join(code/@code, ', '), string-join(actor/name[1], ', ')), ' :: ')}</i></div>,
                        if (map:get($columnmap, 'columnContext')) then () else <div class="context"><i>{$ccontext/node()}</i></div>
                    ) else ()
                }
                {
                    if (empty($mappings)) then () else $maps
                }
                {
                    $condition
                }
                {
                    $codeList
                }
                {
                    for $conceptChild in $children
                    return utilhtml:getSimpleConceptRows($conceptChild, $language, $ui-lang, $projectPrefix, $columnmap, $showonlyactiveconcepts, $level+1, $isTransaction)
                }
                </li>
            </ol>
        )
    return
        $html
    
};

declare %private function utilhtml:getLogo($projectPrefix as xs:string?) as xs:string {

    let $logo                       := 
        if ($projectPrefix) then 
            $utilhtml:strServerURLArtApi || '/project/' || $projectPrefix || '/logo' 
        else 
        if (starts-with($utilhtml:serverLogo, 'http')) then 
            $utilhtml:serverLogo 
        else (
            '/art-decor/img/' || $utilhtml:serverLogo
        )
       
    return $logo  
};
        
declare function utilhtml:getMessage($docMessages as item()*,$key as xs:string,$language as xs:string) as item()* {
    utilhtml:getMessage($docMessages,$key,$language,(),(),(),())
};
declare function utilhtml:getMessage($docMessages as item()*,$key as xs:string,$language as xs:string,$p1 as xs:string?) as item()* {
    utilhtml:getMessage($docMessages,$key,$language,$p1,(),(),())
};
declare function utilhtml:getMessage($docMessages as item()*,$key as xs:string,$language as xs:string,$p1 as xs:string?,$p2 as xs:string?) as item()* {
    utilhtml:getMessage($docMessages,$key,$language,$p1,$p2,(),())
};
declare function utilhtml:getMessage($docMessages as item()*,$key as xs:string,$language as xs:string,$p1 as xs:string?,$p2 as xs:string?,$p3 as xs:string?) as item()* {
    utilhtml:getMessage($docMessages,$key,$language,$p1,$p2,$p3,())
};
declare function utilhtml:getMessage($docMessages as item()*,$key as xs:string,$language as xs:string,$p1 as xs:string?,$p2 as xs:string?,$p3 as xs:string?,$p4 as xs:string?) as item()* {
    let $i18n   := $docMessages[@key = $key]
    let $text   := $i18n/text[@language = $language]
    let $text   := if ($text) then $text else $i18n/text[substring(@language, 1, 2) = substring($language, 1, 2)]
    let $text   := if ($text) then $text else $i18n/text[@language = 'en-US']
    let $text   := if ($text) then $text else <text language="{$language}">{concat('NOT FOUND in messages: MESSAGE key=',$key,' p1=%%1 p2=%%2 p3=%%3 p4=%%4')}</text>

    (: parsing/serializing costs performance. check if necessary. most is just text :)
    let $hasNodes   := $text[*]

    let $tmp1   := if ($hasNodes)  then utillib:serializeNode($text[1])/node()                            else $text[1]/node()
    let $tmp2   := if (empty($p1)) then (replace($tmp1, '%%1', ''))                                       else (replace($tmp1, '%%1', $p1))
    let $tmp3   := if (empty($p2)) then (replace($tmp2, '%%2', ''))                                       else (replace($tmp2, '%%2', $p2))
    let $tmp4   := if (empty($p3)) then (replace($tmp3, '%%3', ''))                                       else (replace($tmp3, '%%3', $p3))
    let $tmp5   := if (empty($p4)) then (replace($tmp4, '%%4', ''))                                       else (replace($tmp4, '%%4', $p4))
    let $tmp6   := if ($hasNodes)  then utillib:parseNode(<text language="{$language}">{$tmp5}</text>) else <text language="{$language}">{$tmp5}</text>
    
    return $tmp6/node()
};

declare %private function utilhtml:getHtmlNames() as element(entry)* {
    doc('../../resources/REST-i18n.xml')/*/entry
};
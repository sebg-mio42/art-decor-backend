xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)

module namespace utilprproc             = "http://art-decor.org/ns/api/util-project-process";

import module namespace errors          = "http://e-editiones.org/roaster/errors";

import module namespace utillib         = "http://art-decor.org/ns/api/util" at "util-lib.xqm";
import module namespace setlib          = "http://art-decor.org/ns/api/settings" at "settings-lib.xqm";
import module namespace complib         = "http://art-decor.org/ns/api/compile" at "compile-lib.xqm";
import module namespace utillibx        = "http://art-decor.org/ns/api/util-xpath" at "util-xpath-lib.xqm";
import module namespace utilig          = "http://art-decor.org/ns/api/util-implementationguide" at "util-implementationguide-lib.xqm";

import module namespace ada             = "http://art-decor.org/ns/ada-common" at "../../../ada/modules/ada-common.xqm";

declare namespace xmldb                 = "http://exist-db.org/xquery/xmldb";
declare namespace util                  = "http://exist-db.org/xquery/util";
declare namespace sm                    = "http://exist-db.org/xquery/securitymanager";
declare namespace xsl                   = "http://www.w3.org/1999/XSL/Transform";
declare namespace sch                   = "http://purl.oclc.org/dsdl/schematron";
declare namespace svrl                  = "http://purl.oclc.org/dsdl/svrl";

declare %private variable $utilprproc:PROGRESS-COMPILE-10                    := 'Checking request parameters ...';
declare %private variable $utilprproc:PROGRESS-COMPILE-20                    := 'Checking for previous compilations ...';
declare %private variable $utilprproc:PROGRESS-COMPILE-30                    := 'Compiling ...';
declare %private variable $utilprproc:PROGRESS-COMPILE-40                    := 'Removing task from queue ...';
declare %private variable $utilprproc:PROGRESS-RUNTIME-10                    := 'Creating schematron target collections ...';
declare %private variable $utilprproc:PROGRESS-RUNTIME-20                    := 'Creating schematron ...';
declare %private variable $utilprproc:PROGRESS-RUNTIME-30                    := 'Creating zip ...';
declare %private variable $utilprproc:PROGRESS-RUNTIME-40                    := 'Converting schematron to svrl ...';
declare %private variable $utilprproc:PROGRESS-RUNTIME-50                    := 'Storing runtime index ...';
declare %private variable $utilprproc:PROGRESS-PUBLICATION-10                := 'Creating publication target collections ...';
declare %private variable $utilprproc:PROGRESS-PUBLICATION-11                := 'Removing previous, if any, and (re)creating publication target collections ...';
declare %private variable $utilprproc:PROGRESS-PUBLICATION-20                := 'Compiling ...';
declare %private variable $utilprproc:PROGRESS-PUBLICATION-30                := 'Copy referenced communities  ...';
declare %private variable $utilprproc:PROGRESS-PUBLICATION-40                := 'Creating xpath files ...';
declare %private variable $utilprproc:PROGRESS-PUBLICATION-50                := 'Creating transaction files ...';
declare %private variable $utilprproc:PROGRESS-PUBLICATION-60                := 'Creating publication request ...';
declare %private variable $utilprproc:PROGRESS-PUBLICATION-70                := 'Removing task from queue ...';
declare %private variable $utilprproc:PROGRESS-PROJECTCHECK-10-a             := 'Compiling ...';
declare %private variable $utilprproc:PROGRESS-PROJECTCHECK-10-b             := 'Starting checks ...';
declare %private variable $utilprproc:PROGRESS-PROJECTCHECK-20               := 'Transforming project checks ...';
declare %private variable $utilprproc:PROGRESS-PROJECTCHECK-30               := 'Applying project checks ...';
declare %private variable $utilprproc:PROGRESS-PROJECTCHECK-40               := 'Creating project check report ...';
declare %private variable $utilprproc:PROGRESS-PROJECTCHECK-50               := 'Storing project check report ...';

declare %private variable $utilprproc:adacorexsldir                          := repo:get-root() || 'ada/core';

(: =========================================================================================================================================== :)
(: ===============                           PROJECT PROCESS REQUESTS LOGIC                                                  =============== :)
(: =========================================================================================================================================== :)

(:~ Process compilation requests :)
declare function utilprproc:process-compile-request($threadId as xs:string, $request as element(compile-request)) {   
    
    let $logSignature               := 'utilprproc:process-compile-request'
    
    let $projectPrefix              := $request/@for[not(. = '*')] 
    let $activeRequest              := exists(collection($setlib:strDecorScheduledTasks)/(publication-request, compile-request)[@busy[not(. = 'error')]][@for = $projectPrefix])
    
    return
    if ($activeRequest) then 
        update value $request/@progress with 'Delaying compile request, waiting for a previous compilation to finish ...'
    else (
        let $mark-busy              := update insert attribute busy {'true'} into $request
        
        let $decor                  := utillib:getDecor($request/@for[not(. = '*')])
        let $implementationguide    := utilig:getImplementationGuide((), $request/@implementationguideId, $request/@implementationguideEffectiveDate)
        
        let $check                  := utilprproc:checkCompileRequest($request, $decor, $implementationguide)
        
        let $timeStamp              := current-dateTime()
        let $language               := $request/@language[not(. = '')]
        let $publication-parameters := $request/parameters
        let $filters                := $request/filters
        let $runtimeOnly            := $request/@runtimeonly = 'true'
        let $forceCompile           := $request/@forcecompile = 'true'
    
        (: check if a compiled full result was saved earlier, or create it :)
        let $progress               := update value $request/@progress with $utilprproc:PROGRESS-COMPILE-20
        let $progress               := update value $request/@progress-percentage with round((100 div 9) * 2)
                
        let $compiledDecor          := 
            if ($forceCompile) then () else complib:getCompiledResults($decor, $timeStamp, $language, (), false(), false())                
                
        let $progress               := update value $request/@progress with $utilprproc:PROGRESS-COMPILE-30
        let $progress               := update value $request/@progress-percentage with round((100 div 9) * 3)
                
        let $compiledDecor          :=
            if ($compiledDecor[descendant-or-self::decor]) then ($compiledDecor) else (
                complib:getCompiledResults($decor, $timeStamp, $language, $filters, $runtimeOnly, $forceCompile)
                    )
                
                (: implementation guide stuff :)
                (: https://art-decor.atlassian.net/browse/AD30-825 :)
        let $igupdate               :=
            if ($implementationguide) then utilprproc:updateImplementationGuide($request, $compiledDecor, $implementationguide, $threadId, $logSignature) else ()
                (: / implementation guide stuff :)
                 
        let $compiledDecor           := if ($publication-parameters) then utilprproc:createRuntimeFromCompilation($compiledDecor/descendant-or-self::decor[1], $request) else ()
                
        let $progress               := 
            if ($request/@busy = 'true') then (
                update value $request/@progress with $utilprproc:PROGRESS-COMPILE-40,
                update value $request/@progress-percentage with 100
            )
            else ()
        
        
        let $remove                 := if ($request/@busy = 'true') then xmldb:remove(util:collection-name($request), util:document-name($request)) else ()
        
        return ()
    )    
};

(:~ Process publication requests :)
declare function utilprproc:process-publication-request($threadId as xs:string, $request as element(publication-request)) as element(decor)* {   
    
    let $logSignature               := 'utilprproc:process-publication-request'
    
    let $projectPrefix              := $request/@for[not(. = '*')] 
    let $activeRequest              := exists(collection($setlib:strDecorScheduledTasks)/(publication-request, compile-request)[@busy[not(. = 'error')]][@for = $projectPrefix])
    
    return
    if ($activeRequest) then 
        update value $request/@progress with 'Delaying publication request, waiting for a previous compilation to finish ...'
    else (
        let $mark-busy              := update insert attribute busy {'true'} into $request
        
        let $decor                  := utillib:getDecor($projectPrefix)
        let $filters                := complib:getCompilationFilters($decor, ())
        let $filters                := complib:getFinalCompilationFilters($decor, $filters)
        
        (: step 1: CREATE AND COPY ORIGINAL STUFF IN REQUIRED PUB COLLECTION :)
        let $versionDir             := utilprproc:createAndFillVersionDir($request, $decor, $threadId, $logSignature)
        
        (:step 2: COMPILE ALL REQUESTED LANGUAGES AND STORE THEM :)
        let $compiledProjects       := utilprproc:createCompilesInVersion($request, $decor, $filters, $versionDir)
        
        let $addDevelopmentProps    := if ($request/@development = 'true') then utilprproc:addDevelopmentPropsToCompiles($compiledProjects, $request/version | $request/release) else ()
        
        (: step 3: GET FOREIGN COMMUNITIES :)
        let $storeCommunities       := utilprproc:storeCommmunitiesInVersion($request, $compiledProjects, $decor, $versionDir)
        
        (: step 4: HANDLE XPATHS :)
        let $storeXpaths            := utilprproc:storeXpathInVersion($request, $compiledProjects[1], $versionDir)
        
        (: step 5: HANDLE TRANSACTIONS :)
        let $storeTransactions      := utilprproc:storeTransactionsInVersion($request, $decor, $compiledProjects, $storeXpaths, $versionDir)
        
        (: step 6: CREATING PUBLICATION REQUEST :)
        let $storePublicationRequest := 
            let $publication-request := if ($request/@development = 'true') then false() else $request/@publication-request = 'true'
            return if ($publication-request) then utilprproc:storePublicationRequestInVersion($request, $decor, $filters, $versionDir) else ()
                
        (: ADD IMPLEMENTATIONGUIDE :)
        let $storedImplementationGuide := utilprproc:storeImplementationGuideInVersion($request, $versionDir)
                
        (: DELETING REQUEST AND HAND OVER TO ADRAM :)
        let $handOverToADRAM       := utilprproc:handOverToADRAM($request)
        
        (: return compile project :)
        return $compiledProjects
    )
    
    
};

(:~ Process check requests :)
declare function utilprproc:process-projectcheck-request($threadId as xs:string, $request as element(projectcheck-request)) {
    
    let $logSignature           := 'utilprproc:process-projectcheck-request'
    let $mark-busy              := update insert attribute busy {'true'} into $request
    
    let $decor                  := utillib:getDecor($request/@for[not(. = '*')])
    let $projectPrefix          := $decor/project/@prefix
    
    let $filters                := complib:getCompilationFilters($decor, ())
    let $filters                := complib:getFinalCompilationFilters($decor, $filters)
    
    let $compiledDecors         := utilprproc:startCheckRequest($request, $decor, $filters)

    let $compiledDecor          := $compiledDecors/descendant-or-self::decor[1]

    return
        if ($compiledDecor) then (
            let $strDecorDevelopment    := setlib:strProjectDevelopment($projectPrefix)
            
            let $projectSchematron      := utilprproc:createProjectSchematron($request, $projectPrefix, $strDecorDevelopment)

            let $progress               := update value $request/@progress-percentage with 60 
            let $progress               := update value $request/@progress with $utilprproc:PROGRESS-PROJECTCHECK-30
            
            let $decorSchFile           := $setlib:strDecorCore || '/DECOR.sch'
            let $decorSch               := if (doc-available($decorSchFile)) then doc($decorSchFile)/sch:schema else ()
            
            let $decorSchResult         := transform:transform($compiledDecor, utillib:get-iso-schematron-svrl($decorSch), ())
            
            let $projectSchResult       := 
                if ($projectSchematron) then transform:transform($compiledDecor, utillib:get-iso-schematron-svrl($projectSchematron), ()) else ()
            

            let $storedProjectCheckReport   := utilprproc:storeProjectCheckReport($request, $decor, $filters, $compiledDecor, $strDecorDevelopment, $decorSchResult, $projectSchResult)
            
            let $progress               := 
              if ($request/@busy = 'true') then (
                  update value $request/@progress with $utilprproc:PROGRESS-PROJECTCHECK-50,
                  update value $request/@progress-percentage with 100, 
                  xmldb:remove(util:collection-name($request), util:document-name($request))
              )
              else ()
            
            return ()
        )
        else (
            update value $request/@progress with 'Compilation running since ' || $compiledDecors/string(@compileDate) || '. Will try again later ...', 
            update delete $request/@busy
        )
};

(:~ Process ada update requests :)
declare function utilprproc:process-adaprojectupdate-request($threadId as xs:string, $request as element(adaprojectupdate-request)) {
    
    let $logSignature           := 'utilprproc:process-adaprojectupdate-request'
    let $app                    := $request/@app
    
    let $progress-1             := 'Starting update ...'
    let $progress-2             := 'Building ada release file from definition ''%%1'' ...'
    let $progress-2a            := 'Building %%2 transaction(s) for ada release file from definition ''%%1'' ...'
    let $progress-3             := 'Building package files from ada release ''%%1'' ...'
    let $progress-4             := 'Building new xml files from ada release ''%%1'' ...'
    let $progress-5             := 'Building schema files from ada release ''%%1'' ...'
    let $progress-6             := 'Building xforms files from ada release ''%%1'' ...'
    
    let $progress-initial       := $progress-1
    
    let $mark-busy              := update insert attribute busy {'true'} into $request
    let $progress               := 
        if ($request/@progress) then (
            update value $request/@progress with $progress-initial 
        )
        else (
            update insert attribute progress {$progress-initial} into $request
        )
    let $progress               := 
        if ($request/@progress-percentage) then (
            update value $request/@progress-percentage with round((100 div 6) * 1) 
        )
        else (
            update insert attribute progress-percentage {round((100 div 6) * 1)} into $request
        )
    
    (: ===================  PREPARE VARIABLES START  ==================== :)
    
    let $xslVersion             := '2.0'
    let $appdefcol              := ada:getUri($app, 'definitions')
    let $appcol                 := resolve-uri('..', $appdefcol)
    let $adadefinition          := $appdefcol || $app || '-ada.xml'
    let $adarelease             := replace($adadefinition, '\.xml$', '-release.xml')
    
    (: ===================  PREPARE VARIABLES END  ==================== :)
    
    (: ================================================================================== :)
    (: ===========================ADA definition > release=============================== :)
    (: ================================================================================== :)
    (: Create the release file in a separate location from the current release file because this process might run into timeout or other issues
       Upon success: replace current release file with new release file and do clean up of temp stuff
       Upon failure: do clean up of temp stuff and return error
    :)
    let $progress               := update value $request/@progress with replace($progress-2, '%%1', tokenize($adadefinition, '/')[last()])
    let $progress               := update value $request/@progress-percentage with round((100 div 6) * 2)
            
    let $tmpdefdir              := xmldb:create-collection($appcol, util:uuid())
    let $do_ada2release         :=
        try {
            let $copydef        := xmldb:copy-resource($appdefcol, tokenize($adadefinition, '/')[last()], $tmpdefdir, tokenize($adadefinition, '/')[last()])
            let $copydefcol     := resolve-uri('..', $copydef)
            let $xsltParameters :=
                <parameters>
                    <param name="projectInput" value="xmldb:exist://{$copydef}"/>
                    <param name="projectDiskRoot" value="xmldb:exist://{$appcol}"/>
                </parameters>
            
            let $transactions   := doc($adadefinition)//*[@transactionId]
            let $progress       := update value $request/@progress with replace(replace($progress-2a, '%%1', tokenize($adadefinition, '/')[last()]), '%%2', string(count($transactions))) 
            
            (: AD30-2503 Workaround for failing RetrieveTransaction inside transform. By producing the data beforehand we skip RetrieveTransaction in the transform :)
            let $trxDatasets    :=
                xmldb:store($tmpdefdir, 'transactiondatasets.xml',
                    <transactionDatasets>
                    {
                        (: mimic RetrieveTransaction:)
                        for $trx in $transactions[not(@type = 'list')][@transactionId]
                        let $trprefix   := ($trx/@prefix, $trx[1]/ancestor::ada/project/@prefix)[not(. = '')][1]
                        let $trversion  := ($trx/@versionDate, $trx[1]/ancestor::ada/project/@versionDate)[not(. = '')][1]
                        let $trlang     := ($trx/@language, $trx[1]/ancestor::ada/project/@language)[not(. = '')][1]
                        let $trid       := $trx/@transactionId
                        let $tred       := $trx/@transactionEffectiveDate[. castable as xs:dateTime]
                        group by $trid, $tred
                        return (
                            let $tr     := utillib:getTransaction($trid, $tred, $trprefix, $trversion, $trlang)
                            return
                                if (empty($tr)) then () else (
                                    utillib:getDatasetExtract($tr, $tr/@id, $tr/@effectiveDate, (), (), $trversion, $trlang, (), (), false())
                                )
                        )
                        ,
                        (: mimic TransactionIndex :)
                        for $trx in $transactions[@type = 'list'][@transactionId]
                        let $trprefix   := ($trx/@prefix, $trx[1]/ancestor::ada/project/@prefix)[not(. = '')][1]
                        let $trversion  := ($trx/@versionDate, $trx[1]/ancestor::ada/project/@versionDate)[not(. = '')][1]
                        let $trlang     := ($trx/@language, $trx[1]/ancestor::ada/project/@language)[not(. = '')][1]
                        let $trid       := $trx/@transactionId
                        let $tred       := $trx/@transactionEffectiveDate[. castable as xs:dateTime]
                        group by $trprefix, $trversion, $trid, $tred
                        return (
                            for $tr in utillib:getTransaction($trid, $tred, $trprefix, $trversion, $trlang)[representingTemplate]
                            let $ds     := utillib:getDataset($tr/representingTemplate/@sourceDataset, $tr/representingTemplate/@sourceDatasetFlexibility[. castable as xs:dateTime], $trprefix, $trversion, $trlang)
                            return 
                                <dataset>
                                {
                                    $ds/(@id, @effectiveDate, @statusCode, @versionLabel, $trprefix),
                                    for $att in $tr/(@id, @effectiveDate, @statusCode, @type, @versionLabel) return attribute {'transaction' || upper-case(substring(local-name(.), 1, 1)) || substring(local-name(.), 2)} {$att},
                                    attribute shortName {utillib:shortName(@displayName)},
                                    $tr/(@url, @ident, @app, @versionDate)
                                }
                                </dataset>
                        )
                    }
                    </transactionDatasets>
                )
            
            let $xsl            :=
                xmldb:store($tmpdefdir, 'xslwrap.xsl', 
                    <xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" exclude-result-prefixes="#all" version="{$xslVersion}">
                        <xsl:import href="{$utilprproc:adacorexsldir}/ada2release.xsl"/>
                    </xsl:stylesheet>
                )
            
            let $progress        := update value $request/@progress with replace($progress-2, '%%1', tokenize($adadefinition, '/')[last()])
            
            return
                transform:transform(doc($copydef), doc($xsl), $xsltParameters)
        }
        catch * {
            (: remove the tmp collection :)
            let $remove         := xmldb:remove($tmpdefdir)
            return
                error($errors:SERVER_ERROR, 'Ada2release transform failure for app ' || $app || '. Alert your administrator. ' || $err:code || ': ' || $err:description)
        }

    (: move definition file copied earlier + release back to the original definitions collection and remove the tmp collection :)
    let $move                   := 
        for $res in xmldb:get-child-resources($tmpdefdir)[not(. = 'transactiondatasets.xml')]
        return
            xmldb:move($tmpdefdir, $appdefcol, $res)
    let $remove                 := xmldb:remove($tmpdefdir)
    
    (: ========================================================================================= :)
    (: ==These collections should exist already, but if they don't then the transform will fail= :)
    (: ========================================================================================= :)
    let $mkdir                  :=
        for $d in ('new', 'schemas', 'views')
        return
            xmldb:create-collection($appcol, $d)
    
    (: ================================================================================== :)
    (: =============================ADA release > package================================ :)
    (: ================================================================================== :)
    let $progress               := update value $request/@progress with replace($progress-3, '%%1', tokenize($adarelease, '/')[last()])
    let $progress               := update value $request/@progress-percentage with round((100 div 6) * 3)
    
    let $xsltParameters         :=
        <parameters>
            <param name="projectInput" value="xmldb:exist://{$adarelease}"/>
            <param name="projectDiskRoot" value="xmldb:exist://{$appcol}"/>
        </parameters>
        
    let $xsl                    :=
        xmldb:store($appdefcol, 'xslwrap.xsl', 
            <xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" exclude-result-prefixes="#all" version="{$xslVersion}">
                <xsl:import href="{$utilprproc:adacorexsldir}/release2package.xsl"/>
            </xsl:stylesheet>
        )
    let $do_release2package     := transform:transform(doc($adarelease), doc($xsl), $xsltParameters)
    
    (: ================================================================================== :)
    (: ==============================ADA release > newxml================================ :)
    (: ================================================================================== :)
    let $progress               := update value $request/@progress with replace($progress-4, '%%1', tokenize($adarelease, '/')[last()])
    let $progress               := update value $request/@progress-percentage with round((100 div 6) * 4)
    
    let $xsl                    :=
        xmldb:store($appdefcol, 'xslwrap.xsl', 
            <xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" exclude-result-prefixes="#all" version="{$xslVersion}">
                <xsl:import href="{$utilprproc:adacorexsldir}/release2newxml.xsl"/>
            </xsl:stylesheet>
        )
    let $do_release2newxml      := transform:transform(doc($adarelease), doc($xsl), $xsltParameters)
    
    (: ================================================================================== :)
    (: =============================ADA release > schemas================================ :)
    (: ================================================================================== :)
    let $progress               := update value $request/@progress with replace($progress-5, '%%1', tokenize($adarelease, '/')[last()])
    let $progress               := update value $request/@progress-percentage with round((100 div 6) * 5)
    
    let $xsl                    :=
        xmldb:store($appdefcol, 'xslwrap.xsl', 
            <xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" exclude-result-prefixes="#all" version="{$xslVersion}">
                <xsl:import href="{$utilprproc:adacorexsldir}/release2schema.xsl"/>
            </xsl:stylesheet>
        )
    let $do_release2schema      := transform:transform(doc($adarelease), doc($xsl), $xsltParameters)
    
    let $xsl                    :=
        xmldb:store($appdefcol, 'xslwrap.xsl', 
            <xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" exclude-result-prefixes="#all" version="{$xslVersion}">
                <xsl:import href="{$utilprproc:adacorexsldir}/release2xform.xsl"/>
            </xsl:stylesheet>
        )
    let $do_release2xform       := transform:transform(doc($adarelease), doc($xsl), $xsltParameters)
    
    let $xsl                    := xmldb:remove(string-join(tokenize($xsl, '/')[position() != last()], '/'), tokenize($xsl, '/')[last()])
    
    let $progress               := 
        if ($request/@busy = 'true') then (
            update value $request/@progress with 'Done',
            update value $request/@progress-percentage with 100, 
            xmldb:remove(util:collection-name($request), util:document-name($request))
        )
        else ()
    
    return ()
};


(: =========================================================================================================================================== :)
(: ===============             HELPER FUNCTIONS FOR THE PROJECT PROCESS REQUESTS LOGIC                                         =============== :)
(: =========================================================================================================================================== :)

declare %private function utilprproc:checkCompileRequest($request as element(compile-request), $decor as element(decor)*, $implementationguide as element(implementationGuide)*) {

    let $first-message          := $utilprproc:PROGRESS-COMPILE-10
    let $progress               := if ($request/@progress) then update value $request/@progress with $first-message else update insert attribute progress {$first-message} into $request
    
    let $progress               := round((100 div 9) * 1)
    let $progress               := if ($request/@progress-percentage) then update value $request/@progress-percentage with $progress else update insert attribute progress-percentage {$progress} into $request

    (: implementation guide stuff :)
    let $check                  :=
        if ($request/@implementationguideId) then 
            if ($implementationguide) then () else (            
                error($errors:SERVER_ERROR, 'ImplementationGuide not found with id=' || $request/@implementationguideId || ' effectiveDate=' || $request/@implementationguideEffectiveDate)
            )
        else ()
    (: / implementation guide stuff :)

    let $check                  :=
        if (count($decor) = 1) then () else (
            error($errors:SERVER_ERROR, 'Found ' || count($decor) || ' projects for prefix ' || $request/@for[not(. = '*')] || '. Expected: 1. Compile id: ' || $request/@as)
            )
    
    return ()
};

declare %private function utilprproc:updateImplementationGuide($request as element(compile-request), $compiledDecor as element()*, $implementationguide as element(implementationGuide)*, $threadId as xs:string, $logSignature as xs:string) {

    let $projectPrefix          := $request/@for[not(. = '*')]
    let $compiledDecor          := $compiledDecor/descendant-or-self::decor[1]
    let $compiledLanguages      := $compiledDecor/project/name/@language
    
    let $results                := 
        for $object in (
                          $compiledDecor/datasets/dataset        |
                          $compiledDecor/scenarios/actors/actor  | 
                          $compiledDecor/scenarios/scenario      | $compiledDecor/scenarios/scenario/transaction | $compiledDecor/scenarios/scenario/transaction/transaction |
                          $compiledDecor/scenarios/questionnaire | $compiledDecor/scenarios/questionnaireresponse |
                          $compiledDecor/terminology/valueSet    | $compiledDecor//datasets//valueSet | $compiledDecor/terminology/codeSystem | 
                          $compiledDecor/rules/template          | $compiledDecor/rules/structuredefinition
                       )[@id]
        let $id   := $object/@id
        let $ed   := $object/@effectiveDate
        let $nm   := local-name($object)
        let $tp   :=
            switch ($nm)
            case 'dataset'                return attribute artefact {'DS'}
            case 'actor'                  return attribute artefact {'AC'}
            case 'scenario'               return attribute artefact {'SC'}
            case 'transaction'            return attribute artefact {'TR'}
            case 'questionnaire'          return attribute artefact {'QQ'}
            case 'questionnaireresponse'  return attribute artefact {'QR'}
            case 'valueSet'               return attribute artefact {'VS'}
            case 'codeSystem'             return attribute artefact {'CS'}
            case 'template'               return attribute artefact {'TM'}
            case 'structuredefinition'    return attribute artefact {'SD'}
            default return (
                let $message  := 'ERROR. Code error. Unknown resource artefact: ' || $nm || '. Compile id: ' || $request/@as
                let $log      := utillib:log-scheduler-event('error', $threadId, $logSignature, $message)
                return attribute artefact {'UNK'}
            )
        group by $id, $ed, $nm
        order by $nm, $id, $ed
        return
            <resource>
            {
                attribute generated {true()},
                $tp[1],
                $object[1]/@id,
                $object[1]/@displayName,
                $object[1]/@effectiveDate,
                $object[1]/@statusCode,
                $object[1]/@versionLabel,
                $object[1]/@lastModifiedDate,
                $object[1]/@canonicalUri,
                $object[1]/@expirationDate,
                $object[1]/@officialReleaseDate,
                $object[1]/@experimental,
                $object[1]/@type,
                $object[1]/@label,
                if ($object[@url][@ident]) then
                    if (($object[@url][@ident]/@ident)[1] != $projectPrefix) then (
                        attribute url   { ($object[@url][@ident]/@url)[1] },
                        attribute ident { ($object[@url][@ident]/@ident)[1] }
                ) else ()
                else (),
                if ($object[1]/name) then $object[1]/name else (
                    for $cl in $compiledLanguages
                    return
                        <name>{$cl, data($object[1]/(@name, @displayName)[1])}</name>
                )
                ,
                $object[1]/desc,
                if ($ed) then 
                    $implementationguide/definition/resource[@artefact = $tp][@id = $id][@effectiveDate = $ed]/example
                else (
                    $implementationguide/definition/resource[@artefact = $tp][@id = $id]/example
                )
            }
            </resource>
    let $delete         := update delete $implementationguide/definition/resource[@generated]
    let $update         := 
        if ($implementationguide[definition]) then
            if ($implementationguide/definition[*]) then
                update insert $results preceding $implementationguide/definition/*[1]
            else (
                update insert $results into $implementationguide/definition
            )
        else 
            update insert <definition>{$results}</definition> into $implementationguide
    let $update         :=
        if ($implementationguide[@lastModifiedDate]) then 
            update value $implementationguide/@lastModifiedDate with substring(string(current-dateTime()), 1, 19)
        else (
            update insert attribute lastModifiedDate {substring(string(current-dateTime()), 1, 19)} into $implementationguide
        )
        
    return ()
};

(:~ Create runtime from compilation :)
declare %private function utilprproc:createRuntimeFromCompilation($compiledDecor as element(decor), $request as element(compile-request)) as element(compilation)? {
    
    let $now                      := $request/@on
    let $stamp                    := data($request/@as)
    let $projectPrefix            := $compiledDecor/project/@prefix
    let $filters                  := $request/filters

    (: the following assignment serves for the fn:transform use TEST :)
    let $publication-parameters   := map:merge(
            for $p in $request/parameters/param
            return map:entry(xs:QName(string($p/@name)), string($p/@value))
        )
    (: this following assignment serves for the transform:transform use :)
    let $publication-parameters   := $request/parameters

    let $startT                   := util:system-time()

    let $progress                 := update value $request/@progress with $utilprproc:PROGRESS-RUNTIME-10
    let $progress                 := update value $request/@progress-percentage with 11
    
    (: create collections if allowed, propagate the errors :)
    let $targetDir                := 
        try {
            let $ttt              := xmldb:create-collection($setlib:strDecorVersion, concat(replace($projectPrefix, '-$', ''), '/development'))
            let $tt               := if (sm:has-access(xs:anyURI($ttt), 'rwx')) then () else sm:chmod(xs:anyURI($ttt), 'rwxrwsr-x')
            return $ttt
        }
        catch * {
            <error>+++ Error creating targetDir: {$err:code}: {$err:description} {$err:module} [at line {$err:line-number}, ref: {$stamp}]</error>
        }
    
    let $schDir                   := 
        try {
            let $ttt              := if ($targetDir instance of element()) then () else xmldb:create-collection($targetDir, $stamp)
            let $tt               := if ($targetDir instance of element()) then () else if (sm:has-access(xs:anyURI($ttt), 'rwx')) then () else sm:chmod(xs:anyURI($ttt), 'rwxrwsrwx')
            return $ttt
        }
        catch * {
            <error>+++ Error creating schDir: {$err:code}: {$err:description} {$err:module} [at line {$err:line-number}, ref: {$stamp}]</error>
        }

    let $inclDir                  := 
        try {
            let $ttt              := if ($targetDir instance of element()) then () else xmldb:create-collection($schDir, 'include')
            let $tt               := if ($targetDir instance of element()) then () else if (sm:has-access(xs:anyURI($ttt), 'rwx')) then () else sm:chmod(xs:anyURI($ttt), 'rwxrwsrwx')
            return $ttt
        }
        catch * {
            <error>+++ Error creating inclDir: {$err:code}: {$err:description} {$err:module} [at line {$err:line-number}, ref: {$stamp}]</error>
        }
        
    let $progress                 := update value $request/@progress with $utilprproc:PROGRESS-RUNTIME-20
    let $progress                 := update value $request/@progress-percentage with 22
    
    let $xslt                     := concat('xmldb:exist://', $setlib:strDecorCore, '/DECOR-templatefragment2schematron.xsl')

    (: the following assignment serves for the fn:transform use TEST :)
    let $serialization-options    := map{
                                        "method": "xml",
                                        "media-type": "text/xml",
                                        "omit-xml-declaration": true(),
                                        "indent": false()
                                    }
    (: this following assignment serves for the transform:transform use :)
    let $serialization-options    := 'method=xml media-type=text/xml omit-xml-declaration=yes indent=no'
    
    let $transform                :=
        try {
            let $ttt              := if ($targetDir instance of element()) then () 
                else transform:transform($compiledDecor, xs:anyURI($xslt), $publication-parameters, (), $serialization-options)
                (: prep for using fn:transform 
                    fn:transform(map{
                        "source-node": $compiledDecor,
                        "stylesheet-location": $xslt,
                        "stylesheet-params": $publication-parameters,
                        "serialization-params": $serialization-options,
                        "enable-messages": true()
                    })?output
                :)
            return 
                if (empty($ttt)) then <error>+++ Transformation to schematron failed: empty result</error> else $ttt
        }
        catch * {
            <error>+++ Transformation to schematron failed: {$err:code}: {$err:description} {$err:module} [at line {$err:line-number}, ref: {$stamp}]</error>
        }
    (: the conversion process possibly write a last survivor message on error, catch it :)
    let $last-survivor-message    :=
        if ($targetDir instance of element()) then () else if (doc-available($schDir || '/last-survivor-message.xml')) then doc($schDir || '/last-survivor-message.xml') else <empty/>
        
    let $SCHtranserror            := count($transform/descendant-or-self::error) gt 0
    
    let $progress                 := update value $request/@progress with $utilprproc:PROGRESS-RUNTIME-30
    let $progress                 := update value $request/@progress-percentage with 44
    
    let $zipfile                  := if ($SCHtranserror) then () else compression:zip(xs:anyURI($schDir), true(), $schDir)
    
    let $progress                 := update value $request/@progress with $utilprproc:PROGRESS-RUNTIME-40
    let $progress                 := update value $request/@progress-percentage with 55

    (: create ISO schematron conversion to XSL :)
    let $isoschematrons           := $setlib:strUtilISOSCH2SVRL
    let $path2schematroninclude   := xs:anyURI(concat('xmldb:exist://', $isoschematrons, "/iso_dsdl_include.xsl"))
    let $path2schematronabstract  := xs:anyURI(concat('xmldb:exist://', $isoschematrons, "/iso_abstract_expand.xsl"))
    let $path2schematronxsl       := xs:anyURI(concat('xmldb:exist://', $isoschematrons, "/iso_svrl_for_xslt2.xsl"))
    let $isosch-xsltparams        :=
        <parameters>
            <param name="allow-foreign" value="true"/>
            <param name="generate-fired-rule" value="true"/>
            <param name="generate-paths" value="true"/>
            <param name="diagnose" value="yes"/>
            <param name="exist:stop-on-error" value="yes"/>
        </parameters>
    
    (: store the work-around wrapper XSL here to be picked up later by validator in validate-single-instance :)
    let $xslwrap                  :=
        <xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:xs="http://www.w3.org/2001/XMLSchema" version="2.0">
            <xsl:include href="{$path2schematroninclude}"/>
        </xsl:stylesheet>
    let $xslstore                 := 
        try { 
            let $ttt    := if (empty($schDir)) then () else xmldb:store($schDir, 'sch2xsl.xsl', $xslwrap)
            let $tt     := if (empty($schDir)) then () else sm:chmod(xs:anyURI($ttt), 'rw-rw----')
            return $ttt
        } 
        catch * {
            <error>+++ Saving sch2xsl.xsl in the schematron dir failed: {$err:code}: {$err:description} {$err:module} [at line {$err:line-number}]</error>
        }
    
    let $dir :=
        if (empty($schDir)) then () else (
            <dir>
            {
                for $child in xmldb:get-child-resources($schDir)
                let $path := concat($schDir, '/', $child)
                let $title := doc($path)/*:schema/*:title/text()
                return
                    if (string-length($title) = 0)
                    then ()
                    else <resource name="{$child}" path="{$path}" title="{$title}" ref="{util:uuid()}"/>
            }
            </dir>
        )

    (: the following assignment serves for the fn:transform use TEST :)
    let $isosch-serialization-options := map{
            "method": "xml",
            "media-type": "text/xml",
            "omit-xml-declaration": false(),
            "indent": false()
        }
    (: this following assignment serves for the transform:transform use :)
    let $isosch-serialization-options := 'method=xml media-type=text/xml omit-xml-declaration=no indent=no'

    let $resourcecount  := count($dir/resource)
    let $babystepsrange := 88 - 55 (: round((100 div 9) * 8) - round((100 div 9) * 5) :)
    (: watch and shout out: $resourcecount can be ZERO which means no schematron generated at all KH 2025-11-21 :)
    let $babystep       := if ($resourcecount > 0) then $babystepsrange div $resourcecount else 0
    let $log            := if ($resourcecount = 0) then util:log('WARN', 'scheduled-tasks: warning +++ the schematron directory at ' || $schDir || ' seems to not contain any generated schematrons. Please check!') else ()
    let $schxsl         :=
        for $input at $rposition in $dir/resource
        let $input-coll           := string-join(tokenize($input/@path,'/')[not(position()=last())],'/')
        let $input-res            := replace(tokenize($input/@path,'/')[last()],'.sch$','.xsl')
        let $progress             := update value $request/@progress with $utilprproc:PROGRESS-RUNTIME-40 || ' (' || $rposition || '/' || $resourcecount || ')'

        (:
            the original type of pipe statement we used:
            let $xsl                    :=
               $grammar => transform:transform(doc($sch-include), $parameters) => 
                           transform:transform(doc($sch-expand), $parameters) => 
                           transform:transform(doc($sch-compile), $parameters)
            is unbelievable elegant but for large transforms this can cause java heap space conditions
            KH 20240910 split that into three transforms all based on one variable, thus transform to var and then use that as input for next step
        :)
        let $transform            := 
            try {
                let $x := transform:transform(doc($input/@path), doc(xs:anyURI(concat("xmldb:exist://", $input-coll, "/sch2xsl.xsl"))), $isosch-xsltparams, (), $isosch-serialization-options)
                let $x := transform:transform($x, $path2schematronabstract, $isosch-xsltparams)
                return transform:transform($x, $path2schematronxsl, $isosch-xsltparams)
                (: prep for using fn:transform 
                let $x := fn:transform(map{
                    "source-node": doc($input/@path),
                    "stylesheet-node": doc(xs:anyURI(concat("xmldb:exist://", $input-coll, "/sch2xsl.xsl"))),
                    "stylesheet-params": $isosch-xsltparams,
                    "serialization-params": $isosch-serialization-options,
                    "enable-messages": true()
                    })?output
                let $x := fn:transform(map{
                    "source-node": $x,
                    "stylesheet-node": doc($path2schematronabstract),
                    "stylesheet-params": $isosch-xsltparams,
                    "enable-messages": true()
                    })?output
                return fn:transform(map{
                    "source-node": $x,
                    "stylesheet-node": doc($path2schematronxsl),
                    "stylesheet-params": $isosch-xsltparams,
                    "enable-messages": true()
                    })?output
                :)
            } catch * {
                <error>+++ ISO schematron to SVRL (xsl) conversion failed: {$err:code}: {$err:description}</error>
            }
        
        let $progress             := update value $request/@progress-percentage with fn:round( 55 + ($rposition * $babystep), 2 )

        let $store                := 
            if ($transform instance of element(error)) then () else (
                let $store  := xmldb:store($input-coll, $input-res, $transform)
                let $tt     := sm:chmod(xs:anyURI($store), 'rw-rw----')
                return $store
            )
        return
            if ($transform instance of element(error))
            then <transform status="failed">{$transform}</transform>
            else <transform coll="{$input-coll}" xsl="{$input-res}" path="{$input/@path}"/>
    
    let $progress                 := update value $request/@progress with $utilprproc:PROGRESS-RUNTIME-50
    let $progress                 := update value $request/@progress-percentage with 90
    
    let $errortxt := 
        normalize-space(
            string-join((
                $targetDir[. instance of element(error)], 
                $schDir[. instance of element(error)], 
                $inclDir[. instance of element(error)], 
                $transform[. instance of element(error)], 
                $xslstore[. instance of element(error)]
            ), ' ')
        )
    (: add here $schxsl[transform/* instance of element(error)] to errortxt? :)

    let $durationT := (util:system-time() - $startT) div xs:dayTimeDuration("PT0.001S")
    
    let $res                      :=
        <compilation>
            <compiled>
            {
                $request/(@* except (@uuid|@status|@filterlabel|@transactions|@error|@lastsurvivormessage|@busy|@progress|@progress-percentage))
                ,
                attribute elapsed { $durationT }
                ,
                attribute uuid { util:uuid() }
                ,
                attribute status {if ($SCHtranserror) then 'failed' else 'active'}
                ,
                if ($filters) then 
                    attribute filterlabel {($filters/@label, $filters/@id)[1]} |
                    attribute transactions {$filters/transaction/concat(@ref, '--', @flexibility)}
                else (),
                if (string-length($errortxt) = 0) then () else attribute {'error'} {$errortxt},
                if (string-length($last-survivor-message) = 0) then () else attribute {'lastsurvivormessage'} {$last-survivor-message},
                $dir,
                if (empty($zipfile)) then () else <zip>{$zipfile}</zip>
            }
            </compiled>
            {
                $filters
            }
            <input>
            {
                $compiledDecor
            }
            </input>
            {
                $schxsl
            }
        </compilation>
    
    let $result         := if ($targetDir instance of element()) then () else xmldb:store($targetDir, concat($projectPrefix, $stamp, '.xml'), $res)
    let $tt             := if ($targetDir instance of element()) then () else sm:chmod(xs:anyURI($result), 'rw-rw-r--')
    
    let $haserrors      := string-length(normalize-space(string-join(($errortxt, $last-survivor-message), ''))) > 0

    let $busy-state     := 
        if ($haserrors) then (
            update value $request/@busy with 'error', 
            update value $request/@progress with $errortxt,
            if (string-length($last-survivor-message) > 0) then
                if (not($request/@lastsurvivormessage))
                then update insert attribute lastsurvivormessage {$last-survivor-message} into $request else ()
            else (),
            update value $request/@progress-percentage with 100
        ) else ()
    return
        if ($targetDir instance of element()) then () else doc($result)/compilation
};

declare %private function utilprproc:createAndFillVersionDir($request as element(publication-request), $decor as element(decor), $threadId as xs:string, $logSignature as xs:string) {

   let $projectPrefix          := $request/@for[not(. = '*')]
   let $development            := $request/@development = 'true'
   let $timeStamp              := if ($development) then 'development' else $request/@on
   let $version                := translate($timeStamp, '-:', '')

   let $first-message          := if ($development) then $utilprproc:PROGRESS-PUBLICATION-11 else $utilprproc:PROGRESS-PUBLICATION-10
    let $progress               := if ($request/@progress) then update value $request/@progress with $first-message else update insert attribute progress {$first-message} into $request
    
    let $progress               := round((100 div 7) * 1)
    let $progress               := if ($request/@progress-percentage) then update value $request/@progress-percentage with $progress else update insert attribute progress-percentage {$progress} into $request
    
    let $releaseFolder          := replace($projectPrefix, '-$', '')
    let $versionCol             := 'version-' || translate($timeStamp, '-:', '')
    
    let $versionDir             :=
        try {
            (: create decor/releases/[prefix] :)
            let $projectRelease := xmldb:create-collection($setlib:strDecorVersion, $releaseFolder)
            let $ttp            := sm:chmod(xs:anyURI($projectRelease), 'rwxrwsr-x')
            (: for development='true' we want a clean folder :)
            let $removeDev      := if ($development and xmldb:collection-available($projectRelease || '/' || $versionCol)) then
                    xmldb:remove($projectRelease || '/' || $versionCol)
                else ()
            (: create decor/releases/[prefix]/version-[version date or 'development'] :)
            let $thisRelease    := xmldb:create-collection($projectRelease, $versionCol)
            let $ttp            := sm:chmod(xs:anyURI($thisRelease), 'rwxrwsr-x')
            return $thisRelease
        }
        catch * {
            let $message        := 'Create collection / set permissions failed ' || $releaseFolder || '/' || $versionCol || ': ' || $err:code || ' - ' || $err:description
            let $log            := utillib:log-scheduler-event('error', $threadId, $logSignature, $message)
            return error($errors:SERVER_ERROR, $message)
        }
        
    (: Copy all child collections from project collection, logos/resources/blobs and potential others :)
    let $result                 := xmldb:get-child-collections(util:collection-name($decor)) ! xmldb:copy-collection(util:collection-name($decor) || '/' || ., $versionDir)
    
    (: store original decor file :)
    let $resourceName           := $projectPrefix || $version || '-decor.xml' 
    let $result                 := xmldb:store($versionDir, $resourceName, $decor)
    
    (: copy any communities :)
    let $result                 := 
        for $community in $setlib:colDecorData//community[@projectId=$decor/project/@id]
        let $resourceName          := 'community-' || $community/@name/string() || '-' || $version || '.xml'
        return xmldb:store($versionDir, $resourceName, $community)        

    return $versionDir
};

declare %private function utilprproc:createCompilesInVersion($request as element(publication-request), $decor as element(decor), $filters as element(filters)?, $versionDir as xs:string) as element()* {

    let $progress               := update value $request/@progress with $utilprproc:PROGRESS-PUBLICATION-20
    let $progress               := update value $request/@progress-percentage with round((100 div 7) * 2)
    let $projectPrefix          := $request/@for[not(. = '*')]
    let $testFilters            := $request/@testfilters = 'true'
    let $runtimeOnly            := $request/@runtimeonly = 'true'
    let $forceCompile           := $request/@forcecompile = 'true'
    let $compile-language       := $request/@language
    let $development            := $request/@development = 'true'
    let $timeStamp              := if ($development) then 'development' else $request/@on
    
    let $languages              := distinct-values((tokenize($compile-language, "\s+"), '*'))
    let $version                := translate($timeStamp, '-:', '')

    (: first produce the 'all languages' compilation. then for every requested language:
        - use an xslt to create a single language version out of the 'all languages' result store that
        - merge xpaths into fullDatasetTree and store transactions.xml :)
    
    let $progress               := update value $request/@progress with 'Compiling language [1/' || count($languages) || ']: all ...'
    
    (: if $compiledProject is empty then something went wrong (e.g. no connection to repositories possible to resolve references) and simply give up with an error, otherwise continue to save the artifacts :)
    let $compiledResourceName   := $projectPrefix || $version || '-all-decor-compiled.xml'
    let $compiledDecor          := if ($testFilters) then $filters else complib:compileDecor($decor, '*', $timeStamp, $filters, $runtimeOnly)
    let $storedAllLanguages     := doc(xmldb:store($versionDir, $compiledResourceName, $compiledDecor))/decor
    
    let $xsl                    := utilprproc:getDecorIntoSingleLanguageStylesheet()
    
    let $compiledProjects       := 
        for $language at $i in $languages[not(. = '*')]
        
        let $progress           := update value $request/@progress with 'Compiling language [' || $i + 1 || '/' || count($languages) || ']: ' || $language || ' ...'
        
        (: if $compiledProject is empty then something went wrong (e.g. no connection to repositories possible to resolve references) and simply give up with an error, otherwise continue to save the artifacts :)
        let $compiledResourceName   := $projectPrefix || $version || '-' || $language || '-decor-compiled.xml'
        let $xsltParameters     :=
            <parameters>
                <param name="language" value="{$language}"/>
                <param name="defaultLanguage" value="{$decor/project/@defaultLanguage}"/>
            </parameters>
        
        order by $language
        return doc(xmldb:store($versionDir, $compiledResourceName, transform:transform($storedAllLanguages, $xsl, $xsltParameters)))/decor
    
    return $storedAllLanguages | $compiledProjects
};

declare %private function utilprproc:addDevelopmentPropsToCompiles($compiledProjects as element()*, $versionOrRelease as element()) {

    for $c in $compiledProjects
        (: for development releases the @versionLabel will normally be empty. this populates the label provided by $data, if any :)
        let $storeVersionLabel      :=
            if ($versionOrRelease/@versionLabel[not(. = '')]) then 
                if ($c/@versionLabel[not(. = '')]) then () 
                else if ($c/@versionLabel) then 
                    update value $c/@versionLabel with $versionOrRelease/@versionLabel
                else update insert $versionOrRelease/@versionLabel into $c
            else ()
        (: for development releases the $versionOrRelease is not inserted into the live project and thus not compiled either. add it here as if it was always there :)
        let $storeVersionOrRelease  :=
                if ($c/project[release | version]) then 
                    update insert $versionOrRelease preceding $c/project/(release | version)[1]
                else update insert $versionOrRelease into $c/project
        return ()
};

declare %private function utilprproc:storeCommmunitiesInVersion($request as element(publication-request), $compiledProjects as element()*, $decor as element(decor), $versionDir as xs:string) {

    let $progress               := update value $request/@progress with $utilprproc:PROGRESS-PUBLICATION-30
    let $progress               := update value $request/@progress-percentage with round((100 div 7) * 3)

    let $projectPrefix          := $request/@for[not(. = '*')]
    let $development            := $request/@development = 'true'
    let $timeStamp              := if ($development) then 'development' else $request/@on
    let $version                := translate($timeStamp, '-:', '')
    
    (: copy any foreign communities compiled in during compilation by utillib:getFullDatasetTree() :)
    let $communityProjectMap    := 
        map:merge(
            for $pfx in $compiledProjects//dataset/@prefix[not(. = $projectPrefix)]
            let $commPrefix     := $pfx
            group by $commPrefix
            return (
                let $commDecor  := utillib:getDecorByPrefix($commPrefix[1])
                return if ($commDecor) then map:entry($commDecor/project/@id, $commPrefix) else ()
            )
        )
    let $commProjectIds         := map:keys($communityProjectMap)
    
    return 
        for $community in $setlib:colDecorData//community[@projectId = $commProjectIds]
        let $commPrefix         := map:get($communityProjectMap, $community/@projectId)
        let $resourceName       := 'community-' || $commPrefix || $community/@name/string() || '-' || $version || '.xml'
        let $content            := 
            element {name($community)} 
            {
                $community/(@* except @ident), 
                attribute ident {$commPrefix}, 
                $community/node()
            }
        return xmldb:store($versionDir, $resourceName, $content)               
};

declare %private function utilprproc:storeXpathInVersion($request as element(publication-request), $compiledProject as element(), $versionDir as xs:string) {
    
    let $progress               := update value $request/@progress with $utilprproc:PROGRESS-PUBLICATION-40
    let $progress               := update value $request/@progress-percentage with round((100 div 7) * 4)
    
    let $projectPrefix          := $request/@for[not(. = '*')]
    let $development            := $request/@development = 'true'
    let $timeStamp              := if ($development) then 'development' else $request/@on
    
    (: this is where the [prefix]xpaths.xml will be :)
    let $resourcesDir            := xmldb:create-collection($versionDir, 'resources')
    (: store Xpaths in decor/releases/{projectPrefix}/version-{timestamp}/resources :)

    let $cpreprefcount          := count($compiledProject//representingTemplate[@ref][concept])
    let $resourceName           := $projectPrefix || 'xpaths.xml'
    let $content                := 
        <xpaths status="draft" version="{$timeStamp}" generated="{current-dateTime()}">
        {
            (: can only calculate meaningful paths if there are dataset concepts tied to them :)
            if ($compiledProject[datasets//concept][rules/templateAssociation/concept]) then (
                for $representingTemplate at $pos in $compiledProject//representingTemplate[@ref][concept]
                let $tr     := $representingTemplate/ancestor::transaction[1]
                let $trid   := $tr/@id
                let $tred   := $tr/@effectiveDate
                (: let $logevent := util:log("INFO", current-dateTime() || ' XPATH TR ' || $trid || ' ' || $tred || ' ' || $pos || '/' || $cpreprefcount) :)
                (: add additional progress information for the impatient :)
                let $progress := update value $request/@progress with ('Converting schematron to svrl ... [' || $pos || '/' || $cpreprefcount || ']')
                return utillibx:getXpaths($compiledProject, $representingTemplate)
            ) else ()
        }
        </xpaths>
    
    return doc(xmldb:store($resourcesDir, $resourceName, $content))
};

declare %private function utilprproc:storeTransactionsInVersion($request as element(publication-request), $decor as element(decor), $compiledProjects as element()*, $storeXpaths as node()?, $versionDir as xs:string) {

    let $progress               := update value $request/@progress with $utilprproc:PROGRESS-PUBLICATION-50
    let $progress               := update value $request/@progress-percentage with round((100 div 7) * 5)
    
    let $projectPrefix          := $request/@for[not(. = '*')]
    let $development            := $request/@development = 'true'
    let $timeStamp              := if ($development) then 'development' else $request/@on
    
    let $version                := translate($timeStamp, '-:', '')
    
    (: store transactions in decor/releases/{projectPrefix}/version-{timestamp}/{projectPrefix}-{timestamp}-{$language}-transactions.xml :)
    let $compiledProjectsCount  := count($compiledProjects)
    
    return
        for $compiledProject at $ppos in $compiledProjects
        let $language           := $compiledProject/@language
        let $filelang           := if ($language = '*') then ('all') else ($language)
        let $resourceName       := $projectPrefix || $version || '-' || $filelang || '-transactions.xml'
        let $compiledTransactionCount   := count($compiledProject//transaction[representingTemplate[@sourceDataset]])
        let $content            :=
            <transactionDatasets projectId="{$decor/project/@id}" prefix="{$projectPrefix}" versionDate="{$timeStamp}">
                {
                    $compiledProject/@versionLabel[not(. = '')],
                    $compiledProject/@language[not(. = '')]
                    ,
                    (:compilation handles filtering so it would contain exactly those ids we need:)
                    for $compiledTransaction at $tpos in $compiledProject//transaction[representingTemplate[@sourceDataset]]
                    let $progressdesc   := 
                        $utilprproc:PROGRESS-PUBLICATION-50 || ' [project ' || $ppos || '/' || $compiledProjectsCount ||
                        ' - transaction ' || $tpos || '/' || $compiledTransactionCount || ']'
                    let $progress       := update value $request/@progress with $progressdesc
                    let $transaction    := utillib:getTransaction($compiledTransaction/@id, $compiledTransaction/@effectiveDate)
                    return utillib:getFullDatasetTree($transaction, (), (), $language, $storeXpaths, true(), ())
                }
                </transactionDatasets>
        
        return xmldb:store($versionDir, $resourceName, $content)
};

(: store publication request - if given - for further processing by ADRAM :)
declare %private function utilprproc:storePublicationRequestInVersion($request as element(publication-request), $decor as element(decor), $filters as element(filters)?, $versionDir as xs:string) {
    
    let $progress               := update value $request/@progress with $utilprproc:PROGRESS-PUBLICATION-60
    let $progress               := update value $request/@progress-percentage with round((100 div 7) * 6)
    
    let $projectPrefix          := $request/@for[not(. = '*')]
    let $versionOrRelease       := $request/version | $request/release
    let $publication-parameters := $request/decor-parameters
    let $compile-language       := $request/@language
    let $timeStamp              := $request/@on
    let $publishIG              := $request/@publishImplementationGuide = 'true'
    let $implementationguide    := $request/implementationguide

    (: create publication request :)
    let $resourceName           := $projectPrefix || replace($timeStamp, '\D', '') || '-publication-request.xml'
    let $content                := 
        <publication 
            projectId="{$decor/project/@id}" prefix="{$projectPrefix}" versionDate="{$timeStamp}" versionSignature="{translate($timeStamp, '-:', '')}" 
            reference="{$decor/project/reference/@url}" compile-language="{$compile-language}" deeplinkprefix="{utillib:getServerURLArt()}" publishImplementationGuide="{$publishIG}">
        {
            $versionOrRelease,
            $publication-parameters,
            $implementationguide,
            $filters
        }
            <request on="{$timeStamp}" status="OK"/>
        </publication>

    return xmldb:store($versionDir, $resourceName, $content) 
};

declare %private function utilprproc:storeImplementationGuideInVersion($request as element(publication-request), $versionDir as xs:string) {
    
    let $projectPrefix          := $request/@for[not(. = '*')]
    let $development            := $request/@development = 'true'
    let $timeStamp              := if ($development) then 'development' else $request/@on
    let $publishIG              := $request/@publishImplementationGuide = 'true'
    let $implementationguide    := $request/implementationguide
    
    let $version                := translate($timeStamp, '-:', '')
    
    (: get the implementation guide 2be used if a IG publication is requested :)
    let $storedImplementationGuide  :=
        if (empty($implementationguide)) then () else
        utilig:getImplementationGuide((), $implementationguide/@ref, $implementationguide/@flexibility)

     (: if an implementationguide first draft is requested, add it :)
     let $stamp                 := util:uuid()
     let $now                   := substring(xs:string(current-dateTime()), 1, 19)
     let $resourceName          := $projectPrefix || $version || '-implementationguide.xml'
     let $content               :=
        if (empty($storedImplementationGuide) and $publishIG) then
            (: submit a default IG for publication if requested :)
            <implementationGuide 
                id="{$stamp}"
                name="{$projectPrefix || '-ig-' || $stamp}" 
                displayName="{('ART-DECOR Implementation Guide skeletton ' || replace($now, '\D', ''))}"
                effectiveDate="{$now}" 
                statusCode="draft">
                <definition>
                    <resource/>
                    <page title="Index Page">
                        <content language="en-US">Index Page</content>
                    </page>
                </definition>
            </implementationGuide>
        (: IG as content (or null if not found which is an error) :)
        else $storedImplementationGuide  
     
     return
        if (empty($content)) then () else xmldb:store($versionDir, $resourceName, $content)
};

declare %private function utilprproc:handOverToADRAM($request as element(publication-request)) {
    
    let $projectPrefix          := $request/@for[not(. = '*')]
    let $versionOrRelease       := $request/version | $request/release
    let $compile-language       := $request/@language
    let $development            := $request/@development = 'true'
    let $timeStamp              := if ($development) then 'development' else $request/@on
    let $implementationguide    := $request/implementationguide
    (: never do pub requests for development releases :)
    let $publication-request    := if ($development) then false() else $request/@publication-request = 'true'
    
     (: prepare already an ADRAM request in case needed later, some variables are no longer accessible when deleting request phase 1 file :)
     let $stamp                 := util:uuid()
     let $now                   := substring(xs:string(current-dateTime()), 1, 19)
     let $adramfile             := $projectPrefix || replace($now, '\D', '') || '.xml'
     let $adram-request         :=  
        <publication-request adram="true" uuid="{$stamp}" for="{$projectPrefix}" on="{$timeStamp}" as="{$stamp}" by="{$versionOrRelease/@by}" 
            language="{$compile-language}" publicationrequests="1"/>
        
     (: first delete the first phase publication request if finished :)
     let $progress              := 
        if ($request/@busy = 'true' or $implementationguide) then (
            update value $request/@progress with $utilprproc:PROGRESS-PUBLICATION-70,
            update value $request/@progress-percentage with 100,
            try {
                let $delete     := xmldb:remove(util:collection-name($request), util:document-name($request))
                return true()
            } catch * {
                false()
            }
        ) else false()
    
    (: if requested and previous request phase completed: create a new scheduled task for ADRAM where the adram flag is set to signal ADRAM to continue :)
    return
        if ($publication-request and $progress and not($implementationguide)) then (
            let $write          := xmldb:store($setlib:strDecorScheduledTasks, $adramfile, $adram-request)
            let $tt             := sm:chmod(xs:anyURI($write), 'rw-rw----')
            return ()
        ) else ()

};

(:~ Stylesheet for converting multilinugal decor project into a single language decor project 
Input : (compiled) DECOR project with all languages (*)
Output: same as input but iwth just a single language per element type qualified with @language
  
Parameter language should contain the language signifier - eg nl-NL - that if available should be kept. Default value is the project default language
Parameter defaultLanguage should contain the language signifier - eg en-US - that if available should be kept in case no value is present for the requested language. Default value is the project default language

If there is no data both for language and defaultLanguage, defaults to the first available, if any

Example 1 for language nl-NL and defaultLanguage en-US

<desc language="nl-NL">Patiënt</desc>  - this is kept (language present)
<desc language="en-US">Patient</desc>  - this is skipped

Example 2 for language nl-NL and defaultLanguage en-US

<desc language="it-IT">Paziente</desc>
<desc language="en-US">Patient</desc>  - this is kept (language not present, use defaultLanguage)

Example 3 for language nl-NL and defaultLanguage en-US

<desc language="it-IT">Paziente</desc> - this is kept (language not present, defaultLanguage not present, take the first of the set)
<desc language="de-DE">Patient</desc>

Example 4 for language nl-NL and defaultLanguage en-US

[no desc]                              - no output
-->
:)
declare %private function utilprproc:getDecorIntoSingleLanguageStylesheet() as element(xsl:stylesheet) {

    <xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:math="http://www.w3.org/2005/xpath-functions/math" exclude-result-prefixes="xs math" version="2.0">
      
      <!--<xsl:output indent="yes"/>-->
      <xsl:param name="language" select="(//project/@defaultLanguage)[1]" as="xs:string"/>
      <xsl:param name="defaultLanguage" select="(//project/@defaultLanguage)[1]" as="xs:string"/>
      
      <xsl:template match="decor/@language" priority="+1">
        <xsl:attribute name="language" select="$language"/>
      </xsl:template>
      
      <xsl:template match="project//*[@language] | dataset//*[@language]">
        <xsl:variable name="nodes" select="../*[name() = current()/name()]"/>
        
        <xsl:choose>
          <!-- when comment, just copy -->
          <xsl:when test="self::comment">
            <xsl:copy-of select="."/>
          </xsl:when>
          <!-- only do something upon first encounter of a given node type -->
          <xsl:when test="empty(preceding-sibling::*[name() = current()/name()])">
            <xsl:apply-templates select="($nodes[@language = $language], $nodes[@language = $defaultLanguage], $nodes)[1]" mode="filter"/>
          </xsl:when>
        </xsl:choose>
      </xsl:template>
      
      <xsl:template match="@* | node()" mode="#all">
        <xsl:copy>
          <xsl:apply-templates select="@* | node()"/>
        </xsl:copy>
      </xsl:template>
    </xsl:stylesheet>
};

declare %private function utilprproc:startCheckRequest($request as element(projectcheck-request), $decor as element(decor), $filters as element(filters)*) {
    
    let $testFilters            := $request/@testfilters = 'true'
    let $runtimeOnly            := $request/@runtimeonly = 'true'
    let $forceCompile           := $request/@forcecompile = 'true'
    let $doCompile              := $request/@compile = 'true'

    let $first-message       :=
        if ($doCompile) then $utilprproc:PROGRESS-PROJECTCHECK-10-a else $utilprproc:PROGRESS-PROJECTCHECK-10-b
    
    let $progress               := 
        if ($request/@progress) then update value $request/@progress with $first-message else update insert attribute progress {$first-message} into $request
    let $progress               := 
        if ($request/@progress-percentage) then update value $request/@progress-percentage with 20 else update insert attribute progress-percentage {20} into $request
    
    (: check if a compiled result was saved earlier, or create it :)
    return 
        if ($doCompile) then if ($testFilters) then $filters else complib:getCompiledResults($decor, current-dateTime(), (), $filters, $runtimeOnly, $forceCompile) else $decor
    
};

declare %private function utilprproc:createProjectSchematron($request as element(projectcheck-request), $projectPrefix as xs:string, $strDecorDevelopment as xs:string?) {

        let $progress               := update value $request/@progress with $utilprproc:PROGRESS-PROJECTCHECK-20
        let $progress               := update value $request/@progress-percentage with 40 

        (: Projectschematron are: 
        - checks in DECOR-optional-checks.sch which are turned on in project/@optionalChecks (for reusable checks which can be useful to multiple projects)
        - a project-specific file [prefix]-checks.sch in decor/checks (for checks which are specific to just one project - schematron must be uploaded by eXist admin)
        :)
        
        let $projectChecks          := collection($strDecorDevelopment)//@optionalChecks[1]
        
        let $optionalCheckFile      := $setlib:strDecorCore || '/DECOR-optional-checks.sch'
        let $optionalChecks         := if (doc-available($optionalCheckFile)) then doc($optionalCheckFile)/sch:schema else ()
        let $projectSchFile         := $strDecorDevelopment || $projectPrefix || 'checks.sch'
        let $projectSch             := if (doc-available($projectSchFile)) then doc($projectSchFile)/sch:schema else ()
        return
            if ($projectChecks and $optionalChecks) then
                <sch:schema queryBinding="xslt2" xmlns:sch="http://purl.oclc.org/dsdl/schematron">
                    <sch:ns uri="http://purl.oclc.org/dsdl/schematron" prefix="sch"/>
                {
                    for $check in tokenize($projectChecks, '\s+')
                    return $optionalChecks//sch:pattern[@id = $check]
                }
                {
                    for $pattern in $projectSch//sch:pattern
                    return $pattern
                }
                </sch:schema>
            else ()
};

declare %private function utilprproc:storeProjectCheckReport($request as element(projectcheck-request), $decor as element(decor), $filters as element(filters)*, $compiledDecor as element(decor), $strDecorDevelopment as xs:string?, $decorSchResult as node()?, $projectSchResult as node()?) {
    
    let $projectPrefix          := $decor/project/@prefix

    let $progress               := update value $request/@progress-percentage with 80
    let $progress               := update value $request/@progress with $utilprproc:PROGRESS-PROJECTCHECK-40
    
    let $lastChecked            := current-dateTime()
    let $lastModified           := xmldb:last-modified(util:collection-name($decor/project), util:document-name($decor/project))
    let $checked                := true()
    
    let $report                 := 
        <report lastChecked="{$lastChecked}" lastModified="{$lastModified}" checked="{$checked}">
        {
            attribute compiled {exists($compiledDecor/@versionDate)},
            if (complib:isCompilationFilterActive($filters)) then (
                attribute filterid {($filters/@id)[1]},
                attribute filterlabel {($filters/@label, $filters/@id)[1]} 
            )
            else ()
        }
            <schema>
            {
                (: validate against DECOR schema :)
                validation:jaxv-report($decor, $setlib:docDecorSchema)
            }
            </schema>
            <schematron>
            {
                (: validate against DECOR schematron :)
                if ($decorSchResult) then utilprproc:svrl2report($decorSchResult) else ()
            }
            </schematron>
        {
            if ($projectSchResult) then <projectSchematron>{utilprproc:svrl2report($projectSchResult)}</projectSchematron> else ()
        }
        {
            if ($projectPrefix = 'peri20-') then (
                <checkWarning>Compiled checking and project schematron disabled for performance reasons for project {data($projectPrefix)} '{data($decor/project/name[1])}'</checkWarning>
            ) else ()
        }
        </report>
    
    (: store the result in cache checks :)
    let $checkrpt               := $projectPrefix || 'decorcheck-report.xml'

    let $coll                   := xmldb:create-collection($setlib:strDecorVersion, replace(substring-after($strDecorDevelopment, $setlib:strDecorVersion), '^/+', ''))
    let $delete                 := try { xmldb:remove($strDecorDevelopment, $checkrpt) } catch * {()}
    let $save                   := xmldb:store($strDecorDevelopment, $checkrpt, $report)
    let $tt                     := try { sm:chmod(xs:anyURI($save), 'rw-rw----') } catch * {()}
    
    return ()
};
declare %private function utilprproc:svrl2report($resulttransform)  as element(report) {
    
    <report>
        <status rulescnt="{count($resulttransform//svrl:failed-assert | $resulttransform/svrl:successful-report)}">
        {
            if ($resulttransform/svrl:failed-assert[empty(@role)] | $resulttransform/svrl:successful-report[empty(@role)] |
                $resulttransform/svrl:failed-assert[@role = 'error'] | $resulttransform/svrl:successful-report[@role = 'error'])
            then 'invalid'
            else
            if ($resulttransform/svrl:failed-assert[@role = 'warning'] | $resulttransform/svrl:successful-report[@role = 'warning'] |
                $resulttransform/svrl:failed-assert[@role = 'warn'] | $resulttransform/svrl:successful-report[@role = 'warn'])
            then 'warning'
            else
            if ($resulttransform/svrl:failed-assert[@role = 'info'] | $resulttransform/svrl:successful-report[@role = 'info'])
            then 'info'
            else 'valid'
        }
        </status>
        <message>
        {
            (:
            <svrl:failed-assert location="/Q{}decor[1]/Q{}datasets[1]/Q{}dataset[1]/Q{}concept[1]/Q{}concept[3]" role="info" test="not($isInTransactionWithConnectedTemplate and $allTemplates) or $isInTemplate">
                <svrl:text>INFO: concept (type='group') is used in at least one transaction connected to a template, but does not have a templateAssociation. | Location &lt;concept id="2.16.840.1.113883.3.1937.99.62.3.2.18" effectiveDate="2011-01-28T00:00:00" name="Gegevens gewichtstoename"/&gt;</svrl:text>
            </svrl:failed-assert>
            :)
        
            for $node in $resulttransform/svrl:failed-assert | $resulttransform/svrl:successful-report
            return
                element {local-name($node)} {
                    $node/@*,
                    for $subnode in $node/*
                    return
                        element {local-name($subnode)} {$subnode/@*, $subnode/node()}
                }
        }
        </message>
    </report>
};


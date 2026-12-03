xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)

module namespace utilpr             = "http://art-decor.org/ns/api/util-project";

import module namespace errors      = "http://e-editiones.org/roaster/errors";

import module namespace utillib     = "http://art-decor.org/ns/api/util" at "util-lib.xqm";
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "settings-lib.xqm";
import module namespace decorlib    = "http://art-decor.org/ns/api/decor" at "decor-lib.xqm";
import module namespace utiluser    = "http://art-decor.org/ns/api/user" at "util-user-lib.xqm";

import module namespace utilgg      = "http://art-decor.org/ns/api/util-governancegroup" at "util-governancegroup-lib.xqm";

import module namespace ruleslib    = "http://art-decor.org/ns/api/rules" at "rules-lib.xqm";
import module namespace hist        = "http://art-decor.org/ns/api/history" at "history-lib.xqm";

import module namespace ada         = "http://art-decor.org/ns/ada-common" at "../../../ada/modules/ada-common.xqm";
import module namespace complib     = "http://art-decor.org/ns/api/compile" at "compile-lib.xqm";

declare namespace xmldb             = "http://exist-db.org/xquery/xmldb";
declare namespace json              = "http://www.json.org";
declare namespace http              = "http://expath.org/ns/http-client";
declare namespace sch               = "http://purl.oclc.org/dsdl/schematron";
declare namespace sm                = "http://exist-db.org/xquery/securitymanager";
declare namespace svrl              = "http://purl.oclc.org/dsdl/svrl";
declare namespace hl7               = "urn:hl7-org:v3";
declare namespace xsi               = "http://www.w3.org/2001/XMLSchema-instance";
declare namespace xsl               = "http://www.w3.org/1999/XSL/Transform";

(: set output size limit to 9M nodes (XML fragments), default is 1M nodes :)
declare option exist:output-size-limit "9000000";

(:~ All functions support their own override, but this is the fallback for the maximum number of results returned on a search :)
declare %private variable $utilpr:maxResults                             := 50;

declare %private variable $utilpr:PROJECT-COPYRIGHT-TYPE                 := utillib:getDecorTypes()/CopyrightType;
declare %private variable $utilpr:PROJECT-RESTURI-FOR                    := utillib:getDecorTypes()/DecorAndOtherObjectTypes;
declare %private variable $utilpr:PROJECT-RESTURI-FORMAT                 := utillib:getDecorTypes()/DecorAndOtherObjectFormats;
declare %private variable $utilpr:PROJECT-BBR-FORMAT                     := utillib:getDecorTypes()/BuildingBlockRepositoryFormat;
declare %private variable $utilpr:DECOR-OBJECT-TYPES                     := utillib:getDecorTypes()/DecorObjectType;
declare %private variable $utilpr:DESIGNATION-TYPES                      := utillib:getDecorTypes()/DesignationType;
declare %private variable $utilpr:LICENSE-TYPES                          := utillib:getDecorTypes()/LicenseTypes;

declare %private variable $utilpr:artServerURL                           := utillib:getServerURLArt();
declare %private variable $utilpr:decorServicesURL                       := utillib:getServerURLServices();
declare %private variable $utilpr:fhirServicesURL                        := utillib:getServerURLFhirServices();
declare %private variable $utilpr:serverLogo                             := utillib:getServerLogo();

declare %private variable $utilpr:decorServicesURLlower                  := lower-case($utilpr:decorServicesURL);
declare %private variable $utilpr:fhirServicesURLlower                   := lower-case($utilpr:fhirServicesURL);

(: https://developer.mozilla.org/en-US/docs/Web/Media/Formats/Image_types :)
declare %private variable $utilpr:acceptableMediaTypeMap                 :=
    map {
        "image/apng": "apng", 
        "image/avif": "avif", 
        "image/gif": "gif", 
        "image/jpeg": ["jpg", "jpeg", "jfif", "pjpeg", "pjp"], 
        "image/png": "png", 
        "image/svg+xml": "svg", 
        "image/webp": "webp"
    };

declare %private variable $utilpr:adacorexsldir                          := repo:get-root() || 'ada/core';
declare %private variable $utilpr:adacorexsls                            := ('ada2release.xsl', 'release2package.xsl', 'release2newxml.xsl', 'release2schema.xsl', 'release2xform.xsl');

(: For debug/test purpose. Boolean value that determines if a publication or compile request gives the fully processed filters or the DECOR compilation itself. Default is false :)
declare %private variable $utilpr:TESTFILTER                             := false();

(: =========================================================================================================================================== :)
(: ===============                                            PROJECT LOGIC                                                    =============== :)
(: =========================================================================================================================================== :)

(:~ Central logic for retrieving DECOR project list
    @param $bearer-token            - optional. provides authorization for the user. The token, if available, should be on the X-Auth-Token HTTP Header
    @param $searchTerms             - optional. Comma separated list of terms that results should match in project/name element. Results all if empty
    @param $projectPrefix           - optional. limits scope to this project only
    @param $repository              - optional. boolean. limits scope to projects marked as repository, or not
    @param $experimental            - optional. boolean. limits scope to projects marked as experimental, or not
    @param $author                  - optional. boolean. limits scope to projects where user is marked as author, or not
    @param $changeddate             - optional. optional. by project changed date. yyyy-mm-dd that may be prefixed with gt (greater than), lt (smaller than), ge (greater or equal than), le (smaller than)
    @param $sortorder               - optional. Sort order. Default is ascending. Only other option is descending.
    @return list with zero to many projects
    @since 2020-08-11
:)
declare function utilpr:getDecorProjectList($authmap as map(*)?, $searchTerms as xs:string*, $decors as element(decor)*, $repository as xs:boolean?, $experimental as xs:boolean?, $author as xs:boolean?, $changeddate as xs:string?, $sort as xs:string?, $sortorder as xs:string?) {
    
    let $userLanguage           := utiluser:getUserLanguage(string($authmap?name))
        
    let $termIsId               := count($searchTerms)=1 and $searchTerms[1] castable as xs:integer
    
    let $searchUpdate           := replace($changeddate, '^[a-z]{2}', '')
    let $searchUpcomp           := replace($changeddate, '^([a-z]{2}).*', '$1')
    
    let $check                  :=
        if (empty($changeddate)) then () else if ($searchUpdate castable as xs:date) then () else (
            error($errors:BAD_REQUEST, 'Parameter changeddate SHALL contain/be a valid date yyyy-mm-dd. Found: ' || $changeddate)
        )
        
    let $results                := 
        if ($termIsId) then $decors[project[ends-with(@id, ('.' || $searchTerms[1]))]]
        else (
            let $r              := 
                if (empty($searchTerms)) then $decors else (
                    let $luceneQuery    := utillib:getSimpleLuceneQuery($searchTerms)
                    let $luceneOptions  := utillib:getSimpleLuceneOptions()
                    return 
                        $decors[ft:query(project/name,$luceneQuery,$luceneOptions)]
                )
            let $r              := if (empty($repository))                then $r else if ($repository) then $decors[@repository = 'true'] else $decors[not(@repository = 'true')]
            let $r              := if (empty($experimental))              then $r else if ($experimental) then $decors[project[@experimental = 'true']] else $decors[not(project[@experimental = 'true'])]
            let $r              := 
                if (empty($authmap)) then $r[not(@private = 'true')] else (
                    for $decor in $r
                    let $private   := $decor/@private = 'true'
                    let $include   := 
                        if (empty($authmap)) then not($private) else 
                        if (not($private)) then true() else decorlib:isAuthorP($authmap, $decor)
                    return if ($include) then $decor else ()
                )
            let $r              := if (empty($changeddate)) then $r else (
                for $decor in $r
                let $modifiedDate   := xs:date(substring(string(xmldb:last-modified(util:collection-name($decor), util:document-name($decor))), 1, 10))
                return
                    switch ($searchUpcomp)
                    case 'gt' return if (xs:date($modifiedDate) gt xs:date($searchUpdate)) then $decor else ()
                    case 'ge' return if (xs:date($modifiedDate) ge xs:date($searchUpdate)) then $decor else ()
                    case 'lt' return if (xs:date($modifiedDate) lt xs:date($searchUpdate)) then $decor else ()
                    case 'le' return if (xs:date($modifiedDate) le xs:date($searchUpdate)) then $decor else ()
                    default return if (xs:date($modifiedDate) = xs:date($searchUpdate)) then $decor else ()
            )
            
            return $r
        )

    (: handle sorting. somehow reverse() does not do what I expect :)
    (:can sort on indexed db content -- faster:)
    return
        switch ($sort)
        case 'id' return 
            if ($sortorder = 'descending') then 
                for $r in $results/project
                order by replace(replace($r/@id, '\.', '.0000000000'), '.0*([0-9]{9,})', '.$1') descending 
                return utilpr:createProjectListItem($authmap, $r)
            else (
                for $r in $results/project
                order by replace(replace($r/@id, '\.', '.0000000000'), '.0*([0-9]{9,})', '.$1')
                return utilpr:createProjectListItem($authmap, $r)
            )
        default return 
            if ($sortorder = 'descending') then 
                for $r in $results/project
                let $defaultLanguage    := $r/@defaultLanguage
                order by ($r/name[@language = $userLanguage], $r/name[@language = $defaultLanguage], $r/name)[1] descending 
                return utilpr:createProjectListItem($authmap, $r)
            else (
                for $r in $results/project
                let $defaultLanguage    := $r/@defaultLanguage
                order by ($r/name[@language = $userLanguage], $r/name[@language = $defaultLanguage], $r/name)[1]
                return utilpr:createProjectListItem($authmap, $r)
            )
};

(:~ Central logic for retrieving DECOR project based on $projectPrefixOrId. Optionally includes ART-DECOR Release and Archive Manager (ADRAM) information
    @param $projectPrefixOrId       - required path part which may be its prefix or its oid
    @param $language                - optional string parameter to return certain information with. Defaults for project default language
    @param $checkadram              - optional boolean parameter to include ADRAM information or not. Default is false
    @return project as JSON object
    @since 2020-05-03
:)
declare function utilpr:getDecorInfo($authmap as map(*)?, $projectPrefixOrId as item(), $checkADRAM as xs:boolean) as element(project)? {

    let $decor                  := utillib:getDecor($projectPrefixOrId)
    let $decorProject           := $decor/project
    let $projectId              := $decorProject/@id
    let $projectPrefix          := $decorProject/@prefix

    (:XFORMS extras. This is used as prefix for project logos:)
    let $projectColl            := replace(util:collection-name($decor),'^.*data/','')

    let $ggl                    := try { if ($projectId) then utilgg:getLinkedGovernanceGroups($projectId) else () } catch * {()}
    let $updateUserPrefs        := try { utiluser:updateProjectPreference($authmap, $authmap?name, $projectId) } catch * {()}
    
    let $isAuthorOrDba          := if (empty($authmap)) then false() else if (empty($decor)) then false() else decorlib:isActiveAuthorP($authmap, $decor)
    
    return
        if (empty($decor)) then () else (
            <project 
                id="{$projectId}" 
                prefix="{$projectPrefix}" 
                experimental="{$decorProject/@experimental='true'}"
                defaultLanguage="{$decorProject/@defaultLanguage}"
                repository="{$decor/@repository='true'}"
                private="{$decor/@private='true'}"
                lastmodified="{xmldb:last-modified(util:collection-name($decor), util:document-name($decor))}">
            {
                attribute collection {$projectColl},    
                $decorProject/name | $decorProject/desc
                ,
                for $copyright in $decorProject/copyright
                return
                    <copyright>
                    {
                        attribute years {$copyright/@years},
                        $copyright/@by[not(. = '')],
                        $copyright/@logo[not(. = '')],
                        $copyright/@type[not(. = '')],
                        for $addr in $copyright/addrLine
                        return 
                            <addrLine>
                            {
                                attribute type {
                                    if ($addr/@type) then $addr/@type else
                                    if ($addr[matches(., 'https?:/')]) then 'uri' else
                                    if ($addr[matches(., 'ftps?:/')]) then 'uri' else
                                    if ($addr[matches(., 'tel:')]) then 'phone' else
                                    if ($addr[matches(., 'fax:')]) then 'fax' else
                                    if ($addr[matches(., 'mailto:')]) then 'email' else
                                    if ($addr[string-length(replace(., '[^\d]', '')) ge 10]) then 'phone' else
                                    if ($addr[matches(., '\S+@[^\s\.]+\.\S+')]) then 'email' else ()
                                },
                                $addr/(@* except @type),
                                $addr/node()
                            }
                            </addrLine>
                    }
                    </copyright>
                ,
                $decorProject/license,
                $decorProject/reference
                ,
                (:ADRAM extras:)
                <service>
                {
                    attribute type {'adram'},
                    if ($checkADRAM and $decorProject/reference/@url[string-length()>0]) then (
                        utilpr:getADRAMStatus($decorProject/reference/@url)/@*
                    ) else (
                        attribute status {'unchecked'}
                    )
                }
                </service>
                ,
                (:ADAWIB extras:)
                <service>
                {
                    attribute type {'adawib'},
                    attribute status {'unknown'} (:not yet implemented:)
                }
                </service>
                ,
                $decorProject/restURI
                ,
                if ($decorProject[defaultElementNamespace]) then 
                    $decorProject/defaultElementNamespace
                else (
                    <defaultElementNamespace ns="hl7:"/>
                )
                ,
                $decorProject/contact
                ,
                for $bbr in $decorProject/buildingBlockRepository
                return
                    <buildingBlockRepository>
                    {
                        $bbr/@*,
                        if ($bbr[@format]) then () else (attribute format {'decor'}),
                        $bbr/node()
                    }
                    </buildingBlockRepository>
                ,
                $ggl/partOf/@ref ! <group id="{.}"/>
                ,
                utillib:getDecorNamespaces($decor)
                ,
                <statistics>
                    <datasets count="{count($decor/datasets/dataset)}" concepts="{count($decor/datasets/dataset//concept)}"/>
                    <scenarios count="{count($decor/scenarios/scenario)}" transactions="{count($decor/scenarios//transaction)}"/>
                    <terminologies count="{count($decor/terminology/(valueSet|codeSystem))}"/>
                    <profiles count="{count($decor/rules/(template|profile))}"/>
                    <issues count="{count($decor/issues/issue)}" open="{count($decor/issues/issue[@statusCode = ('open')])}"/>
                    <releases count="{count($decor/project/release)}"/>
                </statistics>
                ,
                <ids>
                {
                    for $baseId in $decor/ids/baseId
                    return
                        <baseId>
                        {
                            $baseId/@*[string-length() gt 0]
                            ,
                            if ($baseId[@default]) then () else (
                                attribute default {$decor//defaultBaseId/@id = $baseId/@id}
                            )
                        }
                        </baseId>
                    ,
                    (: For now: keep old style so we can fix all dependent code later :)
                    $decor/ids/defaultBaseId,
                    $decor/ids/id
                }
                </ids>
                ,
                (: issues, @notifier is a must-have here :)
                <issues notifier="{($decor/issues/@notifier[. = ('on', 'off')], 'on')[1]}">
                {
                        $decor/issues/(@* except (@notifier)),
                        $decor/issues/labels
                }
                </issues>
            }
            </project>
        )
};

(:~ Central logic for creating a DECOR project. Optionally includes ART-DECOR Release and Archive Manager (ADRAM) information
    @param $projectPrefixOrId           - required path part which may be its prefix or its oid
    @param $language                    - optional string parameter to return certain information with. Defaults for project default language
    @param $checkadram                  - optional boolean parameter to include ADRAM information or not. Default is false
    @param $parameters                - required. DECOR xml element parameter elements each containing RFC 6902 compliant contents
    @return project as JSON object
    @since 2020-05-03
:)
declare function utilpr:postDecorInfo($authmap as map(*), $data as element(project)) as element(project) {
    
    let $projectBaseId          := if ($data/@baseId[utillib:isOid(.)]) then $data/@baseId else utillib:getServerDefaultId('decor-projects')[utillib:isOid(.)] 
    let $projectPrefix          := $data/@prefix[matches(., '^\S+-$')]
    let $projectId              := $data/@id[utillib:isOid(.)]
    let $projectLanguage        := $data/@defaultLanguage[matches(., '^[a-z]{2}-[A-Z]{2}$')]
    let $projectExperimental    := $data/@experimental[. = 'true']
    let $projectStoreParent     := $setlib:strDecorData || '/projects'
    let $projectStoreCollection := substring($projectPrefix, 1, string-length($projectPrefix)-1)
    
    let $check                  := 
        if (empty($projectId)) then 
            if (empty($projectBaseId)) then
                error($errors:BAD_REQUEST, 'Your project does not have an id, nor a baseId. Since your server also does not have a default baseId, it is not possible to generate an id for your project')
            else ()
        else if (empty(utillib:getDecorById($projectId))) then () else (
            error($errors:BAD_REQUEST, 'Project with id ' || $projectId || ' already exists. Cannot create.')
        )
    let $check                  := 
        if (empty($projectPrefix)) then 
            error($errors:BAD_REQUEST, 'Project SHALL have a prefix without wihtespace and ending in '-'. Found: ' || $data/@prefix)
        else if (empty(utillib:getDecor($projectPrefix))) then () else (
            error($errors:BAD_REQUEST, 'Project with prefix ' || $projectPrefix || ' already exists. Cannot create.')
        )
    let $check                  :=
        if (xmldb:collection-available($projectStoreParent)) then 
            if (xmldb:collection-available($projectStoreParent || '/' || $projectStoreCollection)) then
                error($errors:SERVER_ERROR, 'Project collection already exists: ' || $projectStoreCollection)
            else
            if (sm:has-access($projectStoreParent,'rwx')) then () else (
                error($errors:SERVER_ERROR, 'User ' || setlib:strCurrentUserName() || ' does not have write access to package collection: ' || $projectStoreParent || '. Please inform your server admin.')
            )
        else (
            error($errors:SERVER_ERROR, 'Package collection not available: ' || $projectStoreParent || '. Please inform your server admin.')
        )
    let $check                  := 
        if (empty($projectLanguage)) then 
            error($errors:BAD_REQUEST, 'Project SHALL have a defaultLanguage as ll-CC. Found: ' || $data/@defaultLanguage)
        else ()
    let $check                  := 
        if (empty($data/name[@language = $projectLanguage])) then 
            error($errors:BAD_REQUEST, 'Project SHALL have at least a name matching its defaultLanguage ' || $projectLanguage || '. Cannot create.')
        else ()
    (: we cannot check existence of username as we are under api-user privileges :)
    let $check                  := 
        if (empty($data/author[@username])) then 
            error($errors:BAD_REQUEST, 'Project SHALL have at least one author with property username. Cannot create.')
        else ()
    
    let $allDecors              := utillib:getDecorByPrefix('*', (), ())
    let $projectId              :=
        if ($projectId) then $projectId else $projectBaseId || '.' || (max($allDecors/project[matches(@id, concat('^', $projectBaseId, '\.\d$'))]/xs:integer(tokenize(@id, '\.')[last()])), 0)[1] + 1
    
    let $check                  :=
        if (matches($projectId, '^[0-2](\.(0|[1-9][0-9]*)){0,3}$')) then
            error($errors:BAD_REQUEST, 'Project with id ''' || $projectId || ''' is reserved. You cannot reuse a reserved identifier. See http://oid-info.com/get/' || $projectId)
        else ()
        
    let $decor                  := 
        document {
            processing-instruction {'xml-model'} {' href="https://assets.art-decor.org/ADAR/rv/DECOR.sch" type="application/xml" schematypens="http://purl.oclc.org/dsdl/schematron"'},
            processing-instruction {'xml-stylesheet'} {' type="text/xsl" href="https://assets.art-decor.org/ADAR/rv/DECOR2schematron.xsl"'},
            <decor>
            {
                $data/@repository[. = 'true'],
                $data/@private[. = 'true'],
                for $ns at $i in $data/ns[@uri][@prefix]
                let $ns-uri         := $ns/@uri
                let $ns-prefix      := $ns/@prefix
                group by $ns-prefix
                order by lower-case($ns/@prefix)
                return
                    attribute {QName(head($ns-uri), head($ns-prefix) || ':dummy-' || $i)} {$ns-uri}
                ,
                utilpr:handleProject($data)
            }
                <datasets>
                    <dataset id="{$projectId}.1.1" effectiveDate="{substring(string(current-dateTime()), 1, 19)}" statusCode="draft">
                        <name language="{$projectLanguage}">??</name>
                        <desc language="{$projectLanguage}">??</desc>
                        <concept id="{$projectId}.2.1.1" effectiveDate="{substring(string(current-dateTime()), 1, 19)}" type="item" statusCode="draft">
                            <name language="{$projectLanguage}">??</name>
                            <desc language="{$projectLanguage}">??</desc>
                            <valueDomain type="string"/>
                        </concept>
                    </dataset>
                </datasets>
                <scenarios>
                    <actors/>
                </scenarios>
                <ids>
                    <baseId id="{$projectId}.1" type="DS" prefix="{$projectPrefix}dataset-"/>
                    <baseId id="{$projectId}.2.1" type="DE" prefix="{$projectPrefix}dataelement-"/>
                    <baseId id="{$projectId}.3" type="SC" prefix="{$projectPrefix}scenario-"/>
                    <baseId id="{$projectId}.4" type="TR" prefix="{$projectPrefix}transaction-"/>
                    <baseId id="{$projectId}.5" type="CS" prefix="{$projectPrefix}codesystem-"/>
                    <baseId id="{$projectId}.6" type="IS" prefix="{$projectPrefix}issue-"/>
                    <baseId id="{$projectId}.7" type="AC" prefix="{$projectPrefix}actor-"/>
                    <baseId id="{$projectId}.8" type="CL" prefix="{$projectPrefix}conceptlist-"/>
                    <baseId id="{$projectId}.9" type="EL" prefix="{$projectPrefix}template-element-"/>
                    <baseId id="{$projectId}.10" type="TM" prefix="{$projectPrefix}template-"/>
                    <baseId id="{$projectId}.11" type="VS" prefix="{$projectPrefix}valueset-"/>
                    <baseId id="{$projectId}.16" type="RL" prefix="{$projectPrefix}rule-intern-"/>
                    <baseId id="{$projectId}.18" type="SX" prefix="{$projectPrefix}test-scenario-"/>
                    <baseId id="{$projectId}.19" type="EX" prefix="{$projectPrefix}example-instance-"/>
                    <baseId id="{$projectId}.20" type="QX" prefix="{$projectPrefix}qualification-test-instance-"/>
                    <baseId id="{$projectId}.21" type="CM" prefix="{$projectPrefix}community-"/>
                    <baseId id="{$projectId}.22" type="TX" prefix="{$projectPrefix}test-dataelement-"/>
                    <baseId id="{$projectId}.24" type="MP" prefix="{$projectPrefix}map-"/>
                    <baseId id="{$projectId}.26" type="SD" prefix="{$projectPrefix}structuredefinition-"/>
                    <baseId id="{$projectId}.27" type="QQ" prefix="{$projectPrefix}questionnaire-"/>
                    <baseId id="{$projectId}.28" type="QR" prefix="{$projectPrefix}questionnaire-response-"/>
                    <baseId id="{$projectId}.29" type="IG" prefix="{$projectPrefix}implementationguide-"/>
                    <defaultBaseId id="{$projectId}.1" type="DS"/>
                    <defaultBaseId id="{$projectId}.2.1" type="DE"/>
                    <defaultBaseId id="{$projectId}.3" type="SC"/>
                    <defaultBaseId id="{$projectId}.4" type="TR"/>
                    <defaultBaseId id="{$projectId}.5" type="CS"/>
                    <defaultBaseId id="{$projectId}.6" type="IS"/>
                    <defaultBaseId id="{$projectId}.7" type="AC"/>
                    <defaultBaseId id="{$projectId}.8" type="CL"/>
                    <defaultBaseId id="{$projectId}.9" type="EL"/>
                    <defaultBaseId id="{$projectId}.10" type="TM"/>
                    <defaultBaseId id="{$projectId}.11" type="VS"/>
                    <defaultBaseId id="{$projectId}.16" type="RL"/>
                    <defaultBaseId id="{$projectId}.18" type="SX"/>
                    <defaultBaseId id="{$projectId}.19" type="EX"/>
                    <defaultBaseId id="{$projectId}.20" type="QX"/>
                    <defaultBaseId id="{$projectId}.21" type="CM"/>
                    <defaultBaseId id="{$projectId}.22" type="TX"/>
                    <defaultBaseId id="{$projectId}.24" type="MP"/>
                    <defaultBaseId id="{$projectId}.26" type="SD"/>
                    <defaultBaseId id="{$projectId}.27" type="QQ"/>
                    <defaultBaseId id="{$projectId}.28" type="QR"/>
                    <defaultBaseId id="{$projectId}.29" type="IG"/>
                </ids>
                <terminology/>
                <rules/>
                <issues/>
            </decor>
        }
    let $initialVersion         :=
        <version date="{substring(string(current-dateTime()), 1, 19)}" by="{$authmap?name}">
        {
            switch (lower-case(tokenize($projectLanguage, '-')[1]))
            case 'nl' return <desc language="{$projectLanguage}">Project aangemaakt</desc>
            case 'de' return <desc language="{$projectLanguage}">Projekt erstellt</desc>
            case 'fr' return <desc language="{$projectLanguage}">Projet créé</desc>
            case 'it' return <desc language="{$projectLanguage}">Progetto creato</desc>
            case 'pl' return <desc language="{$projectLanguage}">Utworzono projekt</desc>
            default return   <desc language="{$projectLanguage}">Project created</desc>
        }   
        </version>
    
    let $projectStoreResource   := $projectPrefix || 'decor.xml'
    let $projectLogosCollection := $projectPrefix || 'logos'
    
    let $create-parent          := xmldb:create-collection($projectStoreParent, $projectStoreCollection)
    let $parent-chmod           := sm:chmod(xs:anyURI($create-parent), 'rwxrwxr-x')
    
    let $create-logos           := xmldb:create-collection($create-parent, $projectLogosCollection)
    let $logos-chmod            := sm:chmod(xs:anyURI($create-logos), 'rwxrwxr-x')
    
    let $create-project         := xmldb:store($create-parent, $projectStoreResource, $decor)
    let $project-chmod          := sm:chmod(xs:anyURI($create-project), 'rw-rw-r--')
    
    let $decorProject           := doc($create-project)/decor
    let $updateid               := update value $decorProject/project/@id with $projectId
    let $insertVersion          := update insert $initialVersion into $decorProject/project
    
    let $governanceGroups       := 
        for $gg in $data/group[@id]
        let $ggid               := $gg/@id
        group by $ggid
        return utilgg:linkGroup($ggid, $decorProject)
    
    return utilpr:getDecorInfo($authmap, $decorProject, true())
};

(:~ Central logic for updating an existing project properties
    @param $authmap                     - required. Map derived from token
    @param $id                          - required. DECOR issue/@id to update
    @param $parameters                - required. DECOR xml element parameter elements each containing RFC 6902 compliant contents
    @return project object as xml with json:array set on elements
:)
declare function utilpr:patchProject($authmap as map(*), $projectPrefixOrId as xs:string, $data as element(parameters), $checkADRAM as xs:boolean) as element(project) {
    
    let $decor                  := utillib:getDecor($projectPrefixOrId)
 
    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, 'Project with prefix or id ''' || $projectPrefixOrId || ''' does not exist.')
        )
    let $projectPrefix          := $decor/project/@prefix
    let $now                    := substring(string(current-dateTime()), 1, 19)
    
    (: a full editor can edit all project aspects. he is dba or decor-admin :)
    let $fullEditor             := if (empty($authmap)) then false() else decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-PROJECT)
    (: a limited editor can edit his own author record to some extent. he is a regular (issue) editor :)
    let $limitedEditor          := decorlib:isActiveAuthorP($authmap, $decor)
    
    (: Start checking :)
    let $check                  :=
        if ($fullEditor) then () else 
        if ($limitedEditor) then
            if ($data/parameter[not(@path = '/author')] | $data/parameter[@path = '/author']/value/author[not(@username = $authmap?name)]) then
                error($errors:FORBIDDEN, 'User ' || $authmap?name || ' does not have sufficient permissions to modify other properties than his own details (email, notifier setting and full name) in the project ' || $projectPrefix || '.')
            else ()
        else (
            error($errors:FORBIDDEN, 'User ' || $authmap?name || ' does not have sufficient permissions to modify the project ' || $projectPrefix, ' || You have to be a DBA or an active admin in the project.')
        )
    
    let $check                  := utilpr:checkProjectParameters($data, $decor)
    (: End checking :)

    (: Start applying :)
    let $patch                  := utilpr:patchProjectParameters($authmap, $data, $decor, $fullEditor)
    (: after all the updates, the XML Schema order is likely off. Restore order :)
    let $update                 := update replace $decor/project with utilpr:handleProject($decor/project)
    
    (: final step: namespaces :)
    (:suppose we have ns elements in the project data, then slap these onto the decor element overwriting any existing declarations:)
    (:<ns uri="..." prefix="..." default="..."/>:)
    let $ns-update              := 
        if ($data/parameter[@path = '/ns']) then (
            (: we need to handle namespaces :)
            let $currentSet     := utillib:getDecorNamespaces($decor)
            let $prunedSet      := $currentSet[not(@prefix = $data/parameter[@op = 'remove'][@path = '/ns']/value/ns/@prefix)]
            let $addSet         := $data/parameter[@op = 'add'][@path = '/ns']/value/ns
            let $replaceSet     := 
                for $ns in $prunedSet 
                let $replacement    := $data/parameter[@op = 'add'][@path = '/ns']/value/ns[@prefix = $ns/@prefix]
                return ($replacement, $ns)[1]
            
            return utillib:setDecorNamespaces($decor, array:flatten($replaceSet | $addSet))
        ) else ()
    (: Done :)
    
    return utilpr:getDecorInfo($authmap, $projectPrefixOrId, $checkADRAM)
};

(:~ Central logic for retrieving a DECOR project author list based on $projectPrefixOrId
    @param $projectPrefixOrId           - required path part which may be its prefix or its oid
    @return project author list
    @since 2020-05-03
:)
declare function utilpr:getProjectAuthorList($authmap as map(*), $projectPrefixOrId as item()) as element(author)* {

    let $decor                  := if ($projectPrefixOrId instance of element(decor)) then $projectPrefixOrId else utillib:getDecor($projectPrefixOrId)
    let $isAuthorOrDba          := if (empty($authmap)) then false() else if (empty($decor)) then false() else (decorlib:isActiveAuthorP($authmap, $decor) or $authmap?groups = 'dba')
    let $authors                := if ($isAuthorOrDba) then $decor/project/author else ()
    
    return
    for $author in $authors
    let $active       :=
        if ($author[@expirationDate castable as xs:dateTime][xs:dateTime(@expirationDate) le current-dateTime()]) then false() else (
            not($author/@active = 'false')
        )
    let $dbactive     :=
        try {
            if (sm:user-exists($author/@username)) then sm:is-account-enabled($author/@username) else false()
        } 
        catch * {true()}
    let $projectadmin :=
        try {
            if (sm:user-exists($author/@username)) then decorlib:isProjectAdminP(map { "name": $author/@username, "groups": sm:get-user-groups($author/@username) }, $author) else false()
        } 
        catch * {true()}
    
    return
        if ($isAuthorOrDba or ($active and $dbactive)) then 
            <author>
            {
                $author/@id
                ,
                if ($isAuthorOrDba) then (
                    $author/@username,
                    $author/@email,
                    attribute notifier {if ($author/@notifier = ('on', 'true')) then 'on' else 'off'}
                    ,
                    (: is the user active as author? :)
                    attribute active {$active},
                    (: does the user have an active eXist-db account? :)
                    attribute dbactive {$dbactive},
                    (: can the user edit the project section :)
                    attribute projectadmin {$projectadmin}
                    ,
                    $author/(@* except (@id|@username|@email|@active|@dbactive|@notifier))
                ) else ()
                ,
                normalize-space(string-join($author/text(), ' ')) 
            }
            </author>
        else ()
};

(:~ Central logic for retrieving DECOR project ids list based on $projectPrefixOrId
    @param $projectPrefixOrId           - required path part which may be its prefix or its oid
    @param $projectVersion              - optional. if empty defaults to current version. if valued then the valueset will come explicitly from that archived project version which is expected to be a compiled version
    @param $projectLanguage             - optional. relevant in combination with $projectVersion if there are more than one languages the project is compiled in
    @param $search                      - optional parameter for search by id name
    @param localonly                    - optional. relevant only when searching. By default includes all OID registries on this server
    @param $sort                        - optional parameter to sort on. Supported are 'id' (or oid as equivalent), and 'name' (or displayName as equivalent). Default is no sorting.
    @param $sortorder                   - optional parameter to indicate sort order ascending or descending, where ascending is the default
    @return list
    @since 2022-07-21
:)
declare function utilpr:getDecorProjectIds($projectPrefixOrId as item(), $projectVersion as xs:string?, $projectLanguage as xs:string?, $searchTerms as xs:string*, $localonly as xs:boolean, $sort as xs:string?, $sortorder as xs:string?) as element(id)* {
    
    let $decor                  := utillib:getDecor($projectPrefixOrId, $projectVersion, $projectLanguage)
    
    let $projectIds             := $decor/ids/id
    
    (: Yields
        <oid oid="1.0.3166.1.2.2">
            <name language="en-US">ISO 3166 Alpha 2</name>
            <desc language="en-US">ISO 3166 2 alpha Landcodes</desc>
            <name language="nl-NL">ISO 3166 Alpha 2</name>
            <desc language="nl-NL">ISO 3166 2 alpha Landcodes</desc>
        </oid>
    :)
    let $registryResults        := 
        if (empty($searchTerms)) then () else if ($localonly) then () else (
            let $luceneQuery    := utillib:getSimpleLuceneQuery($searchTerms)
            let $luceneOptions  := utillib:getSimpleLuceneOptions()
            let $objects        := $setlib:colOidsData//oid[@oid]
            return
                if (count($searchTerms)=1 and matches($searchTerms[1],'^\d+(\.\d+)*$')) then $objects[ends-with(@oid, $searchTerms)]
                else if (count($searchTerms)=1 and matches($searchTerms[1],'^[0-2](\.(0|[1-9][0-9]*))*$')) then $objects[@oid = $searchTerms] | $objects[starts-with(@oid, ($searchTerms || '.'))]
                else $objects[ft:query(name | desc, $luceneQuery)]
        )
    
    (: Yields
        <id root="2.16.840.1.113883.2.4.6.3">
            <designation language="nl-NL" type="preferred" displayName="Burgerservicenummer BSN">Landelijk Nederlands Burger Service Nummer, dient ter identificatie van patiënten of zorgcliënten. Formaat: 9N, met voorloopnullen indien korter dan 9 cijfers. </designation>
            <designation language="en-US" type="preferred" displayName="Dutch National Person ID">Dutch National Person ID</designation>
        </id>
    :)
    let $projectResults         := 
        if (count($searchTerms)=0) then $projectIds
        else (
            let $luceneQuery    := utillib:getSimpleLuceneQuery($searchTerms)
            let $luceneOptions  := utillib:getSimpleLuceneOptions()
            return
                if (count($searchTerms)=1 and matches($searchTerms[1],'^\d+(\.\d+)*$')) then $projectIds[ends-with(@root, $searchTerms)]
                else if (count($searchTerms)=1 and matches($searchTerms[1],'^[0-2](\.(0|[1-9][0-9]*))*$')) then $projectIds[@root = $searchTerms] | $projectIds[starts-with(@root, ($searchTerms || '.'))]
                else $projectIds[ft:query(designation/@displayName, $luceneQuery)]
        )
    
    (: shortest match first when searching. otherwise respect sort parameter :)
    let $results                :=
        if (empty($searchTerms)) then
            switch ($sort)
            case 'id'
            case 'oid' return (
                switch ($sortorder)
                case 'descending' return
                    for $object in $registryResults | $projectResults
                    let $oid    := $object/@root
                    order by replace(replace(concat($oid, '.'), '\.', '.0000000000'), '.0*([0-9]{9,})', '.$1') descending
                    return $object
                default return
                    for $object in $registryResults | $projectResults
                    let $oid    := $object/@root
                    order by replace(replace(concat($oid, '.'), '\.', '.0000000000'), '.0*([0-9]{9,})', '.$1')
                    return $object
            )
            case 'name'
            case 'displayname' return
                switch ($sortorder)
                case 'descending' return
                    for $object in $registryResults | $projectResults
                    let $oid    := $object/@root
                    order by (if ($object[name]) then $object/name else $object/*/@displayName)[1] descending
                    return $object
                default return
                    for $object in $registryResults | $projectResults
                    let $oid            := $object/@root
                    order by (if ($object[name]) then $object/name else $object/*/@displayName)[1]
                    return $object
            (: not sorting today apparently :)
            default return
                $registryResults | $projectResults
        else (
            for $object in $registryResults | $projectResults
            let $oid            := $object/@oid | $object/@root
            group by $oid
            order by string-length((if ($object[name]) then $object/name else $object/*/@displayName)[1])
            return $object[1]
        )
    
    return
        (: Rewrite all results as if they were all the project, and mark where they came from :)
        if (empty($searchTerms) or $localonly) then $results else (
            for $object in $results
            return
            <id root="{$object/@oid | $object/@root}">
            {
                $object/@extension,
                $object/@assigningAuthority
                ,
                if ($object[ancestor::oidList/@name]) then attribute registry {$object/ancestor::oidList/@name} 
                else attribute prefix {$object/ancestor::decor/project/@prefix}
                ,
                $object/designation
                ,
                for $node in $object/name
                let $lang       := $node/@language
                return <designation language="{$lang}" type="preferred" displayName="{data($node)}"/>
                ,
                $object/desc
                ,
                $object/property ! <property name="{(./@name | ./@type)[1]}">{./@datatype, data((./@value, .)[1])}</property>
            }
            </id>
        )
    
    
};

(:~ Central logic for retrieving DECOR id from project based on $projectPrefixOrId.
    @param $projectPrefixOrId           - required path part which may be its prefix or its oid
    @param $id                          - required path part which is the oid of the id to retrieve information for
    @param $version                     - optional date time of a DECOR release instead of the live version
    @param $language                    - optional string parameter for the exact release language to retrieve from
    @return id 
    @since 2020-05-03
:)
declare function utilpr:getDecorProjectId($projectPrefixOrId as xs:string, $id as xs:string, $projectVersion as xs:string?, $projectLanguage as xs:string?) as element(id)* {
    
    let $decor                  := utillib:getDecor($projectPrefixOrId, $projectVersion, $projectLanguage)
    
    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, 'Project with prefix or id ''' || $projectPrefixOrId || ''' does not exist.')
        )
    
    for $n in $decor/ids/id[@root = $id]
    return
        <id>
        {
            $n/@root, $n/@assigningAuthority[not(. = '')], $n/@extension[not(. = '')],
            $n/designation ! <designation>{./@language[not(. = '')], ./@type[not(. = '')], ./@displayName[not(. = '')]}</designation>,
            $n/property ! utillib:serializeNode(.)
        }
        </id>
};

(:~ Central logic for retrieving DECOR logo list based on $projectPrefixOrId
    @param $projectPrefixOrId           - required path part which may be its prefix or its oid
    @return list
    @since 2022-07-21
:)
declare function utilpr:getDecorLogoList($decorProject as element(project)) as element(list) {
    
    let $logodir                := util:collection-name($decorProject) || '/' || $decorProject/@prefix || 'logos/'
    let $configured             := $decorProject/reference/@logo | $decorProject/copyright/@logo
    (: These logos exist in the logos collection but are not used :)
    let $notinuse               := xmldb:get-child-resources($logodir)[not(. = $configured)]
    let $count                  := count($configured) + count($notinuse)
    let $max                    := $count
    let $allcnt                 := $count
    
    return
        <list artifact="LOGOS" current="{if ($count le $max) then $count else $max}" total="{$count}" all="{$allcnt}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            for $logo in $configured 
            return 
                element {name($logo/..)} 
                {
                    $logo/../@by, 
                    $logo
                }
            ,
            $notinuse ! <otherlogo logo="{.}"/>
        }
        </list>
};

(:~ Central logic for retrieving DECOR logo based on $projectPrefixOrId
    @param $projectPrefixOrId           - required path part which may be its prefix or its oid
    @return list
    @since 2022-07-21
:)
declare function utilpr:getDecorLogo($decorProject as element(project), $projectLogo as xs:string?) {
    
    let $logo           := if (empty($projectLogo)) then $decorProject/reference/@logo[string-length()>0] else $projectLogo

    let $logosrc        := if (empty($logo)) then () else (
        (:if not an url assume the logo is in project-logos collection:)
        if (starts-with($logo,'http')) then ($logo) else util:collection-name($decorProject) || '/' || $decorProject/@prefix || 'logos/' || $logo
    )
    
    return
        if (util:binary-doc-available($logosrc)) then ($logosrc) else (
            (:  final fallback is server logo. note that we only reach this point if no specific logo was 
                requested or configured or if the requested/configured logo does not exist. if the server-logo 
                does not load then this server should be configured better anyway... :)
            if (starts-with($utilpr:serverLogo,'http')) then ($utilpr:serverLogo) else ($utilpr:artServerURL || 'img/' || $utilpr:serverLogo)
        )
};

(:~ Central logic for retrieving DECOR image/blob from project subfolder
    @param $projectPrefixOrId           - required path part which may be its prefix or its oid
    @return list
    @since 2022-07-21
:)
declare function utilpr:getDecorBlob($projectPrefixOrId as xs:string, $blobName as xs:string) {

    let $decor                  := utillib:getDecor($projectPrefixOrId)
    
    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, 'Project with prefix or id ''' || $projectPrefixOrId || ''' does not exist.')
        )
    
    (: get possible blob/image loction  :)
    let $blobsrc1               := util:collection-name($decor/project) || '/' || $decor/project/@prefix || 'blobs/' || $blobName
    
    let $supportedExtensions    := ('.png', '.jpg', 'jpeg', '.gif')
    let $blobext                := tokenize($blobName,'\.')[last()]
    
    return
        if (('.' || $blobext) = $supportedExtensions) then
            if (util:binary-doc-available($blobsrc1)) then $blobsrc1 else ()
        else (
            for $fns in $supportedExtensions
            return 
                if (util:binary-doc-available(($blobsrc1 || $fns))) then ($blobsrc1 || $fns) else ()
        )
 
};

(:~ Central logic for retrieving DECOR image/blob from project subfolder
    @param $project                 - required path part which may be project's prefix or oid
    @param $embeddedUri             - base64 binary data of the image
    @param $mediaType              
    @body  <file type=“{media type}“ base64=“{img b64 encoded}“/>
    @return name of the blob in blob directory
    @since 2022-10-12
:)
declare function utilpr:postDecorBlob($authmap as map(*), $projectPrefixOrId as xs:string, $mediaType as xs:string, $embeddedUri as xs:string) {

    let $check                  :=
        if (string-length($embeddedUri) < 5) then 
            error($errors:BAD_REQUEST, 'Request too small (' || string-length($embeddedUri) || ' bytes) ' || $embeddedUri)
        else ()

    let $blobdata               := normalize-space($embeddedUri)

    let $decor                  := utillib:getDecor($projectPrefixOrId)
    let $projectPrefix          := $decor/project/@prefix
    let $decorProject           := $decor/project

    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, 'Project with prefix or id ''' || $projectPrefixOrId || ''' does not exist.')
        )
    let $check                  :=
        if (decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-PROJECT)) then () else (
            error($errors:FORBIDDEN, 'User ' || $authmap?name || ' does not have sufficient permissions to create an image/blob in project ' || $projectPrefix || '. You have to be an active author in the project.')
        )

    let $stamp                  := util:uuid()
    let $basecollectionpath     := util:collection-name($decorProject)
    let $blobcollection         := $projectPrefix || 'blobs'
    
    (: make sure a blob collection is available and set access rights :)
    let $bcreate                := xmldb:create-collection($basecollectionpath, $blobcollection)
    let $return                 := sm:chmod(xs:anyURI(concat('xmldb:exist://', $bcreate)), 'rwxrwsr-x')

    (: get the blob suffix based onn the media type :)
    let $blobsuffix             := if ($mediaType = 'image/png') then 'png' else if ($mediaType = ('image/jpg','image/jpeg')) then 'jpg' else if ($mediaType = 'image/gif') then 'gif' else ''
    let $blobtarget             := $stamp || '.' || $blobsuffix
        
    (: write the blob with proper suffix if everything is ok :)
    let $return             :=
        if (string-length($blobsuffix) gt 0) then
            xmldb:store(($basecollectionpath || '/' || $blobcollection), xmldb:encode($blobtarget), xs:base64Binary($blobdata), $mediaType)
        else ()
    
    let $alttext                 :=
        if (string-length($blobdata) < 2) then 'ART-DECOR Missing Blob Image, no data'
        else if (string-length($blobsuffix) = 0) then 'ART-DECOR Missing Blob Image, unknown media type'
        else ('ART-DECOR Blob Image ' || $stamp)
    
    return <img src="{('/api/project/' || $projectPrefix || '/blob/' || $stamp)}" alt="{$alttext}"/>
 
};

(:~ Central logic for converting all project code systems to Centralized ART-DECOR Terminology Services (CADTS)
    @param $project                 - list of project prefix or its id (oid). Note that you have to be dba to run without this parameter. You have to be project author for all projects you supply.
    @return a list of scheduled tasks
    @since 
:)
declare function utilpr:postDecorProjectCodeSystemsInCADTS($authmap as map(*), $project as xs:string*) {
    
    let $decor                  := $project ! utillib:getDecor(.)
    let $check                  :=
        if (empty($project)) then
            if ($authmap?groups = 'dba') then () else (
                error($errors:FORBIDDEN, 'You have to be dba to run for the full server')
            )
        else (
            for $d in $decor
            return
                if (decorlib:authorCanEditP($authmap, $d, $decorlib:SECTION-TERMINOLOGY)) then () else (
                    error($errors:FORBIDDEN, 'User ' || $authmap?name || ' does not have sufficient permissions to modify codeSystems in project ' || $d/project/@prefix || '. You have to be an active author in the project.')
                )
        )
    
    let $now                    := substring(string(current-dateTime()), 1, 19)
    let $projectPrefixes        := if ($decor) then sort($decor/project/@prefix) else ('*')
    let $write                  := 
        for $projectPrefix in $projectPrefixes
        let $stamp                  := util:uuid()
        let $projectcheck-request   :=  
            <projectcodesystemconvert-request uuid="{$stamp}" for="{$projectPrefix}" on="{current-dateTime()}" as="{$stamp}" by="{$authmap?name}"
                                              progress="Added to process queue ..." progress-percentage="0"/>
        let $write                  := xmldb:store($setlib:strDecorScheduledTasks, 'projectcodesystemconvert-' || $projectPrefix[not(. = '*')] || replace($now, '\D', '') || '.xml', $projectcheck-request)
        let $tt                     := sm:chmod(xs:anyURI($write), 'rw-rw----')
        return()
    
    return utilpr:getProjectScheduledTasks($authmap, $projectPrefixes, (), (), (), (), ())
};

(: =======================                       SCHEDULED-TASK START                                                 ======================== :)

declare function utilpr:getProjectScheduledTasks($authmap as map(*)?, $project as xs:string*, $taskId as xs:string*, $taskType as xs:string*, $taskBy as xs:string*, $sort as xs:string?, $sortorder as xs:string?) as element(list){
    
    let $decor                  := 
        for $p in $project[not(. = ('*', '*cache*'))]
        let $d  := utillib:getDecor($p)
        return
            if ($d) then $d else (
            error($errors:BAD_REQUEST, 'Project with prefix or id ''' || $p || ''' does not exist.')
            )
    let $projectPrefixes        := if ($decor) then sort($decor/project/@prefix) else if ($project = '*cache*') then $project else ('*')
    
    (:if you are author in one, then you are author in all:)
    let $userIsAuthor           := if (empty($authmap) or empty($decor)) then false() else decorlib:authorCanEditP($authmap, $decor[1], $decorlib:SECTION-PROJECT)
    
    let $sortorder              := $sortorder[. = 'descending']
    (: get all scheduled tasks for this project :)
    let $allRequests            := collection($setlib:strDecorScheduledTasks)/*[@for = $projectPrefixes]
    let $allCount               := count($allRequests)
    let $allRequests            := if (empty($taskId)) then $allRequests else $allRequests[@uuid = $taskId]
    let $allRequests            := if (empty($taskType)) then $allRequests else $allRequests[name() = $taskType]
    let $allRequests            := if (empty($taskBy)) then $allRequests else $allRequests[@by= $taskBy]
    
    let $count                  := count($allRequests)
    
    let $results                :=
        switch ($sort)
        case 'type' return
            if (empty($sortorder)) then 
                for $request in $allRequests order by $request/name() return $request
            else
                for $request in $allRequests order by $request/name() descending return $request
              
        case 'by' return
            if (empty($sortorder)) then 
                for $request in $allRequests order by $request/@by return $request
            else
                for $request in $allRequests order by $request/@by descending return $request   
              
        default return
            if (empty($sortorder)) then 
                for $request in $allRequests order by $request/@on return $request
            else
                for $request in $allRequests order by $request/@on descending return $request     

    let $results                :=
        if ($userIsAuthor) then $results else (
            for $request in $results return element {name($request)} {$request/(@* except @by), $request/node()}
        )
    
    return
        <list artifact="SCHEDULEDTASKS" current="{$count}" total="{$count}" all="{$allCount}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org"> 
        {
            $results
        }
        </list>
};

declare function utilpr:deleteProjectScheduledTasks($authmap as map(*), $project as xs:string*, $taskId as xs:string*, $taskType as xs:string*, $taskBy as xs:string*, $tasksInError as xs:boolean, $sort as xs:string?, $sortOrder as xs:string?) as element(list) {
    
    let $decor                  := $project[not(. = ('*', '*cache*'))] ! utillib:getDecor(.)
    
    let $check                  :=
        for $d in $decor
        return
            if ($authmap?groups = 'dba') then true() else if (decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-PROJECT)) then () else (
                error($errors:FORBIDDEN, 'User ' || $authmap?name || ' does not have sufficient permissions to delete scheduled tasks for project ' || $d/project/@prefix || '. You have to be an active decor-admin author in the project.')
            )
    let $projectPrefixes        := if ($decor) then sort($decor/project/@prefix) else if ($project = '*cache*') then $project else ('*')
    
    let $allRequests            := collection($setlib:strDecorScheduledTasks)/*[@for = $projectPrefixes]
    let $allRequests            := if (empty($taskId)) then $allRequests else $allRequests[@uuid = $taskId]
    let $allRequests            := if (empty($taskType)) then $allRequests else $allRequests[name() = $taskType]
    let $allRequests            := if (empty($taskBy)) then $allRequests else $allRequests[@by= $taskBy]
    let $allRequests            := if ($tasksInError) then $allRequests[@busy = 'error'] else $allRequests
    
    (: if a specific id was requested, give error if that is running. In all other cases just skip those without mention :)
    let $check                  :=
        if (empty($taskId)) then () else if ($allRequests[@busy = 'true']) then
            error($errors:BAD_REQUEST, 'You cannot delete a running task. Please wait until the task is either done or in error state, before trying again.')
        else ()
    
    let $delete                 := 
        for $r in $allRequests
        return
            if ($r[@busy = 'true']) then () else (
                xmldb:remove(util:collection-name($r), util:document-name($r))
            )
    
    return utilpr:getProjectScheduledTasks($authmap, sort($decor/project/@prefix), (), $taskType, $taskBy, $sort, $sortOrder)
};

(: =======================                       SCHEDULED-TASK END                                                   ======================== :)

(: =======================                           RUNTIME START                                                    ======================== :)

(:~ Central logic for retrieving listing of runtime environments
    @param $projectPrefix               - required. project prefix of the project to retrieve the listing for
    @param $compilationId               - optional. reference to a particular runtime environmnent. Required only if $download is true
    @param $download                    - required. If true retieves the $specificref as zip
    @return specic reference or listing of environments
:)
declare function utilpr:getProjectRuntime($authmap as map(*), $decor as element(decor), $compilationId as xs:string?, $download as xs:boolean) {
    
    let $projectPrefix          := $decor/project/@prefix

    let $check                  :=
    if (decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-PROJECT)) then () else (
        error($errors:FORBIDDEN, 'User ' || $authmap?name || ' does not have sufficient permissions to create a runtime version of project ' || $projectPrefix || '. You have to be an active author in the project.')
    )
    
    (: if $specificref = 'dynamic' then return the last compilation if any, if a uuid return the one specified, otherwise it is in error :)
    let $specificref                    :=
        if (lower-case($compilationId) = 'dynamic') then (
            let $compilations           := $setlib:colDecorVersion//compiled[@for = $projectPrefix][ancestor::compilation][@status = 'active']
            let $latestdt               := max($compilations/xs:dateTime(@on))
            return string($compilations[@on = $latestdt]/@as)
        ) else $compilationId
    
    let $check                  :=
        if (empty($specificref)) then ()
            else if (matches($specificref, '^([1-9][0-9]*(\.[0-9]+)*)|([0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12})$', 'i'))  then () 
            else (
                error($errors:BAD_REQUEST, 'Parameter compilationId SHALL be an oid or uuid or the keyword "dynamic". Found: ' || $specificref)
            )
    
    let $check                  :=
        if ($download) then 
            if (empty($specificref)) then
                error($errors:BAD_REQUEST, 'To download you also need to specify parameter compilationId')
            else ()
        else ()
    
    return
    if ($download) then $specificref
    else (
        let $compilerequestF    :=
            if ($specificref) then 
                collection($setlib:strDecorScheduledTasks)/compile-request[@for = $projectPrefix][@as = $specificref]
            else
                collection($setlib:strDecorScheduledTasks)/compile-request[@for = $projectPrefix]
        let $compiledF          :=
            if ($specificref) then
                $setlib:colDecorVersion//compiled[@for = $projectPrefix][@as = $specificref][ancestor::compilation]
            else
                $setlib:colDecorVersion//compiled[@for = $projectPrefix][ancestor::compilation]
    
        let $count              := count($compiledF | $compilerequestF)
        
        let $compiledF          :=
            for $c in $compiledF
            let $as             := $c/@as
            group by $as
            order by $c/@on descending
            return $c[1]
        
        
        return
            <list artifact="RUNTIME" current="{$count}" total="{$count}" all="{$count}" lastModifiedDate="{current-dateTime()}">
            {
                for $c in $compilerequestF
                order by $c/@on descending
                return
                    element {name($c)}
                    {
                        $c/@*
                    }
                ,
                for $c at $count in $compiledF
                return
                    <compiled>
                    {
                        $c/@* except $c/@status,
                        if ($count < 3) then $c/@status else attribute {'status'} {'retired'},
                        $c/dir
                    }
                    </compiled>
            }
            </list>
    )
};

(:~ Central logic for creating new runtime environment and return the listing of runtime environments
    @param $project - required. project prefix or id of the project to create the environment for
    @return xml listing of environments
:)
declare function utilpr:postProjectRuntime($authmap as map(*), $projectPrefixOrId as xs:string, $data as element()) {
    
    let $doClosed               := $data/@switchCreateSchematronWithWarningsOnOpen = 'true'
    let $doExplicitIncludes     := $data/@switchCreateSchematronWithExplicitIncludes = 'true'
    let $doDieOnRecursion       := false()
    let $forceRecompile         := true()
    let $testFilters            := $utilpr:TESTFILTER
    let $runtimeOnly            := true()
           
    let $decor                  := utillib:getDecor($projectPrefixOrId)
    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, 'Project with prefix or id ''' || $projectPrefixOrId || ''' does not exist.')
        )
    
    let $projectPrefix          := $decor/project/@prefix
    
    let $check                  :=
    if (count($projectPrefix) = 1) then () else (
        error($errors:BAD_REQUEST, 'Project parameter ' || $projectPrefixOrId || ' SHALL refer to exactly one project. Found: ' || count($decor))
    )
    
    let $check                  :=
        if (decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-PROJECT)) then () else (
            error($errors:FORBIDDEN, 'User ' || $authmap?name || ' does not have sufficient permissions to create a runtime version of project ' || $projectPrefix || '. You have to be an active author in the project.')
        )

    let $filterset              := complib:prepareFilterSet($data/filters)
    let $filters                := 
        if (complib:isCompilationFilterActive($filterset)) then 
            complib:getFinalCompilationFilters($decor, complib:getCompilationFilters($decor, $filterset))
        else ()

    (: temporary check on containedTransaction not to be published - this is also implemented in complib:getFinalCompilationFilters :)
    let $check                  :=
        if (complib:isCompilationFilterActive($filters) and $filters[transaction]) then ()
        else if ($decor//concept[containedTransaction]) then (
            error($errors:BAD_REQUEST, ('Project with prefix or id ''' || $projectPrefixOrId || ''' has at least one included transaction building block. In a later phase this will be supported for compilations and questionnaires.'))
        ) else ()

    let $now                    := substring(xs:string(current-dateTime()), 1, 19)
    let $stamp                  := util:uuid()
    let $author                 := $decor/project/author[@username = $authmap?name]
    let $author                 := if (empty($author)) then $authmap?name else $author
    let $language               := $decor/project/@defaultLanguage
    let $timeStamp              := 'development'
    
    (: will create version/develop collection if it does not exist :)
    let $openOrClosed           := if ($doClosed) then <switchCreateSchematronWithWarningsOnOpen1/> else <switchCreateSchematronWithWarningsOnOpen0/>
    let $includeExplicitOrAll   := if ($doExplicitIncludes) then <switchCreateSchematronWithExplicitIncludes1/> else <switchCreateSchematronWithExplicitIncludes0/>
    let $dieOrContinue          := if ($doDieOnRecursion) then 'die' else 'continue'
    
    let $publication-parameters :=
        <parameters>
            <param name="outputBaseUriPrefix" value="{concat('xmldb:exist://', $setlib:strDecorVersion, '/', replace($projectPrefix, '-$', ''), '/development/', $stamp, '/')}"/>
            <param name="scriptBaseUriPrefix" value="{concat('xmldb:exist://', $setlib:strDecorCore, '/')}"/>
            <param name="inDevelopmentString" value="true"/>
            <param name="onCircularReferences" value="{$dieOrContinue}"/>
            <param name="seeThisUrlLocation" value="live"/>
            <param name="createSchematronbasedOn" value="scenario"/>
            <param name="switchCreateSchematronWithWarningsOnOpenString" value="{$doClosed}"/>
            <param name="switchCreateSchematronWithExplicitIncludesString" value="{$doExplicitIncludes}"/>
            <param name="logLevel" value="OFF"/>
        </parameters>
        
    let $compile-request        :=  
        <compile-request uuid="{$stamp}" for="{$projectPrefix}" on="{$now}" as="{$stamp}" by="{normalize-space($author)}" language="{$language}" testfilters="{$testFilters}" runtimeonly="{$runtimeOnly}" forcecompile="{$forceRecompile}"
            closed="{$doClosed}" explicitIncludes="{$doExplicitIncludes}" progress="Added to process queue ..." progress-percentage="0">
        {
            if ($filters) then 
                attribute filterlabel {($filters/@label, $filters/@id)[1]} |
                attribute transactions {$filters/transaction/concat(@ref, '--', @flexibility)}
            else (),
            $filters, 
            $publication-parameters
        }
        </compile-request>
    let $write                  := xmldb:store($setlib:strDecorScheduledTasks, $projectPrefix || replace($now, '\D', '') || '.xml', $compile-request)
    let $tt                     := sm:chmod(xs:anyURI($write), 'rw-rw----')
    
    return  utilpr:getProjectRuntime($authmap, $decor, (), false())
};

(:~ Central logic for deleting environment
    @param $projectPrefix               - required. project prefix of the project to retrieve the listing for
    @param $compilationId               - optional. reference to a particular runtime environmnent. Required only if $download is true
    @return response
:)
declare function utilpr:deleteProjectRuntime($authmap as map(*), $projectPrefixOrId as xs:string, $compilationId as xs:string) {
    
    let $decor                  := utillib:getDecor($projectPrefixOrId)
    let $projectPrefix          := $decor/project/@prefix
    
    let $check                  :=
    if (decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-PROJECT)) then () else (
            error($errors:FORBIDDEN, 'User ' || $authmap?name || ' does not have sufficient permissions to create a runtime version of project ' || $projectPrefixOrId || '. You have to be an active author in the project.')
    )
    
    let $check                  :=
        if (count($projectPrefix) = 1) then () else (
            error($errors:BAD_REQUEST, 'Project parameter ' || $projectPrefixOrId || ' SHALL refer to exactly one project. Found: ' || count($decor))
        )
    
    let $part1                  := concat('xmldb:exist://', $setlib:strDecorVersion, '/', substring($projectPrefix, 1, string-length($projectPrefix) - 1), '/development/')
    let $tmp1                   := 
        if (xmldb:collection-available($part1)) then (
            if (doc-available(concat($part1, $projectPrefix, $compilationId, '.xml'))) then xmldb:remove($part1, concat($projectPrefix, $compilationId, '.xml')) else (),
            if (xmldb:collection-available(concat($part1, $compilationId))) then xmldb:remove(concat($part1, $compilationId)) else ()
        )
        else () 
    
    let $part1                  := collection($setlib:strDecorScheduledTasks)/compile-request[@for = $projectPrefix][@as = $compilationId]
    let $tmp3                   := if ($part1) then xmldb:remove(util:collection-name($part1), util:document-name($part1)) else ()

    return ()
};

(: =======================                           RUNTIME END                                                      ======================== :)

(: =======================                           CHECK START                                                      ======================== :)

(:~ Central logic for retrieving a projects consistency check results
    @param $projectPrefixOrId       - required path part which may be its prefix or its oid
    @return check results
    @since 2021-01-19
:)
declare function utilpr:getProjectCheck($projectPrefixOrId as xs:string, $datesOnly as xs:boolean) as element(list) {

    let $decor                  := utillib:getDecor($projectPrefixOrId)
    
    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, 'Project with prefix or id ''' || $projectPrefixOrId || ''' does not exist.')
        )
    
    let $projectPrefix          := $decor/project/@prefix
    let $results                := doc(setlib:strProjectDevelopmentDoc($projectPrefix, false()))/*
    let $requests               := collection($setlib:strDecorScheduledTasks)/projectcheck-request[@for = $projectPrefix] 
  
    let $current                := count($results)
    let $total                  := count($requests | $results)
    let $allcnt                 := $total
    
    let $results                := 
            if ($datesOnly) then (
                for $request in $requests
                order by $request/@on descending
                return
                    <report checked="false">
                    {
                        $request/@compiled, 
                        $request/@busy, 
                        $request/@progress, 
                        $request/@progress-percentage
                    }
                    </report>
            )
            else $results   
     
     return 
        <list artifact="REPORTS" current="{$current}" total="{$total}" all="{$allcnt}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
           $results
        }
        </list>
};

(:~ Central logic for for checking a projects consistency
    @param                          - $projectPrefixOrId required path part which may be its prefix or its oid
    @since 2021-01-19
:)
declare function utilpr:postProjectCheck($authmap as map(*), $projectPrefixOrId as xs:string, $data as element()) {

    let $decor                  := utillib:getDecor($projectPrefixOrId)
    let $projectPrefix          := $decor/project/@prefix
    
    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, 'Project with prefix or id ''' || $projectPrefixOrId || ''' does not exist.')
        )
    
    let $check                  :=
        if (decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-PROJECT)) then () else (
            error($errors:FORBIDDEN, 'User ' || $authmap?name || ' does not have sufficient permissions to check the project ' || $projectPrefixOrId || '. You have to be an active author in the project.')
        )
    
    let $doCompile              := $data/@compile = 'true'
    let $filters                := $data/filters
    let $filters                := if ($decor and $doCompile) then complib:getFinalCompilationFilters($decor, complib:getCompilationFilters($decor, $filters)) else ()
    let $now                    := substring(string(current-dateTime()), 1, 19)
    let $stamp                  := util:uuid()
    
    let $projectcheck-request   :=  
        <projectcheck-request uuid="{$stamp}" for="{$projectPrefix}" on="{current-dateTime()}" as="{$stamp}" by="{$authmap?name}" 
                             language="*" testfilters="false" runtimeonly="false" forcecompile="false" development="false" 
                             compile="{$doCompile}" progress="Added to process queue ..." progress-percentage="0">
        {
            if ($filters) then 
                attribute filterlabel {($filters/@label, $filters/@id)[1]} |
                attribute transactions {$filters/transaction/concat(@ref, '--', @flexibility)}
            else (),
            $filters
        }
        </projectcheck-request>
    
    let $write                  := xmldb:store($setlib:strDecorScheduledTasks, $projectPrefix || replace($now, '\D', '') || '.xml', $projectcheck-request)
    let $tt                     := sm:chmod(xs:anyURI($write), 'rw-rw----')

    return utilpr:getProjectCheck($projectPrefix, true())
};

(: =======================                           CHECK END                                                        ======================== :)

(: =======================                    INSTANCE VALIDATION START                                               ======================== :)

(:~ Central logic for validating an incoming instance against some project transaction
    (the base64 instance says: <instance>This is a test</instance>)
    
    <validate-request transaction="[uuid]">
        <file name="LogoTest.png" size="2060" type="application/xml" base64="data:application/xml;base64,PGluc3RhbmNlPlRoaXMgaXMgYSB0ZXN0PC9pbnN0YW5jZT4="/>
    </validate-request>
:)
declare function utilpr:projectInstanceValidation($projectPrefixOrId as xs:string, $data as element(validate-request)) as element(report) {
    
    (: check parameter project :)
    let $decor                  := utillib:getDecor($projectPrefixOrId)
    
    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, 'Project with prefix or id ''' || $projectPrefixOrId || ''' does not exist.')
        )
    
    let $projectPrefix          := $decor/project/@prefix
    let $schref                 := $data/@transaction
    let $compiledF              := $setlib:colDecorVersion//compiled/dir/resource[@ref=$schref]
    
    let $check                  :=
        if ($compiledF) then () else (
            error($errors:BAD_REQUEST, 'Project ' || $projectPrefixOrId || ' does not have a transaction associated with id ' || $schref)
        )
        
    let $mediatype              := $data/file/@type
    let $check                  :=
        if ($mediatype = ('application/xml', 'text/xml')) then () else (
            error($errors:BAD_REQUEST, 'Validation of file type ' || $mediatype || ' is not supported. Supported is application.xml or text/xml')
        )
    
    let $schematron             := if (empty($compiledF)) then '' else $compiledF/@path
    let $svrlfile               := replace($schematron, 'sch$', 'xsl')
    let $svrl                   := 
        if (doc-available($svrlfile)) then doc($svrlfile) else (
            error($errors:SERVER_ERROR, 'Project ' || $projectPrefixOrId || ', id ' || $schref || ' schematron ' || $compiledF/@name || 
                  ' does not have a matching SVRL file ending in .xsl. This should have been created in the runtime creation process.')
        )
    
    let $tmp                    := if ($data/file/@base64[starts-with(., 'data:')]) then substring-after($data/file/@base64, 'base64,') else $data/file/@base64
    let $tmp                    := util:base64-decode($tmp)
    (:Hack alert: upload fails when content has UTF-8 Byte Order Marker. the UTF-8 representation of the BOM is the byte sequence 0xEF,0xBB,0xBF:)
    let $filecontent            := if (string-to-codepoints(substring($tmp,1,1))=65279) then substring($tmp,2) else $tmp
    
    (: must store the document because of the crappy @attribute transformation bug in exist :)
    let $input-coll             := string-join(tokenize($schematron, '/')[not(position()=last())], '/')
    let $testxml                := util:uuid() || '.xml'
    let $inputfile              := xmldb:store($input-coll, $testxml, $filecontent)
    let $filecontent            := doc($input-coll || '/' || $testxml)
    (: :)
    
    (: CDA schema (if input is a ClinicalDocument :)
    let $baseCDAXSD             := '/db/apps/hl7/CDAr2/schemas_codeGen_flat/CDA.xsd'

    (: prepare for the use of fn:transform :)
    let $serialization-options    := map{
                                        "method": "xml",
                                        "media-type": "text/xml",
                                        "omit-xml-declaration": true(),
                                        "indent": false()
                                    }
    let $serialization-options    :=  "method=xml media-type='text/xml' omit-xml-declaration=no indent=no"           
    let $exist-parameters         := map:merge(
                                        map:entry(xs:QName("exist:stop-on-error"), "yes")
                                    )
    let $exist-parameters         := <parameters><param name="exist:stop-on-error" value="yes"/></parameters>
     
    return
        if (empty($filecontent)) then (
            <report at="{current-dateTime()}">
                <error>Missing input file</error>
                <request>{$filecontent}</request>
            </report>
        )
        else 
        if (string-length($schematron)=0) then (
            <report at="{current-dateTime()}">
                <error>Cannot find schematron package {$schref} {$compiledF}</error>
                <request>{$compiledF}</request>
            </report>
        )
        else (
            <report at="{current-dateTime()}" isCda="{exists($filecontent/hl7:ClinicalDocument)}" schema-path="{$baseCDAXSD}" schematron-path="{$schematron}" transaction="{$schref}">
                <schema>
                {
                    if (empty(doc($baseCDAXSD))) then
                        <report>
                            <status>invalid</status>
                            <duration unit="msec">0</duration>
                            <message level="Warning" line="1" column="1">+++ Validating against schema failed because the CDA schema cannot be found. Please (let) install the package "HL7 - CDA Release 2 XML-materials" on the server.</message>
                        </report>
                    else try { 
                        (: validate against CDA schema if needed :)
                        (:
                        <report>
                          <status>invalid</status>
                          <duration unit="msec">290</duration>
                          <message level="Error" line="10" column="67">cvc-complex-type.2.4.a: Invalid content was found starting with element '{"urn:hl7-org:v3":typerId}'. One of '{"urn:hl7-org:v3":realmCode, "urn:hl7-org:v3":typeId}' is expected.</message>
                        </report>
                        :)
                        if ($filecontent/hl7:ClinicalDocument) then 
                            validation:jaxv-report($filecontent, doc($baseCDAXSD))
                        else (
                            <report><status>valid</status><duration unit="msec">0</duration><message level="Error" line="1" column="1">XML Schema validation only implemented for HL7 ClinicalDocument</message></report>
                        )
                    }
                    catch * { 
                        <report><status>invalid</status><duration unit="msec">0</duration><message level="Error" line="1" column="1">+++ Validating against schema failed (0): {$err:code}: {$err:description}</message></report>
                    }
                }
                </schema>
                <schematron>
                {
                    (: validate against schematron :)
                    try {
                        let $resulttransform            := transform:transform($filecontent, $svrl, $exist-parameters)
                        (:
                        let $resulttransform            :=
                                fn:transform(map{
                                "source-node": $filecontent,
                                "stylesheet-node": $svrl,
                                "base-output-uri": $input-coll,
                                "serialization-params": $serialization-options,
                                "stylesheet-params": $exist-parameters,
                                "cache": false(),
                                "enable-messages": true()
                            })?output
                        :)

                        return (
                            <report>
                                <status rulescnt="{count($svrl//svrl:failed-assert)}">
                                {
                                    if ($resulttransform/svrl:failed-assert[@role='error'] | $resulttransform/svrl:failed-assert[empty(@role)])
                                    then 'invalid'
                                    else if ($resulttransform/svrl:failed-assert[@role='warning'] | $resulttransform/svrl:successful-report)
                                    then 'warning'
                                    else if ($resulttransform/svrl:failed-assert[@role='hint'] | $resulttransform/svrl:successful-report)
                                    then 'info'
                                    else 'valid'
                                }
                                </status>
                                <message>
                                {
                                    utillib:strip-namespace-in-svrl-locations($resulttransform)
                                }
                                </message>
                                <x>{$resulttransform}</x>
                            </report>
                        )
                    }
                    catch * {
                        <report>
                            <status>invalid</status>
                            <error>+++ Validating against schematron failed ({$err:code}): {$err:description}</error>
                        </report>
                    }
                }
                </schematron>
                <file>{fn:serialize($filecontent)}</file>
            </report>
        )
};

(: =======================                    INSTANCE VALIDATION END                                                 ======================== :)

(: =======================                          FILTERS START                                                     ======================== :)

(:~ Central logic for updating project filter settings
    @param $authmap                 - required. Map derived from token
    @param $projectPrefixOrId       - required. DECOR project id or prefix
    @param $data                    - required. DECOR xml element parameter elements each containing RFC 6902 compliant contents
    @return filters object as xml with json:array set on elements
:)
declare function utilpr:patchProjectFilters($authmap as map(*), $projectPrefixOrId as xs:string, $data as element(parameters)) {

    let $decor                  := utillib:getDecor($projectPrefixOrId)
    let $storedFilters          := complib:getCompilationFilterSet($decor)
    let $projectPrefix          := $decor/project/@prefix
    
    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, 'Project with prefix or id ''' || $projectPrefixOrId || ''' does not exist.')
        )
    
    let $check                  :=
        if (decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-PROJECT)) then () else (
            error($errors:FORBIDDEN, 'User ' || $authmap?name || ' does not have sufficient permissions to modify filters of project ' || $projectPrefix || '. You have to be an active decor-admin author in the project.')
        )
    
    let $check                  := utilpr:checkProjectFiltersParameters($data, $storedFilters, $projectPrefix)
    
    let $updatePreparation      := complib:updateCompilationFilterSet($decor, $storedFilters)
    
    return utilpr:patchProjectFiltersParameters($data, $decor)
};

(: =======================                          FILTERS END                                                       ======================== :)

(: =======================                  EXTRA CHECK PARAMETERS START                                              ======================== :)

(:~ Central logic for getting project extra checks. This includes checks from decor/core/DECOR-optional-checks.sch. This may also include any check stored 
at project level. This feature is not documented in any way, is discouraged for widespread use and can only be added by someone with 
direct database access. Checks added this way are marked with readonly=true and do not have an id :)

declare function utilpr:getProjectExtraCheckParameters($projectPrefixOrId as xs:string) as element(checks) {

    let $decor                  := utillib:getDecor($projectPrefixOrId)
    let $projectPrefix          := $decor/project/@prefix
    
    let $check                  :=
        if (empty($decor)) then
            error($errors:BAD_REQUEST, 'Parameter project ' || $projectPrefixOrId || ' does not lead to a DECOR project.')
        else
        if (count($decor) = 1) then () else (
            error($errors:SERVER_ERROR, 'Parameter project ' || $projectPrefixOrId || ' leads to multiple (' || count($decor) || ') DECOR projects. Contact your system administrator.')
        )
    
    let $projectChecks          := collection(setlib:strProjectDevelopment($projectPrefix))//@optionalChecks[1]
    let $optionalCheckFile      := $setlib:strDecorCore || '/DECOR-optional-checks.sch'
    let $optionalChecks         := if (doc-available($optionalCheckFile)) then doc($optionalCheckFile) else ()
    let $projectSchematronFile  := setlib:strProjectDevelopment($projectPrefix) || $projectPrefix || 'checks.sch'
    let $projectSchematron      := if (doc-available($projectSchematronFile)) then doc($projectSchematronFile) else ()
    let $checks                 := tokenize($projectChecks, ' ')
    
    return
            <checks>
            {
                for $pattern in $optionalChecks//sch:pattern
                return
                    <pattern on="{$pattern/@id = $checks}">
                    {
                        $pattern/@id
                    }
                        <title>{$pattern/sch:title/text()}</title>
                    </pattern>
                ,
                for $pattern in $projectSchematron//sch:pattern
                return
                    <pattern on="true" readonly="true">
                    {
                        $pattern/@id
                    }
                        <title>{$pattern/sch:title/text()}</title>
                    </pattern>
            }
            </checks>
};

(:~ Central logic for updating project extra checks. This includes checks from decor/core/DECOR-optional-checks.sch. This may also include any check stored 
at project level. This feature is not documented in any way, is discouraged for widespread use and can only be added by someone with 
direct database access. Checks added this way are marked with readonly=true and do not have an id :)
declare function utilpr:putProjectExtraCheckParameters($authmap as map(*), $projectPrefixOrId as xs:string, $data as element(checks)) {

    let $decor                  := utillib:getDecor($projectPrefixOrId)
    let $projectPrefix          := $decor/project/@prefix
    
    let $check                  :=
        if (empty($decor)) then
            error($errors:BAD_REQUEST, 'Parameter project ' || $projectPrefixOrId || ' does not lead to a DECOR project.')
        else
        if (count($decor) = 1) then () else (
            error($errors:SERVER_ERROR, 'Parameter project ' || $projectPrefixOrId || ' leads to multiple (' || count($decor) || ') DECOR projects. Contact your system administrator.')
        )
    let $check                  :=
        if (decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-RULES)) then () else (
            error($errors:FORBIDDEN, 'User ' || $authmap?name || ' does not have sufficient permissions to modify project extra parameters in project ' || $projectPrefix || '. You have to be an active author in the project.')
        )
    
    let $optionalCheckFile      := $setlib:strDecorCore || '/DECOR-optional-checks.sch'
    let $optionalChecks         := if (doc-available($optionalCheckFile)) then doc($optionalCheckFile) else ()    
    let $editedChecks           := $optionalChecks//sch:pattern[@id = $data/pattern[@on = 'true']/@id] ! ./@id
    let $checkFile              := $projectPrefix || 'check-config.xml'
    
    let $projectDevelopmentColl := setlib:strProjectDevelopment($projectPrefix)
    let $make                   := xmldb:create-collection($setlib:strDecorVersion, replace($projectDevelopmentColl, $setlib:strDecorVersion, ''))
    let $save                   := xmldb:store($make, $checkFile, <config optionalChecks="{$editedChecks}"/>)
    let $save                   := sm:chmod(xs:anyURI($save), 'rw-rw-r--')

    return ()
};

(: =======================                  EXTRA CHECK PARAMETERS END                                                ======================== :)

(: =======================                      PUBLICATION START                                                     ======================== :)

(:~ Central logic for retrieving DECOR project releases or versions (publications) based on $projectPrefixOrId
    @param $project                 - required path part which may be its prefix or its oid
    @param $language                - optional string parameter to return certain information with. Defaults for project default language
    @return project as JSON object
    @since 2020-05-03
:)
declare function utilpr:getProjectPublicationList($projectPrefixOrId as item(), $effectiveDate as xs:string?) as element(list) {
    
    let $decor                  := utillib:getDecor($projectPrefixOrId)
    
    let $check                  :=
        if (empty($decor)) then
            error($errors:BAD_REQUEST, 'Parameter project ' || $projectPrefixOrId || ' does not lead to a DECOR project.')
        else
        if (count($decor) = 1) then () else (
            error($errors:SERVER_ERROR, 'Parameter project ' || $projectPrefixOrId || ' leads to multiple (' || count($decor) || ') DECOR projects. Contact your system administrator.')
        )
    
    let $prefix                 := $decor/project/@prefix
    let $pprefix                := replace($prefix,'-$','')
    
    let $results                := 
        for $r in $decor/project/release | $decor/project/version | ($setlib:colDecorVersion//project[@prefix = $prefix][ancestor::decor[@versionDate = 'development'][@language = '*']]/release)[1]
        let $pub-request        := if ($r[self::release]) then collection($setlib:strDecorScheduledTasks)/publication-request[@on = $r/@date] else ()
        (: find out whether there is already a releases / version directory with a process status in publication-completed.xml :)
        let $dsuffix            := replace($r/@date, '[:\-]', '')
        let $strVersion         := $setlib:strDecorVersion || '/' || $pprefix || '/version-' || $dsuffix
        let $strComplete        := $prefix || $dsuffix || '-publication-completed.xml'
        let $strProcess         := $strVersion || '/' || $strComplete
        let $withRequest        := count(collection($strVersion)//publication/request[@status='OK'])
        let $adramprocess       := if (doc-available($strProcess)) then doc($strProcess)/publication else ()
        order by $r/@date descending
        return
            <version release="{name($r) = 'release'}">
            {
                attribute date {($r/ancestor::decor/@versionDate, $r/@date)[1]},
                $r/(@* except (@date | @release | @busy | @progress | @progress-percentage)),
                $pub-request[1]/(@busy | @progress | @progress-percentage),
                attribute {'publicationrequests'} { $withRequest },
                if ($r/ancestor::decor[@versionDate = 'development']) then
                    attribute lastModifiedDate {$r/@date}
                else (),
                $adramprocess,
                for $n in $r/node()
                return
                    if (name($n) = 'note') then element desc {$n/@*, $n/node()} else $n
            }
            </version>
    
    let $allcnt               := count($results)
    let $total                := count($results)
    
    let $results              := if (empty($effectiveDate)) then $results else $results[@date = $effectiveDate]
    let $current              := count($results)
    
    return
        <list artifact="VERSIONS" current="{$current}" total="{$total}" all="{$allcnt}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            utillib:addJsonArrayToElements($results)
        }
        </list>
};

(:~ Central logic for creating DECOR project release/version object
    @param $bearer-token             - required. provides authorization for the user. The token should be on the X-Auth-Token HTTP Header
    @param $project                  - required. path part which may be its prefix or its oid
    @param $request-body             - required. json body containing the updated release/version
    @return project structure with the persisted release/version
    @since 2020-05-03
:)
declare function utilpr:postProjectPublication($authmap as map(*), $projectPrefixOrId as xs:string, $data as element()) {

    let $decor                  := utillib:getDecor($projectPrefixOrId)
    let $projectPrefix          := $decor/project/@prefix
    
    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, 'Project with prefix or id ''' || $projectPrefixOrId || ''' does not exist.')
        )
    
    let $check                  :=
        if (decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-PROJECT)) then () else (
            error($errors:FORBIDDEN, 'User ' || $authmap?name || ' does not have sufficient permissions to create a version of project ' || $projectPrefixOrId || '. You have to be an active author in the project.')
        )
    
    let $filters                := complib:getCompilationFilters($decor, ())
    let $filters                := complib:getFinalCompilationFilters($decor, $filters)
    (: temporary check on containedTransaction not to be published - this is also implemented in complib:getFinalCompilationFilters :)
    let $check                  := 
        if (complib:isCompilationFilterActive($filters) and $filters[transaction]) then ()
        else if ($decor//concept[containedTransaction]) then (
            error($errors:BAD_REQUEST, 'Project with prefix or id ''' || $projectPrefixOrId || ''' has at least one included transaction building block. In a later phase this will be supported for projectindex, compilations and questionnaires.')
        ) else ()
    
    let $forceRecompile         := true()
    let $testFilters            := $utilpr:TESTFILTER
    let $runtimeOnly            := false()
    let $compile-language       := ($data/compile-language | $data/version/compile-language)[. = $decor/project/name/@language]
    let $compile-language       := if (empty($compile-language)) then $decor/project/@defaultLanguage else $compile-language
    
    let $by                     := $authmap?name
    let $release                := $data/version/@release = 'true'
    let $development            := $data/version/@development = 'true'
    let $publication-request    := if ($development) then false() else ($data/version/@publication-request = 'true')
    (: 
       KH: if an IG shall be published, too, the following parameters are populated:
       @publishImplementationGuide = true 
       implementationguide/@ref and @flexibility
    :)
    let $publishIG              := $data/version/@publishImplementationGuide = 'true'
    let $implementationguide    := $data/version/implementationguide   (: with @ref and @flexibility of the chosen IG of the project :)

    let $noteOrDesc             := $data/version/desc
    
    let $timeStamp              := if ($development) then 'development' else substring(string(current-dateTime()), 1, 19)
    let $now                    := substring(string(current-dateTime()), 1, 19)
    let $projectAuthor          := $decor/project/author[@username = $by]
        
    (: store the version itself :)
    let $relvername             := if ($data/version[@release = 'true'] or $publishIG) then 'release' else 'version'
    let $versionOrRelease       := 
        element {$relvername}
        {
            attribute date {$now},
            attribute by {normalize-space(data(($projectAuthor, $authmap?name)[1]))},
            $data/version/@statusCode[. = map:keys($utillib:releasestatusmap)], 
            if ($relvername = 'release') then $data/version/@versionLabel else (),
            for $desc in $data/version/desc | $data/version/note
            let $elmname  := if ($relvername = 'release') then 'note' else 'desc'
            return 
                element {$elmname} {
                    attribute language {($desc/@language[not(. = '')] , $decor/project/@defaultLanguage)[1]},
                    attribute lastTranslated {substring(string(current-dateTime()), 1, 19)},
                    utillib:parseNode($desc)/node()
                }
        }
        
    let $updateProject           := 
        if ($development) then () else
        if ($decor/project[release | version]) 
        then update insert $versionOrRelease preceding $decor/project/(release | version)[1]
        else update insert $versionOrRelease into $decor/project
    
    (: create a version = archive only into history :)
    let $writeHistory            :=
        if ($development or $release or $publishIG) then () else (
            hist:AddHistory ($authmap?name, 'DECOR', $projectPrefix, 'version', $decor)
        )
    
    let $createRequest           :=
        if (not($release or $publishIG)) then () else (
            let $decor-params           := collection(util:collection-name($decor))/decor-parameters[util:document-name(.) = 'decor-parameters.xml']
            let $decor-parameters       := 
                if (empty($decor-params)) then
                    <decor-parameters>
                        <switchCreateSchematron1/>
                        <switchCreateSchematronWithWrapperIncludes0/>
                        <switchCreateSchematronWithWarningsOnOpen0/>
                        <switchCreateSchematronClosed0/>
                        <switchCreateSchematronWithExplicitIncludes0/>
                        <switchCreateDocHTML1/>
                        <switchCreateDocSVG1/>
                        <switchCreateDocDocbook0/>
                        <switchCreateDocPDF0/>
                        <useLocalAssets1/>
                        <useLocalLogos1/>
                        <useCustomLogo0/>
                        <useLatestDecorVersion1/>
                        <hideColumns>45gh</hideColumns>
                        <inDevelopment0/>
                        <switchCreateDatatypeChecks1/>
                        <createDefaultInstancesForRepresentingTemplates0/>
                        <!--<artdecordeeplinkprefix></artdecordeeplinkprefix>-->
                        <!--<useCustomRetrieve1 hidecolumns=""/>-->
                        <logLevel>INFO</logLevel>
                        <switchCreateTreeTableHtml1/>
                    </decor-parameters>
                else (
                    <decor-parameters> 
                    {
                        $decor-params/(* except (inDevelopment0|inDevelopment1|useLatestDecorVersion0|useLatestDecorVersion1)),
                        <inDevelopment0/>,
                        <useLatestDecorVersion1/>
                    }
                    </decor-parameters>
                )
            let $implementationGuideInfo := 
                if ($publishIG) then
                    <implementationguide>
                    {
                        attribute ref { $implementationguide/@ref },
                        attribute flexibility { $implementationguide/@flexibility },
                        (: three fixed flags, will be populated later by analyzed content of the project/scenarion publication :)
                        <fhir1/>,
                        <cda1/>,
                        <terminology1/>
                    }
                    </implementationguide>
                else ()
            
            let $stamp                  := util:uuid()
            let $publication-request    :=  
                <publication-request 
                    uuid="{$stamp}" for="{$projectPrefix}" on="{$versionOrRelease/@date}" as="{$stamp}" by="{$versionOrRelease/@by}" 
                    language="{$compile-language}" testfilters="{$testFilters}" runtimeonly="{$runtimeOnly}" 
                    forcecompile="{$forceRecompile}" development="{$development}" publication-request="{$publication-request}"
                    publishImplementationGuide="{$publishIG}" progress="Added to process queue ..." progress-percentage="0">
                {
                    if ($filters) then 
                        attribute filterlabel {($filters/@label, $filters/@id)[1]} |
                        attribute transactions {$filters/transaction/concat(@ref, '--', @flexibility)}
                    else (),
                    $versionOrRelease, 
                    $filters,
                    $implementationGuideInfo,
                    $decor-parameters
                }
                </publication-request>
            let $write                  := xmldb:store($setlib:strDecorScheduledTasks, $projectPrefix || replace($now, '\D', '') || '.xml', $publication-request)
            let $tt                     := sm:chmod(xs:anyURI($write), 'rw-rw----')

            return ()
        )
     
    return utilpr:getProjectPublicationList($projectPrefix, ())
};

(:~ Central logic for updating an existing project version|release
    @param $authmap           - required. Map derived from token
    @param $projectPrefixOrId - required. DECOR project/@id | project/@prefix to update in
    @param $data              - required. DECOR xml element parameter elements each containing RFC 6902 compliant contents
    @return project object as xml with json:array set on elements
:)
declare function utilpr:patchProjectPublication($authmap as map(*), $projectPrefixOrId as xs:string, $data as element(parameters)) {
    
    let $decor                  := utillib:getDecor($projectPrefixOrId)
    let $projectPrefix          := $decor/project/@prefix
    
    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, 'Project with prefix or id ''' || $projectPrefixOrId || ''' does not exist.')
        )
    
    let $check                  :=
        if (decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-PROJECT)) then () else (
            error($errors:FORBIDDEN, 'User ' || $authmap?name || ' does not have sufficient permissions to modify the project ' || $projectPrefixOrId || '. You have to be an active author in the project.')
        )
    
    let $check                  := utilpr:checkProjectPublicationParameters($data, $decor)
    
    let $update                 := utilpr:patchProjectPublicationParms($authmap, $data, $decor)

    return utilpr:getProjectPublicationList($projectPrefix, ())
};

(:~ Central logic for deleting a propject release/version. If the release/version does not exist, then no error is given.
    @param $authmap                 - required. Map derived from token
    @param $projectPrefix           - required. DECOR project/@prefix of project release to be deleted
    @param $effectiveDate           - required. the effectiveDate for the project release to be deleted
    @return nothing
:)
declare function utilpr:deleteProjectPublication($authmap as map(*), $projectPrefixOrId as xs:string, $effectiveDate as xs:string) {
        
    let $decor                  := utillib:getDecor($projectPrefixOrId)
    let $projectPrefix          := $decor/project/@prefix
    
    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, 'Project with prefix or id ''' || $projectPrefixOrId || ''' does not exist.')
        )
    
    let $check                  :=
        if (decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-PROJECT)) then () else (
            error($errors:FORBIDDEN, 'User ' || $authmap?name || ' does not have sufficient permissions to delete the project ' || $projectPrefixOrId || '. You have to be an active author in the project.')
        )
    
    let $releaseVersion         := $decor/project/release[@date = $effectiveDate] | $decor/project/version[@date = $effectiveDate]
    let $update                 := update delete $releaseVersion
    
    let $releaseVersion         := if (string-length($effectiveDate) gt 0) then utillib:getDecor($projectPrefix, $effectiveDate, ()) else ()
    let $update                 := if ($releaseVersion) then xmldb:remove(util:collection-name($releaseVersion[1])) else ()
    
    return ()
};

(: =======================                      PUBLICATION END                                                       ======================== :)

(: =======================                PUBLICATION PARAMETERS START                                                ======================== :)

(:~ Central logic for retrieving the decor-parameters for a project if not present a default set is returned 
    @param $project                  - required. path part which may be its prefix or its oid
:)
declare function utilpr:getProjectPublicationParameters($projectPrefixOrId as item()) {
    
    let $decor                  := utillib:getDecor($projectPrefixOrId)
    
    let $check                  :=
        if (empty($decor)) then
            error($errors:BAD_REQUEST, 'Parameter project ' || $projectPrefixOrId || ' does not lead to a DECOR project.')
        else
        if (count($decor) = 1) then () else (
            error($errors:SERVER_ERROR, 'Parameter project ' || $projectPrefixOrId || ' leads to multiple (' || count($decor) || ') DECOR projects. Contact your system administrator.')
        )
    
    let $parent                 := util:collection-name($decor)
    let $parameters             := collection(util:collection-name($decor))/decor-parameters[util:document-name(.) = 'decor-parameters.xml']
    
    return
        <publication-parameters>
        {
            (: default is false :)
            attribute switchCreateSchematron {exists($parameters/switchCreateSchematron1)}
            ,
            (: default is false :)
            attribute switchCreateSchematronWithWrapperIncludes {exists($parameters/switchCreateSchematronWithWrapperIncludes1)}
            ,
            (: default is false :)
            attribute switchCreateSchematronWithWarningsOnOpen {exists($parameters/switchCreateSchematronWithWarningsOnOpen1)}
            ,
            (: default is false :)
            attribute switchCreateSchematronClosed {exists($parameters/switchCreateSchematronClosed1)}
            ,
            (: default is false :)
            attribute switchCreateSchematronWithExplicitIncludes {exists($parameters/switchCreateSchematronWithExplicitIncludes1)}
            ,
            (: default is false :)
            attribute switchCreateDocHTML {exists($parameters/switchCreateDocHTML1)}
            ,
            (: default is true :)
            attribute switchCreateDocSVG {empty($parameters/switchCreateDocSVG0)}
            ,
            (: default is false :)
            attribute switchCreateDocDocbook {exists($parameters/switchCreateDocDocbook1)}
            ,
            (: default is true :)
            attribute useLocalAssets {empty($parameters/useLocalAssets0)}
            ,
            (: default is true :)
            attribute useLocalLogos {empty($parameters/useLocalLogos0)}
            ,
            (: default is false :)
            attribute useLatestDecorVersion {exists($parameters/useLatestDecorVersion1)}
            ,
            (: default is false :)
            attribute inDevelopment {exists($parameters/inDevelopment1)}
            ,
            (: default is true :)
            attribute switchCreateDatatypeChecks {empty($parameters/switchCreateDatatypeChecks0)}
            ,
            (: default is true :)
            attribute createDefaultInstancesForRepresentingTemplates {empty($parameters/createDefaultInstancesForRepresentingTemplates0)}
            ,
            (: default is utillib:getServerURLArt() :)
            attribute artdecordeeplinkprefix {
                if ( $parameters[artdecordeeplinkprefix castable as xs:anyURI] )
                then $parameters/artdecordeeplinkprefix
                else utillib:getServerURLArt()
            }
            ,
            (: default is 'freeze' :)
            attribute bindingBehavior {
                if ( $parameters[bindingBehavior/@valueSets] )
                then $parameters/bindingBehavior/@valueSets
                else 'freeze'
            },
            (: default is true :)
            attribute switchCreateTreeTableHtml {empty($parameters/switchCreateTreeTableHtml0)}
            ,
            (: default is project/@defaultLanguage :)
            attribute defaultLanguage {
                if ( $parameters[defaultLanguage = $decor/project/name/@language] )
                then $parameters/defaultLanguage
                else data($decor/project/@defaultLanguage)
            },
            (: special handling for switchCreateDocPDF1: turn all @include switches (chars) into element content :)
            if ($parameters[switchCreateDocPDF1]) then 
                if ($parameters/switchCreateDocPDF1/@include[not(. = '')]) then
                    for $char in distinct-values($parameters/switchCreateDocPDF1/tokenize(normalize-space(replace(@include,'(.)','$1 ')), '\s'))
                    return
                        <switchCreateDocPDF json:array="true">{$char}</switchCreateDocPDF>
                else (
                    <switchCreateDocPDF json:array="true"/>
                )
            else ()
            ,
            if ( $parameters[useCustomLogo1/@*] ) then
                <useCustomLogo>{$parameters/useCustomLogo1[1]/@*[not(. = '')]}</useCustomLogo>
            else ()
            ,
            (: special handling for switchCreateDocPDF1: turn all @include switches (chars) into element content :)
            if ($parameters[useCustomRetrieve1]) then
                for $char in distinct-values($parameters/useCustomRetrieve1/tokenize(normalize-space(replace(@hidecolumns,'(.)','$1 ')), '\s'))
                return
                    <useCustomRetrieve json:array="true">{$char}</useCustomRetrieve>
            else ()
        }
        </publication-parameters>
};

(:~ Central logic for updating project publication parameters
    @param $authmap           - required. Map derived from token
    @param $projectPrefixOrId - required. DECOR project id or prefix
    @param $data              - required. DECOR xml element parameter elements each containing RFC 6902 compliant contents
    @return filters object as xml with json:array set on elements
:)
declare function utilpr:patchProjectPublicationParameters($authmap as map(*), $projectPrefixOrId as xs:string, $data as element(parameters)) {
    
    let $decor                  := utillib:getDecor($projectPrefixOrId)
    let $projectPrefix          := $decor/project/@prefix
    
    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, concat('Project with prefix or id ''', $projectPrefixOrId, ''', does not exist.'))
        )
    let $check                  :=
        if (decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-PROJECT)) then () else (
            error($errors:FORBIDDEN, concat('User ', $authmap?name, ' does not have sufficient permissions to modify publication parameters of project ', $projectPrefix, '. You have to be an active decor-admin author in the project.'))
        )
    
    let $check                  := utilpr:checkProjectPublicationParametersParameters($data, $decor)
    
    let $storedParameters       := collection(util:collection-name($decor))/decor-parameters[util:document-name(.) = 'decor-parameters.xml']
    let $storedParameters       := 
        if ($storedParameters) then $storedParameters else (
            let $ttt            := xmldb:store(util:collection-name($decor), 'decor-parameters.xml', <decor-parameters/>)
            let $tt             := sm:chmod(xs:anyURI($ttt), 'rwsrwsr--')
            return doc($ttt)/decor-parameters
        )
    
    let $update                 := utilpr:patchProjectPublicationParametersParameters($data, $storedParameters)
    
    let $parameterDoc           := xmldb:store(util:collection-name($decor), 'decor-parameters.xml', utilpr:handlePublicationParameters($storedParameters))
    
    return doc($parameterDoc)/decor-parameters
};

(:~ Central logic for retrieving decor-parameters object, suitable for creation of a new version/release. Included is a skeleton release note that 
    may be updated before submission. This skeleton is based on issues changed since a given date. If you do not specify a date, 
    the latest available version or release is assumed.
    @param $bearer-token             - required. provides authorization for the user. The token should be on the X-Auth-Token HTTP Header
    @param $project                  - required. path part which may be its prefix or its oid
    @param $effectiveDate            - required. the date (for the release/version) to use as basis
:)
declare function utilpr:getProjectPublicationNotes($authmap as map(*), $projectPrefixOrId as xs:string, $effectiveDate as xs:string?) {
    
    let $decor                  := utillib:getDecor($projectPrefixOrId)
    let $projectPrefix          := $decor/project/@prefix
    let $language               := $decor/project/@defaultLanguage
    
    let $check                  :=
        if (empty($decor)) then
            error($errors:BAD_REQUEST, 'Parameter project ' || $projectPrefixOrId || ' does not lead to a DECOR project.')
        else
        if (count($decor) = 1) then () else (
            error($errors:SERVER_ERROR, 'Parameter project ' || $projectPrefixOrId || ' leads to multiple (' || count($decor) || ') DECOR projects. Contact your system administrator.')
        )
    
    let $decorSchemaTypes       := utillib:getDecorTypes()
    
    let $moduleNS               := xs:anyURI('http://art-decor.org/ns/api/issue')
    let $modulePaths            := '../issue-api.xqm'
    
    let $module                 := load-xquery-module($moduleNS, map{'location-hints': $modulePaths})
    
    let $function1              := utilpr:function-lookup($module, QName($moduleNS, 'getIssueMeta'), 7)
    
    let $currentUser            := $authmap?name
    let $currentUserDisplayName := try {utiluser:getUserDisplayName($currentUser)} catch * {$currentUser}
    let $currentUserName        := if (string-length($currentUserDisplayName)=0) then $currentUser else $currentUserDisplayName
    
    let $compileLanguages       := string-join($decor/project/name/@language,' ')
    
    let $lastProjectDate        := utillib:parseAsDateTime($effectiveDate)
    let $lastProjectDate        := 
        if (empty($lastProjectDate)) then
            max(($decor/project/version/xs:dateTime(@date),$decor/project/release/xs:dateTime(@date)))
        else (
            $lastProjectDate
        )
    let $lastReleaseNote        := 
        ($decor/project/release[@date = $lastProjectDate], $decor/project/version[@date = $lastProjectDate])[1]
    
    let $includeSubscriptionInfo    := false()
    let $includeObjects         := false()
    let $includeEvents          := true()
    
    let $issueStatusMap         := 
        map:merge(
            for $k in map:keys($utillib:issuestatusmap)
            return
                map:entry($k, $decorSchemaTypes//IssueStatusCodeLifeCycle/*[@value=$k]/(label[@language=$language], label[@language='en-US'], label)[1])
        )
    
    let $issueLink              := $utillib:strAD3ServerURL || '#/' || $projectPrefix || '/issues/issues/'
    
    return
        <decor-parameters development="false" compile="true" publication-request="false">
	    {
	         for $lang in distinct-values($decor/project/name/@language)
	         order by $lang
	         return <compile-language>{$lang}</compile-language>
	    
	    }
            <version release="false" date="{substring(string(current-dateTime()), 1, 19)}" statusCode="draft">
            {
                if (string-length($currentUserName) = 0) then () else attribute by {$currentUserName}
            }
            {
                for $lang in distinct-values($decor/project/name/@language)
                let $strChangedSince  :=
                    switch ($lang)
                    case 'nl-NL' return 'Gewijzigde issues sinds'
                    case 'de-DE' return 'Geänderte Probleme seit'
                    default return 'Changed issues since'
                let $strNoChanges     :=
                    switch ($lang)
                    case 'nl-NL' return 'Er zijn geen wijzigingen in issues'
                    case 'de-DE' return 'Es gibt keine Änderungen in issues'
                    default return 'There have been no changes to issues'
                let $strSince   :=
                    switch ($lang)
                    case 'nl-NL' return 'sinds'
                    case 'de-DE' return 'seit'
                    default return 'since'
      	        order by $lang
      	        return 
                <desc language="{$lang}">
                {
                    let $issues :=
                        for $issue in $decor/issues/issue
                        let $meta           := $function1($authmap, $issue, $includeSubscriptionInfo, $includeObjects, $includeEvents, $decor/project/author, $projectPrefix)
                        let $issueId        := $issue/@id
                        let $issueName      := $issue/@displayName
                        let $issueStatus    := (map:get($issueStatusMap, string($meta/@currentStatusCode)), $meta/@currentStatusCode)[1]
                        return
                            if (empty($lastProjectDate) or $meta/xs:dateTime(@lastDate) gt $lastProjectDate) then (
                                <li>
                                    <div class="node-issue-{data($meta/@currentStatusCode)}">
                                    {
                                        'Issue ', 
                                        <a href="{$issueLink || $issueId}" target="_blank" rel="noopener noreferrer nofollow">{tokenize($issueId,'\.')[last()]}</a>,
                                        ' - ',
                                        data($issueStatus),
                                        ' - ',
                                        data($meta/@lastDate),
                                        ' - "',
                                        data($issueName),
                                        '":'

                                    }
                                    </div>
                                    <div style="padding: 10px;">{$issue/tracking[@effectiveDate = max($issue/tracking/xs:dateTime(@effectiveDate))]/desc[1]/node()}</div>
                                </li>
                            ) else ()
                   
                    return
                        if ($issues) then (
                            if (empty($lastProjectDate)) then () else ( 
                                <div>{$strChangedSince, $lastProjectDate, if ($lastReleaseNote/@versionLabel) then '-' else (), data($lastReleaseNote/@versionLabel)}</div>
                            )
                            ,
                            <ul>{$issues}</ul>
                        ) else (
                            <div>{$strNoChanges, if (empty($lastProjectDate)) then () else ($strSince, ($effectiveDate, $lastProjectDate)[1])}</div>
                        )
                }
                </desc>
            }
            </version> 
        </decor-parameters>
};

(: =======================                PUBLICATION PARAMETERS END                                                  ======================== :)

(: =======================                   ADA ENVIRONMENT START                                                    ======================== :)

declare function utilpr:getDecorProjectADAList($projectPrefixOrId as xs:string) as element(list) {
    
    let $decor          := utillib:getDecor($projectPrefixOrId)
    let $language       := $decor/project/@defaultLanguage
    let $art-decor-url  := utillib:getServerURLArt()
    (:
    To build the links, all you need is '$url-art-decor-deeplinkprefix || @xforms' as url and xformsName as display text
    
    <app app="mp-mp9" 
         xforms="ada-data/projects/mp-mp9/views/medicatieproces_9_index.xhtml" 
         xformsName="mp-mp9 [Medicatieproces 9 Index]"
         admin="index-admin.xquery?app=mp-mp9&amp;language=nl-NL"
         url="$art-decor-url || @xforms"
         admin-url="$art-decor-url || '../ada/modules/' || @admin">
        <view transactionId="2.16.840.1.113883.2.4.3.11.60.20.77.4.138" transactionEffectiveDate="2016-07-13T09:29:58"/>
        <view transactionId="2.16.840.1.113883.2.4.3.11.60.20.77.4.107" transactionEffectiveDate="2016-04-13T17:06:07"/>
        <view transactionId="2.16.840.1.113883.2.4.3.11.60.20.77.4.148" transactionEffectiveDate="2016-11-08T10:34:41"/>
        <view transactionId="2.16.840.1.113883.2.4.3.11.60.20.77.4.104" transactionEffectiveDate="2016-03-23T16:54:50"/>
        <view transactionId="2.16.840.1.113883.2.4.3.11.60.20.77.4.95" transactionEffectiveDate="2015-12-01T10:32:15"/>
        <view transactionId="2.16.840.1.113883.2.4.3.11.60.20.77.4.131" transactionEffectiveDate="2016-07-12T11:39:14"/>
        <view transactionId="2.16.840.1.113883.2.4.3.11.60.20.77.4.102" transactionEffectiveDate="2016-03-23T16:32:43"/>
    </app>
    <xforms:trigger ref=".[@xforms]" appearance="minimal">
        <xforms:label ref="@xformsName"/>
        <xforms:load ev:event="DOMActivate" resource="{concat('/', @xforms)}" show="new"/>
    </xforms:trigger>
    :)
    let $ada-apps       := if ($decor) then ada:getApplications((), $language) else ()
    let $results        :=
        for $ada-app in $ada-apps
        return
            if ($decor//transaction[@id = $ada-app/view/@transactionId]) then 
                element {name($ada-app)} {
                    $ada-app/(@* except (@url|@admin-url)),
                    if ($ada-app[@xforms]) then attribute url {$art-decor-url || $ada-app/@xforms} else (),
                    if ($ada-app[@xforms]) then attribute admin-url {$art-decor-url || '../ada/modules/' || $ada-app/@admin} else (),
                    $ada-app/node()
                }
            else ()
    
    let $count          := count($results)
    let $max            := $count
    let $allcnt         := count($ada-apps)
    
    return
        <list artifact="ADA" current="{if ($count le $max) then $count else $max}" total="{$count}" all="{$allcnt}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            subsequence($results, 1, $max)
        }
        </list>
};

(:~ create adaprojectupdate-request file for the scheduler to update an ADA project with :)
declare function utilpr:postDecorProjectADAUpdate($authmap as map(*), $projectPrefixOrId as xs:string, $app as xs:string) {

    let $decor                  := utillib:getDecor($projectPrefixOrId, (), ())
    let $projectPrefix          := $decor/project/@prefix
    
    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, concat('Project with prefix or id ''', $projectPrefixOrId, ''', does not exist.'))
        )
    
    let $appdefcol              := ada:getUri($app, 'definitions')
    let $check                  :=
        if (xmldb:collection-available($appdefcol)) then () else (
            error($errors:BAD_REQUEST, 'ADA appp ' || $app || ' does not exist (yet)')
        )
    
    let $check                  :=
        if (decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-PROJECT)) then () else (
            error($errors:FORBIDDEN, concat('User ', $authmap?name, ' does not have sufficient permissions to update ADA project ', $app, ' for decor project ', $projectPrefix, '. You have to be an active decor-admin author in the project.'))
        )
    
    let $check                  :=
        for $xsl in $utilpr:adacorexsls
        return
            if (doc-available($utilpr:adacorexsldir || '/' || $xsl)) then () else (
                error($errors:SERVER_ERROR, 'ADA Core XSL ' || $xsl || ' is missing. Alert your administrator')
            )
    
    let $by                     := $authmap?name
    let $stamp                  := util:uuid()
    let $now                    := substring(string(current-dateTime()), 1, 19)
        
    let $updateRequest          :=
        <adaprojectupdate-request uuid="{$stamp}" for="{$projectPrefix}" on="{$now}" as="{$stamp}" by="{$by}" app="{$app}" progress="Added to process queue ..." progress-percentage="0"/>
    let $write                  := xmldb:store($setlib:strDecorScheduledTasks, $projectPrefix || 'ada-' || $app || '-' || replace($now, '\D', '') || '.xml', $updateRequest)
    let $tt                     := sm:chmod(xs:anyURI($write), 'rw-rw----')

    return ()
};   

(: =======================                   ADA ENVIRONMENT END                                                    ======================== :)

(: =======================                     CHANGE ID START                                                      ======================== :)

(:~ Central logic for function to use as a pre-flight before changing the ID of an artifact: get usage list of the original $id in project based on $projectPrefixOrId. 
    @param $projectPrefixOrId       - required path part which may be its prefix or its oid
    @param $artifact                - required path part being the artifact in question: valueSet template codeSystem conceptMap questionnaires profile.
    @param $id                      - required path part being the id of the artifact in question
    @param $effectiveDate           - required path part being the effectiveDate of the artifact in question
    @param $newid                   - required path part being the planned/desired id of the artifact in question after change
    @return list as JSON object with zero to many artifact where $id is used with short descriptions to display as the result of the pre-flight
    GET /project/{project}/{artifact}/{id}/{effectivedate}/$change-id/{newid}
    @since 2024-04-24
:)
declare function utilpr:getChangeProjectArtifactIdEffects($authmap as map(*)?, $projectPrefixOrId as xs:string, $artifactType as xs:string, $artifactId as xs:string, $artifactEffectiveDate as xs:string, $newId as xs:string, $action as xs:string) as element(list){
    
    let $decor                  := utillib:getDecor($projectPrefixOrId)
    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, concat('Project with prefix or id ''', $projectPrefixOrId, ''', does not exist.'))
        )
    let $check                  :=    
        if (count($decor) gt 1) then
            error($errors:SERVER_ERROR, concat("Found multiple projects for project '", $projectPrefixOrId, "'. Expected 0..1. Alert your administrator as this should not be possible."))
        else ()
        
    (: check editor rights if needed, ie if action is 'change', pass if action is 'check' :)
    let $check                  :=
        if ($action = 'check') then () else
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    let $check                  :=
        if ($action = 'check') then () else
        if (decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-PROJECT)) then () else (
            error($errors:FORBIDDEN, concat('User ', $authmap?name, ' does not have sufficient permissions to modify ids in project ', $projectPrefixOrId, '. You have to be an active author in the project.'))
        )

    let $find                   := $decor//*[@id=$artifactId][@effectiveDate=$artifactEffectiveDate][not(name()='object')]
    
    let $newIdInUseCount        := count($decor//*[@id=$newId])
        
    let $usedIn                 := if (empty($find)) then () else $decor//*[$artifactId = (@*)]
    let $count                  := count($usedIn)
    
    (: some last checks :)
    
    let $check                  :=
        if (empty($find)) then (
            error($errors:BAD_REQUEST, concat("Artifact with id '", $artifactId, " as of ", $artifactEffectiveDate,
              "' not found in project '", $projectPrefixOrId, "' (expected exactly 1)."))
        )
        else ()
        
    let $check                  :=
        if (count($find) gt 1) then (
            error($errors:BAD_REQUEST, concat("Found multiple artifacts with id '", $artifactId, "' (expected exactly 1) in project '", $projectPrefixOrId, "'."))
        )
        else ()
        
    let $check                  :=
        if (not(($find/name())[1] = $artifactType)) then (
            error($errors:BAD_REQUEST, concat("Artifact with id '", $artifactId, "' is of a different type (", ($find/name())[1], ") than specified type parameter (", $artifactType, ")."))
        ) else ()
        
    (: if requested (action = 'change') do the ID change of the artefact :)
    let $stored   := $find/@id
    let $new      := $newId
    let $update                 :=
        if ($action = 'change') then (
            (: we know that $find points to exactly the single artifact where the id change is requested, go ahead :)
            if ($stored) then update replace $stored with $new else ()
        ) else ()
    
    return
        <list artifact="IDUSAGE" all="{$count}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            if ($action = 'change') then attribute { 'changed' } { '1' } else (),
            attribute { 'artifactId' } { $artifactId },
            attribute { 'artifactEffectiveDate' } { $artifactEffectiveDate },
            attribute { 'newIdInUseCount' } { $newIdInUseCount },
            for $a in $usedIn
            let $revp := reverse($a/ancestor::*)
            let $itemname := name($a)
            let $itemtype := if (count($revp) > 2) then $revp[last()-2]/name() else $itemname
            return
                <item xmlns:json="http://www.json.org">
                {
                    attribute { 'name' } { $itemname },
                    for $b in $a/@*
                    return
                        (
                            if ($b = $artifactId)
                            then attribute { 'attribute' } { name($b) }
                            else ()
                        ),
                    attribute { 'path' } { string-join($a/ancestor::*/name(), '.') },
                    attribute { 'artifact' } { $itemtype },
                    if ($a/name() = ('valueSet', 'template')) then (
                            (: an element with the id in question :)
                            attribute { 'id' } { $a/@id },
                            attribute { 'effectiveDate' } { $a/@effectiveDate },
                            attribute { 'displayName' } { $a/@displayName }
                    ) else
                    if ($a[self::terminologyAssociation | self::additionalAssociation | self::xxxxx]) then (
                            (: an element with the id in question :)
                            attribute { 'id' } { $a/@conceptId }
                    ) else
                        for $c in $revp
                        return
                            if ($c/name() = ('template', 'valueSet', 'codeSystem', 'conceptMap', 'questionnaire', 'profile')) then (
                                (: a template with an element with the id in question :)
                                attribute { 'id' } { $c/@id },
                                attribute { 'effectiveDate' } { $c/@effectiveDate },
                                attribute { 'displayName' } { $c/@displayName }
                            ) else
                            if ($c/name() = ('terminologyAssociation', 'additionalAssociation')) then (
                                (: a terminologyAssociation with the id in question :)
                                attribute { 'id' } { $c/@conceptId }
                            ) else
                            if ($c/name() = 'issue') then (
                                (: an issue referring to an object with the id in question :)
                                attribute { 'id' } { $c/@id },
                                attribute { 'effectiveDate' } { $c/tracking[1]/@effectiveDate },
                                attribute { 'displayName' } { $c/@displayName }
                            ) else ()
                }
                </item>
        }
        </list>
};

(: =======================                     CHANGE ID END                                                          ======================== :)

(: =========================================================================================================================================== :)
(: ===============                         HELPER FUNCTIONS FOR THE PROJECT LOGIC                                              =============== :)
(: =========================================================================================================================================== :)

declare %private function utilpr:createProjectListItem($authmap as map(*)?, $p as element(project)) as element(project) {
    
    <project> 
    {
        $p/@id, 
        $p/@prefix,
        $p/@defaultLanguage,
        attribute lastmodified {xmldb:last-modified(util:collection-name($p), util:document-name($p))}, 
        attribute experimental {$p/@experimental = 'true'},
        attribute repository {$p/../@repository = 'true'}, 
        attribute private {$p/../@private = 'true'},
        attribute author {if (empty($authmap)) then false() else decorlib:isActiveAuthorP($authmap, $p/ancestor::decor[1])},
        $p/name
    }
    </project>
};

declare %private function utilpr:getADRAMStatus($decorReferenceURL as xs:string?) as element() {
    
    let $requeststatus          := 
        <http:request method="GET" href="{xs:anyURI($decorReferenceURL)}" status-only="true" follow-redirect="true" timeout="5">
            <http:header name="Content-Type" value="text/xml"/>
            <http:header name="Cache-Control" value="no-cache"/>
            <http:header name="Max-Forwards" value="1"/>
        </http:request>
    
    let $requestadram           := 
        <http:request method="GET" href="{xs:anyURI(concat($decorReferenceURL, '/adram.config.xml'))}" status-only="false" follow-redirect="true" timeout="5">
            <http:header name="Content-Type" value="text/xml"/>
            <http:header name="Cache-Control" value="no-cache"/>
            <http:header name="Max-Forwards" value="2"/>
        </http:request>
    
    (: check availablility of reference/@url :)
    let $OK                     := '200'
    let $notfound               := '404'
    let $unavailable            := '400'
    let $longtimeago            := '1900-01-01T00:00:00'
    (: first check whether the publication location is reachable :)
    let $servicestatus1         :=
        if (string-length($decorReferenceURL) = 0) then 
            <result status="{$unavailable}" message="no publication location set"/>
        else (
            try {
                let $pubDir     := http:send-request($requeststatus)
                let $statusCode := $pubDir[1]/@status
                return 
                    if ($statusCode=$OK) then <result status="{$OK}"/> else <result status="{$notfound}" http="{$statusCode}"/>
            }
            catch * { 
                <result status="{$unavailable}" message="{concat('code: ', $err:code, ' / description: ', $err:description, ' / value: ', $err:value)}"/>
            }
        )
        (: if publication location is reachable check adram sttaus file :)
        let $servicestatus2     :=
            if ($servicestatus1/@status = $OK) then (
                try {
                    let $adramConfig    := http:send-request($requestadram)
                    let $adramStatus    := $adramConfig[1]/@status
                    (:let $adramHeader := exists($response1/httpclient:headers/httpclient:header[@name='X-Powered-By'][@value='ART-DECOR-ADRAM']):)
                    (: check wheter adram is configured there, if so get the @touch attribute to find out when the cron job last touched the config :) 
                    let $response2      := 
                        if ($adramStatus=$OK) then (
                            let $adramLastRun := 
                                if (string-length($adramConfig//@touched)>0) 
                                then $adramConfig//@touched 
                                else $longtimeago
                            let $timediff     := days-from-duration(current-dateTime() - xs:dateTime($adramLastRun))
                            
                            (: if last touch is more than 2 days ago assume halted :)
                            return if ($timediff <= 2) then "adram" else "halted"
                        )
                        else (
                            (: if adram.config.xml does not exist then assume 'not configured' :)
                        )
                    return 
                        if ($adramStatus=$OK) then <result status="{$OK}" step="{$response2}"/> else <result status="{$unavailable}" http="{$adramStatus}"/>
                }
                catch * { 
                    <result status="{$unavailable}" message="{concat('code: ', $err:code, ' / description: ', $err:description, ' / value: ', $err:value)}"/>
                }
            ) 
            else (
                <result status="{$unavailable}"/>
            )
        
        let $servicestatus      :=
            if ($servicestatus1/@status != $OK) then 
                <result status="{$unavailable}" message="{$servicestatus1/@message}" http="{$servicestatus1/@http}" step="contacting publication location"/>
            else 
            if ($servicestatus2/@status != $OK) then 
                <result status="{$unavailable}" message="{$servicestatus2/@message}" http="{$servicestatus1/@http}" step="contacting adram status at publication location failed"/>
            else (
                <result status="{$servicestatus2/@status}" message="{$servicestatus2/@message}" step="{$servicestatus2/@step}"/>
            )
            
    return $servicestatus
};

declare %private function utilpr:handleProject($project as element(project)) as element(project) {
    
    <project>
    {
        attribute id {$project/@id},
        attribute prefix {$project/@prefix},
        $project/@experimental[. = 'true'],
        attribute defaultLanguage {$project/@defaultLanguage},
        utillib:prepareFreeFormMarkupWithLanguageForUpdate($project/name),
        utillib:prepareFreeFormMarkupWithLanguageForUpdate($project/desc),
        if ($project[copyright]) then $project/copyright ! utilpr:handleProjectCopyright(.)
        else utilpr:handleProjectCopyright(<copyright years="{year-from-date(current-date())}" by="ART-DECOR"/>)
        ,
        $project/license ! utilpr:handleProjectLicense(.),
        $project/author ! utilpr:handleProjectAuthor(., $project, false()),
        $project/reference[1] ! utilpr:handleProjectReference(.),
        $project/restURI ! utilpr:handleProjectRestURI(.),
        $project/defaultElementNamespace[1] ! utilpr:handleProjectDefaultElementNamespace(.),
        $project/contact ! utilpr:handleProjectContact(.),
        for $bbrs in $project/buildingBlockRepository
        let $b                  := utilpr:handleProjectBBR($bbrs)
        let $url                := $b/@url 
        let $ident              := $b/@ident
        let $licenseKey         := $b/@licenseKey
        let $format             := $b/@format
        group by $url, $ident, $licenseKey
        return utilpr:handleProjectBBR($bbrs[1])
        ,
        for $r in $project/version | $project/release
        order by $r/@date descending
        return $r
    }
    </project>
};
declare %private function utilpr:handleProjectCopyright($copyright as element(copyright)) as element(copyright)? {
    
    if ($copyright[@years]) then
        element {name($copyright)} {
            $copyright/@years,
            $copyright/@by,
            if ($copyright[logo/@name]) then attribute logo {$copyright/logo/@name} else $copyright/@logo[not(normalize-space() = '')],
            $copyright/@type[not(normalize-space() = '')],
            $copyright/addrLine[exists(node())][.//text()[not(normalize-space() = '')]] ! <addrLine>{./@type[not(. = '')], ./node()}</addrLine>
        }
    else ()
};
declare %private function utilpr:handleProjectLicense($license as element(license)) as element(license)? {
    
    if ($license[@code]) then (
        let $theCode            := normalize-space($license/@code)
        return
        element {name($license)} {
            attribute code {$theCode},
            attribute displayName {
                if ($license/@displayName[not(normalize-space(.) = '')]) then $license/@displayName else ($utilpr:LICENSE-TYPES/enumeration[@value = $theCode]/label, $theCode)[1]
            }
        }
    )
    else ()
};
declare %private function utilpr:handleProjectAuthor($author as element(author), $decorProject as element(project)?, $addEffectiveDate as xs:boolean) as element(author)? {
    
    let $storedAuthor           := 
        if ($author[@id]) then $decorProject/author[@id = $author/@id][@username = $author/@username] else $decorProject/author[@username = $author/@username]
    
    return
    if ($author[@username]) then
        element {name($author)} {
            (: preserve stored author/@id from project if possible, otherwise create a new one :)
            if ($storedAuthor) then $storedAuthor[1]/@id
            else attribute id {(max($decorProject/author/xs:integer(@id)) + 1, '1')[1]}
            ,
            $author/@username[not(. = '')],
            $author/@email[not(. = '')],
            attribute notifier {if ($author[@notifier = ('on', 'true')]) then 'on' else 'off'},
            if ($author[@effectiveDate castable as xs:dateTime]) then $author/@effectiveDate else 
            if (empty($storedAuthor) or $addEffectiveDate) then attribute effectiveDate {substring(string(current-dateTime()), 1, 19)} else (),
            $author/@expirationDate[. castable as xs:dateTime]
            ,
            (: don't write active unless false or at least some other related properties are present on input too :)
            if ($author[@admin | @datasets | @scenarios | @terminology | @rules | @ids | @issues]) then
                for $att in $decorlib:AUTHOR-TEMPLATE/(@active | @admin | @datasets | @scenarios | @terminology | @rules | @ids | @issues)
                return
                    switch (name($att))
                    case 'active' return
                        if ($author[@expirationDate castable as xs:dateTime][xs:dateTime(@expirationDate) le current-dateTime()]) then attribute active {false()}
                        else ($author/@*[name() = name($att)], attribute active {true()})[1]
                    default return ($author/@*[name() = name($att)], attribute {name($att)} {true()})[1]
            else if ($author[@expirationDate castable as xs:dateTime][xs:dateTime(@expirationDate) le current-dateTime()]) then attribute active {false()}
            else ()
            ,
            normalize-space(string-join($author/node(), ' '))
        }
    else ()
};
declare %private function utilpr:handleProjectReference($reference as element(reference)?) as element(reference)? {
    
    if (empty($reference)) then () else 
        element {name($reference)} {
            $reference/@url[not(normalize-space() = '')],
            if ($reference[logo/@name]) then attribute logo {$reference/logo/@name} else $reference/@logo[not(normalize-space() = '')]
        }
};
declare %private function utilpr:handleProjectRestURI($restUri as element(restURI)) as element(restURI)? {
    
    if ($restUri[not(. = '')]) then
        element {name($restUri)} {
            $restUri/@for[not(normalize-space() = '')], 
            $restUri/@format[not(normalize-space() = '')], 
            $restUri/node()
        }
    else ()
};
declare %private function utilpr:handleProjectDefaultElementNamespace($defaultElementNamespace as element(defaultElementNamespace)?) as element(defaultElementNamespace) {
    <defaultElementNamespace ns="{($defaultElementNamespace/@ns[not(normalize-space() = '')], 'hl7:')[1]}"/>
};
declare %private function utilpr:handleProjectContact($conctact as element(contact)) {
    
    element {name($conctact)} {
        if ($conctact/@email[not(normalize-space() = '')]) then attribute email {$conctact/@email[not(normalize-space() = '')]} else ()
    }
};
declare %private function utilpr:handleProjectBBR($buildingBlockRepository as element(buildingBlockRepository)) as element(buildingBlockRepository) {
    
    element {name($buildingBlockRepository)} {
        let $lurl               := lower-case($buildingBlockRepository/@url)
        let $url                := 
            (: prevent mismatches in casing :)
            if ($lurl = $utilpr:decorServicesURLlower) then $utilpr:decorServicesURL  
            (: prevent mismatches in casing :)
            else if ($lurl = $utilpr:fhirServicesURLlower) then $utilpr:fhirServicesURL 
            (: prevent mismatches in http versus https :)
            else if (substring-after($lurl, ':') = substring-after($utilpr:decorServicesURLlower, ':')) then $utilpr:decorServicesURL 
            (: prevent mismatches in http versus https :)
            else if (substring-after($lurl, ':') = substring-after($utilpr:fhirServicesURLlower, ':')) then $utilpr:fhirServicesURL 
            else $buildingBlockRepository/@url
        
        let $ident              := $buildingBlockRepository/@ident[not(. = '')]
        let $licenseKey         := $buildingBlockRepository/@licenseKey[not(. = '')]
        let $format             := $buildingBlockRepository/@format[not(. = ('', 'decor'))]
        
        return (
            if (string-length($url) gt 0) then attribute url {$url} else (), $ident, $licenseKey, $format
        )
    }
};
declare %private function utilpr:handleProjectBaseId($baseId as element(baseId)) as element(baseId) {
    
    element {name($baseId)} {
        $baseId/@id[not(. = '')],
        $baseId/@type[not(. = '')],
        $baseId/@prefix[not(. = '')],
        $baseId/@default[. = ('true', 'false')]
    }
};
declare %private function utilpr:handleProjectDefaultBaseId($defaultBaseId as element(defaultBaseId)) as element(defaultBaseId) {
    
    element {name($defaultBaseId)} {
        $defaultBaseId/@id[not(. = '')],
        $defaultBaseId/@type[not(. = '')]
    }
};
declare %private function utilpr:handleProjectId($id as element(id)) as element(in) {
    element {name($id)} {
        $id/@root, $id/@assigningAuthority[not(. = '')], $id/@extension[not(. = '')],
        $id/designation ! <designation>{./@language[not(. = '')], ./@type[not(. = '')], ./@displayName[not(. = '')], utillib:parseNode(.)/node()}</designation>
        ,
        $id/property ! utillib:serializeNode(.)
    }
};

declare %private function utilpr:storeProjectCopyrightLogo($decor as element(decor), $mediaType as xs:string?, $filename as xs:string?, $filecontent as xs:base64Binary?) {
    
    if (empty($filename) or empty($filecontent)) then () else (
        let $projectPrefix      := $decor/project/@prefix
        
        let $basecollection     := util:collection-name($decor)
        let $logoscollection    := $projectPrefix || 'logos'
        let $fullcollection     := $basecollection || '/' || $logoscollection
        
        let $return             := xmldb:create-collection($basecollection,$logoscollection)
        let $return             := sm:chmod(xs:anyURI(concat('xmldb:exist://',$return)), 'rwxrwsr-x')
        
        let $return             :=
            if (string-length($mediaType) gt 0) then
                xmldb:store($fullcollection, xmldb:encode($filename), $filecontent, $mediaType)
            else (
                xmldb:store($fullcollection, xmldb:encode($filename), $filecontent)
            )
        let $return             := sm:chmod(xs:anyURI(concat('xmldb:exist://',$return)), 'rw-rw-r--')
        
        return ()
    )
};

declare %private function utilpr:checkLogoConfig($op as xs:string, $path as xs:string, $logo as element(), $storedElement as element()*) {
    
    if ($logo[empty(@logo)][empty(logo)]) then () 
    (: old style upload :)
    else if ($logo[@logo = $storedElement/@logo]) then () 
    (: new style upload :)
    else if ($logo/logo[@name = $storedElement/@logo]) then () 
    else if ($logo[logo][not(normalize-space(data(logo)) = '')]) then
        'Parameter ' || $op || ' of path ' || $path || ' not supported. Reference logo SHALL HAVE attributes like name, size, and base64. Found: ' || string-join($logo/logo, ' ')
    else if ($logo[contains(@logo, '/')] | $logo/logo[contains(@name, '/')]) then
        'Parameter ' || $op || ' of path ' || $path || ' not supported. Reference logo SHALL be project local and thus be filename only. Found: ' || string-join($logo/@logo | $logo/logo/@name, ' ') 
    else if ($logo/logo[@base64]) then
        if ($logo/logo[empty(@name)] | $logo/logo[not(@size castable as xs:double)] | $logo/logo[empty(@type)]) then
            'Parameter ' || $op || ' of path ' || $path || ' not supported. Reference logo SHALL HAVE attributes name, size (as xs:double and smaller than or equal to 500000 bytes (500Kb), found ' || $logo/logo/@size || '), and type if there is base64 content (found ' || $logo/logo/@type || ').'
        else if ($logo/logo[xs:double(@size) gt 500000]) then
            'Parameter ' || $op || ' of path ' || $path || ' not supported. Reference logo size SHALL be smaller than or equal to 500000 bytes (500Kb). Found: ' || string-join($logo/logo/@size, ' ')
        else if ($logo/logo[not(@type = map:keys($utilpr:acceptableMediaTypeMap))]) then
            'Parameter ' || $op || ' of path ' || $path || ' not supported. Reference logo type ' || $logo/logo/@type || ' SHALL one of the supported type. Supported are: ' || string-join(map:keys($utilpr:acceptableMediaTypeMap), ', or ')
        else if ($logo/logo[not(tokenize(@name, '\.')[last()] = $utilpr:acceptableMediaTypeMap?($logo/logo/@type))]) then
            'Parameter ' || $op || ' of path ' || $path || ' not supported. Reference logo extension in the name ' || $logo/logo/tokenize(@name, '\.')[last()] || ' SHALL be consistent with the stated type ' || $logo/logo/@type || '. Expected: ' || string-join($utilpr:acceptableMediaTypeMap?($logo/logo/@type), ', or ')
        else (
            try {
                let $str    := $logo/logo/@base64
                let $str    := if (starts-with($str, 'data:')) then substring-after($str, 'base64,') else $str
                let $img    := util:base64-decode($str)
                return ()
            }
            catch * {
                'Parameter ' || $op || ' of path ' || $path || ' not supported. Reference logo base64 string SHALL be decodable. Error: ' || $err:code || ' ' || $err:description
            }
        )
    else ()
};

declare %private function utilpr:checkProjectParameters($parameters as element(parameters), $decor as element(decor)*) {

    let $check                  :=
        if ($parameters[parameter]) then () else (
            error($errors:BAD_REQUEST, 'Submitted data shall be an array of ''parameter''.')
        )
    
    let $unsupportedops         := $parameters/parameter[not(@op = ('add', 'replace', 'remove'))]
    let $check                  :=
        if ($unsupportedops) then
            error($errors:BAD_REQUEST, 'Submitted parameters shall have supported ''op'' value. Found ''' || string-join(distinct-values($unsupportedops/@op), ''', ''') || ''', expected ''add'', ''replace'', or ''remove''') 
        else ()
    
    let $checkn                 :=
        if (count($decor/project/name) - count($parameters/parameter[@op = 'remove'][@path = '/name']) + count($parameters/parameter[@op = 'add'][@path = '/name']) ge 1) then () else (
            'A project SHALL have at least one name. You cannot remove every name.'
        )
    
    let $checkc                 :=
        if (count($decor/project/copyright) = 0) then () else 
        if (count($decor/project/copyright) - count($parameters/parameter[@op = 'remove'][@path = '/copyright']) + count($parameters/parameter[@op = ('add', 'replace')][@path = '/copyright']) ge 1) then () else (
            'A project SHALL have at least one copyright. You cannot remove all copyright.'
        )
    
    let $checkd                 :=
        if (count($decor/project/defaultElementNamespace) - count($parameters/parameter[@op = 'remove'][@path = '/defaultElementNamespace']) + count($parameters/parameter[@op = 'add'][@path = '/defaultElementNamespace']) le 1) then () else (
            'A project SHALL NOT have more than one defaultElementNamespace.'
        )
    
    let $check                  :=
        for $param in $parameters/parameter
        let $op                 := $param/@op
        let $path               := $param/@path
        let $value              := $param/@value
        let $pathpart           := substring-after($path, '/')
        let $targetElement      := tokenize($param/@path, '/')[last()]

        return
        switch ($path)
        case '/private' 
        case '/experimental' return (
            if ($op = 'remove') then () 
            else if ($decor[@repository='true'] and ($value = 'true')) then
               'Parameter ' || $op || ' of path ' || $path || ' with value ''' || $value || ''' not supported. You cannot make a '|| $pathpart ||' project of a repository'
            else if ($value = ('true', 'false')) then () else (
                'Parameter ' || $op || ' of path ' || $path || ' not supported. Value SHALL be a boolean. Found: ''' || $value || ''''
            )
        )
        case '/notifier' return (
            if ($op = 'remove') then ()
            else if ($value = ('true', 'false', 'on', 'off')) then () else (
                'Parameter ' || $op || ' of path ' || $path || ' not supported. Value SHALL be a boolean or ''on'' or ''off''. Found: ''' || $value || ''''
                )
        )
        (: Principally we could have 1 request-body that switches repository on and off again. We don't check 
           for that because there is no consequence for other projects in that fraction of a second :)
        case '/repository' return (
            if ($decor[@repository='true'] and ($op = 'remove' or $value = 'false')) then
                'Parameter ' || $op || ' of path ' || $path || ' with value ''' || $value || ''' not supported. It is not possible to undo this setting once it is active'
            else if ($op = 'remove') then ()
            else if ($decor[project/@experimental='true'] and ($value = 'true')) then
                'Parameter ' || $op || ' of path ' || $path || ' with value ''' || $value || ''' not supported. You cannot make a repository of an experimental project'
            else if ($decor[@private='true'] and $value = 'true') then
                'Parameter ' || $op || ' of path ' || $path || ' with value ''' || $value || ''' not supported. You cannot make a repository of a private project'
            else if ($value = ('true', 'false')) then () else (
                'Parameter ' || $op || ' of path ' || $path || ' not supported. Value SHALL be a boolean. Found: ''' || $value || ''''
            )
        )
        case '/defaultLanguage' return (
            if ($op = 'remove') then 
                'Parameter ' || $op || ' of path ' || $path || ' not supported.'
            else if ($op = 'add' and $decor/project/@defaultLanguage) then
                'Parameter ' || $op || ' of path ' || $path || ' already exists and there can only be one.'
            else if ($decor/project/name[@language = $value]) then () else (
                'Parameter ' || $op || ' of path ' || $path || ' not supported. A project defaultLanguage SHALL be one of the languages the project supports. Supported: ''' || string-join($decor/project/name/@language, ''', ''') || '''. Found: ''' || $value || '''' 
            )
        )
        case '/defaultElementNamespace' return (
            if ($op = 'remove') then 
                'Parameter ' || $op || ' of path ' || $path || ' not supported.'
            else if ($op = 'add' and $decor/project/defaultElementNamespace) then
                'Parameter ' || $op || ' of path ' || $path || ' already exists and there can only be one.'
            else if ($param[count(value/defaultElementNamespace) = 1]) then
            if ($param/value/defaultElementNamespace[matches(@ns, '^[^\s:\.\d\-][^\s:]*:$')]) then () else (
                'Parameter ' || $op || ' of path ' || $path || ' not supported. This path SHALL have a value.defaultElementNamespace.ns as valid xml namespace prefix ending in a colon (:). Found: ''' || $value || '''' 
            )
            else (
                'Parameter ' || $op || ' of path ' || $path || ' not supported. Input SHALL have exactly one defaultElementNamespace under value. Found ' || count($param/value/defaultElementNamespace) 
            )
        )
        case '/reference' return (
            if ($op = 'remove') then ()
            else if ($op = 'add' and $decor/project/reference) then
                'Parameter ' || $op || ' of path ' || $path || ' already exists and there can only be one.'
            else if ($param[count(value/reference) = 1]) then
                if ($param/value/reference[@url[not(. = '')][. castable as xs:anyURI] | @logo[not(. = '')][. castable as xs:anyURI]]) then
                    if ($param/value/reference[@logo | logo]) then utilpr:checkLogoConfig($op, $path, $param/value/reference, $decor/project/reference) else ()
                else (
                'Parameter ' || $op || ' of path ' || $path || ' SHALL have value.reference with either a non-empty url (full url) or a non-empty logo'
                )
            else (
            'Parameter ' || $op || ' of path ' || $path || ' not supported. Input SHALL have exactly one reference under value. Found ' || count($param/value/reference) 
            )
        )
        case '/name' 
        case '/desc' return (
            if ($param[count(value/*[name() = $pathpart]) = 1]) then ruleslib:checkFreeFormMarkupWithLanguage($param/value/*[name() = $pathpart], $op, $path)
            else (
                'Parameter ' || $op || ' not allowed for ''' || $path || '''. Input SHALL have exactly one ' || $pathpart || ' under value. Found ' || count($param/value/*[name() = $pathpart])
            )
        )
        (:    <copyright years="2021-" by="LogoTest" author="author">
                    <logo name="LogoTest.png" size="38220" type="image/jpeg" base64="data:image/jpeg;base64,/blabla..."/>
                  </copyright>
        :)
        case '/copyright' return (
            if ($param[count(value/copyright) = 1]) then (
                if ($param[@op = 'remove']) then () else (
                    if ($param/value/copyright[@years]) then () else (
                        'Parameter ' || $op || ' of path ' || $path || ' not supported. A project copyright SHALL have at least years.'
                    ),
                    if ($param/value/copyright[@by]) then () else (
                        'Parameter ' || $op || ' of path ' || $path || ' not supported. A project copyright SHALL have at least by.'
                    ),
                    if ($param/value/copyright[@logo | logo]) then utilpr:checkLogoConfig($op, $path, $param/value/copyright, $decor/project/copyright[@by = $param/value/copyright/@by]) else ()
                    ,
                    if ($param/value/copyright[empty(@type)] | $param/value/copyright[@type = $utilpr:PROJECT-COPYRIGHT-TYPE/enumeration/@value]) then () else (
                        'Parameter value ''' || $param/value/copyright/@type || ''' for copyright/type not supported. Supported are: ' || string-join($utilpr:PROJECT-COPYRIGHT-TYPE/enumeration/@value, ' ')
                    )
                )
            )
            else (
                'Parameter ' || $op || ' of path ' || $path || ' not supported. Input SHALL have exactly one copyright under value. Found ' || count($param/value/copyright)
            )
        )
        
        case '/author' return (
            if ($param[count(value/author) = 1]) then (
                if ($param[@op = 'add']/value/author[empty(@id)] | $param[not(@op = 'add')]/value/author[matches(@id, '^\d+$')]) then () else (
                    'Parameter ' || $op || ' of path ' || $path || ' not supported. A project author id SHALL be numeric if present. It SHALL NOT be present on add'
                ),
                if ($op = 'add' and $decor/project/author[@username = $param/value/author/@username]) then 
                    'Parameter ' || $op || ' of path ' || $path || ' not supported. Author username ' || $param/value/author/@username || ' is already an registered as author in this project'
                else (),
                if ($param/value/author[empty(@username)]) then
                    'Parameter ' || $op || ' of path ' || $path || ' not supported. A project author username SHALL be present'
                else if ($decor/project/author[@username = $param/value/author/@username]) then ()
                else (
                    try {if (sm:user-exists($param/value/author/@username)) then () else (
                    'Parameter ' || $op || ' of path ' || $path || ' not supported. Author username ' || $param/value/author/@username || ' SHALL be a valid database user'
                    )}
                    catch * {()}
                )
            )
            else (
                'Parameter ' || $op || ' of path ' || $path || ' not supported. Input SHALL have exactly one author under value. Found ' || count($param/value/author)
            )
        )
        case '/restURI' return (
           if ($param[count(value/restURI) = 1]) then (
                if ($param/value/restURI[empty(@for)] | $param/value/restURI[@for = $utilpr:PROJECT-RESTURI-FOR/enumeration/@value]) then () else (
                    'Parameter value ''' || $param/value/restURI/@for || ''' for restURI/for not supported. Supported are: ' || string-join($utilpr:PROJECT-RESTURI-FOR/enumeration/@value, ' ')
                ),
                if ($param/value/restURI[empty(@format)] | $param/value/restURI[@format = $utilpr:PROJECT-RESTURI-FORMAT/enumeration/@value]) then () else (
                    'Parameter value ''' || $param/value/restURI/@format || ''' for restURI/format not supported. Supported are: ' || string-join($utilpr:PROJECT-RESTURI-FORMAT/enumeration/@value, ' ')
                )
            )
            else (
                'Parameter ' || $op || ' of path ' || $path || ' not supported. Input SHALL have exactly one restURI under value.'
            )        
        )
        case '/buildingBlockRepository' return (
            if ($param[count(value/buildingBlockRepository) = 1]) then (
                if ($param/value/buildingBlockRepository[@format = $utilpr:PROJECT-BBR-FORMAT/enumeration/@value]) then () else (
                    'Parameter value ''' || $param/value/buildingBlockRepository/@format || ''' for buildingBlockRepository/format not supported. Supported are: ' || string-join($utilpr:PROJECT-BBR-FORMAT/enumeration/@value, ' ')
                )
            )
            else (
                'Parameter ' || $op || ' of path ' || $path || ' not supported. Input SHALL have exactly one buildingBlockRepository under value. Found ' || count($param/value/buildingBlockRepository)
            )        
        )
        case '/ids/baseId'
        case '/ids/defaultBaseId' return (
            if ($op = 'remove') then
                'Parameter ' || $op || ' of path ' || $path || ' not supported. Once a baseId is set you can update the label or add a different default, but you may never delete it.'
            else (
                if ($param[count(value/*[name() = $targetElement]) = 1]) then (
                    if ($param/value/*[utillib:isOid(@id)]) then () else (
                        'Parameter ' || $op || ' of path ' || $path || ' not supported. A ' || $targetElement || ' SHALL have an non-empty id of type OID. Found: ''' || string-join($param/value/*/@id, ''', ''') || '''.'
                    ),
                    if ($param[@path = '/ids/baseId']) then
                        if ($param/value/baseId[@prefix[not(. = '')]]) then () else (
                            'Parameter ' || $op || ' of path ' || $path || ' not supported. A ' || $targetElement || ' SHALL have a non-empty prefix.'
                        )
                    else (),
                    if ($param/value/*[@type = $utilpr:DECOR-OBJECT-TYPES/enumeration/@value]) then () else (
                        'Parameter value ''' || $param/value/*/@type || ''' for ' || ($param/value/name(*))[1] || '/type not supported. Supported are: ' || string-join($utilpr:DECOR-OBJECT-TYPES/enumeration/@value, ' ')
                    ),
                    if ($param/value/*[@default = 'false'] and ($decor/ids/defaultBaseId[@id = $param/value/*/@id] | $decor/ids/baseId[@default='true'][@id = $param/value/*/@id])) then
                        'Parameter ' || $op || ' of path ' || $path || ' not supported. To unset the current id as default id, you have to supply a new default id which unsets the current default.'
                    else (),
                    if ($decor/ids/baseId[@id = $param/value/*/@id][not(@type = $param/value/*/@type)] | $decor/ids/defaultBaseId[@id = $param/value/*/@id][not(@type = $param/value/*/@type)]) then
                        'Parameter ' || $op || ' of path ' || $path || ' not supported. You cannot reassign an id to a different type. A ' || $targetElement || ' can only be used for one type.'
                    else ()
                )
                else (
                    'Parameter ' || $op || ' of path ' || $path || ' not supported. Input SHALL have exactly one ' || $targetElement || ' under value.'
                )
            )        
        )
        case '/group' return (
            if ($param[@value]) then
                if ($op = 'remove') then () 
                else if ($param[@value = utilgg:getHostedGovernanceGroups()/group/@id]) then () else (
                    'Parameter ' || $op || ' of path ' || $path || ' not supported. A governance group with id ''' || $value || ''' SHALL exist.'
                )
            else (
                'Parameter ' || $op || ' of path ' || $path || ' not supported. Input SHALL have a value as string containing the governance group id.'
            )        
        )
        case '/ns' return (
            if ($param[count(value/ns) = 1]) then (
                if ($param/value/ns[@uri][@prefix]) then (
                    (: protected prefixes :)
                    if ($param/value/ns[not(@uri = 'http://www.w3.org/XML/1998/namespace')][@prefix = 'xml']) then
                        'Parameter value for ''' || $path || ''' and protected prefix ''' || $param/value/ns/@prefix || ''' SHALL be http://www.w3.org/XML/1998/namespace'
                    else
                    if ($param/value/ns[not(@uri = 'http://www.w3.org/2001/XMLSchema-instance')][@prefix = 'xsi']) then
                        'Parameter value for ''' || $path || ''' and protected prefix ''' || $param/value/ns/@prefix || ''' SHALL be http://www.w3.org/2001/XMLSchema-instance'
                    else
                    if ($param/value/ns[not(@uri = 'urn:hl7-org:v3')][@prefix = ('hl7', 'cda')]) then
                        'Parameter value for ''' || $path || ''' and protected prefix ''' || $param/value/ns/@prefix || ''' SHALL be urn:hl7-org:v3'
                    else
                    if ($param/value/ns[not(@uri = 'urn:hl7-org:sdtc')][@prefix = 'sdtc']) then
                        'Parameter value for ''' || $path || ''' and protected prefix ''' || $param/value/ns/@prefix || ''' SHALL be urn:hl7-org:sdtc'
                    else ()
                ) else (
                    'Parameter value for ''' || $path || ''' SHALL have both uri and prefix.'
                )
            )
            else (
                'Parameter ' || $op || ' of path ' || $path || ' not supported. Input SHALL have exactly one ns under value.'
            )
        )
        case '/license' return (
            if ($param[count(value/license) = 1]) then (
                (: technically @displayName is required as well but we can calculate that from the code :)
                if ($param/value/license[@code]) then () else (
                    'Parameter value for ''' || $path || ''' SHALL have a code.'
                ),
                if ($param/value/license[@code = $utilpr:LICENSE-TYPES/enumeration/@value]) then () else (
                    'Parameter value ''' || $path || ''' code ''' || $param/value/license/@code || ''' SHALL be one of ' || string-join($utilpr:LICENSE-TYPES/enumeration/@value, ', ')
                )
            )
            else (
                'Parameter ' || $op || ' of path ' || $path || ' not supported. Input SHALL have exactly one license under value.'
            )       
        )
        case '/ids/id' return (
            if ($param[count(value/id) = 1]) then (
                if ($param/value/id[utillib:isOid(@root)]) then () else (
                    'Parameter ' || $op || ' of path ''' || $path || ''' not supported. An id SHALL have at least a root containing a valid OID.'
                ),
                if ($param[not(@op = 'remove')]) then () else (
                    if (count($param/value/id/designation) gt 1) then () else (
                        'Parameter ' || $op || ' of path ''' || $path || ''' not supported. An id SHALL have at least one designation.'
                    ),
                    if (count($param/value/id/designation[empty(@displayName)]) = 0) then () else (
                        'Parameter value ''' || $path || ''': each id.designation SHALL have at least a displayName.'
                    ),
                    if (count($param/value/id/designation[not(@type = $utilpr:DESIGNATION-TYPES/enumeration/@value)]) = 0) then () else (
                        'Parameter value ''' || $path || ''': each id.designation type SHALL be one of ' || string-join($utilpr:DESIGNATION-TYPES/enumeration/@value, ', ')
                    ),
                    if (count($param/value/id/property[empty(@name)]) = 0) then () else (
                        'Parameter value ''' || $path || ''': each id.property SHALL have a name.'
                    )
                )
            )
            else (
                'Parameter ' || $op || ' of path ' || $path || ' not supported. Input SHALL have exactly one id under value.'
            )        
        )
        default return (
            'Parameter ' || $op || ' not allowed for ''' || $path || '''. Path value not supported'
        )

    return
        if (empty($check) and empty($checkn) and empty($checkc) and empty($checkd)) then () else (
            error($errors:BAD_REQUEST,  string-join (($check, $checkn, $checkc, $checkd), ' '))
        )

};

declare %private function utilpr:patchProjectParameters($authmap as map(*), $parameters as element(parameters), $decor as element(decor)*, $fullEditor as xs:boolean) {
    
    for $param in $parameters/parameter
    let $op                     := $param/@op
    let $path                   := $param/@path
    let $value                  := $param/@value
    let $pathpart               := substring-after($path, '/')
    return
        switch ($path)
        case '/repository' return decorlib:setIsRepositoryP($authmap, $decor, $value = 'true')
        case '/private' return decorlib:setIsPrivateP($authmap, $decor, $value = 'true')
        case '/experimental' return decorlib:setIsExperimentalP($authmap, $decor, $value = 'true')
        case '/notifier' return (
            let $new            := if ($value = ('true', 'on')) then 'on' else 'off'
            
            return
            if ($decor/issues) then
                if ($decor/issues[@notifier]) then update value $decor/issues/@notifier with $new else update insert attribute notifier {$new} into $decor/issues
            else update insert <issues notifier="{$new}"/> into $decor
        )
        case '/defaultLanguage' return decorlib:setDefaultLanguageP($authmap, $decor, data(($value, 'en-US')[1]))
        (:<xs:element name="name" type="BusinessNameWithLanguage" minOccurs="1" maxOccurs="unbounded"/>:)
        case '/name' (: fall through :)
        (:<xs:element name="desc" type="FreeFormMarkupWithLanguage" minOccurs="0" maxOccurs="unbounded"/>:)
        case '/desc' return (
            let $elmname        := substring-after($path, '/')
            let $new            := utillib:prepareFreeFormMarkupWithLanguageForUpdate($param/value/*)
            let $stored         := $decor/project/*[name() = $elmname][@language = $param/value/*/@language]
            
            return
            switch ($op)
            case ('add') (: fall through :)
            case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $decor/project
            case ('remove') return update delete $stored
            default return ( (: unknown op :) )
        )
        (:<xs:element ref="copyright" minOccurs="1" maxOccurs="unbounded"/>:)
        case '/copyright' return (
            let $elmname        := substring-after($path, '/')
            let $cpyears        := $param/value/copyright/@years
            let $cpby           := $param/value/copyright/@by
            let $cptype         := $param/value/copyright/@type
            let $logotype       := $param/value/copyright/logo/@type
            let $logoname       := $param/value/copyright/logo/@name
            let $logodata       := $param/value/copyright/logo/@base64
            let $logodata       := if (starts-with($logodata, 'data:')) then substring-after($logodata, 'base64,') else $logodata
            
            let $new            := utilpr:handleProjectCopyright($param/value/copyright)
            let $stored         := if ($cpby) then $decor/project/copyright[@by = $cpby] else $decor/project/copyright[string-length(@by) = 0]
            let $stored         := if ($cpyears) then $stored[@years = $cpyears] else $stored[string-length(@years) = 0]
            let $stored         := if ($cptype) then $stored[@type = $cptype] else $stored[string-length(@type) = 0]
            
            return
            switch ($op)
            case ('add') (: fall through :)
            case ('replace') return (
                if ($stored) then update replace $stored with $new else update insert $new into $decor/project,
                utilpr:storeProjectCopyrightLogo($decor, $logotype, $logoname, xs:base64Binary($logodata))
            )
            case ('remove') return update delete $stored
            default return ( (: unknown op :) )
        )
        (:<xs:element ref="author" minOccurs="0" maxOccurs="unbounded"/>:)
        case '/author' return (
            let $elmname        := substring-after($path, '/')
            let $projectAuthor  := $decor/project/author[@username = $authmap?name]
            let $id             := $param/value/author/@id
            let $usr            := $param/value/author/@username
            let $new            :=
                if ($fullEditor) then $param/value/author
                else (
                    <author>{$param/value/author/@email, $param/value/author/@notifier, $projectAuthor/(@* except (@email | @notifier)), normalize-space(data($param/value/author))}</author>
                )
            let $new      := utilpr:handleProjectAuthor($new, $decor/project, true())
            (: 'guest' may have multiple entries with different ids :)
            let $stored         := 
                if ($fullEditor) then $decor/project/author[@id = $id] else $projectAuthor
            
            return
            switch ($op)
            case ('add') (: fall through :)
            case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $decor/project
            case ('remove') return update delete $stored
            default return ( (: unknown op :) )
        )
        (:<xs:element ref="reference" minOccurs="0" maxOccurs="1"/>:)
        case '/reference' return (
            let $elmname        := substring-after($path, '/')
            let $logotype       := $param/value/copyright/logo/@type
            let $logoname       := $param/value/copyright/logo/@name
            let $logodata       := $param/value/copyright/logo/@base64
            let $logodata       := if (starts-with($logodata, 'data:')) then substring-after($logodata, 'base64,') else $logodata
            
            let $new            := utilpr:handleProjectReference($param/value/reference)
            let $stored         := $decor/project/reference
            
            return
            switch ($op)
            case ('add') (: fall through :)
            case ('replace') return (
                if ($stored) then update replace $stored with $new else update insert $new into $decor/project,
                utilpr:storeProjectCopyrightLogo($decor, $logotype, $logoname, xs:base64Binary($logodata))
            )
            case ('remove') return update delete $stored
            default return ( (: unknown op :) )
        )
        (:<xs:element ref="license" minOccurs="0" maxOccurs="1"/>:)
        case '/license' return (
            let $elmname        := substring-after($path, '/')
            let $new            := utilpr:handleProjectLicense($param/value/license)
            let $stored         := $decor/project/license
            
            return
            switch ($op)
            case ('add') (: fall through :)
            case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $decor/project
            case ('remove') return update delete $stored
            default return ( (: unknown op :) )
        )
        (:<xs:element ref="restURI" minOccurs="0" maxOccurs="unbounded"/>:)
        case '/restURI' return (
            let $elmname        := substring-after($path, '/')
            let $uri            := $param/value/restURI
            let $new            := utilpr:handleProjectRestURI($param/value/restURI)
            let $stored         := $decor/project/restURI[. = $uri][@for = $uri/@for][@format = $uri/@format]
            
            return
            switch ($op)
            case ('add') (: fall through :)
            case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $decor/project
            case ('remove') return update delete $stored
            default return ( (: unknown op :) )
        )
        (:<xs:element ref="defaultElementNamespace" minOccurs="0" maxOccurs="1"/>:)
        case '/defaultElementNamespace' return (
            let $elmname        := substring-after($path, '/')
            let $new            := utilpr:handleProjectDefaultElementNamespace($param/value/defaultElementNamespace)
            let $stored         := $decor/project/defaultElementNamespace
            
            return
            switch ($op)
            case ('add') (: fall through :)
            case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $decor/project
            case ('remove') return update delete $stored
            default return ( (: unknown op :) )
        )
        (:<xs:element ref="contact" minOccurs="0" maxOccurs="unbounded"/>:)
        case '/contact' return (
            let $elmname        := substring-after($path, '/')
            let $uri            := $param/value/contact/@email
            let $new            := utilpr:handleProjectContact($param/value/contact)
            let $stored         := $decor/project/contact[@email = $uri]
            
            return
            switch ($op)
            case ('add') (: fall through :)
            case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $decor/project
            case ('remove') return update delete $stored
            default return ( (: unknown op :) )
        )
        (:<xs:element ref="buildingBlockRepository" minOccurs="0" maxOccurs="unbounded"/>:)
        case '/buildingBlockRepository' return (
            let $elmname        := substring-after($path, '/')
            let $uri            := $param/value/buildingBlockRepository/@url
            let $new            := utilpr:handleProjectBBR($param/value/buildingBlockRepository)
            let $stored         := $decor/project/buildingBlockRepository[@url = $uri]
            let $stored         := if ($param/value/buildingBlockRepository[@ident]) then $stored[@ident = $param/value/buildingBlockRepository/@ident] else $stored[empty(@ident)]
            let $stored         := if ($param/value/buildingBlockRepository[@licenseKey]) then $stored[@licenseKey = $param/value/buildingBlockRepository/@licenseKey] else $stored[empty(@licenseKey)]
            
            return
            switch ($op)
            case ('add') (: fall through :)
            case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $decor/project
            case ('remove') return update delete $stored
            default return ( (: unknown op :) )
        )
        (:<baseId id="2.16.840.1.113883.3.1937.99.62.3.1" type="DS" prefix="demo1-"/>
          <defaultBaseId id="2.16.840.1.113883.3.1937.99.62.3.1" type="DS"/>:)
        case '/ids/baseId' return (
            let $new                    := utilpr:handleProjectBaseId($param/value/baseId)
            let $storedBaseIds          := $decor/ids/baseId[@type=$new/@type]
            let $storedBaseId           := $storedBaseIds[@id = $new/@id]
            let $storedDefaultBaseId    := $decor/ids/defaultBaseId[@type=$new/@type]
            let $newdfltbaseid          := <defaultBaseId id="{$new/@id}" type="{$new/@type}"/>
            
            return
                switch ($op)
                case ('add') (: fall through :)
                case ('replace') return (
                    if ($new/@default = 'true') then (
                        update value $storedBaseIds/@default with 'false',
                        if ($storedDefaultBaseId) then update value $storedDefaultBaseId/@id with $new/@id else update insert $newdfltbaseid following $decor/ids/defaultBaseId[last()]
                    ) else ()
                    ,
                    if ($storedBaseId) then  update replace $storedBaseId with $new else update insert $new following $decor/ids/baseId[last()]
                )
                case ('remove') return update delete $storedBaseId
                default return ( (: unknown op :) )
        )
        case '/ids/defaultBaseId' return (
            let $new                    := utilpr:handleProjectDefaultBaseId($param/value/defaultBaseId)
            let $storedBaseIds          := $decor/ids/baseId[@type=$new/@type]
            let $storedBaseId           := $storedBaseIds[@id = $new/@id]
            let $storedDefaultBaseId    := $decor/ids/defaultBaseId[@type=$new/@type]
            let $newbaseid              :=
                <baseId id="{$new/@id}" type="{$new/@type}" prefix="{concat($decor/project/@prefix, $new/@type, '-')}">
                {
                    if ($storedBaseIds[@default]) then attribute {'default'} {'true'} else ()
                }
                </baseId>
            
            return
                switch ($op)
                case ('add') (: fall through :)
                case ('replace') return (
                    update value $storedBaseIds/@default with 'false',
                    (: mark/add baseId for this defaultBaseId :)
                    if ($storedBaseId) then update value $storedBaseId/@default with 'true' else update insert $newbaseid following $decor/ids/baseId[last()],
                    if ($storedDefaultBaseId) then update replace $storedDefaultBaseId with $new else update insert $new following $decor/ids/defaultBaseId[last()]
                )
                case ('remove') return update delete $storedDefaultBaseId
                default return ( (: unknown op :) )
        )
        case '/group' return (
            let $new            := $value
            return
                switch ($op)
                case ('add') (: fall through :)
                case ('replace') return utilgg:linkGroup($new, $decor)
                case ('remove') return utilgg:unlinkGroup($new, $decor/project/@id)
                default return ( (: unknown op :) )
        )
        case '/ids/id' return (
            let $new            := utilpr:handleProjectId($param/value/id)
            let $stored         := $decor/ids/id[@root = $new/@root]
            
            return
                switch ($op)
                case ('add') (: fall through :)
                case ('replace') return (
                    if ($stored) then update replace $stored with $new
                    else if ($decor/ids/identifierAssociation) then update insert $new preceding $decor/ids/identifierAssociation[1]
                    else if ($decor/ids) then update insert $new into $decor/ids
                    else update insert <ids>{$new}</ids> following ($decor/project | $decor/datasets | $decor/scenarios)[last()]
                )
                case ('remove') return update delete $stored
                default return ( (: unknown op :) )
        )
        default return ( (: unknown path :) )
};

declare %private function utilpr:checkProjectFiltersParameters($parameters as element(parameters), $filters as element(filters)*, $projectPrefix as xs:string?) {
    
    let $check                  :=
        if ($parameters[parameter]) then () else (
            error($errors:BAD_REQUEST, 'Submitted data shall be an array of ''parameter''.')
        )
    let $unsupportedops         := $parameters/parameter[not(@op = ('add', 'replace', 'remove'))]
    let $check                  :=
        if ($unsupportedops) then
            error($errors:BAD_REQUEST, 'Submitted parameters shall have supported ''op'' value. Found ''' || string-join(distinct-values($unsupportedops/@op), ''', ''') || ''', expected ''add'', ''replace'', or ''remove''') 
        else ()
    
    let $check                  :=
        for $param in $parameters/parameter
        let $op         := $param/@op
        let $path       := $param/@path
        let $value      := $param/@value
        let $pathpart   := substring-after($path, '/')
        return
            switch ($path)
            case '/filter' return (
                if ($op = 'remove') then
                    'Parameter path ''' || $path || ''' does not support ' || $op
                else 
                if ($value = ('true', 'false', 'on', 'off')) then () else (
                    'Parameter ' || $op || ' not allowed for ''' || $path || ''' with value ''' || $value || '''. Supported are: ' || string-join(('true', 'false', 'on', 'off'), ', ')
                )
            )
            case '/filterId' return (
                (: we 'could' check if the filterId matches a filters.id 'after' all patches are applied. But ... if the client really
                   wants to annoy himself with a non-existent filterId ... be my guest, the function complib:prepareFilterSet() overrides 
                   invalid ids and substitutes with the newest filter id or the first if available
                :)
            )
            case '/filters' return (
                if ($param/value[count(filters[@id]) = 1]) then (
                    if ($op = 'remove') then () else (
                        if ($param/value/filter[string-length(@label) = 0]) then
                            'Parameter ' || $op || ' not allowed for ''' || $path || '''. Filter with id ' || $param/value/filter/@id || ' SHALL have a label with content.'
                        else (),
                        if ($param/value/filter[empty(transaction)]) then
                            'Parameter ' || $op || ' not allowed for ''' || $path || '''. Filter with id ' || $param/value/filter/@id || ' SHALL have at least one transaction. Otherwise nothing is included in the compilation.'
                        else (),
                        if (($filters | $parameters/parameter/value)/filters[not(@id = $param/value/filters/@id)][@label = $param/value/filters/@label]) then
                            'Parameter ' || $op || ' not allowed for ''' || $path || '''. Filter with id ' || $param/value/filter/@id || ' SHALL have a unique label. Found a different filter with the same label ' || $param/value/filters/@label || '.'
                        else (),
                        for $transaction in $param/value/filter/transaction
                        let $trid                   := $transaction/@ref
                        let $tred                   := $transaction/@flexibility
                        let $storedTransaction      := utillib:getTransaction($trid, $tred)
                        return
                            if ($storedTransaction/ancestor::decor/project[@prefix = $projectPrefix]) then () else (
                                'Parameter ' || $op || ' not allowed for ''' || $path || '''. Filter with id ' || $param/value/filter/@id || ' transaction ref ' || $trid || ' flexibility ' || $tred || ' SHALL exist in the project to allow filtering on it.'
                            )
                    )
                    
                )
                else (
                    'Parameter ' || $op || ' not allowed for ''' || $path || '''. Input SHALL have exactly one filters under value.'
                )
            )
            default return (
                'Parameter ' || $op || ' not allowed for ''' || $path || '''. Path value not supported'
            )
    return
        if (empty($check)) then () else (
            error($errors:BAD_REQUEST,  string-join($check, ' '))
        )
};

declare %private function utilpr:patchProjectFiltersParameters($parameters as element(parameters), $decor as element(decor)*) {

    let $filtersFile            := complib:getCompilationFilterFile($decor)
    
    return
        for $param in $parameters/parameter
        return
            switch ($param/@path)
            case '/filter' return (
                let $attname  := substring-after($param/@path, '/')
                let $new      := 
                    attribute {$attname} {
                        if ($param/@value = ('true', 'on')) then 'on' else 'off'
                    }
                let $stored   := $filtersFile/@*[name() = $attname]
                
                return
                switch ($param/@op)
                case ('add') (: fall through :)
                case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $filtersFile
                case ('remove') return update delete $stored
                default return ( (: unknown op :) )
            )
            case '/filterId' return (
                let $attname  := substring-after($param/@path, '/')
                let $new      := attribute {$attname} {$param/@value}
                let $stored   := $filtersFile/@*[name() = $attname]
                
                return
                switch ($param/@op)
                case ('add') (: fall through :)
                case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $filtersFile
                case ('remove') return update delete $stored
                default return ( (: unknown op :) )
            )
            case '/filters' return (
                let $stored   := $filtersFile/filters[@id = $param/value/filters/@id]
                let $new      :=
                    if ($param/@op = 'remove') then () else (
                        <filters>
                        {
                            $param/value/filters/@id,
                            $param/value/filters/@label,
                            if ($stored/@created) then $stored/@created else (
                                attribute created {current-dateTime()}
                            ),
                            attribute modified {current-dateTime()}
                        }
                        {
                            for $transaction in $param/value/filters/transaction
                            let $trid   := $transaction/@ref
                            let $tred   := $transaction/@flexibility
                            group by $trid, $tred
                            return (
                                let $tr := utillib:getTransaction($trid, $tred)
                                return
                                    <transaction>{$trid, $tred, $tr/@statusCode, attribute name {($tr/name)[1]}}</transaction>
                            )
                        }
                        </filters>
                    )
                
                return
                switch ($param/@op)
                case ('add') (: fall through :)
                case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $filtersFile
                case ('remove') return update delete $stored
                default return ( (: unknown op :) )
            )
            default return ( (: unknown path :) )
};

declare %private function utilpr:checkProjectPublicationParameters($parameters as element(parameters), $decor as element(decor)*) {

    let $check                  :=
        if ($parameters[parameter]) then () else (
            error($errors:BAD_REQUEST, 'Submitted data shall be an array of ''parameter''.')
        )
    let $unsupportedops         := $parameters/parameter[not(@op = ('replace', 'remove'))]
    let $check                  :=
        if ($unsupportedops) then
            error($errors:BAD_REQUEST, 'Submitted parameters shall have supported ''op'' value. Found ''' || string-join(distinct-values($unsupportedops/@op), ''', ''') || ''', expected ''replace'', or ''remove''') 
        else ()
    
    let $check                  :=
        for $param in $parameters/parameter
        let $op               := $param/@op
        let $relvername       := if ($param/value/version[@release = 'true'] | $param/value/release) then 'release' else 'version'
        let $storedVersion    := $decor/project/version[@date = $param/value/version[not(@release = 'true')]/@date] | $decor/project/release[@date = ($param/value/release/@date, $param/value/version[@release = 'true']/@date)]
        return
            if ($param[@value]) then
                'Parameter ' || $param/@op || ' of path ' || $param/@path || ' not supported. Parameter SHALL be an object, not a string.'
            else
            if ($param[count(value) gt 1]) then
                'Parameter ' || $param/@op || ' of path ' || $param/@path || ' not supported. Multiple value nodes are not supported. Please separate each into its own parameter.'
            else
            if ($param/value[count(*) gt 1]) then
                'Parameter ' || $param/@op || ' of path ' || $param/@path || ' not supported. Multiple nodes in value are not supported. Please separate each into its own parameter.'
            else
            if ($param/value[*[not(name() = ('version', 'release'))]]) then
                'Parameter ' || $param/@op || ' of path ' || $param/@path || ' not supported. Parameter value SHALL contain either a version or release object.'
            else
            if ($param[@path = '/']) then
                if ($op = 'remove') then
                   if ($relvername = 'release') then () else (
                        'Parameter ' || $param/@op || ' of path ' || $param/@path || ' not supported for releases. Use DELETE /project/{' || $decor/project/@prefix || '}/$publication'
                    )
                else
                if ($op = 'add') then () else (
                    if ($storedVersion) then (
                        if ($relvername = $storedVersion/name()) then () else (
                            'Parameter ' || $param/@op || ' of path ' || $param/@path || ' not supported. You SHALL NOT replace a ' || name($storedVersion[1]) || ' with a ' || $relvername 
                        ),
                        if (utillib:isStatusChangeAllowable($storedVersion, string($param/value/*[1]/@statusCode))) then () else (
                            'Parameter ' || $param/@op || ' of path ' || $param/@path || ' not supported. Release/version statusCode SHALL NOT be updated from ''' || $storedVersion/@statusCode || ''' to ''' || $param/value/*[1]/@statusCode || '''. Allowed: ' || string-join(map:get($utillib:releasestatusmap, string($storedVersion/@statusCode)), ', ')
                        )
                    )
                    else (
                        'Parameter ' || $param/@op || ' of path ' || $param/@path || ' not supported. ' || $relvername || ' with date=' || string-join($param/value/*/@date, ' ') || ' SHALL exist in the project.' 
                    ),
                    if ($param/value/version[not(@release = 'true')]/@versionLabel) then 
                        'Parameter ' || $param/@op || ' of path ' || $param/@path || ' not supported. A ' || $relvername || ' SHALL NOT have a versionLabel' 
                    else (),
                    if ($param/value/release) then
                        if ($param/value/release/note) then () else (
                            'Parameter ' || $param/@op || ' of path ' || $param/@path || ' not supported. A release SHALL have a .note'
                        )
                    else 
                    if ($param/value/version) then
                        if ($param/value/version/desc) then () else (
                            'Parameter ' || $param/@op || ' of path ' || $param/@path || ' not supported. A version SHALL have a .desc'
                        )
                    else ()
                )
            else (
                'Parameter ' || $param/@op || ' of path ' || $param/@path || ' not supported.'
            )
     return
        if (empty($check)) then () else (
            error($errors:BAD_REQUEST,  string-join ($check, ' '))
        )
};

declare %private function utilpr:patchProjectPublicationParms($authmap as map(*), $parameters as element(parameters), $decor as element(decor)*) {
    
    for $param in $parameters/parameter
    return
        switch ($param/@path)
        case '/' return (
            let $stored         := $decor/project/version[@date = $param/value/version[not(@release = 'true')]/@date] | $decor/project/release[@date = ($param/value/release/@date, $param/value/version[@release = 'true']/@date)]
            let $projectAuthor  := ($param/value/*/@by, $stored/@by, $decor/project/author[@username = $authmap?name])[1]
            let $new            := 
                for $relver in $param/value/*
                let $relvername   := if ($relver[@release = 'true'] or name($relver) = 'release') then 'release' else 'version'
                return
                element {$relvername}
                {
                    attribute date {$relver/@date},
                    attribute by {normalize-space(data(($projectAuthor, $authmap?name)[1]))},
                    $relver/@statusCode, 
                    if ($relvername = 'release') then $relver/@versionLabel else (),
                    for $desc in $relver/desc | $relver/note
                    let $elmname  := if ($relvername = 'release') then 'note' else 'desc'
                    return 
                        element {$elmname} {
                            attribute language {($desc/@language[not(. = '')] , $decor/project/@defaultLanguage)[1]},
                            attribute lastTranslated {substring(string(current-dateTime()), 1, 19)},
                            utillib:parseNode($desc)/node()
                        }
                }
            
            return
            switch ($param/@op)
            case 'replace' return update replace $stored with $new
            case 'remove' return update delete $stored
            default return ( (: unknown op :) )
        )
        default return ( (: unknown path :) )
};

(:~ Restore order in the decor-parameters, in accordance with its schema :)
declare %private function utilpr:handlePublicationParameters($storedParameters as element(decor-parameters)) as element(decor-parameters) {
    
    <decor-parameters xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="https://assets.art-decor.org/ADAR/rv/decor-parameters.xsd">
    {
        $storedParameters/switchCreateSchematron0 | $storedParameters/switchCreateSchematron1,
        $storedParameters/switchCreateSchematronWithWrapperIncludes0 | $storedParameters/switchCreateSchematronWithWrapperIncludes1,
        $storedParameters/switchCreateSchematronWithWarningsOnOpen0 | $storedParameters/switchCreateSchematronWithWarningsOnOpen1,
        $storedParameters/switchCreateSchematronClosed0 | $storedParameters/switchCreateSchematronClosed1,
        $storedParameters/switchCreateSchematronWithExplicitIncludes0 | $storedParameters/switchCreateSchematronWithExplicitIncludes1,
        $storedParameters/switchCreateDocHTML0 | $storedParameters/switchCreateDocHTML1,
        $storedParameters/switchCreateDocSVG0 | $storedParameters/switchCreateDocSVG1,
        $storedParameters/switchCreateDocDocbook0 | $storedParameters/switchCreateDocDocbook1,
        $storedParameters/switchCreateDocPDF0 | $storedParameters/switchCreateDocPDF1,
        $storedParameters/useLocalAssets0 | $storedParameters/useLocalAssets1,
        $storedParameters/useLocalLogos0 | $storedParameters/useLocalLogos1,
        $storedParameters/useCustomLogo0 | $storedParameters/useCustomLogo1,
        $storedParameters/useLatestDecorVersion0 | $storedParameters/useLatestDecorVersion1,
        $storedParameters/inDevelopment0 | $storedParameters/inDevelopment1,
        $storedParameters/defaultLanguage,
        $storedParameters/switchCreateDatatypeChecks0 | $storedParameters/switchCreateDatatypeChecks1,
        $storedParameters/createDefaultInstancesForRepresentingTemplates0 | $storedParameters/createDefaultInstancesForRepresentingTemplates1,
        $storedParameters/useCustomRetrieve1,
        $storedParameters/logLevel,
        $storedParameters/artdecordeeplinkprefix,
        $storedParameters/bindingBehavior,
        $storedParameters/switchCreateTreeTableHtml0 | $storedParameters/switchCreateTreeTableHtml1,
        $storedParameters/(* except (switchCreateSchematron0 | switchCreateSchematron1 | 
                                     switchCreateSchematronWithWrapperIncludes0 | switchCreateSchematronWithWrapperIncludes1 | 
                                     switchCreateSchematronWithWarningsOnOpen0 | switchCreateSchematronWithWarningsOnOpen1 | 
                                     switchCreateSchematronClosed0 | switchCreateSchematronClosed1 | 
                                     switchCreateSchematronWithExplicitIncludes0 | switchCreateSchematronWithExplicitIncludes1 | 
                                     switchCreateDocHTML0 | switchCreateDocHTML1 | 
                                     switchCreateDocSVG0 | switchCreateDocSVG1 | 
                                     switchCreateDocDocbook0 | switchCreateDocDocbook1 | 
                                     switchCreateDocPDF0 | switchCreateDocPDF1 | 
                                     useLocalAssets0 | useLocalAssets1 | 
                                     useLocalLogos0 | useLocalLogos1 | 
                                     useCustomLogo0 | useCustomLogo1 | 
                                     useLatestDecorVersion0 | useLatestDecorVersion1 | 
                                     inDevelopment0 | inDevelopment1 | 
                                     defaultLanguage | 
                                     switchCreateDatatypeChecks0 | switchCreateDatatypeChecks1 | 
                                     createDefaultInstancesForRepresentingTemplates0 | createDefaultInstancesForRepresentingTemplates1 | 
                                     useCustomRetrieve1 | 
                                     logLevel | 
                                     artdecordeeplinkprefix | 
                                     bindingBehavior | 
                                     switchCreateTreeTableHtml0 | switchCreateTreeTableHtml1)
                             )
    }
    </decor-parameters>
};

declare %private function utilpr:checkProjectPublicationParametersParameters($parameters as element(parameters), $decor as element(decor)*) {

    let $check                  :=
        if ($parameters[parameter]) then () else (
            error($errors:BAD_REQUEST, 'Submitted data shall be an array of ''parameter''.')
        )
    let $unsupportedops         := $parameters/parameter[not(@op = ('add', 'replace', 'remove'))]
    let $check                  :=
        if ($unsupportedops) then
            error($errors:BAD_REQUEST, 'Submitted parameters shall have supported ''op'' value. Found ''' || string-join(distinct-values($unsupportedops/@op), ''', ''') || ''', expected ''add'', ''replace'', or ''remove''') 
        else ()
    
    let $supportedLogLevels     := ("INFO", "ALL", "DEBUG", "WARN", "ERROR", "FATAL", "OFF")
    let $supportedPdfSections   := ('d', 's', 'n', 't', 'r', 'i')
    let $check                  :=
        for $param in $parameters/parameter
        let $op         := $param/@op
        let $path       := $param/@path
        let $value      := $param/@value
        let $pathpart   := substring-after($path, '/')
        return
            switch ($path)
            case '/switchCreateSchematron' 
            case '/switchCreateSchematronWithWrapperIncludes'
            case '/switchCreateSchematronWithWarningsOnOpen'
            case '/switchCreateSchematronClosed'
            case '/switchCreateSchematronWithExplicitIncludes'
            case '/switchCreateDocHTML'
            case '/switchCreateDocSVG'
            case '/switchCreateDocDocbook'
            case '/useLocalAssets'
            case '/useLocalLogos'
            case '/useLatestDecorVersion'
            case '/inDevelopment'
            case '/switchCreateDatatypeChecks'
            case '/createDefaultInstancesForRepresentingTemplates'
            case '/switchCreateTreeTableHtml' return (
                if ($value = ('true', 'false')) then () else (
                    'Parameter ' || $op || ' not allowed for ''' || $path || '''. value SHALL be true or false.'
                )
            )
            case '/defaultLanguage' return (
                if ($value = $decor/project/name/@language) then () else (
                    'Parameter ' || $op || ' not allowed for ''' || $path || '''. value SHALL be ' || string-join($decor/project/name/@language, ', or ')
                )
            )
            case '/logLevel' return (
                if ($value = $supportedLogLevels) then () else (
                    'Parameter ' || $op || ' not allowed for ''' || $path || '''. value SHALL be one of ' || string-join($supportedLogLevels, ', ')
                )
            )
            case '/artdecordeeplinkprefix' return (
                if ($value castable as xs:anyURI) then () else (
                    'Parameter ' || $op || ' not allowed for ''' || $path || '''. value SHALL be castable to xs:anyURI. Found ' || $value
                )
            )
            case '/bindingBehavior' return (
                if ($value = ('freeze', 'preserve')) then () else (
                    'Parameter ' || $op || ' not allowed for ''' || $path || '''. value SHALL be freeze or preserve.'
                )
            )
            case '/useCustomLogo' return (
                if (count($param/value/useCustomLogo[@src]) = 1) then (
                    if ($param/value/useCustomLogo/@src castable as xs:anyURI) then () else (
                        'Parameter ' || $op || ' not allowed for ''' || $path || '''. useCustomLogo.src SHALL be castable to xs:anyURI. Found ' || $param/value/useCustomLogo/@src
                    ),
                    if (tokenize($param/value/useCustomLogo/@src, '\.')[last()] = $utilpr:acceptableMediaTypeMap?*) then () else (
                        'Parameter ' || $op || ' not allowed for ''' || $path || '''. useCustomLogo.src SHALL have a web compatible extension. Found "' || tokenize($param/value/useCustomLogo/@src, '\.')[last()] || '". Supported are ' || string-join($utilpr:acceptableMediaTypeMap?*, ', ')
                    ),
                    if (empty($param/value/useCustomLogo/@href)) then () else if ($param/value/useCustomLogo/@href castable as xs:anyURI) then () else (
                        'Parameter ' || $op || ' not allowed for ''' || $path || '''. useCustomLogo.href SHALL be castable to xs:anyURI if present. Found ' || $param/value/useCustomLogo/@href
                    )
                )
                else (
                    'Parameter ' || $op || ' not allowed for ''' || $path || '''. value SHALL contain exactly one useCustomLogo with .src.'
                )
            )
            case '/switchCreateDocPDF' return (
                for $pdfSection in $param/value/switchCreateDocPDF
                return 
                    if ($pdfSection = $supportedPdfSections) then () else (
                        'Parameter ' || $op || ' not allowed for ''' || $path || '''. value "' || $pdfSection || '" SHALL be one of ' || string-join($supportedPdfSections, ', ')
                    )
            )
            case '/useCustomRetrieve' return (
                for $customParam in $param/value/useCustomRetrieve
                return 
                    if ($param/value/useCustomRetrieve[string-length() = 1]) then () else (
                        'Parameter ' || $op || ' not allowed for ''' || $path || '''. value SHALL be exactly 1 character or digit. Found "' || $param/value/useCustomRetrieve || '"'
                    )
            )
            default return (
                'Parameter ' || $op || ' not allowed for ''' || $path || '''. Path value not supported'
            )
     return
        if (empty($check)) then () else (
            error($errors:BAD_REQUEST,  string-join($check, ' '))
        )
};

declare %private function utilpr:patchProjectPublicationParametersParameters($parameters as element(parameters), $storedParameters as element(decor-parameters)) {
    
    for $param in $parameters/parameter
    let $op         := $param/@op
    let $path       := $param/@path
    let $value      := $param/@value
    let $pathpart   := substring-after($path, '/')
    return
        switch ($path)
        case '/switchCreateSchematron'
        case '/switchCreateSchematronWithWrapperIncludes'
        case '/switchCreateSchematronWithWarningsOnOpen'
        case '/switchCreateSchematronClosed'
        case '/switchCreateSchematronWithExplicitIncludes'
        case '/switchCreateDocHTML'
        case '/switchCreateDocSVG'
        case '/switchCreateDocDocbook'
        case '/useLocalAssets'
        case '/useLocalLogos'
        case '/useLatestDecorVersion'
        case '/inDevelopment'
        case '/switchCreateDatatypeChecks'
        case '/createDefaultInstancesForRepresentingTemplates'
        case '/switchCreateTreeTableHtml' return (
            let $new      := element {concat($pathpart, if ($value = ('true', 'on')) then 1 else 0)} {}
            let $stored   := $storedParameters/*[name() = ($pathpart || 1, $pathpart || 0)]
            
            return
                if ($stored) then update replace $stored with $new else update insert $new into $storedParameters
        )
        case '/defaultLanguage'
        case '/logLevel'
        case '/artdecordeeplinkprefix' return (
            let $new      := element {$pathpart} {data($value)}
            let $stored   := $storedParameters/*[name() = $pathpart]
            
            return
            switch ($param/@op)
            case ('add') (: fall through :)
            case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $storedParameters
            case ('remove') return update delete $stored
            default return ( (: unknown op :) )
        )
        case '/bindingBehavior' return (
            let $new      := element {$pathpart} {attribute valueSets {$value}}
            let $stored   := $storedParameters/*[name() = $pathpart]
            
            return
            switch ($param/@op)
            case ('add') (: fall through :)
            case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $storedParameters
            case ('remove') return update delete $stored
            default return ( (: unknown op :) )
        )
        case '/useCustomLogo' return (
            let $new      := 
                if ($param/@op = 'remove') then <useCustomLogo0/> else (
                    element {concat($pathpart, 1)} {$param/value/useCustomLogo/(@src, @href)[not(. = '')]}
                )
            let $stored   := $storedParameters/useCustomLogo0 | $storedParameters/useCustomLogo1
            
            return
                if ($stored) then update replace $stored with $new else update insert $new into $storedParameters
        )
        case '/switchCreateDocPDF' return (
            let $new      :=
                if ($param/@op = 'remove') then <switchCreateDocPDF0/> else 
                if ($param/value/switchCreateDocPDF[string-length() = 0]) then <switchCreateDocPDF1/> else (
                    <switchCreateDocPDF1 include="{string-join(distinct-values($param/value/switchCreateDocPDF), '')}"/>
                )
            let $stored   := $storedParameters/switchCreateDocPDF0 | $storedParameters/switchCreateDocPDF1
            
            return
                if ($stored) then update replace $stored with $new else update insert $new into $storedParameters
        )
        case '/useCustomRetrieve' return (
            let $new      :=
                if ($param/@op = 'remove') then () else (
                    <useCustomRetrieve1 hidecolumns="{string-join(distinct-values(($storedParameters/useCustomRetrieve/tokenize(normalize-space(replace(@hidecolumns,'(.)','$1 ')), '\s'), $param/value/useCustomRetrieve)), '')}"/>
                )
            let $stored   := $storedParameters/useCustomRetrieve0 | $storedParameters/useCustomRetrieve1
            
            return
            switch ($param/@op)
            case ('add') (: fall through :)
            case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $storedParameters
            case ('remove') return update delete $stored
            default return ( (: unknown op :) )
        )
        default return ( (: unknown path :) )
};

(:~ A wrapper around utillib:function-lookup() that throws a SERVER_ERROR, if the function is not found. :)
declare %private function utilpr:function-lookup($module as map(*), $qname as xs:QName, $arity as xs:nonNegativeInteger) as function(*)? {
    let $function := utillib:function-lookup($module, $qname, $arity)
    return
       if (exists($function))
       then $function
       else error($errors:SERVER_ERROR, 'Dynamically loaded function not found, function "' || $qname || '", arity ' || $arity)
};
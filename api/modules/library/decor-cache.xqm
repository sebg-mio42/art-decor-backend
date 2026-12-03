xquery version "3.0";
(:
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
(:~ API for maintenance of the Decor cache :)
module namespace decor-cache = "http://art-decor.org/ns/api/decor-cache";

import module namespace errors      = "http://e-editiones.org/roaster/errors";

(: TODO refactor references to art modules? :)
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "settings-lib.xqm";
import module namespace utillib     = "http://art-decor.org/ns/api/util" at "util-lib.xqm";
import module namespace utilserver  = "http://art-decor.org/ns/api/util-server" at "util-server-lib.xqm";


declare namespace http              = "http://expath.org/ns/http-client";
declare namespace f                 = "http://hl7.org/fhir";
declare namespace util              = "http://exist-db.org/xquery/util";

(: set timeout to 60 minutes = 3600 seconds = 3600000 ms :)
declare option exist:timeout "3600000";

(: set output size limit to 9M nodes (XML fragments), default is 1M nodes :)
declare option exist:output-size-limit "9000000";

declare variable $decor-cache:ERROR              := 'error';
declare variable $decor-cache:OK                 := 'ok';
declare variable $decor-cache:ONTHISSERVER       := 'on-this-server';
declare variable $decor-cache:ALREADYCACHED      := 'already-in-cache';

declare variable $decor-cache:debug              := true();

(: recursive function to get all repositories not existing on own server  :)
declare %private function decor-cache:prefetchRepositories($bbrs as element(buildingBlockRepository)*, $foundResults as item(), $trustedservermap as item(), $thisserverprojectids as item()*, $mkdir as xs:string?) as element(cacheme)* {
    
    let $results        := 
        for $bbr in $bbrs
        let $url    := $bbr/@url (: if (starts-with($bbr/@url, 'https://')) then replace($bbr/@url , 'https://', 'http://') else $bbr/@url :)
        let $ident  := $bbr/@ident
        group by $url, $ident
        return
            if (map:contains($foundResults, concat($ident, $url))) then () else (
                let $log            := 
                    if ($url = $utillib:strDecorServicesURL) then () else if ($decor-cache:debug) then 
                        util:log('INFO', 'Cache ' || $ident || ' at ' || $url || ' called from source(s): ' || string-join(distinct-values($bbr/ancestor::project/@prefix), ', '))
                    else ()

                return
                decor-cache:prefetchRepository($url, $ident, $trustedservermap, $thisserverprojectids, $mkdir)
            )
    
    (: map:merge is not supported by eXist 2.2 :)
    let $foundResults   := 
        map:merge((
            for $key in map:keys($foundResults) return map:entry($key, ''),
            for $key in distinct-values($bbrs/concat(@ident, @url)) return if (map:contains($foundResults, $key)) then () else map:entry($key, '')
        ))
    
    let $msg    := if ($decor-cache:debug) then util:log('INFO', 'Cache round bbrs=' || count($bbrs) || ' nested=' || count($results/buildingBlockRepository[empty(@format)] | $results/buildingBlockRepository[@format = 'decor'])) else ()

    return
        if ($results) then (
            $results | decor-cache:prefetchRepositories(
                $results/buildingBlockRepository[empty(@format)] | $results/buildingBlockRepository[@format = 'decor'],
                $foundResults,
                $trustedservermap,
                $thisserverprojectids,
                $mkdir
            )
        ) else ()
};

(: get stuff that doesn't live on our own server :)
(: https://expath.org/spec/http-client :)
declare %private function decor-cache:prefetchRepository($url as xs:string?, $ident as xs:string?, $trustedservermap as item(), $thisserverprojectids as item()*, $mkdir as xs:string?) as element()? {
    
    if ($url = $utillib:strDecorServicesURL) then () else (
        (:http://localhost:8877/exist/apps/api/project/demo1-/$extract?format=xml&mode=cache:)
        (:let $service-uri    := $url || 'RedirectCache?prefix=' || $ident:)
        (:let $service-uri    := $url || 'project/' || $ident || '/$extract?format=xml&amp;mode=cache':)
        let $service-uri    := $url || 'RetrieveProject?format=xml&amp;mode=cache&amp;prefix=' || $ident
        (: timeout 2 minutes = 120 seconds :)
        let $requestHeaders := 
            <http:request method="GET" href="{$service-uri}" timeout="120">
                <http:header name="Content-Type" value="application/xml"/>
                <http:header name="Cache-Control" value="no-cache"/>
                <http:header name="Max-Forwards" value="1"/>
            </http:request>
        let $cacheresponse  := 
            try {
                let $server-response := http:send-request($requestHeaders)
                return 
                   switch ($server-response[1]/@status)
                    case '200' return $server-response[position() gt 1]/descendant-or-self::decor
                    case '404' return <error>{'HTTP ' || $server-response[1]/@status || ' - ' || $server-response[1]/@message || ': ''' || $service-uri || '''.'}</error>
                    default return 
                        <error>
                            {'HTTP ' || $server-response[1]/@status || ' - ' || $server-response[1]/@message || ': ''' || $service-uri || ''' - message: ''' || $server-response[position() gt 1]/descendant-or-self::exception/message/text() || '''.'}
                        </error>
            } 
            catch * { 
                <error>Caught error {$err:code}: {$err:description}. Data: {$err:value}</error>
            }
        let $projectId      := $cacheresponse//project/@id
        let $rootisdecor    := name(($cacheresponse)[1]) = 'decor'
        
        (: delete all previously cached repos with this ident and url :)
        let $result         := 
            if ($rootisdecor) then (
                let $previous   := collection($mkdir)//cacheme[@bbrurl = $url][@bbrident = $ident]
                let $delete     := 
                    for $instance in $previous
                    return xmldb:remove($mkdir, util:document-name($instance))
                return ()
            ) else ()
        
        (: random id of newly cached file :)
        let $fileId         := util:uuid()

        (: compile a cachme record with meta data and the actual received repository :)
        let $xml            := 
            <cacheme bbrurl="{$url}" bbrident="{$ident}" format="decor">
            {
                if ($projectId) then attribute projectId {$projectId} else (),
                if (map:contains($trustedservermap, concat($ident, $url))) then
                    attribute isTrusted {'true'}
                else (),
                if ($rootisdecor) then (
                    attribute fileId {$fileId},
                    $cacheresponse
                )
                else ( 
                    attribute error {$cacheresponse}
                )
            }
            </cacheme>
        
        (: writing the actual received repository if not already on this server either in data or in cache :)
        let $projectIsHere    := $thisserverprojectids[. = $projectId]
        let $cachedProjectIds := collection($mkdir)//cacheme/decor/project/@id
        let $projectIsCached  := $cachedProjectIds[. = $projectId]
        let $result           := if ($rootisdecor and not($projectIsHere) and not($projectIsCached)) then xmldb:store($mkdir, concat($ident, $fileId, '.xml'), $xml) else ()
        let $cstatus          := if ($xml[not(empty(@error))]) then $decor-cache:ERROR else 
                                 if ($projectIsHere) then $decor-cache:ONTHISSERVER else 
                                 if ($projectIsCached) then $decor-cache:ALREADYCACHED else (
                                     $decor-cache:OK
                                 )
        let $log              := if ($decor-cache:debug) then
                                    if ($result) then 
                                        util:log('INFO', '... cached ' || $ident || ' at ' || $url || ' as ' || $fileId || ' status: ' || $cstatus || '... contains ' || count($xml//project/buildingBlockRepository) || ' BBRs')
                                    else (
                                        util:log('INFO', '... not cached again ' || $ident || ' status: ' || $cstatus || '... contains ' || count($xml//project/buildingBlockRepository) || ' BBRs')
                                    )
                                else ()
  
        (: return the cacheme skeleton only with all buildingBlockRepository items for recursive processing :)
        return
            <cacheme>
            {
                $xml/@*,
                attribute cachingStatus {$cstatus},
                for $b in $projectIsHere return <as url="{$utillib:strDecorServicesURL}" ident="{$b/../@prefix}"/>,
                for $b in $projectIsCached return <as url="{$b/ancestor::cacheme/@bbrurl}" ident="{$b/ancestor::cacheme/@bbrident}"/>,
                if ($cstatus = $decor-cache:OK) then $xml//project/buildingBlockRepository else ()
            }
            </cacheme>
    )
};

declare function decor-cache:updateDecorCache($authmap as map(*), $statusonly as xs:boolean, $cacheformat as xs:string, $method as xs:string) as element() {
    let $check              :=
        if ($authmap?groups = 'dba') then () else (
            error($errors:FORBIDDEN, 'You have to be dba for this function')
        )
    return
    switch ($cacheformat)
    case "decor" return
        if ($statusonly) then (
            $setlib:colDecorCache/cachedBuildingBlockRepositories
        )
        else (
            (: make directory :)
            let $dirname := "bbr"
            let $mkdir := xmldb:create-collection($setlib:strDecorCache, concat('/', $dirname))
            
            (: create or update progress indication :)
            let $timeStamp1  := current-dateTime()
            let $result := xmldb:store($mkdir, 'progress.xml', <progress started="{$timeStamp1}" dir="{$dirname}"/>)
            
            (: overall bbr references <buildingBlockRepository url="http://localhost:8877/decor/services/" ident="ad1bbr-"/> :)
            let $trustedservermap :=
                map:merge(
                    for $bbr in utilserver:getServerExternalRepositories()
                    let $urlident := concat($bbr/@ident, $bbr/@url)
                    group by $urlident
                    return
                        map:entry($urlident, $bbr[1])
                )

            (: obtain a list of all project ids on this server :)
            let $thisdecors := $setlib:colDecorData/decor
            let $thisserverprojectids
                            := $thisdecors/project/@id

            (: obtain a list of all explicitly mentioned buildingBlockRepository items in prpjects on this server :)
            let $bbrrefs    := $setlib:colDecorData//project/buildingBlockRepository[empty(@format)] | 
                               $setlib:colDecorData//project/buildingBlockRepository[@format = 'decor']

            (: prefetch all repos recursively :)
            let $bbrsfound  := decor-cache:prefetchRepositories($bbrrefs, map:merge(()), $trustedservermap, $thisserverprojectids, $mkdir)
            
            (: eliminate duplicate signatures and bbr urls that indicate that the project resides on this very server :)
            let $log        := util:log('INFO', 'Cache refreshing, format=decor, triggered by ' || $method || ' for ' || $utillib:strDecorServicesURL)
            
            (: record the result :)
            let $timeStamp2  := current-dateTime()
            let $tmp        := <progress started="{$timeStamp1}" stopped="{$timeStamp2}" dir="{$dirname}" count="{count($bbrsfound)}"/>
            let $result     := xmldb:store($mkdir, 'progress.xml', $tmp)
            let $log        := util:log('INFO', 'Cache refreshed, format=decor, in total ' || count($bbrsfound) || ' BBRs')
            
            let $foundok    :=
                for $x in $bbrsfound[empty(@error)]
                let $url    := $x/@bbrurl
                let $ident  := $x/@bbrident
                group by $url, $ident
                order by $x/@bbrurl, $x/@bbrident
                return (
                    let $e    := ($x[@isTrusted], $x)[1]
                    return
                        <ok url="{$e/@bbrurl}" ident="{$e/@bbrident}" format="{$cacheformat}" cachingStatus="{$e/@cachingStatus}">{$e/@isTrusted, $e/@projectId, $e/as}</ok>
                )
            
            let $founderror :=
                for $x in $bbrsfound[@error]
                let $url    := $x/@bbrurl
                let $ident  := $x/@bbrident
                group by $url, $ident
                order by $url, $ident
                return  (
                    let $e    := ($x[@isTrusted], $x)[1]
                    return
                        <unreachable url="{$e/@bbrurl}" ident="{$e/@bbrident}" format="{$cacheformat}" cachingStatus="{$e/@cachingStatus}">{$e/@isTrusted, $e/@error, $e/@projectId, $e/as}</unreachable>
                )
            
            let $bbrcount   := count($foundok)
            let $bbrerrors  := count($founderror)
            let $timeStamp  := current-dateTime()
            
            let $allbbrs :=
                <cachedBuildingBlockRepositories 
                    status="OK" count="{$bbrcount}" errors="{$bbrerrors}" time="{$timeStamp}" dir="{$dirname}" method="{$method}">
                {
                    (: store only BBRs with unique project ids :)
                    $foundok,
                    $founderror
                }
                </cachedBuildingBlockRepositories>
            
            (: renew current cache :)
            let $result := xmldb:store($mkdir, 'cache.xml', $allbbrs)
            
            return 
                doc($result)/*
        )
    case "fhir" return
        if ($statusonly) then (
            $setlib:colDecorCache/cachedBuildingBlockRepositories
        )
        else (
            
            (: make directory :)
            let $dirname := "fhir"
            let $mkdir := xmldb:create-collection($setlib:strDecorCache, concat('/', $dirname))
            
            (: create or update progress indictaion :)
            let $timeStamp  := current-dateTime()
            let $result := xmldb:store($mkdir, 'progress.xml', <progress started="{$timeStamp}" dir="{$dirname}"/>)
            
            (: overall bbr references <buildingBlockRepository url="http://localhost:8877/decor/services/" ident="ad1bbr-"/> :)
            let $thisserverbbrs := $setlib:colDecorData//project/buildingBlockRepository[@format = 'fhir']
            
            let $requestHeaders :=
                <http:request method="GET">
                    <http:header name="Content-Type" value="application/fhir+xml"/>
                    <http:header name="Cache-Control" value="no-cache"/>
                    <http:header name="Max-Forwards" value="1"/>
                </http:request>
            
            let $bbrsfound      :=
                for $repository in $thisserverbbrs
                return
                    try {
                        let $url := concat($repository/@url, 'StructureDefinition')
                        let $server-response := http:send-request($requestHeaders, $url)
                        return (
                            <cacheme bbrurl="{$repository/@url}" bbrident="{$repository/@ident}" fileId="{util:uuid()}" format="{$cacheformat}" projectId="{$repository/ancestor::project[1]/@id}">
                            {
                                if ($server-response[1]/@status = '200' and $server-response instance of element()) then 
                                    $server-response[position() gt 1]/descendant-or-self::f:Bundle 
                                else
                                if ($server-response[1]/@status = '200') then () else (
                                     attribute error {'HTTP ' || $server-response[1]/@status || ' ' || $server-response[1]/@message }
                                )
                            }
                            </cacheme>
                        )
                    }
                    catch * {
                        <unreachable url="{$repository/@url}" ident="{$repository/@ident}" format="{$cacheformat}">
                        {
                            attribute error {'Caught error ' || $err:code || ': ' || $err:description || '. Data: ' || $err:value}
                        }
                        </unreachable>
                    }
            
            let $foundok    :=
                for $x in $bbrsfound[empty(@error)]
                let $id     := $x/@projectId
                group by $id
                order by $x/@bbrurl, $x/@bbrident
                return (
                    let $e    := ($x[@isTrusted], $x)[1]
                    return
                        <ok url="{$e/@bbrurl}" ident="{$e/@bbrident}" format="{$cacheformat}">{$e/@isTrusted, $e}</ok>
                )
            
            let $founderror :=
                for $x in $bbrsfound[@error]
                let $url    := $x/@bbrurl
                let $ident  := $x/@bbrident
                group by $url, $ident
                order by $url, $ident
                return  (
                    let $e    := ($x[@isTrusted], $x)[1]
                    return
                        <unreachable url="{$e/@bbrurl}" ident="{$e/@bbrident}" format="{$cacheformat}">{$e/@isTrusted, $e/@error}</unreachable>
                )
                
            let $bbrcount   := count($foundok/f:Bundle)
            let $bbrerrors  := count($founderror)
            let $timeStamp  := current-dateTime()
            
            let $allbbrs :=
                <cachedBuildingBlockRepositories status="OK" count="{$bbrcount}" errors="{$bbrerrors}" time="{$timeStamp}" dir="{$dirname}">
                {
                    (: store only BBRs with unique project ids :)
                    $foundok,
                    $founderror
                }
                </cachedBuildingBlockRepositories>
            
            (: renew current cache :)
            let $result := xmldb:store($mkdir, 'cache.xml', $allbbrs)
            
            return
                doc($result)/*
        )
    default return (
        error($errors:FORBIDDEN, 'Unsupported cache format. Found ''' || $cacheformat || '''. Expected one of: ''decor'', ''fhir''.')
    )
};

declare function decor-cache:getLastCacheRefresh($dir as xs:string) as element()? {
    let $lrf := <cachedBuildingBlockRepositories time="{$setlib:colDecorCache/cachedBuildingBlockRepositories[@dir = $dir]/@time}"/>
    return 
        $lrf
};

declare function decor-cache:getProgressCacheRefresh($dir as xs:string) as element()? {
    let $lrf := <progress started="{$setlib:colDecorCache/progress[@dir = $dir]/@started}"/>
    return 
        $lrf
};

declare function decor-cache:addCache($decor as element()?) as element()? {
    
    if ($decor) then (
        <decor>
        {
            $decor/(@* except (@deeplinkprefix | @deeplinkprefixservices)),
            if ($utillib:strArtURL[not(. = '')]) then attribute deeplinkprefix {$utillib:strArtURL} else (),
            if ($utillib:strDecorServicesURL[not(. = '')]) then attribute deeplinkprefixservices {$utillib:strDecorServicesURL} else (),
            $decor/node()
        }
        </decor>
    )
    else ()
};

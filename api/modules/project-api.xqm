xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
(:~ Project API allows read, create, update, delete of DECOR project properties :)
module namespace prapi              = "http://art-decor.org/ns/api/project";

import module namespace roaster     = "http://e-editiones.org/roaster";
import module namespace errors      = "http://e-editiones.org/roaster/errors";

import module namespace utilpr      = "http://art-decor.org/ns/api/util-project" at "library/util-project-lib.xqm";

import module namespace utillib     = "http://art-decor.org/ns/api/util" at "library/util-lib.xqm";
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "library/settings-lib.xqm";
import module namespace decorlib    = "http://art-decor.org/ns/api/decor" at "library/decor-lib.xqm";

import module namespace hist        = "http://art-decor.org/ns/api/history" at "library/history-lib.xqm";

import module namespace ada         = "http://art-decor.org/ns/ada-common" at "../../ada/modules/ada-common.xqm";
import module namespace complib     = "http://art-decor.org/ns/api/compile" at "library/compile-lib.xqm";

declare namespace xmldb             = "http://exist-db.org/xquery/xmldb";
declare namespace json              = "http://www.json.org";

(: set output size limit to 9M nodes (XML fragments), default is 1M nodes :)
declare option exist:output-size-limit "9000000";

(: this is a "missing image" binary inline image to return upon failure :)
declare %private variable $prapi:MISSING-IMAGE-INLINE-IMG               := xs:base64Binary(concat(
        'iVBORw0KGgoAAAANSUhEUgAAACYAAAAmCAIAAAAnX375AAAAAXNSR0IArs4c6QAAAapJREFUeJzsl21vwVAUgP3/f8T6grEQIhFELUQVMfESIZga9iQ3a0RWuvZosqTPp6p7z9N7es5', 
        'tm7rETipRxqBcrVaWZb2LQsDZbOarHI1G6XRa07QXIQhFwG6366scj8cMMk2zWCy+SZDNZgnY6/UeKHO53Hq9/orMfr/n0llrIOV2uw1aDP64rvuvlJvN5nA4xKQ8n89UuWEYhUKBFr',
        'ojYKSMcrfbUXXUMDPb7bafbzqdOo4jozwej+VyWTXZcDj81Udo+qFUKp1OJwElcEwv85eXupscdjodZpH8xWIho7yBVNdqNW/AfD5HRuZ1XW82m09RtlqtTCZDGul0+p0DpYR8Ps8FC',
        'ShJo5ex6zVVKhWWxYH5A3Nt2xZQLpdLNIPBQJWS5+DktU+dYYBXROGV9Xpd7fXVatXLoR9cBJmIpFRLVBDOeATTG41GeCV3kbvFz9fAUEFoVBGFXOVnKNTt/JuSBrhEBnFQJZsq240T',
        'mX6/T54DvRWowtMkUM0aSClIokyUz1PygcCzUBeFgPc+ENgbJ5PJhygE5J3UVxkPifJJfAMAAP//AwDyvE7WftbmXgAAAABJRU5ErkJggg=='));

(:~ Retrieves DECOR project list

    @param $bearer-token            - optional. provides authorization for the user. The token, if available, should be on the X-Auth-Token HTTP Header
    @param $searchTerms             - optional. Comma separated list of terms that results should match in project/name element. Results all if empty
    @param $projectPrefix           - optional. limits scope to this project only
    @param $repository              - optional. boolean. limits scope to projects marked as repository, or not
    @param $experimental            - optional. boolean. limits scope to projects marked as experimental, or not
    @param $author                  - optional. boolean. limits scope to projects where user is marked as author, or not
    @param $changeddate             - optional. optional. by project changed date. yyyy-mm-dd that may be prefixed with gt (greater than), lt (smaller than), ge (greater or equal than), le (smaller than)
    @param $sortorder               - optional. Sort order. Default is ascending. Only other option is descending.
    @param $max                     - optional integer, maximum number of results
    @return list with zero to many projects
    @since 2020-08-11
:)
declare function prapi:getDecorProjectList($request as map(*)) {

    let $searchTerms            := 
        typeswitch ($request?parameters?search) 
        case xs:string return 
            array:flatten(
                for $s in $request?parameters?search[string-length() gt 0]
                return tokenize(lower-case($s),'\s')
            )
        default return array:flatten($request?parameters?search)
    let $projectPrefixOrId      := $request?parameters?prefix[not(. = '')]
    let $repository             := $request?parameters?repository
    let $experimental           := $request?parameters?experimental
    let $author                 := $request?parameters?author
    let $changedafter           := $request?parameters?changeddate[not(. = '')]
    let $sort                   := $request?parameters?sort[string-length() gt 0]
    let $sortorder              := $request?parameters?sortorder[. = 'descending']
    let $max                    := $request?parameters?max
    
    let $decors                 := if (empty($projectPrefixOrId)) then utillib:getDecorByPrefix('*') else utillib:getDecor($projectPrefixOrId)

    let $results                := utilpr:getDecorProjectList($request?user, $searchTerms, $decors, $repository, $experimental, $author, $changedafter, $sort, $sortorder)
    
    let $count                  := count($results)
    let $allcnt                 := count($decors)
    let $max                    := if ($max ge 1) then $max else $count
    
    return
        <list artifact="PROJECT" current="{if ($count le $max) then $count else $max}" total="{$count}" all="{$allcnt}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            utillib:addJsonArrayToElements(subsequence($results, 1, $max))
        }
        </list>
};

(:~ Retrieves DECOR project based on $projectPrefixOrId. Optionally includes ART-DECOR Release and Archive Manager (ADRAM) information
    @param $projectPrefixOrId       - required path part which may be its prefix or its oid
    @param $language                - optional string parameter to return certain information with. Defaults for project default language
    @param $checkadram              - optional boolean parameter to include ADRAM information or not. Default is false
    @return project as JSON object
    @since 2020-05-03
:)
declare function prapi:getDecorProject($request as map(*)) {

    let $authmap                := $request?user
    let $project                := $request?parameters?project[not(. = '')]
    let $checkadram             := $request?parameters?checkadram = true()
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $results                := utilpr:getDecorInfo($authmap, $project, $checkadram)

    return
        if (empty($results)) then (
            roaster:response(404, "application/json", ())
        )
        else
        if (count($results) gt 1) then (
            error($errors:SERVER_ERROR, concat("Found multiple projects for project '", $project, "'. Expected 0..1. Alert your administrator as this should not be possible."))
        )
        else (
            for $result in $results
            return
                element {name($result)} {
                    $result/@*,
                    namespace {"json"} {"http://www.json.org"},
                    utillib:addJsonArrayToElements($result/*)
                }
        )

};

(:~ Create DECOR project. Optionally includes ART-DECOR Release and Archive Manager (ADRAM) information
    @param $projectPrefixOrId           - required path part which may be its prefix or its oid
    @param $language                    - optional string parameter to return certain information with. Defaults for project default language
    @param $checkadram                  - optional boolean parameter to include ADRAM information or not. Default is false
    @return project as JSON object
    @since 2020-05-03
:)
declare function prapi:postDecorProject($request as map(*)) {

    let $authmap                := $request?user
    let $data                   := utillib:getBodyAsXml($request?body, 'project', ())
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    
    let $check                  :=
        if ($data) then () else (
            error($errors:BAD_REQUEST, 'Request SHALL have data')
        )
    
    let $results                := utilpr:postDecorInfo($authmap, $data)

    return
        if (empty($results)) then (
            error($errors:SERVER_ERROR, 'Project not returned after successful creation. Please inform your server administrator.')
        )
        else
        if (count($results) gt 1) then (
            error($errors:SERVER_ERROR, concat("Found multiple projects for project '", string-join(distinct-values($results/@prefix), ' '), "'. Expected 1..1. Alert your administrator as this should not be possible."))
        )
        else (
            roaster:response(201, 
              for $result in $results
              return
                  element {name($result)} {
                      $result/@*,
                      namespace {"json"} {"http://www.json.org"},
                      utillib:addJsonArrayToElements($result/*)
                  }
            )
        )
};

(:~ Update DECOR project parts. Expect array of parameter objects, each containing RFC 6902 compliant contents. Note: RestXQ does not do PATCH (yet), but that would be the preferred option.

    { "op": "[add|remove|replace]", "path": "[e.g. /repository|/name]", "value": "[string|object]" }

    where

    * op - add or remove or replace
    * path - paths to the object: e.g. /repository|/name
    * value - as relevant for the path

    @param $bearer-token             - required. provides authorization for the user. The token should be on the X-Auth-Token HTTP Header
    @param $project                  - required. the id or prefix for the project to update 
    @param $request-body             - required. json body containing array of parameter objects each containing RFC 6902 compliant contents
    @return project structure including generated meta data
    @since 2020-05-03
    @see http://tools.ietf.org/html/rfc6902
:)
declare function prapi:patchProject($request as map(*)) {

    let $authmap                := $request?user
    let $project                := $request?parameters?project[not(. = '')]
    let $data                   := utillib:getBodyAsXml($request?body, 'parameters', ())
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
        
    let $check                  :=
        if ($data) then () else (
            error($errors:BAD_REQUEST, 'Request SHALL have data')
        )
        
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $checkadram             := $request?parameters?checkadram = true()
    
    let $results                := utilpr:patchProject($authmap, $project, $data, $checkadram)
    
    return (
        roaster:response(200, 
              for $result in $results
              return
                  element {name($result)} {
                      $result/@*,
                      namespace {"json"} {"http://www.json.org"},
                      utillib:addJsonArrayToElements($result/*)
                  }
            )
    )

};

(:~ Deletes DECOR project based on $projectPrefixOrId. **dba only**
    @param $projectPrefixOrId           - required path part which may be its prefix or its oid
    @return nothing
    @since 2020-05-03
:)
declare function prapi:deleteDecorProject($request as map(*)) {

    let $authmap                := $request?user
    let $project                := $request?parameters?project[string-length() gt 0]
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else if ($authmap?groups = 'dba') then ()
        else (
            error($errors:FORBIDDEN, 'You need to be dba for this feature')
        )
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $results                :=  utillib:getDecor($project)
    
    let $check                  :=
        if (count($results) gt 1) then
            error($errors:SERVER_ERROR, concat("Found multiple projects for project '", $project, "'. Expected 0..1. Alert your administrator as this should not be possible."))
        else ()
    
    let $delete                 := for $r in $results return xmldb:remove(util:collection-name($r))
    
    return
        roaster:response(204, ())

};

(:~ Retrieves DECOR project author list based on $projectPrefixOrId
    @param $projectPrefixOrId           - required path part which may be its prefix or its oid
    @return project author list
    @since 2020-05-03
:)
declare function prapi:getProjectAuthorList($request as map(*)) {

    let $authmap                := $request?user
    let $project                := $request?parameters?project[not(. = '')]
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $results                := utilpr:getProjectAuthorList($authmap, $project)
    
    let $current                := count($results)
    let $total                  := count($results)
    let $allcnt                 := count($results)
    
    return
        <list artifact="PROJECTAUTHORS" current="{$current}" total="{$total}" all="{$allcnt}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            utillib:addJsonArrayToElements($results)
        }
        </list>
};

(:~ Retrieves DECOR project history of artefacts based on $projectPrefixOrId
    @param $projectPrefixOrId           - required path part which may be its prefix or its oid
    @param $language                    - optional string parameter to return certain information with. Defaults for project default language
    @return project as JSON object
    @since 2021-01-19
:)
declare function prapi:getDecorProjectHistory($request as map(*)) {

    let $authmap                := $request?user
    let $project                := $request?parameters?project[not(. = '')]
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $decor                  := decorlib:getDecorProject($project)
    let $projectPrefix          := $decor/project/@prefix
    (: set the limit, defaults to 50, later as a parameter between 0 ... maybe 1,000? :)
    let $limit                  := 50
    
    let $results                := if (empty($decor)) then () else hist:ListHistory($authmap, (), $projectPrefix, (), (), $limit)    
    
    let $collhistories          := collection($setlib:strDecorHistory || '/' || substring($projectPrefix, 1, string-length($projectPrefix) - 1))/histories
    let $total                  := count($collhistories/history)
    let $count                  := count($results)

    return
        <project id="{$decor/project/@id}" prefix="{$projectPrefix}" defaultLanguage="{$decor/project/@defaultLanguage}" current="{if ($limit > $count) then $count else $limit}" total="{$total}" xmlns:json="http://www.json.org">
        {
            utillib:addJsonArrayToElements($results)
        }
        </project>

};

(:~ Retrieves DECOR project ids list based on $projectPrefixOrId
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
declare function prapi:getDecorProjectIds($request as map(*)) {

    let $projectPrefixOrId      := $request?parameters?project[not(. = '')]
    let $projectVersion         := $request?parameters?release[not(. = '')]
    let $projectLanguage        := $request?parameters?language[not(. = '')]
    
    let $searchTerms            := 
        typeswitch ($request?parameters?search) 
        case xs:string return 
            array:flatten(
                for $s in ($request?parameters?search, $request?parameters?id, $request?parameters?name)[string-length() gt 0]
                return tokenize($s,'\s')
            )
        default return array:flatten(($request?parameters?search, $request?parameters?id, $request?parameters?name))
    
    let $localonly              := $request?parameters?localonly = true()
    let $sort                   := $request?parameters?sort[not(. = '')]
    let $sort                   := if (empty($sort)) then () else lower-case($sort[1])
    let $sortorder              := ($request?parameters?sortorder[. = 'descending'])[1]
    
    let $check                  :=
        if (empty($projectPrefixOrId)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $results                := utilpr:getDecorProjectIds($projectPrefixOrId, $projectVersion, $projectLanguage, $searchTerms, $localonly, $sort, $sortorder)
    
    let $count                  := count($results)
    let $max                    := $count
    let $allcnt                 := $count
    
    return
        <list artifact="IDS" current="{if ($count le $max) then $count else $max}" total="{$count}" all="{$allcnt}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            utillib:addJsonArrayToElements($results)
        }
        </list>
};

(:~ Retrieves DECOR id from project based on $projectPrefixOrId.
    @param $projectPrefixOrId           - required path part which may be its prefix or its oid
    @param $id                          - required path part which is the oid of the id to retrieve information for
    @param $release                     - optional date time of a DECOR release instead of the live version
    @param $language                    - optional string parameter for the exact release language to retrieve from
    @return id as JSON object
    @since 2020-05-03
:)
declare function prapi:getDecorProjectId($request as map(*)) {

    let $projectPrefixOrId      := $request?parameters?project[not(. = '')]
    let $id                     := $request?parameters?id[not(. = '')]
    let $projectVersion         := $request?parameters?release[not(. = '')]
    let $projectLanguage        := $request?parameters?language[not(. = '')]
    
    let $check                  :=
        if (empty($projectPrefixOrId)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    let $check                  :=
        if (empty($id)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter id')
        else ()
    
    let $results                := utilpr:getDecorProjectId($projectPrefixOrId, $id, $projectVersion, $projectLanguage)

    return
        if (empty($results)) then (
            roaster:response(404, "application/json", ())
        )
        else
        if (count($results) gt 1) then (
            error($errors:SERVER_ERROR, concat('"Found multiple ids for "', $id, '" in project "', $projectPrefixOrId, '". Expected 0..1. Alert your administrator as this should not be possible.'))
        )
        else (
            for $result in $results
            return
                element {name($result)} {
                    $result/@*,
                    namespace {"json"} {"http://www.json.org"},
                    utillib:addJsonArrayToElements($result/*)
                }
        )

};

(:~ Retrieves DECOR project logo or a list thereof
    @param $projectPrefixOrId       - required path part which may be its prefix or its oid
    @param $projectLogo             - optional uri. request a specific logo to be returned. param is ignored when mode='list'
    @param $mode                    - optional boolean. If true returns the list of available logos
    @return project logo or list object with avaialble logos
    @since 2020-05-03
:)
declare function prapi:getDecorProjectLogo($request as map(*)) {

    let $projectPrefixOrId      := $request?parameters?project[not(. = '')]
    let $projectLogo            := $request?parameters?logo[not(. = '')]
    let $mode                   := $request?parameters?mode
    
    let $check                  :=
        if (empty($projectPrefixOrId)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()    
    
    let $decor                  := utillib:getDecor($projectPrefixOrId)
    
    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, concat('Project with prefix or id ''', $projectPrefixOrId, ''', does not exist.'))
        )

    return
        if ($mode = 'list') then (
            
            let $results        := utilpr:getDecorLogoList($decor/project)
            
            return
            <list artifact="LOGOS" current="{sum($results/xs:integer(@current))}" total="{sum($results/xs:integer(@total))}" all="{sum($results/xs:integer(@all))}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
            {
                utillib:addJsonArrayToElements($results/*)               
            }
            </list>
        )
        else (

            let $logosrc        := utilpr:getDecorLogo($decor/project, $projectLogo)            
            
            let $logoext        := tokenize($logosrc,'\.')[last()]
            let $logofilename   := tokenize($logosrc,'/')[last()]
            
            return
            if (response:exists()) then (
                if (starts-with($logosrc,'http')) then (
                    response:redirect-to(xs:anyURI($logosrc))
                ) else (
                    (: instruct client to cache 7 days. which is 7 * 24 * 60 * 60 = 604800 seconds :)
                    response:set-header("Cache-Control", "max-age=604800"),
                    response:stream-binary(util:binary-doc($logosrc), concat('image/',$logoext), $logofilename)
                )
            )
            else (
                (: testing from eXide or oXygen:)
                <logo src="{$logosrc}" mediaType="{concat('image/',$logoext)}" name="{$logofilename}"/>
            )
        )
};

(:~ Retrieves DECOR image/blob from project subfolder
    @param $project                 - required path part which may be its prefix or its oid
    @param $name                    - name of the specific blob to be returned
    @return image/blob
    @since 2022-10-12
:)
declare function prapi:getDecorProjectBlob($request as map(*)) {

    let $project                := $request?parameters?project[not(. = '')]
    let $blob                   := $request?parameters?name[not(. = '')]
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $check                  :=
        if (empty($blob)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter name (of blob)')
        else ()
    
    let $blobsrc                := utilpr:getDecorBlob($project, $blob)
        
    let $blobext                := tokenize($blobsrc,'\.')[last()]
    let $blobfilename           := tokenize($blobsrc,'/')[last()]
    
    return
        if (response:exists() and string-length($blobfilename) > 6) then (
            (: instruct client to cache 7 days. which is 7 * 24 * 60 * 60 = 604800 seconds :)
            response:set-header("Cache-Control", "max-age=604800"),
            response:stream-binary(util:binary-doc($blobsrc), ('image/' || $blobext), $blobfilename)
        ) else (
            (: this is a "missing image" binary inline image to return upon failure :)
            response:stream-binary($prapi:MISSING-IMAGE-INLINE-IMG, 'image/png', 'missing-blob.png')
        )
};

(:~ Creates DECOR image/blob in project subfolder
    @param $project                 - required path part which may be project's prefix or oid
    @body                           - <file type=“{media type}“ base64=“{img b64 encoded}“/>
    @return name of the blob in blob directory
    @since 2022-10-12
:)
declare function prapi:postDecorProjectBlob($request as map(*)) {

    let $authmap                := $request?user
    let $project                := $request?parameters?project[not(. = '')]
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $check                  :=
        if (empty($request?body)) then 
            error($errors:BAD_REQUEST, 'Request SHALL have data')
        else ()

    (: split this embedded img, format eg "data:image/png;base64,iVBORw0KGgoAAAANSUh…", into media type and b64 binary data of the image :)
    let $embeddedUri            := $request?body?base64
    let $mediaType              := $request?body?type

    return utilpr:postDecorBlob($authmap, $project, $mediaType, $embeddedUri)
};

(:~ Convert all project code systems to Centralized ART-DECOR Terminology Services (CADTS)
    @param $project                 - list of project prefix or its id (oid). Note that you have to be dba to run without this parameter. You have to be project author for all projects you supply.
    @return a list of scheduled tasks
    @since 
:)
declare function prapi:postDecorProjectCodeSystemsInCADTS($request as map(*)) {
    
    let $authmap                := $request?user
    let $project                := 
        typeswitch ($request?parameters?project) 
        case xs:string return 
            array:flatten(
                for $s in $request?parameters?project[string-length() gt 0]
                return tokenize($s,'\s')
            )
        default return array:flatten($request?parameters?project)
    let $project                := $project[not(. = '*')]
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    
    let $results                := utilpr:postDecorProjectCodeSystemsInCADTS($authmap, $project)
    
    return
        <list artifact="SCHEDULEDTASKS" current="{sum($results/xs:integer(@current))}" total="{sum($results/xs:integer(@total))}" all="{sum($results/xs:integer(@all))}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            utillib:addJsonArrayToElements($results/*)               
        }
        </list>
};

(: =======================                           RUNTIME START                                                    ======================== :)

(:~ Retrieve listing of runtime environments
    @param $projectPrefix               - required. project prefix of the project to retrieve the listing for
    @param $compilationId               - optional. reference to a particular runtime environmnent. Required only if $download is true
    @param $download                    - required. If true retieves the $specificref as zip
    @return zip file or xml listing of environments
:)
declare function prapi:getProjectRuntime($request as map(*)) {
    
    let $authmap                := $request?user
    let $project                := $request?parameters?project[not(. = '')]
    let $compilationId          := $request?parameters?compilationId[not(. = '')]
    let $download               := $request?parameters?download = true()
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
        
    let $decor                  := utillib:getDecor($project)
    
    let $check                  :=
        if ($decor) then () else (
            error($errors:BAD_REQUEST, concat('Project with prefix or id ''', $project, ''', does not exist.'))
        )
    
    let $results                := utilpr:getProjectRuntime($authmap, $decor, $compilationId, $download)

    return
    if ($download) then
        let $specificref        := $results
        
        let $compiledF          := $setlib:colDecorVersion//compiled[@for = $decor/project/@prefix][@as = $specificref][ancestor::compilation][@status = 'active']/zip
        
        return
            if ($compiledF) then (
                response:set-header("Cache-Control", "max-age=604800"),
                response:stream-binary(xs:base64Binary($compiledF/text()), 'application/zip', $specificref || '.zip')
            )
            else (
                roaster:response(404, 'application/zip')
            )
    
    else 
        <list artifact="RUNTIME" current="{sum($results/xs:integer(@current))}" total="{sum($results/xs:integer(@total))}" all="{sum($results/xs:integer(@all))}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            utillib:addJsonArrayToElements($results/*)               
        }
        </list>
};

(:~ Create new runtime environment and return the listing of runtime environments
    @param $project                 - required. project prefix or id of the project to create the environment for
    @return xml listing of environments
:)
declare function prapi:postProjectRuntime($request as map(*)) {
    
    let $authmap                := $request?user
    let $project                := $request?parameters?project[not(. = '')]
    let $data                   := utillib:getBodyAsXml($request?body, 'decor-parameters', ()) 

    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $check                  :=
        if ($data) then () else (
            error($errors:BAD_REQUEST, 'Request SHALL have data')
        )
    
    (:
        1. Compile project
        2. Publish or submit to ADRAM
    :)
    let $results                := utilpr:postProjectRuntime($authmap, $project, $data)
    
    return
        <list artifact="RUNTIME" current="{sum($results/xs:integer(@current))}" total="{sum($results/xs:integer(@total))}" all="{sum($results/xs:integer(@all))}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            utillib:addJsonArrayToElements($results/*)               
        }
        </list>
};

(:~ Deletes runtime environment
    @param $project                 - required. project prefix or id of the project to create the environment for
    @param $specificref             - required. reference to the runtime environmnent
    @return xml listing of environments
:)
declare function prapi:deleteProjectRuntime($request as map(*)) {
    
    let $authmap                := $request?user
    let $project                := $request?parameters?project[not(. = '')]
    let $compilationId          := $request?parameters?compilationId[not(. = '')]
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $check                  :=
        if (matches($compilationId, '^([1-9][0-9]*(\.[0-9]+)*)|([0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12})$', 'i')) then () else (
            error($errors:BAD_REQUEST, 'Parameter compilationId SHALL be an oid or uuid. Found: ' || $compilationId)
        )
    
    let $results                := utilpr:deleteProjectRuntime($authmap, $project, $compilationId)
    
    return  roaster:response(204, ())
};

(: =======================                           RUNTIME END                                                      ======================== :)

(: =======================                       SCHEDULED-TASK START                                                 ======================== :)

declare function prapi:getProjectScheduledTasks($request as map(*)) {
    
    let $authmap                := $request?user
    let $project                := tokenize(normalize-space(string-join($request?parameters?project, ' ')), ' ')[not(. = '')]
    let $taskId                 := $request?parameters?id[not(. = '')]
    let $taskType               := $request?parameters?type[not(. = '')]
    let $taskBy                 := $request?parameters?by[not(. = '')]
    let $sort                   := $request?parameters?sort[not(. = '')]
    let $sortOrder              := $request?parameters?sortorder[not(. = '')]
    
    let $results                := utilpr:getProjectScheduledTasks($authmap, $project, $taskId, $taskType, $taskBy, $sort, $sortOrder)
    
    return 
        <list artifact="SCHEDULEDTASKS" current="{sum($results/xs:integer(@current))}" total="{sum($results/xs:integer(@total))}" all="{sum($results/xs:integer(@all))}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            utillib:addJsonArrayToElements($results/*)               
        }
        </list>
};

declare function prapi:deleteProjectScheduledTasks($request as map(*)) {
    
    let $authmap                := $request?user
    let $project                := tokenize(normalize-space(string-join($request?parameters?project, ' ')), ' ')[not(. = '')][not(. = '*')]
    let $taskId                 := $request?parameters?id[not(. = '')]
    let $taskType               := $request?parameters?type[not(. = '')]
    let $taskBy                 := $request?parameters?by[not(. = '')]
    let $tasksInError           := $request?parameters?error = true()
    let $sort                   := $request?parameters?sort[not(. = '')]
    let $sortOrder              := $request?parameters?sortorder[not(. = '')]
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
   
    let $results                := utilpr:deleteProjectScheduledTasks($authmap, $project, $taskId, $taskType, $taskBy, $tasksInError, $sort, $sortOrder)
    
    let $results                :=
        <list artifact="SCHEDULEDTASKS" current="{sum($results/xs:integer(@current))}" total="{sum($results/xs:integer(@total))}" all="{sum($results/xs:integer(@all))}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            utillib:addJsonArrayToElements($results/*)               
        }
        </list>
    
    return
        roaster:response(200, (), $results, map { "Last-Modified": $results/@lastModifiedDate })
};

(: =======================                       SCHEDULED-TASK END                                                   ======================== :)

(: =======================                           CHECK START                                                      ======================== :)

(:~ Get a projects consistency check results
    @param $projectPrefixOrId       - required path part which may be its prefix or its oid
    @return check results
    @since 2021-01-19
:)
declare function prapi:getProjectCheck($request as map(*)) {

    let $authmap                := $request?user
    let $project                := $request?parameters?project[not(. = '')]
    let $datesOnly              := $request?parameters?datesonly = true()
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $results                := utilpr:getProjectCheck($project, $datesOnly)
    
    return
        <list artifact="REPORTS" current="{sum($results/xs:integer(@current))}" total="{sum($results/xs:integer(@total))}" all="{sum($results/xs:integer(@all))}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            utillib:addJsonArrayToElements($results/*)
        }
        </list>
};

(:~ Check a projects consistency
    @param $projectPrefixOrId       - required path part which may be its prefix or its oid
    @return check results
    @since 2021-01-19
:)
declare function prapi:postProjectCheck($request as map(*)) {

    let $authmap                := $request?user
    let $project                := $request?parameters?project[string-length() gt 0]
    let $data                   := utillib:getBodyAsXml($request?body, 'decor-parameters', ())

    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $check                  :=
        if ($data) then () else (
            error($errors:BAD_REQUEST, 'Request SHALL have data')
        )
    
    let $results                := utilpr:postProjectCheck($authmap, $project, $data)
    
    return
        <list artifact="REPORTS" current="{sum($results/xs:integer(@current))}" total="{sum($results/xs:integer(@total))}" all="{sum($results/xs:integer(@all))}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            utillib:addJsonArrayToElements($results/*)
        }
        </list>
};

(: =======================                           CHECK END                                                        ======================== :)

(: =======================                    INSTANCE VALIDATION START                                               ======================== :)

(:~ Validate an incoming instance against some project transaction
    (the base64 instance says: <instance>This is a test</instance>)
    
    <validate-request transaction="[uuid]">
        <file name="LogoTest.png" size="2060" type="application/xml" base64="data:application/xml;base64,PGluc3RhbmNlPlRoaXMgaXMgYSB0ZXN0PC9pbnN0YW5jZT4="/>
    </validate-request>
:)
declare function prapi:projectInstanceValidation($request as map(*)) {
    
    let $authmap                := $request?user
    let $project                := $request?parameters?project[string-length() gt 0]
    let $data                   := utillib:getBodyAsXml($request?body, 'validate-request', ())
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $check                  :=
        if ($data) then () else (
            error($errors:BAD_REQUEST, 'Request SHALL have data')
        )
    
    let $result                 := utilpr:projectInstanceValidation($project, $data)
    
    return
        element {name($result)} {
            $result/@*,
            namespace {"json"} {"http://www.json.org"},
            utillib:addJsonArrayToElements($result/*)
        }
};

(: =======================                    INSTANCE VALIDATION END                                                 ======================== :)

(: =======================                          FILTERS START                                                     ======================== :)

(:~ Retrieve project compilation filters. Retrieves all available filter sets, and which if any is active :)
declare function prapi:getProjectFilters($request as map(*)) {
    
    let $authmap                := $request?user
    let $project                := $request?parameters?project[string-length() gt 0]
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $decor                  := utillib:getDecor($project)
    
    let $check                  :=
        if (empty($decor)) then
            error($errors:BAD_REQUEST, 'Parameter project ''' || $project || ''' does not lead to a single DECOR project.')
        else
        if (count($decor) = 1) then () else (
            error($errors:SERVER_ERROR, 'Parameter project ' || $project || ' leads to multiple (' || count($decor) || ') DECOR projects. Contact your system administrator.')
        )
    
    let $result                 := complib:getCompilationFilterSet($decor)
    
    return
        element {name($result)} {
            $result/@*,
            namespace {"json"} {"http://www.json.org"},
            utillib:addJsonArrayToElements($result/*)
        }
};

(:~ Update project filter settings. Expect array of parameter objects, each containing RFC 6902 compliant contents.

    { "op": "[add|remove|replace]", "path": "[/filter|/filterId|/filters]", "value": "[string|object]" }

    @param $bearer-token            - required. provides authorization for the user. The token should be on the X-Auth-Token HTTP Header
    @param $request-body            - required. json body containing array of parameter objects each containing RFC 6902 compliant contents
    @return filter settings after patch
    @since 2021-10-20
    @see http://tools.ietf.org/html/rfc6902
:)
declare function prapi:patchProjectFilters($request as map(*)) {
    
    let $authmap                        := $request?user
    let $project                        := $request?parameters?project[string-length() gt 0]
    let $data                           := utillib:getBodyAsXml($request?body, 'parameters', ())
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    let $check                  :=
        if ($data) then () else (
            error($errors:BAD_REQUEST, 'Request SHALL have data')
        )
    
    let $return                 := utilpr:patchProjectFilters($authmap, $project, $data)
    
    return prapi:getProjectFilters($request)
};

(: =======================                          FILTERS END                                                       ======================== :)

(: =======================                  EXTRA CHECK PARAMETERS START                                              ======================== :)


(:~ Get project extra checks. This includes checks from decor/core/DECOR-optional-checks.sch. This may also include any check stored 
at project level. This feature is not documented in any way, is discouraged for widespread use and can only be added by someone with 
direct database access. Checks added this way are marked with readonly=true and do not have an id :)
declare function prapi:getProjectExtraCheckParameters($request as map(*)) {

    let $authmap                := $request?user
    let $project                := $request?parameters?project[string-length() gt 0]
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $results                := utilpr:getProjectExtraCheckParameters($project)
    
    return
        element {name($results)} {
            $results/@*,
            namespace {"json"} {"http://www.json.org"},
            utillib:addJsonArrayToElements($results/*)
        }
};

(:~ Update project extra checks. This includes checks from decor/core/DECOR-optional-checks.sch. This may also include any check stored 
at project level. This feature is not documented in any way, is discouraged for widespread use and can only be added by someone with 
direct database access. Checks added this way are marked with readonly=true and do not have an id :)
declare function prapi:putProjectExtraCheckParameters($request as map(*)) {

    let $authmap                := $request?user
    let $project                := $request?parameters?project[string-length() gt 0]
    let $data                   := utillib:getBodyAsXml($request?body, 'checks', ())
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $check                  :=
        if ($data) then () else (
            error($errors:BAD_REQUEST, 'Request SHALL have data')
        )
    
    let $return                 := utilpr:putProjectExtraCheckParameters($authmap, $project, $data)
    
    return prapi:getProjectExtraCheckParameters($request)
};

(: =======================                  EXTRA CHECK PARAMETERS END                                                ======================== :)

(: =======================                      PUBLICATION START                                                     ======================== :)


(:~ Retrieves DECOR project releases or versions (publications) based on $projectPrefixOrId
    @param $project                 - required path part which may be its prefix or its oid
    @param $language                - optional string parameter to return certain information with. Defaults for project default language
    @return project as JSON object
    @since 2020-05-03
:)
declare function prapi:getProjectPublicationList($request as map(*)) {

    let $project                := $request?parameters?project[string-length() gt 0]
    let $effectiveDate          := $request?parameters?effectiveDate[string-length() gt 0]
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $results                := utilpr:getProjectPublicationList($project, $effectiveDate)
    
    return
        <list artifact="VERSIONS" current="{sum($results/xs:integer(@current))}" total="{sum($results/xs:integer(@total))}" all="{sum($results/xs:integer(@all))}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            utillib:addJsonArrayToElements($results/*)
        }
        </list>
    
};

(:~ Create DECOR project release/version object
    @param $bearer-token             - required. provides authorization for the user. The token should be on the X-Auth-Token HTTP Header
    @param $project                  - required. path part which may be its prefix or its oid
    @param $request-body             - required. json body containing the updated release/version
    @return project structure with the persisted release/version
    @since 2020-05-03
:)
declare function prapi:postProjectPublication($request as map(*)) {

    let $authmap                := $request?user
    let $project                := $request?parameters?project[string-length() gt 0]
    let $data                   := utillib:getBodyAsXml($request?body, 'decor-parameters', ()) 
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $check                  :=
        if ($data) then () else (
            error($errors:BAD_REQUEST, 'Request SHALL have data')
        )
    
    (:
        1. Compile project
        2. Publish or submit to ADRAM
    :)
    let $results                := utilpr:postProjectPublication($authmap, $project, $data)
    
    return
        <list artifact="VERSIONS" current="{sum($results/xs:integer(@current))}" total="{sum($results/xs:integer(@total))}" all="{sum($results/xs:integer(@all))}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            utillib:addJsonArrayToElements($results/*)               
        }
        </list>
    
};

(:~ Update project release/version. Expect array of parameter objects, each containing RFC 6902 compliant contents.

{ "op": "[add|remove|replace]", "path": "[/]", "value": "[string|object]" }

    @param $bearer-token             - required. provides authorization for the user. The token should be on the X-Auth-Token HTTP Header
    @param $request-body             - required. json body containing array of parameter objects each containing RFC 6902 compliant contents
    @return release/versions after patch
    @since 2021-10-20
    @see http://tools.ietf.org/html/rfc6902
:)
declare function prapi:patchProjectPublication($request as map(*)) {

    let $authmap                := $request?user
    let $project                := $request?parameters?project[string-length() gt 0]
    let $data                   := utillib:getBodyAsXml($request?body, 'parameters', ())
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $check                  :=
        if ($data) then () else (
            error($errors:BAD_REQUEST, 'Request SHALL have data')
        )
    
    let $results                := utilpr:patchProjectPublication($authmap, string($project), $data)
    
    return
        <list artifact="VERSIONS" current="{sum($results/xs:integer(@current))}" total="{sum($results/xs:integer(@total))}" all="{sum($results/xs:integer(@all))}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            utillib:addJsonArrayToElements($results/*)               
        }
        </list>
};

(:~ Delete DECOR project release/version label if it exists. If it does not: no error is returned.
    @param $bearer-token             - required. provides authorization for the user. The token should be on the X-Auth-Token HTTP Header
    @param $effectiveDate            - required. the date for the release/version to update 
    @param $project                  - required. the project id or prefix to delete from
    @return nothing
    @since 2020-05-03
:)
declare function prapi:deleteProjectPublication($request as map(*)) {

    let $authmap                := $request?user
    let $project                := $request?parameters?project[string-length() gt 0]
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else if ($authmap?groups = 'dba') then ()
        else (
            error($errors:FORBIDDEN, 'You need to be dba for this feature')
        )
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $effectiveDate          := 
        try {
            xmldb:decode-uri(xs:anyURI(string($request?parameters?effectiveDate)))[string-length() gt 0]
        }
        catch * {
            $request?parameters?effectiveDate[string-length() gt 0]
        }
    
    let $results                := utilpr:deleteProjectPublication($authmap, $project, $effectiveDate)
    
    return (
        roaster:response(204, $results)
    )
};

(: ====================  PUBLICATION END  ===================== :)

(: ===============  PUBLICATION PARAMETERS START  =============== :)

(:~ Retrieve the decor-parameters for a project if not present a default set is returned 
    @param $bearer-token             - required. provides authorization for the user. The token should be on the X-Auth-Token HTTP Header
    @param $project                  - required. path part which may be its prefix or its oid
:)
declare function prapi:getProjectPublicationParameters($request as map(*)) {
    let $authmap                := $request?user
    let $project                := $request?parameters?project[string-length() gt 0]
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $results                := utilpr:getProjectPublicationParameters($project)
    return
        element {name($results)} {
            $results/@*,
            namespace {"json"} {"http://www.json.org"},
            utillib:addJsonArrayToElements($results/*)
        }
};

(:~ Update project publication parameters. Expect array of parameter objects, each containing RFC 6902 compliant contents.

{ "op": "[add|remove|replace]", "path": "[/]", "value": "[string|object]" }

    @param $bearer-token             - required. provides authorization for the user. The token should be on the X-Auth-Token HTTP Header
    @param $project                  - required. path part which may be its prefix or its oid
    @param $request-body             - required. json body containing array of parameter objects each containing RFC 6902 compliant contents
    @return publication parameters after patch
    @since 2021-10-20
    @see http://tools.ietf.org/html/rfc6902
:)
declare function prapi:patchProjectPublicationParameters($request as map(*)) {
    
    let $authmap                := $request?user
    let $project                := $request?parameters?project[string-length() gt 0]
    let $data                   := utillib:getBodyAsXml($request?body, 'parameters', ())
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $check                  :=
        if ($data) then () else (
            error($errors:BAD_REQUEST, 'Request SHALL have data')
        )
    
    let $return                 := utilpr:patchProjectPublicationParameters($authmap, $project, $data)
    
    return prapi:getProjectPublicationParameters($request)
};

(: =======================                      PUBLICATION END                                                       ======================== :)

(: =======================                PUBLICATION PARAMETERS START                                                ======================== :)

(:~ Retrieves decor-parameters object, suitable for creation of a new version/release. Included is a skeleton release note that 
    may be updated before submission. This skeleton is based on issues changed since a given date. If you do not specify a date, 
    the latest available version or release is assumed.
    @param $bearer-token             - required. provides authorization for the user. The token should be on the X-Auth-Token HTTP Header
    @param $project                  - required. path part which may be its prefix or its oid
    @param $effectiveDate            - required. the date (for the release/version) to use as basis
:)
declare function prapi:getProjectPublicationNotes($request as map(*)) {

    let $authmap                := $request?user
    let $project                := $request?parameters?project[string-length() gt 0]
    
    let $effectiveDate          := 
        try {
            xmldb:decode-uri(xs:anyURI(string($request?parameters?effectiveDate)))[string-length() gt 0]
        }
        catch * {
            $request?parameters?effectiveDate[string-length() gt 0]
        }    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $results                := utilpr:getProjectPublicationNotes($authmap, $project, $effectiveDate)
    
    return
        element {name($results)} {
            $results/@*,
            namespace {"json"} {"http://www.json.org"},
            utillib:addJsonArrayToElements($results/*)
        }
};

(: =======================                PUBLICATION PARAMETERS END                                                  ======================== :)

(: =======================                   ADA ENVIRONMENT START                                                    ======================== :)

declare function prapi:getDecorProjectADAList($request as map(*)) {
    
    let $project                := $request?parameters?project[string-length() gt 0]
    
    let $check                  :=
        if (empty($project)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $results                := utilpr:getDecorProjectADAList($project)
    
    return
        <list artifact="ADA" current="{sum($results/xs:integer(@current))}" total="{sum($results/xs:integer(@total))}" all="{sum($results/xs:integer(@all))}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
        {
            utillib:addJsonArrayToElements($results/*)
        }
        </list>
};

(:~ get zipped ADA project :)
declare function prapi:getDecorProjectADA($request as map(*)) {
    
    let $app                    := $request?parameters?app[string-length() gt 0]
    
    let $appdefcol              := ada:getUri($app, 'definitions')
    let $check                  :=
        if (xmldb:collection-available($appdefcol)) then () else (
            error($errors:BAD_REQUEST, 'ADA appp ' || $app || ' does not exist (yet)')
        )
    
    let $zipfile                := compression:zip(xs:anyURI(resolve-uri('..', $appdefcol)), true(), replace(resolve-uri('..', $appdefcol), '/$', ''))
    
    return (
        if (response:exists()) then (
            response:stream-binary($zipfile, 'application/zip', $app || '.zip')
        ) else (
            $zipfile
        )
    )
        
};

(:~ create adaprojectupdate-request file for the scheduler to update an ADA project with :)
declare function prapi:postDecorProjectADAUpdate($request as map(*)) {

    let $authmap                := $request?user
    let $projectPrefixOrId      := $request?parameters?project[string-length() gt 0]
    let $app                    := $request?parameters?app[string-length() gt 0]
    
    let $check                  :=
        if (empty($authmap)) then 
            error($errors:UNAUTHORIZED, 'You need to authenticate first')
        else ()
    
    let $check                  :=
        if (empty($projectPrefixOrId)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $check                  :=
        if (empty($app)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter app')
        else ()
    
    let $return                 := utilpr:postDecorProjectADAUpdate($authmap, $projectPrefixOrId, $app)

    return prapi:getDecorProjectADAList($request)
};

(: =======================                   ADA ENVIRONMENT END                                                    ======================== :)

(: =======================                     CHANGE ID START                                                      ======================== :)

(:~ Function to use as a pre-flight before changing the ID of an artifact: get usage list of the original $id in project based on $projectPrefixOrId. 
    @param $projectPrefixOrId       - required path part which may be its prefix or its oid
    @param $artifact                - required path part being the artifact in question: valueSet template codeSystem conceptMap questionnaires profile.
    @param $id                      - required path part being the id of the artifact in question
    @param $effectiveDate           - required path part being the effectiveDate of the artifact in question
    @param $newid                   - required path part being the planned/desired id of the artifact in question after change
    @return list as JSON object with zero to many artifact where $id is used with short descriptions to display as the result of the pre-flight
    GET /project/{project}/{artifact}/{id}/{effectivedate}/$change-id/{newid}
    @since 2024-04-24
:)

declare function prapi:getChangeProjectArtifactIdEffects($request as map(*)) {
    local:getChangeProjectArtifactIdEffects($request, 'check')
};
declare function prapi:patchChangeProjectArtifactIdEffects($request as map(*)) {
    local:getChangeProjectArtifactIdEffects($request, 'change')
};

declare %private function local:getChangeProjectArtifactIdEffects($request as map(*), $action as xs:string) {

    let $authmap                := $request?user
    let $projectPrefixOrId      := $request?parameters?project[string-length() gt 0]
    let $artifactType           := $request?parameters?artifact[string-length() gt 0]
    let $artifactId             := $request?parameters?id[string-length() gt 0]
    let $artifactEffectiveDate  := $request?parameters?effectiveDate[string-length() gt 0]
    let $newId                  := $request?parameters?newid[string-length() gt 0]
    
    let $check                  :=
        if (empty($projectPrefixOrId)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter project')
        else ()
    
    let $check                  :=
        if (empty($artifactType)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter artifact type')
        else ()
        
    let $check                  :=
        if (empty($artifactId)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter artifact id')
        else ()
        
    let $check                  :=
        if (empty($artifactEffectiveDate)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter artifact effective date')
        else ()

    let $check                  :=
        if (empty($newId)) then
            error($errors:BAD_REQUEST, 'You are missing required parameter newId')
        else ()
        
    let $check                  :=
        if (not(utillib:isOid($newId))) then
            error($errors:BAD_REQUEST, "Parameter newId '" || $newId || "' is not a valid OID / Identifier")
        else ()
        
    let $check                  :=
        if ($artifactType = ('template', 'valueSet', 'codeSystem', 'conceptMap', 'questionnaire', 'profile')) then ()
        else error($errors:BAD_REQUEST, 'Artifact type parameter contains unexpected contents')

    (: let us get more serious now :)
    
    let $results                := utilpr:getChangeProjectArtifactIdEffects($authmap, $projectPrefixOrId, $artifactType, $artifactId, $artifactEffectiveDate, $newId, $action)

    return
        for $result in $results
        return utillib:addJsonArrayToElements($results)

};

(: =======================                     CHANGE ID END                                                          ======================== :)

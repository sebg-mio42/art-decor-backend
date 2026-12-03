xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)

module namespace utiluser               = "http://art-decor.org/ns/api/util-user";

import module namespace utillib         = "http://art-decor.org/ns/api/util" at "util-lib.xqm";
import module namespace setlib          = "http://art-decor.org/ns/api/settings" at "settings-lib.xqm";

import module namespace errors          = "http://e-editiones.org/roaster/errors";

(:~ uri that the user full name is under in eXist-db :)
declare variable $utiluser:uriPropFullName      := xs:anyURI('http://axschema.org/namePerson');

(:~
:   Return display name for the given username, usually his full name. If this username is not equal to the currently logged in user, the 
:   currently logged in user needs to be part of a group with permissions. If he is not, an error is returned
:   
:   @param $username The username to get the info for
:   @return The configured display name e.g. 'John Doe', null or error()
:   @since 2013-11-07
:)
declare function utiluser:getUserDisplayName($username as xs:string) as xs:string? {
    
    try {
        let $displayName        := if (sm:user-exists($username)) then sm:get-account-metadata($username, $utiluser:uriPropFullName) else ()
        
        return if (empty($displayName)) then error() else ($displayName)
    }    
    catch * {
        (utiluser:getUserInfo($username)/displayName[string-length() gt 0], $username)[1]
    }
};

(:~
:   Return full userInfo for the given username. If this username is not equal to the currently logged in user, the 
:   currently logged in user needs to be part of a group with permissions. If he is not, an error is returned
:   
:   @param $username The username to get the info for
:   @return The configured user info e.g. 
:       <user name="john">
:           <defaultLanguage/>
:           <displayName/>
:           <description/>
:           <email/>
:           <organization/>
:           <logins/>
:           <lastissuenotify/>
:       </user>, null or error()
:   @since 2013-11-07
:)
declare function utiluser:getUserInfo($username as xs:string) as element(user)? {
    
    let $userInfo               := collection($setlib:strUserInfo)//user[@name = $username]
    
    return
        if (count($userInfo) gt 1) then
            error($errors:SERVER_ERROR, 'User info file contains multiple mentions of user ' || $username || '. Alert your administrator as this should not be possible.')
        else $userInfo
};

(:~
:   Return language for the given username or the server language as fallback.
:   
:   @param $username The username to get the info for
:   @return The configured user language e.g. 'en-US', the server language (if no user setting exists) or error()
:   @since 2013-11-07
:   @see utiluser:getUserLanguage($username as xs:string, $defaultwhenempty as xs:boolean)
:)
declare function utiluser:getUserLanguage($username as xs:string) as xs:string {
    utiluser:getUserLanguage($username, true())
};

(:~
:   Return language for the given username. If the user does not have a preference and parameter $defaultwhenempty is true, 
:   the browser language setting is returned, if that fails to get a language, the server language is returned as final 
:   fallback. If the user does not have a preference and parameter $defaultwhenempty is false, the result is empty()
:   If this username is not equal to the currently logged in user, the currently logged in user needs to be part of a group 
:   with permissions. If he is not, an error is returned.
:   
:   @param $username The username to get the info for
:   @return The configured user language e.g. 'en-US', the server language (if no user setting exists) or error()
:   @since 2013-11-07
:)
declare function utiluser:getUserLanguage($username as xs:string, $defaultwhenempty as xs:boolean) as xs:string? {
    
    let $language               := try { utiluser:getUserInfo($username)/defaultLanguage[string-length() gt 0] } catch * {()}
    
    return
    if (empty($language) and $defaultwhenempty) then (utiluser:getSupportedBrowserLanguage(), $setlib:strArtLanguage)[1] else $language
};

(:~
:   Return language based on browser language. The returned value comes from the list of languages found in 
:   form-resources.xml to make sure it is supported in the interface
:   See also: http://www.w3.org/Protocols/rfc2616/rfc2616-sec14.html
:   Accept-Language: nl,en-us;q=0.7,en;q=0.3
:   Accept-Language: nl-nl
:   Note: Safari sends only 1 language, FireFox a list, mileage may vary per browser (version)
:   
:   @return The first accepted browser language that is also supported by ART e.g. 'en-US', or ()
:   @since 2013-11-07
:)
declare %private function utiluser:getSupportedBrowserLanguage() as xs:string? {
    
    let $supported-languages    := doc(concat($setlib:strArtResources,'/form-resources.xml'))//@xml:lang
    let $accept-language        := if (request:exists()) then request:get-header('accept-language') else ()
    
    let $accepted-and-supported-languages :=
        for $lang-range in tokenize($accept-language,',')
        let $lang               := tokenize($lang-range,';')[1]
        let $supported-language := $supported-languages[lower-case(.)=lower-case($lang)]
        return
            if (empty($supported-language)) then
                (: e.g. $lang=nl :)
                if (string-length($lang)=2) then
                    $supported-languages[starts-with(lower-case(.),lower-case($lang))]
                else ()
            else $supported-language
    return
        $accepted-and-supported-languages[1]
};

(:~
:   Adds entry for a project for the given username. If this username is not equal to the currently logged in user, the 
:   currently logged in user needs to be part of a group with permissions. If he is not, an error is returned
:   
:   @param $authmap The username to set the info for
:   @param $projectId The project/@id to create the entry for
:   @return project element that was created or updated or error()
:   @since 2016-11-20
:)
declare function utiluser:updateProjectPreference($authmap as map(*), $username as xs:string, $projectId as xs:string?) as element(project)? {
    
    if (empty($projectId)) then () else (
        let $now                := format-dateTime(current-dateTime(), '[Y0001]-[M01]-[D01]T[H01]:[m01]:[s01]')
        let $decor              := utillib:getDecor($projectId)
        let $projectPrefix      := $decor/project/@prefix
        let $newprojectentry    := <project id="{$projectId}" prefix="{$projectPrefix}" count="1" at="{$now}"/>
        
        let $currentUserInfo    := utiluser:getUserInfo($username)
        let $existingprojectentry   := $currentUserInfo/preferences/project[@id = $projectId]
        
        let $update             := 
            if ($currentUserInfo[preferences]) then
                if ($existingprojectentry) then (
                    let $u      := update replace $existingprojectentry/@prefix with $projectPrefix
                    let $u      := update replace $existingprojectentry/@count with ($existingprojectentry/xs:integer(@count) + 1)
                    let $u      := update replace $existingprojectentry/@at with $now
                    
                    return ()
                )
                else update insert $newprojectentry into $currentUserInfo/preferences
            else update insert <preferences>{$newprojectentry}</preferences> into $currentUserInfo
        
        return utiluser:getProjectPreference($username, $projectId)
    )
};

(:~
:   Returns entry for a project for the given username. If this username is not equal to the currently logged in user, the 
:   currently logged in user needs to be part of a group with permissions. If he is not, an error is returned
:   
:   @param $username The username to set the info for
:   @param $projectId The project/@id to retieve info for. If empty returns all
:   @return project element that was created or updated or error()
:   @since 2016-11-20
:)
declare function utiluser:getProjectPreference($username as xs:string, $projectId as xs:string?) as element(project)* {
    
    if (empty($projectId)) then utiluser:getUserInfo($username)/preferences/project else utiluser:getUserInfo($username)/preferences/project[@id = $projectId]
};
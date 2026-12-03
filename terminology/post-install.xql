xquery version "3.1";
(:
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses
    
    This program is free software; you can redistribute it and/or modify it under the terms of the
    GNU Lesser General Public License as published by the Free Software Foundation; either version
    2.1 of the License, or (at your option) any later version.
    
    This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY;
    without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
    See the GNU Lesser General Public License for more details.
    
    The full text of the license is available at http://www.gnu.org/copyleft/lesser.html
:)
import module namespace claml             = "http://art-decor.org/ns/terminology/claml" at "claml/api/api-claml.xqm";
import module namespace snomedpfix        = "http://art-decor.org/ns/snomedct-permissions" at "snomed/api/api-permissions.xqm";
import module namespace icapfix           = "http://art-decor.org/ns/ica-permissions" at "ica/api/api-permissions.xqm";
import module namespace terminologypfix   = "http://art-decor.org/ns/terminology-permissions" at "api/api-permissions.xqm" ;
import module namespace terminologydemopfix     = "http://art-decor.org/ns/terminologydemo-permissions" at "nictiz-demo/api/api-permissions.xqm";

import module namespace xmldb             = "http://exist-db.org/xquery/xmldb";
import module namespace sm                = "http://exist-db.org/xquery/securitymanager";
import module namespace repo              = "http://exist-db.org/xquery/repo";

declare function local:handleArtDependency($pkg as xs:string) {
    if (repo:list() = 'http://art-decor.org/ns/art') then (
        let $artNS := xs:anyURI("http://art-decor.org/ns/art")
        let $artPaths := (repo:get-root() || 'art/modules/art-decor.xqm')
        let $artModule := load-xquery-module($artNS, map{'location-hints': $artPaths})
        
        let $adserverNS := xs:anyURI("http://art-decor.org/ns/art-decor-server")
        let $adserverPaths := (repo:get-root() || 'art/api/api-server-settings.xqm')
        let $adserverModule := load-xquery-module($adserverNS, map{'location-hints': $adserverPaths})
        
        let $adpfixNS := xs:anyURI("http://art-decor.org/ns/art-decor-permissions")
        let $adpfixPaths := (repo:get-root() || 'art/api/api-permissions.xqm')
        let $adpfixModule := load-xquery-module($adpfixNS, map{'location-hints': $adpfixPaths})
        
        let $function1              := local:function-lookup($adserverModule, QName($adserverNS, 'getServerOrbeonVersion'), 0)
        let $function2              := local:function-lookup($adserverModule, QName($adserverNS, 'setServerOrbeonVersion'), 1)
        let $function3              := local:function-lookup($adpfixModule, QName($adpfixNS, 'updateXForms'), 1)
        let $function4              := local:function-lookup($artModule, QName($artNS, 'mergeLocalLanguageUpdates'), 1)
        let $function5              := local:function-lookup($artModule, QName($artNS, 'saveFormResources'), 2)
        
        (: explicitly set the Orbeon version on servers that did not have the setting yet. This facilitates the ability to configure it in the art-settings :)
        let $orbeonServerVersion    := $function1()
        let $updatexforms           := $function2($orbeonServerVersion)
        (: upgrade or downgrade the XForms depending on Orbeon version :)
        let $updatexforms           := if ($orbeonServerVersion = '3.9') then $function3('downgrade') else $function3('upgrade')
        
        let $updateFormResources    := $function5('terminology', $function4('terminology'))
        
        return
            util:log('INFO', $pkg || ' post-install.xql: ART package installed. XForms matching successful')
    )
    else (
        util:log('WARN', $pkg || ' post-install.xql: ART package not installed. XForms in this package will not be matched against Orbeon. Please install ART and then reinstall this package if you think that is an issue.')
    )
};

(:~ A wrapper around utillib:function-lookup() that throws a SERVER_ERROR, if the function is not found. :)
declare %private function local:function-lookup($module as map(*), $qname as xs:QName, $arity as xs:nonNegativeInteger) as function(*)? {
    let $function := $module?functions?($qname)?($arity)
    return
       if (exists($function)) then $function else (
            util:log('ERROR', 'Terminology post-install.xql: Dynamically loaded function not found, function "' || $qname || '", arity ' || $arity)
       )
};

(: The following external variables are set by the repo:deploy function :)

(: file path pointing to the exist installation directory :)
declare variable $home external;
(: path to the directory containing the unpacked .xar package :)
declare variable $dir external;
(: the target collection into which the app is deployed :)
declare variable $target external;
(:install path for art (/db, /db/apps), no trailing slash :)
declare variable $root := repo:get-root();

(: check if message collection exists, if not then create and set permissions :)
let $x  := claml:createClaMLIndex()
let $x  := icapfix:setICACollectionPermissions()
let $x  := icapfix:setICAQueryPermissions()
let $x  := terminologypfix:setTerminologyQueryPermissions()
let $x  := terminologypfix:setTerminologyStableCollectionPermissions()
let $x  := terminologypfix:setTerminologyAuthoringCollectionPermissions()
let $x  := terminologydemopfix:setTerminologyDemoQueryPermissions()
let $x  := 
    try {local:handleArtDependency('terminology')} catch * {
        util:log('ERROR', 'Terminology post-install.xql: ART is installed but matching the Xforms failed. This is not an issue if this packages'' XForms are not in use anymore. ' || $err:code || ' ' || $err:description)
    }

return ()
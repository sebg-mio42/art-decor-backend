xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)

module namespace utilgg                     = "http://art-decor.org/ns/api/util-governancegroup";

import module namespace utillib             = "http://art-decor.org/ns/api/util" at "util-lib.xqm";
import module namespace setlib              = "http://art-decor.org/ns/api/settings" at "settings-lib.xqm";
import module namespace permissionslib      = "http://art-decor.org/ns/api/permissions" at "permissions-lib.xqm";

import module namespace errors              = "http://e-editiones.org/roaster/errors";

declare variable $utilgg:strDecorHostedGovernanceGroups := 'hosted-governance-groups.xml';
declare variable $utilgg:strDecorLinkedGovernanceGroups := 'governance-group-links.xml';

(: Returns any governance-group-links elements for a given groupId so we know what project claims to be partOf that governance group
<governance-group-links ref="2.16.840.1.113883.2.4.3.111.3.7">
    <partOf ref="2.16.840.1.113883.2.4.3.111"/>
</governance-group-links>:)
declare function utilgg:getLinkedProjects($groupId as xs:string) as element(governance-group-links)* {
    
    $setlib:colDecorData/governance-group-links[partOf/@ref = $groupId]
};

(: Returns any governance-group-links elements for a given projectId so we know what governance groups a project claims to be partOf 
<governance-group-links ref="2.16.840.1.113883.2.4.3.111.3.7">
    <partOf ref="2.16.840.1.113883.2.4.3.111"/>
</governance-group-links>:)
declare function utilgg:getLinkedGovernanceGroups($projectId as xs:string?) as element(governance-group-links)* {
    
    if (empty($projectId)) then $setlib:colDecorData/governance-group-links else $setlib:colDecorData/governance-group-links[@ref = $projectId]
};

declare function utilgg:getHostedGovernanceGroups() as element(governance)? {
    
    let $createHostedGovernanceGroups   := 
        if (doc-available(concat($setlib:strArtData,'/', $utilgg:strDecorHostedGovernanceGroups))) then () else (
            xmldb:store($setlib:strArtData, $utilgg:strDecorHostedGovernanceGroups, 
                <governance xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="https://assets.art-decor.org/ADAR/rv/DECOR-governance-groups.xsd"/>)
        )
    
    return doc(concat($setlib:strArtData,'/', $utilgg:strDecorHostedGovernanceGroups))/governance
};

(:~
:   Links project to a governance group
:   
:   @param $groupid - required. The governance group id
:   @param $projectid - required. The decor project id
:   @return null
:   @since 2015-03-09
:)
declare function utilgg:linkGroup ($groupid as xs:string, $project as item()) {
    
    let $decor                  := utillib:getDecor($project)
    let $projectId              := $decor/project/@id
    
    let $currentLinks           := utilgg:getLinkedGovernanceGroups($projectId)
    let $newLinks               := utilgg:prepareGovernanceGroupLink($groupid, $projectId)
    (: get project parent collection of project :)
    let $update := 
        if (empty($currentLinks)) then (
            let $f  := xmldb:store(util:collection-name($decor), $utilgg:strDecorLinkedGovernanceGroups, $newLinks)
            let $u  := try { permissionslib:setDecorPermissions() } catch * {sm:chmod(xs:anyURI($f), 'rw-rw-r--')}
            return ()
        )
        else if ($currentLinks/partOf[@ref = $groupid]) then ( (: already exists :) )
        else (
            update insert $newLinks/partOf into $currentLinks
        )
    
    return ()
};

(:~
:   Unlinks projects from a governance group
:   
:   @param $groupid - required. The governance group id
:   @param $projectid - optional. The decor project id. Unlinks from every project if not given.
:   @return null
:   @since 2015-03-09
:)
declare function utilgg:unlinkGroup ($groupid as xs:string, $projectid as xs:string?) {
    let $currentLinks           := utilgg:getLinkedGovernanceGroups($projectid)
    let $update                 := update delete $currentLinks/partOf[@ref=$groupid]
    
    return ()
};


(:~
:   Adds, Updates, Deletes governance groups on the input.
:   Expected input: 
:   <group id="groupid" defaultLanguage="en-US">
:       <edit id="previousgroupid"/> | <delete/>
:       <name .../>
:       <desc .../>
:       <copyright .../>
:   </group>
:   
:   @param $groups - optional. Groups to add/upate/delete
:   @return null or error() in case of an unsupported action
:   @since 2015-03-09
:)
declare function utilgg:saveGroups($groups as element(group)*) {
    let $results        := utilgg:deleteGroups($groups[*/name()='delete'])
    let $results        := utilgg:updateGroups($groups[edit])
    
    return ()
};
(:~
:   Adds, Updates governance groups on the input.
:   Expected input: 
:   <group id="groupid" defaultLanguage="en-US">
:       <edit id="previousgroupid"/>
:       <name .../>
:       <desc .../>
:       <copyright .../>
:   </group>
:   
:   @param $groups - optional. Groups to add/upate
:   @return null or error() in case of an unsupported action
:   @since 2015-08-07
:)
declare function utilgg:updateGroups($groups as element(group)*) {
    let $currentGroups          := utilgg:getHostedGovernanceGroups()
    
    for $group in $groups
    let $groupid                := $group/@id
    let $previousgroupid        := $group/edit/@id
    let $preparedGroup          := utilgg:prepareGovernanceGroup($group)
    (: content of the whole new hosted-governance-group.xml file :)
    let $resultupdategroup      := 
        if ($currentGroups/group[@id=$groupid]) then (
            update replace $currentGroups/group[@id=$groupid] with $preparedGroup
        )
        else (
            update insert $preparedGroup into $currentGroups
        )
    (: delete group under old id and update governance group links if necessary :)
    let $resultupdatelink       :=
        if ($previousgroupid and not($groupid=$previousgroupid)) then (
            update delete $currentGroups/group[@id=$previousgroupid]
            ,
            utilgg:updateGroupLinks($previousgroupid, $groupid)
        ) else ()

    return ()
};
(:~
:   Deletes governance groups on the input.
:   Expected input: 
:   <group id="groupid" defaultLanguage="en-US">
:       <delete/>
:       <name .../>
:       <desc .../>
:       <copyright .../>
:   </group>
:   
:   @param $groups - optional. Groups to delete
:   @return null or error() in case of an unsupported action
:   @since 2015-03-09
:)
declare function utilgg:deleteGroups($groups as element(group)*) {
    let $currentGroups  := utilgg:getHostedGovernanceGroups()
    
    for $group in $groups
    let $groupid                := $group/@id
    let $previousgroupid        := $group/edit/@id
    (: content of the whole new hosted-governance-group.xml file :)
    let $resultdelete           := update delete $currentGroups/group[@id=$groupid]
    let $resultunlink           := utilgg:unlinkGroup($groupid, ())
    
    return ()
};

(:~
:   Updates project links for a governance group when the governance group id was updated.
:   
:   @param $previousgroupid - required. The previous governance group id
:   @param $newgroupid - required. The new governance group id
:   @return null
:   @since 2015-03-09
:)
declare function utilgg:updateGroupLinks ($previousgroupid as xs:string, $newgroupid as xs:string) {
    let $currentLinks           := utilgg:getLinkedGovernanceGroups(())
    let $update                 := update value $currentLinks/partOf[@ref=$previousgroupid]/@id with $newgroupid
    
    return ()
};

declare %private function utilgg:prepareGovernanceGroupFile ($groups as element(group)*) as element(governance) {
    <governance xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="https://assets.art-decor.org/ADAR/rv/DECOR-governance-groups.xsd">
    {
        for $group in $groups
        return utilgg:prepareGovernanceGroup($group)
    }
    </governance>
};

declare %private function utilgg:prepareGovernanceGroup ($group as element()) as element(group) {
    <group>
    {
        $group/(@id|@defaultLanguage)
        ,
        $group/name
        ,
        for $desc in $group/desc
        return
            utillib:parseNode($desc)
        ,
        $group/(* except (edit|delete|name|desc|copyright|project)),
        <copyright>
        {
            $group/copyright/@*,
            for $addr in $group/copyright/addrLine[not(.='')]
            return
                <addrLine>{$addr/@*[not(.='')],$addr/node()}</addrLine>
        }
        </copyright>
    }
    </group>
};

declare %private function utilgg:prepareGovernanceGroupLink ($groupid as xs:string, $projectid as xs:string) as element(governance-group-links) {
    
    <governance-group-links ref="{$projectid}" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="https://assets.art-decor.org/ADAR/rv/DECOR-governance-groups.xsd">
        <partOf ref="{$groupid}"/>
    </governance-group-links>
};
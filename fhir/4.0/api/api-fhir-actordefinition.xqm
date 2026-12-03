xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)

module namespace adfhirac           = "http://art-decor.org/ns/fhir/4.0/actordefinition";
import module namespace adfhir      = "http://art-decor.org/ns/fhir/4.0" at "api-fhir.xqm";
import module namespace getf        = "http://art-decor.org/ns/fhir-settings" at "fhir-settings.xqm";
import module namespace utillib     = "http://art-decor.org/ns/api/util" at "../../../api/modules/library/util-lib.xqm";
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";
import module namespace markdown    = "http://art-decor.org/ns/api/markdown" at "../../../api/modules/library/markdown-lib.xqm";
declare namespace f                 = "http://hl7.org/fhir";
declare namespace error             = "http://art-decor.org/ns/fhir/error";

declare %private variable $adfhirac:type            := 'ActorDefinition';

declare function adfhirac:convertDecorActorFHIRActorDefinition($actor as element(actor), $params as map(*)?) as element(f:ActorDefinition) {
let $uuid               := util:uuid()
let $projectprefix      := if ($actor/@ident) then $actor/@ident else request:get-attribute('request.projectprefix')[string-length()>0]
let $projectversion     := request:get-attribute('request.projectversion')[string-length()>0]

(: FIXME: when the request contains a list of urls we would need the one that matches this codeSystem ... :)
let $url                := if (request:exists()) then request:get-parameter('url',())[string-length() gt 0][not(contains(., ','))] else ()

(:  this value has to match system uris in ValueSet. However: if we were called using parameter url, and the calling 
    function determined this codeSystem, then we have to assume that is the correct canonical :)
let $csuri              :=  
    if (empty($url)) then
        utillib:getCanonicalUriForOID('ActorDefinition', $actor, $projectprefix, $setlib:strKeyFHIRR4)
    else 
        $url

let $language           := ($params?language, $actor/ancestor::*:decor/*:project/@defaultLanguage, $actor/*[@language = 'en-US']/@language, $actor/*/@language, 'en-US')[not(. = '*')][1]
let $publisher          := ($actor/*:publishingAuthority, $params?publisher)[1]
let $publisher          := 
    if ($publisher) then $publisher else (
        $actor/ancestor::*:decor/*:project/*:copyright[@type = 'author'],
        $actor/ancestor::*:decor/*:project/*:copyright[empty(@type)]
    )[1]

let $resourceId                 := replace(tokenize($csuri, '/')[last()], 'urn:oid:', '')
let $resourceId                 := if (matches($resourceId, '^[A-Za-z0-9\-\.]{1,64}$')) then $resourceId else $actor/@id

let $name                       := if ($actor/*:name[@language = $language]) then $actor/*:name[@language = $language][1] else $actor/*:name[1]
let $desc                       := if ($actor/*:desc[@language = $language]) then $actor/*:desc[@language = $language][1] else $actor/*:desc[1]

(:FHIR id may not have colons. This affects using @effectiveDate as part of the Resource.id
    Remove any non-digit from the effectiveDate before adding it to the URI, e.g. 20161026123456
ActorDefinition (DomainResource) +CanonicalResource
url : uri [0..1]
identifier : Identifier [0..*]
version : string [0..1]
versionAlgorithm[x] : DataType [0..1] « string|Coding;
VersionAlgorithm+ »
name : string [0..1] « C »
title : string [0..1]
status : code [1..1] « PublicationStatus! »
experimental : boolean [0..1]
date : dateTime [0..1]
publisher : string [0..1]
contact : ContactDetail [0..*]
description : markdown [0..1]
useContext : UsageContext [0..*]
jurisdiction : CodeableConcept [0..*] « JurisdictionValueSet+ »
purpose : markdown [0..1]
copyright : markdown [0..1]
copyrightLabel : string [0..1]
type : code [1..1] « ExampleScenarioActorType! »
documentation : markdown [0..1]
reference : url [0..*]
capabilities : canonical [0..1] « CapabilityStatement »
derivedFrom : canonical [0..*] « ActorDefinition »
:)
return
    <ActorDefinition xmlns="http://hl7.org/fhir">
        <id value="{$resourceId}"/>
    {
        if (empty($language)) then () else (
            <language value="{$language}"/>
        )
    }
    {
        (: Any valueSet in ART-DECOR is effective from effectiveDate to expirationDate :)
        if ($actor[@effectiveDate castable as xs:dateTime] | $actor[@expirationDate castable as xs:dateTime]) then (
            <extension url="http://hl7.org/fhir/StructureDefinition/resource-effectivePeriod">
                <valuePeriod>
                {
                    if ($actor[@effectiveDate castable as xs:dateTime]) then 
                        <start value="{adjust-dateTime-to-timezone(xs:dateTime($actor/@effectiveDate))}"/>
                    else (),
                    if ($actor[@expirationDate castable as xs:dateTime]) then
                        <end value="{adjust-dateTime-to-timezone(xs:dateTime($actor/@expirationDate))}"/>
                    else ()
                }
                </valuePeriod>
            </extension>
        ) else ()
    }
        <url value="{$csuri}"/>
        <identifier>
            <use value="official"/>
            <system value="urn:ietf:rfc:3986"/>
            <value value="urn:oid:{$actor/@id}"/>
        </identifier>
    {
        if ($actor[@effectiveDate | @versionLabel]) then 
            <version value="{let $semver := adfhir:getSemverString($actor/@versionLabel) return if (empty($semver)) then $actor/@effectiveDate else $semver}"/>
        else ()
    }
        <name value="{adfhir:validResourceName($name)}">
        {
            adfhir:element2TranslationExtension($name/../*:name[not(@language = $name/@language)], 'string')
        }
        </name>
        <title value="{$name}">
        {
            adfhir:element2TranslationExtension($name/../*:name[not(@language = $name/@language)], 'markdown')
        }
        </title>
        <status value="{if ($actor/@statusCode) then adfhirac:decorStatus2fhirStatus($actor/@statusCode) else 'unknown'}"/>
    {
        if ($actor/ancestor-or-self::*/@experimental[. = 'true']) then
            <experimental value="true"/>
        else ()
    }
    {
        if ($actor[@lastModifiedDate castable as xs:dateTime]) then
            <date value="{adjust-dateTime-to-timezone(xs:dateTime($actor/@lastModifiedDate))}"/>
        else ()
    }
    {
        if ($publisher) then (
            adfhir:decorPublishingAuthority2fhirPublisher($publisher),
            adfhir:decorPublishingAuthority2fhirContact($publisher)
        )
        else (
           <publisher value="ART-DECOR"/>
        )
    }
    {
        if ($desc) then (
            <description value="{markdown:html2markdown(utillib:parseNode($desc)/node())}">
            {
                adfhir:element2TranslationExtension($actor/*:desc[not(@language = $desc/@language)], 'markdown')
            }
            </description>
        ) else ()
    }
        <type value="{adfhirac:decorActorType2fhirActorType($actor/@type)}"/>
    {
        for $relationship in $actor/*:relationship
        let $refActor := ($setlib:colDecorData//*:actor[@type][@id = $relationship/@ref], $setlib:colDecorCache//*:actor[@type][@id = $relationship/@ref])[1]
        return
            if ($refActor) then
                <derivedFrom value="{utillib:getCanonicalUriForOID('ActorDefinition', $refActor, $refActor/ancestor::decor/project/@prefix, $setlib:strKeyFHIRR4)}"/>
            else ()
        
    }
    </ActorDefinition>
};

(:~ http://hl7.org/fhir/R4/valueset-publication-status.html :)
declare function adfhirac:decorStatus2fhirStatus($status as xs:string?) as xs:string? {
    switch ($status)
    case 'new'          return 'draft'
    case 'draft'        return 'draft'
    case 'pending'      return 'draft'
    case 'final'        return 'active'
    case 'cancelled'    return 'retired'
    case 'rejected'     return 'retired'
    case 'deprecated'   return 'retired'
    default             return 'unknown'
};

(:~ http://hl7.org/fhir/R4/valueset-publication-status.html :)
declare function adfhirac:fhirStatus2decorStatus($status as xs:string?) as xs:string* {
    switch ($status)
    case 'draft'        return 'draft'
    case 'active'       return 'final'
    case 'retired'      return 'deprecated'
    default             return ()
};

declare function adfhirac:decorActorType2fhirActorType($type as xs:string?) as xs:string {
    switch ($type)
    case 'person'       return 'person'
    case 'system'       return 'system'
    case 'organization' return 'system'
    default             return 'system'
};

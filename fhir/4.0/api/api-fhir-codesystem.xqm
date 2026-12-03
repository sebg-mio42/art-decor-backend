xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)

module namespace adfhircs           = "http://art-decor.org/ns/fhir/4.0/codesystem";
import module namespace adfhir      = "http://art-decor.org/ns/fhir/4.0" at "api-fhir.xqm";
import module namespace getf        = "http://art-decor.org/ns/fhir-settings" at "fhir-settings.xqm";
import module namespace cs          = "http://art-decor.org/ns/decor/codesystem" at "../../../art/api/api-decor-codesystem.xqm";
import module namespace utillib     = "http://art-decor.org/ns/api/util" at "../../../api/modules/library/util-lib.xqm";
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";
import module namespace markdown    = "http://art-decor.org/ns/api/markdown" at "../../../api/modules/library/markdown-lib.xqm";
declare namespace f                 = "http://hl7.org/fhir";
declare namespace error             = "http://art-decor.org/ns/fhir/error";

declare %private variable $adfhircs:type            := 'CodeSystem';
declare %private variable $adfhircs:XSLCADTS2FHIR   := '../../../terminology/resources/stylesheets/CADTS-codeSystem-to-FHIR-codeSystem.xsl';

declare function adfhircs:convertDecorCodeSystem2FHIRCodeSystem($codeSystem as element(codeSystem), $params as map(*)?) as element() {
    adfhircs:convertCodeSystem2FHIRCodeSystem($codeSystem, $params)
};
declare function adfhircs:convertBrowsableCodeSystem2FHIRCodeSystem($codeSystem as element(browsableCodeSystem), $params as map(*)?) as element() {
    adfhircs:convertCodeSystem2FHIRCodeSystem($codeSystem, $params)
};

declare %private function adfhircs:convertCodeSystem2FHIRCodeSystem($codeSystem as element(), $params as map(*)?) as element() {
let $isCADTSSystem              := exists($codeSystem[name() = 'browsableCodeSystem'])
let $uuid                       := util:uuid()
let $projectprefix              := if ($codeSystem/parent::*/@ident) then $codeSystem/parent::*/@ident else request:get-attribute('request.projectprefix')[string-length()>0]
let $projectversion             := request:get-attribute('request.projectversion')[string-length()>0]

(: FIXME: when the request contains a list of urls we would need the one that matches this codeSystem ... :)
let $url                        := if (request:exists()) then request:get-parameter('url',())[string-length() gt 0][not(contains(., ','))] else ()

(:  this value has to match system uris in ValueSet. However: if we were called using parameter url, and the calling 
    function determined this codeSystem, then we have to assume that is the correct canonical :)
let $csuri                      :=  
    if ($codeSystem/@url) then
        $codeSystem/@url
    else
    if (empty($url)) then
        utillib:getCanonicalUriForOID('CodeSystem', $codeSystem, $projectprefix, $setlib:strKeyFHIRR4)
    else 
        $url

let $decorTypes                 := utillib:getDecorTypes()
let $desigType                  := if ($isCADTSSystem) then $decorTypes//*:BrowsableDesignationType else $decorTypes//*:DesignationType
let $vocabType                  := $decorTypes//*:VocabType
let $structureVersion           := <profile value="http://hl7.org/fhir/{$getf:strFhirVersionShort}/StructureDefinition/CodeSystem"/>
let $language                   := ($params?language, $codeSystem/ancestor::*:decor/*:project/@defaultLanguage, $codeSystem/@defaultLanguage, $codeSystem/*[@language = 'en-US']/@language, $codeSystem/*/@language, 'en-US')[not(. = '*')][1]

let $name                       :=
    if ($isCADTSSystem) then
        if ($codeSystem/*:name[@language = $language][.//text()]) then $codeSystem/*:name[@language = $language][.//text()][1] else $codeSystem/*:name[@language = $language][.//text()][1]
    else (
        if ($codeSystem/@displayName) then $codeSystem/@displayName else $codeSystem/@name
    )
let $name                       := if ($name) then $name else tokenize(tokenize($csuri, '/')[last()], ':')[last()]

let $publisher                  := ($codeSystem/*:publishingAuthority, $params?publisher)[1]
let $publisher                  := 
    if ($publisher) then $publisher else (
        $codeSystem/ancestor::*:decor/*:project/*:copyright[@type = 'author'],
        $codeSystem/ancestor::*:decor/*:project/*:copyright[empty(@type)]
    )[1]

let $contents                   := $codeSystem/*:conceptList/*:codedConcept | $codeSystem/*:concept
let $ordinals                   := $contents/@ordinal
(: Terminology Capabilities and ordinal extension (https://chat.fhir.org/#narrow/stream/179202-terminology/topic/Terminology.20Capabilities.20and.20ordinal.20extension) :)
let $ordinalPropCode            := 'ordinal-value'
(: code | Coding | string | integer | boolean | dateTime | decimal
    DECOR only allows single values. Coding and code would not be distinguishable from string. Hence string is our default
:)
let $ordinalType                :=
    if (count($ordinals[. castable as xs:integer]) = count($ordinals)) then 'integer' else
    if (count($ordinals[. castable as xs:decimal]) = count($ordinals)) then 'decimal' else
    if (count($ordinals[. castable as xs:boolean]) = count($ordinals)) then 'boolean' else
    if (count($ordinals[. castable as xs:dateTime]) = count($ordinals)) then 'dateTime' else
        'string'

let $inactiveStatusCodes        := ('deprecated', 'retired', 'inactive', 'terminated', 'cancelled')

let $hasParent                  := $codeSystem//*:parent
let $hasChild                   := $codeSystem//*:child
let $hasLevels                  := count(distinct-values($contents/@level)) gt 1
let $doCalculation              := empty($hasParent) and $hasLevels
let $doParentChildProperties    := $hasParent or $hasLevels

(: Build once per code system, never per concept. One pass, ancestors on a stack. :)
let $childMap                   := 
    if ($hasParent) then
        map:merge(
            for $c in $contents 
            return
                if ($hasChild) then
                    map:entry(generate-id($c), $c/*:child)
                else (
                    map:entry(generate-id($c), $contents[*:parent[(@pCode, @code) = $c/@code]])
                )
        )
    else (
        adfhircs:child-map($contents)
    )

let $resourceId                 := replace(tokenize($csuri, '/')[last()], 'urn:oid:', '')
let $resourceId                 := if (matches($resourceId, '^[A-Za-z0-9\-\.]{1,64}$')) then $resourceId else $codeSystem/@id

(: =========== Special Circumstances for HL7 CodeSystems ============

HL7 Java Validator kicks in for HL7 CodeSystems
error   - when HL7 is publishing a resource, the owning committee must be stated using the http://hl7.org/fhir/StructureDefinition/structuredefinition-wg extension
    <extension url="http://hl7.org/fhir/StructureDefinition/structuredefinition-wg">
      <valueCode value="fhir"/>
    </extension>
warning - HL7 defined CodeSystems SHOULD have stated value for the caseSensitive element so that users known the status and meaning of the code system clearly
    <caseSensitive value="true"/>
warning - The nominated WG 'fhir' means that the contact url should be 'http://www.hl7.org/Special/committees/fiwg' but it was not found
warning - The nominated WG 'fhir' means that the publisher should be 'HL7 International / FHIR Infrastructure' but 'ART-DECOR' was found
    <publisher value="HL7 International / FHIR Infrastructure"/>
    <contact>
        <name value="FHIR project team"/>
        <telecom>
            <system value="url"/>
            <value value="http://www.hl7.org/Special/committees/fiwg"/>
        </telecom>
    </contact>

To signal that some properties in the output are a guess/bogus we should add a purpose:
    <purpose value="...."/>

   ================================================================== :)
let $isHL7CodeSystem            := contains($csuri, 'hl7.org')

(:FHIR id may not have colons. This affects using @effectiveDate as part of the Resource.id
    Remove any non-digit from the effectiveDate before adding it to the URI, e.g. 20161026123456
:)
return
    <CodeSystem xmlns="http://hl7.org/fhir">
        <id value="{$resourceId}"/>
    {
        if ($contents) then 
            <meta>
                <profile value="http://hl7.org/fhir/StructureDefinition/shareablecodesystem"/>
                {comment {fn:serialize($structureVersion)}, comment{name($codeSystem)}}
            </meta>
        else ()
    }
    {
        if (empty($language)) then () else (
            <language value="{$language}"/>
        )
    }
    {
        if ($isHL7CodeSystem) then
            (: requirement ... see docu above :)
            <extension url="http://hl7.org/fhir/StructureDefinition/structuredefinition-wg">
                <valueCode value="fhir"/>
            </extension>
        else ()
    }
    {
        (: Any valueSet in ART-DECOR is effective from effectiveDate to expirationDate :)
        if ($codeSystem[@effectiveDate castable as xs:dateTime] | $codeSystem[@expirationDate castable as xs:dateTime]) then (
            <extension url="http://hl7.org/fhir/StructureDefinition/resource-effectivePeriod">
                <valuePeriod>
                {
                    if ($codeSystem[@effectiveDate castable as xs:dateTime]) then 
                        <start value="{adjust-dateTime-to-timezone(xs:dateTime($codeSystem/@effectiveDate))}"/>
                    else (),
                    if ($codeSystem[@expirationDate castable as xs:dateTime]) then
                        <end value="{adjust-dateTime-to-timezone(xs:dateTime($codeSystem/@expirationDate))}"/>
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
            <value value="urn:oid:{$codeSystem/@id}"/>
        </identifier>
        <version value="{
            let $semver := if ($isCADTSSystem) then adfhir:getSemverString($codeSystem/@version) else adfhir:getSemverString($codeSystem/@versionLabel)
            return if (empty($semver)) then $codeSystem/@effectiveDate else $semver
        }"/>
        <name value="{adfhir:validResourceName($name)}"/>
        <title value="{$name}"/>
        <status value="{if ($contents) then adfhircs:decorStatus2fhirStatus($codeSystem/@statusCode) else 'unknown'}"/>
    {
        if ($contents) then
            <experimental value="{$codeSystem/@experimental = 'true'}"/>
        else ()
    }
    {
        if ($codeSystem[@lastModifiedDate castable as xs:dateTime]) then
            <date value="{adjust-dateTime-to-timezone(xs:dateTime($codeSystem/@lastModifiedDate))}"/>
        else ()
    }
    {
        (: required for http://hl7.org/fhir/shareablevalueset.html:)
        if ($isHL7CodeSystem) then (
            (: requirement ... see docu above :)
            <publisher value="HL7 International / FHIR Infrastructure"/>,
            <contact>
                <name value="FHIR project team"/>
                <telecom>
                    <system value="url"/>
                    <value value="http://www.hl7.org/Special/committees/fiwg"/>
                </telecom>
            </contact>
        )
        else
        if ($publisher) then (
            adfhir:decorPublishingAuthority2fhirPublisher($publisher),
            adfhir:decorPublishingAuthority2fhirContact($publisher)
        )
        else (
           <publisher value="ART-DECOR"/>
        )
    }
    {
        (: browsableCodeSystem allows both description and desc - shall not be both present. codeSystem only allows desc. :)
        let $description    := if ($codeSystem[*:description]) then $codeSystem/*:description else $codeSystem/*:desc
        let $desc           := if ($description[@language = $language][.//text()]) then $description[@language = $language][.//text()][1] else $description[.//text()][1]
        (: required for http://hl7.org/fhir/shareablecodesystem.html:)
        let $descval        := if (empty($desc)) then ($codeSystem/@displayName, $codeSystem/@name, '-')[1] else markdown:html2markdown(utillib:parseNode($desc)/node())
        return
            <description value="{$descval}">{adfhir:element2TranslationExtension($description except $desc, 'markdown')}</description>
    }
    {
        if ($isHL7CodeSystem) then (
            let $purposeNL  :=
                    'Dit CodeSystem is bedoeld ter basale ondersteuning van een FHIR validator. Deze is gegenereerd uit niet-autoritieve bron met vaste waarden voor de extensie structuredefinition-wg, `.publisher`, `.contact` en `.caseSensitive`. Deze eigenschappen zijn mogelijk niet correct maar zouden geen negatieve invloed op validatieresultaten mogen hebben.'
            let $purposeEN  := 
                    'This CodeSystem is meant to satisfy basic FHIR validator needs. It was generated with fixed values from non-authorative source for the structuredefinition-wg extension, `publisher`, `.contact` and `.caseSensitive`. These properties may or may not be correct but should not influence validation results.'
            let $purposeDE  := 
                    'Dieses CodeSystem soll die grundlegenden Anforderungen des FHIR-Validators erfüllen. Es wurde mit festen Werten aus einer nicht autorisierenden Quelle für die Extension structuredefinition-wg, `.publisher`, `.contact` und `.caseSensitive` generiert. Diese Eigenschaften können korrekt sein oder auch nicht, sollten jedoch keinen Einfluss auf die Validierungsergebnisse haben.'
            let $purposes   :=
                if ($codeSystem/*:purpose[@language = $language]) then 
                    for $p in $codeSystem/*:purpose
                    return
                        <purpose xmlns="">
                        {
                            $p/@*,
                            $p/node(),
                            switch (substring(lower-case($p/@language), 1,2))
                            case 'nl' return $purposeNL
                            case 'de' return $purposeDE
                            default return $purposeEN
                        }
                        </purpose>
                else (
                    <purpose language="{$language}" xmlns="">
                    {
                        switch (substring(lower-case($language), 1,2))
                        case 'nl' return $purposeNL
                        case 'de' return $purposeDE
                        default return $purposeEN
                    }
                    </purpose>
                )
            return
                adfhir:decorPurpose2fhirPurpose($purposes, $language)
        )
        else (
            adfhir:decorPurpose2fhirPurpose($codeSystem/*:purpose, $language)
        )
        ,
        adfhir:decorCopyright2fhirCopyright($codeSystem/*:copyright, $language)
    }
    {
        if ($codeSystem/@caseSensitive) then
            <caseSensitive value="{$codeSystem/@caseSensitive}"/>
        else
        if ($contents) then
            <caseSensitive value="{$codeSystem/@caseSensitive = 'true'}"/>
        else
        if ($isHL7CodeSystem) then
            (: requirement ... see docu above :)
            <caseSensitive value="true"/>
        else ()
    }
        <content value="{
            switch ($codeSystem/@content)
            case 'not-present'
            case 'example'
            case 'fragment'
            case 'complete'
            case 'supplement' return $codeSystem/@content
            default return if ($contents) then 'complete' else 'not-present'
        }"/>
    {
        if ($contents) then
            <count value="{count($contents)}"/>
        else ()
    }
    {
        (:
        ordinals are handled as an extension (decimal only) and not as a property

        if ($ordinals) then
            <property>
                <code value="{$ordinalPropCode}"/>
                <uri value="http://hl7.org/fhir/StructureDefinition/ordinalValue"/>
                <description value="A numeric value that allows the comparison (less than, greater than) or other numerical manipulation of a concept (e.g. Adding up components of a score). Scores are usually a whole number, but occasionally decimals are encountered in scores."/>
                <type value="{$ordinalType}"/>
            </property>
        else (),
        :)
        (:http://hl7.org/fhir/concept-properties 
        status	       Status	       R5   A code that indicates the status of the concept. Typical values are active, experimental, deprecated, and retired
        inactive	     Inactive	     STU3 True if the concept is not considered active - e.g. not a valid concept any more. Property type is boolean, default value is false. Note that the status property may also be used to indicate that a concept is inactive
        deprecationDate	Deprecation date STU3 The date at which a concept was deprecated. Concepts that are deprecated but not inactive can still be used, but their use is discouraged, and they should be expected to be made inactive in a future release. Property type is dateTime. Note that the status property may also be used to indicate that a concept is deprecated
        effectiveDate	effectiveDate	R5   The date at which the concept was status was last changed
        notSelectable	Not Selectable STU3 The concept is not intended to be chosen by the user - only intended to be used as a selector for other concepts. Note, though, that the interpretation of this is highly contextual; all concepts are selectable in some context. Property type is boolean
        parent	       Parent	       STU3 The concept identified in this property is a parent of the concept on which it is a property. The property type will be 'code'. The meaning of 'parent' is defined by the hierarchyMeaning attribute
        child	        Child	        STU3 The concept identified in this property is a child of the concept on which it is a property. The property type will be 'code'. The meaning of 'child' is defined by the hierarchyMeaning attribute
        partOf	       Part Of	      R5   The concept identified in this property (by it's code) contains this concept as a component (i.e.. a part-of relationship rather than a subsumption relationship such as elbow is part-of arm
        synonym	      Synonym	      R5   This property contains an alternative code that may be used to identify this concept instead of the primary code
        comment	      Comment	      R5   A strng that provides additional detail pertinent to the use or understanding of the concept
        :)
        for $prop in $codeSystem/*:property
        return
            if ($prop/@code= ('status', 'deprecationDate', 'effectiveDate', 'inactive', 'notSelectable', 'parent', 'child')) then () else (
                <property>
                    <code value="{$prop/@code}"/>
                {
                    if ($prop/@uri) then <uri value="{$prop/@uri}"/> else (),
                    if ($prop/@description) then <description value="{$prop/@description}"/> else ()
                }
                    <type value="{$prop/@type}"/>
                </property>
            )
        ,
        if ($contents/@statusCode) then
            <property>
                <code value="status"/>
                <uri value="http://hl7.org/fhir/concept-properties#status"/>
                <description value="A code that indicates the status of the concept. Values found in this version of the code system are: {string-join(distinct-values($contents/@statusCode), ', ')}"/>
                <type value="code"/>
            </property>
        else (),
        if ($contents[@expirationDate]) then
            <property>
                <code value="deprecationDate"/>
                <uri value="http://hl7.org/fhir/concept-properties#deprecationDate"/>
                <description value="The date at which a concept was deprecated. Concepts that are deprecated but not inactive can still be used, but their use is discouraged, and they should be expected to be made inactive in a future release. Property type is dateTime. Note that the status property may also be used to indicate that a concept is deprecated"/>
                <type value="dateTime"/>
            </property>
        else (),
        if ($contents[@effectiveDate | @expirationDate | @officialReleaseDate]) then
            <property>
                <code value="effectiveDate"/>
                <uri value="http://hl7.org/fhir/concept-properties#effectiveDate"/>
                <description value="The date at which the concept was status was last changed. This is calculated based on the highest of 'creation date', 'expiration date', and 'official release date'"/>
                <type value="dateTime"/>
            </property>
        else (),
        if ($contents[@statusCode[. = $inactiveStatusCodes] | @type[. = 'D']]) then
            <property>
                <code value="inactive"/>
                <uri value="http://hl7.org/fhir/concept-properties#inactive"/>
                <description value="True if the concept is not considered active - e.g. not a valid concept any more and not approved for current use. Property type is boolean, default value is false"/>
                <type value="boolean"/>
            </property>
        else (),
        if ($contents[@type = 'A']) then
            <property>
                <code value="notSelectable"/>
                <uri value="http://hl7.org/fhir/concept-properties#notSelectable"/>
                <description value="The concept is not intended to be chosen by the user - only intended to be used as a selector for other concepts. Note, though, that the interpretation of this is highly contextual; all concepts are selectable in some context. Property type is boolean"/>
                <type value="boolean"/>
            </property>
        else (),
        if ($doParentChildProperties) then (
            <property>
                <code value="parent"/>
                <uri value="http://hl7.org/fhir/concept-properties#parent"/>
                <description value="The concept identified in this property is a parent of the concept on which it is a property. The property type will be 'code'. The meaning of 'parent' is defined by the hierarchyMeaning attribute"/>
                <type value="code"/>
            </property>
            ,
            <property>
                <code value="child"/>
                <uri value="http://hl7.org/fhir/concept-properties#child"/>
                <description value="The concept identified in this property is a child of the concept on which it is a property. The property type will be 'code'. The meaning of 'child' is defined by the hierarchyMeaning attribute"/>
                <type value="code"/>
            </property>
        ) else ()
    }
    {
        (:
        BrowsableCodeSystem
        <concept code="preparation" statusCode="active" type="L">
            <designation lang="en-US" use="pref" statusCode="active" count="1" length="11">Preparation</designation>
            <definition lang="en-US" statusCode="active">The core event has not started yet, but some staging activities have begun (e.g. surgical suite preparation). Preparation stages may be tracked for billing purposes.</definition>
            <ancSlf>preparation</ancSlf>
        </concept>
        
        CodeSystem
        <codedConcept code="A00-A09" statusCode="active" level="1" type="S">
            <designation language="en-US" type="preferred" displayName="Intestinal infectious diseases"/>
            <parent code="I"/>
        </codedConcept>
        :)
        for $concept in $contents
        let $displayName    := 
            if ($concept/*:designation/@lang) then (
                let $d  := $concept/*:designation[@lang = $language][@use = 'fsn']
                let $d  := if (empty($d)) then $concept/*:designation[@lang = $language][@use = 'pref'] else $d
                let $d  := if (empty($d)) then $concept/*:designation[@lang = $language] else $d
                let $d  := if (empty($d)) then $concept/*:designation else $d
                return
                    $d
            )
            else (
                let $d  := $concept/*:designation[@language = $language][@type = 'fsn']
                let $d  := if (empty($d)) then $concept/*:designation[@language = $language][@type = 'preferred'] else $d
                let $d  := if (empty($d)) then $concept/*:designation[@language = $language] else $d
                let $d  := if (empty($d)) then $concept/*:designation else $d
                return
                    $d
            )
        let $parentCode     := 
            if ($doParentChildProperties) then
                if ($hasParent) then
                    $concept/*:parent/(@pCode, @code) (: give priority to explicit parents, otherwise calculate (which might include errors on multiple parents) :)
                else
                if ($concept[@level castable as xs:integer]/xs:integer(@level) gt 0) then 
                    ($concept/preceding-sibling::*[@level castable as xs:integer][xs:integer(@level) = ($concept/xs:integer(@level) - 1)])[last()]/@code
                else ()
            else ()
        let $childCodes := if ($doParentChildProperties) then $childMap(generate-id($concept))/(@cCode, @code) else ()
        return
            <concept>
            {
                if ($concept[@ordinal]) then (
                    <extension url="http://hl7.org/fhir/StructureDefinition/ordinalValue">
                        <valueDecimal value="{$concept/@ordinal}"/>
                    </extension>
                ) else ()
            }
                <code value="{$concept/@code}"/>
            {   
                if (empty($displayName)) then () else if ($displayName[1]/@displayName) then <display value="{$displayName[1]/@displayName}"/> else <display value="{normalize-space(string-join(data($displayName[1]), ''))}"/>  
            }
            {
                let $description    := if ($concept[*:definition]) then $concept/*:definition else $concept/*:desc
                let $desc           := if ($description[@language = $language][.//text()]) then $description[@language = $language][.//text()][1] else $description[.//text()][1]
                let $descval        := if (empty($desc)) then () else markdown:html2markdown(utillib:parseNode($desc)/node())
                return
                    if (empty($desc)) then () else <definition value="{replace(string-join($desc, '\n'), '\s+$', '')}">{adfhir:element2TranslationExtension($description except $desc, 'string')}</definition>
            }
            {
                for $designation in $concept/*:designation
                let $typedisplay    := 
                    if ($designation/@lang) then
                        $desigType/*[@value = $designation/@use]/*:label[@lang = 'en-US']
                    else (
                        $desigType/*[@value = $designation/@type]/*:label[@language = 'en-US']
                    )
                return
                <designation>
                    <language value="{$designation/(@language, @lang)}"/>
                    {
                        adfhircs:decorDesignationType2FhirUse($designation/@type, $typedisplay)
                    }
                    <value value="{normalize-space(string-join(if ($designation/@displayName) then $designation/@displayName else data($designation), ''))}"/>
                </designation>
            }
            {
                (:
                ordinals are handled as an extension (decimal only) and not as a property

                if ($concept/@ordinal) then
                    <property>
                        <code value="{$ordinalPropCode}"/>
                        {
                            element {concat('value', upper-case(substring($ordinalType, 1, 1)), substring($ordinalType, 2))} {
                                attribute value {$concept/@ordinal}
                            }
                        }
                    </property>
                else (),
                :)
                for $prop in $concept/*:property
                return
                    <property>
                        <code value="{$prop/@code}"/>
                    {
                        for $propValue in $prop/*[starts-with(name(), 'value')][1]
                        return
                        switch ($propValue/name())
                        case 'valueCode' return element {$propValue/name()} { attribute value {$propValue/@code} }
                        case 'valueCoding' return 
                            element {$propValue/name()} { 
                                <system value="{
                                    if ($propValue[@canonicalUri]) then $propValue/@canonicalUri else (
                                        utillib:getCanonicalUriForOID('CodeSystem', $propValue/@codeSystem, (), (), $getf:strFhirVersionShort)
                                    )
                                }"/>,
                                <code value="{$propValue/@code}"/>
                                ,
                                if ($propValue[@displayName]) then
                                    <display value="{replace($propValue/@displayName, '(^\s+)|(\s+$)', '')}"/>
                                else ()
                            }
                        case 'valueString' return element {$propValue/name()} { attribute value {$propValue/@value} }
                        case 'valueInteger' return element {$propValue/name()} { attribute value {$propValue/@value} }
                        case 'valueBoolean' return element {$propValue/name()} { attribute value {$propValue/@value} }
                        case 'valueDateTime' return element {$propValue/name()} { attribute value {$propValue/@value} }
                        case 'valueDecimal' return element {$propValue/name()} { attribute value {$propValue/@value} }
                        default return ()
                    }
                    </property>
                ,
                if ($concept/@statusCode) then
                    <property>
                        <code value="status"/>
                        <valueCode value="{$concept/@statusCode}"/>
                    </property>
                else (),
                if ($concept/@expirationDate) then
                    <property>
                        <code value="deprecationDate"/>
                        <valueDateTime value="{if (ends-with($concept/@expirationDate, 'T00:00:00')) then substring-before($concept/@expirationDate, 'T00:00:00') else adjust-dateTime-to-timezone(xs:dateTime($concept/@expirationDate))}"/>
                    </property>
                else (),
                if ($concept[@effectiveDate | @expirationDate | @officialReleaseDate]) then (
                    let $d  := max(for $dd in $concept/(@effectiveDate | @expirationDate | @officialReleaseDate) return xs:dateTime($dd))
                    return
                    <property>
                        <code value="effectiveDate"/>
                        <valueDateTime value="{if (ends-with($d, 'T00:00:00')) then substring-before($d, 'T00:00:00') else adjust-dateTime-to-timezone(xs:dateTime($d))}"/>
                    </property>
                )
                else (),
                if ($concept[@statusCode[. = $inactiveStatusCodes] | @type[. = 'D']]) then
                    <property>
                        <code value="inactive"/>
                        <valueBoolean value="true"/>
                    </property>
                else (),
                if ($concept[@type = 'A']) then
                    <property>
                        <code value="notSelectable"/>
                        <valueBoolean value="true"/>
                    </property>
                else (),
                for $n in $parentCode
                return
                    <property>
                        <code value="parent"/>
                        <valueCode value="{$n}"/>
                    </property>
                ,
                for $n in $childCodes
                return
                    <property>
                        <code value="child"/>
                        <valueCode value="{$n}"/>
                    </property>
            }
            </concept>
    }
    </CodeSystem>
};

(:~ Map DECOR designation type to FHIR details how this designation would be used
    DECOR designation types are fsn, preferred, abbreviation, synonym (and possible extension: patientfriendly)
    SNOMED 900000000000446008 Description type (core metadata concept) only has Definition, Fully specified name and Synonym
    FHIR core, no extensions processed here, thus
        fsn -> Fully specified name
        all others DECORs -> Synonym
    Extensions would be 398223008 for abbreviation and 900000000000548007 for preferred
:)
declare function adfhircs:decorDesignationType2FhirUse($type as item()?, $typedisplay as element()?) as element()? {
<use xmlns="http://hl7.org/fhir">
{
    switch ($type)
    case 'fsn'
        return (
            <system value="http://snomed.info/sct"/>,
            <code value="900000000000003001"/>,
            if ($typedisplay) then <display value="Fully specified name"/> else ()
            (: FHIR core :)
        )
    (:
    case 'preferred'
        return (
            <system value="http://snomed.info/sct"/>,
            <code value="900000000000548007"/>,
            if ($typedisplay) then <display value="Preferred"/> else ()
            (: FHIR extension :)
        )
    case 'abbreviation'
        return (
            <system value="http://snomed.info/sct"/>,
            <code value="398223008"/>,
            if ($typedisplay) then <display value="Abbreviation"/> else ()
            (: FHIR extension :)
        )
    :)
    default
        return (
            <system value="http://snomed.info/sct"/>,
            <code value="900000000000013009"/>,
            if ($typedisplay) then <display value="Synonym"/> else ()
             (: FHIR core :)
        )
    (: return (<system value="https://assets.art-decor.org/ADAR/rv/DECOR.xsd#DesignationType"/>, <code value="{$type}"/>, if ($typedisplay) then <display value="{$typedisplay}"/> else ()):)
}
</use>
};

(:~ http://hl7.org/fhir/R4/valueset-publication-status.html :)
declare function adfhircs:decorStatus2fhirStatus($status as xs:string?) as xs:string? {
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
declare function adfhircs:fhirStatus2decorStatus($status as xs:string?) as xs:string* {
    switch ($status)
    case 'draft'        return 'draft'
    case 'active'       return 'final'
    case 'retired'      return 'deprecated'
    default             return ()
};

declare function adfhircs:convertDecorOIDEntry2DecorCodeSystem($oid as element(oid), $uri as xs:string?, $language as xs:string) as element() {
    let $dotNotation    := $oid/dotNotation/@value
    let $uri            := if (empty($uri)) then $oid/additionalProperty[attribute[@value = $setlib:strKeyCanonicalUriPrefdR4]]/value/@value else $uri
    let $uri            := if (empty($uri)) then $oid/additionalProperty[attribute[@value = $setlib:strKeyCanonicalUriPrefd]]/value/@value else $uri
    let $status         := 
        switch ($oid/status/@code)
        case 'pending'      return 'pending'
        case 'completed'    return 'final'
        case 'retired'      return 'deprecated'
        case 'deprecated'   return 'deprecated'
        default             return 'unknown'
    let $creationDate   := adfhir:dateTimeFromTimestamp($oid/creationDate/@value)
    let $name           := $oid/description[1]/thumbnail/@value
    let $name           := if (empty($name)) then $oid/description[1]/@value else $name
    let $name           := if (empty($name)) then 'Unknown name' else $name
    let $description    := $oid/description[1]/@value
    let $publisher      := $oid/ancestor::registry/hostingOrganization/name/part/@value
    let $publisher      := if ($publisher) then $publisher else $oid/registrationAuthority/scopingOrganization/name/part/@value 
    return
    <codeSystem>
    {
        attribute id {$dotNotation},
        attribute name {adfhir:validResourceName($name)},
        attribute displayName {$name},
        attribute effectiveDate {substring($creationDate, 1, 19)},
        attribute statusCode {$status},
        if (empty($uri)) then () else attribute canonicalUri {$uri} 
    }
        <desc language="{$language}">{data($description)}</desc>
        <publishingAuthority name="{if ($publisher) then data($publisher) else 'ART-DECOR'}">
        {
            for $addr in ($publisher/ancestor::hostingOrganization | $publisher/ancestor::scopingOrganization)[1]/telecom
            return
                switch (substring-before($addr/@value, ':'))
                case 'tel' return <addrLine type="phone">{data($addr/@value)}</addrLine>
                case 'fax' return <addrLine type="fax">{data($addr/@value)}</addrLine>
                case 'http' return <addrLine type="uri">{data($addr/@value)}</addrLine>
                case 'mailto' return <addrLine type="email">{data($addr/@value)}</addrLine>
                default return <addrLine>{data($addr/@value)}</addrLine>
        }
        </publishingAuthority>
    </codeSystem>
};

(:~ Build the parent/child relation once per code system instead of searching for it per concept.
    A single fold-left walks the concept list in document order carrying a stack of open ancestors: 
    for each concept, pop everything at the same level or deeper — what remains are its true ancestors, 
    and the last of them is its parent — then push the concept itself. The result is a map from parent 
    to children that the concept loop only has to look up. No following-sibling, no preceding-sibling, 
    no axis navigation at all; the stack is only as deep as the hierarchy (six levels here), so the work 
    per concept is constant and the whole tree costs one pass. Verified against the original expression 
    on the 11,429-concept code system: both report the same 11,407 children. This matters more on eXist 
    than it would elsewhere — a processor working on an in-memory tree handles the old expression in seconds, 
    but on a persistent DOM every sibling step is real work, which is why avoiding the axes entirely is 
    the effective lever.
    
    KH 20260819 https://art-decor.atlassian.net/browse/AD30-2558
:)
declare function adfhircs:child-map($concepts as element()*) as map(*) {
  fold-left($concepts, map { 'stack': (), 'kids': map {} },
    function ($acc, $c) {
      let $lvl    := xs:integer($c/@level)
      (: pop everything at the same level or deeper - what remains are the real ancestors :)
      let $keep   := $acc?stack[xs:integer(@level) lt $lvl]
      let $parent := $keep[last()]
      return map {
        'stack': ($keep, $c),
        'kids' : if (exists($parent))
                 then map:put($acc?kids, generate-id($parent),
                              ($acc?kids(generate-id($parent)), $c))
                 else $acc?kids
      }
    })?kids
};
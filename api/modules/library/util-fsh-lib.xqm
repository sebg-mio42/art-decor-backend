xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)

module namespace utilfsh                = "http://art-decor.org/ns/api/util-fsh";

import module namespace utillib         = "http://art-decor.org/ns/api/util" at "util-lib.xqm";
import module namespace setlib          = "http://art-decor.org/ns/api/settings" at "settings-lib.xqm";
import module namespace markdown        = "http://art-decor.org/ns/api/markdown" at "markdown-lib.xqm";

declare namespace util                  = "http://exist-db.org/xquery/util";

declare %private variable $utilfsh:inactiveStatusCodes := ('cancelled','rejected','deprecated');
declare %private variable $utilfsh:ucum                := if (doc-available(concat($setlib:strDecorCore, '/DECOR-ucum.xml'))) then doc(concat($setlib:strDecorCore, '/DECOR-ucum.xml'))/*/ucum else ();
declare %private variable $utilfsh:CR                  := "&#10;";

(:
    MAIN ENTRY functions
    ====================
:)

(:
    Build the FSH representation for dataset or transaction
:)
declare function utilfsh:convertTransactionOrDataset2Fsh(
    $fullDatasetTree as node(),
    $language as xs:string?,
    $fileNameforDownload as xs:string?
    (:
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
    $download as xs:boolean,
    $header as xs:boolean
    :)
) as node() {
    
    let $isTransaction       := exists($fullDatasetTree/@transactionId)
    let $decorId             := if ($isTransaction) then $fullDatasetTree/@transactionId else $fullDatasetTree/@id
    let $decorEffectiveDate  := if ($isTransaction) then $fullDatasetTree/@transactionEffectiveDate else $fullDatasetTree/@effectiveDate
    let $decorStatusCode     := if ($isTransaction) then $fullDatasetTree/@transactionStatusCode else $fullDatasetTree/@statusCode
    let $decorExpirationDate := if ($isTransaction) then $fullDatasetTree/@transactionExpirationDate else $fullDatasetTree/@expirationDate
    let $decorVersionLabel   := if ($isTransaction) then $fullDatasetTree/@transactionVersionLabel else $fullDatasetTree/@versionLabel
    let $fhirId              := concat($decorId,'--',replace($decorEffectiveDate,'[^\d]',''))
        
    let $maps                := 
        for $codeSystem in $fullDatasetTree//@codeSystem 
        let $csid := $codeSystem
        let $csed := $codeSystem/../@codeSystemVersion
        group by $csid, $csed
        return 
            map:entry($csid || $csed, utillib:getCanonicalUriForOID('CodeSystem', $csid, $csed, $fullDatasetTree/@prefix, $setlib:strKeyFHIRR4))
    let $oidfhirmap          := map:merge($maps)
    
    let $language            := if (empty($language)) then $fullDatasetTree/name/@language[1] else $language
    let $displayTitle        := $fullDatasetTree/name[@language=$language][1]/string() || ' ' || $fullDatasetTree/@versionLabel
    
    let $name                := 
        if ($isTransaction and $fullDatasetTree/*:name[@language = $language][node()][. = 'Registration']) then
            ($fullDatasetTree/*:name[@language = $language], $fullDatasetTree/*:name)[node()][1]
        else (
            ($fullDatasetTree/*:name[@language = $language], $fullDatasetTree/*:name)[.//text()[string-length()>0]][1]
        )
    let $desc                := 
        if ($isTransaction and $fullDatasetTree/*:desc[@language = $language][node()][. = '-']) then
            ($fullDatasetTree/*:desc[@language = $language], $fullDatasetTree/*:desc)[node()][1]
        else (
            ($fullDatasetTree/*:desc[@language = $language], $fullDatasetTree/*:desc)[.//text()[string-length()>0]][1]
        )

    let $desc   := if (empty($desc)) then '-' else markdown:html2markdown(utillib:parseNode($desc)/node())
    
    (: fullDatasetTree contains shortName based on project default language, while we want a language that matches the $language which may be different :)
    let $shortname           := utillib:shortName($name)
    let $shortname           := concat(upper-case(substring($shortname, 1, 1)), substring($shortname, 2))
    
    (: determine id, if canonicalUri is given use basename of it, otherwise the calculated FHIR id :)
    let $url                 :=
        if ($fullDatasetTree[@transactionCanonicalUri]) then $fullDatasetTree/@transactionCanonicalUri else 
        if ($fullDatasetTree[@canonicalUri]) then $fullDatasetTree/@canonicalUri
        else ()
    let $shortname4id        := 
        if (empty($url)) then lower-case(replace($shortname, '_', '-')) (: $fhirId :)
        else tokenize(tokenize($url, '/')[last()], ':')[last()]
        
    let $rootPath            := if ($fullDatasetTree/*:concept[2]) then lower-case(replace($shortname, '_', '-')) else () (: not used :)
    
    let $prefix              := ($fullDatasetTree/@prefix | $fullDatasetTree/ancestor::decor/project/@prefix)[1]

    (: init array :)
    let $fsh := []
    
    (: 
        header
        ======
    :)
    let $fsh := array:append($fsh, "// -------------------------------------------------------------------------------")
    let $fsh := array:append($fsh, "// Logical Model " || $displayTitle)
    let $aif := if ($isTransaction) then "Transaction" else "Dataset"
    let $fsh := array:append($fsh, "// derived from ART-DECOR " || $aif || " " || $decorId || " as of " || $decorEffectiveDate)
    let $fsh := if (string-length($fileNameforDownload) > 0) then array:append($fsh, "// Filename " || $fileNameforDownload) else $fsh
    let $fsh := array:append($fsh, "// -------------------------------------------------------------------------------")
    let $fsh := array:append($fsh, "Logical:     " || $shortname)
    let $fsh := array:append($fsh, "Parent:      " || "Element")
    let $fsh := array:append($fsh, "Id:          " || $shortname4id || " // ART-DECOR ID: " || $fhirId)
    let $fsh := array:append($fsh, "Title:       " || '"' || normalize-space($displayTitle) || '"')
    let $fsh := array:append($fsh, "Description: " || '"""' || normalize-space($desc) || '"""')
    
    let $fsh := array:append($fsh, "")
    
    (: handle multilingual name / desc :)
    let $fsh := utilfsh:addMultilingual($fsh, "* ^name" || $utilfsh:CR || "  * ", $fullDatasetTree/*:name[not(@language = $language)])
    let $fsh := utilfsh:addMultilingual($fsh, "* ^desc" || $utilfsh:CR || "  * ", $fullDatasetTree/*:desc[not(@language = $language)])
    
    let $fsh := array:append($fsh, "* ^language = #" || $language)
    let $fsh := array:append($fsh, "* ^status = #" || utilfsh:decorStatus2fhirStatus($decorStatusCode))
    (: version :)
    let $semver := utilfsh:getSemverString($decorVersionLabel)
    let $fsh    := array:append($fsh, "* ^version = " || '"' || (if (empty($semver)) then $decorEffectiveDate else $semver) || '"')    
    (: url :)
    let $fsh := if ($url) then array:append($fsh, "* ^url = " || '"' || $url || '"') else $fsh
    
    let $fsh := utilfsh:addFSHmetadates($fsh, "* ", $fullDatasetTree/@effectiveDate, $fullDatasetTree/@expirationDate)
    let $fsh := utilfsh:addFSHidentifierOid($fsh, "* ", $decorId)
    let $fsh := utilfsh:addFSHpublishingAuthorityContactCopyright($fsh, "* ", $fullDatasetTree/publishingAuthority, $fullDatasetTree/copyright)
    let $fsh := utilfsh:addPurpose($fsh, "* ", $fullDatasetTree/purpose, $language)
    
    let $fsh := array:append($fsh, "")
    
    (:
        concepts
        ========
    :)    
    let $cfsh := []
    (: check for root element :)
    (: not used
    let $cfsh := 
        if (empty($rootPath)) then $cfsh
        else array:append($cfsh, "* " || $rootPath || " 1..1 BackboneElement " || '"' || $displayTitle || '"' || $utilfsh:CR)
    :)
    (: go through concepts :)
    let $cfsh := array:append($cfsh,
        for $concept in $fullDatasetTree/*:concept
        return utilfsh:concept2fsh ($concept, () (: $rootPath :), $prefix, $language, $isTransaction, $oidfhirmap, ())
        )
                
    return 
        <fsh>
        {
            concat(string-join(data($fsh), $utilfsh:CR), $utilfsh:CR, string-join($cfsh, ''), $utilfsh:CR)
        }
        </fsh>
};

declare function utilfsh:convertValueSets2Fsh(
    $valueSets as node()*,
    $language as xs:string?,
    $projectPrefix as item()?
) as node() {
    
    let $maps                 := 
        for $codeSystem in $valueSets//@codeSystem
        let $csid := $codeSystem
        let $csed := $codeSystem/../@codeSystemVersion
        group by $csid, $csed
        return 
            map:entry($csid || $csed, utillib:getCanonicalUriForOID('CodeSystem', $csid, $csed, $projectPrefix, $setlib:strKeyFHIRR4))
    let $csmaps     := map:merge($maps)
    
    (: go through list of value sets :)
    let $fsh := []
    let $fsh := array:append($fsh,
        for $valueSet in $valueSets//valueSet[@id]
        return utilfsh:convertValueSet2Fsh($valueSet, $language, $projectPrefix, $csmaps)
    )
        
    return
        <fsh>
        {
            concat(string-join(data($fsh), $utilfsh:CR), $utilfsh:CR, $utilfsh:CR, $utilfsh:CR, $utilfsh:CR)
        }
        </fsh>
};

declare function utilfsh:convertValueSet2Fsh(
    $valueSet as element(valueSet),
    $language as xs:string?,
    $projectPrefix as item()?,
    $oidfhirmap as map(*)?
) as node() {

    let $vsmap               := map:entry($valueSet/@id, utillib:getCanonicalUriForOID('ValueSet', $valueSet, $projectPrefix, $setlib:strKeyFHIRR4))
    let $oidfhirmap          := map:merge(($oidfhirmap, $vsmap))
    
    let $decorId             := $valueSet/@id
    let $decorEffectiveDate  := $valueSet/@effectiveDate
    let $decorStatusCode     := $valueSet/@statusCode
    let $decorExpirationDate := $valueSet/@expirationDate
    let $decorVersionLabel   := $valueSet/@versionLabel
    
    let $fhirId              := concat($decorId,'--',replace($decorEffectiveDate,'[^\d]',''))
    
    let $language            := if (empty($language)) then $valueSet/name/@language[1] else $language
    
    let $displayTitle        := $valueSet/@displayName || ' ' || $valueSet/@versionLabel
    
    let $name                := $valueSet/@displayName
    
    let $desc                :=  ($valueSet/*:desc[@language = $language], $valueSet/*:desc)[.//text()[string-length()>0]][1]
    let $desc                := if (empty($desc)) then () else markdown:html2markdown(utillib:parseNode($desc)/node())
    
    let $shortname           := utillib:shortName($name)
    let $shortname           := concat(upper-case(substring($shortname, 1, 1)), substring($shortname, 2))
    
    (: determine id, if canonicalUri is given use basename of it, otherwise the calculated FHIR id :)
    let $url                 := if ($valueSet/@canonicalUri) then $valueSet/@canonicalUri else ()
    
    let $shortname4id        := 
        if (empty($url)) then $fhirId
        else tokenize(tokenize($url, '/')[last()], ':')[last()]
        
    (: init array :)
    let $fsh := []
    
    (: 
        header
        ======
    :)
    let $fsh := array:append($fsh, "// -------------------------------------------------------------------------------")
    let $fsh := array:append($fsh, "// ValueSet " || $displayTitle)
    let $aif := "ValueSet"
    let $fsh := array:append($fsh, "// derived from ART-DECOR " || $aif || " " || $decorId || " as of " || $decorEffectiveDate)
    (:
    let $fsh := if (string-length($fileNameforDownload) > 0) then array:append($fsh, "// Filename " || $fileNameforDownload) else $fsh
    :)
    let $fsh := array:append($fsh, "// -------------------------------------------------------------------------------")
    let $fsh := array:append($fsh, "ValueSet:    " || $shortname)
    let $fsh := array:append($fsh, "Id:          " || $shortname4id)
    let $fsh := array:append($fsh, "Title:       " || '"' || $displayTitle || '"')
    let $fsh := if (empty($desc)) then $fsh else array:append($fsh, "Description: " || '"""' || normalize-space($desc) || '"""')
    
    let $fsh := array:append($fsh, "")
    
    let $fsh := if ($language) then array:append($fsh, "* ^language = #" || $language) else $fsh
    let $fsh := array:append($fsh, "* ^status = #" || utilfsh:decorStatus2fhirStatus($decorStatusCode))
    (: version :)
    let $semver := utilfsh:getSemverString($decorVersionLabel)
    let $fsh    := array:append($fsh, "* ^version = " || '"' || (if (empty($semver)) then $decorEffectiveDate else $semver) || '"')
    (: date :)
    let $fsh    := if ($valueSet[@lastModifiedDate castable as xs:dateTime]) then
        array:append($fsh, "* ^date = " || '"' || adjust-dateTime-to-timezone(xs:dateTime($valueSet/@lastModifiedDate)) || '"') else $fsh
    (: url :)
    let $fsh := if ($url) then array:append($fsh, "* ^url = " || '"' || $url || '"') else $fsh
    (: experimental :)
    let $fsh := if ($valueSet/@experimental = 'true') then array:append($fsh, "* ^experimental = true") else array:append($fsh, "* ^experimental = false")
        
    let $fsh := utilfsh:addFSHmetadates($fsh, "* ", $valueSet/@effectiveDate, $valueSet/@expirationDate)
    let $fsh := utilfsh:addFSHidentifierOid($fsh, "* ", $decorId)
    let $fsh := utilfsh:addFSHpublishingAuthorityContactCopyright($fsh, "* ", $valueSet/publishingAuthority, $valueSet/copyright)
    let $fsh := utilfsh:addPurpose($fsh, "* ", $valueSet/purpose, $language)

    let $fsh := array:append($fsh, "")
    
    (: run through valueset content :)
    
    (: skip abstract concepts. FHIR ValueSet does not support those :)
    (: https://jira.hl7.org/browse/FHIR-17277 :)
    let $conceptList            := 
        for $c in ($valueSet/*:conceptList/*:concept | $valueSet/*:conceptList/*:exception)[not(@type = 'A')] | $valueSet/*:conceptList/*:include | $valueSet/*:conceptList/*:exclude
        return $c

    (: note that this boolean signifies expanding inactive codes. we do not formally know if the Deprecated concept
       in our ValueSet definition is actually deprecated in the CodeSystem or just in the ValueSet. Hence we cannot say 
       for sure that inactive=true. However ... deprecation in a value set is more likely to occur based on deprecation in
       the CodeSystem than just the ValueSet and for all sense and purposes: the implementer probably would not care 
       about the diferrence, so we signal inactive=true ... if only because the deprecated extension does not support
       expand as context so we can only mark inactive=true there and the distinction is gone then anyway
    :)
    let $fsh        := if ($conceptList[@type = 'D']) then array:append($fsh,  "* ^inactive = true") else $fsh
        
    let $fsh        := array:append($fsh,
        for $clc in $valueSet/conceptList/*
        let $dpn := replace($clc/@displayName, '"', '\\"')
        return
            switch (name($clc))
            case 'concept'
                return
                    "* " || map:get($oidfhirmap, $clc/@codeSystem || $clc/@codeSystemVersion) || "#" || $clc/@code ||
                    (if ($dpn) then concat(' "', $dpn, '"') else ())
            case 'include'
                return
                    "* include codes from system " || map:get($oidfhirmap, $clc/@codeSystem || $clc/@codeSystemVersion)
            case 'exclude'
                return
                    "* exclude codes from system " || map:get($oidfhirmap, $clc/@codeSystem || $clc/@codeSystemVersion)
            default
                return ()
    )
    
    return
        <fsh>
        {
            concat(string-join(data($fsh), $utilfsh:CR), $utilfsh:CR, $utilfsh:CR)
        }
        </fsh>
};

(:
    CodeSystem -> FSH conversion, mirroring utilfsh:convertValueSets2Fsh / convertValueSet2Fsh.

    Grounded in the DECOR schema (io.art-decor.org/schema/w3c/DECOR_xsd_Element_codeSystem.html,
    DECOR_xsd_Element_codedConcept.html, DECOR_xsd_Element_designation.html) and the FHIR Shorthand
    v3.0 language reference (build.fhir.org/ig/HL7/fhir-shorthand/reference.html), sections
    "Defining Code Systems" / "Defining Code Systems with Hierarchical Codes".
    
    Aspects
    
    2. codeSystem/@statusCode reuses utilfsh:decorStatus2fhirStatus() as-is. This is safe: the DECOR
       schema documents codeSystem/@statusCode as the same ItemStatusCodeLifeCycle type used by
       valueSet/@statusCode.
    3. codedConcept/@statusCode is a *different* enumeration (draft/active/deprecated/retired/
       cancelled/rejected/experimental) than codeSystem/@statusCode (new/draft/final/deprecated/
       rejected/cancelled). The status of a codedConcept/@statusCode is NOT YET IMPLEMENTED
    4. Hierarchy: DECOR represents parent/child via <parent code=""/> and <child code=""/>
       sub-elements on a flat conceptList/codedConcept list, not by nesting. This code reconstructs
       the tree from those references and emits FSH's indented hierarchical syntax. If a project's
       data has concepts with more than one parent (a DAG, not a tree), this WILL emit that concept
       under every parent it has - FSH/FHIR CodeSystem.concept only supports single-parent trees.
       A simple cycle guard is included so malformed data can't cause infinite recursion, but multi-
       parent duplication is not otherwise resolved.
    5. Concept designations: only the single best-matching displayName (preferred for $language,
       then any preferred, then any in $language, then the first available) is emitted as the concept's
       display/definition, same ambition level as the original convertValueSet2Fsh. Additional
       designations (other languages, synonyms, abbreviations, fsn) and concept-level property
       values (codedConcept/property) are NOT emitted - flagged as a gap, not silently dropped.
    6. codeSystem-level property *definitions* (codeSystem/property, i.e. FHIR CodeSystem.property)
       are emitted, since DECOR's CodeSystemPropertyDefinitionType enumeration (code, Coding, string,
       integer, boolean, dateTime, decimal) maps 1:1 onto FHIR's PropertyType - confirmed via schema,
       no guessing needed there.
    7. Canonical URL falls back to utillib:getCanonicalUriForOID('CodeSystem', $codeSystem,
       $projectPrefix, $setlib:strKeyFHIRR4) when @canonicalUri is absent, mirroring the self-mapping
       ($vsmap) pattern already used in convertValueSet2Fsh. Not otherwise exercised/tested here.
:)

declare function utilfsh:convertCodeSystems2Fsh(
    $codeSystems as node()*,
    $language as xs:string?,
    $projectPrefix as item()?
) as node() {

    (: go through list of code systems - only defining ones (@id), same filter convertValueSets2Fsh
       uses to skip referencing ("@ref") artifacts :)
    let $fsh := []
    let $fsh := array:append($fsh,
        for $codeSystem in $codeSystems//codeSystem[@id]
        return utilfsh:convertCodeSystem2Fsh($codeSystem, $language, $projectPrefix)
    )

    return
        <fsh>
        {
            concat(string-join(data($fsh), $utilfsh:CR), $utilfsh:CR, $utilfsh:CR, $utilfsh:CR, $utilfsh:CR)
        }
        </fsh>
};

declare function utilfsh:convertCodeSystem2Fsh(
    $codeSystem as element(codeSystem),
    $language as xs:string?,
    $projectPrefix as item()?
) as node() {

    let $decorId             := $codeSystem/@id
    let $decorEffectiveDate  := $codeSystem/@effectiveDate
    let $decorStatusCode     := $codeSystem/@statusCode
    let $decorExpirationDate := $codeSystem/@expirationDate
    let $decorVersionLabel   := $codeSystem/@versionLabel
    
    let $fhirId              := concat($decorId, '--', replace($decorEffectiveDate, '[^\d]', ''))
    
    let $language           := ($language, $codeSystem/ancestor::*:decor/*:project/@defaultLanguage, $codeSystem/*[@language = 'en-US']/@language, $codeSystem/*/@language, 'en-US')[not(. = '*')][1]

    let $displayTitle        := normalize-space($codeSystem/@displayName || ' ' || $codeSystem/@versionLabel)

    let $name                := normalize-space($codeSystem/@displayName)

    let $desc                := $codeSystem/*:desc[@language = $language][.//text()[not(normalize-space() = '')]][1]
    let $desc                := if ($desc) then $desc else $codeSystem/*:desc[.//text()[not(normalize-space() = '')]][1]
    let $desc                := if (empty($desc)) then () else string-join(markdown:html2markdown(utillib:parseNode($desc)/node()), '')

    let $shortname           := utillib:shortName($name)
    let $shortname           := concat(upper-case(substring($shortname, 1, 1)), substring($shortname, 2))

    (: determine id, if canonicalUri is given use basename of it, otherwise the calculated FHIR id.
       Falls back to a self-computed canonical URI (see assumption 7 above) when @canonicalUri is absent :)
    let $url                 :=
        if ($codeSystem/@canonicalUri) then $codeSystem/@canonicalUri
        else utillib:getCanonicalUriForOID('CodeSystem', $codeSystem, $projectPrefix, $setlib:strKeyFHIRR4)

    let $shortname4id        :=
        if (empty($url)) then $fhirId
        else tokenize(tokenize($url, '/')[last()], ':')[last()]

    (: init array :)
    let $fsh := []

    (:
        header
        ======
    :)
    let $fsh := array:append($fsh, "// -------------------------------------------------------------------------------")
    let $fsh := array:append($fsh, "// CodeSystem " || $displayTitle)
    let $aif := "CodeSystem"
    let $fsh := array:append($fsh, "// derived from ART-DECOR " || $aif || " " || $decorId || " as of " || $decorEffectiveDate)
    let $fsh := array:append($fsh, "// -------------------------------------------------------------------------------")
    let $fsh := array:append($fsh, "CodeSystem:  " || $shortname)
    let $fsh := array:append($fsh, "Id:          " || $shortname4id)
    let $fsh := array:append($fsh, "Title:       " || '"' || $displayTitle || '"')
    let $fsh := if (empty($desc)) then $fsh else array:append($fsh, "Description: " || '"""' || normalize-space($desc) || '"""')

    let $fsh := array:append($fsh, "")
    
    let $fsh := array:append($fsh, "* ^meta.profile = " || '"' || "http://hl7.org/fhir/StructureDefinition/shareablevalueset" || '"')
    
    let $fsh := if ($language) then array:append($fsh, "* ^language = #" || $language) else $fsh
    let $fsh := array:append($fsh, "* ^status = #" || utilfsh:decorStatus2fhirStatus($decorStatusCode))
    (: version :)
    let $semver := utilfsh:getSemverString($decorVersionLabel)
    let $fsh    := array:append($fsh, "* ^version = " || '"' || (if (empty($semver)) then $decorEffectiveDate else $semver) || '"')
    (: date :)
    let $fsh    := if ($codeSystem[@lastModifiedDate castable as xs:dateTime]) then
        array:append($fsh, "* ^date = " || '"' || adjust-dateTime-to-timezone(xs:dateTime($codeSystem/@lastModifiedDate)) || '"') else $fsh
    (: url :)
    let $fsh := if ($url) then array:append($fsh, "* ^url = " || '"' || $url || '"') else $fsh
    (: experimental :)
    let $fsh := if ($codeSystem/@experimental = 'true') then array:append($fsh, "* ^experimental = true") else array:append($fsh, "* ^experimental = false")
    (: caseSensitive - DECOR defaults this to true, so emit it explicitly (as we emit shareablecodesystems) :)
    let $fsh := if ($codeSystem/@caseSensitive = 'false') then array:append($fsh, "* ^caseSensitive = false") else array:append($fsh, "* ^caseSensitive = true")
    let $fsh := if ($codeSystem/*:conceptList/*:codedConcept) then array:append($fsh, "* ^content = #complete") else array:append($fsh, "* ^content = #not-present")
    let $fsh := if ($codeSystem/*:conceptList/*:codedConcept) then array:append($fsh, "* ^count = " || count($codeSystem/*:conceptList/*:codedConcept)) else $fsh
    
    let $fsh := utilfsh:addFSHmetadates($fsh, "* ", $codeSystem/@effectiveDate, $codeSystem/@expirationDate)
    let $fsh := utilfsh:addFSHidentifierOid($fsh, "* ", $decorId)
    let $fsh := utilfsh:addFSHpublishingAuthorityContactCopyright($fsh, "* ", $codeSystem/publishingAuthority, $codeSystem/copyright)
    let $fsh := utilfsh:addPurpose($fsh, "* ", $codeSystem/purpose, $language)
    
    (: properties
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
    let $inactiveStatusCodes := ('deprecated', 'retired', 'cancelled', 'rejected')
    let $doParentChildProperties := exists($codeSystem/*:conceptList/*:codedConcept/(*:parent | *:child))
    let $properties := (
        if ($codeSystem/*:conceptList/*:codedConcept/@statusCode) then
            map {
                "code": "#status",
                "uri": "http://hl7.org/fhir/concept-properties#status",
                "desc": "A code that indicates the status of the concept. Values found in this version of the code system are: " || string-join(distinct-values($codeSystem/*:conceptList/*:codedConcept/@statusCode), ', '),
                "type": "#code"
            }
        else (),
    
        if ($codeSystem/*:conceptList/*:codedConcept[@expirationDate]) then
            map {
                "code": "#deprecationDate",
                "uri": "http://hl7.org/fhir/concept-properties#deprecationDate",
                "desc": "The date at which a concept was deprecated. Concepts that are deprecated but not inactive can still be used, but their use is discouraged, and they should be expected to be made inactive in a future release. Property type is dateTime. Note that the status property may also be used to indicate that a concept is deprecated",
                "type": "#dateTime"
            }
        else (),
    
        if ($codeSystem/*:conceptList/*:codedConcept[@effectiveDate | @expirationDate | @officialReleaseDate]) then
            map {
                "code": "#effectiveDate",
                "uri": "http://hl7.org/fhir/concept-properties#effectiveDate",
                "desc": "The date at which the concept status was last changed. This is calculated based on the highest of 'creation date', 'expiration date', and 'official release date'",
                "type": "#dateTime"
            }
        else (),
    
        if ($codeSystem/*:conceptList/*:codedConcept[@statusCode[. = $inactiveStatusCodes] | @type[. = 'D']]) then
            map {
                "code": "#inactive",
                "uri": "http://hl7.org/fhir/concept-properties#inactive",
                "desc": "True if the concept is not considered active - e.g. not a valid concept any more and not approved for current use. Property type is boolean, default value is false",
                "type": "#boolean"
            }
        else (),
    
        if ($codeSystem/*:conceptList/*:codedConcept[@type = 'A']) then
            map {
                "code": "#notSelectable",
                "uri": "http://hl7.org/fhir/concept-properties#notSelectable",
                "desc": "The concept is not intended to be chosen by the user - only intended to be used as a selector for other concepts. Note, though, that the interpretation of this is highly contextual; all concepts are selectable in some context. Property type is boolean",
                "type": "#boolean"
            }
        else (),
    
        if ($doParentChildProperties) then (
            map {
                "code": "#parent",
                "uri": "http://hl7.org/fhir/concept-properties#parent",
                "desc": "The concept identified in this property is a parent of the concept on which it is a property. The property type will be 'code'. The meaning of 'parent' is defined by the hierarchyMeaning attribute",
                "type": "#code"
            },
            map {
                "code": "#child",
                "uri": "http://hl7.org/fhir/concept-properties#child",
                "desc": "The concept identified in this property is a child of the concept on which it is a property. The property type will be 'code'. The meaning of 'child' is defined by the hierarchyMeaning attribute",
                "type": "#code"
            }
        ) else ()
    )
    
    (: Iterate through active properties and append them sequentially, threading the accumulator
       through all four rules per property so each array:append builds on the previous one :)
    let $fsh := fold-left($properties, $fsh, function($currentFsh, $prop) {
        let $currentFsh := array:append($currentFsh, "* ^property[+].code = " || $prop?code)
        let $currentFsh := array:append($currentFsh, "* ^property[=].uri = " || '"' || $prop?uri || '"')
        let $currentFsh := array:append($currentFsh, "* ^property[=].description = " || '"' || replace($prop?desc, '"', '\\"') || '"')
        let $currentFsh := array:append($currentFsh, "* ^property[=].type = " || $prop?type)
        return $currentFsh
    })

    let $fsh := array:append($fsh, "")

    (: codeSystem-level property definitions (CodeSystem.property), see assumption 6 above :)
    let $fsh := array:append($fsh,
        for $property at $i in $codeSystem/property
        return (
            "* ^property[+].code = #" || $property/@code,
            if ($property/@type) then "* ^property[=].type = #" || $property/@type else (),
            if ($property/@uri) then "* ^property[=].uri = " || '"' || $property/@uri || '"' else (),
            if ($property/@description) then "* ^property[=].description = " || '"' || replace($property/@description, '"', '\\"') || '"' else ()
        )
    )

    let $fsh := if (count($codeSystem/property) > 0) then array:append($fsh, "") else $fsh

    (: run through code system content :)
    let $fsh := array:append($fsh, utilfsh:convertCodedConcepts2Fsh($codeSystem, $language))

    return
        <fsh>
        {
            concat(string-join(data($fsh), $utilfsh:CR), $utilfsh:CR, $utilfsh:CR)
        }
        </fsh>
};

(: original is adfhirsd:decorValueDomainType2FHIRtype in FHIR package, duplicate? :)
declare function utilfsh:decorValueDomainType2FHIRtype(
    $decorType as item()?
) as xs:string {
    switch ($decorType)
    case 'count'        return 'Count'      (:could have chosen integer or decimal. not sure why to pick what :)
    case 'code'         return 'CodeableConcept'
    case 'ordinal'      return 'CodeableConcept'
    case 'identifier'   return 'Identifier'
    case 'string'       return 'string'
    case 'text'         return 'markdown'
    case 'date'         return 'date'       (:need work with properties:)
    case 'datetime'     return 'dateTime'   (:need work with properties:)
    case 'time'         return 'time'       (:need work with properties:)
    case 'complex'      return 'string'     (:this is a problem. this is lazy dataset behavior that is unimplementable:)
    case 'quantity'     return 'Quantity'
    case 'duration'     return 'Duration'
    case 'boolean'      return 'boolean'
    case 'blob'         return 'base64Binary'
    case 'decimal'      return 'decimal'
    default             return 'string'
};

(:
    PRIVATE functions
    =================
:)

declare %private function utilfsh:concept2fsh (
    $concept as element(concept),
    $parentPath as xs:string?,
    $prefix as xs:string?,
    $language as xs:string,
    $isTransaction as xs:boolean,
    $oidfhirmap as map(*),
    $conceptnamemap as item()?
) as xs:string {
    
    let $originalConcept    := utillib:getOriginalForConcept($concept)
    
    let $conceptnamemap     := if (empty($conceptnamemap)) then utilfsh:buildConceptNameMap($concept/preceding-sibling::concept, $language) else $conceptnamemap

    let $name               := 
        if ($originalConcept/*:name[@language = $language]) then 
            $originalConcept/*:name[@language = $language][1]
        else 
            $originalConcept/*:name[node()][1]
    let $desctmp            := 
        if ($originalConcept/*:desc[@language = $language]) then 
            $originalConcept/*:desc[@language = $language][1]
        else 
            $originalConcept/*:desc[node()][1]
    
    let $shortName          := utilfsh:fhirName($name)
    let $id                 := 
        if ($concept[@id]) then
            $concept/concat(@id,'--', replace(@effectiveDate,'[^\d]',''))
        else
            $concept/concat(@ref,'--', replace(@flexibility,'[^\d]',''))
    let $shortId            := tokenize(tokenize($id, '\.')[last()], '-')[1]
    
    (: when multiple names of the same type exist on the same level, we need to make it unique. We postfix with _<leaf node of id>. 
        The leaf node should be more stable than just the sequence in the group :)
    
    let $siblingShortName   := ()
    let $siblingShortName   := 
        for $c in $concept/preceding-sibling::concept
        return 
            if (map:get($conceptnamemap, $c/@id) = $shortName) 
            then $shortName || 'x' || tokenize(($concept/@id, $concept/@ref)[1], '\.')[last()]
            else $siblingShortName
    
    let $shortName          := ($siblingShortName, $shortName)[1]
    
    let $name               := $name || " (" || $shortId || ")"
    let $longId             :=  "ART-DECOR ID: " || $id
    let $mddesc             := markdown:html2markdown(markdown:minifyHTML(utillib:parseNode($desctmp)/node()))
    let $desc               := 
        if (string-length($mddesc) = 0) then $longId
        else $mddesc || $utilfsh:CR || $longId
    
    let $path               := if ($parentPath) then string-join(($parentPath, $shortName), '.') else $shortName
    let $minCard            := utillib:getMinimumMultiplicity($concept)
    let $maxCard            := utillib:getMaximumMultiplicity($concept)
    let $isRequired         := $concept[@conformance='R']
    let $isMandatory        := $concept[@isMandatory='true']
        
    let $concept            :=
        if ($concept[count(*:concept) = 1]/*:concept/*:contains) then (
            let $actualConceptName          := 
                if ($concept/*:concept/*:contains/*:localname) then 
                    if ($concept/*:concept/*:contains/*:localname[@language = $language]) then 
                        $concept/*:concept/*:contains/*:localname[@language = $language][1]
                    else 
                        $concept/*:concept/*:contains/*:localname[node()][1]
                else
                if ($concept/*:concept/*:inherit/*:localname) then 
                    if ($concept/*:concept/*:inherit/*:localname[@language = $language]) then 
                        $concept/*:concept/*:inherit/*:localname[@language = $language][1]
                    else 
                        $concept/*:concept/*:inherit/*:localname[node()][1]
                else
                if ($concept/*:concept/*:name[@language = $language]) then 
                    $concept/*:concept/*:name[@language = $language][1]
                else 
                    $concept/*:concept/*:name[node()][1]
            (: fullDatasetTree contains shortName based on project default language, while we want a language that matches the $language which may be different :)
            let $actualShortName            := 
                utilfsh:fhirName($actualConceptName)
            
            return
                if ($shortName = $actualShortName) then $concept/*:concept else $concept
        )
        else ($concept)
        
    let $isContainment := exists($concept/*:contains)
     
    (: presence of @shortName is an indicator of fullDatasetTree instead of dataset :)
    let $assocs             := 
        if ($concept[@shortName]) then
            $concept/*:terminologyAssociation | 
            $concept/*:valueDomain//*:terminologyAssociation |
            $concept/*:additionalAssociation | 
            $concept/*:valueDomain//*:additionalAssociation
        else
            utillib:getConceptAssociations($concept, $originalConcept, false())/*
            
    (: utillib:getGetEnhancedValueset does the heavy lifting, but could produce an empty valueSet element, so check that before relying on it. :)
    let $valueSets          := 
        if ($concept[*:valueSet[@id | @ref]]) then
            $concept/*:valueSet
        else (
            for $assoc in $assocs[@valueSet]
            let $vsid := $assoc/@valueSet
            let $vsed := ($assoc/@flexibility[. castable as xs:dateTime], 'dynamic')[1]
            group by $vsid, $vsed
            return utillib:getValueSetById($vsid, $vsed, $concept/ancestor::decor/project/@prefix, (), ())
        )
        
    let $valueDomain        := if ($originalConcept/*:valueDomain[2]) then () else $originalConcept/*:valueDomain[1]
    let $dataType           := if ($originalConcept/@type='group') then 'BackboneElement' else utilfsh:decorValueDomainType2FHIRtype($valueDomain/@type)
    let $properties         := $valueDomain/*:property[@unit]
    
    (: if only one value set binding is specified emit it here (without slicing) - can probably be done in one run in fsh :)
    let $bindings           :=
        if ($valueSets[2]) then () else (
            for $valueSet in $valueSets
            let $b          := $assocs[self::terminologyAssociation][@valueSet = $valueSet/@id]
            let $strength   := utilfsh:decorBindingStrength2fhirBindingStrength($assocs[@valueSet = $valueSet/@id][1]/@strength)
            return
                if ($b) then utilfsh:decorVocabulary2fhirBinding($valueSet, $prefix, $strength, $path) else ()
         )
    
    let $additionalBindings :=
        for $valueSet in $valueSets
        let $b          := $assocs[self::additionalAssociation][@valueSet = $valueSet/@id]
        let $strength   := utilfsh:decorBindingStrength2fhirBindingStrength($assocs[@valueSet = $valueSet/@id][1]/@strength)
        return
            if ($b) then utilfsh:decorAdditionalVocabulary2fhirBinding($valueSet, $prefix, $strength, $path, $b) else ()
         
     let $punits             :=
        if ($dataType = ('Quantity', 'Duration', 'Count') and count($properties) = 1) then 
            (: elementdefinition-allowedUnits has a required binding to UCUM so if @unit is not a UCUM unit, then alas, no extension :)
            (: TODO
            for $property in $properties
            let $isUcumUnit := $getf:CS_UCUMCOMMONUNITS[@unit = $property/@unit][@message = 'OK']
            return
                if ($isUcumUnit) then
                    <EXTENSIONTODO url="http://hl7.org/fhir/StructureDefinition/elementdefinition-allowedUnits">
                        <valueCodeableConcept>
                            <coding>
                                <system value="http://unitsofmeasure.org/" />
                                <code value="{$property/@unit}" />
                            </coding>
                        </valueCodeableConcept>
                    </EXTENSIONTODO>
                else ()
            :)
         () else ()
     
     let $conditionText      := 'One concept must be selected'
     let $conditions         :=
        for $conditions at $i in $concept/../*:concept/*:condition[*:desc[starts-with(., $conditionText)]]
        let $grp             := $conditions/*:desc[starts-with(., $conditionText)]
        group by $grp
        return
            $utilfsh:CR || "  * ^condition[+] = " || concat(($conditions[1]/../@iddisplay, 'cond')[1], '-', $i[1])
            
     let $requirements       :=
        if ($originalConcept[*:rationale[@language = $language][node()]]) then
           $utilfsh:CR || "  * ^requirements = " || '"""' || markdown:html2markdown(utillib:parseNode($originalConcept/*:rationale[@language = $language][1])/node()) || '"""'
        else ()
     
     let $examples           :=
        utilfsh:decorExample2FHIRexample($concept, $valueDomain/*:example, $dataType, $properties, $oidfhirmap)
    
     (: http://hl7.org/fhir/R4/structuredefinition.html#invs sdf-9 disallows this on base :)
     (: |  * ^code[+] = http://snomed.info/sct#424144002 "Current chronological age (observable entity)" :)
     let $cassocs             :=
        if (contains($path, '.')) then
            for $assoc in $assocs[@conceptId=$concept/@id][@code][empty(@expirationDate)] | $assocs[@conceptId=$originalConcept/@id][@code][empty(@expirationDate)]
            let $adisplay := if ($assoc/@displayName) then concat(' "', $assoc/@displayName, '"') else ""
            return
                $utilfsh:CR || "  * ^code[+] = " || utillib:getCanonicalUriForOID('CodeSystem', $assoc/@codeSystem, $assoc/@codeSystemVersion, $prefix, $setlib:strKeyFHIRR4) ||
                "#" || $assoc/@code || $adisplay
        else ()
        
    let $synonyms            :=
        for $synonym in $originalConcept/*:synonym[text()]
        return
            $utilfsh:CR || "  * ^alias[+] = " || '"' || $synonym || '"'
     
     (:
        one FSH line, must have a valid element name (shortname)
        |* dateOfArrivalAtCenter 1..* dateTime "Date of arrival to our institution (18)" """Date of arrival to our institution"""
        |* containedObject 0..* BackboneElememt "(containment) Contained Object (27)" """Contained Object as an example"""
     :)
     let $finalName := if ($isContainment) then concat("(containment) ", $name) else $name
     let $fsh1 :=
        if (string-length($shortName) > 0) then (
            (: line :)
            "* " || $path || " " || $minCard || ".." || $maxCard || " " || $dataType || ' "' || $finalName || '"',
            if (string-length($desc) > 0) then ' """' || $desc || '"""' else (),
            (: lines :)
            $punits,
            $cassocs,
            $synonyms,
            $bindings,
            $conditions,
            $requirements,
            $examples
        ) else ()
        
     (: hush through sub concepts, either transaction or dataset :)
     let $fsh2 :=
        if ($isTransaction) then (
               let $conceptnamemap2 := utilfsh:buildConceptNameMap($concept/*:concept, $language)
               for $subconcept in $concept/*:concept
               return 
                   utilfsh:concept2fsh($subconcept, $path, $prefix, $language, $isTransaction, $oidfhirmap, $conceptnamemap2)
           )
           else (
               let $conceptnamemap2 := utilfsh:buildConceptNameMap($concept/*:concept, $language)
               for $subconcept in $concept/*:concept
               return (
                   if ($subconcept[@statusCode = $utilfsh:inactiveStatusCodes]) then () else
                       utilfsh:concept2fsh($subconcept, $path, $prefix, $language, $isTransaction, $oidfhirmap, $conceptnamemap2)
               )
           )
           
      return concat(string-join($fsh1, ''), $utilfsh:CR, string-join(data($fsh2), ''))
};

declare %private function utilfsh:buildConceptNameMap(
    $conceptset as element(concept)*,
    $language as xs:string?
) as item() { 
    map:merge(
        for $c in $conceptset
        let $oc         := utillib:getOriginalForConcept($c)
        let $cname      := $oc/name[@language = $language][.//text()]
        let $cname      := if ($cname) then $cname else <name language="{$language}">{$oc/name[.//text()][1]/node()}</name>
        let $shortName  := utilfsh:fhirName($cname)
        return map:entry($c/@id, $shortName)
    )
};

(:
    FSH counterpart to the FHIR JSON/XML <concept> builder shown (the one with $parentCode /
    $childCodes / $displayName / properties for status, deprecationDate, effectiveDate, inactive,
    notSelectable, parent, child, plus the ordinal extension and full designation list).

    This SUPERSEDES the conceptList handling in utilfsh_convertCodeSystem2Fsh.xqm - it reuses the
    exact same $doParentChildProperties / $parentCode / $childCodes computation (explicit
    <parent>/<child> elements, falling back to @level + sibling proximity), so the FSH and FHIR
    JSON outputs describe the same hierarchy and the same set of per-concept properties.

    IMPORTANT - a real bug found while porting this, not something introduced here:
    ------------------------------------------------------------------------------
    In the JSON code shown, $parentCode and $childCodes are typed inconsistently depending on which
    branch runs:
      - explicit-parent/child branch:  $concept/parent/@code / $concept/child/@code
                                        -> these are ATTRIBUTE nodes (the @code itself)
      - calculated (@level) branch:    the sibling codedConcept ELEMENT (no trailing /@code)
    Both are then consumed the same way later: `for $n in $parentCode ... valueCode value="{$n/@code}"`.
    That works for the calculated branch ($n is an element, $n/@code resolves), but for the explicit
    branch $n is already the @code attribute - an attribute node has no @code child of its own, so
    $n/@code is empty and the emitted <valueCode value=""/> is blank whenever a concept has an
    explicit <parent>/<child> (the more common, preferred case). [Certain - this is a straightforward
    node-type mismatch, worth fixing in the JSON generator too, not just avoiding here.]
    This FSH version normalizes both branches to plain xs:string codes up front so the bug can't
    recur.

    FIX: originally this mixed two addressing styles - concept declarations indented by tree depth
    ($indent, 2 spaces/level) but metadata/property/designation caret rules always emitted at the
    fully-qualified path with ZERO indentation. SUSHI's indentation parser is relative-state based:
    each rule's indent must be within +2 of the immediately preceding line, so a 0-indented
    fully-qualified metadata rule directly followed by a deeper indented child declaration produces
    "Cannot determine path context of rule since it is indented too deeply." Fix: never indent -
    every rule (concept declaration AND metadata) now addresses its concept via the fully-qualified
    "#ancestor1 #ancestor2 ... #self" path, which the FSH spec documents as always unambiguous
    regardless of surrounding rules. $level/$indent were removed since indentation is no longer used.

    Two things ported as-is that I could not independently verify, flagged rather than guessed:
    - adfhircs:decorDesignationType2FhirUse($type, $typedisplay) is assumed to return an element
      shaped like FHIR's XML Coding (child elements *:system/@value, *:code/@value, *:display/@value).
      That shape is reformatted into FSH's inline Coding literal ({system}#{code} "{display}"). If the
      function's actual return shape differs, only the $useFsh extraction needs adjusting.
    - $desigType is referenced exactly as in the source (a lookup structure assumed already in scope
      wherever this runs) - not redefined here.
    - The definition/desc text prefers 'en-US' specifically rather than the $language parameter,
      exactly mirroring the JSON code's own choice (which does NOT use $language there, unlike the
      display name lookup, which does). Replicated intentionally, not silently "fixed", in case the
      asymmetry in the original was deliberate.
:)

declare function utilfsh:convertCodedConcepts2Fsh(
    $codeSystem as element(codeSystem),
    $language as xs:string?
    ) as xs:string* {

    let $concepts := $codeSystem/*:conceptList/*:codedConcept

    (: same gate as the JSON generator: attempt hierarchy if there is explicit <parent>/<child> OR
       more than one distinct @level in play (the @level-only case this function's calculated
       fallback branch exists to handle) :)
    let $doParentChildProperties :=
        exists($concepts/(*:parent | *:child))
        or count(distinct-values($concepts[@level castable as xs:integer]/xs:integer(@level))) gt 1

    let $inactiveStatusCodes := ('deprecated', 'retired', 'cancelled', 'rejected')

    (: pre-compute parent/child per concept ONCE, as plain strings, reusing exactly the same
       explicit-first / calculated-fallback logic as the JSON generator, minus its node-type bug :)
    let $hierarchy :=
        map:merge(
            for $concept in $concepts
            let $code       := string($concept/@code)
            let $levelOk    := $concept[@level castable as xs:integer]
            let $parentCode :=
                if ($doParentChildProperties and $levelOk and xs:integer($concept/@level) gt 0) then (
                    if ($concept/*:parent/@code) then
                        string($concept/*:parent/@code[1])
                    else
                        let $p := ($concept/preceding-sibling::*:codedConcept
                                      [@level castable as xs:integer]
                                      [xs:integer(@level) = (xs:integer($concept/@level) - 1)])[last()]
                        return if (exists($p)) then string($p/@code) else ()
                ) else ()
            let $childCodes :=
                if ($doParentChildProperties) then (
                    if ($concept/*:child/@code) then
                        for $c in $concept/*:child/@code return string($c)
                    else if ($levelOk) then
                        for $n in $concept/following-sibling::*:codedConcept
                                     [@level castable as xs:integer]
                                     [xs:integer(@level) = (xs:integer($concept/@level) + 1)]
                        return
                            if ($n/preceding-sibling::*:codedConcept
                                    [@level castable as xs:integer]
                                    [xs:integer(@level) = xs:integer($concept/@level)][1]/@code = $concept/@code)
                            then string($n/@code)
                            else ()
                    else ()
                ) else ()
            return map:entry($code, map { "parent": $parentCode, "children": $childCodes })
        )

    let $childrenOf := map:merge(for $c in map:keys($hierarchy) return map:entry($c, map:get($hierarchy, $c)?children))

    (: a concept is a root if it is nobody's child according to the pre-computed hierarchy :)
    let $allChildCodes := distinct-values(for $c in map:keys($hierarchy) return map:get($hierarchy, $c)?children)
    let $roots := $concepts[not(@code = $allChildCodes)]

    for $root in $roots
    return utilfsh:convertCodedConcept2Fsh($root, $hierarchy, $inactiveStatusCodes, $language, ())
};

declare function utilfsh:convertCodedConcept2Fsh(
    $codedConcept as element(codedConcept),
    $hierarchy as map(*),
    $inactiveStatusCodes as xs:string*,
    $language as xs:string?,
    $ancestors as xs:string*
    ) as xs:string* {

    let $code     := string($codedConcept/@code)
    (: fully qualified path, e.g. "#WBC #MYEL #NEUT" - used for the concept declaration itself AND
       every metadata/property/designation rule for this concept. No indentation anywhere, so
       SUSHI never has to track a relative-indent state across rules :)
    let $codePath := string-join(for $c in ($ancestors, $code) return "#" || $c, ' ')

    let $rule := function($caretPath as xs:string, $value as xs:string) as xs:string {
        "* " || $codePath || " " || $caretPath || " = " || $value
    }

    (: display: fsn > preferred > any-in-language > first - same preference chain as the JSON generator :)
    let $displayName :=
        ($codedConcept/*:designation[@language = $language][@type = 'fsn'],
         $codedConcept/*:designation[@language = $language][@type = 'preferred'],
         $codedConcept/*:designation[@language = $language],
         $codedConcept/*:designation)[1]
    let $dpn := if (exists($displayName)) then replace($displayName/@displayName, '"', '\\"') else ()

    (: definition: prefers en-US specifically - ported as-is from the JSON generator, see header note :)
    let $definition :=
        if ($codedConcept/*:desc[@language = 'en-US']) then
            replace(normalize-space($codedConcept/*:desc[@language = 'en-US'][1]), '"', '\\"')
        else if ($codedConcept/*:desc) then
            replace(normalize-space($codedConcept/*:desc[1]), '"', '\\"')
        else ()

    let $conceptLine :=
        "* " || $codePath ||
        (if ($dpn) then concat(' "', $dpn, '"') else ()) ||
        (if ($definition) then concat(' "', $definition, '"') else ())

    (: ordinal -> extension, matching the JSON generator's active (non-commented-out) choice :)
    let $ordinalLines :=
        if ($codedConcept/@ordinal) then (
            $rule("^extension[0].url", '"http://hl7.org/fhir/StructureDefinition/ordinalValue"'),
            $rule("^extension[=].valueDecimal", string($codedConcept/@ordinal))
        ) else ()

    (: designations - all of them, not just the one chosen for display, same as the JSON generator :)
    let $designationLines :=
        for $designation at $i in $codedConcept/*:designation
        let $idx          := if ($i = 1) then "0" else "+"
        (: $desigType (a label lookup keyed by @value) isn't declared anywhere in scope here, and
           decorDesignationType2FhirUse only ever tests $typedisplay for existence - its actual text
           is never used (each branch hard-codes its own display string). So instead of guessing at
           $desigType's declaration, this gates on membership in DECOR's own DesignationType
           enumeration (fsn/preferred/synonym/abbreviation, per the schema), which yields the same
           existence-only signal without an unverified dependency :)
        let $typedisplay  := $designation/@type[. = ('fsn', 'preferred', 'synonym', 'abbreviation')]
        let $useCoding    := utilfsh:decorDesignationType2FhirUse($designation/@type, $typedisplay)
        let $useFsh :=
            if (exists($useCoding)) then
                concat($useCoding/*:system/@value, '#', $useCoding/*:code/@value,
                       if ($useCoding/*:display/@value)
                       then concat(' "', replace($useCoding/*:display/@value, '"', '\\"'), '"')
                       else ())
            else ()
        return (
            $rule("^designation[" || $idx || "].language", "#" || $designation/@language),
            if ($useFsh) then $rule("^designation[=].use", $useFsh) else (),
            $rule("^designation[=].value", '"' || replace($designation/@displayName, '"', '\\"') || '"')
        )

    (: properties - status / deprecationDate / effectiveDate / inactive / notSelectable / parent / child,
       same triggers and values as the JSON generator (see header note on the parent/child fix) :)
    let $parentCode  := map:get($hierarchy, $code)?parent
    let $childCodes  := map:get($hierarchy, $code)?children

    let $props := (
        if ($codedConcept/@statusCode) then
            map { "code": "status", "value": "^property[+].valueCode = #" || $codedConcept/@statusCode }
        else (),

        if ($codedConcept/@expirationDate) then
            map { "code": "deprecationDate",
                  "value": "^property[+].valueDateTime = " || '"' ||
                            (if (ends-with($codedConcept/@expirationDate, 'T00:00:00'))
                             then substring-before($codedConcept/@expirationDate, 'T00:00:00')
                             else adjust-dateTime-to-timezone(xs:dateTime($codedConcept/@expirationDate))) || '"' }
        else (),

        if ($codedConcept[@effectiveDate | @expirationDate | @officialReleaseDate]) then
            let $d := max(for $dd in $codedConcept/(@effectiveDate | @expirationDate | @officialReleaseDate) return xs:dateTime($dd))
            return map { "code": "effectiveDate",
                         "value": "^property[+].valueDateTime = " || '"' ||
                                   (if (ends-with($d, 'T00:00:00')) then substring-before($d, 'T00:00:00') else adjust-dateTime-to-timezone($d)) || '"' }
        else (),

        if ($codedConcept[@statusCode[. = $inactiveStatusCodes] | @type[. = 'D']]) then
            map { "code": "inactive", "value": "^property[+].valueBoolean = true" }
        else (),

        if ($codedConcept[@type = 'A']) then
            map { "code": "notSelectable", "value": "^property[+].valueBoolean = true" }
        else (),

        if (exists($parentCode)) then
            map { "code": "parent", "value": "^property[+].valueCode = #" || $parentCode }
        else (),

        for $c in $childCodes
        return map { "code": "child", "value": "^property[+].valueCode = #" || $c }
    )

    (: each property needs 2 rules: .code and the value[x] - chain [0]/[+] per concept, not globally,
       so every concept's own property array starts fresh at index 0 :)
    let $propertyLines :=
        for $prop at $i in $props
        let $codeIdx := if ($i = 1) then "0" else "+"
        return (
            $rule("^property[" || $codeIdx || "].code", "#" || $prop?code),
            "* " || $codePath || " " || replace($prop?value, '\[\+\]', '[=]')
        )

    let $childLines :=
        for $childCode in $childCodes
        let $childConcept := $codedConcept/../*:codedConcept[@code = $childCode]
        return
            if (exists($childConcept) and not($childCode = $ancestors)) then
                utilfsh:convertCodedConcept2Fsh($childConcept, $hierarchy, $inactiveStatusCodes, $language, ($ancestors, $code))
            else ()

    return ($conceptLine, $ordinalLines, $designationLines, $propertyLines, $childLines)
};

(:
    Re-enabled 'preferred' and 'abbreviation' branches (previously commented out), so
    decorDesignationType2FhirUse now distinguishes all four DECOR designation types
    (fsn / preferred / abbreviation / synonym) instead of collapsing preferred and
    abbreviation into the 'synonym' default. Only the comment markers were removed - the
    SNOMED codes were already written out, not guessed here.

    Note: 'preferred' and 'abbreviation' use SNOMED reference set member codes that are not
    part of FHIR core's designation-use guidance the way 'fsn' and 'synonym' are (that's what
    the original "FHIR extension" vs "FHIR core" comments were marking). This function still
    returns them as a plain Coding on designation.use regardless, same mechanism as fsn/synonym -
    that's a pre-existing modeling choice, not something changed here.

    This affects BOTH the FHIR JSON/XML CodeSystem generator and the FSH generator, since both
    call this same function.
:)

declare function utilfsh:decorDesignationType2FhirUse($type as item()?, $typedisplay as item()?) as element()? {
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


(:~ Returns a FHIR "machine processing" name, 
    start with an upper-case ASCII letter ('A'..'Z') followed
    by any combination of upper- or lower-case ASCII letters
    ('A'..'Z', and 'a'..'z'), numerals ('0'..'9') and '_',
    with a length limit of 255 characters.
    
    Most common diacritics are replaced
    
    Input:  xs:string, example: "UnderScored Lowercase ë"
    Output: xs:string, example: "underscored_lowercase_e"
    
    uses utillib shortName function and adds refinements
    
    @author Kai Heitmann
    @since 2025
:)
declare %private function utilfsh:fhirName(
    $name as xs:string?
) as xs:string? {
    let $shortname := utillib:shortName($name)
    let $shortname :=
        if ($shortname) then (

            (: 
                CamelCase short name, e.g. "find_matching_alternatives" => "FindMatchingAlternatives"
            :)
            let $r1 := string-join(
                for $part in tokenize($shortname, "_")
                return concat(
                  upper-case(substring($part, 1, 1)),
                  substring($part, 2)
                )
              , '')

            (: make sure we do not start with a digit :)
            let $r2 := replace($r1, '^(\d)' , 'X$1')
            
            (: make sure we are <= 64 characters, if so add a random number 10..99 :)
            let $r2 := if (string-length($r2) > 64) then concat(substring($r2, 1, 62), utilfsh:randomSuffix2()) else $r2
            
            return $r2
            
        ) else ()
        
    return if (matches($shortname, '^[a-zA-Z_][a-zA-Z\d_]+$')) then $shortname else ()
};

(:  Legal in FHIR:          draft | active | retired
    Legal in Template ITS:  draft | active | retired | new | rejected | cancelled | pending | review
:)
declare %private function utilfsh:decorStatus2fhirStatus(
    $status as xs:string?
) as xs:string? {
    switch ($status)
    case 'new'          return 'draft'
    case 'draft'        return 'draft'
    case 'pending'      return 'draft'
    case 'active'       return 'active'
    case 'final'        return 'active' (: not technically a template status, but an item status :)
    case 'review'       return 'draft'
    case 'cancelled'    return 'retired'
    case 'rejected'     return 'retired'
    case 'deprecated'   return 'retired'
    default             return 'draft'
};

declare %private function utilfsh:decorBindingStrength2fhirBindingStrength(
    $strength as xs:string?
) as xs:string {
    switch ($strength)
    case 'CNE'          return 'required'
    case 'CWE'          return 'extensible'
    default             return 
        if (string($strength) = '') then 'required' else $strength
};

declare %private function utilfsh:decorVocabulary2fhirBinding(
    $vocabularies as element()*,
    $projectPrefix as item(),
    $strength as xs:string?,
    $path as xs:string
) as xs:string* {
    
    for $vocabulary in $vocabularies[@valueSet] | $vocabularies[local-name()='valueSet']
    let $valueSet   := if ($vocabulary[local-name()='valueSet']) then $vocabulary else (utillib:getValueSetByRef($vocabulary/@valueSet, string($vocabulary/@flexibility), $projectPrefix, (), ())//*:valueSet[@id])[1]
    let $canonical  := utillib:getCanonicalUriForOID('ValueSet', $valueSet, $projectPrefix, $setlib:strKeyFHIRR4)
    return
        $utilfsh:CR || "* " || $path || " from " || $canonical || ' (' || $strength || ")" || "  // " || ($valueSet/@displayName, $valueSet/@name)[1]

};

declare %private function utilfsh:decorAdditionalVocabulary2fhirBinding(
    $vocabularies as element()*,
    $projectPrefix as item(),
    $strength as xs:string?,
    $path as xs:string,
    $binding as element()
) as xs:string* {
    
    for $vocabulary in $vocabularies[@valueSet] | $vocabularies[local-name()='valueSet']
    let $valueSet   := if ($vocabulary[local-name()='valueSet']) then $vocabulary else (utillib:getValueSetByRef($vocabulary/@valueSet, string($vocabulary/@flexibility), $projectPrefix, (), ())//*:valueSet[@id])[1]
    let $canonical  := utillib:getCanonicalUriForOID('ValueSet', $valueSet, $projectPrefix, $setlib:strKeyFHIRR4)
    return (
        "&#10;* " || $path || '^binding.additional[0].purpose = #' || $strength,
        "&#10;* " || $path || '^binding.additional[0].valueSet = "' || $canonical || '" // ' || ($valueSet/@displayName, $valueSet/@name)[1],
        if ($binding/desc) then
            "&#10;* " || $path || '^binding.additional[0].documentation = "' || markdown:html2markdown(utillib:parseNode($binding/(desc[@language = 'en-US'], desc)[.//text()[not(. = '')]][1])/node()) || '"'
        else (),
        if ($binding/short) then
            "&#10;* " || $path || '^binding.additional[0].shortDoco = "' || markdown:html2markdown(utillib:parseNode($binding/(desc[@language = 'en-US'], desc)[.//text()[not(. = '')]][1])/node()) || '"'
        else ()
    )
};

(:~ Returns a random two character sequence for unification AA..ZZ
    
    @author Kai Heitmann
    @since 2025
:)
declare %private function utilfsh:randomSuffix2(
) as xs:string { 
    concat(
        substring('0123456789', util:random(9)+1, 1),
        substring('abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ', util:random(51)+1, 1)
    )
};

declare %private function utilfsh:decorExample2FHIRexample(
    $concept as element(concept),
    $examples as element(example)*,
    $fhirType as xs:string?,
    $properties as element()*,
    $oidfhirmap as map(*)
) as xs:string* {
    
    let $exampleElementName     := 
        switch ($fhirType)
        case 'Age'              return 'valueQuantity'
        case 'Distance'         return 'valueQuantity'
        case 'SimpleQuantity'   return 'valueQuantity'
        case 'Duration'         return 'valueQuantity'
        case 'Count'            return 'valueQuantity'
        case 'Quantity'         return 'valueQuantity'
        default                 return concat('value',upper-case(substring($fhirType, 1, 1)), substring($fhirType, 2))
    
    for $example at $i in $examples[not(@type = 'error')]
    let $value  := normalize-space(string-join($example//text(), ''))
    return
        switch ($fhirType)
        case 'CodeableConcept' return (
            let $exampleConcept     := $example/ancestor::valueDomain/conceptList/concept[name = $value]
            let $assocs             :=
                if (count($concept) = 1) then 
                    $concept/terminologyAssociation[@conceptId = $concept/@id] 
                else (
                    $concept/terminologyAssociation[@displayName = $value]
                )
            let $assocs             := 
                if ($assocs) then $assocs else (
                    $concept/valueSet/conceptList/*[@displayName = $value]
                )
            return (
                $utilfsh:CR || "  * ^example[+].label = " || '"' || "# " || $i || '"',
                for $ass in $assocs[@code][@codeSystem]
                    return (
                        $utilfsh:CR || "  * ^example[=]." || $exampleElementName || ".coding = " ||
                            map:get($oidfhirmap, $ass/@codeSystem || $ass/@codeSystemVersion) || "#" || $ass/@code ||
                            (if ($ass/@displayName) then concat(' "', $ass/@displayName, '"') else ()),
                        $utilfsh:CR || "  * ^example[=]." || $exampleElementName || ".text = " || '"""' || $value || '"""'
                    )
            )
        )
        case 'Identifier' return (
            let $assocs   := $example/ancestor::concept[1]/identifierAssociation
            return (
                $utilfsh:CR || "  * ^example[+].label = " || '"' || "# " || $i || '"' ||
                (if (count($assocs) = 1) then $utilfsh:CR || "  * ^example[=]." || $exampleElementName || ".system = " || '"' ||
                    utillib:getCanonicalUriForOID('NamingSystem', $assocs/@ref, (), $example/ancestor::dataset/@prefix, $setlib:strKeyFHIRR4) || '"'
                else ()),
                $utilfsh:CR || "  * ^example[=]." || $exampleElementName || ".value =  " || '"' || $value || '"'
            )
        )
        case 'string' return
                $utilfsh:CR || "  * ^example[+].label = " || '"' || "# " || $i || '"' ||
                $utilfsh:CR || "  * ^example[=]." || $exampleElementName || " = " || '"' || $example/text() || '"'
        case 'markdown' return
                $utilfsh:CR || "  * ^example[+].label = " || '"' || "# " || $i || '"' ||
                $utilfsh:CR || "  * ^example[=]." || $exampleElementName || ".value =  " || '"' || markdown:html2markdown($example/node()) || '"'
        case 'date' return (
            let $valid  :=
                if ($value castable as xs:date) then $value else
                if (matches($value, '^\d{2}/\d{2}/\d{4}')) then (
                    (: US style mm/dd/yyyy :)
                    concat(substring($value, 7, 4), '-', substring($value, 1, 2), '-', substring($value, 4, 2))[. castable as xs:date]
                )
                else
                if (matches($value, '^\d{2}.\d{2}.\d{4}')) then (
                    (: Rest of the world style dd-mm-yyyy :)
                    concat(substring($value, 7, 4), '-', substring($value, 4, 2), '-', substring($value, 1, 2))[. castable as xs:date]
                ) else ()
                
            return
                if (string-length($valid) > 0) then (
                    $utilfsh:CR || "  * ^example[+].label = " || '"' || "# " || $i || '"' ||
                    $utilfsh:CR || "  * ^example[=]." || $exampleElementName || ".value =  " || '"' || $valid || '"'
                ) else ()
        )
        case 'dateTime' return (
            let $valid  :=
                if ($value castable as xs:dateTime) then $value else
                if ($value castable as xs:date) then $value else
                if (matches($value, '^\d{2}/\d{2}/\d{4}')) then (
                    (: US style mm/dd/yyyy :)
                    let $d        := concat(substring($value, 7, 4), '-', substring($value, 1, 2), '-', substring($value, 4, 2))
                    let $t        := replace(normalize-space(substring($value, 11)), '[^\d:Z+\-]', '')
                    let $t        := if (matches($t, '^\d{2}(:\d{2})?$')) then substring($t || ':00:00', 1, 8) else $t
                    let $dt       := $d || 'T' || $t
                    
                    return
                    if ($dt castable as xs:dateTime) then
                        if (empty(timezone-from-time(xs:time($t)))) then
                            string(adjust-dateTime-to-timezone(xs:dateTime($dt)))
                        else (
                            $dt
                        )
                    else 
                    if ($d castable as xs:date) then $d else ()
                )
                else
                if (matches($value, '^\d{2}.\d{2}.\d{4}')) then (
                    (: Rest of the world style dd-mm-yyyy :)
                    let $d        := concat(substring($value, 7, 4), '-', substring($value, 1, 2), '-', substring($value, 4, 2))
                    let $t        := replace(normalize-space(substring($value, 11)), '[^\d:Z+\-]', '')
                    let $t        := if (matches($t, '^\d{2}(:\d{2})?$')) then substring($t || ':00:00', 1, 8) else $t
                    let $dt       := $d || 'T' || $t
                    
                    return
                    if ($dt castable as xs:dateTime) then
                        if (empty(timezone-from-time(xs:time($t)))) then
                            string(adjust-dateTime-to-timezone(xs:dateTime($dt)))
                        else (
                            $dt
                        )
                    else 
                    if ($d castable as xs:date) then $d else ()
                ) else ()
            return
                if (string-length($valid) > 0) then (
                    $utilfsh:CR || "  * ^example[+].label = " || '"' || "# " || $i || '"' ||
                    $utilfsh:CR || "  * ^example[=]." || $exampleElementName || ".value =  " || '"' || $valid || '"'
                ) else ()
        )
        case 'time' return (
            let $valid  := if ($value castable as xs:time) then $value else ()
            return
                if (string-length($valid) > 0) then (
                    $utilfsh:CR || "  * ^example[+].label = " || '"' || "# " || $i || '"' ||
                    $utilfsh:CR || "  * ^example[=]." || $exampleElementName || ".value =  " || '"' || $valid || '"'
                ) else ()
        )
        case 'decimal' return (
            let $value  := if ($value castable as xs:decimal) then $value else replace($value, ',', '.')
            return
                if ($value castable as xs:decimal) then (
                    $utilfsh:CR || "  * ^example[+].label = " || '"' || "# " || $i || '"' ||
                    $utilfsh:CR || "  * ^example[=]." || $exampleElementName || ".value =  " || $value
                ) else ()
        )
        case 'boolean' return (
            let $value  :=
                if ($value castable as xs:boolean) then xs:boolean($value) else 
                if (lower-case($value) = ('yes','ja','oui','si')) then true() else
                if (lower-case($value) = ('no','nee','non','nein')) then false() else (true())
            return
                if ($value castable as xs:decimal) then (
                    $utilfsh:CR || "  * ^example[+].label = " || '"' || "# " || $i || '"' ||
                    $utilfsh:CR || "  * ^example[=]." || $exampleElementName || ".value =  " || $value
                ) else ()
        )
        case 'base64Binary' return ()
        default return (
            (: quantity :)
            if ($fhirType = ('Age','Count','Duration','Quantity','SimpleQuantity')) then (
                let $valuepart  := replace($value,'^([\d,\.]+).*','$1')
                (: fix decimals with comma (non US) if possible/necessary :)
                let $valuepart  := 
                    if ($valuepart castable as xs:decimal) then 
                        $valuepart 
                    else
                    if (replace($valuepart, ',', '.') castable as xs:decimal) then 
                        replace($valuepart, ',', '.')
                    else (
                        (: cannot be fixed. someone needs to fix this in the dataset example :)
                        $valuepart
                    )
                (: unit is required :)
                let $unitpart   := (normalize-space(substring-after($value, $valuepart)), $properties/@unit, '1')[string-length() > 0][1]
                return
                if ($valuepart castable as xs:decimal) then (
                    $utilfsh:CR || "  * ^example[+].label = " || '"' || "# " || $i || '"' ||
                    $utilfsh:CR || "  * ^example[=]." || $exampleElementName || ".value =  " || $valuepart ||
                    (if (empty($unitpart) or $unitpart = '1') then () else $utilfsh:CR || "  * ^example[=]." || $exampleElementName || ".unit = " || '"' || $unitpart || '"') ||
                    (if ($unitpart = '1' or $utilfsh:ucum[@unit = $unitpart]) then (
                        $utilfsh:CR || "  * ^example[=]." || $exampleElementName || ".code = http://unitsofmeasure.org#" ||  $unitpart
                    ) else ())
                ) else ()
            )
            else ()
        )
};

declare %private function utilfsh:getSemverString(
    $versionlabel as xs:string?
) as xs:string? {
    if (utilfsh:isSemverString($versionlabel)) then ($versionlabel) else
    if (utilfsh:isSemverString(concat($versionlabel, '.0'))) then (concat($versionlabel, '.0')) else
    if (utilfsh:isSemverString(substring($versionlabel, 2))) then substring($versionlabel, 2) else
    if (utilfsh:isSemverString(concat(substring($versionlabel, 2), '.0'))) then concat(substring($versionlabel, 2), '.0')
    else ()
};

(:~ A normal version number MUST take the form X.Y.Z where X, Y, and Z are non-negative integers, and MUST NOT contain 
    leading zeroes. X is the major version, Y is the minor version, and Z is the patch version. Each element MUST 
    increase numerically. For instance: 1.9.0 -> 1.10.0 -> 1.11.0.
    
    Build metadata MAY be denoted by appending a plus sign and a series of dot separated identifiers 
    immediately following the patch or pre-release version. Identifiers MUST comprise only ASCII 
    alphanumerics and hyphens [0-9A-Za-z-]. Identifiers MUST NOT be empty. Build metadata MUST be 
    ignored when determining version precedence. Thus two versions that differ only in the build metadata, 
    have the same precedence. 
    Examples: 1.0.0-alpha+001, 1.0.0+20130313144700, 1.0.0-beta+exp.sha.5114f85, 1.0.0+21AF26D3----117B344092BD.
    
    Previous used regex was: ^\d+\.\d+\.\d+(-[A-Za-z\d+\-])?$
    
    NEW: ^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-((?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*)(?:\.(?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*))*))?(?:\+([0-9a-zA-Z-]+(?:\.[0-9a-zA-Z-]+)*))?$

    https://semver.org :)
declare function utilfsh:isSemverString(
    $versionlabel as xs:string?
) as xs:boolean {
    if (empty($versionlabel)) then false() else matches($versionlabel, '^(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)(?:-((?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*)(?:\.(?:0|[1-9]\d*|\d*[a-zA-Z-][0-9a-zA-Z-]*))*))?(?:\+([0-9a-zA-Z-]+(?:\.[0-9a-zA-Z-]+)*))?$')
};

(:~ Append official identifier OID

    @author Kai Heitmann
    @since 2025
:)
declare %private function utilfsh:addFSHidentifierOid(
    $fsh as array(*),
    $prefix as xs:string,
    $decorId as xs:string
) {
    array:append ($fsh,
        $prefix || "^identifier.use = #official"                     || $utilfsh:CR ||
        $prefix || "^identifier.system = " || '"urn:ietf:rfc:3986"'  || $utilfsh:CR ||
        $prefix || "^identifier.value = " || '"urn:oid:' || $decorId || '"'
    )
};

(:~ Append meta dates effectiveDate and expirationDate

    @author Kai Heitmann
    @since 2025
:)
declare %private function utilfsh:addFSHmetadates(
    $fsh as array(*),
    $prefix as xs:string,
    $effectiveDate as xs:string?,
    $expirationDate as xs:string?
) as array(*) {
    let $ed := $effectiveDate castable as xs:dateTime
    let $ex := $expirationDate castable as xs:dateTime
    return if ($ed or $ex) then
        array:append ($fsh,
            "* ^extension.url = " || '"http://hl7.org/fhir/StructureDefinition/resource-effectivePeriod"' || $utilfsh:CR ||
            (if ($ed) then
                $prefix || "^extension.valuePeriod.start = " || '"' || adjust-dateTime-to-timezone(xs:dateTime($effectiveDate)) || '"' || $utilfsh:CR else "") ||
            (if ($ex) then
                $prefix || "^extension.valuePeriod.end = " || '"' || adjust-dateTime-to-timezone(xs:dateTime($expirationDate)) || '"' else "")
        ) else $fsh
};

(:~ Append meta publishingAuthority and contact and copyright

    @author Kai Heitmann
    @since 2025
:)
declare %private function utilfsh:addFSHpublishingAuthorityContactCopyright(
    $fsh as array(*),
    $prefix as xs:string,
    $publishingAuthority as element(publishingAuthority)*,
    $copyright as element(copyright)*
) as array(*) {
   
    (: publishingAuthority: FHIR publisher is only a string, catenate all :)
    let $fsh        := if ($publishingAuthority) then
        array:append($fsh,  $prefix || "^publisher = " || '"' || string-join($publishingAuthority/@name, ", ") || '"') else $fsh
        
    (: make use of possibly more information in publishingAuthority with addrLines etc :)
    let $crstring   :=
        for $publs in $publishingAuthority[@name]
        return (
            $prefix || "^contact[+].name = " || '"' || $publs/@name || '"',
            for $addrLine in $publs/*:addrLine
            let $system := if ($addrLine/@type = ('phone', 'email', 'fax', 'uri')) then $addrLine/@type else 'other'
            let $system := if ($system = 'uri') then 'url' else $system  (: correction for ART-DECOR type 'uri' -> 'url' :)
            return (
                $prefix || "^contact[=].telecom[+].system = #" || $system,
                $prefix || "^contact[=].telecom[=].value  = " || '"' || $addrLine || '"'
            )
        )
    let $fsh := if (not(empty($crstring))) then array:append($fsh, concat($utilfsh:CR, string-join($crstring, $utilfsh:CR), $utilfsh:CR)) else $fsh
    
    (: copyright in FHIR is only markdown, catenate all texts :)
    let $fsh        := if ($copyright) then array:append($fsh,  $prefix || "^copyright = " || '"' || string-join($copyright/text(), ", ") || '"') else $fsh
    
    return $fsh
};

declare %private function utilfsh:addPurpose(
    $fsh as array(*),
    $prefix as xs:string,
    $in as element(purpose)*,
    $language as xs:string?
)  as array(*) {
    let $default := ($in[@language = $language], $in)[1]
    return
        if ($default) then (
            array:append($fsh, $prefix || "^purpose = " || '"' || $default || '"'),
            for $n in $in[@language][not(@language = $default/@language)]
            return utilfsh:addMultilingual($fsh, $prefix, $in[@language][not(@language = $default/@language)])
        ) else $fsh
};

declare %private function utilfsh:addMultilingual(
    $fsh as array(*),
    $prefix as xs:string,
    $mlelm as node()*
) as array(*) {
    let $result := 
        for $n in $mlelm
        return
                $prefix || "^extension.url = " || '"http://hl7.org/fhir/StructureDefinition/translation"' || $utilfsh:CR ||
                "  " || $prefix || "^extension.url = " || '"lang"' || $utilfsh:CR ||
                "  " || $prefix || "^extension.valueCode = " || '"' || $n/@language || '"' || $utilfsh:CR ||
                "  " || $prefix || "^extension.url = " || '"content"' || $utilfsh:CR ||
                "  " || $prefix || "^extension.valueMarkdown = " || '"' || markdown:html2markdown(utillib:parseNode($n)/node()) || '"'
     return
        if (count($mlelm) > 0) then array:append($fsh, string-join($result, $utilfsh:CR))
        else $fsh
};
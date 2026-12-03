xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)

module namespace ruleslib               = "http://art-decor.org/ns/api/rules";

import module namespace utillib         = "http://art-decor.org/ns/api/util" at "util-lib.xqm";
import module namespace setlib          = "http://art-decor.org/ns/api/settings" at "settings-lib.xqm";

import module namespace errors          = "http://e-editiones.org/roaster/errors";

declare %private variable $ruleslib:ADDRLINE-TYPE                   := utillib:getDecorTypes()/AddressLineType;
declare %private variable $ruleslib:CONCEPT-TYPE                    := utillib:getDecorTypes()/DataSetConceptType;
declare %private variable $ruleslib:VALUEDOMAIN-TYPE                := utillib:getDecorTypes()/DataSetValueType;
declare %private variable $ruleslib:EXAMPLE-TYPE                    := utillib:getDecorTypes()/ExampleType;
declare %private variable $ruleslib:CONFORMANCE-TYPE                := utillib:getDecorTypes()/ConformanceType;
declare %private variable $ruleslib:RELATIONSHIP-TYPE               := utillib:getDecorTypes()/RelationshipTypes;
declare %private variable $ruleslib:VALUEDOMAIN-PROPS               := utillib:getDecorTypes()/DataSetValueProperty/attribute;
declare %private variable $ruleslib:TRANSACTION-TYPE                := utillib:getDecorTypes()/TransactionType;
declare %private variable $ruleslib:STATUSCODES-ACTIVE              := ('final', 'draft', 'new');
declare %private variable $ruleslib:CODINGSTRENGTH-TYPE             := utillib:getDecorTypes()/CodingStrengthType;
declare %private variable $ruleslib:ADDITIONALCODINGSTRENGTH-TYPE   := utillib:getDecorTypes()/AdditionalCodingStrengthType;
declare %private variable $ruleslib:EQUIVALENCY-TYPE                := utillib:getDecorTypes()/EquivalencyType;
declare %private variable $ruleslib:QUE-5-TYPES                     := ('choice', 'open-choice');
declare %private variable $ruleslib:QUE-10-TYPES                    := ('boolean', 'decimal', 'integer', 'string' , 'text', 'url', 'open-choice');

(:~ Source https://hl7.org/fhir/R4/questionnaire.html and QuestionnaireTypeOfItemType in DECOR-datatypes.xsd :)
declare %private variable $ruleslib:QUE-VALUETYPE-MAP       := 
        map:merge((
            map:entry('valueBoolean',        'boolean'),
            map:entry('valueDecimal',        'decimal'),
            map:entry('valueInteger',        'integer'),
            map:entry('valueDate',           'date'),
            map:entry('valueDateTime',       'dateTime'),
            map:entry('valueTime',           'time'),
            map:entry('valueString',         ('text', 'string', 'open-choice')),
            map:entry('valueUri',            'url'),
            map:entry('valueCoding',         ('choice', 'open-choice')),
            map:entry('valueQuantity',       'quantity')
        ));

(: first we decide how to start the error message :)
declare %private function ruleslib:getErrorString($elmnt as element(), $operation as xs:string, $path as xs:string?) as xs:string {

    if ($path)
        then 'Parameter ' || $operation || ' not allowed for ''' || $path || ''':' 
        else 'Cannot '|| $operation || ' '''|| name($elmnt) ||''':'};

(: ==================================== GENERAL RULES ================================================:)

(: rule - every create or update of a DECOR Artefact has to be schema compiant :)
declare function ruleslib:checkDecorSchema($preparedData as item(), $operation as xs:string) {

    let $artefact           := name($preparedData)
    let $error              := 'Cannot '|| $operation || ' ' || $artefact || ': the ' || $artefact || ' is not schema compliant against ' || substring-after(util:collection-name($setlib:docDecorSchema), 'db/apps') || '/' || util:document-name($setlib:docDecorSchema) || ' on this server.'
    
    let $check              := validation:jaxv-report($preparedData, $setlib:docDecorSchema)
    
    return
        if ($check/status='invalid') then
            error($errors:BAD_REQUEST, $error || ' === SEE REPORT === ' || serialize($check))
        else ()
};

(: rule - every create or update or patch of a publishing authority has to be checked on
        * cannot be marked inherited for update 
        * id has to be an OID
        * name cannot be empty
        * address line types has to be supported
:)
declare function ruleslib:checkPublishingAuthority($publishingAuthority as element(publishingAuthority), $operation as xs:string, $path as xs:string?) as xs:string* {
    
    let $check              := () 
    
    (: cannot be marked inherited for update :)
    let $error              := $check || ' Contents SHALL NOT be marked ''inherited''.' 
    let $check              := if ($publishingAuthority[@inherited]) then $error else $check    
    
    (: id has to be an OID :)
    let $error              := $check || ' PublishingAuthority.id SHALL be an OID, found ' || string-join($publishingAuthority/@id, ', ')
    let $check              := if ($publishingAuthority[@id]) then if ($publishingAuthority[utillib:isOid(@id)]) then $check else $error else $check
    
    (: name cannot be empty :)
    let $error              := $check || ' PublishingAuthority.name SHALL be a non empty string.'
    let $check              := if ($publishingAuthority[@name[not(. = '')]]) then $check else $error

    (: address line types has to be supported :)
    let $unsupportedtypes   := $publishingAuthority/addrLine/@type[not(. = $ruleslib:ADDRLINE-TYPE/enumeration/@value)]
    let $error              := $check || ' Publishing authority has unsupported addrLine.type value(s) ' || string-join($unsupportedtypes, ', ') || '. SHALL be one of: ' || string-join($ruleslib:ADDRLINE-TYPE/enumeration/@value, ', ')
    let $check              := if ($unsupportedtypes) then $error else $check
    
    return if ($check) then ruleslib:getErrorString($publishingAuthority, $operation, $path) || $check  else ()  
};

(: rule - every create or update or patch of a BusinessNameWithLanguage type element has to be checked on
        * cannot be marked inherited for update 
        * element must have flat text contents
        * language is has regEx [a-z]{2}-[A-Z]{2}
:)
declare function ruleslib:checkBusinessNameWithLanguage($elmnt as element()*, $operation as xs:string, $path as xs:string?) as xs:string* {

    let $elmname            := name($elmnt)
    let $check              := ()
     
    (: cannot be marked inherited for update :)
    let $error              := $check || ' Contents SHALL NOT be marked ''inherited''.' 
    let $check              := if ($elmnt[@inherited]) then $error else $check    
    
    (: element has contents :)
    let $error              := $check || ' A ''' || $elmname || ''' SHALL have contents.'
    let $check              := if ($operation = 'remove' or $elmnt[.//text()[not(normalize-space() = '')]]) then $check else $error
    
    (: element does not have markup :)
    let $error              := $check || ' A ''' || $elmname || ''' SHALL be flat text.'
    let $check              := if ($operation = 'remove' or $elmnt[empty(*)]) then $check else $error
    
    (: language is has regEx [a-z]{2}-[A-Z]{2} :)
    let $error              := $check || ' A ''' || $elmname || ''' SHALL have a language with pattern ll-CC.'
    let $check              := if ($elmnt[matches(@language, '[a-z]{2}-[A-Z]{2}')]) then $check else $error
    
    return if ($check) then ruleslib:getErrorString($elmnt, $operation, $path) || $check  else ()  
};

(: rule - every create or update or patch of a FreeFormMarkupWithLanguage type element has to be checked on
        * cannot be marked inherited for update 
        * element must have contents
        * language is has regEx [a-z]{2}-[A-Z]{2}
:)
declare function ruleslib:checkFreeFormMarkupWithLanguage($elmnts as element()*, $operation as xs:string, $path as xs:string?) as xs:string* {

    for $elm in $elmnts
    return (
        let $elmname            := name($elm)
        let $check              := ()
         
        (: cannot be marked inherited for update :)
        let $error              := $check || ' Contents SHALL NOT be marked ''inherited''.' 
        let $check              := if ($elm[@inherited]) then $error else $check
        
        (: element has contents :)
        let $error              := $check || ' A ''' || $elmname || ''' SHALL have contents.'
        let $check              := if ($operation = 'remove' or $elmname = 'localname' or $elm[.//text()[not(normalize-space() = '')]]) then $check else $error
        
        (: language is has regEx [a-z]{2}-[A-Z]{2} :)
        let $error              := $check || ' A ''' || $elmname || ''' SHALL have a language with pattern ll-CC.'
        let $check              := if ($elm[matches(@language, '[a-z]{2}-[A-Z]{2}')]) then $check else $error
        
        return if ($check) then ruleslib:getErrorString($elm, $operation, $path) || $check  else ()  
    )
};

(: rule - every create or update or patch of a ValueCodingType type element shall be code without whitespace, a codeSystem as valid OID, and optionally a canonicalUri as URI :)
declare function ruleslib:checkValueCodingType($elmnt as element(), $operation as xs:string, $path as xs:string?) as xs:string* {

    let $error              := ' Input SHALL have code without whitespace, a codeSystem as valid OID, and optionally a canonicalUri as URI. Found: ' || string-join(for $att in $elmnt/@* return name($att) || ': "' || $att || '" ', ' ')
    
    return 
        if ($elmnt[@code[matches(., '^\S+$')]][utillib:isOid(@codeSystem)][empty(@canonicalUri) or @canonicalUri castable as xs:anyURI]) then () else ruleslib:getErrorString($elmnt, $operation, $path) || $error
    
};

(: rule - every create or update or patch of a dataset (concept) relationship has to be checked on
        * if dataset check reference
        * relationship type has to be supported 
        * ref has to be an OID
        * flexibility has to be omitted, yyyy-MM-DDThh:mm:ss or 'dynamic'
:)
declare function ruleslib:checkRelationship($relationship as element(relationship)*, $operation as xs:string, $path as xs:string?) as xs:string* { 
    ruleslib:checkRelationship($relationship, (), $operation, $path)
};

declare function ruleslib:checkRelationship($relationship as element(relationship)*, $dataset as element(dataset)?, $operation as xs:string, $path as xs:string?) as xs:string* {
    
    let $check              := () 
    
    (: relationship types has to be supported :)
    let $unsupportedtypes   := $relationship/@type[not(. = $ruleslib:RELATIONSHIP-TYPE/enumeration/@value)]
    let $error              := $check || ' Relationship.type has unsupported value ' || string-join($unsupportedtypes, ', ') || '. SHALL be one of: ' || string-join($ruleslib:RELATIONSHIP-TYPE/enumeration/@value, ', ')
    let $check              := if ($unsupportedtypes) then $error else $check

    (: ref has to be an OID :)
    let $error              := $check || ' Relationship.ref SHALL be an OID, found ' || string-join($relationship/@ref, ', ')
    let $check              := if ($relationship[@ref]) then if ($relationship[utillib:isOid(@ref)]) then $check else $error else $check
    
    (: flexibility has to be omitted, yyyy-MM-DDThh:mm:ss or 'dynamic' :)
    let $error              := $check || ' Relationship.flexibility SHALL  omitted, yyyy-MM-DDThh:mm:ss or ''dynamic'', found ' || string-join($relationship/@flexibility, ', ')
    let $check              := if ($relationship[empty(@flexibility) or @flexibility castable as xs:dateTime or @flexibility = 'dynamic']) then $check else $error

    let $check              :=
    if ($dataset) then (
        let $checkDataset   := ()
        let $checkDataset   :=
            for $node in $relationship[@ref[not(. = '')]]
            let $targets    := $setlib:colDecorData/decor//dataset[@id = $node/@ref]
            let $target     := if ($node/@flexibility castable as xs:dateTime) then $targets[@effectiveDate = $node/@flexibility][ancestor::datasets] else $targets[ancestor::datasets][@effectiveDate = max($targets[ancestor::datasets]/xs:dateTime(@effectiveDate))]
            let $error1     := $checkDataset || ' Relationship with ref ''' || $node/@ref || ''' flexibility ''' || $node/@flexibility || ''' on the dataset SHALL point to a different (version of the) dataset, i.e. SHALL NOT reference itself.'
            let $error2     := $checkDataset || ' Relationship with ref ''' || $node/@ref || ''' flexibility ''' || $node/@flexibility || ''' on the dataset SHALL point to a dataset.'
            return
                if ($dataset[@id = $target/@id][@effectiveDate = $target/@effectiveDate]) then $error1 
                else if ($target[name() = 'dataset']) then $checkDataset else $error2
        return $check || $checkDataset
    ) else $check

    return if ($check) then ruleslib:getErrorString($relationship, $operation, $path) || $check  else ()  
};

(: rule - every create or update or patch of a property has to be checked on
        * name cannot be empty
        * property datatypes has to be supported
:)
declare function ruleslib:checkProperty($property as element(property), $operation as xs:string, $path as xs:string?) as xs:string* {
    
    let $check              := () 
    
    (: name cannot be empty :)
    let $error              := $check || ' Property.name SHALL be a non empty string.'
    let $check              := if ($property[@name[not(. = '')]]) then $check else $error

    (: property datatypes has to be supported :)
    let $error              := $check || ' Property.datatype has unsupported value ' || string-join($property/@datatype, ', ') || '. SHALL be one of: ' || string-join($ruleslib:VALUEDOMAIN-TYPE/enumeration/@value, ', ')
    let $check              := if ($property[@datatype]) then if ($property[@datatype = $ruleslib:VALUEDOMAIN-TYPE/enumeration/@value]) then $check else $error else $check
    
    return if ($check) then ruleslib:getErrorString($property, $operation, $path) || $check  else ()  
};


(: ==================================== CONCEPTMAP RULES ============================================ :)

(: rule - check on conceptMap sourceScope or targetScope
        * source and target valueset can not have the same value
        * valueSet @ref should be an OID
        * valueSet is found in decor project
        * canonicalUri is empty or the same as valueSet canoncialUri 
:)
(: expect: element(sourceScope) or element(targetScope) :)
declare function ruleslib:checkConceptMapScope($elmnt as element(), $sourceOrTargetScope as element(), $decor as element(decor), $operation as xs:string, $path as xs:string?) as xs:string* {

    let $elmname            := name($elmnt)
    let $check              := ()

    (: source and target valueset can not have the same value :)
    let $error              := $check || ' SOURCESCOPE.ref and TARGETSCOPE.ref have the same value. Found: for both valueSets ''' || $elmnt/@ref || '''.' 
    let $check              := if ($elmnt/@ref eq $sourceOrTargetScope/@ref) then $error else $check

    let $check              :=
    
        (: valueSet @ref should be an OID :)
        if (not(utillib:isOid($elmnt/@ref))) then ' Input SHALL have ref as an OID on ' || $elmname || ' under value. Found: ''' || $elmnt/@ref || '''.'
        else (
            let $valueSet   := utillib:getValueSetById($elmnt/@ref, $elmnt/@flexibility, $decor, (), ())[1]
            return
                (: valueSet is found in decor project :)
                if (empty($valueSet)) then  $check || ' ' || upper-case($elmname) || '.ref ''' || $elmnt/@ref || ''' does not resolve to a value set.' else $check
            )
            
    return if ($check) then ruleslib:getErrorString($elmnt, $operation, $path) || $check else ()            
};

(: rule - check on conceptMap group
        * target and element are both there or the unmatched group has no target element and the element/target have no code attribute
        * source and target codesystem can not have the same value
        * for source and target codesystem: @ref should be an OID
        * for source and target codesystem: codeSystem is found as a sourceCodeSystem in scope valueset
        * for source and target codesystem: canonicalUri is empty or the same as codesystem canoncialUri 
:)
declare function ruleslib:checkConceptMapGroup($conceptMap as element(conceptMap), $decor as element(decor), $operation as xs:string, $path as xs:string?) as xs:string* {
    
    (: first check the DECOR.xsd and stop if not compliant :)
    let $check              := ruleslib:checkDecorSchema($conceptMap, $operation)

    let $check              :=
    for $group in $conceptMap/group 
        let $check          := ()
        let $elmname        := name($group)
        
        (: target and element are both there or the unmatched group has no target element and the element/target have no code attribute :) 
        let $error          := $check || ' Input SHALL have both ''target'' and ''element'' OR ''target'' and ''element/target/@code'' are both empty. Found: target ' || $group/target/@codeSystem || ' and element ' || $group/element/@code[@code][1]  
        let $check          := if (($group/target and $group/element) or (empty($group/target) and ($group/element[@code]))) then $check else $error
        
        (: source and target codesystem can not have the same value :)
        let $error          := $check || ' SOURCE.codeSystem and TARGET.codeSystem cannot have the same value. Found: for both codeSystems ''' || $group/source/@codeSystem || '''.' 
        let $check          := if ($group/source/@codeSystem eq $group/target/@codeSystem) then $error else $check
        
        (: check source and target codesystem :)
        let $check          := $check || ruleslib:checkConceptMapGroupCodeSystem($group/source, $conceptMap/sourceScope, $decor, $operation)
        let $check          := if ($group/target) then $check || ruleslib:checkConceptMapGroupCodeSystem($group/target, $conceptMap/targetScope, $decor, $operation) else ()
        
        return if ($check) then ruleslib:getErrorString($group, $operation, $path) || ' following errors occur on codeSystem ''' || $group/source/@codeSystem || ''':' || $check else ()
        
    return if (empty($check)) then () else string-join($check)
};

declare %private function ruleslib:checkConceptMapGroupCodeSystem($sourceOrTarget as element(), $scope as element(), $decor as element(), $operation as xs:string) as xs:string* {

    let $csid               := $sourceOrTarget/@codeSystem
    let $csed               := $sourceOrTarget/@codeSystemVersion
    let $check              :=
        if (utillib:isOid($csid)) then 
        (   
            let $codeSystem := utillib:getValueSet($decor/@prefix, (), (), $scope/@ref, $scope/@flexibility, false(), true())/sourceCodeSystem[@id = $csid]
            return    
                (: codeSystem is found as a sourceCodeSystem in scope valueset :)
                if (empty($codeSystem)) then ' ' || upper-case(name($sourceOrTarget)) || '.codeSystem ''' || $sourceOrTarget/@codeSystem || ''' does not resolve to a sourceCcodeSystem of valueSet ''' || $scope/@ref || '''.' else ()
        )
        
        else ' Input SHALL have ' || name($sourceOrTarget) || '.codeSystem as an OID on group under value. Found: ''' || $csid || '''.'
    
    return $check

};

(: the complete check of a conceptMap before creating or updating :)
declare function ruleslib:checkConceptMap($conceptMap as element(conceptMap), $decor as element(decor), $operation as xs:string) as xs:string* {

    (: first check the DECOR.xsd and stop if not compliant :)
    let $check              := ruleslib:checkDecorSchema($conceptMap, $operation)
    
    return
    for $node in $conceptMap/*
        return
            switch (name($node))
            case 'desc' 
            case 'purpose'
            case 'copyright' return ruleslib:checkFreeFormMarkupWithLanguage($node, $operation, ())
            case 'publishingAuthority' return ruleslib:checkPublishingAuthority($node, $operation, ())
            case 'jurisdiction' return ruleslib:checkValueCodingType($node, $operation, ())
            case 'sourceScope' return ruleslib:checkConceptMapScope($node, $conceptMap/targetScope, $decor, $operation, ())
            case 'targetScope' return ruleslib:checkConceptMapScope($node, $conceptMap/sourceScope, $decor, $operation, ())
            case 'group' return ruleslib:checkConceptMapGroup($conceptMap, $decor, $operation, ())
            default return () 

};

(: ==================================== VALUESET RULES ============================================ :)

(: check is before preparing items to conceptlist - for now only on put call :)
declare function ruleslib:checkValueSetItems($id as xs:string, $valueSet as element(valueSet), $operation as xs:string) {

    let $check                  := 
        if ($valueSet//exclude[@codeSystem][empty(@code)] | $valueSet//items[@is = 'exclude'][@codeSystem][empty(@code)]) then (
            error($errors:BAD_REQUEST, 'Value set with exclude on complete code system not supported. Exclude SHALL have both @code and @codeSystem')
        ) else ()
    
    let $css                    := $valueSet//(include | exclude |items[@is=('include', 'exclude')])[@codeSystem][empty(@code)]/@codeSystem
    let $check                  := 
        if (count($css) = count(distinct-values($css))) then () else (
             error($errors:BAD_REQUEST, 'Value set SHALL contain max 1 include per complete code system.')
        )
    
    let $css                    := $valueSet//(include | exclude |items[@is=('include', 'exclude')])/@ref
    let $check                  := 
        if (count($css) = count(distinct-values($css))) then () else (
            error($errors:BAD_REQUEST, 'Value set SHALL contain max 1 include/exclude per value set regardless of its version.')
        )
    let $check                  := 
        if ($css = $id) then 
            error($errors:BAD_REQUEST, 'Value set SHALL NOT contain itself as inclusion.')
        else ()
    
    return ()

};

(: ==================================== TEMPLATE RULES ============================================ :)

(: ==================================== CONCEPT RULES ============================================= :)

(: check is before preparing concept items or groups - for now only on put call :)
declare function ruleslib:checkConcept($concept as element(concept), $storedConcept as element(concept), $operation as xs:string) {

    let $projectPrefix          := $storedConcept/ancestor::decor/project/@prefix
    
    let $check                  :=
        $concept/descendant-or-self::concept[not(name | inherit | contains)] !
            error($errors:BAD_REQUEST, 'Concept and conceptList.concept SHALL have at least one name if it does not inherit or contains')
    
    let $check                  :=
        if ($concept//conceptList/concept[not(name)]) then
            error($errors:BAD_REQUEST, 'Concept ' || $concept/@id || ' conceptList.concept ' || string-join($concept//conceptList/concept[not(name)]/@id, ', ') || ' SHALL have at least one name if it does not inherit or contains')
        else ()       
    
    let $check                  :=
        if ($concept//conceptList/concept[inherit | contains]) then 
            error($errors:BAD_REQUEST, 'ConceptList.concept SHALL NOT have inherit or contains')
        else ()
    
    let $validTypes             := $ruleslib:CONCEPT-TYPE/enumeration/@value
    let $check                  :=
        $concept/descendant-or-self::concept[not(ancestor::conceptList | contains | inherit)][not(@type = $validTypes)] !
            error($errors:BAD_REQUEST, 'Concept ' || ./@id || ' type ' || ./@type || ' SHALL be one of ' || string-join($validTypes, ', '))
    
    let $check                  :=
        if ($concept[not(@type = 'item')] | $concept[@type = 'item'][inherit | contains | valueDomain]) then () else (
            error($errors:BAD_REQUEST, 'Concept ' || $concept/@id || 'type ' || $concept/@type || ' SHALL have an inherit, a contains or valueDomain.')
        )
    
    let $check                  := 
        if ($concept/inherit[not(@ref = $storedConcept/inherit/@ref)]) then
            if ($concept/inherit[utillib:isOid(@ref)][@effectiveDate castable as xs:dateTime]) then
                if (exists($setlib:colDecorData//concept[@id = $concept/inherit/@ref][@effectiveDate = $concept/inherit/@effectiveDate][ancestor::datasets])) then () else (
                    error($errors:BAD_REQUEST, 'Concept SHALL point to an existing concept. Found: ref=''' || $concept/inherit/@ref || ''' effectiveDate=''' || $concept/inherit/@effectiveDate || '''')
                )
            else (
                error($errors:BAD_REQUEST, 'Concept SHALL have both ref as oid and effectiveDate as dateTime. Found: ref=''' || $concept/inherit/@ref || ''' effectiveDate=''' || $concept/inherit/@effectiveDate || '''')
            )
        else ()
    (:let $check                  :=
        if ($concept/descendant-or-self::concept[inherit][* except (inherit | comment | concept)]) then
            error($errors:BAD_REQUEST, 'Concept and descendants SHALL NOT have inherit and an element other than ''comment'' or ''concept''')
        else ():)
        
    let $check                  := 
        if ($concept/contains[not(@ref = $storedConcept/contains/@ref)]) then
            if ($concept/contains[utillib:isOid(@ref)][@flexibility castable as xs:dateTime]) then
                if ($setlib:colDecorData//concept[@id = $concept/contains/@ref][@effectiveDate = $concept/contains/@flexibility][ancestor::datasets]) then () else (
                    error($errors:BAD_REQUEST, 'Concept contains SHALL point to an existing concept. Found: ref=''' || $concept/contains/@ref || ''' flexibility=''' || $concept/contains/@flexibility || '''')
                )
            else (
                error($errors:BAD_REQUEST, 'Concept contains SHALL have both ref as oid and flexibility as dateTime. Found: ref=''' || $concept/contains/@ref || ''' flexibility=''' || $concept/contains/@flexibility || '''')
            )
        else ()
    (:let $check                  :=
        if ($concept/descendant-or-self::concept[contains][* except (contains | comment)]) then
            error($errors:BAD_REQUEST, 'Concept and descendants SHALL NOT have contains and an element other than ''comment''')
        else ():)
    
    let $errorRelationship      := if ($concept/relationship) then ruleslib:checkRelationship($concept/relationship, 'update', ()) else ()
    let $check                  :=
        if ($errorRelationship) then 
            error($errors:BAD_REQUEST, string-join (($errorRelationship), ' '))
        else ()
    
    let $valueDomain            := $concept//valueDomain[not(ancestor::concept[1][inherit | contains])]
    let $errorValueDomain       := if ($valueDomain) then ruleslib:checkConceptValueDomain($valueDomain, $concept, 'update', ()) else ()
    let $check                  :=
        if ($errorValueDomain) then 
            error($errors:BAD_REQUEST, string-join (($errorValueDomain), ' '))
        else ()
    
    let $check                  :=
        for $clid in $storedConcept//valueDomain/conceptList[not(@id = $concept//valueDomain/conceptList/@id)]/@id
        let $referred           := $setlib:colDecorData//conceptList[@ref = $clid][ancestor::datasets][ancestor::decor[project[@prefix = $projectPrefix]]]
        return
            if ($referred) then
                error($errors:BAD_REQUEST, 'Concept ' || $concept/@id || 'uses a new valueDomain conceptList id ' || $clid ||' but this is still being referred to by ' || count($referred) || ' concepts. Referring concepts: ' || string-join($referred/concat('concept ', @id, ' / ', @effectiveDate), ', '))
            else ()
    
    let $check                  :=
        for $clid in $valueDomain/conceptList[not(@ref = $storedConcept//valueDomain/conceptList/@ref)]/@ref
        return
            if ($setlib:colDecorData//conceptList/concept[@id = $clid][ancestor::datasets][ancestor::decor[project[@prefix = $projectPrefix]]]) then () else (
                error($errors:BAD_REQUEST, 'Concept valueDomain conceptList with ref ' || $clid || ' SHALL refer to a conceptList in this project ' || $projectPrefix)
            )
    
    let $check                  := 
        for $clid in $valueDomain/conceptList[not(@id = $storedConcept//valueDomain/conceptList/@id)]/@id
        return
            if ($setlib:colDecorData//conceptList[@id = $clid][ancestor::datasets]) then
                error($errors:BAD_REQUEST, 'Concept ' || $concept/@id || ' valueDomain conceptList with new id ' || $clid ||' SHALL NOT already exist anywhere')
            else ()
    
    let $check                  := 
        for $clid in $valueDomain/conceptList/concept[not(@id = $storedConcept//valueDomain/conceptList/concept/@id)]/@id
        return
            if ($setlib:colDecorData//conceptList/concept[@id = $clid][ancestor::datasets]) then
                error($errors:BAD_REQUEST, 'Concept ' || $concept/@id || ' valueDomain conceptList concept with new id ' || $clid ||' SHALL NOT already exist anywhere')
            else ()
    
    return ()
};

declare function ruleslib:checkConceptValueDomain($valueDomain as element(valueDomain), $concept as element(concept), $operation as xs:string, $path as xs:string?) {

    let $check                  := () 
    
    (: valuedomain types has to be supported :)
    let $error                  := $check || ' Concept.valueDomain.type has unsupported value ' || string-join($valueDomain/@type, ', ') || '. SHALL be one of: ' || string-join($ruleslib:VALUEDOMAIN-TYPE/enumeration/@value, ', ')
    let $check                  := if ($valueDomain/@type = $ruleslib:VALUEDOMAIN-TYPE/enumeration/@value) then $check else $error

    (: valuedomain example types has to be supported :)
    let $error                  := $check || ' Concept.valueDomain.example.type has unsupported value ' || string-join($valueDomain/example[not(@type = $ruleslib:EXAMPLE-TYPE)]/@type, ' or ') || '. SHALL be one of: ' || string-join($ruleslib:EXAMPLE-TYPE/enumeration/@value, ', ')
    let $check                  := if (count($valueDomain/example/@type) = count($valueDomain/example[@type = $ruleslib:EXAMPLE-TYPE/enumeration/@value])) then $check else $error

    (: valuedomain properties to be supported :)
    let $error                  := $check || ' Concept.valueDomain.property SHALL NOT have unsupported values. Found: ' || string-join($valueDomain/property/@*[not(name() = $ruleslib:VALUEDOMAIN-PROPS/@name)]/name(), ', ')
    let $check                  := if ($valueDomain/property[@*[not(name() = $ruleslib:VALUEDOMAIN-PROPS/@name)]]) then $error else $check
    
    let $check                  := if ($valueDomain[@type = 'code']) then (
        (: coded valueDomain shall have a conceptList :)
        let $error              := $check || ' Coded valueDomain SHALL have a conceptList.'
        return if ($valueDomain[@type = 'code']/conceptList[@id | @ref]) then $check else if ($concept/@statusCode = 'new') then $check else $error
        ,
        (: if there are no conceptList/@ids assume fine, if they are the same as the current conceptList/@ids, assume fine, else check unique :)
        for $clid in $valueDomain/conceptList[not(@id = $concept/valueDomain/conceptList/@id)]/@id
        let $error              := $check || ' Concept valueDomain conceptList SHALL have a unique oid. Recommended pattern: [concept id].[concept effectiveDate as yyyyMMddhhmmss].0. Found: ' || $clid || '.'
        return if (utillib:isOid($clid) and empty($setlib:colDecorData//conceptList/concept[@id = $clid][ancestor::datasets])) then $check else $error
        ,
        (: if there are no conceptList/concept/@ids assume fine, if they are the same as the current conceptList/@ids, assume fine, else check unique :)
        for $clid in $valueDomain/conceptList/concept[not(@id = $concept/valueDomain/conceptList/concept/@id)]/@id
        let $error              := $check || ' Concept valueDomain conceptList concept SHALL have a unique oid. Recommended pattern: [concept id].[concept effectiveDate as yyyyMMddhhmmss].[n]. Found: ' || $clid || '.'
        return if (utillib:isOid($clid) and empty($setlib:colDecorData//@id[. = $clid] | $setlib:colDecorData//@codeSystem[. = $clid])) then $check else $error
    )
    else $check
    
    (: concept valueDomain shall not have more than 1 conceptList :)
    let $error                  := $check || ' Concept valueDomain SHALL NOT have more than 1 conceptList'
    let $check                  := if ($valueDomain[count(conceptList) le 1]) then $check else $error
    
    (: concept valueDomain shall have unique ids on all its concepts :)
    let $checkVal               := $valueDomain/conceptList/concept/@id
    let $error                  := $check || ' Concept valueDomain SHALL HAVE unique ids on all its concepts. Duplicate(s) found: ' || string-join(distinct-values($checkVal[count(index-of($checkVal, .)) gt 1]), ', ')
    let $check                  := if (count($checkVal) = count(distinct-values($checkVal))) then $check else $error

    return if ($check) then ruleslib:getErrorString($valueDomain, $operation, $path) || $check  else ()  
};

(: ================================ TRANSACTION CONCEPT RULES ====================================== :)

declare function ruleslib:checkTransactionConcept($concept as element(concept), $storedConcept as element(concept), $operation as xs:string) {
    
       
    let $check                  :=
        if ($concept//@conformance[not(. = ($ruleslib:CONFORMANCE-TYPE/enumeration/@value, 'M'))]) then
            error($errors:BAD_REQUEST, 'Concept conformance ' || string-join($concept//@conformance[not(. = $ruleslib:CONFORMANCE-TYPE/enumeration/@value)], ' and ') || ' SHALL be one of ' || string-join($ruleslib:CONFORMANCE-TYPE/enumeration/@value, ', '))
        else ()
    
    let $check                  :=
        switch ($concept/@conformance)
        case 'C' return (
            if ($concept[@minimumMultiplicity | @maximumMultiplicity | @isMandatory]) then
                error($errors:BAD_REQUEST, 'Concept SHALL NOT have conformance C(onditional) and specify generic minimumMultiplicity, maximumMultiplicity or isMandatory')
            else (),
            if ($concept[condition]) then () else (
                error($errors:BAD_REQUEST, 'Concept with conformance C(onditional) SHALL have condition elements specifying the conditions')
            ),
            if ($concept/condition[@conformance = 'C']) then
                error($errors:BAD_REQUEST, 'Concept condition SHALL NOT have conformance C(onditional)')
            else (),
            if ($concept/condition[not(desc)]) then
                error($errors:BAD_REQUEST, 'Concept condition SHALL have a description outlining the circumstances')
            else (),
            if ($concept/condition[not(count(desc) = count(distinct-values(desc/@language)))]) then
                error($errors:BAD_REQUEST, 'Concept condition descriptions SHALL each have a unique language')
            else ()
        )
        case 'NP' return (
            if ($concept[condition | @minimumMultiplicity[not(. = '0')] | @maximumMultiplicity[not(. = '0')] | @isMandatory[not(. = 'false')]]) then
                error($errors:BAD_REQUEST, 'Concept with conformance Not Present (NP) SHALL NOT have conditions or any of minimumMultiplicity | maximumMultiplicity | isMandatory')
            else ()
        )
        default return (
            if ($concept[condition]) then
                error($errors:BAD_REQUEST, 'Concept SHALL NOT have condition elements unless it has conformance C(onditional)')
            else ()
        )
    
    let $check                  :=
        if ($concept[count(context) = count(distinct-values(context/@language))]) then () else (
            error($errors:BAD_REQUEST, 'Concept contexts SHALL each have a unique language')
        )
    
    let $check                  :=
        if ($concept//@minimumMultiplicity[not(. castable as xs:integer or . = '?')]) then
            error($errors:BAD_REQUEST, 'Concept minimumMultiplicity SHALL be an integer. Found: ' || string-join($concept//@minimumMultiplicity[not(. castable as xs:integer or . = '?')], ' and '))
        else ()
    
    let $check                  :=
        if ($concept//@maximumMultiplicity[not(. castable as xs:integer or . = ('*', '?'))]) then
            error($errors:BAD_REQUEST, 'Concept maximumMultiplicity SHALL be an integer or '*'. Found: ' || string-join($concept//@maximumMultiplicity[not(. castable as xs:integer or . = ('*', '?'))], ' and '))
        else ()
    
    let $minmax                 := $concept/descendant-or-self::*[@minimumMultiplicity castable as xs:integer][@maximumMultiplicity castable as xs:integer][xs:integer(@minimumMultiplicity) gt xs:integer(@maximumMultiplicity)]
    let $check                  :=
        if ($minmax) then
            error($errors:BAD_REQUEST, 'Concept minimumMultiplicity SHALL be &lt;= maximumMultiplicity. Found: ' || string-join($minmax/concat(@minimumMultiplicity, '..', @maximumMultiplicity), ' and '))
        else ()
    
    let $check                  := 
        for $man in $concept/descendant-or-self::*[@isMandatory = 'true'] | $concept/descendant-or-self::*[@conformance = 'M']
        return
            if ($man[condition] | $man[empty(@minimumMultiplicity)] | $man[@minimumMultiplicity = '0']) then
                error($errors:BAD_REQUEST, 'Concept that is mandatory SHALL NOT have conditions and SHALL have minimumMultiplicity != 0')
            else ()
    
    let $check                  := $concept/(terminologyAssociation | additionalAssociation | identifierAssociation) ! ruleslib:checkConceptAssociations(., $storedConcept, 'update')

    return ()
};

(: $data expected to be element(dataset) or element(representingTemplate) :)
declare function ruleslib:checkTransactionConcepts($data as element(), $transaction as element(transaction)*) {

    let $coconstraint           := $data//(concept | containedConcept/finalConcept | condition)[@minimumMultiplicity[not(matches(., '^(\?|0|([1-9]\d*))?$'))] | @maximumMultiplicity[not(matches(., '^(\?|\*|0|([1-9]\d*))?$'))]]
    let $message                := 'A concept or condition minimumMultiplicity SHALL be empty, ? or numeric, and maximumMultiplicity SHALL be empty, ?, * or numeric.'
    let $check                  := if ($coconstraint) then ruleslib:getConstrainedError($coconstraint, $message) else ()
    
    let $coconstraint           := $data//(concept | containedConcept/finalConcept | condition)[@minimumMultiplicity castable as xs:integer][@maximumMultiplicity castable as xs:integer][xs:integer(@minimumMultiplicity) gt xs:integer(@maximumMultiplicity)]
    let $message                := 'Concept minimumMultiplicity SHALL be &lt;= maximumMultiplicity.'
    let $check                  := if ($coconstraint) then ruleslib:getConstrainedError($coconstraint, $message) else ()
    
    let $coconstraint           := $data//(concept | containedConcept/finalConcept | condition)[@conformance[. = 'M'] | @isMandatory[. = 'true']][@minimumMultiplicity[. = '0'] | @maximumMultiplicity[. = '0'] | @conformance[not(. = ('', 'R', 'M'))]]
    let $message                := 'A mandatory concept or condition SHALL NOT have minimum or maximum cardinality 0 or conformance other than R(equired).'
    let $check                  := if ($coconstraint) then ruleslib:getConstrainedError($coconstraint, $message) else ()
        
    let $coconstraint           := $data//(concept | containedConcept/finalConcept | condition)[@conformance = 'NP'][@minimumMultiplicity[. != '0'] | @maximumMultiplicity[. != '0']]
    let $message                := 'A concept or condition with conformance N(ot)P(resent) SHALL NOT have minimum or maximum cardinality other than 0.'
    let $check                  := if ($coconstraint) then ruleslib:getConstrainedError($coconstraint, $message) else ()
            
    let $coconstraint           := $data//(concept | containedConcept/finalConcept)[@conformance = 'C'][empty(condition) and empty(enableWhen)]
    let $message                := 'A conditional concept SHALL have one or more conditions / enableWhen.'
    let $check                  := if ($coconstraint) then ruleslib:getConstrainedError($coconstraint, $message) else ()
        
    let $coconstraint           := $data//(concept | containedConcept/finalConcept)[not(@conformance = 'C')][condition]
    let $message                := 'A concept with conditions SHALL have conformance C.'
    let $check                  := if ($coconstraint) then ruleslib:getConstrainedError($coconstraint, $message) else ()
        
    let $coconstraint           := $data//condition[@conformance = 'C']
    let $message                := 'A concept condition SHALL NOT have conformance C.'
    let $check                  := if ($coconstraint) then ruleslib:getConstrainedError($coconstraint, $message) else ()
    
    let $coconstraint           := $data//concept/obligation/actor[not(@ref = $transaction/actors/actor/@id)]
    let $message                := 'A concept obligation SHALL be tied to an actor involved in this transaction.'
    let $check                  := if ($coconstraint) then ruleslib:getConstrainedError($coconstraint/ancestor::concept[1], $message) else ()
    
    let $check                  := $data//containedTransaction ! ruleslib:checkContainedTransaction(.)
    let $check                  := $data//(terminologyAssociation | additionalAssociation | identifierAssociation) ! ruleslib:checkConceptAssociations(., (./ancestor::containedConcept[1], ./ancestor::concept[1])[1], 'update')

    return ()   
};

declare %private function ruleslib:getConstrainedError($coconstraint as element()*, $message as xs:string) {
    
    error($errors:BAD_REQUEST, $message || ' Found: ' || string-join(
        for $c in $coconstraint
        let $concept := ($c/self::concept, $c/ancestor-or-self::containedConcept[1], $c/ancestor::concept[1])[1] 
        return
            '''' || $concept/name[1] || ''' id ''' || tokenize($concept/(@ref | @id), '\.')[last()] || ''' ' || string-join(
            (($c/@minimumMultiplicity[not(. = '')], '?')[1], '..', ($c/@maximumMultiplicity[not(. = '')], '?')[1], $c/@conformance), ''), ', '))
};

declare %private function ruleslib:checkContainedTransaction($containedTransaction as element(containedTransaction)) {

    let $trid                   := $containedTransaction/@ref
    let $tred                   := $containedTransaction/@flexibility
        
    (: source transaction should exist and is it still in some active state (final, draft, new) :)
    let $sourceTransaction      := utillib:getTransaction($trid, $tred)

    let $check                  := 
        if ($sourceTransaction) then () else (
            error($errors:BAD_REQUEST, 'Included transaction with id ''' || $trid || ''' and flexibility ''' || $tred || ''' is not found.')
        )
    
    let $check                  :=
        if ($sourceTransaction[@statusCode = $ruleslib:STATUSCODES-ACTIVE]) then () else (
            error($errors:BAD_REQUEST, 'Included transaction with id ''' || $trid || ''' and flexibility ''' || $tred || ''' must have one of the active status: ' || string-join($ruleslib:STATUSCODES-ACTIVE, ', '))
    )

    (: source dataset should exist :)
    let $sourceDataset          :=
        if ($sourceTransaction/representingTemplate/@sourceDataset) then utillib:getDataset($sourceTransaction/representingTemplate/@sourceDataset, $sourceTransaction/representingTemplate/@sourceDatasetFlexibility) else ()
    
    let $check                  :=
        if ($sourceDataset) then () else (
            error($errors:BAD_REQUEST, 'Included transaction with ref ''' || $trid || ''' and flexibility ''' || $tred || ''' is under a concept that we cannot find the dataset for.')
        )

    let $parentDataset          := $containedTransaction/parent::concept/parent::dataset
    let $parentDataset          := 
        if ($parentDataset) then $parentDataset else 
        if ($containedTransaction/parent::concept/parent::representingTemplate[@sourceDataset]) then
            utillib:getDataset($containedTransaction/parent::concept/parent::representingTemplate/@sourceDataset, $containedTransaction/parent::concept//parent::representingTemplate/@sourceDatasetFlexibility)
        else
        if ($containedTransaction/parent::containedConcept/parent::containedTransaction[@ref]) then (
            let $parentTransaction  := utillib:getTransaction($containedTransaction/parent::containedConcept/parent::containedTransaction/@ref, $containedTransaction/parent::containedConcept/parent::containedTransaction/@flexibility)
            return
                if ($parentTransaction/representingTemplate/@sourceDataset) then
                    utillib:getDataset($parentTransaction/representingTemplate/@sourceDataset, $parentTransaction/representingTemplate/@sourceDatasetFlexibility)
                else ()
        )
        else ()
    
    let $transactionConcept     := ($containedTransaction/parent::containedConcept, $containedTransaction/parent::concept)[1]
    let $datasetConcept         := 
        if ($transactionConcept[@flexibility | @effectiveDate]) then 
            $parentDataset//concept[@id = $transactionConcept/(@id | @ref)][@effectiveDate = $transactionConcept/(@flexibility | @effectiveDate)]
        else (
            $parentDataset//concept[@id = $transactionConcept/(@id | @ref)]
        )
        
    let $concept                := ($datasetConcept, $transactionConcept)[1]
    let $deid                   := $concept/(@id, @ref)
    let $deed                   := $concept/(@effectiveDate, @flexibility)
    
    (: source transaction is based on a contained concept :)
    let $check                  := if ($concept/contains) then () else (
        error($errors:BAD_REQUEST, 'Included transaction with id ''' || $trid || ''' and flexibility ''' || $tred || ''' can only be based on a contained concept. Concept with id ''' || $deid || ''' and effectiveDate ''' || $deed || ''' has no containment.')
    )
 
    (: concept that concept/contains points to, SHALL be part of the source transaction :)
    let $referredConcept        := $sourceTransaction/representingTemplate/concept[@ref = $concept/contains/@ref]
    let $check                  :=
        if ($referredConcept[empty(@flexibility)]) then ()
        else if ($referredConcept[@flexibility = $concept/contains/@flexibility]) then ()
        else if ($referredConcept) then
            error($errors:BAD_REQUEST, 'Included transaction with id ''' || $trid || ''' and flexibility ''' || $tred || ''' SHALL contain concept with id ''' || $concept/contains/@ref || ''' and effectiveDate ''' || $concept/contains/@flexibility || '''. A matching concept (by id) was found but with flexibility ''' || string-join($referredConcept/@flexibility, ', ') || '''.' )
        else (
            error($errors:BAD_REQUEST, 'Included transaction with id ''' || $trid || ''' and flexibility ''' || $tred || ''' SHALL contain concept with id ''' || $concept/contains/@ref || ''' and effectiveDate ''' || $concept/contains/@flexibility || '''.' )
        )
        
        return $containedTransaction/containedConcept ! ruleslib:checkContainedConcept($sourceTransaction, .)
};

declare %private function ruleslib:checkContainedConcept($transaction as element(transaction), $containedConcept as element(containedConcept)) {
    
    let $id                     := $containedConcept/@ref
    let $flexibility            := $containedConcept/@flexibility
    let $containedConceptName   := $containedConcept/name[1]
    
    let $finalConcept           := $containedConcept/finalConcept
    let $transactionId          := $transaction/@id
    let $transactionEd          := $transaction/@effectiveDate

    let $originalConcept        := $transaction//concept[@ref = $id]

    (: contained concept is a part of the target transaction :)
    let $check                  := if ($originalConcept) then () else (
        error($errors:BAD_REQUEST, 'Overriding concept ' || $containedConceptName || ' with id ''' || $id || ''' and flexibility ''' || $flexibility || ''' is not found in the referenced transaction with id ''' || $transactionId || ''' and effectiveDate ''' || $transactionEd || '''.')
    )
 
    (: override minimumMultiplicity shall be greater or equal then original minimumMultiplicity :)
    let $check                  := 
        if ($finalConcept/(@minimumMultiplicity, '0')[1] and ($finalConcept/@minimumMultiplicity lt $originalConcept/@minimumMultiplicity)) then (
            error($errors:BAD_REQUEST, 'Concept ' || $containedConceptName || ' with id ''' || $id || ''' and flexibility ''' || $flexibility || ''' override minimum cardinality ''' || $finalConcept/@minimumMultiplicity || ''' SHALL be greater or equal than original minimum cardinality ''' || $originalConcept/@minimumMultiplicity || '''.')
        ) else ()
    
    (:  override conformance is NP then original minimum and maximum multiplicity is 0 :)
    let $check                  := 
        if ($finalConcept/@conformance = 'NP' and $originalConcept[@minimumMultiplicity[. != '0'] | @maximumMultiplicity[. != '0']]) then (
            error($errors:BAD_REQUEST, 'Concept ' || $containedConceptName || ' with id ''' || $id || ''' and flexibility ''' || $flexibility || ''' override conformance ''NP'' SHALL NOT have minimum or maximum cardinality other than 0. Found original minimum ''' || $originalConcept/@minimumMultiplicity || ''' and maximum  ''' || $originalConcept/@maximumMultiplicity || '''.')
        ) else ()
    
    (: override maximumMultiplicity shall be less or equal then original maximumMultiplicity :)
    let $check                  := 
        if ($originalConcept/(@maximumMultiplicity, '*')[1] = '*' or not($finalConcept/@maximumMultiplicity)) then () else (
            if ($finalConcept/@maximumMultiplicity = '*' or ($finalConcept/@maximumMultiplicity gt $originalConcept/@maximumMultiplicity)) then (
                error($errors:BAD_REQUEST, 'Concept ' || $containedConceptName || ' with id ''' || $id || ''' and flexibility ''' || $flexibility || ''' override maximum cardinality ''' || $finalConcept/@maximumMultiplicity || ''' SHALL be less or equal than original maximum cardinality ''' || $originalConcept/(@maximumMultiplicity, '*')[1] || '''.')
            ) else ()   
        )
    (: override conformance is R or C or NP then original conformance is no M :)
    let $check                  :=
        if ($finalConcept/@conformance = ('R', 'C', 'NP') and $originalConcept/@conformance = 'M') then (
            error($errors:BAD_REQUEST, 'Concept ' || $containedConceptName || ' with id ''' || $id || ''' and flexibility ''' || $flexibility || ''' override conformance ''' || $finalConcept/@conformance || ''' is not compatible with original conformance ''M'' .')
        )
        else ()
    
    (: override conformance is R or C or NP then original conformance is no M :)
    let $check                  :=
        if ($finalConcept/@enableBehavior = 'any' and $originalConcept/@enableBehavior = 'all') then (
            error($errors:BAD_REQUEST, 'Concept ' || $containedConceptName || ' with id ''' || $id || ''' and flexibility ''' || $flexibility || ''' override enableBehavior ''any'' is not compatible with original enableBehavior ''all'' .')
        )
        else ()
    
    let $check                  :=
        for $obligation in $finalConcept/obligation
        return
            if ($obligation/actor[not(@ref = ($finalConcept/ancestor::transaction/actors/actor/@id, $transaction/actors/actor/@id))]) then
                error($errors:BAD_REQUEST, 'Concept ' || $containedConceptName || ' with id ''' || $id || ''' and flexibility ''' || $flexibility || ''' override obligation SHALL be tied to an actor involved in either the calling transaction or the original source transaction.')
            else ()

    let $check                  := if ($containedConcept/containedTransaction) then ruleslib:checkContainedTransaction($containedConcept/containedTransaction) else ()
    
    let $check                  :=
        for $cc in $containedConcept/containedConcept 
        return if ($cc/containedTransaction) then ruleslib:checkContainedTransaction($cc/containedTransaction) else ruleslib:checkContainedConcept($transaction, $cc)
    
    return ()
};

(: ================================ TRANSACTION RULES ====================================== :)

declare function ruleslib:checkTransaction($transaction as element(transaction), $decor as element(decor), $operation as xs:string) {

    let $check                  := 
        if (empty($transaction/@id) and empty($transaction/@type)) then () else if ($transaction[@type = $ruleslib:TRANSACTION-TYPE/enumeration/@value]) then () else (
            error($errors:BAD_REQUEST, 'Transaction ' || $transaction/@id || ' type ' || $transaction/@type || ' SHALL be one of ' || string-join($ruleslib:TRANSACTION-TYPE/enumeration/@value, ', '))
        )
            
    let $check                  := if ($transaction[@type = 'group']) then ruleslib:checkTransactionGroup($transaction, $operation) else ruleslib:checkTransactionItem($transaction, $decor, $operation)       
    
    return ()        
};

declare function ruleslib:checkTransactionGroup($transaction as element(transaction), $operation as xs:string) {
        
    let $check                  :=         
        if ($transaction[transaction]) then () else (
            error($errors:BAD_REQUEST, 'Transaction ' || $transaction/@id || ' type ' || $transaction/@type || ' SHALL contain one or more transactions.')
        )
    
    let $check                  := 
        if ($transaction/descendant::transaction[transaction] | $transaction/descendant::transaction[@type = 'group']) then
                error($errors:BAD_REQUEST, 'Transaction groups SHALL NOT be nested. There SHALL be only one level of nesting in the input')
        else ()

    let $check                  :=     
        if ($transaction[representingTemplate]) then 
            error($errors:BAD_REQUEST, 'Transaction ' || $transaction/@id || ' type ' || $transaction/@type || ' SHALL NOT contain representingTemplate.')
        else ()

    return ()
};

declare function ruleslib:checkTransactionItem($transaction as element(transaction), $decor as element(decor), $operation as xs:string) {

    let $dataset            := if ($transaction[count(representingTemplate) = 1]/representingTemplate/@sourceDataset)
        then utillib:getDataset($transaction/representingTemplate/@sourceDataset, $transaction/representingTemplate/@sourceDatasetFlexibility) else ()
    let $template           := if ($transaction[count(representingTemplate) = 1]/representingTemplate/@ref)
         then utillib:getTemplateById($transaction/representingTemplate/@ref, $transaction/representingTemplate/@flexibility, $decor, $decor/@versionDate, $decor/@language)[@id] else ()
    let $questionnaire      := if ($transaction[count(representingTemplate) = 1]/representingTemplate/@representingQuestionnaire)
         then utillib:getQuestionnaire($transaction/representingTemplate/@representingQuestionnaire, $transaction/representingTemplate/@representingQuestionnaireFlexibility, (), (), ())/descendant-or-self::questionnaire[@id] else ()
    
    let $check                  :=     
        if ($transaction[@type][transaction]) then 
            error($errors:BAD_REQUEST, 'Transaction ' || $transaction/@id || ' type ' || $transaction/@type || ' SHALL NOT contain transactions.')
        else ()
        
    let $check                  :=     
        if ($transaction[count(representingTemplate) gt 1]) then 
            error($errors:BAD_REQUEST, 'Transaction ' || $transaction/@id || ' type ' || $transaction/@type || ' SHALL NOT contain multiple representingTemplates.')
        else ()
        
    let $check                  :=     
        if ($transaction[count(representingTemplate/@sourceDataset) = 1]) then if ($dataset) then () else ( 
                error($errors:BAD_REQUEST, 'Transaction ' || $transaction/@id || ' type ' || $transaction/@type || ' SHALL refer to an existing dataset.')
            )
        else ()
        
    let $check                  :=     
        if ($transaction[count(representingTemplate/@ref) = 1]) then if ($template) then () else ( 
                error($errors:BAD_REQUEST, 'Transaction ' || $transaction/@id || ' type ' || $transaction/@type || ' SHALL refer to an existing template.')
            )
        else ()
        
    let $check                  :=     
        if ($transaction[count(representingTemplate/@representingQuestionnaire) = 1]) then if ($questionnaire) then () else ( 
                error($errors:BAD_REQUEST, 'Transaction ' || $transaction/@id || ' type ' || $transaction/@type || ' SHALL refer to an existing questionnaire.')
            )
        else ()

    return ()
};

(: ================================ QUESTIONNAIRE RULES ====================================== :)

(: for rules see https://hl7.org/fhir/R4/questionnaire.html#invs :)
declare function ruleslib:checkQuestionnaire($questionnaire as element(questionnaire), $operation as xs:string) {

    
    (: que-2 The link ids for groups and questions must be unique within the questionnaire 
        - see DECOR.xsd :)
    
    (: for all other que-xx rules: questionnaire.item rules :)
    let $check              := $questionnaire/item ! ruleslib:checkQuestionnaireItem(.)
    
    return ()
};

(: for rules see https://hl7.org/fhir/R4/questionnaire.html#invs :)
declare function ruleslib:checkQuestionnaireItem($item as element(item)) {
    
    (: que-1 Group items must have nested items, display items cannot have nested items 
        - (type='group' implies item.empty().not()) and (type.trace('type')='display' implies item.trace('item').empty()) :)
    let $que-1a                 := 'Rule id que-1 - Questionnaire.item linkId '''|| $item/@linkId || ''' of type ''group'' SHALL contain one ore more questionnaire items.'
    let $que-1b                 := 'Rule id que-1 - Questionnaire.item linkId '''|| $item/@linkId || ''' of type ''display'' SHALL NOT contain questionnaire items.'
    
    (: que-3 Display items cannot have a "code" asserted 
        -  type!='display' or code.empty() :)
    let $que-3                  := 'Rule id que-3 - Questionnaire.item linkId '''|| $item/@linkId || ''' of type ''display'' SHALL NOT have a ''code''.'

    (: que-6 Required and repeat aren't permitted for display items 
        -  type!='display' or (required.empty() and repeats.empty()) :)
    let $que-6                  := 'Rule id que-6 - Questionnaire.item linkId '''|| $item/@linkId || ''' of type ''display'' SHALL NOT have ''required'' and/or ''repeats'', found required ''' || $item/@required || ''' and repeats ''' || $item/@repeats || '''.'
    
    (: que-8 Initial values can't be specified for groups or display items 
        -  (type!='group' and type!='display') or initial.empty() :)
    let $que-8                  := 'Rule id que-8 - Questionnaire.item linkId '''|| $item/@linkId || ''' of type ''' || $item/@type || ''' SHALL NOT have ''initial'' values.'    
    
    (: que-9 Read-only can't be specified for "display" items 
        -  type!='display' or readOnly.empty() :)
    let $que-9                  := 'Rule id que-9 - Questionnaire.item linkId '''|| $item/@linkId || ''' of type ''display'' SHALL NOT have ''readOnly''.'    

    let $check                  :=
        switch ($item/@type)
        case 'group' return 
            if ($item[not(item)]) then error($errors:BAD_REQUEST, $que-1a)
            else if ($item[initial]) then error($errors:BAD_REQUEST, $que-8)
            else ()
        case 'display' return 
            if ($item[item]) then error($errors:BAD_REQUEST, $que-1b) 
            else if ($item[code]) then error($errors:BAD_REQUEST, $que-3)
            else if ($item[@required = true()], $item[@repeats = true()] ) then error($errors:BAD_REQUEST, $que-6)
            else if ($item[initial]) then error($errors:BAD_REQUEST, $que-8)
            else if ($item[(@readOnly = true())]) then error($errors:BAD_REQUEST, $que-9)
            else ()
        default return ()

    (: que-4 A question cannot have both answerOption and answerValueSet 
        -  answerOption.empty() or answerValueSet.empty() :)
    let $que-4                  := 'Rule id que-4 - Questionnaire.item linkId '''|| $item/@linkId || ''' SHALL NOT have both ''answerOption'' and ''answerValueSet''.'

    let $check                  := if ($item[answerOption][answerValueSet]) then error($errors:BAD_REQUEST, $que-4) else ()

    (: que-5 Only 'choice' and 'open-choice' items can have answerValueSet 
        -  (type ='choice' or type = 'open-choice' or type = 'decimal' or type = 'integer' or type = 'date' or type = 'dateTime' or type = 'time' or type = 'string' or type = 'quantity') or (answerValueSet.empty() and answerOption.empty()) :)
    let $que-5                  := 'Rule id que-5 - Questionnaire.item linkId '''|| $item/@linkId || ''' of type ''' || $item/@type || ''' SHALL NOT have an ''answerValueSet'' (only for ''choice'' and ''open-choice'' types).'

    let $check                  := if ($item[not(@type = $ruleslib:QUE-5-TYPES)][answerValueSet]) then error($errors:BAD_REQUEST, $que-5) else ()
    
    (: que-7 If the operator is 'exists', the value must be a boolean 
        - operator = 'exists' implies (answer is Boolean)  :)
    let $check                  := $item/enableWhen ! ruleslib:checkQuestionnaireEnableWhen($item, .)

    (: que-10 Maximum length can only be declared for simple question types 
        -  (type in ('boolean' | 'decimal' | 'integer' | 'string' | 'text' | 'url' | 'open-choice')) or maxLength.empty() :)
    let $que-10                 := 'Rule id que-10 - Questionnaire.item linkId '''|| $item/@linkId || ''' of type ''' || $item/@type || ''' SHALL NOT have a ''maxLength'' (only for simple question types).'

    let $check                  := if ($item[not(@type = $ruleslib:QUE-10-TYPES)][@maxLength]) then error($errors:BAD_REQUEST, $que-10) else ()

    (: que-11 If one or more answerOption is present, initial[x] must be missing 
        -  answerOption.empty() or initial.empty() :)
    let $que-11                 := 'Rule id que-11 - Questionnaire.item linkId '''|| $item/@linkId || ''' SHALL NOT have both ''answerOption'' and ''intitial''.'

    let $check                  := if ($item[answerOption][initial]) then error($errors:BAD_REQUEST, $que-11) else ()

    (: que-12 If there are more than one enableWhen, enableBehavior must be specified 
        -  enableWhen.count() > 2 implies enableBehavior.exists() :)
    let $que-12                 := 'Rule id que-12 - Questionnaire.item linkId '''|| $item/@linkId || ''' SHALL have ''enableBehavior'' if there are more than one ''enableWhen''.'
    
    let $check                  := 
        if (count($item/enableWhen) > 1) then 
            if ($item[@enableBehavior]) then () else error($errors:BAD_REQUEST, $que-12) 
        else ()

    (: que-13 Can only have multiple initial values for repeating items 
        -  repeats=true or initial.count() <= 1 :)
    let $que-13                 := 'Rule id que-13 - Questionnaire.item linkId: '''|| $item/@linkId || ''' SHALL NOT have more then one ''initial'' values if ''repeats'' is not true.' 

    let $check                  := 
        if ($item[not(@repeats = true())]) then 
            if (count($item/initial) > 1) then error($errors:BAD_REQUEST, $que-13) else ()
        else ()

    (: extra checks to be sure the item.type match with the answerOption and initial types:)
    let $check                  := $item/answerOption ! ruleslib:checkQuestionnaireAnswerOption($item, .)

    let $check                  := $item/initial ! ruleslib:checkQuestionnaireInitial($item, .)
    
    let $check                  := $item/item ! ruleslib:checkQuestionnaireItem(.)
    
    return ()
};

declare function ruleslib:checkQuestionnaireEnableWhen($item as element(item), $enableWhen as element(enableWhen)) {
    
    let $que-7a                 := 'Rule id que-7 - Questionnaire.item linkId '''|| $item/@linkId || ''': If in enableWhen question ''' || $enableWhen/@question || ''' the operator = ''exists'', the value must be a boolean.'
    let $que-7b                 := 'Rule id que-7 - Questionnaire.item linkId '''|| $item/@linkId || ''': If in enableWhen question ''' || $enableWhen/@question || ''' the operator != ''exists'', the value cannot be a boolean.'

    let $que-ad1                := 'Questionnaire.item linkId '''|| $item/@linkId || ''': The enableWhen question ''' || $enableWhen/@question || ''' SHOULD have a matching comparison value. Found: type ''' || name($enableWhen/*) || ''' with value ''' || ($enableWhen/*/@value | $enableWhen/answerCode/@code)[1] || '''.'

    let $que-ad2                := 'Questionnaire.item linkId '''|| $item/@linkId || ''': The enableWhen question ''' || $enableWhen/@question || ''' type ''' || name($enableWhen/*) || ''' is not supported.'

    let $check                  :=
        switch ($enableWhen/@operator)
        case 'exists' return 
            switch (name($enableWhen/*))
            case 'answerBoolean' return if ($enableWhen/answerBoolean/@value[not(. = '')] castable as xs:boolean) then () else error($errors:BAD_REQUEST, $que-7a)
            default return error($errors:BAD_REQUEST, $que-7a)  
        default return 
            switch (name($enableWhen/*))
            case 'answerBoolean' return error($errors:BAD_REQUEST, $que-7b)
            case 'answerDecimal' return if ($enableWhen/answerDecimal/@value[not(. = '')] castable as xs:decimal) then () else error($errors:BAD_REQUEST, $que-ad1)
            case 'answerInteger' return if ($enableWhen/answerInteger/@value[not(. = '')] castable as xs:integer) then () else error($errors:BAD_REQUEST, $que-ad1)
            case 'answerDate' return if ($enableWhen/answerDate/@value[not(. = '')] castable as xs:date) then () else error($errors:BAD_REQUEST, $que-ad1)
            case 'answerDateTime' return if ($enableWhen/answerDateTime/@value[not(. = '')] castable as xs:dateTime) then () else error($errors:BAD_REQUEST, $que-ad1)
            case 'answerTime' return if ($enableWhen/answerTime/@value[not(. = '')] castable as xs:time) then () else error($errors:BAD_REQUEST, $que-ad1)
            case 'answerString' return if ($enableWhen/answerString/@value[. = '']) then error($errors:BAD_REQUEST, $que-ad1) else ()
            case 'answerCoding' return if ($enableWhen/answerCoding/@code[. = '']) then error($errors:BAD_REQUEST, $que-ad1) else ()
            case 'answerQuantity' return if ($enableWhen/answerQuantity/@value[not(. = '')]castable as xs:decimal) then () else error($errors:BAD_REQUEST, $que-ad1)
            default return error($errors:BAD_REQUEST, $que-ad2)             
        
    return ()
};

declare function ruleslib:checkQuestionnaireAnswerOption($item as element(item), $answerOption as element(answerOption)) {

    let $que-ad1                := 'Questionnaire.item linkId '''|| $item/@linkId || ''': The answerOption type SHOULD have a matching comparison value. Found: type ''' || name($answerOption/*) || ''' with value ''' || ($answerOption/*/@value | $answerOption/*/@code)[1] || '''.'
    let $que-ad2                := 'Questionnaire.item linkId '''|| $item/@linkId || ''': The answerOption type ''' || name($answerOption/*) || ''' is not supported.'
    let $que-ad3                := 'Questionnaire.item linkId '''|| $item/@linkId || ''': The answerOption type ''' || name($answerOption/*) || ''' SHOULD match the item type ''' || $item/@type || '''. Supported types for ''' || name($answerOption/*) || ''' are ''' || string-join($ruleslib:QUE-VALUETYPE-MAP?(name($answerOption/*)), ', ') || '''.'
    
    let $check                  :=
        switch (name($answerOption/*))
        case 'valueInteger' return if ($answerOption/valueInteger/@value[not(. = '')] castable as xs:integer) then () else error($errors:BAD_REQUEST, $que-ad1)
        case 'valueDate' return if ($answerOption/valueDate/@value[not(. = '')] castable as xs:date) then () else error($errors:BAD_REQUEST, $que-ad1)
        case 'valueTime' return if ($answerOption/valueTime/@value[not(. = '')] castable as xs:time) then () else error($errors:BAD_REQUEST, $que-ad1)
        case 'valueString' return if ($answerOption/valueString/@value[. = '']) then error($errors:BAD_REQUEST, $que-ad1) else ()
        case 'valueCoding' return if ($answerOption/valueCoding/@code[. = '']) then error($errors:BAD_REQUEST, $que-ad1) else ()
        default return error($errors:BAD_REQUEST, $que-ad2)             
    
(:    let $check                  := 
        if ($ruleslib:QUE-VALUETYPE-MAP?(name($answerOption/*)) = $item/@type) then () else (
        error($errors:BAD_REQUEST, $que-ad3)
    ):)
    
    return ()
};

declare function ruleslib:checkQuestionnaireInitial($item as element(item), $initial as element(initial)) {

    let $que-ad1                := 'Questionnaire.item linkId '''|| $item/@linkId || ''': The initial type SHOULD have a matching comparison value. Found: type ''' || name($initial/*) || ''' with value ''' || ($initial/*/@value | $initial/*/@code)[1] || '''.'
    let $que-ad2                := 'Questionnaire.item linkId '''|| $item/@linkId || ''': The initial type ''' || name($initial/*) || ''' is not supported.'
    let $que-ad3                := 'Questionnaire.item linkId '''|| $item/@linkId || ''': The initial type ''' || name($initial/*) || ''' SHOULD match the item type ''' || $item/@type || '''. Supported types for ''' || name($initial/*) || ''' are ''' || string-join($ruleslib:QUE-VALUETYPE-MAP?(name($initial/*)), ', ') || '''.'
    
    let $check                  :=
        switch (name($initial/*))
        case 'valueBoolean' return if ($initial/valueBoolean/@value[not(. = '')] castable as xs:boolean) then () else error($errors:BAD_REQUEST, $que-ad1)
        case 'valueDecimal' return if ($initial/valueDecimal/@value[not(. = '')] castable as xs:decimal) then () else error($errors:BAD_REQUEST, $que-ad1)
        case 'valueInteger' return if ($initial/valueInteger/@value[not(. = '')] castable as xs:integer) then () else error($errors:BAD_REQUEST, $que-ad1)
        case 'valueDate' return if ($initial/valueDate/@value[not(. = '')] castable as xs:date) then () else error($errors:BAD_REQUEST, $que-ad1)
        case 'valueDateTime' return if ($initial/valueDateTime/@value[not(. = '')] castable as xs:dateTime) then () else error($errors:BAD_REQUEST, $que-ad1)
        case 'valueTime' return if ($initial/valueTime/@value[not(. = '')] castable as xs:time) then () else error($errors:BAD_REQUEST, $que-ad1)
        case 'valueString' return if ($initial/valueString/@value[. = '']) then error($errors:BAD_REQUEST, $que-ad1) else ()
        case 'valueUri' return if ($initial/valueUri/@value[not(. = '')] castable as xs:anyURI) then () else error($errors:BAD_REQUEST, $que-ad1)
        case 'valueCoding' return if ($initial/valueCoding/@code[. = '']) then error($errors:BAD_REQUEST, $que-ad1) else ()
        case 'valueQuantity' return if ($initial/valueQuantity/@value[not(. = '')] castable as xs:decimal) then () else error($errors:BAD_REQUEST, $que-ad1)
        default return error($errors:BAD_REQUEST, $que-ad2)             
    
    let $check                  := 
        if ($ruleslib:QUE-VALUETYPE-MAP?(name($initial/*)) = $item/@type) then () else (
        error($errors:BAD_REQUEST, $que-ad3)
    )
    
    return ()
};

declare function ruleslib:checkConceptAssociations($association as element(), $concept as element(), $operation as xs:string) {

    let $datasetConcept         := 
        if ($concept[@id]) then (utillib:getConcept($concept/@id, $concept/@effectiveDate)) 
        else if ($concept[@ref]) then (utillib:getConcept($concept/@ref, $concept/@flexibility[. castable as xs:dateTime])) else ()
    
    let $check                  :=
        if ($datasetConcept) then () 
        else (
            error($errors:BAD_REQUEST, 'Concept with id ' || $concept/(@id, @ref)[1] || ' and effectiveDate ' || $concept/(@effectiveDate, @flwxibility)[1] || ' does not exist')
        )

    return ruleslib:checkConceptAssociations($association, $concept, $datasetConcept, $operation, (), ())
};

(: conceptAssociations are checked in different contexts 
    1. in a dataset-, transaction- or contained concept from a patch conceptAssociation     - $concept is or from a dataset or from a transaction as a (transaction)concept or containedConcept  
                                                                                            - $association is one parameter with value element as an element of parameters 
    2. in a transaction- or contained concept from a put representingTemplate               - $concept is in a dataset structure as a (transaction)concept or containedConcept - ancestor is dataset with a transactionId
    3. in a transaction- or contained concept from a patch transaction                      - $concept is in a representingTemplate structure as a (transaction)concept or containedConcept - ancestor is representingTemplate
    4. in a transaction concept from a put transactionConcept                               - $concept is a (transaction)concept - ancestor is transaction

:)
declare function ruleslib:checkConceptAssociations($association as element(), $concept as element(), $datasetConcept as element(concept)?, $operation as xs:string, $path as xs:string?, $parameters as element(parameters)?) {

    let $id                     := $datasetConcept/@id
    let $effectiveDate          := $datasetConcept/@effectiveDate
    let $language               := ($concept/ancestor::decor/project/@defaultLanguage, $datasetConcept/ancestor::decor/project/@defaultLanguage)[1]
    
    let $originalConcept        := utillib:getOriginalForConcept($datasetConcept)
    let $originalConceptLists   := for $ref in $originalConcept/valueDomain/conceptList return utillib:getOriginalConceptList($ref)
    let $storedAssocs           := utillib:getConceptAssociations($datasetConcept, $originalConcept, false(), 'normal', false(), $language)/*
    
    (: There are three types of associations;
    1. DatasetConcepts. Expect concept/@id=@conceptId, optionally concept/@effectiveDate=@conceptFlexibility, @code+@codeSystem+@displayName + optionally @equivalence
    2. Concept value domain conceptlist. Expect concept/@id=@conceptId, No @conceptFlexibility, @ref + optionally @flexibility and/or @strength
    3. Concept value domain conceptlist concept. Expect concept/@id=@conceptId, No @conceptFlexibility, @code+@codeSystem+@displayName + optionally @equivalence
    :)
    
    let $elmName                := name($association)
    
    (: checks for all sort of associations and for all operations :)
    
    let $startError             := 'ConceptId ''' || $association/@conceptId || ''': ' || $elmName
    
    let $check                  := if ($association[@conceptId]) then () else $elmName || ' SHALL have a conceptId.'

    (: conceptId shall be to the target concept OR conceptList OR one of the concepts in such conceptList :)
    let $checkId                :=
        if ($operation = 'remove') then () else
        if ($association[@conceptId = $id]) then (
            if ($association[@conceptFlexibility = $effectiveDate]) then () 
            else $startError || ' to the concept itself SHALL have a matching effectiveDate ''' || $effectiveDate || '''. Found  conceptFlexibility ''' || $association/@conceptFlexibility || '''.'
            ,
            if ($association[@valueSet | @flexibility]) then 
                $startError || ' to the concept itself SHALL not bind to a value set. Found: ''' || string-join(($association/@valueSet, $association/@flexibility), ' - ') || '''.'
            else ()
        )
        else if ($association[@conceptId = $originalConceptLists/@id]) then (
            if ($association[@conceptFlexibility]) then 
                $startError || ' to a conceptList SHALL not have conceptFlexibility. Found: ''' || $association/@conceptFlexibility || '''.'
            else ()
            ,
            if ($association[@code | @codeSystem | @displayName]) then 
                $startError || ' to a conceptList SHALL not bind to a single code. Found: ''' || string-join(($association/@code, $association/@codeSystem, $association/@displayName), ' - ') || '''.'
            else ()
        )
        else if ($association[@conceptId = $originalConceptLists/concept/@id]) then (
            if ($association[@conceptFlexibility]) then 
                $startError || ' to a conceptList.concept SHALL not have conceptFlexibility. Found: ''' || $association/@conceptFlexibility || '''.'
            else ()
            ,
            if ($association[@valueSet | @flexibility]) then 
                $startError || ' to a conceptList.concept SHALL not bind to a value set. Found: ''' || string-join(($association/@valueSet, $association/@flexibility), ' - ') || '''.'
            else ()
        )
        else (
            $startError || ' SHALL be to the target concept (' || $id || '), or one of its conceptLists, or one of the concepts in such conceptList.'
        )
    
    (: checks on attributes @valueSet, @code or @ref 
        - either @valueSet, @code or @ref is a binding
        - @valueSet points to an existing valueSet
        - @code is always with @codeSystem and @displayName
        - @codeSystem and @ref are an oid
    :)
    let $checkBinding           :=
        switch ($operation)
        case 'remove' return ()
        default return
        if ($association[@valueSet]) then (
            if ($association[@code | @codeSystem | @displayName | @ref]) then
                $startError || ' with valueSet SHALL NOT have code or codeSystem or displayName or ref.'
            else ()
            ,
            let $valueSet                   := 
                if ($association[@valueSet]) then utillib:getValueSet((), (), (), $association/@valueSet, $association/@flexibility, false(), true()) else ()
            return
            if (empty($valueSet)) then 
                $startError || ' with valueSet SHALL point to an existing value set. Could not find: ''' || $association/@valueSet || '''.'
            else ()
        )
        else if ($association[@code]) then (
            if ($association[@valueSet | @flexibility | @ref]) then
                $startError || ' with a code SHALL NOT have valueSet or flexibility or ref.'
            else if ($association[@codeSystem][@displayName]) then () 
            else $startError || ' with a code SHALL have codeSystem and displayName.'
            ,
            if ($association[matches(@code, '^\S+')]) then () 
            else $startError || ' with a code SHALL NOT contain whitespace. Hint for SNOMED CT expressions: use concept ids only, e.g. 363679005:260686004=312250003,405813007=76752008.'
            ,
            if ($association[utillib:isOid(@codeSystem)]) then () 
            else $startError || ' codeSystem SHALL be a valid oid. Found: ''' || $association/@codeSystem || '''.'
        )
        else if ($association[@ref]) then (
            if ($association[@valueSet | @flexibility | @code | @codeSystem | @displayName]) then
                $startError || ' with a ref SHALL NOT have both valueSet or flexibility or code or codeSystem or displayName.'
            else ()
            ,
            if ($association[utillib:isOid(@ref)]) then () 
            else $startError || ' ref SHALL be a valid oid. Found: ''' || $association/@ref || '''.'
        )
        else if ($concept/ancestor::dataset[not(@transactionId)]) then $startError || ' SHALL have at least valueSet, code or ref.'
        (: unreachable else unless switch values are changes :)
        else ()     
            
    let $checkElmName           :=
        switch ($elmName) 
        case 'terminologyAssociation' return (
            if ($association[empty(@strength)]) then () 
            else if ($association[@strength = $ruleslib:CODINGSTRENGTH-TYPE/enumeration/@value]) then () 
            else $startError || ' strength ''' || $association/@strength || ''' not supported. Supported are: ''' || string-join($ruleslib:CODINGSTRENGTH-TYPE/enumeration/@value, ' ') || '''.'
            ,
            if ($association[empty(@equivalence)]) then () 
            else if ($association[@equivalence = $ruleslib:EQUIVALENCY-TYPE/enumeration/@value]) then () 
            else $startError || ' equivalence ''' || $association/@equivalence || ''' not supported. Supported are: ''' || string-join($ruleslib:EQUIVALENCY-TYPE/enumeration/@value, ' ') || '''.'
            ,
            if ($operation = 'remove' or $concept/ancestor::dataset[not(@transactionId)]) then () else (
                (: note this might not work for containedConcept yet ... for those we might want a transaction concept counter part :)
                let $matchAssocs            := $storedAssocs[self::terminologyAssociation][@valueSet = $association/@valueSet]
                return (
                    if ($matchAssocs) then
                        if ($matchAssocs[map:get($utillib:strengthOverrideMap, (@strength, 'required')[1]) = $association/(@strength, 'required')[1]]) then () 
                        else $startError || ' override strength ''' || $association/(@strength, 'required')[1] || ''' not supported for value set ''' || $association/@valueSet || ''' because it is lower than the dataset binding ''' || string-join($matchAssocs/(@strength, 'required')[1], ', ') || '''.' 
                    else (),
                    for $sa in $storedAssocs[(@strength, 'required')[1] = 'required']
                    return
                        if (($operation = 'remove' and $association[(@code | @valueSet) = $sa/(@code | @valueSet)][@conceptId = $sa/@conceptId]) or
                            ($operation = ('add', 'replace', 'update') and $association[empty(@code | @valueSet)][@conceptId = $sa/@conceptId])) then
                             $startError || ' override cannot remove a dataset association with binding strength ''required''.'
                        else ()
                )
            )
        )
        case 'additionalAssociation' return (      
            if ($operation = 'remove') then () else
            if ($association[empty(@valueSet)]) then
                $startError || ' SHALL be to a value set.'
            else ()
            ,
            if ($operation = 'remove') then () else
            if ($association[empty(@strength)]) then ()
            else if ($association[@strength = $ruleslib:ADDITIONALCODINGSTRENGTH-TYPE/enumeration/@value]) then () 
            else $startError || ' strength ''' || $association/@strength || '" not supported. Supported are: ''' || string-join($ruleslib:ADDITIONALCODINGSTRENGTH-TYPE/enumeration/@value, ' ') || '''.'
            ,
            if ($operation = 'remove') then () else
            if ($association[empty(@equivalence)]) then ()
            else if ($association[@equivalence = $ruleslib:EQUIVALENCY-TYPE/enumeration/@value]) then () 
            else $startError || ' equivalence ''' || $association/@equivalence || ''' not supported. Supported are: ''' || string-join($ruleslib:EQUIVALENCY-TYPE/enumeration/@value, ' ') || '''.'
            ,
            if ($operation = 'remove') then () else
            if ($association[empty(@key)]) then ()
            else if ($association[matches(@key, '^[A-Za-z0-9\-\.]{1,64}$')]) then ()
            else $startError || ' key ''' || $association/@key || ''' SHALL match FHIR ''id'' datatype (^[A-Za-z0-9\-\.]{1,64}$).'
            ,
            if ($operation = 'remove') then () else
            if ($association[empty(@any)]) then ()
            else if ($association[@any castable as xs:boolean]) then ()
            else $startError || ' value for any ''' || $association/@any || ''' SHALL be a boolean.'
            ,
            (: we 'could' check for add/replace within the same parameter set that would solve this situation, but decided not to, to avoid having to calculate removes against add/replace. 
               User needs two actions this way ... note that the reverse could also be true: removing all terminologyAssociations in the same action as adding an additionalAssociation. FIXME? :)
            if ($operation = 'remove') then () 
            else if ($storedAssocs[self::terminologyAssociation] | $parameters/parameter[@op = ('add', 'replace')]/value/terminologyAssociation[@code | @valueSet]) then () 
            else $startError || ' SHALL NOT be added while no terminology association exists.'
        )
        case 'identifierAssociation' return (   
            if ($originalConcept[valueDomain/@type = 'identifier']) then () 
            else $startError || ' SHALL be to a concept with valueDomain identifier. Found: ''' || string-join($originalConcept/valueDomain/@type, ', ') || '''.'
        )
        (: unreachable else unless switch values are changes :)
        default return ()            
        
    return if (empty($checkId) and empty($checkBinding) and empty($checkElmName)) then () else 
        ruleslib:getErrorString($association, $operation, $path) || ' ' || string-join (($checkId, $checkBinding, $checkElmName), ' ')
};
xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)

module namespace utilde                 = "http://art-decor.org/ns/api/util-concept";

import module namespace utillib         = "http://art-decor.org/ns/api/util" at "util-lib.xqm";
import module namespace setlib          = "http://art-decor.org/ns/api/settings" at "settings-lib.xqm";
import module namespace decorlib        = "http://art-decor.org/ns/api/decor" at "decor-lib.xqm";
import module namespace histlib         = "http://art-decor.org/ns/api/history" at "history-lib.xqm";
import module namespace ruleslib        = "http://art-decor.org/ns/api/rules" at "rules-lib.xqm";
import module namespace utiltcs         = "http://art-decor.org/ns/api/util-terminology-codesystem" at "util-terminology-codesystem-lib.xqm";
import module namespace utiluser        = "http://art-decor.org/ns/api/util-user" at "util-user-lib.xqm";

import module namespace errors          = "http://e-editiones.org/roaster/errors";
declare namespace http      = "http://expath.org/ns/http-client";

(:~ All functions support their own override, but this is the fallback for the maximum number of results returned on a search :)
declare %private variable $utilde:maxResults                      := 50;
declare %private variable $utilde:STATUSCODES-FINAL               := ('final', 'pending', 'rejected', 'cancelled', 'deprecated');
declare %private variable $utilde:STATUSCODES-SKIPS               := ('rejected', 'cancelled');
declare %private variable $utilde:CONCEPT-TYPE                    := utillib:getDecorTypes()/DataSetConceptType;
declare %private variable $utilde:VOCAB-TYPE                      := utillib:getDecorTypes()/VocabType;
declare %private variable $utilde:VALUEDOMAIN-TYPE                := utillib:getDecorTypes()/DataSetValueType;
declare %private variable $utilde:EXAMPLE-TYPE                    := utillib:getDecorTypes()/ExampleType;

declare %private variable $utilde:DEBUG                           := false();

(:~ Retrieves exact DECOR concept based on $id (oid) and optionally $effectiveDate (yyyy-mm-ddThh:mm:ss) denoting its version
    @param $id                          - required parameter denoting the id of the concept
    @param $effectiveDate               - required parameter denoting the effectiveDate of the concept. If not given assumes latest version for id
    @param $transactionId               - required parameter denoting the id of the transaction that the concept is in
    @param $transactionEffectiveDate    - optional parameter denoting the effectiveDate of the transaction. If not given assumes latest version for id
    @param $projectVersion              - optional parameter to select from a release. Expected format yyyy-mm-ddThh:mm:ss
    @param $projectLanguage             - optional parameter to select from a specific compiled language
    @param $treeonly                    - optional boolean parameter to get the tree structure only if true
    @param $fullTree                    - optional boolean parameter relevant if $treeonly = 'true' to include absent concepts
    @return as-is or as compiled as JSON
    @since 2020-05-03
:)
declare function utilde:getConceptTree($id as xs:string?, $effectiveDate as xs:string?, $transactionId as xs:string?, $transactionEffectiveDate as xs:string?, $fullTree as xs:boolean, $propertiesMap as map(*)?) as element(dataset)? {
    
    let $concept                := utillib:getConcept($id, $effectiveDate)
    
    let $check                  :=
        if ($concept) then () else (
            error($errors:BAD_REQUEST, 'Concept ''' || $id || ''' / ''' || $effectiveDate || ''' is not found.')
        )
    
    let $check                  :=    
        if (count($concept) gt 1) then (
            error($errors:SERVER_ERROR, 'Found multiple concepts for ''' || $id || ''' / ''' || $effectiveDate || '''. Expected 0..1. Alert your administrator as this should not be possible.')
        ) else ()    
    
    let $representingTemplate   := if ($transactionId) then utillib:getTransaction($transactionId, $transactionEffectiveDate)/representingTemplate else ()
    
    let $projectPrefix          := $concept/ancestor::decor/project/@prefix
    let $defaultLanguage        := $concept/ancestor::decor/project/@defaultLanguage
    let $projectLanguages       := $concept/ancestor::decor/project/name/@language
    
    let $conceptBasic           :=
        if ($concept) then 
            if ($representingTemplate) then utillib:transactionConceptBasics($concept, $representingTemplate, $fullTree, $defaultLanguage, $propertiesMap) else utillib:conceptBasics($concept, $propertiesMap)
        else ()
        
    return utilde:copy2concept($conceptBasic)    
};

declare %private function utilde:copy2concept($node as node()*) as node()* {
    for $e in $node
    return
        <concept>
        {
            $e/@*,
            $e/name,
            utilde:copy2concept($e/concept)
        }
        </concept>
};

(:~ Function for getting all details of a concept without its children if any. In the case of a concept that inherits/contains, 
    the whole concept is in fact readonly, and the only property that is actually of this concept, might be comment. To distinguish 
    between this concepts comments and those of the original, the original comments are added as "inheritedComment".
        
    Originally this code was part of package art in modules/get-decor-concept.xq
    @param $concept required. dataset or transaction concept
    @param $associationMode. required. Include associations or not
:)
declare function utilde:getConceptExpanded($id as xs:string, $effectiveDate as xs:string?, $transactionId as xs:string?, $transactionEd as xs:string?, $projectPrefixOrId as xs:string?, $projectVersion as xs:string?, $projectLanguage as xs:string?, $associationMode as xs:boolean, $path as xs:string?) as element(concept)? {
    
    (: FIRST GET ALL DATASET CONCEPT INFORMATION :)
    
    (: get and check the concept
        - as a dataset concept concept in dataset context (no transactionId), 
        - as a transaction concept in transaction (no path) and/or path (contained) context 
    :)
    let $transactionOrDatasetConcept    := utilde:getConceptInPath($id, $effectiveDate, $transactionId, $transactionEd, $projectPrefixOrId, $projectVersion, $projectLanguage, $path)
        
    let $projectVersion         := $transactionOrDatasetConcept/ancestor::decor/@versionDate
    let $language               := $transactionOrDatasetConcept/ancestor::decor/project/@defaultLanguage
    
    let $datasetConceptTransaction      := 
        if ($transactionOrDatasetConcept/ancestor::transaction) then 
            utillib:getConcept($transactionOrDatasetConcept/@ref, $transactionOrDatasetConcept/@flexibility, $projectVersion, $language)
        else ()
    
    (: if transaction and path  - get back to the original dataset concept asked for :)
    (: if transaction           - the dataset concept the transaction concept is based on :)
    (: if dataset               - the dataset concept not asked in a transaction context :)
    let $concept                := 
        if ($transactionOrDatasetConcept/ancestor::transaction) then
            if ($path) then utillib:getConcept($id, $effectiveDate, $projectVersion, ()) else $datasetConceptTransaction 
            else $transactionOrDatasetConcept
    
    let $check                  := if ($path) then utilde:checkConceptInPath($id, $effectiveDate, $concept, $path) else ()
    
    (: originalConcept might not be the one that 'our' concept refers to through contains, as that contained concept might be an inherit/contains of some other concept :)
    let $originalConcept        := utillib:getOriginalForConcept($concept)
    (:  usually you contain/inherit from the original, but if you contain/inherit from something that inherits, then these two will differ
        originalConcept has the type and the associations. The rest comes from the inheritConcept/containConcept :)
    let $inheritConcept         := if ($concept[inherit]) then utillib:getConcept($concept/inherit/@ref, $concept/inherit/@effectiveDate) else ()
    let $containConcept         := if ($concept[contains]) then utillib:getConcept($concept/contains/@ref, $concept/contains/@flexibility) else ()

    (: THEN GET ALL TRANSACTION CONCEPT INFORMATION INCLUDING CONTAINED TRANSACTION :)

    let $transaction            := if ($transactionId) then utillib:getTransaction($transactionId, $transactionEd, (), (), ()) else ()
    let $transactionConcept     := if ($transactionOrDatasetConcept/ancestor::transaction) then $transactionOrDatasetConcept else ()

    (: the concept can be retrieved in the context of a contained transaction - therefore the path is used getting the contained transaction from the top level concept
       path = toplevel containedConceptRef/../.. in the contained transaction :)
    let $containedTransaction   := ($transaction/representingTemplate/concept[@ref = tokenize($path, '/')[1]]/containedTransaction, $transactionConcept/containedTransaction)[1]

    let $overridingConcept      := $containedTransaction/containedConcept[@ref = $concept/contains/@ref]
    let $overridingConcept      := if ($overridingConcept[@flexibility]) then $overridingConcept[@flexibility = $concept/contains/@flexibility][1] else $overridingConcept[1]

    let $conceptId              := if ($path) then tokenize($path, '/')[1] else $id
    let $containedTransaction   := 
            if ($containedTransaction) then 
                let $cConcept   := utillib:getConcept($datasetConceptTransaction/contains/@ref, $datasetConceptTransaction/contains/@flexibility)
                return utillib:containedTransactionBasics($transaction/representingTemplate, $containedTransaction, $cConcept, $language, true(), $conceptId) 
            else ()
    
    let $containedConcept       := $containedTransaction/descendant-or-self::containedConcept[@path = $path]
    
    let $isConditional          := $transactionConcept/@conformance='C'
    let $conditions             := 
        if ($overridingConcept) then () else (
            if ($isConditional) then utillib:prepareConceptCondition($transactionConcept/condition, $language) else ()
         )
    let $enableWhen             := if (empty($overridingConcept) and ($isConditional or $transactionConcept/finalEnableBehavior)) then $transactionConcept/enableWhen else ()

    (: AT LAST WE GET ALL ADDITIONAL INFORMATION :)

    let $associations           :=
        if ($associationMode) then 
            if ($transactionConcept) then utillib:getConceptAssociations(($containedConcept, $transactionConcept)[1], $originalConcept, false(), 'all', true(), $language) 
            else if ($concept) then utillib:getConceptAssociations($concept, $originalConcept, false(), 'normal', true(), $language) 
            else ()
        else ()
    
    let $projectId              := $transactionOrDatasetConcept/ancestor::decor/project/@id
    let $communityInfo          := if ($projectId) then decorlib:getDecorCommunity((), $projectId, $projectVersion)//association[object[@ref = ($concept/@id, $originalConcept/@id)][@flexibility = ($concept/@effectiveDate, $originalConcept/@effectiveDate)]] else ()

    let $iddisplay              := utillib:getNameForOID($concept/@id, $language, $concept/ancestor::decor)

    (: RETURN THE EXPANDED CONCEPT WITH ALL GATHERED INFORMATION :)

    return
    if (empty($concept)) then () else
    if (empty($projectVersion)) then
        <concept>
        {
            $concept/@id,
            $concept/@effectiveDate,
            $concept/@statusCode,
            $originalConcept/@type,
            $concept/@expirationDate,
            $concept/@officialReleaseDate,
            $concept/@versionLabel,
            $concept/@canonicalUri,
            $concept/@lastModifiedDate,
            if (string-length($iddisplay) = 0) then () else attribute iddisplay {$iddisplay},
            if ($transactionConcept) then (
                 
                if ($containedConcept) then (
                    (: containedTransaction, targetConcept (in $path): target containedConcept in the containedTransaction :)
                    if ($containedConcept/containedTransaction) then (
                        $containedConcept/(@* except (@statusCode | @path | @type | @ref | @flexibility | @navkey | @isOverride)),
                        $containedConcept/containedTransaction
                    ) 
                    else (
                        $containedConcept/(@* except (@statusCode | @path | @type)),
                        $containedConcept/(* except (name | containedConcept | terminologyAssociation | additionalAssociation | identifierAssociation)
                        )
                    )
                ) 
                else if ($overridingConcept) then () else (
                    (: no override, no path: the transaction details as is :)
                    utillib:buildCardinalityAttributes($transactionConcept, $transactionConcept/@isMandatory)/@*,
                    $transactionConcept/obligation,
                    $transactionConcept/context,
                    (: element children, not concept &amp; history children, filtered for language :)
                    $conditions,
                    $enableWhen
                ),
                (: new in AD 3.10 :)
                if ($containedConcept) then () else $containedTransaction
            )
            else ()
            ,
            $associations/*[@conceptId = ($concept/@id | $concept/inherit/@ref | $concept/contains/@ref | $originalConcept/@id)],
            (: we return just a count of issues and leave it up to the calling party to get those if required :)
            <issueAssociation count="{count($setlib:colDecorData//issue/object[@id = $concept/@id][@effectiveDate = $concept/@effectiveDate])}"/>       
            ,
            if ($concept[inherit]) then utillib:conceptExpandedInherit($concept/inherit, $inheritConcept, $originalConcept) else ()
            ,
            if ($concept[contains]) then utilde:conceptExpandedContains($concept/contains, $containConcept, $originalConcept)
            else if ($inheritConcept[contains]) then utilde:conceptExpandedContains($inheritConcept/contains, $inheritConcept, utillib:getOriginalForConcept($inheritConcept)) else ()
            ,
            $originalConcept/name,
            $originalConcept/synonym,
            $originalConcept/desc,
            $originalConcept/source,
            $originalConcept/rationale
            ,
            if ($concept[inherit | contains]) then 
                for $comment in $originalConcept/comment
                return 
                    <inheritedComment>
                    {
                        $comment/@*, 
                        $comment/node()
                    }
                    </inheritedComment>
            else ()
            ,
            $concept/comment,
            for $ocp in $originalConcept/property
            return
                <property>
                {
                    $ocp/@*,
                    attribute { 'md5' } { utillib:getMD54nodeset($ocp) },
                    $ocp/node()
                }
                </property>
            ,
            for $relationship in $originalConcept/relationship
            let $referredConcept        := utillib:getConcept($relationship/@ref, $relationship/@flexibility)
            let $originalReferredConcept:= utillib:getOriginalForConcept($referredConcept)[1]
            return utilde:conceptExpandedRelationship($relationship, $referredConcept, $originalReferredConcept)
            ,
            (: add final inherit/contains in a potential chain of inheritance as relationship if it is not a direct original :)
            if ($originalConcept) then
                if ($concept[inherit]) then
                    if ($inheritConcept[@id = $originalConcept/@id][@effectiveDate= $originalConcept/@effectiveDate]) then () else (
                        utilde:conceptExpandedRelationship(<relationship type="SPEC" ref="{$originalConcept/@id}" flexibility="{$originalConcept/@effectiveDate}"/>, 
                            $originalConcept, $originalConcept)
                    )
                else
                if ($concept[contains]) then
                    if ($containConcept[@id = $originalConcept/@id][@effectiveDate= $originalConcept/@effectiveDate]) then () else (
                        utilde:conceptExpandedRelationship(<relationship type="SPEC" ref="{$originalConcept/@id}" flexibility="{$originalConcept/@effectiveDate}"/>, 
                            $originalConcept, $originalConcept)
                    )
                else ()
            else ()
            ,
            $originalConcept/operationalization,
            for $valueDomain in $originalConcept/valueDomain
            return
                <valueDomain>
                {
                    $valueDomain/@*,
                    for $conceptList in $valueDomain/conceptList 
                    let $originalConceptList := utillib:getOriginalConceptList($conceptList)
                    return
                        <conceptList>
                        {
                            (:note that this will retain conceptList[@ref] if applicable:)
                            $conceptList/(@* except @conceptId),
                            if ($conceptList[@ref] and $originalConceptList) then (
                                attribute prefix {$originalConceptList/ancestor::decor/project/@prefix},
                                attribute conceptId {$originalConceptList/ancestor::concept[1]/@id},
                                attribute conceptEffectiveDate {$originalConceptList/ancestor::concept[1]/@effectiveDate},
                                attribute datasetId {$originalConceptList/ancestor::dataset[1]/@id},
                                attribute datasetEffectiveDate {$originalConceptList/ancestor::dataset[1]/@effectiveDate}
                            )
                            else ()
                            ,
                            $associations/*[@conceptId = $conceptList/(@ref | @id)]
                            ,
                            for $conceptListNode in $originalConceptList/*
                            return
                                if ($conceptListNode/self::concept) then (
                                    <concept>
                                    {
                                        $conceptListNode/@*,
                                        $associations/*[@conceptId = $conceptListNode/@id],
                                        $conceptListNode/name,
                                        $conceptListNode/synonym,
                                        $conceptListNode/desc
                                    }
                                    </concept>
                                )
                                else $conceptListNode
                        }
                        </conceptList>
                    ,
                    $valueDomain/property[@*[string-length() gt 0]]
                    ,
                    for $ex in $valueDomain/example
                    return
                        <example type="{($ex/@type, 'neutral')[1]}">{$ex/@caption, $ex/node()}</example>
                }
                </valueDomain>
            ,
            utilde:conceptExpandedCommunity($communityInfo),
            $concept/history
        }
        </concept>
    
    else (
        (: already compiled, don't redo :)
        <concept>
        {
            $concept/@*, 
            $concept/node(),
            if ($concept/community) then () else utilde:conceptExpandedCommunity($communityInfo)
        }
        </concept>
    )
    
};

(:~ Retrieves DECOR dataset concept for publication based on $id (oid) and optionally $effectiveDate (yyyy-mm-ddThh:mm:ss) denoting its version
    @param $id                      - required parameter denoting the id of the concept
    @param $effectiveDate           - optional parameter denoting the effectiveDate of the concept. If not given assumes latest version for id
    @param $datasetOrtransactionId  - required parameter denoting the id of the dataset or transaction that the concept is in
    @param datasetOrtransactionE    - optional parameter denoting the effectiveDate of the dataset or transaction. If not given assumes latest version for id
    @param $projectVersion          - optional parameter to select from a release. Expected format yyyy-mm-ddThh:mm:ss
    @param $projectLanguage         - optional parameter to select from a specific compiled language
    @param $communityName           - optional space separated list of community names. If omitted all communities are given
@return as-is
    @since 2024-11-08
:)
declare function utilde:getConceptExtract($id as xs:string, $effectiveDate as xs:string?, $datasetOrTransactionId as xs:string?, $datasetOrTransactionEd as xs:string?, $projectIdOrPrefix as xs:string?, $projectVersion as xs:string?, $projectLanguage as xs:string?, $communityName as xs:string*, $mergeDatasetWithUsage as xs:boolean) as element()* {
    
    let $dataset                := 
        if ($datasetOrTransactionId) then 
            utillib:getDataset($datasetOrTransactionId, $datasetOrTransactionEd, $projectIdOrPrefix, $projectVersion, $projectLanguage) | 
            utillib:getTransaction($datasetOrTransactionId, $datasetOrTransactionEd, $projectIdOrPrefix, $projectVersion, $projectLanguage)
        else utillib:getConcept($id, $effectiveDate, $projectIdOrPrefix, $projectVersion, $projectLanguage)/ancestor::dataset
    
    return
        if (empty($dataset)) then () else 
            let $datasetExtract := 
                if ($datasetOrTransactionId) then 
                    utillib:getDatasetExtract($dataset, $datasetOrTransactionId, $datasetOrTransactionEd, $id, $effectiveDate, $projectVersion, $projectLanguage, $communityName, (), false())
                else (
                    utillib:getDatasetExtract($dataset, $id, $effectiveDate, $id, $effectiveDate, $projectVersion, $projectLanguage, $communityName, (), false())
                )
            
            return
                if ($mergeDatasetWithUsage) then (
                    let $latestVersion  := utillib:getDataset($dataset/@id, ())/@effectiveDate = $dataset/@effectiveDate
                    let $transactions   := $dataset/ancestor::decor//transaction[representingTemplate[@sourceDataset = $datasetExtract/@id][@sourceDatasetFlexibility = $datasetExtract/@effectiveDate]]
                    let $transactions   := 
                        if ($latestVersion) then 
                            $transactions | $dataset/ancestor::decor//transaction[representingTemplate[@sourceDataset = $datasetExtract/@id][not(@sourceDatasetFlexibility castable as xs:dateTime)]] 
                        else $transactions
                        
                    return
                        utillib:mergeDatasetWithUsage($datasetExtract, $transactions, $dataset/ancestor::decor/project/@prefix, true())
                ) else $datasetExtract    
};

(:~ Retrieves an existing dataset concept for edit. This means the user needs to be an editing author of the project, and setting a lock
    @param $datasetId               - required. dataset id to insert concept into.
    @param $datasetEffectiveDate    - required. dataset effectiveDate to insert concept into.
    @param $conceptBaseId           - optional. baseId to create the new concept id out of. Defaults to defaultBaseId for type DE if omitted
    @param $conceptType             - required. 'item' or 'group'
    @param $insertMode              - required. 'into' or 'preceding' or 'following'. For preceding and for following, $insertRef is required
    @param $insertRef               - optional. concept/@id reference for insert. Inserts as new concept in dataset if empty
    @param $insertFlexibility       - optional. concept/@effectiveDate reference for insert. Only relevant when two versions of the same concept are in the same dataset which is logically highly unlikely
:)
declare function utilde:getConceptForEdit($authmap as map(*), $id as xs:string, $effectiveDate as xs:string?, $targetId as xs:string?, $targetEffectiveDate as xs:string?, $targetType as xs:string?, $generateConceptListIds as xs:boolean?, $breaklock as xs:boolean?, $associationMode as xs:boolean?) {
    
    let $concept                := utillib:getConcept($id, $effectiveDate, (), ())
    let $decor                  := $concept/ancestor::decor
    let $projectPrefix          := $decor/project/@prefix
    
    let $check                  :=
        if ($concept) then () else (
            error($errors:BAD_REQUEST, 'Concept with id ' || $id || ' and effectiveDate ' || $effectiveDate || ', does not exist. Cannot edit non-existent concept.')
        )
    
    let $check                  :=    
        if (count($concept) gt 1) then (
            error($errors:SERVER_ERROR, 'Found multiple concepts for ''' || $id || ''' / ''' || $effectiveDate || '''. Expected 0..1. Alert your administrator as this should not be possible.')
        ) else ()
    
    let $lock                   := utilde:checkConceptAccess($authmap, $decor, $id, $effectiveDate, true(), $breaklock)
    
    let $check                  :=
        if ($concept/@statusCode = $utilde:STATUSCODES-FINAL) then
            error($errors:BAD_REQUEST, concat('Concept cannot be edited in status ', $concept/@statusCode, '. ', if ($concept/@statusCode = 'pending') then 'You should switch back to status draft to edit.' else ()))
        else ()
    
    let $targetConcept          := 
        switch ($targetType)
        case 'to-designcopy' return (
            if (empty($concept/contains/@ref)) then
                error($errors:BAD_REQUEST, 'Parameter targetType ''' || $targetType || ''' SHALL be used on a concept that has a containment. Otherwise we cannot convert anything.')
            else utillib:getConcept($concept/contains/@ref, $concept/contains/@flexibility, (), ())
        )
        case 'to-copy' return (
            if (empty($concept/inherit/@ref)) then
                error($errors:BAD_REQUEST, 'Parameter targetType ''' || $targetType || ''' SHALL be used on a concept that has an inherit/is a design copy. Otherwise we cannot convert anything.')    
            else utillib:getConcept($concept/inherit/@ref, $concept/inherit/@effectiveDate, (), ()) 
        )
        default return if (empty($targetId)) then () else utillib:getConcept($targetId, $targetEffectiveDate, (), ())

    let $check                  :=
        if ($targetConcept) then
            if ($targetConcept[@id = $concept/@id][@effectiveDate = $concept/@effectiveDate]) then
                error($errors:BAD_REQUEST, 'Concept SHALL NOT be the same as the target concept.')
            else ()
        else ()
   
        let $originalConcept        := if (empty($targetConcept)) then utillib:getOriginalForConcept($concept) else utillib:getOriginalForConcept($targetConcept)
    let $check                  :=
        if (empty($originalConcept)) then
                error($errors:BAD_REQUEST, 'Parameter targetType ''' || $targetType || ''' SHALL be used on a concept where the inheritance trail can be resolved to the original concept. Inheritance of concept with id ' || ($targetConcept/@id | $concept/@id )[1] || ' is not found.')
        else ()

    
    let $check                  :=
        switch ($targetType)
        (: new inherit :)
        case 'designcopy' return (
            if (empty($targetConcept)) then
                error($errors:BAD_REQUEST, 'Parameter targetType ''' || $targetType || ''' SHALL have a targetId/targetEffectiveDate to an existing concept. Otherwise we cannot know what to target.')
            else if ($concept/ancestor-or-self::concept[@id = $targetConcept/@id][@effectiveDate = $targetConcept/@effectiveDate]) then
                error($errors:BAD_REQUEST, 'Target concept for inherit id=''' || $targetConcept/@id || ''' effectiveDate=''' || $targetConcept/@effectiveDate || ''' SHALL NOT point to one of the parents of the source concept (circular reference).')
            else ()
        )
        (: new contains :)
        case 'containment' return (
            if (empty($targetConcept)) then
                error($errors:BAD_REQUEST, 'Parameter targetType ''' || $targetType || ''' SHALL have a targetId/targetEffectiveDate to an existing concept. Otherwise we cannot know what to target.')
            else ()
        )
        (: from contains to inherit :)
        case 'to-designcopy' return (
            if (empty($targetConcept)) then
                error($errors:BAD_REQUEST, 'Parameter targetType ''' || $targetType || ''' SHALL be used on a concept that has a containment we can find. Otherwise we cannot convert anything.')
            else ()
        )
        (: from inherit to relationship :)
        case 'to-copy' return (
            if (empty($targetConcept)) then
                error($errors:BAD_REQUEST, 'Parameter targetType ''' || $targetType || ''' SHALL be used on a concept that has an inherit/is a design copy we can find. Otherwise we cannot convert anything.')
            else ()
        )
        default return (
            if (empty($targetConcept)) then () else 
            if (empty($targetType)) then (
                error($errors:BAD_REQUEST, 'Parameter targetType SHALL NOT be empty when a target concept is requested. Expected one of "designcopy", "containment"')
            )
            else (
                error($errors:BAD_REQUEST, 'Parameter targetType ''' || $targetType || ''' is not supported. Expected one of "designcopy", "containment", "to-designcopy", or "to-copy"')
            )
        )

    let $userDisplayName        := utiluser:getUserDisplayName($authmap?name)
    
    let $language               := $decor/project/@defaultLanguage
    
    let $level                  := 0
    let $baseId                 := string-join(tokenize($concept/@id,'\.')[position()!=last()],'.') || '.'
    
    (:
    let $debug := if($utilde:DEBUG) then util:log('INFO', 'getConceptForEdit: update for type ' || $targetType) else ()
    let $debug := if($utilde:DEBUG) then util:log('INFO', 'getConceptForEdit: concept status ' || $concept/@statusCode) else ()
    let $debug := if($utilde:DEBUG) then util:log('INFO', 'getConceptForEdit: target status ' || $targetConcept/@statusCode) else ()
    :)
    
    (: delete our temp counters for concepts and conceptLists :)
    let $delete                 := update delete $concept/ancestor::datasets/@maxcounter
    let $delete                 := update delete $concept/ancestor::datasets/@maxcounter-cl

    (: 
        KH 20241009: handle concepts but skip cancelled or rejected = $utilde:STATUSCODES-SKIPS concepts
        Also utilds:createDataset en utilds:inheritConcept handles these skips for other calls
    :)
    let $response               := if ($targetConcept/@statusCode = $utilde:STATUSCODES-SKIPS) then () 
        else utilde:getConceptForEdit($authmap, $userDisplayName, $decor, $concept, $targetConcept, $originalConcept, $targetType, $generateConceptListIds, $level, $baseId, $projectPrefix, $language, $associationMode)
    
    (: delete our temp counters for concepts and conceptLists :)
    let $delete                 := update delete $concept/ancestor::datasets/@maxcounter
    let $delete                 := update delete $concept/ancestor::datasets/@maxcounter-cl
    
    let $update                 :=
        if ($targetConcept and $targetType = ('designcopy', 'containment', 'to-designcopy')) then (
            (: storing the result one more time ensures that the top level concept is written correctly too. 
                without this we will return more info than we have saved in the project. :)
            if ($response[concept]) then (
                (: first delete the stuff that was saved during utilde:getConceptForEdit() :)
                let $delete     := update delete $concept/concept[@statusCode = 'new'][inherit | contains]
                (: now resave using the intended structure but respect existing concepts from before the inherit. This way we can still cancel :)
                let $insert     := if ($concept[concept | history]) then update insert $response/concept preceding ($concept/concept | $concept/history)[1] else update insert $response/concept into $concept
                
                let $storedConcept  := utillib:getConcept($response/@id, $response/@effectiveDate)
                let $debug          := if($utilde:DEBUG) then util:log('INFO', 'getConceptForEdit: before cleanup ' || count($storedConcept) ) else ()
                let $cleanConcept   := utilde:cleanupAfterCopyForEdit($storedConcept)
                let $debug          := if($utilde:DEBUG) then util:log('INFO', 'getConceptForEdit: after cleanup ' || count($cleanConcept) ) else ()
                
                let $replace        := update replace $storedConcept with $cleanConcept
                 
                let $debug          := if($utilde:DEBUG) then util:log('INFO', 'getConceptForEdit: after update replace') else ()
                 
                return ()
            ) else ()
        ) else ()
            
    return $response
};
(:
    containment   - create new contains            - use associations from B (target)
    Input:  <concept id="A"> ??? </concept>
          + <target  id="B"> ??? </target>
    Output: <concept id="A"> <contains ref="B"/> </concept>
    
    designcopy    - create new inherit             - use associations from B (target)
    Input:  <concept id="A"> ??? </concept>
          + <target  id="B"> ??? </target>
    Output: <concept id="A"> <inherit ref="B"/> </concept>
    
    to-designcopy - convert contains to inherit    - use associations from A
    Input:  <concept id="A"> <contains ref="B"/> </concept>
          + <target  id="B"> ??? </target>
    Output: <concept id="A"> <inherit ref="B"/> </concept>
    
    to-copy       - convert inherit to new concept - use associations from A
    Input:  <concept id="A"> <inherit ref="B"/> </concept>
          + <target  id="B"> ??? </target>
    Output: <concept id="A"> ??? </concept>
    
    "default"     - leave concept as-is            - use associations from A
    Input:  <concept id="A"> ??? </concept>
          + <target  id="B"> ??? </target>
    Output: <concept id="A"> ??? </concept>
:)
declare %private function utilde:getConceptForEdit($authmap as map(*), $userDisplayName as xs:string, $decor as element(decor), $concept as element(concept), $targetConcept as element(concept)?, $originalConcept as element(concept)?, $targetType as xs:string?, $generateConceptListIds as xs:boolean?, $level as xs:integer, $baseId as xs:string, $projectPrefix as xs:string, $language as xs:string, $associationMode as xs:boolean?) as element(concept) {
    
    let $projectLanguages       := $decor/project/name/@language
    
    let $editMode               := if ($concept/@statusCode=('new','draft','pending')) then 'edit' else if ($concept/@statusCode='final') then 'move' else ()
    let $deInherit              := $targetType = 'to-copy'
    
    (:usually you inherit from the original, but if you inherit from something that inherits, then these two will differ
        originalConcept has the type and the associations. The rest comes from the inheritConcept
    :)
    let $inheritConcept         := if ($concept[inherit]) then utillib:getConcept($concept/inherit/@ref, $concept/inherit/@effectiveDate) else ()

    let $containConcept         := if ($concept[contains]) then utillib:getConcept($concept/contains/@ref, $concept/contains/@flexibility) else ()    
    
    let $copyFromConcept        := if ($targetConcept | $concept[inherit | contains]) then $originalConcept else $concept
    
    let $baseIdConceptList      := $concept/@id || '.' || replace($concept/@effectiveDate,'\D','') || '.'
    
    let $debug                  := if($utilde:DEBUG) then util:log('INFO', 'getConceptForEdit: orig ' || $originalConcept/@id || ' ' || $originalConcept/@statusCode) else ()

    let $associations           :=
        if ($associationMode or $targetType = ('containment','designcopy','to-designcopy','to-copy')) then 
            switch ($targetType)
            case 'containment' 
            case 'designcopy'
            case 'to-designcopy'  return utillib:getConceptAssociations($targetConcept, $originalConcept, false(), 'normal', true(), $language)
            default               return utillib:getConceptAssociations($concept, $originalConcept, false(), 'normal', true(), $language)
        else ()

    let $debug                  :=
        if ($utilde:DEBUG) then util:log('INFO', 'getConceptForEdit: to ... -> ' || $concept//@id || ' ' || $concept/@statusCode) else ()
    
    return
        <concept>
        {
            utilde:createConceptAttributesForEdit($concept, $originalConcept, $decor, $language)/@*,
            (:  When an item/group is new, we need a pseudo move so upon save we move to either the location it
                already is, or where the user moved it after creation with potential other new items trailing it.
            :)
            if ($concept/@statusCode='new') then <move move="true"/> else (),
            <edit mode="{$editMode}" deinherit="{$deInherit}"/>,
            decorlib:getLocks($authmap, $concept/@id, $concept/@effectiveDate, ()),
            if ($associations) then utilde:createConceptAssociationsForEdit($associations, $concept, $targetConcept, $targetType) else ()
            ,
            (: we return just a count of issues and leave it up to the calling party to get those if required :)
            <issueAssociation count="{count($setlib:colDecorData//issue/object[@id = $concept/@id][@effectiveDate = $concept/@effectiveDate])}"/>
            ,     
            utilde:createInheritContainsRelationshipForEdit($concept, $targetConcept, $targetType, $inheritConcept, $containConcept, $originalConcept, $language, $level)
            ,
            for $lang in distinct-values(($projectLanguages, $language, $copyFromConcept/name/@language)) return $copyFromConcept/name[@language=$lang][1],
            $copyFromConcept/synonym,
            for $lang in distinct-values(($projectLanguages, $language, $copyFromConcept/desc/@language)) return $copyFromConcept/desc[@language=$lang][1],
            for $lang in distinct-values(($projectLanguages, $language, $copyFromConcept/source/@language)) return $copyFromConcept/source[@language=$lang][1],
            for $lang in distinct-values(($projectLanguages, $language, $copyFromConcept/rationale/@language)) return $copyFromConcept/rationale[@language=$lang][1]
            ,
            if ($concept[inherit | contains]) then utilde:createInheritContainsCommentForEdit($originalConcept, $deInherit) else (),
            $concept/comment,           
            for $ocp in $copyFromConcept/property
            return
                <property>
                {
                    $ocp/@*,
                    attribute { 'md5' } { utillib:getMD54nodeset($ocp) },
                    $ocp/node()
                }
                </property>
            ,
            if ($concept[inherit | contains] and $targetType = 'to-copy') then (
                let $relationship       := <relationship type="SPEC" ref="{$concept/inherit/@ref | $concept/contains/@ref}" flexibility="{$concept/inherit/@effectiveDate | $concept/contains/@flexibility}"/>
                let $referredConcept    := $inheritConcept | $containConcept
                return utilde:expandedInheritContainsRelationship($relationship, $referredConcept, $originalConcept, $language)
            ) else ()
            ,
            for $relationship in $copyFromConcept/relationship
            let $referredConcept            := utillib:getConcept($relationship/@ref, $relationship/@flexibility)
            let $originalReferredConcept    := utillib:getOriginalForConcept($referredConcept)[1]
            return utilde:expandedInheritContainsRelationship($relationship, $referredConcept, $originalReferredConcept, $language)
            ,
            for $lang in distinct-values(($projectLanguages, $language, $copyFromConcept/operationalization/@language)) return $copyFromConcept/operationalization[@language=$lang][1]
            ,
            if ((not($concept[inherit | contains]) or $deInherit) and $copyFromConcept[@type='item'][not(valueDomain)]) then
                <valueDomain type="count">
                    <conceptList id="{$baseIdConceptList || '0'}"/>
                </valueDomain>
            else ()
            ,
            utilde:createConceptValueDomainForEdit($decor, $copyFromConcept, $deInherit, $generateConceptListIds, $language, $associations, $baseIdConceptList)
            ,
            if ($targetConcept[contains] or $targetType = ('containment', 'to-copy')) then () else 
                utilde:createSubConceptForEdit($authmap, $userDisplayName, $decor, $concept, $targetConcept, $targetType, $generateConceptListIds, $level, $baseId, $projectPrefix, $language, $associationMode)
        }
        </concept>
};

declare %private function utilde:createConceptAttributesForEdit($concept as element(concept), $originalConcept as element(concept), $decor as element(decor), $language as xs:string?) as element() {

    let $iddisplay              := utillib:getNameForOID($concept/@id, $language, $decor)

    return
    <attributes>
    {
        $concept/@id,
        $concept/@effectiveDate,
        $concept/@statusCode,
        $originalConcept/@type,
        $concept/@expirationDate,
        $concept/@officialReleaseDate,
        $concept/@versionLabel,
        $concept/@canonicalUri,
        $concept/@lastModifiedDate,
        if (string-length($iddisplay) = 0) then () else attribute iddisplay {$iddisplay}
    }           
    </attributes>

};

declare %private function utilde:createConceptAssociationsForEdit($associations as element()*, $concept as element(concept), $targetConcept as element(concept)?, $targetType as xs:string?) as element()* {
    
    switch($targetType)
    case 'containment'
    case 'designcopy' return $associations/*[@conceptId = ($targetConcept/@id | $targetConcept/contains/@ref | $targetConcept/inherit/@ref)]
    case 'to-copy' return (
    (: create identifier/terminology association for concept if present for inherited concept:)
        for $association in $associations/*[@conceptId = ($targetConcept/@id | $targetConcept/contains/@ref | $targetConcept/inherit/@ref)]
        return
            element {name($association)}
            {
                attribute conceptId {$concept/@id},
                attribute conceptFlexibility {$concept/@effectiveDate},
                attribute effectiveDate {format-dateTime(current-dateTime(), '[Y0001]-[M01]-[D01]T[H01]:[m01]:[s01]')},
                $association/(@*[string-length()>0] except (@conceptId | @conceptFlexibility | @effectiveDate))
            }
    )
    default return $associations/*[@conceptId = ($concept/@id | $concept/contains/@ref | $concept/inherit/@ref)]
    
};

declare %private function utilde:createInheritContainsRelationshipForEdit($concept as element(concept), $targetConcept as element(concept)?, $targetType as xs:string?, $inheritConcept as element(concept)?, $containConcept as element(concept)?, $originalConcept as element(concept)?, $language as xs:string?, $level as xs:integer) as element()? {

    let $targetLanguage         := $targetConcept/ancestor::decor/project/@defaultLanguage
    
    let $relationShip           :=
        switch ($targetType)
        case 'containment' return utilde:expandedInheritContainsRelationship(<contains ref="{$targetConcept/@id}" flexibility="{$targetConcept/@effectiveDate}">{$concept/contains/localname}</contains>, $targetConcept, $originalConcept, $targetLanguage)
        case 'to-designcopy' return (
            (: for the top level to-designcopy concept we simply want to convert to inherit as request, but we do not want to recurse into circular reference so we 're-contain' those. :)
            if ($concept/ancestor-or-self::concept[@id = $targetConcept/@id] and $level gt 0) then
                utilde:expandedInheritContainsRelationship(<contains ref="{$targetConcept/@id}" flexibility="{$targetConcept/@effectiveDate}" >{$concept/contains/localname}</contains>, $targetConcept, $originalConcept, $targetLanguage)
            else utilde:expandedInheritContainsRelationship(<inherit ref="{$targetConcept/@id}" effectiveDate="{$targetConcept/@effectiveDate}">{$concept/contains/localname}</inherit>, $targetConcept, $originalConcept, $targetLanguage)
        )
        case 'designcopy' return (
            utilde:expandedInheritContainsRelationship(<inherit ref="{$targetConcept/@id}" effectiveDate="{$targetConcept/@effectiveDate}">{$concept/inherit/localname}</inherit>, $targetConcept, $originalConcept, $targetLanguage)
            ,
            for $e in $containConcept/contains | $containConcept/inherit
            return utilde:expandedInheritContainsRelationship($e, $targetConcept, $originalConcept, $targetLanguage)
        )
        case 'to-copy' return (
            for $e in $inheritConcept/contains | $inheritConcept/inherit
            return utilde:expandedInheritContainsRelationship($e, $targetConcept, $originalConcept, $targetLanguage)
        )
        default return (
            if ($concept[inherit]) then utilde:expandedInheritContainsRelationship($concept/inherit, $inheritConcept, $originalConcept, $language) else (),
            if ($concept[contains]) then utilde:expandedInheritContainsRelationship($concept/contains, $containConcept, $originalConcept, $language) else ()
        )

    return $relationShip
};

declare %private function utilde:createInheritContainsCommentForEdit($originalConcept as element(concept)?, $deInherit as xs:boolean) as element()* {

    for $comment in $originalConcept/comment
    return
        if ($deInherit) then $comment
        else (
            <inheritedComment>
            {
                $comment/@*, 
                $comment/node()
            }
            </inheritedComment>
        )
};

declare %private function utilde:createConceptValueDomainForEdit($decor as element(decor), $copyFromConcept as element(concept), $deInherit as xs:boolean, $generateConceptListIds as xs:boolean?, $language as xs:string, $associations as element()*, $baseIdConceptList as xs:string) as element(valueDomain)? {

    let $datasets               := $decor/datasets
    let $setmaxcounter          := if ($datasets[@maxcounter-cl]) then () else update insert attribute maxcounter-cl {()} into $datasets
    
    let $projectLanguages       := $decor/project/name/@language
    
    let $multipleConceptLists   := count($copyFromConcept[@type='item'][empty(valueDomain/conceptList)] | $copyFromConcept[@type='item']/valueDomain/conceptList) gt 1
    for $valueDomain in $copyFromConcept[@type='item']/valueDomain
    return
        <valueDomain type="{$valueDomain/@type}">
        {
            for $property in $valueDomain/property[@*[string-length() gt 0]]
            return
                <property>
                {
                    $property/@*[not(. = '')]
                }
                </property>
        ,
        (: valueDomain/conceptList and valueDomain/conceptList/concept id logic:
            - parent::concept/@id . parent::concept/@effectiveDate is base
                [the effectiveDate makes versioned concepts possible. without this timestamp, the 
                    conceptList ids from different concept versions would be the same]
            - conceptList/@id and conceptList/concept/@id are max new item
            - for historic reasons first conceptList/@id is '0' (instead of '1')
        :)
        (:
            Please note that the same numbering logic is applied when adding new conceptList/concepts in the dataset form!
        :)
        let $allConceptListConcepts := ($copyFromConcept/valueDomain/conceptList[@id] | $copyFromConcept/valueDomain/conceptList[@id]/concept[@id])
        return
        if (empty($valueDomain/conceptList)) then (
            (: This valueDomain does not have a conceptList (yet), maybe due to its type, add a pseudo conceptList :)
            let $nextclid           := 
                if ($multipleConceptLists) then (
                    let $newCurrentId   := 
                        if ($datasets[@maxcounter-cl castable as xs:integer]) then $datasets/@maxcounter-cl + 1 else decorlib:getNextAvailableIdP($decor, $decorlib:OBJECTTYPE-DATASETCONCEPTLIST, $baseIdConceptList)/@next
                    let $setmaxcounter  := update value $datasets/@maxcounter-cl with $newCurrentId
                    return $baseIdConceptList || $newCurrentId
                )
                else $baseIdConceptList || '0'

            return <conceptList id="{$nextclid}"/>
        )
        else (
            (: 
                This valueDomain has conceptList[@id] or conceptList[@ref]. 
                - conceptList[@id]
                    - Normal case is to copy @id and concepts
                    - Deinherit case generates new ids
                - conceptList[@ref]
                    - Normal case is to copy @ref and concepts from original
                    - Deinherit case generates new ids
            :)
            for $conceptList in $valueDomain/conceptList
            let $doNewIds       := ($deInherit and $generateConceptListIds)
            let $nextclid       := 
                if ($doNewIds) then
                    if ($multipleConceptLists) then (
                        let $newCurrentId   := if ($datasets[@maxcounter-cl castable as xs:integer]) then $datasets/@maxcounter-cl + 1 else decorlib:getNextAvailableIdP($decor, $decorlib:OBJECTTYPE-DATASETCONCEPTLIST, $baseIdConceptList)/@next
                        let $setmaxcounter  := update value $datasets/@maxcounter-cl with $newCurrentId
                        return $baseIdConceptList || $newCurrentId
                    )
                    else $baseIdConceptList || '0'
                else ()
            (: could be @ref :)
            let $originalConceptList        := utillib:getOriginalConceptList($conceptList)
            return (
                <conceptList>
                {
                    if ($doNewIds) then (
                        attribute id {$nextclid},
                        attribute oldid {$conceptList/(@id|@ref)},
                        (: create terminology/additional association for concept if present for inherited concept:)
                        for $terminologyAssociation in $associations/*[@conceptId = ($conceptList/@id | $conceptList/@ref | $originalConceptList/@id)]
                        return
                            element {local-name($terminologyAssociation)} {
                                attribute conceptId {$nextclid},
                                attribute effectiveDate {format-dateTime(current-dateTime(), '[Y0001]-[M01]-[D01]T[H01]:[m01]:[s01]')},
                                $terminologyAssociation/(@*[not(. = '')] except (@conceptId | @effectiveDate))
                            }
                    ) 
                    else 
                    if ($deInherit) then (
                        attribute ref {$conceptList/(@id|@ref)},
                        $associations/*[@conceptId = $conceptList/(@ref | @id)]
                    )
                    else (
                        $conceptList/(@id|@ref),
                        $associations/*[@conceptId = $conceptList/(@ref | @id)]
                    )
                }
                {
                    for $conceptListConcept at $clcpos in $originalConceptList/concept
                    let $newclcid := $nextclid || '.' || $clcpos
                    
                    return
                        <concept>
                        {
                            if ($doNewIds) then attribute id {$newclcid} else ($conceptListConcept/(@id|@ref)),
                            if ($valueDomain[@type = 'ordinal'] | $conceptListConcept/@ordinal) then attribute ordinal {$conceptListConcept/@ordinal} else (),
                            attribute exception {$conceptListConcept/@exception='true'},
                            $conceptListConcept/@level[not(. = '')],
                            $conceptListConcept/@type[not(. = '')]
                            ,
                            if ($doNewIds) then
                                (: create terminology/additional association for concept if present for inherited concept:)
                                for $terminologyAssociation in $associations/*[@conceptId = $conceptListConcept/@id]
                                return
                                    element {local-name($terminologyAssociation)} {
                                        attribute conceptId {$newclcid},
                                        attribute effectiveDate {format-dateTime(current-dateTime(), '[Y0001]-[M01]-[D01]T[H01]:[m01]:[s01]')},
                                        $terminologyAssociation/(@*[not(. = '')] except (@conceptId | @effectiveDate))
                                    }
                            else $associations/*[@conceptId = $conceptListConcept/@id]
                            ,
                            for $lang in distinct-values(($projectLanguages, $language, $conceptListConcept/name/@language)) return $conceptListConcept/name[@language=$lang][1],
                            $conceptListConcept/synonym, 
                            for $lang in distinct-values(($projectLanguages, $language, $copyFromConcept/desc/@language)) return $conceptListConcept/desc[@language=$lang][1]
                        }
                        </concept>
                }
                </conceptList>
            )
        )
    }
    {
        for $ex in $valueDomain/example
        return
            <example type="{($ex/@type, 'neutral')[not(. = '')][1]}">
            {
                $ex/@caption[not(. = '')],
                $ex/node()
            }
            </example>
        ,
        $valueDomain/(* except (property|conceptList|example))
    }
    </valueDomain>
};

declare %private function utilde:createSubConceptForEdit($authmap as map(*), $userDisplayName as xs:string, $decor as element(decor), $concept as element(concept), $targetConcept as element(concept)?, $targetType as xs:string?, $generateConceptListIds as xs:boolean?, $level as xs:integer, $baseId as xs:string, $projectPrefix as xs:string, $language as xs:string, $associationMode as xs:boolean?) as element(concept)* { 

    let $datasets               := $decor/datasets
    let $setmaxcounter          := if ($datasets[@maxcounter]) then () else update insert attribute maxcounter {()} into $datasets
(: 
    KH 20241009: handle all subconcepts but skip cancelled or rejected = $utilde:STATUSCODES-SKIPS concepts
    Also utilds:createDataset en utilds:inheritConcept handles these skips for other calls
:)
    for $subConcept in $targetConcept/concept[not(@statusCode = $utilde:STATUSCODES-SKIPS)]
    
    let $originalConcept        := utillib:getOriginalForConcept($subConcept) 
    let $check                  :=
        if (empty($originalConcept)) then
                error($errors:BAD_REQUEST, 'Parameter targetType ''' || $targetType || ''' SHALL be used on a concept where the inheritance trail can be resolved to the original concept. Inheritance of concept with id ' || $subConcept/@id || ' is not found.')
        else ()
    
    let $newCurrentId       := 
        if ($datasets[@maxcounter castable as xs:integer]) then $datasets/@maxcounter + 1 else (
            max($datasets//concept[matches(@id,concat($baseId,'\d+$'))]/xs:integer(tokenize(@id,'\.')[last()]))+1
        )
    let $newCurrentId       := if ($newCurrentId) then $newCurrentId else (1)
    let $newId              := $baseId || $newCurrentId
    let $newEffectiveDate   := format-dateTime(current-dateTime(), '[Y0001]-[M01]-[D01]T[H01]:[m01]:[s01]')
    let $newLock            := 
        <lock type="{$decorlib:OBJECTTYPE-DATASETCONCEPT}" ref="{$newId}" effectiveDate="{$newEffectiveDate}" 
              user="{$authmap?name}" userName="{$userDisplayName}" since="{current-dateTime()}" prefix="{$projectPrefix}"/>
    let $insertLock         := update insert $newLock into $setlib:docDecorLocks/decorLocks
    let $newConcept         :=
        <concept id="{$newId}" type="{$subConcept/@type}" statusCode="new" effectiveDate="{$newEffectiveDate}" lastModifiedDate="{$newEffectiveDate}">
            <edit mode="edit"/>
            {$newLock}
            <inherit ref="{$subConcept/@id}" effectiveDate="{$subConcept/@effectiveDate}"/>
        </concept>
    (: inserting it as we go ensures the right id count :)
    let $insertNewConcept   := update insert $newConcept into $concept
    let $setmaxcounter      := update value $datasets/@maxcounter with $newCurrentId
    
    return utilde:getConceptForEdit($authmap, $userDisplayName, $decor, $concept/concept[@id = $newId], $subConcept, $originalConcept, $targetType, $generateConceptListIds, $level + 1, $baseId, $projectPrefix, $language, $associationMode)
};

(:~ Adds properties of the referredConcept to the inherit | contains | relationship element. It also adds properties of the originalConcept to the inherit | contains | relationship, if the the referredConcept is not an originalConcept :)
declare %private function utilde:expandedInheritContainsRelationship($in as element(), $referred as element()?, $original as element()?, $language as xs:string?) as element() {

    element{name($in)}
    {
        $in/@type, $in/@ref, $in/@effectiveDate, $in/@flexibility,
        $referred/ancestor::decor/project/@prefix,
        attribute datasetId {$referred/ancestor-or-self::dataset/@id},
        attribute datasetEffectiveDate {$referred/ancestor-or-self::dataset/@effectiveDate},
        attribute datasetStatusCode {$referred/ancestor-or-self::dataset/@statusCode},
        attribute iType {$original/@type}, 
        attribute iStatusCode {$referred/@statusCode}, 
        attribute iEffectiveDate {$referred/@effectiveDate},
        if ($referred/@expirationDate) then attribute iExpirationDate {$referred/@expirationDate} else (),
        if ($referred/@versionLabel) then attribute iVersionLabel {$referred/@versionLabel} else (),
        attribute refdisplay {utillib:getNameForOID($in/@ref, $language, $referred/ancestor::decor)}
        ,
        if ($referred[@id = $original/@id][@effectiveDate = $original/@effectiveDate]) then () else (
            attribute originalId {$original/@id}, 
            attribute originalEffectiveDate {$original/@effectiveDate}, 
            attribute originalStatusCode {$original/@statusCode}, 
            if ($original[@expirationDate]) then attribute originalExpirationDate {$original/@expirationDate} else (),
            if ($original[@versionLabel]) then attribute originalVersionLabel {$original/@versionLabel} else (),
            attribute originalPrefix {$original/ancestor::decor/project/@prefix}
        )
        ,
        if (name($in) = 'relationship') then (
            let $n      := $original/name[@language=$language]
            return if ($n) then $n else 
                <name language="{$language}">
                {
                    $original/name[1]/node()
                }
                </name>
        )
        else (
            $in/localname
        )
    }
};

declare %private function utilde:cleanupAfterCopyForEdit ($concepts as element()*) as element()* {

    let $results :=
        for $concept in $concepts
        return
            if ($concept[@statusCode = 'new'][inherit | contains])
            then
                <concept>
                {
                    $concept/(@* except (@navkey | @type | @iddisplay | @refdisplay | @*[. = ''])),
                    for $inherit in $concept/inherit
                    return <inherit>{$inherit/@ref, $inherit/@effectiveDate, $inherit/localname}</inherit>,
                    for $contain in $concept/contains
                    return <contains>{$contain/@ref, $contain/@flexibility, $contain/localname}</contains>,
                    utilde:cleanupAfterCopyForEdit($concept/concept)
                }
                </concept>
             else
                (: simply copy node, special handle if a concept with sub concepts :)
                element { $concept/name() }
                {
                    $concept/@*,
                    $concept/(* except concept),
                    utilde:cleanupAfterCopyForEdit($concept/concept)
                }
                
    return $results

};

(: Retrieve conceptList returns a list of zero or more concepts. Results are always sorted by the match length. Shortest match first and largest match last.
    @param $search                  - optional. Sequence of terms to look for. Returns every object if empty.
    @param $prefix                  - required. Required DECOR project prefix to search in.
    @param $datasetId               - optional. Returns a list concepts connected to a dataset with chosen id. This parameter works in conjunction with $datasetEffectiveDate.
    @param $datasetEffectiveDate    - optional. Returns a list concepts connected to an object with this effectiveDate. This parameter works in conjunction with $datasetId.
    @param $type                    - optional. Returns all types if empty. Or can choose type: 'item'or 'group'. 
    @param $status                  - optional. Returns a list of  most recent status code ("new","draft","pending","final","rejected","cancelled","deprecated") values that results should have. Returns all if empty.
    @param $max                     - optional. Maximum number of results to return, defaults to 50.
    @param $originalOnly            - required. Returns original concepts (that do not inherit) if true, otherwise returns every hit including concepts that inherit from matching concepts
    @param $localConceptsOnly       - required. Returns only concepts within the given prefix
:)
declare function utilde:getConceptList($projectPrefix as xs:string?, $searchTerms as xs:string+, $maxResults as xs:integer?, $version as xs:string?, $language as xs:string?, $datasetOrTransactionId as xs:string?, $datasetOrTransactionEffectiveDate as xs:string?, $conceptId as xs:string?, $conceptEffectiveDate as xs:string?, $conceptType as xs:string?, $statusCodes as xs:string*, $originalConceptsOnly as xs:boolean, $localConceptsOnly as xs:boolean) as element(result) {
    
    let $contextConcept         := if (empty($conceptId)) then () else utillib:getConcept($conceptId, $conceptEffectiveDate)
    
    let $queryOnId              := if (count($searchTerms)=1 and matches($searchTerms[1],'^\d+(\.\d+)*$')) then true() else false()
    
    let $resultsOnId            := 
        if ($queryOnId) then (
            if ($projectPrefix = '*') then 
                if (empty($conceptType))
                then $setlib:colDecorData//concept[ends-with(@id, $searchTerms[1])][ancestor::decor[not(@private='true')]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)]
                else $setlib:colDecorData//concept[ends-with(@id, $searchTerms[1])][ancestor::decor[not(@private='true')]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)][@type = $conceptType]
            else if (empty($projectPrefix)) then
                if (empty($conceptType)) 
                then $setlib:colDecorData//concept[ends-with(@id, $searchTerms[1])][ancestor::decor[not(@private='true')][@repository = 'true']][ancestor::datasets][not(ancestor::conceptList | ancestor::history)]
                else $setlib:colDecorData//concept[ends-with(@id, $searchTerms[1])][ancestor::decor[not(@private='true')][@repository = 'true']][ancestor::datasets][not(ancestor::conceptList | ancestor::history)][@type = $conceptType]
            else if (empty($version)) then
                if (empty($conceptType)) 
                then $setlib:colDecorData//concept[ends-with(@id, $searchTerms[1])][ancestor::decor/project[@prefix=$projectPrefix]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)]
                else $setlib:colDecorData//concept[ends-with(@id, $searchTerms[1])][ancestor::decor/project[@prefix=$projectPrefix]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)][@type = $conceptType]
            else if ($setlib:colDecorVersion/decor[@versionDate = $version][@language = $language]/project[@prefix=$projectPrefix]) then
                if (empty($conceptType)) 
                then $setlib:colDecorVersion//concept[ends-with(@id, $searchTerms[1])][ancestor::decor[@versionDate = $version][@language = $language]/project[@prefix=$projectPrefix]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)]
                else $setlib:colDecorVersion//concept[ends-with(@id, $searchTerms[1])][ancestor::decor[@versionDate = $version][@language = $language]/project[@prefix=$projectPrefix]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)][@type = $conceptType]
            else if (empty($conceptType)) 
                then utillib:getDecor($projectPrefix, $version, $language)//concept[ends-with(@id, $searchTerms[1])][ancestor::datasets]
                else utillib:getDecor($projectPrefix, $version, $language)//concept[ends-with(@id, $searchTerms[1])][ancestor::datasets][@type = $conceptType]
        ) 
        else ()
        
    let $resultsOnName          :=
        if ($queryOnId) then () 
        else (
            let $luceneQuery    := utillib:getSimpleLuceneQuery($searchTerms)
            let $luceneOptions  := utillib:getSimpleLuceneOptions()
            return
            
            if ($projectPrefix = '*') then
                if (empty($conceptType)) then
                    ($setlib:colDecorData//concept[ft:query(name,$luceneQuery)][ancestor::decor[not(@private='true')]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)] |
                     $setlib:colDecorData//concept[ft:query(synonym,$luceneQuery)][ancestor::decor[not(@private='true')]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)])
                else 
                    ($setlib:colDecorData//concept[ft:query(name,$luceneQuery)][ancestor::decor[not(@private='true')]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)][@type = $conceptType] |
                     $setlib:colDecorData//concept[ft:query(synonym,$luceneQuery)][ancestor::decor[not(@private='true')]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)][@type = $conceptType])
            else if (empty($projectPrefix)) then
                if (empty($conceptType)) then
                    ($setlib:colDecorData//concept[ft:query(name,$luceneQuery)][ancestor::decor[not(@private='true')][@repository = 'true']][ancestor::datasets][not(ancestor::conceptList | ancestor::history)] |
                     $setlib:colDecorData//concept[ft:query(synonym,$luceneQuery)][ancestor::decor[not(@private='true')][@repository = 'true']][ancestor::datasets][not(ancestor::conceptList | ancestor::history)])
                else 
                    ($setlib:colDecorData//concept[ft:query(name,$luceneQuery)][ancestor::decor[not(@private='true')][@repository = 'true']][ancestor::datasets][not(ancestor::conceptList | ancestor::history)][@type = $conceptType] |
                     $setlib:colDecorData//concept[ft:query(synonym,$luceneQuery)][ancestor::decor[not(@private='true')][@repository = 'true']][ancestor::datasets][not(ancestor::conceptList | ancestor::history)][@type = $conceptType])
            else if (empty($version)) then
                if (empty($conceptType)) then
                    ($setlib:colDecorData//concept[ft:query(name,$luceneQuery)][ancestor::decor[not(@private='true')][@repository = 'true'] | ancestor::decor/project[@prefix = $projectPrefix]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)] |
                     $setlib:colDecorData//concept[ft:query(synonym,$luceneQuery)][ancestor::decor[not(@private='true')][@repository = 'true'] | ancestor::decor/project[@prefix = $projectPrefix]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)])
                else 
                    ($setlib:colDecorData//concept[ft:query(name,$luceneQuery)][ancestor::decor[not(@private='true')][@repository = 'true'] | ancestor::decor/project[@prefix = $projectPrefix]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)][@type = $conceptType] |
                     $setlib:colDecorData//concept[ft:query(synonym,$luceneQuery)][ancestor::decor[not(@private='true')][@repository = 'true'] | ancestor::decor/project[@prefix = $projectPrefix]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)][@type = $conceptType])
                
            else if ($setlib:colDecorVersion/decor[@versionDate = $version][@language = $language]/project[@prefix=$projectPrefix]) then
                    if (empty($conceptType)) then
                        ($setlib:colDecorVersion//concept[ft:query(name,$luceneQuery)][ancestor::decor[@versionDate = $version][@language = $language]/project[@prefix = $projectPrefix]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)] |
                         $setlib:colDecorVersion//concept[ft:query(synonym,$luceneQuery)][ancestor::decor[@versionDate = $version][@language = $language]/project[@prefix = $projectPrefix]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)])
                    else 
                        ($setlib:colDecorVersion//concept[ft:query(name,$luceneQuery)][ancestor::decor[@versionDate = $version][@language = $language]/project[@prefix = $projectPrefix]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)][@type = $conceptType] |
                         $setlib:colDecorVersion//concept[ft:query(synonym,$luceneQuery)][ancestor::decor[@versionDate = $version][@language = $language]/project[@prefix = $projectPrefix]][ancestor::datasets][not(ancestor::conceptList | ancestor::history)][@type = $conceptType])
                else if (empty($conceptType)) then
                        (utillib:getDecor($projectPrefix, $version, $language)//concept[ft:query(name,$luceneQuery)][ancestor::datasets] |
                         utillib:getDecor($projectPrefix, $version, $language)//concept[ft:query(synonym,$luceneQuery)][ancestor::datasets])
                    else 
                        (utillib:getDecor($projectPrefix, $version, $language)//concept[ft:query(name,$luceneQuery)][ancestor::datasets][@type = $conceptType] |
                         utillib:getDecor($projectPrefix, $version, $language)//concept[ft:query(synonym,$luceneQuery)][ancestor::datasets][@type = $conceptType])
        )
    
    let $allResults             := 
        if ($originalConceptsOnly) then $resultsOnName[not(inherit | contains)] | $resultsOnId[not(inherit | contains)]
        else if ($queryOnId) then $resultsOnId
        else if (empty($version)) then 
            for $concept in ($resultsOnName | $resultsOnId) 
            return utilde:getConceptsThatInheritFromConcept($concept, ())
        (: everything should already match in compiled projects. No need to re-look-up :)
        else $resultsOnName | $resultsOnId
    
    let $transaction            := if ($datasetOrTransactionId) then (utillib:getTransaction($datasetOrTransactionId, $datasetOrTransactionEffectiveDate, $projectPrefix, $version, $language)) else ()
    
    let $resultsFiltered        := 
        if ($transaction) then $allResults[@id = $transaction//concept/@ref]
        else if ($datasetOrTransactionId) then 
            if ($datasetOrTransactionEffectiveDate castable as xs:dateTime) then 
                $allResults[ancestor::dataset[@id = $datasetOrTransactionId][@effectiveDate = $datasetOrTransactionEffectiveDate]] | $allResults[@datasetId = $datasetOrTransactionId][@datasetEffectiveDate = $datasetOrTransactionEffectiveDate]
            else 
                $allResults[ancestor::dataset[@id = $datasetOrTransactionId]] | $allResults[@datasetId = $datasetOrTransactionId]
        else $allResults
    let $resultsFiltered        := if ($localConceptsOnly) then $resultsFiltered[(ancestor::decor/project/@prefix | @ident) = $projectPrefix] else $resultsFiltered
    let $resultsFiltered        := if (empty($statusCodes)) then $resultsFiltered else $resultsFiltered[@statusCode = $statusCodes]
    
    (:deduplicate and sort by shortest match first:)
    let $resultsFiltered        :=
        for $concepts in $resultsFiltered
        let $conceptId          := concat($concepts/@id, $concepts/@effectiveDate)
        group by $conceptId
        order by string-length(($concepts/name/text())[1])
        return $concepts[1]
    
    let $resultsFiltered        :=
        for $concepts in $resultsFiltered
        let $conceptLength      := string-length(($concepts/name/text())[1])
        group by $conceptLength 
        order by $conceptLength
        return (
            for $concept in $concepts[ancestor::decor/project[@prefix=$projectPrefix] | @ident[.=$projectPrefix]]
            order by $concept/ancestor::dataset/@id, $concept/@datasetId
            return $concept
            ,
            for $concept in $concepts[not(ancestor::decor/project[@prefix=$projectPrefix] | @ident[.=$projectPrefix])]
            order by $concept/ancestor::dataset/@id, $concept/@datasetId
            return $concept
        )
    
    let $count                  := count($resultsFiltered)
    let $maxResults             := if ($maxResults) then $maxResults else $count
    
    return
        <list artifact="DE" current="{if ($count le $maxResults) then $count else $maxResults}" total="{$count}" all="{$count}" lastModifiedDate="{current-dateTime()}" q="{if (request:exists()) then request:get-query-string() else ()}">
        {
            for $concepts in subsequence($resultsFiltered,1,$maxResults)
            let $ancestorProject    := $concepts[1]/ancestor::decor
            let $displayName        := $concepts[1]/name[1]
            order by string-length($displayName)
            return
                element {$concepts[1]/local-name()}
                {
                    attribute uuid {util:uuid()},
                    $concepts[1]/(@* except (@uuid|@conceptId|@datasetId|@datasetEffectiveDate|@datasetStatusCode|@datasetVersionLabel|@datasetExpirationDate|@ident|@repository|@private|@experimental)),
                    attribute conceptId {$concepts[1]/@id},
                    if ($ancestorProject) then (
                        attribute datasetId             {$concepts[1]/ancestor::dataset/@id},
                        attribute datasetEffectiveDate  {$concepts[1]/ancestor::dataset/@effectiveDate},
                        attribute datasetStatusCode     {$concepts[1]/ancestor::dataset/@statusCode},
                        if ($concepts[1]/ancestor::dataset/@versionLabel) then   attribute datasetVersionLabel {$concepts[1]/ancestor::dataset/@versionLabel} else (),
                        if ($concepts[1]/ancestor::dataset/@expirationDate) then attribute datasetExpirationDate {$concepts[1]/ancestor::dataset/@expirationDate} else (),
                        attribute ident                 {$ancestorProject/project/@prefix},
                        attribute repository            {$ancestorProject/@repository='true'},
                        attribute private               {$ancestorProject/@private='true'},
                        attribute experimental          {$ancestorProject/@experimental='true'}
                    )
                    else (
                        $concepts[1]/@datasetId,
                        $concepts[1]/@datasetEffectiveDate,
                        $concepts[1]/@datasetStatusCode,
                        $concepts[1]/@datasetVersionLabel,
                        $concepts[1]/@datasetExpirationDate,
                        $concepts[1]/@ident,
                        $concepts[1]/@repository,
                        $concepts[1]/@private,
                        $concepts[1]/@expiremental
                    ),
                    (: mark search result as being one of the parents or self of context concept :)
                    if ($contextConcept) then 
                        attribute contextParent {exists($contextConcept/ancestor-or-self::concept[@id = $concepts[1]/@id][@effectiveDate = $concepts[1]/@effectiveDate])}
                    else (),
                    $concepts[1]/name,
                    $concepts[1]/inherit,
                    $concepts[1]/contains,
                    if ($ancestorProject) then (
                        for $name in $concepts[1]/ancestor::dataset/name
                        return
                            <datasetName>{$name/@*, $name/node()}</datasetName>
                        ,
                        for $name in $concepts[1]/ancestor::decor/project/name
                        return
                            <projectName>{$name/@*, $name/node()}</projectName>
                    )
                    else (
                        $concepts[1]/datasetName,
                        $concepts[1]/projectName
                    ),
                    
                    let $dbconcept  := $setlib:colDecorData//concept[@id = $concepts[1]/@id]
                    let $dbconcept  := $dbconcept[@effectiveDate = $concepts[1]/@effectiveDate]
                    let $languages  := $dbconcept/ancestor::decor/project/name/@language
                    
                    for $language in $languages
                    return
                    <path language="{$language}">
                    {
                        for $ancestor in $dbconcept/ancestor::concept
                        let $originalConcept    := utillib:getOriginalForConcept($ancestor)
                        let $conceptName        := if ($originalConcept/name[@language=$language]) then $originalConcept/name[@language=$language] else ($originalConcept/name[1])
                        return
                            concat(($conceptName/text())[1], ' / ')
                    }
                    </path>
                }
        }
        </list>
};

(:~ Internal helper function that recursively finds concepts inheriting from the current concept 
    When you search on id, it might find inherited concepts. 
    This does not happen for search by name as inherited concepts do not have a name
:)
declare %private function utilde:getConceptsThatInheritFromConcept($concept as element(concept), $results as element(concept)*) as item()* {

    let $concept                :=
        if ($concept[not(name)]) then (
            let $originalConcept    := utillib:getOriginalForConcept($concept)
            return
            element {$concept/name()} 
            {
                if ($concept[@ref]) then ($concept/(@ref|@flexibility), $originalConcept/@statusCode) else $concept/(@id|@effectiveDate|@statusCode),
                attribute type                  {$originalConcept/@type},
                attribute datasetId             {$concept/ancestor::dataset/@id},
                attribute datasetEffectiveDate  {$concept/ancestor::dataset/@effectiveDate},
                attribute datasetStatusCode     {$concept/ancestor::dataset/@statusCode},
                if ($concept/ancestor::dataset/@versionLabel) then attribute datasetVersionLabel {$concept/ancestor::dataset/@versionLabel} else (),
                if ($concept/ancestor::dataset/@expirationDate) then attribute datasetExpirationDate {$concept/ancestor::dataset/@expirationDate} else (),
                attribute ident                 {$concept/ancestor::decor/project/@prefix},
                attribute repository            {$concept/ancestor::decor/@repository='true'},
                attribute private               {$concept/ancestor::decor/@private='true'},
                attribute experimental          {$concept/ancestor::decor/project/@experimental='true'},
                $originalConcept/name,
                $concept/inherit,
                $concept/contains,
                for $name in $concept/ancestor::dataset/name
                return <datasetName>{$name/@*, $name/node()}</datasetName>
                ,
                for $name in $concept/ancestor::decor/project/name
                return <projectName>{$name/@*, $name/node()}</projectName>
                
            }
        ) else ($concept)
    
    let $inheritingConcepts     := $setlib:colDecorData//inherit[@ref = $concept/@id]
    let $inheritingConcepts     := $inheritingConcepts[@effectiveDate=$concept/@effectiveDate]/parent::concept
    
    let $containingConcepts     := $setlib:colDecorData//contains[@ref = $concept/@id]
    let $containingConcepts     := $containingConcepts[@flexibility = $concept/@effectiveDate]/parent::concept
    
    let $currentResult          :=
        for $currentResultConcept in ($inheritingConcepts | $containingConcepts)
        let $currentResultConceptWithName :=
            element {$currentResultConcept/name()} 
            {
                attribute id                    {$currentResultConcept/@id}, 
                attribute effectiveDate         {$currentResultConcept/@effectiveDate},
                attribute statusCode            {$currentResultConcept/@statusCode},
                attribute type                  {$concept/@type},
                attribute datasetId             {$currentResultConcept/ancestor::dataset/@id},
                attribute datasetEffectiveDate  {$currentResultConcept/ancestor::dataset/@effectiveDate},
                attribute datasetStatusCode     {$concept/ancestor::dataset/@statusCode},
                if ($currentResultConcept/ancestor::dataset/@versionLabel) then   attribute datasetVersionLabel {$currentResultConcept/ancestor::dataset/@versionLabel} else (),
                if ($currentResultConcept/ancestor::dataset/@expirationDate) then attribute datasetExpirationDate {$currentResultConcept/ancestor::dataset/@expirationDate} else (),
                attribute ident                 {$currentResultConcept/ancestor::decor/project/@prefix},
                attribute repository            {$currentResultConcept/ancestor::decor/@repository='true'},
                attribute private               {$currentResultConcept/ancestor::decor/@private='true'},
                attribute experimental          {$currentResultConcept/ancestor::decor/project/@experimental='true'},
                $concept/name,
                $currentResultConcept/inherit | $currentResultConcept/contains,
                for $name in $currentResultConcept/ancestor::dataset/name
                return <datasetName>{$name/@*, $name/node()}</datasetName>
                ,
                for $name in $currentResultConcept/ancestor::decor/project/name
                return <projectName>{$name/@*, $name/node()}</projectName>
            }
        
        return utilde:getConceptsThatInheritFromConcept($currentResultConceptWithName,$results)
    
    return $concept | $results | $currentResult
};

(:~ Central logic for creating empty dataset concept
    @param $datasetId               - required. dataset id to insert concept into.
    @param $datasetEffectiveDate    - required. dataset effectiveDate to insert concept into.
    @param $conceptBaseId           - optional. baseId to create the new concept id out of. Defaults to defaultBaseId for type DE if omitted
    @param $conceptType             - required. 'item' or 'group'
    @param $insertMode              - required. 'into' or 'preceding' or 'following'. For preceding and for following, $insertRef is required
    @param $insertRef               - optional. concept/@id reference for insert. Inserts as new concept in dataset if empty
    @param $insertFlexibility       - optional. concept/@effectiveDate reference for insert. Only relevant when two versions of the same concept are in the same dataset which is logically highly unlikely
:)
declare function utilde:createConcept($authmap as map(*), $datasetId as xs:string, $datasetEffectiveDate as xs:string, $conceptBaseId as xs:string?, $conceptType as xs:string, $insertMode as xs:string, $insertRef as xs:string?, $insertFlexibility as xs:string?) {

    (: check if dataset not final or deprecated ? (security):)
    let $dataset                := utillib:getDataset($datasetId, $datasetEffectiveDate)
    let $decor                  := $dataset/ancestor::decor
    let $projectPrefix          := $decor/project/@prefix
    
    let $storedConcept          := if ($insertFlexibility castable as xs:dateTime) then $dataset//concept[@id = $insertRef][@effectiveDate = $insertFlexibility] else $dataset//concept[@id = $insertRef]
    
    let $check                  :=
        if ($dataset) then () else (
            error($errors:BAD_REQUEST, 'Dataset with id ' || $datasetId || ' and effectiveDate ' || $datasetEffectiveDate || ' , does not exist. Cannot create in non-existent dataset.')
        )
    
    let $check                  := utilde:checkConceptAccess($authmap, $decor)
    
    let $check                  :=  
        if ($conceptType = $utilde:CONCEPT-TYPE/enumeration/@value) then () else (
            error($errors:BAD_REQUEST, 'Concept type ' || $conceptType || ' SHALL be one of ' || string-join($utilde:CONCEPT-TYPE/enumeration/@value, ', '))
        )
    
    let $check                  :=
        switch ($insertMode)
        case 'into' return (
            if ($storedConcept/ancestor-or-self::concept/@statusCode = $utilde:STATUSCODES-FINAL) then
                error($errors:BAD_REQUEST, concat('Concept cannot be added under an ancestor or in a dataset that has one of status: ', string-join($utilde:STATUSCODES-FINAL, ', ')))
            else (),
            if ($storedConcept[contains | inherit]) then
                error($errors:BAD_REQUEST, 'Cannot insert new concept into a concept that inherits or contains')
            else (),
            if ($storedConcept[@type = 'item']) then
                error($errors:BAD_REQUEST, 'Cannot insert new concept into a concept of type item')
            else ()
        )
        case 'following'
        case 'preceding' return (
            if ($storedConcept/ancestor::concept/@statusCode = $utilde:STATUSCODES-FINAL) then
                error($errors:BAD_REQUEST, concat('Concept cannot be added under an ancestor or in a dataset that has one of status: ', string-join($utilde:STATUSCODES-FINAL, ', ')))
            else (),
            if ($storedConcept/parent::concept[contains | inherit]) then
                error($errors:BAD_REQUEST, 'Cannot insert new concept into a concept that inherits or contains')
            else (),
            if ($storedConcept/parent::concept[@type = 'item']) then
                error($errors:BAD_REQUEST, 'Cannot insert new concept into a concept of type item')
            else ()
        )
        default return (
            error($errors:BAD_REQUEST, 'Parameter insertMode ' || $insertMode || ' SHALL be one of ''into'', ''following'', or ''preceding''')
        )
    
    let $check                  :=
        if (empty($insertRef)) then 
            if ($insertMode = 'into') then () else (
                error($errors:BAD_REQUEST, 'Parameter insertRef SHALL have a value when insertMode is ' || $insertMode || '. Otherwise we don''t know where to insert')
            )
        else ()
    
    let $check                  :=
        if (empty($conceptBaseId)) then () else (
            let $conceptBaseIds         := decorlib:getBaseIdsP($decor, $decorlib:OBJECTTYPE-DATASETCONCEPT)
            return
                if ($conceptBaseIds[@id = $conceptBaseId]) then () else (
                    error($errors:BAD_REQUEST, 'Parameter conceptBaseId SHALL have a value that is declared as baseId with type DE (dataset concepts) in the project. Allowable are ' || string-join($conceptBaseIds/@id, ', '))
                )
        )

    (: Note: not protected from missing defaultBaseId for given type ... :)
    let $baseId           := if (string-length($conceptBaseId)=0) then decorlib:getDefaultBaseIdsP($decor, $decorlib:OBJECTTYPE-DATASETCONCEPT)/@id else ($conceptBaseId)
    let $newId            := decorlib:getNextAvailableIdP($decor, $decorlib:OBJECTTYPE-DATASETCONCEPT, $baseId)/@id
    let $newEffectiveDate := format-dateTime(current-dateTime(), '[Y0001]-[M01]-[D01]T[H01]:[m01]:[s01]')
    
    let $concept          :=
        <concept id="{$newId}" type="{$conceptType}" statusCode="new" effectiveDate="{$newEffectiveDate}" lastModifiedDate="{$newEffectiveDate}">
        {
            for $language in distinct-values($decor/project/name/@language)
            return <name language="{$language}"/>
            ,
            if ($conceptType = 'item') then <valueDomain type="{$utilde:VALUEDOMAIN-TYPE/enumeration/@value[not(. = 'code')][1]}"/> else ()
        }
        </concept>
    
    let $insert           :=
        if ($storedConcept) then
            if ($insertMode='following') then update insert $concept following $storedConcept[last()]
            else if ($insertMode='preceding') then update insert $concept preceding $storedConcept[1]
            else if ($storedConcept[history | concept]) then update insert $concept preceding ($storedConcept/history | $storedConcept/concept)[1]
            else update insert $concept into $storedConcept
        else if ($dataset[concept]) then update insert $concept following $dataset/concept[last()]
        else update insert $concept into $dataset

    let $lock       := decorlib:setLock($authmap, $concept/@id, $concept/@effectiveDate, false())

    return $concept
};

(:~ Central logic for patching an existing dataset concept statusCode, versionLabel, expirationDate and/or officialReleaseDate
    @param $authmap                 - required. Map derived from token
    @param $id                      - required. DECOR concept/@id to update
    @param $effectiveDate           - required. DECOR concept/@effectiveDate to update
    @param $recurse                 - optional as xs:boolean. Default: false. Allows recursion into child particles to apply the same updates
    @param $list                    - optional as xs:boolean. Default: false. Allows to test what will happen before actually applying it
    @param $statusCode              - optional as xs:string. Default: empty. If empty, does not update the statusCode
    @param $versionLabel            - optional as xs:string. Default: empty. If empty, does not update the versionLabel
    @param $expirationDate          - optional as xs:string. Default: empty. If empty, does not update the expirationDate 
    @param $officialReleaseDate     - optional as xs:string. Default: empty. If empty, does not update the officialReleaseDate 
:)
declare function utilde:setConceptStatus($authmap as map(*), $id as xs:string, $effectiveDate as xs:string?, $recurse as xs:boolean, $listOnly as xs:boolean, $newStatusCode as xs:string?, $newVersionLabel as xs:string?, $newExpirationDate as xs:string?, $newOfficialReleaseDate as xs:string?)  {
    (:get object for reference:)
    let $object                 := utillib:getConcept($id, $effectiveDate)
    let $decor                  := $object/ancestor::decor
    let $projectPrefix          := $decor/project/@prefix
    
    let $check                  :=
        if (count($object) = 1) then () else
        if ($object) then
            error($errors:SERVER_ERROR, 'Concept id ''' || $id || ''' effectiveDate ''' || $effectiveDate || ''' cannot be updated because multiple ' || count($object) || ' were found in: ' || string-join(distinct-values($object/ancestor::decor/project/@prefix), ' / ') || '. Please inform your database administrator.')
        else (
            error($errors:BAD_REQUEST, 'Concept id ''' || $id || ''' effectiveDate ''' || $effectiveDate || ''' cannot be updated because it cannot be found.')
        )
    let $check                  := utilde:checkConceptAccess($authmap, $decor)
       
    (: https://art-decor.atlassian.net/browse/AD30-259 :)
    let $check                  :=
        if ($object[@statusCode = 'cancelled'] and $object[not(@statusCode = $newStatusCode)]) then
            if ($object/ancestor::dataset[@statusCode = 'draft']) then () else (
                error($errors:BAD_REQUEST, 'Status transition not allowed from ' || $object/@statusCode || ' to ''' || $newStatusCode || ''', because the dataset is not in status draft but in status ''' || $object/ancestor::dataset/@statusCode || '''')
            )
        else ()
    
    let $testUpdate             := utillib:applyStatusProperties($authmap, $object, $object/@statusCode, $newStatusCode, $newVersionLabel, $newExpirationDate, $newOfficialReleaseDate, $recurse, true(), $projectPrefix)
    
    let $results                :=
        if ($testUpdate[self::error]) then $testUpdate 
        else if ($listOnly) then $testUpdate 
        else utillib:applyStatusProperties($authmap, $object, $object/@statusCode, $newStatusCode, $newVersionLabel, $newExpirationDate, $newOfficialReleaseDate, $recurse, false(), $projectPrefix)
    
    let $check                  :=
        if ($results[self::error] and not($listOnly)) then
         error($errors:BAD_REQUEST, string-join(
             for $e in $results[self::error]
             return $e/@itemname || ' id ''' || $e/@id || ''' effectiveDate ''' || $e/@effectiveDate || ''' cannot be updated: ' || data($e)
             , ' ')
         )
        else ()
    
    return ()
};

(:~ Central logic for updating an existing dataset concept
    @param $authmap         - required. Map derived from token
    @param $id              - required. DECOR concept/@id to update
    @param $effectiveDate   - required. DECOR concept/@effectiveDate to update
    @param $data            - required. DECOR concept xml element containing everything that should be in the updated concept
:)
declare function utilde:putConcept($authmap as map(*), $id as xs:string, $effectiveDate as xs:string, $data as element(concept)) {

    let $storedConcept          := utillib:getConcept($id, $effectiveDate)
    let $decor                  := $storedConcept/ancestor::decor
    let $projectPrefix          := $decor/project/@prefix

    let $check                  :=
        if ($storedConcept) then () else (
            error($errors:BAD_REQUEST, 'Concept with id ' || $id || ' and effectiveDate ' || $effectiveDate || ' does not exist')
        )
    
    let $check                  :=    
        if (count($storedConcept) gt 1) then (
            error($errors:SERVER_ERROR, 'Found multiple concepts for ''' || $id || ''' / ''' || $effectiveDate || '''. Expected 0..1. Alert your administrator as this should not be possible.')
        ) else ()      
    
    let $lock                   := utilde:checkConceptAccess($authmap, $decor, $id, $effectiveDate, true())
    
    let $check                  :=
        if ($storedConcept/@statusCode = $utilde:STATUSCODES-FINAL) then
            error($errors:BAD_REQUEST, concat('Concept cannot be edited in status ', $storedConcept/@statusCode, '. ', if ($storedConcept/@statusCode = 'pending') then 'You should switch back to status draft to edit.' else ()))
        else ()
    
    let $check                  :=
        if ($data[@id = $id] | $data[empty(@id)]) then () else (
            error($errors:BAD_REQUEST, concat('Concept SHALL have the same id as the concept id ''', $id, ''' used for updating. Found in request body: ', ($data/@id, 'null')[1]))
        )
    
    let $check                  :=
        if ($data[@effectiveDate = $effectiveDate] | $data[empty(@effectiveDate)]) then () else (
            error($errors:BAD_REQUEST, concat('Concept SHALL have the same effectiveDate as the concept effectiveDate ''', $effectiveDate, ''' used for updating. Found in request body: ', ($data/@effectiveDate, 'null')[1]))
        )
    
    let $check                  :=
        if ($data[@statusCode = $storedConcept/@statusCode] | $data[empty(@statusCode)]) then () else (
            error($errors:BAD_REQUEST, concat('Concept SHALL have the same statusCode as the concept statusCode ''', $storedConcept/@statusCode, ''' used for updating. Found in request body: ', ($data/@statusCode, 'null')[1]))
        )
    
    let $check                  := ruleslib:checkConcept($data, $storedConcept, 'update')
    
    let $preparedConcept        :=
        if ($data[valueDomain | @type[. = 'item']]) then utillib:prepareItemForUpdate($data, $storedConcept)
        else if ($data[concept | @type[. = 'group']]) then utillib:prepareGroupForUpdate($data, $storedConcept)
        (: already handled above :)
        else ()           
    
    let $intention              := if ($storedConcept[@statusCode = 'final']) then 'patch' else 'version'
    let $update                 := histlib:AddHistory($authmap?name, $decorlib:OBJECTTYPE-DATASETCONCEPT, $projectPrefix, $intention, $storedConcept)
    let $update                 := update replace $storedConcept with $preparedConcept
    let $update                 := update delete $lock
    
    return ()
};

(:~ Central logic for patching an existing transaction concept
    @param $authmap         - required. Map derived from token
    @param $id              - required. DECOR concept/@id to update
    @param $effectiveDate   - required. DECOR concept/@effectiveDate to update
    @param $transactionId   - required. DECOR transaction/@id this concept is in
    @param $transactionEffectiveDate   - required. DECOR transaction/@effectiveDate this concept is in
    @param $data            - required. DECOR concept xml element containing everything that should be in the updated concept
:)
declare function utilde:putTransactionConcept($authmap as map(*), $id as xs:string, $effectiveDate as xs:string, $transactionId as xs:string, $transactionEffectiveDate as xs:string, $data as element(concept)) {
    
    let $storedConcept          := utillib:getTransactionConcept($id, $effectiveDate, $transactionId, $transactionEffectiveDate)
    let $decor                  := $storedConcept/ancestor::decor
    let $projectPrefix          := $decor/project/@prefix

    let $check                  :=
        if ($storedConcept) then () else (
            error($errors:BAD_REQUEST, 'Transaction concept with id ' || $id || ' and effectiveDate ' || $effectiveDate || ' does not exist in transaction with id ' || ($storedConcept/ancestor::transaction)[1]/@id || ' and effectiveDate ' || ($storedConcept/ancestor::transaction)[1]/@effectiveDate)
        )
    
    let $lock                   := utilde:checkTransactionConceptAccess($authmap, $decor, $id, $effectiveDate, true(), $storedConcept)
    
    let $check                  :=
        if ($storedConcept/ancestor-or-self::concept/@statusCode = $utilde:STATUSCODES-FINAL) then
            error($errors:BAD_REQUEST, concat('Concept cannot be edited while it or any of its parents have one of status: ', string-join($utilde:STATUSCODES-FINAL, ', ')))
        else ()
    
    let $check                  :=
        if ($data[@id = $id]) then () else (
            error($errors:BAD_REQUEST, concat('Concept SHALL have the same id as the concept id ''', $id, ''' used for updating. Found in request body: ', ($data/@id, 'null')[1]))
        )
    
    let $check                  :=
        if ($data[@effectiveDate = $effectiveDate]) then () else (
            error($errors:BAD_REQUEST, concat('Concept SHALL have the same effectiveDate as the concept id ''', $effectiveDate, ''' used for updating. Found in request body: ', ($data/@effectiveDate, 'null')[1]))
        )
    
    let $check                  := ruleslib:checkTransactionConcept($data, $storedConcept, 'update')    

    (:adding the stored representingTemplate allows for merging in *association elements from the saved version rather than the incoming version.
      *association elements go through the patch operation, not through full represntingTemplate replacements :)
    let $preparedConcept        := utillib:prepareRepresentingTemplateConcept($data, $storedConcept/ancestor::dataset[1], $decor/project/@defaultLanguage)
    
    let $intention              := if ($storedConcept/ancestor::transaction[1][@statusCode = 'final']) then 'patch' else 'version'
    let $update                 := histlib:AddHistory($authmap?name, $decorlib:OBJECTTYPE-TRANSACTION, $projectPrefix, $intention, $storedConcept/ancestor::transaction[1])
    let $update                 := update replace $storedConcept with $preparedConcept
    let $update                 := update delete $lock
    
    return ()
};

(:~ Central logic for patching an existing dataset concept
    @param $authmap         - required. Map derived from token
    @param $id              - required. DECOR concept/@id to update
    @param $effectiveDate   - required. DECOR concept/@effectiveDate to update
    @param $data            - required. DECOR concept xml element containing everything that should be in the updated concept
    @return concept object as xml with json:array set on elements
:)
declare function utilde:patchConcept($authmap as map(*), $id as xs:string, $effectiveDate as xs:string, $data as element(parameters)) {

    let $storedConcept          := utillib:getConcept($id, $effectiveDate)
    let $decor                  := $storedConcept/ancestor::decor
    let $projectPrefix          := $decor/project/@prefix

    let $check                  :=
        if ($storedConcept) then () else (
            error($errors:BAD_REQUEST, 'Concept with id ' || $id || ' and effectiveDate ' || $effectiveDate || ' does not exist')
        )
    
    let $check                  :=    
        if (count($storedConcept) gt 1) then (
            error($errors:SERVER_ERROR, 'Found multiple concepts for ''' || $id || ''' / ''' || $effectiveDate || '''. Expected 0..1. Alert your administrator as this should not be possible.')
        ) else ()  
    
    let $lock                   := utilde:checkConceptAccess($authmap, $decor, $id, $effectiveDate, true())
    
    let $check                  :=
        if ($storedConcept/ancestor::concept/@statusCode = $utilde:STATUSCODES-FINAL) then
            error($errors:BAD_REQUEST, concat('Concept patched be added while any of its parents has one of status: ', string-join($utilde:STATUSCODES-FINAL, ', ')))
        else 
        if ($storedConcept[@statusCode = $utilde:STATUSCODES-FINAL]) then
            if ($data/parameter[@path = '/statusCode'][@op = 'replace'][not(@value = $utilde:STATUSCODES-FINAL)]) then () else 
            if ($data[count(parameter) = 1]/parameter[@path = '/statusCode']) then () else (
                error($errors:BAD_REQUEST, concat('Concept cannot be patched while it has one of status: ', string-join($utilde:STATUSCODES-FINAL, ', ')))
            )
        else ()
    
    let $check                  := utilde:checkConceptParameters($data, $storedConcept)
    
    let $intention              := if ($storedConcept[@statusCode = 'final']) then 'patch' else 'version'
    let $update                 := histlib:AddHistory($authmap?name, $decorlib:OBJECTTYPE-DATASETCONCEPT, $projectPrefix, $intention, $storedConcept)
    
    let $patch                  := utilde:patchConceptParameters($data, $storedConcept)
    
    (: after all the updates, the XML Schema order is likely off. Restore order :)
    let $originalConcept        := utillib:getOriginalForConcept($storedConcept)
    let $preparedConcept        := if ($storedConcept[@type[. = 'group'] | concept] | $originalConcept[@type = 'group']) 
        then utillib:prepareGroupForUpdate($storedConcept, $storedConcept)
        else utillib:prepareItemForUpdate($storedConcept, $storedConcept)
    
    let $update                 := update replace $storedConcept with $preparedConcept
    let $update                 := update delete $lock
    
    return ()
};

declare %private function utilde:checkConceptParameters($parameters as element(parameters), $concept as element(concept)*) {

    let $check                  :=
        if ($parameters[parameter]) then () else (
            error($errors:BAD_REQUEST, 'Submitted data shall be an array of ''parameter''.')
        )
    
    let $unsupportedops         := $parameters/parameter[not(@op = ('add', 'replace', 'remove'))]
    let $check                  :=
        if ($unsupportedops) then
            error($errors:BAD_REQUEST, 'Submitted parameters shall have supported ''op'' value. Found ''' || string-join(distinct-values($unsupportedops/@op), ''', ''') || ''', expected ''add'', ''replace'', or ''remove''') 
        else ()
    
    let $allowableInheritPaths  := ('/statusCode', '/canonicalUri', '/expirationDate', '/officialReleaseDate', '/versionLabel', '/comment', '/inherit', '/contains')
    let $checkn                 :=
        if ($concept[inherit | contains]) then
            if ($parameters/parameter[@path = '/inherit']/value/inherit[not(concat(@ref, @effectiveDate) = $concept/inherit/concat(@ref, @effectiveDate))]) then
                'A concept that inherits, does not allow patching of that inherit, except for inherit/localname. Attributes ref and effectiveDate SHALL match.'
            else
            if ($parameters/parameter[@path = '/contains']/value/contains[not(concat(@ref, @flexibility) = $concept/contains/concat(@ref, @flexibility))]) then
                'A concept that contains, does not allow patching of that contains, except for contains/localname. Attributes ref and flexibility SHALL match.'
            else
            if ($parameters/parameter[@path = ('/inherit', '/contains')][@op = 'remove']) then
                'A concept that inherits or contains, does not allow removal of inherit or contains through patch.'
            else
            if (count($parameters/parameter/@path) = count($parameters/parameter[@path = $allowableInheritPaths])) then () else (
                'A concept that inherits or contains, does not allow patching of ' || string-join($parameters/parameter[not(@path = $allowableInheritPaths)], ', ')
            )
        else (
            if (count($concept/name) - count($parameters/parameter[@op = 'remove'][@path = '/name']) + count($parameters/parameter[@op = 'add'][@path = '/name']) ge 1) then () else (
                'A concept SHALL have at least one name. You cannot remove every name.'
            )
            ,
            if ($parameters/parameter/@path = ('/inherit', '/contains')) then
                'A concept that does not inherit or contains SHALL NOT be patched for these paths.'
            else ()
            ,
            let $currentConceptType   := utillib:getOriginalForConcept($concept)/@type
            let $newConceptType       := ($parameters/parameter[@path = '/type'][not(@op = 'remove')]/@value)[last()]
            return
            if (($newConceptType, $currentConceptType)[1] = 'group') then
                if (($parameters/parameter[starts-with(@path, '/valueDomain')][last()])[not(@op = 'remove')]) then
                    'You are adding/replacing a valueDomain and switching to type group. A concept group SHALL NOT have a valueDomain.'
                else
                if (count($concept/valueDomain) - count($parameters/parameter[@op = 'remove'][@path = '/valueDomain']) + count($parameters/parameter[not(@op = 'remove')][@path = '/valueDomain']) lt 1) then () else (
                    if ($currentConceptType = 'group') then
                        'The stored concept is a group but has a valueDomain that you are not removing. A concept group SHALL NOT have a valueDomain.'
                    else (
                        'You are switching to concept type group and the current concept has a valueDomain that you are not removing. A concept group SHALL NOT have a valueDomain.'
                    )
                )
            else (
                if ($concept[concept]) then
                    'A concept item SHALL NOT have child concepts. You cannot switch the type to ''item'' while the group is non-empty'
                else (),
                if (count($concept/valueDomain) - count($parameters/parameter[@op = 'remove'][@path = '/valueDomain']) + count($parameters/parameter[not(@op = 'remove')][@path = '/valueDomain']) ge 1) then () else (
                    'A concept SHALL have a valueDomain. You cannot remove every valueDomain.'
                )
            )
        )

    let $check                  :=
        for $param in $parameters/parameter
        let $op                 := $param/@op
        let $path               := $param/@path
        let $value              := $param/@value
        let $pathpart           := substring-after($path, '/')
        return
            switch ($path)
            case '/statusCode' return (
                if ($op = 'remove') then
                    'Parameter path ''' || $path || ''' does not support ' || $op || '.'
                else 
                if (utillib:isStatusChangeAllowable($concept, $value)) then () else (
                    'Parameter ' || $op || ' not allowed for ''' || $path || ''' with value ''' || $value || '''. Supported are: ' || string-join(map:get($utillib:itemstatusmap, string($concept/@statusCode)), ', ') || '.'
                )
            )
            case '/type' return (
                if ($op = 'remove') then
                    'Parameter path ''' || $path || ''' does not support ' || $op
                else 
                if ($value = $utilde:CONCEPT-TYPE/enumeration/@value) then () else (
                    'Parameter ' || $op || ' not allowed for ''' || $path || ''' with value ''' || $value || '''. Supported are: ' || string-join($utilde:CONCEPT-TYPE/enumeration/@value, ', ') || '.'
                )
            )
            case '/expirationDate'
            case '/officialReleaseDate' return (
                if ($op = 'remove') then () else 
                if ($value castable as xs:dateTime) then () else (
                    'Parameter ' || $op || ' not allowed for ''' || $path || ''' with value ''' || $value || '''. Value SHALL be yyyy-mm-ddThh:mm:ss.'
                )
            )
            case '/canonicalUri'
            case '/versionLabel' return (
                if ($op = 'remove') then () else 
                if ($value[not(. = '')]) then () else (
                    'Parameter ' || $op || ' not allowed for ''' || $path || ''' with value ''' || $value || '''. Value SHALL NOT be empty.'
                )
            )
            case '/name' 
            case '/synonym' return (
                if ($param[count(value/*[name() = $pathpart]) = 1]) then ruleslib:checkBusinessNameWithLanguage($param/value/*[name() = $pathpart], $op, $path)
                else (
                    'Parameter ' || $op || ' of path ' || $path || ' not supported. Input SHALL have exactly one ' || $pathpart || ' under value. Found ' || count($param/value/*[name() = $pathpart]) || '.'
                )
            )
            case '/desc' 
            case '/source'
            case '/operationalization' 
            case '/rationale' 
            case '/comment' return (
                if ($param[count(value/*[name() = $pathpart]) = 1]) then ruleslib:checkFreeFormMarkupWithLanguage($param/value/*[name() = $pathpart], $op, $path)
                else (
                    'Parameter ' || $op || ' of path ' || $path || ' not supported. Input SHALL have exactly one ' || $pathpart || ' under value. Found ' || count($param/value/*[name() = $pathpart]) || '.'
                )
            )
            case '/property' return (
                if ($param[count(value/property) = 1]) then ruleslib:checkProperty($param/value/property, $op, $path) else (
                    'Parameter ' || $op || ' of path ' || $path || ' not supported. Input SHALL have exactly one ' || $pathpart || ' under value. Found ' || count($param/value/property) || '.'
                )
            )
            case '/relationship' return ruleslib:checkRelationship($param/value/relationship, $op, $path)
            case '/contains'
            case '/inherit' return (
                if ($param[count(value/*[name() = $pathpart]) = 1]) then ruleslib:checkFreeFormMarkupWithLanguage($param/value/*[name() = $pathpart]/localname, $op, $path) else (
                    'Parameter ' || $op || ' of path ' || $path || ' not supported. Input SHALL have exactly one ' || $pathpart || ' under value. Found ' || count($param/value/*[name() = $pathpart]) || '.'
                )
                (:'Parameter ' || $op || ' not allowed for ''' || $path || '''. Use /concept/{id}/{effectiveDate}/$inherit to manipulate inherit and contains':)
            )
            case '/valueDomain' return (
                if ($op = 'remove') then () else (
                    if ($op = 'replace') then
                        if (count($concept/valueDomain) le 1 or count($concept/valueDomain[@type = $param/value/valueDomain/@type]) le 1) then () else (
                            'Parameter ' || $op || ' ambiguous for ''' || $path || '''. Multiple valueDomains exist. Don''t know what to replace.'
                        )
                    else (),
                    if ($op = 'add') then
                        if ($concept/valueDomain) then
                            'Parameter ' || $op || ' not allowed for ''' || $path || '''. There already is a valueDomain and multiple are not allowed.'
                        else ()
                    else (),
                    
                    ruleslib:checkConceptValueDomain($param/value/valueDomain, $concept, $op, $path)
                )
            )
            default return (
                'Parameter ' || $op || ' not allowed for ''' || $path || '''. Path value not supported.'
            )
     return
        if (empty($checkn) and empty($check)) then () else (
            error($errors:BAD_REQUEST, string-join(($checkn, $check), ' '))
        )

};

declare %private function utilde:patchConceptParameters($parameters as element(parameters), $concept as element(concept)*) {
   
    for $param in $parameters/parameter
    return
        switch ($param/@path)
        case '/statusCode'
        case '/type' return (
            let $attname        := substring-after($param/@path, '/')
            let $new            := attribute {$attname} {$param/@value}
            let $stored         := $concept/@*[name() = $attname]
            
            return
            switch ($param/@op)
            case ('add') (: fall through :)
            case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $concept
            (:case ('remove') return update delete $stored:)
            default return ( (: unknown op :) )
        )
        case '/expirationDate'
        case '/officialReleaseDate'
        case '/canonicalUri'
        case '/versionLabel' return (
            let $attname        := substring-after($param/@path, '/')
            let $new            := attribute {$attname} {$param/@value}
            let $stored         := $concept/@*[name() = $attname]
            
            return
            switch ($param/@op)
            case ('add') (: fall through :)
            case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $concept
            case ('remove') return update delete $stored
            default return ( (: unknown op :) )
        )
        case '/name' 
        case '/desc' 
        case '/source'
        case '/operationalization' 
        case '/rationale' return (
            (: only one per language :)
            let $elmname        := substring-after($param/@path, '/')
            let $new            := utillib:prepareFreeFormMarkupWithLanguageForUpdate($param/value/*[name() = $elmname])
            let $stored         := $concept/*[name() = $elmname][@language = $param/value/*[name() = $elmname]/@language]
            
            return
            switch ($param/@op)
            case ('add') (: fall through :)
            case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $concept
            case ('remove') return update delete $stored
            default return ( (: unknown op :) )
        )
        case '/synonym'
        case '/comment' return ( 
            (: multiple possible per language :)
            let $elmname        := substring-after($param/@path, '/')
            let $new            := utillib:prepareFreeFormMarkupWithLanguageForUpdate($param/value/*[name() = $elmname])
            let $stored         := $concept/*[name() = $elmname][@language = $param/value/*[name() = $elmname]/@language][utillib:canonicalizeString(.) = utillib:canonicalizeString($new)]
            return
            switch ($param/@op)
            case ('add') (: fall through :)
            case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $concept
            case ('remove') return update delete $stored
            default return ( (: unknown op :) )
        )
        case '/relationship' return (
            let $new            := utillib:prepareDatasetRelationshipForUpdate($param/value/relationship)
            let $stored         := $concept/relationship[@ref = $new/@ref]
            let $stored         := if ($new/@flexibility) then $stored[@flexibility = $new/@flexibility] else $stored
            
            return
            switch ($param/@op)
            case ('add') return update insert $new into $concept
            case ('replace') return if ($stored) then update replace $stored with $new else update insert $new into $concept
            case ('remove') return update delete $stored
            default return ( (: unknown op :) )
        )
        case '/property' return (
            (: prepare the property element in parameter :)
            let $new            := utillib:prepareConceptPropertyForUpdate($param/value/property)
            (:
            let $check          := util:log('INFO', 'paramtr op ' || $param/@op)
            let $check          := util:log('INFO', 'concept: #properties=' || count($concept/property))
            :)
            (:
                find the correct stored concept/property elements by creating md5 for all already exsting concept/property 
                elements and add, replace or remove according to the parameters, build the return tree at the same time
            :)
            let $stored      := (
                for $c in $concept/property
                let $md5        := utillib:getMD54nodeset($c)
                (:
                let $check      := util:log('INFO', 'concept: property md5 ' || $md5 || ' paramtr md5 ' || $param/value/property/@md5)
                :)
                return
                    if ($md5 = $param/value/property/@md5)
                    then 
                        (: 
                            we found a matching element with what the front end has sent
                            if $c to be replaced use $new, 
                            if to be removed delete it, otherwise return unaltered $c 
                        :)
                        switch ($param/@op)
                        case ('replace') return ( update replace $c with $new, $c )
                        case ('remove')  return update delete $c
                        default return $c                    
                    else
                        (:
                            no match in md5, this is a foreign element = simply copy what we have and leave it
                        :)
                        $c,
                (: 
                    finally add a possible extra new element,
                    if @op = add add this as new element into the concept
                    if @op=replace + no md5 in parameter add this as new element into the concept
                :)
                switch ($param/@op)
                case ('add') return ( update insert $new into $concept, $new )
                case ('replace') return if ($param/value/property/@md5) then () else ( update insert $new into $concept, $new )
                default return ()
            )
            (:
            let $check          := util:log('INFO', 'concept: new #properties=' || count($stored))
            let $check          := util:log('INFO', 'paramtr: md5=' || $param/value/property/@md5 || ' att=' || string-join($param/value/property/@*, ', '))
            :)
            return $stored
        )
        case '/valueDomain' return (
            (: multiple possible :)
            let $elmname        := substring-after($param/@path, '/')
            
            (: build a temp valueDomain element, if needed with additions :)
            let $checkedValueDomain      :=
                if ( ($param/value/valueDomain[@type = ('code', 'ordinal')] and not($param/value/valueDomain/conceptList[@id | @ref]))
                      and $concept/@statusCode = 'new') then (
                    (: no concept list on a new coded concept, add one now, see AD30-1453 :)
                    <valueDomain>
                    {
                        $param/value/valueDomain/@*,
                        $param/value/valueDomain/node(),
                        <conceptList id="{concat($concept/@id, '.', replace($concept/@effectiveDate,'\D', ''), '.0')}"/>
                    }
                    </valueDomain>
                ) 
                else $param/value/valueDomain
                
            let $new            := utillib:handleConceptValueDomain($checkedValueDomain)
            let $stored         := ($concept/valueDomain[@type = $new/@type] | $concept/valueDomain)[1]
            
            return
            switch ($param/@op)
            case ('add') return update insert $new into $concept
            case ('replace') return if ($stored) then update replace $stored with $new else ()
            case ('remove') return update delete $concept/valueDomain[@type = $new/@type][count(property) = count($new/property)][count(example) = count($new/example)][empty(conceptList | $new/conceptList) or conceptList/(@id | @ref) = $new/conceptList/(@id | @ref)]
            default return ( (: unknown op :) )
        )
        case '/inherit'
        case '/contains' return (
            let $elmname        := substring-after($param/@path, '/')
            let $new            := element {$elmname} {$concept/*[name() = $elmname][1]/@*, $param/value/*[name() = $elmname][1]/localname}
            let $stored         := $concept/*[name() = $elmname]
            
            return
            switch ($param/@op)
            case 'add'
            case 'replace' return 
                if ($stored) then (
                    for $localname in $new/localname
                    let $s  := $stored/localname[@language = $localname/@language]
                    return
                        if ($s) then
                            if ($localname[. = '']) then
                                update delete $s
                            else (
                                update replace $s with $localname
                            )
                        else ( 
                            update insert $localname into $stored
                        )
                )
                else ()
            (:case 'remove':)
            default return ( (: unknown op :) )
        )
        default return ( (: unknown path :) )
};

(:~ Retrieve DECOR concept association list from a transaction or dataset :)

declare function utilde:getConceptAssociationList($id as xs:string, $effectiveDate as xs:string?, $transactionId as xs:string?, $transactionEffectiveDate as xs:string?, $projectPrefixOrId as xs:string?, $projectVersion as xs:string?, $projectLanguage as xs:string?, $associationMode as xs:string?, $path as xs:string?) {
    
    let $associationMode        := if ($associationMode) then $associationMode else if (empty($transactionId)) then 'normal' else 'all'
    
    (: get and check the concept
        - as a dataset concept concept in dataset context (no transactionId), 
        - as a transaction concept in transaction (no path) and/or path (contained) context 
    :)
    let $storedConcept          := utilde:getConceptInPath($id, $effectiveDate, $transactionId, $transactionEffectiveDate, (), (), (), $path)

    let $decor                  := $storedConcept/ancestor::decor
    
    let $projectVersion         := $storedConcept/ancestor::decor/@versionDate
    let $language               := $storedConcept/ancestor::decor/project/@defaultLanguage
    
    (: if dataset               - the dataset concept not asked in a transaction context :)
    (: if transaction and path  - get back to the original dataset concept asked for :)
    (: if transaction           - the dataset concept the transaction concept is based on :)
    let $datasetConcept         := 
        if ($storedConcept[ancestor::dataset]) then $storedConcept
        else if ($path) then utillib:getConcept($id, $effectiveDate, $projectVersion, ())
        else if ($storedConcept[@id]) then (utillib:getConcept($storedConcept/@id, $storedConcept/@effectiveDate)) 
        else if ($storedConcept[@ref]) then (utillib:getConcept($storedConcept/@ref, $storedConcept/@flexibility[. castable as xs:dateTime])) else ()
    
    let $originalConcept        := if ($datasetConcept) then utillib:getOriginalForConcept($datasetConcept) else ()
    
    let $containedConcept       := $storedConcept/containedTransaction/descendant-or-self::containedConcept[@ref = $id]
    
    return if ($storedConcept) then utillib:getConceptAssociations(($containedConcept, $storedConcept)[1], $originalConcept, false(), $associationMode, true(), $projectLanguage) else ()
};

(:~ Central logic for patching an existing dataset or transaction concept map
    @param $authmap         - required. Map derived from token
    @param $id              - required. DECOR concept/@id to update
    @param $effectiveDate   - required. DECOR concept/@effectiveDate to update
    @param $data            - required. DECOR concept xml element containing everything that should be in the updated concept
    @return concept object as xml with json:array set on elements
:)
declare function utilde:patchConceptAssociation($authmap as map(*), $id as xs:string, $effectiveDate as xs:string, $transactionId as xs:string?, $transactionEffectiveDate as xs:string?, $data as element(parameters), $path as xs:string?) {

    let $associationMode        := if ($transactionId) then 'all' else 'normal'
        
    (: get and check the concept
        - as a dataset concept in dataset context (no transactionId), 
        - as a transaction concept in transaction (no path) and/or path (contained) context 
    :)
    let $storedConcept          := utilde:getConceptInPath($id, $effectiveDate, $transactionId, $transactionEffectiveDate, (), (), (), $path)

    let $decor                  := $storedConcept/ancestor::decor
    
    let $check                  := if (empty($transactionId)) then utilde:checkConceptAccess($authmap, $decor) else  utilde:checkTransactionConceptAccess($authmap, $decor)
    
    let $projectVersion         := $storedConcept/ancestor::decor/@versionDate
    let $language               := $storedConcept/ancestor::decor/project/@defaultLanguage
    
    (: if dataset               - the dataset concept not asked in a transaction context :)
    (: if transaction and path  - get back to the original dataset concept asked for :)
    (: if transaction           - the dataset concept the transaction concept is based on :)
    let $datasetConcept         := 
        if ($storedConcept[ancestor::dataset]) then $storedConcept
        else if ($path) then utillib:getConcept($id, $effectiveDate, $projectVersion, ())
        else if ($storedConcept[@id]) then (utillib:getConcept($storedConcept/@id, $storedConcept/@effectiveDate)) 
        else if ($storedConcept[@ref]) then (utillib:getConcept($storedConcept/@ref, $storedConcept/@flexibility[. castable as xs:dateTime])) else ()
    
    let $check                  := if ($path) then utilde:checkConceptInPath($id, $effectiveDate, $datasetConcept, $path) else ()

    let $check                  :=
        if ($datasetConcept) then () 
        else if ($transactionId) then 
            error($errors:BAD_REQUEST, 'Concept with id ' || $id || ' and effectiveDate ' || $effectiveDate || ' was found in the transaction with id ' || $transactionId || ' and effectiveDate ' || $transactionEffectiveDate || ', but not in the connected dataset')
        else (
            error($errors:BAD_REQUEST, 'Concept with id ' || $id || ' and effectiveDate ' || $effectiveDate || ' does not exist')
        )
    
    let $check                  := utilde:checkConceptAssociationParameters($data, $storedConcept, $datasetConcept)

    let $isContainedConcept     := not(empty($path)) and exists($storedConcept/containedTransaction/descendant-or-self::containedConcept)
    
    let $storedContainedConcept := 
        if ($isContainedConcept) then $storedConcept/containedTransaction/descendant-or-self::containedConcept[@ref = $datasetConcept/@id] else ()

    (: prepare containedConcept if it's not yet in the containedTransaction :)
    let $addCc                  := 
        if ($isContainedConcept and empty($storedContainedConcept)) then 
            update insert
                <containedConcept>
                {
                    attribute ref {$datasetConcept/@id},
                    attribute flexibility {$datasetConcept/@effectiveDate}
                }
                </containedConcept> 
            following $storedConcept/containedTransaction/containedConcept[last()]
        else ()
    
    let $containedConcept       := 
        if ($isContainedConcept) then if ($storedContainedConcept) then ($storedContainedConcept) else  
            $storedConcept/containedTransaction/containedConcept[@ref = $datasetConcept/@id][last()] 
        else ()
    
    let $check                  :=
        if (empty($path) and $storedConcept) then () else if ($containedConcept) then () else ( 
            error($errors:BAD_REQUEST, 'Concept with id ' || $id || ' and effectiveDate ' || $effectiveDate || ' was found in the transaction with id ' || $transactionId || ' and effectiveDate ' || $transactionEffectiveDate || ', but not with a contained transaction for path ''' || $path || '''.')
        )
    
    let $update                 := utilde:patchConceptAssociationParameters($data, ($containedConcept, $storedConcept)[1], $datasetConcept, $transactionId)
    let $update                 := 
        if ($containedConcept) then 
            update replace $containedConcept with utilde:minimalisticPrepareConcept($containedConcept) 
        else (
            update replace $storedConcept with utilde:minimalisticPrepareConcept($storedConcept)
        )
    
    let $containedConcept       := 
        if ($isContainedConcept) then if ($storedContainedConcept) then ($storedContainedConcept) else  
            $storedConcept/containedTransaction/containedConcept[@ref = $datasetConcept/@id][last()] 
        else ()
        
    (: now we check if the new added containedConcept has some overriding  - if not delete it:)
    let $delete                 := 
        if ($storedContainedConcept) then () else if ($containedConcept[(@* except (@ref | @flexibility)) | * ]) then () else (
            update delete $containedConcept
        )

    return utilde:getConceptAssociationList($id, $effectiveDate, $transactionId, $transactionEffectiveDate, (), (), (), $associationMode, $path)
};

(: assume all was well already but only order restoration is necessary. Also: skip empty associations when actual exist 
    (only possible with remove + replace/add path in a single call which the api supports but the ui does not) :)
declare function utilde:minimalisticPrepareConcept($concept as element()) as element() {
    element {name($concept)}
    {
        $concept/@*,
        $concept/(* except (terminologyAssociation | additionalAssociation | identifierAssociation | containedTransaction)),
        let $ta := $concept/terminologyAssociation[@code | @valueSet | @codeSystem]
        let $aa := $concept/additionalAssociation[@code | @valueSet | @codeSystem]
        let $ia := $concept/identifierAssociation[@ref]
        return (
            if ($ta) then $ta else $concept/(terminologyAssociation except $ta),
            if ($aa) then $aa else $concept/(additionalAssociation except $aa),
            if ($ia) then $ia else $concept/(identifierAssociation except $ia)
        )
        ,
        $concept/containedTransaction
    }
};

(: storedConcept might be a dataset concept or a transaction concept. 
    - If it is a transaction concept then any *association elements in the parameters count as override of the dataset *associations that should act as constraint 
    - if storedConcept is dataset concept then all *association elements in the parameters are regular updates
:)
declare %private function utilde:checkConceptAssociationParameters($parameters as element(parameters), $storedConcept as element(concept), $datasetConcept as element(concept)?) {

    let $check                  :=
        if ($parameters[parameter]) then () else (
            error($errors:BAD_REQUEST, 'Submitted data shall be an array of ''parameter''.')
        )
    let $unsupportedops         := $parameters/parameter[not(@op = ('add', 'replace', 'remove'))]
    let $check                  :=
        if ($unsupportedops) then
            error($errors:BAD_REQUEST, 'Submitted parameters shall have supported ''op'' value. Found ''' || string-join(distinct-values($unsupportedops/@op), ''', ''') || ''', expected ''add'', ''replace'', or ''remove''') 
        else ()
    
    (: There are three types of associations;
    1. DatasetConcepts. Expect concept/@id=@conceptId, optionally concept/@effectiveDate=@conceptFlexibility, @code+@codeSystem+@displayName + optionally @equivalence
    2. Concept value domain conceptlist. Expect concept/@id=@conceptId, No @conceptFlexibility, @ref + optionally @flexibility and/or @strength
    3. Concept value domain conceptlist concept. Expect concept/@id=@conceptId, No @conceptFlexibility, @code+@codeSystem+@displayName + optionally @equivalence
    :)
    let $check                  :=
        for $param in $parameters/parameter
        let $op                 := $param/@op
        let $path               := $param/@path
        let $elmname            := substring-after($param/@path, '/')
        let $value              := $param/value/*[name() = $elmname]
        return
            switch ($path)
            case '/identifierAssociation' (:fall through :)
            case '/terminologyAssociation'
            case '/additionalAssociation'
            return (
                if (count($value) = 1) then ruleslib:checkConceptAssociations($value, $storedConcept, $datasetConcept, $op, $path, $parameters)
                else (
                    'Parameter ' || $op || ' not allowed for ''' || $path || '''. value SHALL contain a single ' || $elmname || ' element/object. Found: ' || count($value) 
                )
            )
            default return (
                'Parameter ' || $op || ' not allowed for ''' || $path || '''. Path value not supported'
            )
     
     return
        if (empty($check)) then () else (
            error($errors:BAD_REQUEST,  string-join ($check, ' '))
        )
};

declare %private function utilde:patchConceptAssociationParameters($parameters as element(parameters), $concept as element()*, $datasetConcept as element(concept)*, $transactionId as xs:string?) {

    let $decor                  := $concept/ancestor::decor
    
    for $param in $parameters/parameter
    return
        switch ($param/@path)
        case '/terminologyAssociation' 
        case '/additionalAssociation' return (
            (: only one per language :)
            let $elmname        := substring-after($param/@path, '/')
            let $new            := 
                switch ($elmname)
                case 'terminologyAssociation' return utillib:prepareTerminologyAssociationForUpdate($param/value/*[name() = $elmname], not(empty($transactionId)))
                case 'additionalAssociation' return utillib:prepareAdditionalAssociationForUpdate($param/value/*[name() = $elmname], not(empty($transactionId)))
                default return ()
            let $valueSet       := if ($new[@valueSet]) then utillib:getValueSet((), (), (), $new/@valueSet, $new/@flexibility, false(), true()) else ()
            
            (: if the transaction concept does not have any listings yet for this id, we copy what the dataset concept has first so we can work from there :)
            let $add            :=
                if ($concept[ancestor::transaction][empty(*[@conceptId = $new/@conceptId])]) then (
                    let $datasetConceptAssociations := 
                        for $assoc in utillib:getConceptAssociations($datasetConcept)
                        return
                            if ($elmname = 'terminologyAssociation' and $assoc[self::terminologyAssociation]) then utillib:prepareTerminologyAssociationForUpdate($assoc, not(empty($transactionId)))
                            else 
                            if ($elmname = 'additionalAssociation' and $assoc[self::additionalAssociation]) then utillib:prepareAdditionalAssociationForUpdate($assoc, not(empty($transactionId)))
                            else ()
                    
                    return 
                        if ($datasetConceptAssociations[@conceptId = $new/@conceptId]) then
                            update insert $datasetConceptAssociations[@conceptId = $new/@conceptId] into $concept 
                        else () 
                ) 
                else ()
            
            (: should not have multiple connections to the same valueSet (regardless of version), so delete those first in case we're updating strength :)
            (: should not have multiple connections to the same code/codeSystem (regardless of version), so delete those first in case we're updating equivalence :)
            let $delete         := 
                if ($new[@valueSet]) then 
                    if ($transactionId) then (
                        update delete $concept/*[name() = name($new)][@conceptId = $new/@conceptId][empty(@valueSet | @code)],
                        update delete $concept/*[name() = name($new)][@conceptId = $new/@conceptId][@valueSet = $new/@valueSet]
                    )
                    else (
                        update delete $decor/terminology/*[name() = name($new)][@conceptId = $new/@conceptId][@valueSet = $new/@valueSet]
                    )
                
                else if ($new[@code]) then
                    if ($transactionId) then (
                        update delete $concept/*[name() = name($new)][@conceptId = $new/@conceptId][empty(@valueSet | @code)],
                        update delete $concept/*[name() = name($new)][@conceptId = $new/@conceptId][@code = $new/@code][@codeSystem = $new/@codeSystem]
                    )
                    else (
                        update delete $decor/terminology/*[name() = name($new)][@conceptId = $new/@conceptId][@code = $new/@code][@codeSystem = $new/@codeSystem]
                    )
                
                else if ($transactionId) then update delete $concept/*[name() = name($new)][@conceptId = $new/@conceptId] 
                else ()
            
            return
            switch ($param/@op)
            case ('add') (: fall through :)
            case ('replace') return (
                let $updateTerminology  := if ($decor/terminology) then () else update insert <terminology/> following $decor/ids
                let $updateAssociation  :=
                    if ($transactionId) then update insert $new into $concept  
                    else if ($decor/terminology/terminologyAssociation) then update insert $new following $decor/terminology/terminologyAssociation[last()] 
                    else if ($decor/terminology/*) then update insert $new preceding $decor/terminology/*[1] 
                    else update insert $new into $decor/terminology
                    
                let $updateAssociation          :=
                    if (empty($valueSet)) then () else utilde:addValueSetRef($decor, $valueSet/@ident, $valueSet/@url, $valueSet/@id, $valueSet/@name, ($valueSet/@displayName, $valueSet/@name)[1])
                
                return ()
            )
            case ('remove') return (
                (: if we removed the last terminologyAssociation or additionalAssociation from a transaction concept then we need to 
                add a marker that makes the 'non-binding' explicit, otherwise the dataset bindings would be reinstated :)
                if ($transactionId) then
                    if ($new[empty(@code | @codeSystem | @valueSet)]) then ((: we were asked to remove an empty terminologyAssociation. this was already done before this line, so nothing left to do :)) 
                    else (
                        if ($concept[empty(*[name() = name($new)][@conceptId = $new/@conceptId])]) then (
                            let $new : = element {name($new)} {$new/@conceptId | $new/@conceptFlexibility | $new/@effectiveDate | $new/@lastModifiedDate | $new/@expirationDate | $new/@officialReleaseDate}
                            return
                                switch ($elmname)
                                case 'terminologyAssociation' return update insert utillib:prepareTerminologyAssociationForUpdate($new, true()) into $concept
                                case 'additionalAssociation' return update insert utillib:prepareAdditionalAssociationForUpdate($new, true()) into $concept
                                default return ()
                        )
                    else ()
                )
                else ()
            )
            default return ( (: unknown op :) )
        )
        case '/identifierAssociation' return (
            (: only one per language :)
            let $elmname        := substring-after($param/@path, '/')
            let $new            := utillib:prepareIdentifierAssociationForUpdate($param/value/*[name() = $elmname], not(empty($transactionId)))
            
            (: if the transaction concept does not have any listings yet for this id, we copy what the dataset concept has first so we can work from there :)
            let $add            :=
                if ($concept[ancestor::transaction][empty(*[@conceptId = $new/@conceptId])]) then (
                    let $datasetConceptAssociations := 
                        for $assoc in utillib:getConceptAssociations($datasetConcept)
                        return
                            if ($elmname = 'identifierAssociation' and $assoc[self::identifierAssociation]) then utillib:prepareIdentifierAssociationForUpdate($assoc, not(empty($transactionId)))
                            else ()
                    
                    return 
                    if ($datasetConceptAssociations) then 
                        update insert $datasetConceptAssociations[@conceptId = $new/@conceptId] into $concept 
                    else ()
                ) 
                else ()
            
            let $delete         := 
                if ($new[@ref]) then 
                    if ($transactionId) then (
                        update delete $concept/identifierAssociation[@conceptId = $new/@conceptId][empty(@ref)],
                        update delete $concept/identifierAssociation[@conceptId = $new/@conceptId][@ref = $new/@ref]
                    )
                    else (
                        update delete $decor/ids/identifierAssociation[@conceptId = $new/@conceptId][@ref = $new/@ref]
                    )
                else if ($transactionId) then update delete $concept/identifierAssociation[@conceptId = $new/@conceptId] 
                else ()
            
            return
            switch ($param/@op)
            case ('add') (: fall through :)
            case ('replace') return (
                if ($transactionId) then update insert $new into $concept
                else if ($decor/ids/*) then update insert $new following $decor/ids/*[last()]
                else update insert $new into $decor/ids
            )
            case ('remove') return (
                (: if we removed the last identifierAssociation from a transaction concept then we need to 
                add a marker that makes the 'non-binding' explicit, otherwise the dataset bindings would be reinstated :)
                if ($transactionId) then
                    if ($new[empty(@ref)]) then ((: we were asked to remove an empty identifierAssociation. this was already done before this line, so nothing left to do :)) 
                    else if ($concept[empty(identifierAssociation[@conceptId = $new/@conceptId])]) then (
                        let $new    := <identifierAssociation>{$new/@conceptId | $new/@conceptFlexibility | $new/@effectiveDate | $new/@lastModifiedDate | $new/@expirationDate | $new/@officialReleaseDate}</identifierAssociation>
                        return update insert utillib:prepareIdentifierAssociationForUpdate($new, true()) into $concept
                    ) 
                    else ()
                else ()
            )
            default return ( (: unknown op :) )
        )
        default return ( (: unknown path :) )
};

(:~ Function to get a number of additional properties for a concept/contains that helps a user understand what the containment is pointing to. 
    @param $contains concept/contains element expected to carry ref and in most cases flexibility
    @param $containConcept target concept of $contains. If you already got that concept in the calling function, you may supply it, otherwise this function looks up the concept
    @param $originalConcept original concept of $containConcept. If you already got that concept in the calling function, you may supply it, otherwise this function looks up the concept, which MAY be the very same concept as $containConcept
    @return At the very least the properties already present on $contains are returned. If the target is found, additional properties are also included
:)
declare %private function utilde:conceptExpandedContains($contains as element(contains), $containConcept as element(concept)?, $originalConcept as element(concept)?) as element(contains) {
    
    let $containConcept         := if ($containConcept) then $containConcept else utillib:getConcept($contains/@ref, $contains/@flexibility)
    let $originalConcept        := if ($originalConcept) then $originalConcept else utillib:getOriginalForConcept($containConcept)
    
    return
    <contains>
    {
        $contains/@ref,
        $contains/@flexibility
        ,
        if ($containConcept) then (
            $containConcept/ancestor::decor/project/@prefix,
            attribute datasetId {$containConcept/ancestor::dataset/@id},
            attribute datasetEffectiveDate {$containConcept/ancestor::dataset/@effectiveDate},
            attribute iType {$originalConcept/@type}, 
            attribute iStatusCode {$containConcept/@statusCode}, 
            attribute iEffectiveDate {$containConcept/@effectiveDate},
            if ($containConcept[@expirationDate]) then attribute iExpirationDate {$containConcept/@expirationDate} else (),
            if ($containConcept[@versionLabel]) then attribute iVersionLabel {$containConcept/@versionLabel} else (),
            attribute iddisplay {utillib:getNameForOID($contains/@ref, (), $containConcept/ancestor::decor)},
            attribute localInherit {$containConcept/ancestor::decor/project/@prefix = $contains/ancestor::decor/project/@prefix},
            if ($containConcept[@id = $originalConcept/@id][@effectiveDate = $originalConcept/@effectiveDate]) then () else (
                attribute originalId {$originalConcept/@id}, 
                attribute originalEffectiveDate {$originalConcept/@effectiveDate}, 
                attribute originalStatusCode {$originalConcept/@statusCode}, 
                if ($originalConcept[@expirationDate]) then attribute originalExpirationDate {$originalConcept/@expirationDate} else (),
                if ($originalConcept[@versionLabel]) then attribute originalVersionLabel {$originalConcept/@versionLabel} else (),
                attribute originalPrefix {$originalConcept/ancestor::decor/project/@prefix}
            )
        ) 
        else attribute linkedartefactmissing {true()}
        ,
        $contains/localname
    }
    </contains>
};

(:~ Function to get a number of additional properties for a concept/relationship that helps a user understand what the relationship is pointing to. 
    @param $relationship concept/relationship element expected to carry type and ref and in most cases flexibility
    @param $referredConcept target concept of $relationship. If you already got that concept in the calling function, you may supply it, otherwise this function looks up the concept
    @param $originalConcept original concept of $referredConcept. If you already got that concept in the calling function, you may supply it, otherwise this function looks up the concept, which MAY be the very same concept as $referredConcept
    @return At the very least the properties already present on $relationship are returned. If the target is found, additional properties are also included
:)
declare %private function utilde:conceptExpandedRelationship($relationship as element(relationship), $referredConcept as element(concept)?, $originalConcept as element(concept)?) as element(relationship) {
    
    let $language               := $relationship/ancestor::decor/project/@defaultLanguage
    let $referredConcept        := if ($referredConcept) then $referredConcept else utillib:getConcept($relationship/@ref, $relationship/@flexibility)
    let $originalReferredConcept:= if ($originalConcept) then $originalConcept else utillib:getOriginalForConcept($referredConcept)[1]
    
    return
        <relationship>
        {
            $relationship/@type,
            $relationship/@ref,
            $relationship/@flexibility
            ,
            if ($referredConcept) then (
                $referredConcept/ancestor::decor/project/@prefix,
                attribute datasetId {$referredConcept/ancestor::dataset/@id},
                attribute datasetEffectiveDate {$referredConcept/ancestor::dataset/@effectiveDate},
                attribute iType {$originalConcept/@type}, 
                attribute iStatusCode {$referredConcept/@statusCode}, 
                if ($referredConcept[@expirationDate]) then attribute iExpirationDate {$referredConcept/@expirationDate} else (),
                if ($referredConcept[@versionLabel]) then attribute iVersionLabel {$referredConcept/@versionLabel} else (),
                attribute iddisplay {utillib:getNameForOID($relationship/@ref, (), $referredConcept/ancestor::decor)},
                attribute localInherit {$referredConcept/ancestor::decor/project/@prefix = $relationship/ancestor::decor/project/@prefix},
                for $n in $referredConcept/ancestor::dataset[1]/name
                return
                    <datasetName>{$n/@*, $n/node()}</datasetName>
                ,
                $originalConcept/name,
                if ($originalConcept/name[@language = $language]) then () else (
                    <name language="{$language}">{data($originalConcept/name[1])}</name>
                )
            ) else ()
        }
        </relationship>
};

(:~ Function to get community info on a concept (if any) 
    @param $associationset Set of associations from one or more communities
    @return community element carrying its name, displayName, desc, relevant prototypes, and relevant associations
:)
declare %private function utilde:conceptExpandedCommunity($associationset as element(association)*) as element(community)* {
    
    for $associations in $associationset
    let $communityPrefix        := $associations/ancestor::community/@name
    group by $communityPrefix
    return
        <community name="{$communityPrefix}">
        {
            $associations[1]/ancestor::community/@displayName,
            $associations[1]/ancestor::community/desc
        }
            <prototype>
            {
                if ($associations[1]/ancestor::community/prototype/@ref) then (
                    (: could be http://... or some relative path e.g. ../../../core/DECOR-communityADA.xml :)
                    let $service-uri  := $associations[1]/ancestor::community/prototype/@ref
                    let $external     :=
                        if (starts-with($service-uri, 'http')) then (
                            let $requestHeaders := 
                                <http:request method="GET" href="{$service-uri}" timeout="120">
                                    <http:header name="Content-Type" value="application/xml"/>
                                    <http:header name="Cache-Control" value="no-cache"/>
                                    <http:header name="Max-Forwards" value="1"/>
                                </http:request>
                            let $server-response := http:send-request($requestHeaders)
                            return
                                switch ($server-response[1]/@status)
                                case '200' return $server-response[position() gt 1]/prototype
                                default return (
                                    (:error($errors:SERVER_ERROR, 'Mycommunity name="' || $associations[1]/ancestor::community/(@displayName, @name)[1] || '" has a reference for its protoypes that cannot be resolved: ' || $service-uri):)
                                )
                        )
                        else (
                            doc(resolve-uri($associations[1]/ancestor::community/prototype/@ref, util:collection-name($associations[1])))/prototype
                        )
                    
                    return (
                        $external/data[@type = $associations//data/@type]
                    )
                )
                else (
                    $associations[1]/ancestor::community/prototype/data[@type = $associations//data/@type]
                )
            }
            </prototype>
            <associations>
            {
                for $association in $associations
                return
                    <association>
                    {
                        $association/@*,
                        $association/data
                    }
                    </association>
            }
            </associations>
        </community>
};

declare %private function utilde:checkConceptAccess($authmap as map(*), $decor as element(decor)) as element()? {
    utilde:checkConceptAccess($authmap, $decor, (), (), false(), false())
};

declare %private function utilde:checkConceptAccess($authmap as map(*), $decor as element(decor), $id as xs:string?, $effectiveDate as xs:string?, $checkLock as xs:boolean) as element()? {
    utilde:checkConceptAccess($authmap, $decor, $id, $effectiveDate, $checkLock, false())
};

declare %private function utilde:checkConceptAccess($authmap as map(*), $decor as element(decor), $id as xs:string?, $effectiveDate as xs:string?, $checkLock as xs:boolean, $breakLock as xs:boolean) as element()? {

    let $check              :=
        if (decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-DATASETS)) then () else (
            error($errors:FORBIDDEN, concat('User ', $authmap?name, ' does not have sufficient permissions to modify concepts in project ', $decor/project/@prefix, '. You have to be an active author in the project.'))
        )

    let $lock               := if ($checkLock) then (
        let $lock           := decorlib:getLocks($authmap, $id, $effectiveDate, ())
        let $lock           := if ($lock) then $lock else decorlib:setLock($authmap, $id, $effectiveDate, $breakLock)
        return
            if ($lock) then () else (
                error($errors:FORBIDDEN, concat('User ', $authmap?name, ' does not have a lock for this concept (anymore). Get a lock first.'))
            )    
        )
        else ()

    return $lock
};

declare %private function utilde:checkTransactionConceptAccess($authmap as map(*), $decor as element(decor)) as element()? {
    utilde:checkTransactionConceptAccess($authmap, $decor, (), (), false(), ())
};

declare %private function utilde:checkTransactionConceptAccess($authmap as map(*), $decor as element(decor), $id as xs:string?, $effectiveDate as xs:string?, $checkLock as xs:boolean, $storedConcept as element(concept)?) as element()? {

    let $check                  :=
        if (decorlib:authorCanEditP($authmap, $decor, $decorlib:SECTION-SCENARIOS)) then () else (
            error($errors:FORBIDDEN, concat('User ', $authmap?name, ' does not have sufficient permissions to modify concepts in project ', $decor/project/@prefix, '. You have to be an active author in the project.'))
        )

    return
        if ($checkLock) then (
            let $lock           := decorlib:getLocks($authmap, ($storedConcept/ancestor::transaction)[1]/@id, ($storedConcept/ancestor::transaction)[1]/@effectiveDate, ())
            let $lock           := if ($lock) then $lock else decorlib:setLock($authmap, $id, $effectiveDate, false())
            return
                if ($lock) then $lock else (
                    error($errors:FORBIDDEN, concat('User ', $authmap?name, ' does not have a lock for this concept (anymore). Get a lock first.'))
                )    
            )
        else ()
};

declare %private function utilde:addValueSetRef($decor as element(), $repoPrefix as xs:string, $repoUrl as xs:string, $valueSetId as xs:string, $valueSetName as xs:string, $valueSetDisplayName as xs:string) as item()* {
    
    let $valueSetRefElm     := <valueSet ref="{$valueSetId}" name="{$valueSetName}" displayName="{$valueSetDisplayName}"/>
    let $buildingBlockElm   := <buildingBlockRepository url="{$repoUrl}" ident="{$repoPrefix}"/>
    
    let $addValueSetRef      :=
        if ($decor//valueSet[@id = $valueSetId] | $decor//valueSet[@ref = $valueSetId]) then () else (
            let $dummy1 := update insert $valueSetRefElm following $decor/terminology/*[last()]
            let $dummy2 := 
                if ($decor/project/buildingBlockRepository[@url=$buildingBlockElm/@url][@ident=$buildingBlockElm/@ident][empty(@format)] |
                    $decor/project/buildingBlockRepository[@url=$buildingBlockElm/@url][@ident=$buildingBlockElm/@ident][@format='decor']) then ('false') else (
                    update insert $buildingBlockElm following $decor/project/(author|reference|restURI|defaultElementNamespace|contact)[last()]
                )
            
            return 
                if ($dummy2='false') then 'ref' else 'ref-and-bbr'
        )
    
    return ()
};

declare %private function utilde:getConceptInPath($id as xs:string, $effectiveDate as xs:string?, $transactionId as xs:string?, $transactionEd as xs:string?, $projectPrefixOrId as xs:string?, $projectVersion as xs:string?, $projectLanguage as xs:string?, $path as xs:string?) as element(concept) {

    (: transactionConcept is retrieved in two different context -
        option 1: as a stand-alone concept - the id and effectiveDate of the path are the conceptId and conceptEd
        response options
            - no containedTransaction: on top level the transaction details 
            - containedTransaction and no override: on top level the transaction details 
        option 2: as a target in a (nested) containedTransaction  - the first part of the target (path parameter) is the toplevel conceptId of the the contained transaction 
            response on top level the target containedConcept in the transactionConcept with containedTransaction
    :)
    if (empty($transactionId)) then (
        let $datasetConcept := utillib:getConcept($id, $effectiveDate, $projectPrefixOrId, $projectVersion, $projectLanguage)
        return
            if ($datasetConcept) then $datasetConcept else (
                error($errors:BAD_REQUEST, 'Concept ''' || $id || ''' / ''' || $effectiveDate || ''' is not found.')
            )
    )
    else (
        let $conceptId              := if ($path) then tokenize($path, '/')[1] else $id
        let $conceptEd              := if ($path) then () else $effectiveDate
        
        let $transactionConcept     := utillib:getTransactionConcept($conceptId, $conceptEd, $transactionId, $transactionEd, $projectPrefixOrId, $projectVersion, $projectLanguage)
        
        let $check                  :=    
            if (count($transactionConcept) gt 1) then (
                error($errors:SERVER_ERROR, 'Found multiple concepts for ''' || $conceptId || ''' / ''' || $conceptEd || '''. Expected 0..1. Alert your administrator as this should not be possible.')
            ) else ()
        
        let $check                  := if (string-length($path) gt 0 and $transactionConcept) then utilde:checkSubConceptInPath($transactionConcept, tokenize($path, '/')[position() gt 1]) else ()
        
        return
            if ($transactionConcept) then $transactionConcept else
            if (string-length($path) gt 0) then
                error($errors:BAD_REQUEST, 'Transaction concept ''' || $id || ''' / ''' || $effectiveDate || ''' (transaction ''' || $transactionId || ''' / ''' || $transactionEd || ''' path ''' || $path || ''') is not found.')
            else (
                error($errors:BAD_REQUEST, 'Transaction concept ''' || $id || ''' / ''' || $effectiveDate || ''' (transaction ''' || $transactionId || ''' / ''' || $transactionEd || ''') is not found.')
            )
    )
};
declare %private function utilde:checkSubConceptInPath($concept as element(concept), $path as xs:string*) {
    let $dataset                :=
        if ($concept[ancestor::representingTemplate]) then
            utillib:getDataset($concept/ancestor::representingTemplate/@sourceDataset, $concept/ancestor::representingTemplate/@sourceDatasetFlexibility)
        else ()
    let $datasetConcept         := 
        if ($dataset) then 
            $dataset//concept[@id = $concept/@ref]
        else (
            $concept
        )
        
    let $check                  :=    
        if (count($datasetConcept) gt 1) then (
            error($errors:SERVER_ERROR, 'Found multiple concepts for ''' || $concept/@ref || '''. Expected 0..1. Alert your administrator as this should not be possible.')
        ) else ()
    
    let $nextConceptId          := $path[1]
    let $nextDatasetConcept     := utillib:getConcept(string($datasetConcept/contains/@ref), $datasetConcept/contains/@flexibility)
    
    let $check                  :=
        if ($nextDatasetConcept) then () else
        if ($datasetConcept/contains) then
            error($errors:BAD_REQUEST, 'Concept ''' || $concept/(@id | @ref) || ''' does not contain a concept so path ' || string-join($path, '/') || ' cannot be traversed.')
        else (
            error($errors:BAD_REQUEST, 'Concept ''' || $concept/(@id | @ref) || ''' containment not found. Please check dataset.')
        )
    
    let $nextDatasetConcept     := $nextDatasetConcept/descendant-or-self::concept[@id = $nextConceptId][1]
    
    let $check                  :=
        if ($nextDatasetConcept) then () else (
            error($errors:BAD_REQUEST, 'Concept ''' || $concept/(@id | @ref) || ''' containment is not, nor contains ''' || $nextConceptId || '''.')
        )
    
    return
        if ($path[2]) then utilde:checkSubConceptInPath($nextDatasetConcept, $path[position() gt 1]) else ()
};

declare %private function utilde:checkConceptInPath($id as xs:string, $effectiveDate as xs:string?, $concept as element(concept), $path as xs:string) {

    let $toplevelTarget         := tokenize($path, '/')[1]
    let $childTarget            := tokenize($path, '/')[last()]
    
    (: we should be sure the concept matches the target concept in the path :)
    return
        if ($concept/contains) then
        if ($id = ($toplevelTarget, $childTarget)) then () else (
             error($errors:BAD_REQUEST, 'Contained concept for concept ''' || $id || ''' / ''' || $effectiveDate || ''' and path ''' || $path || ''' do not match.')
        )
        else if ($id = $childTarget) then () else (
             error($errors:BAD_REQUEST, 'Contained concept for concept ''' || $id || ''' / ''' || $effectiveDate || ''' and path ''' || $path || ''' do not match.')
        )
};
xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
import module namespace sm      = "http://exist-db.org/xquery/securitymanager";
import module namespace xmldb   = "http://exist-db.org/xquery/xmldb";
import module namespace repo    = "http://exist-db.org/xquery/repo";

declare namespace util           = "http://exist-db.org/xquery/util";
declare namespace json           = "http://www.json.org";

(: The following external variables are set by the repo:deploy function :)

(: file path pointing to the exist installation directory :)
(:declare variable $home external;:)
(: path to the directory containing the unpacked .xar package :)
(:declare variable $dir external;:)
(: the target collection into which the app is deployed :)
(:declare variable $target external;:)
(:install path for art (/db, /db/apps), no trailing slash :)
declare variable $root := repo:get-root();

declare %private function local:getArtIndexV4() as element() {
<collection xmlns="http://exist-db.org/collection-config/1.0" xmlns:xs="http://www.w3.org/2001/XMLSchema"  xmlns:xforms="http://www.w3.org/2002/xforms" xmlns:fr="http://orbeon.org/oxf/xml/form-runner" xmlns:xhtml="http://www.w3.org/1999/xhtml" xmlns:xsl="http://www.w3.org/1999/XSL/Transform">
    <!-- art index definition for eXist 5.3. and up -->
    <index>
        <range>
            <create qname="xsl:attribute" type="xs:string"/>
            <create qname="xforms:output" type="xs:string"/>
            <create qname="xforms:label" type="xs:string"/>
            <create qname="fr:label" type="xs:string"/>
            <create qname="@id" type="xs:string"/>
            <create qname="@ref" type="xs:string"/>
            <create qname="@label" type="xs:string"/>
            <create qname="@title" type="xs:string"/>
            <create qname="@value" type="xs:string"/>
        </range>
    </index>
</collection>
};
declare %private function local:getArtDataIndexV4() as element() {
<collection xmlns="http://exist-db.org/collection-config/1.0" xmlns:xs="http://www.w3.org/2001/XMLSchema">
    <!-- art-data index definition for eXist 5.3 and up -->
    <index>
        <lucene>
            <analyzer class="org.apache.lucene.analysis.standard.StandardAnalyzer">
                <param name="stopwords" type="org.apache.lucene.analysis.util.CharArraySet"/>
            </analyzer>
            <text qname="name"/>
            <text qname="synonym"/>
            <text qname="desc"/>
            <text qname="@name"/>
            <text qname="@displayName"/>
        </lucene>
        <range>
            <create qname="@id" type="xs:string"/>
            <create qname="@label" type="xs:string"/>
            <create qname="@language" type="xs:string"/>
            <create qname="@name" type="xs:string"/>
            <create qname="@notifier" type="xs:string"/>
            <create qname="@notify" type="xs:string"/>
            <create qname="@prefix" type="xs:string"/>
            <create qname="@packageRoot" type="xs:string"/>
            <create qname="@ref" type="xs:string"/>
            <create qname="@title" type="xs:string"/>
            <create qname="@updated" type="xs:string"/>
            <create qname="@user" type="xs:string"/>
            <create qname="@value" type="xs:string"/>
            <create qname="@xml:lang" type="xs:string"/>
        </range>
    </index>
</collection>
};
declare %private function local:getDecorIndexV4() as element() {
<collection xmlns="http://exist-db.org/collection-config/1.0" xmlns:xs="http://www.w3.org/2001/XMLSchema">
    <!-- decor index definition for eXist 5.3 -->
    <index>
        <lucene>
            <analyzer class="org.apache.lucene.analysis.standard.StandardAnalyzer">
                <param name="stopwords" type="org.apache.lucene.analysis.util.CharArraySet"/>
            </analyzer>
            <text qname="name"/>
            <text qname="synonym"/>
            <text qname="desc"/>
            <text qname="@name"/>
            <text qname="@displayName"/>
        </lucene>
        <range>
            <create qname="@bbrident" type="xs:string"/>
            <create qname="@bbrurl" type="xs:string"/>
            <create qname="@canonicalUri" type="xs:string"/>
            <create qname="@code" type="xs:string"/>
            <create qname="@codeSystem" type="xs:string"/>
            <create qname="@concept" type="xs:string"/>
            <create qname="@conceptId" type="xs:string"/>
            <create qname="@conceptFlexibility" type="xs:string"/>
            <create qname="@contains" type="xs:string"/>
            <create qname="@date" type="xs:string"/>
            <create qname="@displayName" type="xs:string"/>
            <create qname="@deeplinkprefixservices" type="xs:string"/>
            <create qname="@effectiveDate" type="xs:string"/>
            <create qname="@elementId" type="xs:string"/>
            <create qname="@experimental" type="xs:string"/>
            <create qname="@flexibility" type="xs:string"/>
            <create qname="@id" type="xs:string"/>
            <create qname="@ident" type="xs:string"/>
            <create qname="@key" type="xs:string"/>
            <create qname="@name" type="xs:string"/>
            <create qname="@notifier" type="xs:string"/>
            <create qname="@private" type="xs:string"/>
            <create qname="@prefix" type="xs:string"/>
            <create qname="@questionnaireId" type="xs:string"/>
            <create qname="@questionnaireEffectiveDate" type="xs:string"/>
            <create qname="@ref" type="xs:string"/>
            <create qname="@repository" type="xs:string"/>
            <create qname="@representingQuestionnaire" type="xs:string"/>
            <create qname="@representingQuestionnaireFlexibility" type="xs:string"/>
            <create qname="@root" type="xs:string"/>
            <create qname="@sourceDataset" type="xs:string"/>
            <create qname="@sourceDatasetFlexibility" type="xs:string"/>
            <create qname="@statusCode" type="xs:string"/>
            <create qname="@templateId" type="xs:string"/>
            <create qname="@transactionRef" type="xs:string"/>
            <create qname="@url" type="xs:string"/>
            <create qname="@username" type="xs:string"/>
            <create qname="@valueSet" type="xs:string"/>
            <create qname="@versionDate" type="xs:string"/>
            <create qname="@type" type="xs:string"/>
        </range>
    </index>
</collection>
(:
<collection xmlns="http://exist-db.org/collection-config/1.0" xmlns:xs="http://www.w3.org/2001/XMLSchema">
    <!-- decor index definition for eXist 5.3 and up -->
    <index>
        <lucene>
            <analyzer class="org.apache.lucene.analysis.standard.StandardAnalyzer">
                <param name="stopwords" type="org.apache.lucene.analysis.util.CharArraySet"/>
            </analyzer>
            <text qname="name"/>
            <text qname="synonym"/>
            <text qname="desc"/>
            <text qname="@name"/>
            <text qname="@displayName"/>
        </lucene>
        <range>
            <create qname="@canonicalUri" type="xs:string"/>
            <create qname="@code" type="xs:string"/>
            <create qname="@codeSystem" type="xs:string"/>
            <create qname="@concept" type="xs:string"/>
            <create qname="@conceptId" type="xs:string"/>
            <!--<create qname="@conceptFlexibility" type="xs:string"/>-->
            <create qname="@contains" type="xs:string"/>
            <create qname="@date" type="xs:string"/>
            <!--<create qname="@displayName" type="xs:string"/>-->
            <!--<create qname="@deeplinkprefixservices" type="xs:string"/>-->
            <!--<create qname="@effectiveDate" type="xs:string"/>-->
            <create qname="@elementId" type="xs:string"/>
            <create qname="@experimental" type="xs:string"/>
            <!--<create qname="@flexibility" type="xs:string"/>-->
            <create qname="@id" type="xs:string"/>
            <!--<create qname="@ident" type="xs:string"/>-->
            <create qname="@key" type="xs:string"/>
            <!--<create qname="@name" type="xs:string"/>-->
            <!--<create qname="@notifier" type="xs:string"/>-->
            <create qname="@private" type="xs:string"/>
            <create qname="@prefix" type="xs:string"/>
            <create qname="@ref" type="xs:string"/>
            <create qname="@repository" type="xs:string"/>
            <create qname="@root" type="xs:string"/>
            <create qname="@sourceDataset" type="xs:string"/>
            <!--<create qname="@sourceDatasetFlexibility" type="xs:string"/>-->
            <!--<create qname="@statusCode" type="xs:string"/>-->
            <create qname="@templateId" type="xs:string"/>
            <!--<create qname="@transactionRef" type="xs:string"/>-->
            <!--<create qname="@url" type="xs:string"/>-->
            <create qname="@username" type="xs:string"/>
            <create qname="@valueSet" type="xs:string"/>
            <create qname="@versionDate" type="xs:string"/>
            <create qname="@type" type="xs:string"/>
            
            <!-- cached decor project from other servers -->
            <create qname="cacheme">
                <field name="cacheme-bbrident" match="@bbrident" type="xs:string"/>
                <field name="cacheme-bbrurl" match="@bbrurl" type="xs:string"/>
            </create>
            <!-- compiled decor releases have these markers -->
            <create qname="decor">
                <field name="decor-versionDate" match="@versionDate" type="xs:string"/>
                <field name="decor-language" match="@language" type="xs:string"/>
            </create>
            <!--<create qname="project">
                <field name="project-prefix" match="@prefix" type="xs:string"/>
            </create>-->
            <!--<create qname="project">
                <field name="project-id" match="@id" type="xs:string"/>
            </create>-->
            <!-- baseId -->
            <!--create qname="baseId">
                <field name="baseId-id" match="@id" type="xs:string"/>
            </create-->
            <create qname="dataset">
                <field name="dataset-id" match="@id" type="xs:string"/>
                <field name="dataset-effectiveDate" match="@effectiveDate" type="xs:string"/>
            </create>
            <create qname="concept">
                <field name="concept-id" match="@id" type="xs:string"/>
                <field name="concept-effectiveDate" match="@effectiveDate" type="xs:string"/>
            </create>
            <create qname="valueSet">
                <field name="valueSet-id" match="@id" type="xs:string"/>
                <field name="valueSet-effectiveDate" match="@effectiveDate" type="xs:string"/>
            </create>
            <create qname="codeSystem">
                <field name="codeSystem-id" match="@id" type="xs:string"/>
                <field name="codeSystem-effectiveDate" match="@effectiveDate" type="xs:string"/>
            </create>
            <create qname="scenario">
                <field name="scenario-id" match="@id" type="xs:string"/>
                <field name="scenario-effectiveDate" match="@effectiveDate" type="xs:string"/>
            </create>
            <create qname="transaction">
                <field name="transaction-id" match="@id" type="xs:string"/>
                <field name="transaction-effectiveDate" match="@effectiveDate" type="xs:string"/>
            </create>
            <!-- transaction representingTemplate connected to a dataset -->
            <create qname="representingTemplate">
                <field name="representingTemplate-sourceDataset" match="@sourceDataset" type="xs:string"/>
                <field name="representingTemplate-sourceDatasetFlexibility" match="@sourceDatasetFlexibility" type="xs:string"/>
            </create>
            <!-- transaction representingTemplate connected to a template -->
            <create qname="representingTemplate">
                <field name="representingTemplate-ref" match="@ref" type="xs:string"/>
                <field name="representingTemplate-flexibility" match="@flexibility" type="xs:string"/>
            </create>
            <!-- transaction representingTemplate connected to a concept -->
            <create qname="concept">
                <field name="concept-ref" match="@ref" type="xs:string"/>
                <field name="concept-flexibility" match="@flexibility" type="xs:string"/>
            </create>
            <!-- template association for a concept -->
            <create qname="concept">
                <field name="concept-ref" match="@ref" type="xs:string"/>
                <field name="concept-effectiveDate" match="@effectiveDate" type="xs:string"/>
            </create>
            <create qname="template">
                <field name="template-id" match="@id" type="xs:string"/>
                <field name="template-effectiveDate" match="@effectiveDate" type="xs:string"/>
            </create>
            <create qname="templateAssociation">
                <field name="templateAssociation-id" match="@templateId" type="xs:string"/>
                <field name="templateAssociation-effectiveDate" match="@effectiveDate" type="xs:string"/>
            </create>
            <!-- connection to a concept -->
            <create qname="terminologyAssociation">
                <field name="terminologyAssociation-conceptId" match="@conceptId" type="xs:string"/>
                <field name="terminologyAssociation-conceptFlexibility" match="@conceptFlexibility" type="xs:string"/>
            </create>
            <!-- dataset concept connection to a value set -->
            <create qname="terminologyAssociation">
                <field name="terminologyAssociation-valueSet" match="@valueSet" type="xs:string"/>
                <field name="terminologyAssociation-flexibility" match="@flexibility" type="xs:string"/>
            </create>
            <!-- connection to a concept -->
            <create qname="identifierAssociation">
                <field name="identifierAssociation-conceptId" match="@conceptId" type="xs:string"/>
                <field name="identifierAssociation-conceptFlexibility" match="@conceptFlexibility" type="xs:string"/>
            </create>
            <!-- template element or attribute connection to a value set -->
            <create qname="vocabulary">
                <field name="vocabulary-valueSet" match="@valueSet" type="xs:string"/>
                <field name="vocabulary-flexibility" match="@flexibility" type="xs:string"/>
            </create>
            <!-- template element connection to a template -->
            <create qname="element">
                <field name="element-contains" match="@contains" type="xs:string"/>
                <field name="element-flexibility" match="@flexibility" type="xs:string"/>
            </create>
            <!-- concept inherit from other concept -->
            <create qname="inherit">
                <field name="inherit-ref" match="@ref" type="xs:string"/>
                <field name="inherit-effectiveDate" match="@effectiveDate" type="xs:string"/>
            </create>
            <!-- concept contains -->
            <create qname="contains">
                <field name="contains-ref" match="@ref" type="xs:string"/>
                <field name="contains-flexibility" match="@flexibility" type="xs:string"/>
            </create>
            <!-- dataset, concept, template etc. relationship -->
            <create qname="relationship">
                <field name="relationship-ref" match="@ref" type="xs:string"/>
                <field name="relationship-flexibility" match="@flexibility" type="xs:string"/>
            </create>
            <!-- template -->
            <create qname="include">
                <field name="include-ref" match="@ref" type="xs:string"/>
                <field name="include-flexibility" match="@flexibility" type="xs:string"/>
            </create>
            <!-- issue -->
            <create qname="object">
                <field name="object-id" match="@id" type="xs:string"/>
                <field name="object-effectiveDate" match="@effectiveDate" type="xs:string"/>
            </create>
            <!-- my community -->
            <create qname="object">
                <field name="object-ref" match="@ref" type="xs:string"/>
                <field name="object-flexibility" match="@flexibility" type="xs:string"/>
            </create>
        </range>
    </index>
</collection>
:)
};
declare %private function local:getIGIndexV4() as element() {
<collection xmlns="http://exist-db.org/collection-config/1.0" xmlns:xs="http://www.w3.org/2001/XMLSchema">
    <!-- decor index definition for eXist 5.3 -->
    <index>
        <lucene>
            <analyzer class="org.apache.lucene.analysis.standard.StandardAnalyzer">
                <param name="stopwords" type="org.apache.lucene.analysis.util.CharArraySet"/>
            </analyzer>
            <text qname="@name"/>
            <text qname="title"/>
            <text qname="desc"/>
        </lucene>
        <range>
            <create qname="@canonicalUri" type="xs:string"/>
            <create qname="@effectiveDate" type="xs:string"/>
            <create qname="@id" type="xs:string"/>
            <create qname="@name" type="xs:string"/>
            <create qname="@projectId" type="xs:string"/>
        </range>
    </index>
</collection>
};
declare %private function local:getDecorCoreIndexV4() as element() {
<collection xmlns="http://exist-db.org/collection-config/1.0" xmlns:xs="http://www.w3.org/2001/XMLSchema">
    <!-- decor/core index definition for eXist 5.3 and up -->
    <index>
        <range>
            <create qname="@key" type="xs:string"/>
            <create qname="@name" type="xs:string"/>
            <create qname="@packageRoot" type="xs:string"/>
        </range>
    </index>
</collection>
};
(: keep in sync with art/modules/fix-object-history.xquery :)
declare %private function local:getDecorHistoryIndexV4() as element() {
<collection xmlns="http://exist-db.org/collection-config/1.0" xmlns:xs="http://www.w3.org/2001/XMLSchema">
    <!-- decor/history index definition for eXist 5.3 and up -->
    <index>
        <range>
            <create qname="@artefactType" type="xs:string"/>
            <create qname="@projectPrefix" type="xs:string"/>
            <create qname="@artefactId" type="xs:string"/>
            <create qname="@artefactEffectiveDate" type="xs:string"/>
            <create qname="@date" type="xs:string"/>
        </range>
    </index>
</collection>
};
declare %private function local:getDecorReleasesIndexV4() as element() {
<collection xmlns="http://exist-db.org/collection-config/1.0" xmlns:xs="http://www.w3.org/2001/XMLSchema">
    <!-- decor/releases index definition for eXist 5.3 and up -->
    <index>
        <range>
            <create qname="@contains" type="xs:string"/>
            <create qname="@defaultLanguage" type="xs:string"/>
            <create qname="@effectiveDate" type="xs:string"/>
            <create qname="@flexibility" type="xs:string"/>
            <create qname="@id" type="xs:string"/>
            <create qname="@prefix" type="xs:string"/>
            <create qname="@questionnaireId" type="xs:string"/>
            <create qname="@questionnaireEffectiveDate" type="xs:string"/>
            <create qname="@ref" type="xs:string"/>
            <create qname="@representingQuestionnaire" type="xs:string"/>
            <create qname="@representingQuestionnaireFlexibility" type="xs:string"/>
            <create qname="@sourceDataset" type="xs:string"/>
            <create qname="@sourceDatasetFlexibility" type="xs:string"/>
            <create qname="@templateId" type="xs:string"/>
            <create qname="@valueSet" type="xs:string"/>
            <create qname="@versionDate" type="xs:string"/>
            <!--<create qname="decor">
                <field name="decor-language" match="@language" type="xs:string"/>
                <field name="decor-versionDate" match="@versionDate" type="xs:string"/>
            </create>
            <create qname="project">
                <field name="project-prefix" match="@prefix" type="xs:string"/>
                <field name="project-defaultLanguage" match="@defaultLanguage" type="xs:string"/>
            </create>-->
        </range>
    </index>
</collection>
};
declare %private function local:getHL7IndexV4() as element() {
<collection xmlns="http://exist-db.org/collection-config/1.0" xmlns:xs="http://www.w3.org/2001/XMLSchema">
    <!-- hl7 index definition for eXist 5.3 and up -->
    <index xmlns:hl7="urn:hl7-org:v3">
        <range>
            <create qname="@code" type="xs:string"/>
            <create qname="@codeSystem" type="xs:string"/>
            <create qname="@extension" type="xs:string"/>
            <create qname="@message" type="xs:string"/>
            <create qname="@name" type="xs:string"/>
            <create qname="@ref" type="xs:string"/>
            <create qname="@root" type="xs:string"/>
            <create qname="@value" type="xs:string"/>
        </range>
    </index>
</collection>
};

(: Generic function for building an element to a string needed to determine if an element is overwritten 
    building is on on attributes and text() 
:)
declare function local:buildElementString($elements as element()*) as xs:string*  {
    serialize(local:canonicalizeElement($elements))
};

declare function local:canonicalizeElement($elements as element()*) as element()*  {
    for $elm in $elements
    return
        element {name($elm)} {
            for $att in $elm/(@* except @json:*) order by name($att) return $att[not(. = '')],
            for $node in $elm/node()
            return
                typeswitch ($node)
                case element() return local:canonicalizeElement($node)
                case text() return normalize-space($node)
                default return ( (: skip comments and processing-instructions :) )                
        }
};

(: helper function for creating top level database collection and index definitions required for Art webapplication :)
declare %private function local:createTopCollections() {
    let $system-version     := tokenize(system:get-version(), '\.')[1]
    (: new range appears stable from version 4 and up:)
    let $use-new-range      := if ($system-version castable as xs:integer) then xs:integer($system-version) ge 4 else false()
    let $artConf            := if ($use-new-range) then local:getArtIndexV4() else ()
    
    let $artDataConf        := if ($use-new-range) then local:getArtDataIndexV4() else ()
    
    (: cache + data :)
    let $decorConf          := if ($use-new-range) then local:getDecorIndexV4() else ()
    
    (: core - not sure why this index is needed :)
    (:let $decorCoreConf      := if ($use-new-range) then local:getDecorCoreIndexV4() else ():)
    
    let $decorHistoryConf   := if ($use-new-range) then local:getDecorHistoryIndexV4() else ()
    
    (:$decorImplementationGuidesConf:)
    let $decorIGsConf       := if ($use-new-range) then local:getIGIndexV4() else ()
    
    let $decorReleasesConf  := if ($use-new-range) then local:getDecorReleasesIndexV4() else ()
    
    let $hl7Conf            := if ($use-new-range) then local:getHL7IndexV4() else ()
    
    return (
        (:/db/apps collections:)
        for $coll in ('ada','art-data','decor/cache','decor/data/projects','decor/history','decor/implementationguides','decor/releases','decor/scheduled-tasks','hl7','terminology','terminology-data')
        let $ttt  := xmldb:create-collection($root, $coll)
        let $tt   := sm:chmod(xs:anyURI($ttt), 'rwxrwsr-x')
        let $tt   := sm:chown(xs:anyURI($ttt), 'admin:decor')
        return 
            ()
        ,
        (:/db/system collections:)
        (:for $coll in ('art','art-data','decor/cache','decor/core','decor/data','decor/history','decor/implementationguides','decor/releases','hl7'):)
        for $coll in ('art','art-data','decor/cache','decor/data','decor/history','decor/implementationguides','decor/releases','hl7')
        return (
            xmldb:create-collection(concat('/db/system/config', $root), $coll)
        )
        ,
        (:we used to have 1 index on all of decor. splitting that up into cache, data and releases:)
        if (doc-available(concat('/db/system/config', $root, 'decor/collection.xconf'))) then (
            xmldb:remove(concat('/db/system/config', $root, 'decor'),'collection.xconf')
        ) else ()
        ,
        (:== indexes ==:)
        let $index-file := concat('/db/system/config', $root, 'art/collection.xconf')
        return
        if (doc-available($index-file) and local:buildElementString(doc($index-file)/*) = local:buildElementString($artConf)) then () else (
            xmldb:store(concat('/db/system/config', $root, 'art'),'collection.xconf', $artConf),
            xmldb:reindex(concat($root,'art'))
        )
        ,
        let $index-file := concat('/db/system/config',$root, 'art-data/collection.xconf')
        return
        if (doc-available($index-file) and local:buildElementString(doc($index-file)/*) = local:buildElementString($artDataConf)) then () else (
            xmldb:store(concat('/db/system/config', $root, 'art-data'),'collection.xconf', $artDataConf),
            xmldb:reindex(concat($root,'art-data'))
        )
        (:,
        let $index-file := concat('/db/system/config',$root, 'decor/core/collection.xconf')
        return
        if (doc-available($index-file) and local:buildElementString(doc($index-file)/*) = local:buildElementString($decorCoreConf)) then () else (
            xmldb:store(concat('/db/system/config', $root, 'decor/core'),'collection.xconf', $decorCoreConf),
            xmldb:reindex(concat($root,'decor/core'))
        ):)
        ,
        for $coll in ('decor/cache', 'decor/data')
        let $index-file := concat('/db/system/config', $root, $coll, '/collection.xconf')
        return
        if (doc-available($index-file) and local:buildElementString(doc($index-file)/*) = local:buildElementString($decorConf)) then () else (
            xmldb:store(concat('/db/system/config',$root, $coll), 'collection.xconf', $decorConf),
            if (xmldb:collection-available(concat($root, $coll))) then (
                xmldb:reindex(concat($root,$coll))
            ) else ()
        )
        ,
        for $coll in ('decor/history')
        let $index-file := concat('/db/system/config', $root, $coll, '/collection.xconf')
        return
        if (doc-available($index-file) and local:buildElementString(doc($index-file)/*) = local:buildElementString($decorHistoryConf)) then () else (
            xmldb:store(concat('/db/system/config',$root, $coll), 'collection.xconf', $decorHistoryConf),
            if (xmldb:collection-available(concat($root, $coll))) then (
                xmldb:reindex(concat($root,$coll))
            ) else ()
        )
        ,
        for $coll in ('decor/implementationguides')
        let $index-file := concat('/db/system/config', $root, $coll, '/collection.xconf')
        return
        if (doc-available($index-file) and local:buildElementString(doc($index-file)/*) = local:buildElementString($decorIGsConf)) then () else (
            xmldb:store(concat('/db/system/config',$root, $coll), 'collection.xconf', $decorIGsConf),
            if (xmldb:collection-available(concat($root, $coll))) then (
                xmldb:reindex(concat($root,$coll))
            ) else ()
        )
        ,
        for $coll in ('decor/releases')
        let $index-file := concat('/db/system/config', $root, $coll, '/collection.xconf')
        return
        if (doc-available($index-file) and local:buildElementString(doc($index-file)/*) = local:buildElementString($decorReleasesConf)) then () else (
            xmldb:store(concat('/db/system/config',$root, $coll), 'collection.xconf', $decorReleasesConf),
            if (xmldb:collection-available(concat($root, $coll))) then (
                xmldb:reindex(concat($root,$coll))
            ) else ()
        )
        ,
        let $index-file := concat('/db/system/config',$root,'hl7/collection.xconf')
        return
        if (doc-available($index-file) and local:buildElementString(doc($index-file)/*) = local:buildElementString($hl7Conf)) then () else (
            xmldb:store(concat('/db/system/config', $root, 'hl7'),'collection.xconf', $hl7Conf),
            xmldb:reindex(concat($root,'hl7'))
        )
    )
};

(: helper function for creating database groups required for Art webapplication :)
declare %private function local:addUsersAndGroups() {
    if (sm:group-exists('debug')) then () else (
        sm:create-group('debug','admin','Group to switch on Orbeon debug view for user')
    )
    ,
    if (sm:group-exists('decor')) then () else (
        sm:create-group('decor','admin','Group for general access to DECOR files')
    )
    ,
    if (sm:group-exists('decor-admin')) then () else (
        sm:create-group('decor-admin','admin','Group for DECOR project admins')
    )
    ,
    if (sm:group-exists('terminology')) then () else (
        sm:create-group('terminology','admin','General terminology group')
    )
    ,
    if (sm:group-exists('editor')) then () else (
        sm:create-group('editor','admin','Group to let users edit in general')
    )
    ,
    if (sm:group-exists('issues')) then () else (
        sm:create-group('issues','admin','Group to let users create issues')
    )
    ,
    if (sm:group-exists('terminology')) then () else (
        sm:create-group('terminology','admin','General terminology group')
    )
    ,
    if (sm:group-exists('terminology-admin')) then () else (
        sm:create-group('terminology-admin','admin','Group for terminology admins')
    )
    ,
    if (sm:group-exists('tools')) then () else (
        sm:create-group('tools','admin','General tools group')
    )
    ,
    if (sm:get-group-members('decor') = 'admin') then () else sm:add-group-member('decor', 'admin')
    ,
    if (sm:get-group-members('terminology') = 'admin') then () else sm:add-group-member('terminology', 'admin')
    ,
    if (sm:user-exists('api-user')) then (
        if (sm:get-group-members('decor') = 'api-user') then () else sm:add-group-member('decor', 'api-user'),
        if (sm:get-group-members('terminology') = 'api-user') then () else sm:add-group-member('terminology', 'api-user')
    )
    else (
        sm:create-account('api-user', util:uuid(), 'decor', ('decor', 'terminology'))
    )
    ,
    if (sm:user-exists('api-admin')) then (
        if (sm:get-group-members('dba') = 'api-admin') then () else sm:add-group-member('dba', 'api-admin'),
        if (sm:get-group-members('decor') = 'api-admin') then () else sm:add-group-member('decor', 'api-admin'),
        if (sm:get-group-members('terminology') = 'api-admin') then () else sm:add-group-member('terminology', 'api-admin')
    ) 
    else (
        sm:create-account('api-admin', util:uuid(), 'decor', ('dba', 'decor', 'terminology'))
    )
};

declare %private function local:addIndexConfig() {
    let $apiConf            := 
        <collection xmlns="http://exist-db.org/collection-config/1.0">
            <triggers><!--<trigger class="org.exist.extensions.exquery.restxq.impl.RestXqTrigger"/>--></triggers>
        </collection>
    
    (:== indexes ==:)
    (: /db/apps/api collection :)
    let $index-file := concat('/db/system/config', $root, 'api/collection.xconf')
    let $index-coll := xmldb:create-collection(concat('/db/system/config', $root), 'api')
    
    let $api-index-create             :=
        if (doc-available($index-file) and local:buildElementString(doc($index-file)/*) = local:buildElementString($apiConf)) then () else (
            xmldb:store($index-coll,'collection.xconf', $apiConf),
            xmldb:reindex(substring-after($index-coll, '/db/system/config'))
        )
    
    (:let $triggerConf        :=
        <collection xmlns="http://exist-db.org/collection-config/1.0">
          <triggers>
            <!-- create update copy move delete -->
            <trigger event="create,update,copy,move,delete" class="org.exist.collections.triggers.XQueryTrigger">
              <parameter name="url" value="xmldb:exist://{$root}api/modules/library/trigger.xql"/>
            </trigger>
          </triggers>
        </collection>:)
    (: /db/apps/decor/trigger collection :)
    (:let $index-file := concat('/db/system/config', $root, 'decor/trigger/collection.xconf')
    let $index-coll := xmldb:create-collection(concat('/db/system/config', $root), 'decor/trigger')
    
    let $trigger-index-create         := 
        if (doc-available($index-file)) then () else (
            xmldb:store($index-coll,'collection.xconf', $triggerConf),
            xmldb:reindex(substring-after($index-coll, '/db/system/config'))
        ):)
    
    return ()
};

(:
experr:EXPATH00 Failed to install dependency from 
http://exist-db.org/exist/apps/public-repo/find?name=http%3A%2F%2Fexist-db.org%2Fapps%2Fshared&processor=6.2.0&version=: http://exist-db.org/exist/apps/public-repo/find?name=http%3A%2F%2Fexist-db.org%2Fapps%2Fshared&processor=6.2.0&version= [at line 110, column 17, source: String/-2322663942770752158]
In function:
	local:installExternalDependencies() [120:16:String/-2322663942770752158]
Severity

:)

(:~ installs packages needed for this package that live on the eXist-db public repo :)
declare %private function local:installExternalDependencies() {
    let $publicrepourl    := 'https://exist-db.org/exist/apps/public-repo'

    let $dependencies     := (
        (:<dependency package="http://exist-db.org/apps/shared"/> |:)
        <dependency package="http://existsolutions.com/ns/jwt" semver-min="1.0.0"/> |
        <dependency package="http://e-editiones.org/roaster" semver="1.9.1"/>
    )

    let $install          :=
        for $pkg in $dependencies
        let $pkguri     := $pkg/@package
        let $pkgvrs     := ($pkg/@semver-min, $pkg/@semver)[1]
        (: opportunistic approach: any version will do. returns: <status xmlns="http://exist-db.org/xquery/repo" result="ok" target="/db/system/repo/roaster-1.0.0"/> :)
        let $installed  := 
            if (repo:list()[. = $pkguri]) then <status result="ok"/> else 
            if (empty($pkg/@semver)) then (
                repo:install-and-deploy($pkg/@package, $publicrepourl || '/find')
            ) else (
                repo:install-and-deploy($pkg/@package, $pkg/@semver, $publicrepourl || '/find')
            )
        return
            if ($installed/@result = 'ok') then () else (
                error(xs:QName('repo:DEPENDENCYMISSING'), 'This package failed to install ' || $pkguri || ' version ' || $pkgvrs || '. Install manually if necessary from package repository: ' || $publicrepourl)
            )
    
    return ()
};

let $update := local:installExternalDependencies()
let $update := local:addUsersAndGroups()

let $update := local:createTopCollections()
let $update := local:addIndexConfig()

return ()

xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)

module namespace utillib                = "http://art-decor.org/ns/api/util";

import module namespace errors          = "http://e-editiones.org/roaster/errors";

import module namespace setlib          = "http://art-decor.org/ns/api/settings" at "settings-lib.xqm";
import module namespace jx              = "http://joewiz.org/ns/xquery/json-xml" at "json-xml.xqm";
import module namespace decorlib        = "http://art-decor.org/ns/api/decor" at "decor-lib.xqm";
import module namespace histlib         = "http://art-decor.org/ns/api/history" at "history-lib.xqm";
import module namespace utilsvg         = "http://art-decor.org/ns/api/util-svg" at "util-svg-lib.xqm";
import module namespace adterm          = "http://art-decor.org/ns/terminology" at "../../../terminology/api/api-terminology.xqm";

import module namespace markdown        = "http://art-decor.org/ns/api/markdown" at "markdown-lib.xqm";

declare namespace request           = "http://exist-db.org/xquery/request";
declare namespace response          = "http://exist-db.org/xquery/response";
declare namespace datetime          = "http://exist-db.org/xquery/datetime";
declare namespace hl7               = "urn:hl7-org:v3";
declare namespace xhtml             = "http://www.w3.org/1999/xhtml";
declare namespace util              = "http://exist-db.org/xquery/util";
declare namespace sch               = "http://purl.oclc.org/dsdl/schematron";
declare namespace xforms            = "http://www.w3.org/2002/xforms";
declare namespace expath            = "http://expath.org/ns/pkg";
declare namespace xsi               = "http://www.w3.org/2001/XMLSchema-instance";
declare namespace error             = "http://art-decor.org/ns/decor/error";
declare namespace json              = "http://www.json.org";
declare namespace xsl               = "http://www.w3.org/1999/XSL/Transform";

declare variable $utillib:strDecorServicesURL       := utillib:getServerURLServices();
declare variable $utillib:strFhirServicesURL        := utillib:getServerURLFhirServices();
declare variable $utillib:strFhirCanonicalBaseURL   := utillib:getServerURLFhirCanonicalBase();
declare variable $utillib:strAD3ServerURL           := utillib:getServerURLArt3();
declare variable $utillib:strArtURL                 := utillib:getServerURLArt();

declare variable $utillib:VOCAB-TYPE                := utillib:getDecorTypes()/VocabType;
declare variable $utillib:VALUEDOMAIN-TYPE          := utillib:getDecorTypes()/DataSetValueType;
declare variable $utillib:EXAMPLE-TYPE              := utillib:getDecorTypes()/ExampleType;

(:~ Source ItemStatusCodeLifeCycle in DECOR-datatypes.xsd :)
declare variable $utillib:itemstatusmap     := 
        map:merge((
            map:entry('',           ('new', 'draft')) ,
            map:entry('new',        ('new', 'draft', 'cancelled')) ,
            map:entry('draft',      ('draft', 'pending', 'final', 'cancelled', 'rejected')) ,
            map:entry('cancelled',  ('cancelled', 'draft')) ,
            map:entry('pending',    ('draft', 'pending', 'final')) ,
            map:entry('final',      ('final', 'deprecated')) ,
            map:entry('rejected',   ('rejected')) ,
            map:entry('deprecated', ('deprecated'))
        ));
(:~ Source CodedConceptStatusCodeLifeCycle in DECOR-datatypes.xsd 
- Note: important distinction is that active may go back into draft. This is so you may support adding/updating a designation in a new draft version of the codesystem for example. 
Obviously this allows for bad codesystem maintenance behavior too, but not being able to translate designations, or update spelling mistakes etc. is a worse tradeoff  
Presumably you could open up deprecated/retired etc too. We'll cross that bridge when we get there.
:)
declare variable $utillib:codedconceptstatusmap     := 
        map:merge((
            map:entry('',           ('draft', 'active', 'deprecated', 'retired', 'cancelled', 'rejected', 'experimental')) ,
            map:entry('draft',      ('draft', 'active', 'deprecated', 'retired', 'cancelled', 'rejected', 'experimental')),
            map:entry('active',     ('draft', 'active', 'deprecated')),
            map:entry('deprecated', ('deprecated', 'retired')),
            map:entry('retired',    ('retired')),
            map:entry('cancelled',  ('cancelled')),
            map:entry('rejected',   ('rejected')),
            map:entry('experimental',('experimental', 'active'))
        ));
(:~ Source TemplateStatusCodeLifeCycle in DECOR-datatypes.xsd :)
declare variable $utillib:templatestatusmap := 
        map:merge((
            map:entry('',           ('draft')) ,
            map:entry('draft',      ('draft', 'pending', 'active', 'cancelled', 'rejected')) ,
            map:entry('cancelled',  ('cancelled', 'draft')) ,
            map:entry('pending',    ('pending', 'draft', 'active', 'rejected')) ,
            map:entry('active',     ('active', 'review', 'retired')) ,
            map:entry('review',     ('review', 'active', 'retired')) ,
            map:entry('rejected',   ('rejected')) ,
            map:entry('retired',    ('retired'))
        ));
(:~ Source ReleaseStatusCodeLifeCycle in DECOR-datatypes.xsd :)
declare variable $utillib:releasestatusmap := 
        map:merge((
            map:entry('',           'draft'),
            map:entry('draft',      ('draft', 'pending', 'active', 'cancelled', 'failed')),
            map:entry('pending',    ('pending', 'draft', 'active', 'cancelled', 'retired', 'failed')),
            map:entry('active',     ('active', 'retired')),
            map:entry('retired',    'retired'),
            map:entry('cancelled',  ('cancelled', 'draft')),
            map:entry('failed',     'failed')
        ));
(:~ Source IssueStatusCodeLifeCycle in DECOR-datatypes.xsd :)
declare variable $utillib:issuestatusmap := 
        map:merge((
            map:entry('',           'new') ,
            map:entry('new',        'open'),
            map:entry('open',       ('open', 'inprogress', 'feedback', 'closed', 'rejected', 'deferred', 'cancelled')),
            map:entry('inprogress', ('inprogress', 'feedback', 'closed', 'rejected', 'deferred', 'cancelled')),
            map:entry('feedback',   ('feedback', 'inprogress', 'closed', 'rejected', 'deferred', 'cancelled')),
            map:entry('closed',     ('closed', 'inprogress', 'feedback', 'rejected', 'deferred', 'cancelled')),
            map:entry('rejected',   ('rejected', 'inprogress', 'feedback', 'closed', 'deferred', 'cancelled')),
            map:entry('deferred',   ('deferred', 'inprogress', 'feedback', 'closed', 'rejected', 'cancelled')),
            map:entry('cancelled',  ('cancelled', 'inprogress'))
        ));
(:~ Source FHIRQuestionnaireResponseStatusCodeLifeCycle in DECOR-datatypes.xsd :)
declare variable $utillib:questionnaireresponsestatusmap := 
        map:merge((
            map:entry('',                   ('in-progress', 'entered-in-error', 'completed', 'amended', 'stopped')) ,
            map:entry('in-progress',        ('in-progress', 'entered-in-error', 'completed', 'amended', 'stopped')),
            map:entry('completed',          ('in-progress', 'entered-in-error', 'completed', 'amended', 'stopped')) ,
            map:entry('amended',            ('in-progress', 'entered-in-error', 'completed', 'amended', 'stopped')) ,
            map:entry('entered-in-error',   ('in-progress', 'entered-in-error', 'completed', 'amended', 'stopped')) ,
            map:entry('stopped',            ('in-progress', 'entered-in-error', 'completed', 'amended', 'stopped'))
        ));
declare variable $utillib:valuesetexpansionstatusmap := 
        map:merge((
            map:entry('',           ('final', 'deprecated')),
            map:entry('final',      ('final', 'deprecated')),
            map:entry('deprecated', 'deprecated')
        ));
(: what is the Content-Type when someone sends us a format parameter but leaves the Accept header empty (only possible through decor/services where Roaster is not called which would block the request) :)
declare variable $utillib:formatacceptmap := 
        map:merge((
            map:entry('',           'application/xml'),
            map:entry('xml',        'application/xml'),
            map:entry('json',       'application/json'),
            map:entry('html',       'text/html'),
            map:entry('csv',        'text/csv'),
            map:entry('sql',        'text/sql'),
            map:entry('fsh',        'text/plain'),
            map:entry('svs',        'application/xml'),
            map:entry('mdibagch',   'application/xml'),
            map:entry('svsold',     'application/xml')
        ));
(:
    artifact name + code map

    artifact                code
    'dataset'                DS
    'actor'                  AC
    'scenario'               SC
    'transaction'            TR
    'questionnaire'          QQ
    'questionnaireresponse'  QR
    'valueSet'               VS
    'codeSystem'             CS
    'template'               TM
    'structuredefinition'    SD

    return e.g. for 'codeSystem' or 'CS' in both cases 'CS'
:)
declare variable $utillib:artifactNameCodeMap :=
        map:merge((
            map:entry('dataset',                'DS'),  map:entry('DS', 'DS'),
            map:entry('actor',                  'AC'),  map:entry('AC', 'AC'),
            map:entry('scenario',               'SC'),  map:entry('SC', 'SC'),
            map:entry('transaction',            'TR'),  map:entry('TR', 'TR'),
            map:entry('questionnaire',          'QQ'),  map:entry('QQ', 'QQ'),
            map:entry('questionnaireresponse',  'QR'),  map:entry('QR', 'QR'),
            map:entry('valueSet',               'VS'),  map:entry('VS', 'VS'),
            map:entry('codeSystem',             'CS'),  map:entry('CS', 'CS'),
            map:entry('template',               'TM'),  map:entry('TM', 'TM'),
            map:entry('structuredefinition',    'SD'),  map:entry('SD', 'SD')
        ));

(: allowable association strength overrides :)
declare variable $utillib:strengthOverrideMap := map {
            "required"  : ("required"),
            "extensible": ("required", "extensible"),
            "preferred" : ("required", "extensible", "preferred"),
            "example"   : ("required", "extensible", "preferred", "example")
        };

declare variable $utillib:emailCssStyles := 
" * {
        font-family: Verdana, Arial, sans-serif;
        font-size: 9.0pt;
    }
    body {
        color: #1a202c;
        text-align: left;
        background-color: #e2e8f0;
    }
    .container {
        margin: 7px;
    }
    .main-body {
        padding: 10px;
    }
    h3 {
        font-size: 10.0pt;
    }
    .button {
        border: none;
        text-align: center;
        margin: 2px;
        text-decoration: none;
        display: inline-block;
        cursor: pointer;
    }
    .card {
        position: relative;
        display: flex;
        flex-direction: column;
        min-width: 0;
        word-wrap: break-word;
        background-color: #fff;
        background-clip: border-box;
        border: 0 solid rgba(0, 0, 0, .125);
        border-radius: .25rem;
        box-shadow: 0 1px 3px 0 rgba(0, 0, 0, .1), 0 1px 2px 0 rgba(0, 0, 0, .06);
    }
    .card-body {
        flex: 1 1 auto;
        min-height: 1px;
        padding: 1rem;
    }
    .gutters-sm {
        margin-right: -8px;
        margin-left: -8px;
    }
    .gutters-sm &gt; .col,
    .gutters-sm &gt; [class *= col-] {
        padding-right: 8px;
        padding-left: 8px;
    }
    .mb-3,
    .my-3 {
        margin-bottom: 1rem !important;
    }
    .mt-3 {
        margin-top: 1rem !important;
    }
    .newlabel {
        color: #bbbbbb;
    }
    div.labelouterbox {
        background-color: #eaeaea;
        float: right;
        display: inline;
        color: black;
        font-weight: bold;
        font-size: smaller;
        margin-left: 5px;
    }
    div.labelinnerbox {
        display: inline;
        padding: 0 5px
    }
    .status-green {
        border-left: 7px solid #c9e9c9;
        border-top: 1px solid #c9e9c9;
        padding: 3px 0 0 15px;
    }
    .status-blue {
        border-left: 7px solid #D1DDFF;
        border-top: 1px solid #D1DDFF;
        padding: 3px 0 0 15px;
    }
    .status-red {
        border-left: 7px solid #fadbdb;
        border-top: 1px solid #fadbdb;
        padding: 3px 0 0 15px;
    }
    .status-orange {
        border-left: 7px solid #fffaf4;
        border-top: 1px solid #fffaf4;
        padding: 3px 0 0 15px;
    }
    .status-grey {
        border-left: 7px solid #eaeaea;
        border-top: 1px solid #eaeaea;
        padding: 3px 0 0 15px;
    }
    .tt {
        font-family: Monaco, Courier, monospace !important;
    }
";

(:~ Return if a new statusCode is allowable given the old statusCode and the object type :)
declare function utillib:isStatusChangeAllowable($object as element(), $newStatus as xs:string) as xs:boolean {
    if (string($object/@statusCode) = string($newStatus)) then true() else (
        switch (local-name($object))
        case 'template' return map:get($utillib:templatestatusmap, string($object/@statusCode)) = $newStatus
        case 'release' return map:get($utillib:releasestatusmap, string($object/@statusCode)) = $newStatus
        case 'version' return map:get($utillib:releasestatusmap, string($object/@statusCode)) = $newStatus
        case 'codedConcept' return map:get($utillib:codedconceptstatusmap, string($object/@statusCode)) = $newStatus
        case 'valueSetExpansionSet' return map:get($utillib:valuesetexpansionstatusmap, string($object/@statusCode)) = $newStatus
        case 'issue' return map:get($utillib:issuestatusmap, string($object/@statusCode)) = $newStatus
        case 'questionnaireresponse'
        case 'QuestionnaireResponse' return map:get($utillib:questionnaireresponsestatusmap, string($object/@statusCode)) = $newStatus
        default return map:get($utillib:itemstatusmap, string($object/@statusCode)) = $newStatus
    )
};

(:~ Type switch on $request-body and return valid xml or nothing

@param $request-body           - required. Input from $request?body
@return valid xml
:)
declare function utillib:getBodyAsXml($request-body as item()?) as element()? {
    utillib:getBodyAsXml($request-body, (), ())
};
(:~ Type switch on $request-body and return valid xml or nothing. 

Example input
<map xmlns="http://www.w3.org/2005/xpath-functions">
   <number key="number">557</number>
   <string key="name">Fleece Pullover</string>
   <array key="colorChoices">
      <string>navy</string>
      <string>black</string>
   </array>
   <boolean key="is-current">true</boolean>
   <null key="other"/>
   <map key="priceInfo">
      <number key="price">19.99</number>
      <number key="discount">10.00</number>
   </map>
</map>

Example output
<unknown_object number="557" name="Fleece Pullover" is-current="true" other="">
   <colorChoices>navy</colorChoices>
   <colorChoices>black</colorChoices>
   <priceInfo price="19.99" discount="10.00"/>
</unknown_object>

@param $request-body           - required. Input from $request?body
@param $root                   - optional. Name of the root element if not in json input. Defaults to unknown_object
@param $namespace              - optional. Namespace of the root element. Defaults to empty string.
@return valid xml
:)
declare function utillib:getBodyAsXml($request-body as item()?, $root as xs:string?, $namespace as xs:string?) as element()? {
    let $xslt :=
        <xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:xs="http://www.w3.org/2001/XMLSchema" xmlns:fn="http://www.w3.org/2005/xpath-functions" exclude-result-prefixes="#all" version="3.0">
            <xsl:param name="root" select="'unknown_object'"/>
            <xsl:param name="namespace" select="''"/>

            <xsl:template match="/">
                <xsl:apply-templates/>
            </xsl:template>

            <xsl:template match="/fn:map">
                <xsl:choose>
                    <xsl:when test=".[empty(fn:map[@key]) or count(*) gt 1]">
                        <!-- element name comes from the $root parameter -->
                        <xsl:element name="{{$root}}" namespace="{{$namespace}}">
                            <xsl:apply-templates select="(fn:string | fn:boolean | fn:number | fn:null) except fn:*[@key = '#text']"/>
                            <xsl:apply-templates select="(fn:array | fn:map) except fn:*[@key = '#text']"/>
                            <xsl:apply-templates select="fn:*[@key = '#text']"/>
                        </xsl:element>
                    </xsl:when>
                    <xsl:otherwise>
                        <xsl:apply-templates select="(fn:string | fn:boolean | fn:number | fn:null) except fn:*[@key = '#text']"/>
                        <xsl:apply-templates select="(fn:array | fn:map) except fn:*[@key = '#text']"/>
                        <xsl:apply-templates select="fn:*[@key = '#text']"/>
                    </xsl:otherwise>
                </xsl:choose>
            </xsl:template>

            <xsl:template match="fn:map">
                <!-- name from the "is" discriminator when present, else from the
                     enclosing array key, else from the own key. Computed in a variable
                     so that no string literal ever sits inside an AVT. -->
                <xsl:variable name="elmname" select="(parent::fn:array/@key, parent::fn:array/parent::fn:array/@key, @key, 'unknown_array')[1]"/>
                <xsl:element name="{{$elmname}}">
                    <xsl:apply-templates select="(fn:string | fn:boolean | fn:number | fn:null) except fn:*[@key = '#text']"/>
                    <xsl:apply-templates select="(fn:array | fn:map) except fn:*[@key = '#text']"/>
                    <xsl:apply-templates select="fn:*[@key = '#text']"/>
                </xsl:element>
            </xsl:template>

            <xsl:template match="fn:array">
                <xsl:apply-templates select="(fn:string | fn:boolean | fn:number | fn:null) except fn:*[@key = '#text']"/>
                <xsl:apply-templates select="(fn:array | fn:map) except fn:*[@key = '#text']"/>
                <xsl:apply-templates select="fn:*[@key = '#text']"/>
            </xsl:template>

            <xsl:template match="fn:string | fn:boolean | fn:number | fn:null">
                <xsl:choose>
                    <!-- FIX 2: a keyless string inside <array key="#text"> is mixed content,
                         not an element named "#text" -->
                    <xsl:when test="empty(@key) and parent::fn:array/@key[. ne '#text']">
                        <xsl:variable name="elmname" select="(parent::fn:array/@key, 'unknown_array')[1]"/>
                        <xsl:element name="{{$elmname}}">
                            <xsl:try select="fn:parse-xml('&lt;div&gt;' || . || '&lt;/div&gt;')/div/node()">
                                <xsl:catch select="text()"/>
                            </xsl:try>
                        </xsl:element>
                    </xsl:when>
                    <xsl:when test="@key = '#text' or parent::fn:array/@key = '#text'">
                        <xsl:try select="fn:parse-xml('&lt;div&gt;' || . || '&lt;/div&gt;')/div/node()">
                            <xsl:catch select="text()"/>
                        </xsl:try>
                    </xsl:when>
                    <!-- "ext:dummy-1": "urn:hl7-org:v3/ext" -->
                    <xsl:when test="matches(@key, '^[^:]+:dummy')">
                        <!-- FIX 3: @namespace is an AVT too. namespace="." was the literal
                             string "." (a relative URI), which produced xmlns:hl7="." -->
                        <xsl:attribute name="{{@key}}" select="." namespace="{{.}}"/>
                    </xsl:when>
                    <xsl:otherwise>
                        <xsl:attribute name="{{@key}}" select="."/>
                    </xsl:otherwise>
                </xsl:choose>
            </xsl:template>
        </xsl:stylesheet>

    let $xsltParameters :=
        <parameters>
        {   if (empty($root)) then () else (
                <param name="root" value="{$root}"/>,
                if (empty($namespace)) then () else (
                    <param name="namespace" value="{$namespace}"/>
                )
            )
        }
        </parameters>
    return
    if (empty($request-body)) then () else (
        typeswitch ($request-body)
        case element() return $request-body
        case document-node() return $request-body/*
        default return (
            fn:serialize($request-body, map{"method":"json", "indent": true(), "json-ignore-whitespace-text-nodes":"yes"}) =>
            jx:json-to-xml() => transform:transform($xslt, $xsltParameters)
            (:json-to-xml($request-body) => transform:transform($xslt, $xsltParameters):)
        )
    )
};

(:  Returns SVRL version of schematron
    
    Input:  schematron grammar
    Output: SVRL for schematron grammar
    
    @author Kai Heitmann, Alexander Henket, Marc de Graauw 
    @since 2014
:)
declare function utillib:get-iso-schematron-svrl($grammar as element(sch:schema)) as element() {
    let $parameters :=
        <parameters>
            <param name="allow-foreign" value="'true'"/>
            <param name="generate-fired-rule" value="'true'"/>
            <param name="generate-paths" value="'true'"/>
            <param name="diagnose" value="'yes'"/>
        </parameters>
    return utillib:get-iso-schematron-svrl($grammar, $parameters)
};

(:~ Returns SVRL version of schematron
    
    Input:  schematron grammar
            parameters 
    Output: SVRL for schematron grammar
    
    @author Kai Heitmann, Alexander Henket, Marc de Graauw 
    @since 2014
:)
declare function utillib:get-iso-schematron-svrl($grammar as element(sch:schema), $parameters as element(parameters)) as element() {
    (: create ISO schematron conversion to XSL :)
    let $sch-include            := xs:anyURI('xmldb:exist://' || $setlib:strUtilISOSCH2SVRL || "/iso_dsdl_include.xsl")
    let $sch-expand             := xs:anyURI('xmldb:exist://' || $setlib:strUtilISOSCH2SVRL || "/iso_abstract_expand.xsl")
    let $sch-compile            := xs:anyURI('xmldb:exist://' || $setlib:strUtilISOSCH2SVRL || "/iso_svrl_for_xslt2.xsl")
    
    (: store the work-around wrapper XSL next to schematron. Without this workaround, includes are skipped :)
    let $xslwrap                :=
        <xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:xs="http://www.w3.org/2001/XMLSchema" version="2.0">
            <xsl:include href="{$sch-include}"/>
        </xsl:stylesheet>
    (: if we got an in-memory node that is not persisted in the database yet or if don't have write access to the collection, 
       assume that we don't need inclusion resolving and use the normal $sch-include 
       See: https://github.com/eXist-db/exist/issues/4014
    :)
    let $sch-collection         := util:collection-name($grammar)
    let $sch-resource           := util:document-name($grammar)
    let $svrl-resource          := $sch-resource || '_svrl.xsl'
    
    (: recreate if the input sch or result svrl does not exist, or svrl is older than the sch input :)
    let $recreate               :=
        try {
            let $schdate    := xmldb:last-modified($sch-collection, $sch-resource)
            let $svrldate   := xmldb:last-modified($sch-collection, $svrl-resource)
            
            return
                empty($schdate) or empty($svrldate) or $schdate gt $svrldate
        }
        catch * {
            true()
        }
    
    return
        if ($recreate) then (
            let $sch-include            := 
                if (empty($sch-collection)) then 
                    $sch-include
                else
                if (doc-available($sch-collection || '/sch2xsl.xsl')) then
                    $sch-collection || '/sch2xsl.xsl'
                else
                if (xmldb:collection-available($sch-collection) and sm:has-access(xs:anyURI($sch-collection), 'rw')) then
                    xmldb:store($sch-collection, 'sch2xsl.xsl', $xslwrap)
                else (
                    $sch-include
                )
            (:
                the original pipe statement we used here:
                let $xsl                    :=
                   $grammar => transform:transform(doc($sch-include), $parameters) => 
                               transform:transform(doc($sch-expand), $parameters) => 
                               transform:transform(doc($sch-compile), $parameters)
                is unbelievable elegant but for large transforms this can cause java heap space conditions
                KH 20240910 split that into three transforms all based on one variable, thus transform to var and then use that as input for next step
            :)
            let $xsl := transform:transform($grammar, doc($sch-include), $parameters)
            let $xsl := transform:transform($xsl, doc($sch-expand), $parameters)
            let $xsl := transform:transform($xsl, doc($sch-compile), $parameters)
            
            (: might not have write access. silent fail, maybe the next user who does this, has. worst that can happen is recreation :)
            let $store                  := try { xmldb:store($sch-collection, $svrl-resource, $xsl) } catch * {()}
            
            return $xsl
        )
        else (
            doc($sch-collection || '/' || $svrl-resource)/xsl:*
        )
};

(:~ Update @location contents in SVRL output by replacing element[namespace-uri()='...'] with *:element for readability sake :)
declare function utillib:strip-namespace-in-svrl-locations($input as node()?) as element() {
    let $xslt := 
        <xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:svrl="http://purl.oclc.org/dsdl/svrl" version="2.0">
             <xsl:template match="/">
                <xsl:copy>
                     <xsl:apply-templates select="@*|node()"/>
                </xsl:copy>
             </xsl:template>
             <xsl:template match="svrl:failed-assert">
                <xsl:copy>
                     <xsl:apply-templates select="@* except @location"/>
                     <xsl:if test="@location">
                        <!-- [namespace-uri()='urn:hl7-org:v3'] -->
                        <xsl:attribute name="location" select="replace(replace(@location, '\[namespace-uri\(\)=[^\]]*\]', ''), '/\*:', '/')"/>
                     </xsl:if>
                     <xsl:apply-templates select="node()"/>
                </xsl:copy>
             </xsl:template>
             <xsl:template match="@*|node()">
                 <xsl:copy>
                     <xsl:apply-templates select="@*|node()"/>
                 </xsl:copy>
             </xsl:template>
         </xsl:stylesheet>
    return transform:transform($input, $xslt, ())
};

(:~  Return live specific or repository/non-private DECOR project OR compiled, archived/released DECOR project based on project/@id and decor/@versionDate.
:   Released/compiled matches could be present in multiple languages. Use the parameters @language to select the right one.
:
:   @param $decorOrPrefixOrId - required element(decor) or decor/project/@prefix or decor/project/@id or '*' for any project. If empty returns all non private BBRs
:   @param $decorVersion      - optional decor/@versionDate, Empty uses live projects, '*' selects all versions, dateTime() selects that versionDate, otherwise selects latest version for language
:   @param $language          - optional decor/@language. Only relevant with parameter $decorVersion. Empty uses decor/project/@defaultLanguage, '*' selects all versions, e.g. 'en-US' selects the US English version (if available)
:   @return all repository/non-private project files, exactly 1 DECOR live project file, or 1 or more archived DECOR version instances or nothing if not found
:   @since 2023-09-25
:)

declare function utillib:getDecor($decorOrPrefixOrId as item()) as element(decor)* {
    utillib:getDecor($decorOrPrefixOrId, (), ())
};

declare function utillib:getDecor($decorOrPrefixOrId as item()?, $decorVersion as xs:string?, $language as xs:string?) as element(decor)* {
    typeswitch ($decorOrPrefixOrId)
    case element() return $decorOrPrefixOrId/ancestor-or-self::decor[1]
    case document-node() return $decorOrPrefixOrId/decor
    default return 
        if (utillib:isOid($decorOrPrefixOrId)) then 
            utillib:getDecorById($decorOrPrefixOrId, $decorVersion, $language) 
        else (
            utillib:getDecorByPrefix($decorOrPrefixOrId, $decorVersion, $language)
        )
};

(:~  Return one live specific or all repository/non-private DECOR projects
:
:   @param $projectPrefix   - required decor/project/@prefix
:   @return exactly 1 DECOR project file or nothing if $projectPrefix and nothing found. If $projectPrefix is empty returns all non-private repositories
:   @since 2015-04-29
:)
declare function utillib:getDecorByPrefix($projectPrefix as xs:string?) as element(decor)* {
    utillib:getDecorByPrefix($projectPrefix, (), ())
};
(:~  Return one live specific or repository/non-private DECOR project OR compiled, archived/released DECOR 
:   project based on project/@prefix and decor/@versionDate.
:   Released/compiled matches could be present in multiple languages. Use the parameters @language to select the right one.
:
:   @param $projectPrefix   - required decor/project/@prefix or '*' for any project. If empty returns all non private BBRs
:   @param $decorVersion    - optional decor/@versionDate, Empty uses live projects, '*' selects all versions, 'latest' selects the latest versionDate, dateTime() selects that versionDate, otherwise selects latest version for language
:   @param $language        - optional decor/@language. Only relevant with parameter $decorVersion. Empty uses decor/project/@defaultLanguage, '*' selects all versions, e.g. 'en-US' selects the US English version (if available)
:   @return all repository/non-private project files, exactly 1 DECOR live project file, or 1 or more archived 
:           DECOR version instances or nothing if not found
:   @since 2015-04-29
:)
declare function utillib:getDecorByPrefix($projectPrefix as xs:string?, $decorVersion as xs:string?) as element(decor)* {
    utillib:getDecorByPrefix($projectPrefix, $decorVersion, ())
};
declare function utillib:getDecorByPrefix($projectPrefix as xs:string?, $decorVersion as xs:string?, $language as xs:string?) as element(decor)* {
    (: sometimes people forget the trailing hyphen :)
    let $projectPrefix  := 
        if (ends-with($projectPrefix, '-'))     then $projectPrefix else
        if ($projectPrefix = '*')               then $projectPrefix else
        if (string-length($projectPrefix) = 0)  then $projectPrefix else (
            concat($projectPrefix, '-')
        )
    
    return
    if (empty($projectPrefix)) then
        $setlib:colDecorData/decor[@repository = 'true'][not(@private = 'true')]
    else
    if (empty($decorVersion)) then
        if ($projectPrefix = '*') then (
            $setlib:colDecorData/decor
        )
        else (
            $setlib:colDecorData/decor[project[@prefix = $projectPrefix]]
        )
    else 
    if ($decorVersion = '*') then (
        let $d      := 
            if ($projectPrefix = '*') 
            then ($setlib:colDecorVersion/decor[@versionDate])
            else ($setlib:colDecorVersion/decor[@versionDate][project[@prefix = $projectPrefix]])
        return
        if (empty($language)) then
            ($d[@language = $d/project/@defaultLanguage], $d)[1]
        else
            $d[@language = $language]
    )
    else 
    if (string-length($decorVersion) gt 0) then (
        let $d      := 
            if ($projectPrefix = '*') 
            then ($setlib:colDecorVersion/decor[@versionDate = $decorVersion])
            else ($setlib:colDecorVersion/decor[@versionDate = $decorVersion][project[@prefix = $projectPrefix]])
        return
        if (empty($language)) then
            ($d[@language = $d/project/@defaultLanguage], $d)[1]
        else 
            $d[@language = $language]
    )
    else (
        let $d      := 
            if ($projectPrefix = '*') then 
                for $decor in $setlib:colDecorVersion/decor[@versionDate castable as xs:dateTime]
                let $pfx    := $decor/project/@prefix
                group by $pfx
                return
                    $decor[@versionDate = max($decor/xs:dateTime(@versionDate))]
            else (
                for $decor in $setlib:colDecorVersion/decor[@versionDate castable as xs:dateTime][project[@prefix = $projectPrefix]]
                let $pfx    := $decor/project/@prefix
                group by $pfx
                return
                    $decor[@versionDate = max($decor/xs:dateTime(@versionDate))]
            )
        return
        if (empty($language)) then
            ($d[@language = $d/project/@defaultLanguage], $d)[1]
        else
            $d[@language = $language]
    )
};
(:~  Return one live specific or all repository/non-private DECOR projects
:
:   @param $projectId       - required decor/project/@id
:   @return exactly 1 DECOR project file or nothing if not found
:   @since 2015-04-29
:)
declare function utillib:getDecorById($projectId as xs:string?) as element(decor)? {
    utillib:getDecorById($projectId, (), ())
};
(:~  Return one live specific or repository/non-private DECOR project OR compiled, archived/released DECOR 
:   project based on project/@id and decor/@versionDate.
:   Released/compiled matches could be present in multiple languages. Use the parameters @language to select the right one.
:
:   @param $projectId       - required decor/project/@id or '*' for any project. If empty returns all non private BBRs
:   @param $decorVersion    - optional decor/@versionDate, Empty uses live projects, '*' selects all versions, dateTime() selects that versionDate, otherwise selects latest version for language
:   @param $language        - optional decor/@language. Only relevant with parameter $decorVersion. Empty uses decor/project/@defaultLanguage, '*' selects all versions, e.g. 'en-US' selects the US English version (if available)
:   @return all repository/non-private project files, exactly 1 DECOR live project file, or 1 or more archived 
:           DECOR version instances or nothing if not found
:   @since 2015-04-29
:)
declare function utillib:getDecorById($projectId as xs:string?, $decorVersion as xs:string?) as element(decor)* {
    utillib:getDecorById($projectId, $decorVersion, ())
};
declare function utillib:getDecorById($projectId as xs:string?, $decorVersion as xs:string?, $language as xs:string?) as element(decor)* {
    if (empty($projectId)) then
        $setlib:colDecorData/decor[@repository = 'true'][not(@private = 'true')]
    else
    if (empty($decorVersion)) then
        if ($projectId = '*') then (
            $setlib:colDecorData/decor
        )
        else (
            $setlib:colDecorData/decor[project[@id = $projectId]]
        )
    else 
    if ($decorVersion = '*') then (
        let $d      := 
            if ($projectId = '*') 
            then ($setlib:colDecorVersion/decor[@versionDate])
            else ($setlib:colDecorVersion/decor[@versionDate][project[@id = $projectId]])
        return
        if (empty($language)) then
            ($d[@language = $d/project/@defaultLanguage], $d)[1]
        else
            $d[@language = $language]
    )
    else 
    if (string-length($decorVersion) gt 0) then (
        let $d      := 
            if ($projectId = '*') 
            then ($setlib:colDecorVersion/decor[@versionDate = $decorVersion])
            else ($setlib:colDecorVersion/decor[@versionDate = $decorVersion][project[@id = $projectId]])
        return
        if (empty($language)) then
            ($d[@language = $d/project/@defaultLanguage], $d)[1]
        else
            $d[@language = $language]
    )
    else (
        let $d              := 
            if ($projectId = '*') 
            then ($setlib:colDecorVersion/decor[@versionDate castable as xs:dateTime])
            else ($setlib:colDecorVersion/decor[@versionDate castable as xs:dateTime][project[@id = $projectId]])
        let $d              :=
            if (empty($language)) then
                ($d[@language = $d/project/@defaultLanguage], $d)[1]
            else
                $d[@language = $language]
        return
            $d[@versionDate = max($d/xs:dateTime(@versionDate))]
    )
};

(:~ Returns a name which (in most cases) should be acceptable as XML element or SQL column name
    
    Most common diacritics are replaced by underscore _. No underscore at start or end.
    
    Note: an implementation of this function exists in XSL too in the ADA package shortName.xsl.
    Changes here should be reflected there too and vice versa.
    
    Examples

    Input:  xs:string "Underscored Lowercase ë"
    Output: xs:string "underscored_lowercase_e"

    Input:  xs:string "Situation déjà vu sans façade brûlée täterätüt (SDFT)"
    Output: xs:string "situation_deja_vu_sans_facade_brulee_tateratut_sdft"  
    
    Input:  xs:string "IPS Severity Observation (EPS+ )"
    Output: xs:string "ips_severity_observation_eps"
    
    @author Marc de Graauw, Alexander Henket
    @since 2013
:)
declare function utillib:shortName($name as xs:string?) as xs:string? {
    let $shortname := 
        if ($name) then (
            (: add some readability to CamelCased names. E.g. MedicationStatement to Medication_Statement. :)
            let $r0 := replace($name, '([a-z])([A-Z])', '$1_$2')
            
            (: find matching alternatives for <=? smaller(equal) and >=? greater(equal) :)
            let $r1 := replace($r0, '<\s*=', 'le')
            let $r2 := replace($r1, '<', 'lt')
            let $r3 := replace($r2, '>\s*=', 'ge')
            let $r4 := replace($r3, '>', 'gt')
            
            (: find matching alternatives for more or less common diacriticals, replace single spaces with _ , replace ? with q (same name occurs quite often twice, with and without '?') :)
            let $r5 := translate(normalize-space(lower-case($r4)),' àáãäåèéêëìíîïòóôõöùúûüýÿç€ßñ?','_aaaaaeeeeiiiiooooouuuuyycEsnq')
            (: ditch anything that's not alpha numerical or underscore :)
            let $r6 := replace($r5,'[^a-zA-Z\d_]','')
            (: make sure we do not start with a digit :)
            let $r7 := replace($r6, '^(\d)' , '_$1')
            (: eliminate accidental double underscores :)
            let $r8 := replace($r7, '__' , '_')
            (: no leading or trailing underscores :)
            let $r9 := replace($r8, '^_+|_+$', '')
            return $r9
        ) else ()
    
    return if (matches($shortname, '^[a-zA-Z_][a-zA-Z\d_]+$')) then $shortname else ()
};

(:~ Returns a name which is an acceptable as URL part name,
    e.g. as a FHIR canonical last part http://aktin.org/fhir/ValueSet/vs-referral-setting 
    
    Preprocessing see utillib:shortName
        
    Input:  xs:string, example: "Situation déjà vu sans façade brûlée täterätüt (SDFT)"
    Output: xs:string, example: "situation-deja-vu-sans-facade-brulee-tateratut-sdft"

    If $artifact is set to any of these actifact names or codes (see $utillib:artifactNameCodeMap),
    the code is preceding the short name
    e.g. utillib:shortUriSaveName("Referral Setting", "vs") or  utillib:shortUriSaveName("Referral Setting", "valueSet")
    gives vs-referral-setting

    @author dr Kai Heitmann
    @since 2026
:)
declare function utillib:shortUriSafeName($name as xs:string?, $artifact as xs:string?) as xs:string? {
    let $tmp := lower-case(map:get($utillib:artifactNameCodeMap, $artifact))
    let $possibleartifactprefix := if (string-length($tmp) > 0) then concat($tmp, '-') else ()
    return concat($possibleartifactprefix, replace(utillib:shortName($name), '_', '-'))
};

(:~ Function for retrieving the basic scenario info for a scenario hierarchy, optionally filtered to include only scenarios/transations connected to a particular dataset
   Used for creating scenario navigation.
:)
declare function utillib:scenarioTree($scenario as element(scenario), $language as xs:string?) as element(scenario) {
    utillib:scenarioTree($scenario, $language, (), ())
};
declare function utillib:scenarioTree($scenario as element(scenario), $language as xs:string?, $datasetId as xs:string?, $datasetEffectiveDate as xs:string?) as element(scenario) {
    <scenario>
    {
        $scenario/@id | 
        $scenario/@effectiveDate | 
        $scenario/@statusCode | 
        $scenario/@versionLabel | 
        $scenario/@expirationDate | 
        $scenario/@officialReleaseDate |
        $scenario/@canonicalUri |
        $scenario/@lastModifiedDate
    }
    {
        attribute iddisplay {utillib:getNameForOID($scenario/@id, $language, $scenario/ancestor::decor)},
        if (empty($language)) then () else (
            if ($scenario/name[@language=$language]) then () else (
                let $n := if ($scenario/name[@language='en-US']) then $scenario/name[@language='en-US'] else ($scenario/name[1])
                return utillib:serializeNode(<name language="{$language}">{$n/node()}</name>)
            )
        )
        ,
        for $name in $scenario/name
        return
        utillib:serializeNode($name)
        ,
        let $filteredTransactions :=
            if (empty($datasetId))
            then $scenario/transaction
            else utillib:getTransactionsByScenarioAndDataset($scenario/@id, $scenario/@effectiveDate, $datasetId, $datasetEffectiveDate)/ancestor-or-self::transaction[parent::scenario]
        for $transaction in $filteredTransactions
        return utillib:transactionBasics($transaction, $language)
    }
    </scenario>
};

(:~ Recursive function for retrieving the basic transaction (group) info for a transaction hierarchy.
   Used for creating transaction navigation.
:)
declare function utillib:transactionBasics($transaction as element(transaction), $language as xs:string?) as element(transaction) {
    let $projectPrefix  := $transaction/ancestor::decor/project/@prefix
    return
    <transaction>
    {
        $transaction/@id | 
        $transaction/@effectiveDate | 
        $transaction/@statusCode | 
        $transaction/@versionLabel | 
        $transaction/@expirationDate | 
        $transaction/@officialReleaseDate | 
        $transaction/@type | 
        $transaction/@label | 
        $transaction/@model | 
        $transaction/@canonicalUri |
        $transaction/@lastModifiedDate
    }
    {
        attribute iddisplay {utillib:getNameForOID($transaction/@id, $language, $transaction/ancestor::decor)},
        (:these have not always been there. copy from ancestor scenario if missing:)
        if ($transaction[@statusCode]) then () else ($transaction/ancestor::scenario/@statusCode),
        if ($transaction[@effectiveDate]) then () else ($transaction/ancestor::scenario/@effectiveDate)
        ,
        if (empty($language)) then () else (
            if ($transaction/name[@language=$language]) then () else (
                let $n := if ($transaction/name[@language='en-US']) then $transaction/name[@language='en-US'] else ($transaction/name[1])
                return
                utillib:serializeNode(<name language="{$language}">{$n/node()}</name>)
            )
        )
        ,
        $transaction/name ! utillib:serializeNode(.)
        ,
        if ($transaction[@type='group']) then (
            $transaction/transaction ! utillib:transactionBasics(., $language)
        ) else (
            $transaction/actors
            ,
            for $representingTemplate in $transaction/representingTemplate
            return
                <representingTemplate>
                {
                    $representingTemplate/@ref | 
                    $representingTemplate/@flexibility | 
                    $representingTemplate/@sourceDataset | 
                    $representingTemplate/@sourceDatasetFlexibility |
                    $representingTemplate/@representingQuestionnaire | 
                    $representingTemplate/@representingQuestionnaireFlexibility
                }
                </representingTemplate>
        )
    }
    </transaction>
};

(:~  Return transaction based on id and optionally effectiveDate. If effectiveDate is empty, the latest version is returned
:
:   @param $tr-id   - required dataset/@id
:   @param $tr-ed   - optional dataset/@effectiveDate
:   @return exactly 1 transaction or nothing if not found
:   @since 2015-04-27
:)
declare function utillib:getTransaction($id as xs:string, $effectiveDate as xs:string?) as element(transaction)? {
    utillib:getTransaction($id, $effectiveDate, (), (), ())
};
(:~  Return the live transaction if param decorVersion is not a dateTime OR 
:   compiled, archived/released DECOR transaction based on transaction/@id|@effectiveDate and decor/@versionDate.
:   Released/compiled matches could be present in multiple languages. Use the parameters @language to select the right one.
:
:   @param $tr-id           - required transaction/@id
:   @param $tr-ed           - optional transaction/@effectiveDate
:   @param $decorOrPrefixOrId - optional element(decor) or decor/project/@prefix or ./@id
:   @param $decorVersion    - optional decor/@versionDate
:   @param $language        - optional decor/@language. Only relevant with parameter $decorVersion. Empty uses decor/project/@defaultLanguage, '*' selects all versions, e.g. 'en-US' selects the US English version (if available)
:   @return exactly 1 live scenario, or 1 or more archived DECOR version instances or nothing if not found
:   @since 2015-04-29
:)
declare function utillib:getTransaction($id as xs:string, $effectiveDate as xs:string?, $decorOrPrefixOrId as item()?, $decorRelease as xs:string?, $decorLanguage as xs:string?) as element(transaction)* {
    
    let $objects                :=
        if (empty($decorOrPrefixOrId)) then
            $setlib:colDecorData//transaction[@id = $id][ancestor::scenarios]
        else (
            utillib:getDecor($decorOrPrefixOrId, $decorRelease, $decorLanguage)//transaction[@id = $id][ancestor::scenarios]
        )
    
    let $flexibility  := if ($effectiveDate castable as xs:dateTime) then $effectiveDate else max($objects[@effectiveDate]/xs:dateTime(@effectiveDate))
    return
        $objects[@effectiveDate = string($flexibility)]
        
};

(:~  Return the live transactions based on having a representingTemplate that binds the requested dataset.
:
:   @param $ds-id           - required representingTemplate/@sourceDataset
:   @param $ds-ed           - optional representingTemplate/@sourceDatasetFlexibility
:   @param $decorVersion    - optional decor/@versionDate
:   @return zero or more live transactions
:   @since 2015-05-04
:)
declare function utillib:getTransactionsByDataset($id as xs:string, $effectiveDate as xs:string?) as element(transaction)* {
    utillib:getTransactionsByScenarioAndDataset((), (), $id, $effectiveDate)
};

(:~ Return the live transactions based on having a representingTemplate that binds the requested dataset, 
    and optionally filtered based on a specific scenario
    
    @param $sc-id           - required scenario/@sourceDataset
    @param $sc-ed           - optional scenario/@sourceDatasetFlexibility
    @param $ds-id           - required representingTemplate/@sourceDataset
    @param $ds-ed           - optional representingTemplate/@sourceDatasetFlexibility
    @return zero or more live transactions
    @since 2015-05-04
:)

declare function utillib:getTransactionsByScenarioAndDataset($sc-id as xs:string?, $sc-ed as xs:string?, $ds-id as xs:string, $ds-ed as xs:string?) as element(transaction)* {
    
    let $decor          := $setlib:colDecorData/decor
    
    let $scenarios      := if (empty($sc-id)) then $decor/scenarios/scenario else utillib:getScenario($sc-id, $sc-ed)
    let $dataset        := utillib:getDataset($ds-id, $ds-ed)
    
    for $representingTemplate in $scenarios//representingTemplate[@sourceDataset = $ds-id]
    return
        if ($representingTemplate/@sourceDatasetFlexibility[. castable as xs:dateTime] and 
            $dataset[@effectiveDate = $representingTemplate/@sourceDatasetFlexibility]) then
            $representingTemplate/parent::transaction
        else (
            let $ds     := utillib:getDataset($ds-id, $representingTemplate/@sourceDatasetFlexibility)
            return if ($dataset/@effectiveDate[.=$ds/@effectiveDate]) then $representingTemplate/parent::transaction else ()
        )
};

(:~  Return DECOR questionnaire wrapper based on id and optionally effectiveDate. If effectiveDate is empty, the latest version is returned
:
:   @param $qq-id   - required questionnaire/@id
:   @param $qq-ed   - optional questionnaire/@effectiveDate
:   @return exactly 1 questionnaire or nothing if not found
:   @since 2022-03-24
:)
declare function utillib:getQuestionnaire($qq-id as xs:string, $qq-ed as xs:string?) as element(questionnaire)? {
    utillib:getQuestionnaire($qq-id, $qq-ed, (), (), ())
};
(:~  Return the live DECOR questionnaire wrapper if param decorVersion is not a dateTime OR 
:   compiled, archived/released DECOR questionnaire based on questionnaire/@id|@effectiveDate and decor/@versionDate.
:   Released/compiled matches could be present in multiple languages. Use the parameters @language to select the right one.
:
:   @param $qq-id           - required questionnaire/@id
:   @param $qq-ed           - optional questionnaire/@effectiveDate
:   @param $decorOrPrefixOrId - optional element(decor) or decor/project/@prefix or ./@id
:   @param $decorVersion    - optional decor/@versionDate
:   @param $language        - optional decor/@language. Only relevant with parameter $decorVersion. Empty uses decor/project/@defaultLanguage, '*' selects all versions, e.g. 'en-US' selects the US English version (if available)
:   @return exactly 1 live questionnaire, or 1 or more archived DECOR version instances or nothing if not found
:   @since 2022-03-24
:)
declare function utillib:getQuestionnaire($qq-id as xs:string, $qq-ed as xs:string?, $decorOrPrefixOrId as item()?, $decorVersion as xs:string?, $language as xs:string?) as element(questionnaire)* {
    
    let $decor                      := 
        if ($decorOrPrefixOrId) then 
            utillib:getBuildingBlockRepositories(utillib:getDecor($decorOrPrefixOrId, $decorVersion, $language), (), ())
        else 
            $setlib:colDecorData/decor | $setlib:colDecorCache//decor
    
    return
        if ($qq-ed castable as xs:dateTime) then
            $decor//questionnaire[@id = $qq-id][@effectiveDate = $qq-ed]
        else (
            let $q := $decor//questionnaire[@id = $qq-id]
            return
                $q[@effectiveDate = string(max($q/xs:dateTime(@effectiveDate)))]
        )
};

(:~ Recursive function for getting all (cached) decor projects in scope for the input $decor project(s) :)
declare function utillib:getBuildingBlockRepositories($decor as element(decor)*, $sofar as map(*)?, $strDecorServicesURL as xs:string?) as element(decor)* {
    if ($decor[@versionDate]) then $decor else (
        let $strDecorServicesURL        := if (empty($strDecorServicesURL)) then $utillib:strDecorServicesURL else $strDecorServicesURL
        let $sofar                      := 
            if (empty($sofar)) then
                map:merge(
                    for $p in $decor 
                    let $repourl                := ($p/ancestor::cacheme/@bbrurl, $strDecorServicesURL)[1]
                    let $repoident              := $p/project/@prefix
                    group by $repourl, $repoident
                    return (
                        map:entry($repourl || '-' || $repoident, ()),
                        
                        (: if our decor project was also called by an 'alias' then include these aliases in the list sofar :)
                        (: on-this-server means the project was referenced from a decor/project/buildingBlockRepository element using a different server url (and potentially prefix) while it already lives on our server. 
                           This is not unusual when you set up a test/acceptance server and copy projects from your production environment without alteration
                           
                          <ok url="http://acceptance.art-decor.org/decor/services/" ident="hl7m-" format="decor" cachingStatus="on-this-server" projectId="2.16.840.1.113883.2.4.3.11.60.102">
                            <as url="http://localhost:8877/exist/apps/decor/services/" ident="hl7m-"/>
                          </ok>
                          
                           already-in-cache means the project was already cached under a different signature (url + ident) so it is not cached again
                           This is normally because some project used https and other used http for the same server at cache refresh time. 
                          <ok url="https://art-decor.org/decor/services/" ident="ad2bbr-" format="decor" cachingStatus="already-in-cache" projectId="2.16.840.1.113883.3.1937.777.2">
                            <as url="http://art-decor.org/decor/services/" ident="ad2bbr-"/>
                          </ok>
                          
                          In both bases the actual signature is in the <as> element, while the signature this cache item is called with, is in the parent <ok> element
                        :)
                        for $a in $setlib:colDecorCache/cachedBuildingBlockRepositories//as[@url = $repourl][@ident = $repoident]
                        return
                            map:entry($a/../(@url || '-' || @ident), ())
                    )
                )
            else (
                $sofar
            )
        let $bbrp1                      := $decor/project/buildingBlockRepository[empty(@format)]
        let $bbrp2                      := $decor/project/buildingBlockRepository[@format = 'decor']
        let $bbrp3                      := 
            for $p in $bbrp1 | $bbrp2
            let $repourl                := $p/@url
            let $repoident              := $p/@ident
            group by $repourl, $repoident
            return
                ($setlib:colDecorCache/cachedBuildingBlockRepositories/ok[@url = $repourl][@ident = $repoident]/as, $p)[1]
        let $bbrs                       :=
            for $p in $bbrp3
            let $repourl                := $p/@url
            let $repoident              := $p/@ident
            let $repoKey                := $repourl || '-' || $repoident
            group by $repourl, $repoident
            return (
                if (map:keys($sofar)[. = $repoKey]) then () else
                if ($repourl = $strDecorServicesURL) then 
                    $setlib:colDecorData//decor[project/@prefix = $repoident] 
                else (
                    $setlib:colDecorCache//cacheme[@bbrident = $repoident][@bbrurl = $repourl]/decor
                )
            )
        let $new-sofar                  :=
            map:merge(
                for $cc in (map:keys($sofar), $bbrs/concat((ancestor::cacheme/@bbrurl, $strDecorServicesURL)[1], '-', project/@prefix))
                return map:entry($cc, ())
            )
        let $other-bbrs                 := if ($bbrs) then utillib:getBuildingBlockRepositories($bbrs, $new-sofar, $strDecorServicesURL) else () 
        return
            $decor | $bbrs | $other-bbrs
    )
};
(:~  Return DECOR questionnaireresponse wrapper based on id and optionally effectiveDate. If effectiveDate is empty, the latest version is returned
:
:   @param $qq-id   - required questionnaireresponse/@id
:   @param $qq-ed   - optional questionnaireresponse/@effectiveDate
:   @return exactly 1 questionnaire or nothing if not found
:   @since 2022-03-24
:)
declare function utillib:getQuestionnaireResponse($qq-id as xs:string, $qq-ed as xs:string?) as element(questionnaireresponse)? {
    utillib:getQuestionnaireResponse($qq-id, $qq-ed, (), (), ())
};
(:~  Return the live DECOR questionnaireresponse wrapper if param decorVersion is not a dateTime OR 
:   compiled, archived/released DECOR questionnaireresponse based on questionnaireresponse/@id|@effectiveDate and decor/@versionDate.
:   Released/compiled matches could be present in multiple languages. Use the parameters @language to select the right one.
:
:   @param $qq-id           - required questionnaireresponse/@id
:   @param $qq-ed           - optional questionnaireresponse/@effectiveDate
:   @param $decorOrPrefixOrId - optional element(decor) or decor/project/@prefix or ./@id
:   @param $decorVersion    - optional decor/@versionDate
:   @param $language        - optional decor/@language. Only relevant with parameter $decorVersion. Empty uses decor/project/@defaultLanguage, '*' selects all versions, e.g. 'en-US' selects the US English version (if available)
:   @return exactly 1 live questionnaireresponse, or 1 or more archived DECOR version instances or nothing if not found
:   @since 2022-03-24
:)
declare function utillib:getQuestionnaireResponse($qq-id as xs:string, $qq-ed as xs:string?, $decorOrPrefixOrId as item()?, $decorVersion as xs:string?, $language as xs:string?) as element(questionnaireresponse)* {
    
    let $decor                      := 
        if ($decorOrPrefixOrId) then 
            utillib:getBuildingBlockRepositories(utillib:getDecor($decorOrPrefixOrId, $decorVersion, $language), (), ())
        else 
            $setlib:colDecorData/decor | $setlib:colDecorCache//decor
    
    return
        if ($qq-ed castable as xs:dateTime) then
            $decor//questionnaireresponse[@id = $qq-id][@effectiveDate = $qq-ed]
        else (
            let $q := $decor//questionnaireresponse[@id = $qq-id]
            return
                $q[@effectiveDate = string(max($q/xs:dateTime(@effectiveDate)))]
        )
};

(:~ Return a valueSetAssociation based on $sourceObject which is usually element(valueSet) or element(codeSystem) and a targetObject which is element(valueSet), 
    element(completeCodeSystem), or an element in the valueSet/conceptList (concept, exception, include, exclude)  
:)
declare function utillib:doValueSetAssociation($sourceObject as element(), $targetObject as element()) as element(valueSetAssociation) {
    <valueSetAssociation objectId="{$sourceObject/@id}">
    {
        if ($sourceObject/@effectiveDate) then attribute objectFlexibility {$sourceObject/@effectiveDate} else ()
    }
    {
        for $attr in $targetObject/ancestor-or-self::valueSet[1]/(@* except (@name|@url|@ident))
        return
            attribute {'target' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr}
        ,
        attribute url {$utillib:strDecorServicesURL},
        attribute ident {$targetObject/ancestor::decor/project/@prefix}
        ,
        <name language="{$targetObject/ancestor::decor/project/@defaultLanguage}">{data($targetObject/ancestor-or-self::valueSet[1]/(@displayName, @name)[1])}</name>
        ,
        for $name in $targetObject/ancestor::decor/project/name
        return
            <projectName>{$name/@*, $name/node()}</projectName>
    }
    </valueSetAssociation>
};

(:~ Return a valueSetAssociation based on $sourceObject which is usually element(valueSet) or element(codeSystem) and a targetObject which is element(valueSet), 
    element(completeCodeSystem), or an element in the valueSet/conceptList (concept, exception, include, exclude)  
:)
declare function utillib:doValueSetExpansionAssociation($sourceObject as element(), $targetObject as element(), $decor as element(decor)?) as element(valueSetExpansionAssociation) {
    <valueSetExpansionAssociation objectId="{$sourceObject/@id}">
    {
        if ($sourceObject/@effectiveDate) then attribute objectFlexibility {$sourceObject/@effectiveDate} else ()
    }
    {
        for $attr in $targetObject/ancestor-or-self::valueSetExpansionSet[1]/(@* except @name)
        return
            attribute {'target' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr}
        ,
        if ($decor) then (
            <name language="{$decor/project/@defaultLanguage}">{data($sourceObject/ancestor-or-self::valueSet[1]/(@displayName, @name)[1])}</name>
            ,
            for $name in $decor/project/name
            return
                <projectName>{$name/@*, $name/node()}</projectName>
        )
        else ()
    }
    </valueSetExpansionAssociation>
};

(:~ Return a transactionAssociation based on $sourceObject which is usually element(concept) and a targetObject which is element(transaction) or element(concept)
:)
declare function utillib:doTransactionAssociation($sourceObject as element(), $targetObject as element()) as element(transactionAssociation) {
    utillib:doTransactionAssociation($sourceObject, $targetObject, ())
};

declare function utillib:doTransactionAssociation($sourceObject as element(), $targetObject as element(), $containedObject as element()?) as element(transactionAssociation) {
    
    let $sourceTransaction      := $sourceObject/ancestor::transaction[1]
    let $sourceProject          := $sourceObject/ancestor::decor[1]/project
    
    let $targetConcept          := ($containedObject[self::concept], $targetObject[self::concept])[1]
    let $targetTransaction      := $targetObject/ancestor-or-self::transaction[1]
    let $targetProject          := $targetObject/ancestor::decor/project
    
    return
    <transactionAssociation objectId="{$sourceObject/@id}">
    {
        if ($sourceObject/@effectiveDate) then attribute objectFlexibility {$sourceObject/@effectiveDate} else ()
        ,
        if ($targetConcept) then utillib:buildCardinalityAttributes($targetConcept, $targetConcept/@isMandatory='true')/(@* except @enableBehavior) else ()
        ,
        if ($containedObject) then attribute isContained {true()} else ()
        ,
        for $attr in $targetTransaction/(@* except @name)
        return attribute {'target' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr}
        ,
        if ($targetProject/@prefix = $sourceProject/@prefix) then () else (
            if ($targetTransaction/@url) then () else attribute url {$utillib:strDecorServicesURL},
            if ($targetTransaction/@ident) then () else attribute ident {$targetProject/@prefix}
        ),
        (: Mark the thing with the transaction id/effectiveDate to smooth downstream processing :)
        for $attr in $sourceTransaction/(@id, @effectiveDate, @versionLabel, @statusCode, @expirationDate)
        return attribute {'transaction' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr}
        ,
        $targetTransaction/name
        ,
        for $name in $targetProject/name
        return <projectName>{$name/@*, $name/node()}</projectName>
    }
    </transactionAssociation>
};

(:~ Return a templateAssociation based on $sourceObject which is usually element(concept) or element(valueSet) or element(codeSystem) and 
    a targetObject which is element(concept), element(vocabulary) or element(attribute) :)
declare function utillib:doTemplateAssociation($sourceObject as element(), $targetObject as element()) as element(templateAssociation) {
    <templateAssociation objectId="{$sourceObject/@id}">
    {
        if ($sourceObject/@effectiveDate) then attribute objectFlexibility {$sourceObject/@effectiveDate} else ()
    }
    {
        $targetObject/@elementId,
        $targetObject/@elementPath,
        let $tmid       := ($targetObject/ancestor::templateAssociation[1]/@templateId, $targetObject/ancestor-or-self::template[1]/@templateId)[1]
        let $tmed       := ($targetObject/ancestor::templateAssociation[1]/@effectiveDate, $targetObject/ancestor-or-self::template[1]/@effectiveDate)[1]
        let $template   := $targetObject/ancestor-or-self::template[1]
        let $template   := 
            if ($template) then $template else (
                let $dataTemplate := $setlib:colDecorData//template[@id = $tmid][@effectiveDate = $tmed]
                let $cacheTemplate := $setlib:colDecorCache//template[@id = $tmid][@effectiveDate = $tmed]
            return
               $dataTemplate | $cacheTemplate
            )
        (: you would think that this is much more efficient than doing it the way we do below, but eXist refuses to match for @elementId this way and I'm tired of looking for why :)
        (:let $targets    := 
            if (empty($template)) then () else (
                $template//element[@id = $targetObject/@elementId] | $template//attribute[@id = $targetObject/@elementId]
            ):)
        return (
            if ($template) then (
                for $attr in $template[1]/(@* except (@name|@elementId|@elementPath))
                return
                    attribute {'target' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr}
                ,
                if ($targetObject/ancestor::decor/project/@prefix = $sourceObject/ancestor::decor[1]/project/@prefix) then () else (
                    if ($targetObject/ancestor::transaction[1]/@url) then () else attribute url {$utillib:strDecorServicesURL},
                    if ($targetObject/ancestor::transaction[1]/@ident) then () else attribute ident {$targetObject/ancestor::decor/project/@prefix}
                )
            ) else (
                attribute targetId {$tmid},
                attribute targetEffectiveDate {$tmed}
            ),
            (: Mark the thing with the transaction id/effectiveDate to smooth downstream processing :)
            for $attr in $sourceObject/ancestor::transaction[1]/(@id, @effectiveDate, @versionLabel, @statusCode, @expirationDate)
            return
                attribute {'transaction' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr}
            ,
            (:for $name in $sourceObject/ancestor::transaction[1]/name
            return 
                <transactionName>{$name/@*, $name/node()}</transactionName>
            ,:)
            if ($template) then (
                <name language="{$template[1]/ancestor::decor/project/@defaultLanguage}">{data(($template[1]/@displayName, $template[1]/@name)[1])}</name>
                ,
                for $name in $template[1]/ancestor::decor[1]/project/name
                return 
                    <projectName>{$name/@*, $name/node()}</projectName>
                ,
                (: in inconsistent templates we might encounter multiple elements and/or attributes with the same elementId :)
                for $target in $template//element[@id] | $template//attribute[@id]
                return
                    if ($target/@id = $targetObject/@elementId) then
                        <path type="{name($target)}">
                        {
                            string-join(
                                for $ancestor in $target/ancestor-or-self::*[self::element | self::attribute]
                                let $min    := if ($ancestor/@conformance='NP') then () else (utillib:getMinimumMultiplicity($ancestor))
                                let $max    := if ($ancestor/@conformance='NP') then () else (utillib:getMaximumMultiplicity($ancestor))
                                let $conf   := if ($ancestor/@isMandatory='true') then ('M') else ($target/@conformance)
                                let $mmc    := string-join((string-join(($min,$max), '…'),$conf),' ')
                                return
                                $ancestor/concat(if (self::attribute) then '@' else (),@name,if (empty($mmc)) then () else concat(' (',$mmc,')'))
                            ,' / ')
                        }
                        </path>
                    else ()
            )    
            else ()
        )
    }
    </templateAssociation>
};

(:~ Return a questionnaireAssociation based on $sourceObject which is usually element(concept) or element(valueSet) or element(codeSystem) and 
    a targetObject which is element(concept), element(vocabulary) or element(attribute) :)
declare function utillib:doQuestionnaireAssociation($sourceObject as element(), $targetObject as element()) as element(questionnaireAssociation) {
    <questionnaireAssociation objectId="{$sourceObject/@id}">
    {
        if ($sourceObject/@effectiveDate) then attribute objectFlexibility {$sourceObject/@effectiveDate} else ()
    }
    {
        $targetObject/@elementId,
        $targetObject/@elementPath,
        let $qid            := ($targetObject/ancestor::questionnaireAssociation[1]/@questionnaireId, $targetObject/ancestor-or-self::questionnaire[1]/@templateId)[1]
        let $qed            := ($targetObject/ancestor::questionnaireAssociation[1]/@questionnaireEffectiveDate, $targetObject/ancestor-or-self::questionnaire[1]/@effectiveDate)[1]
        let $questionnaire  := $targetObject/ancestor-or-self::questionnaire[1]
        let $questionnaire  := 
            if ($questionnaire) then $questionnaire else (
                let $dataQuestionnaire := $setlib:colDecorData//questionnaire[@id = $qid][@effectiveDate = $qed]
                let $cacheQuestionnaire := $setlib:colDecorCache//questionnaire[@id = $qid][@effectiveDate = $qed]
            return
                $dataQuestionnaire | $cacheQuestionnaire
            )
        return (
            if ($questionnaire) then (
                for $attr in $questionnaire[1]/(@* except (@name|@elementId|@elementPath))
                return
                    attribute {'target' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr}
                ,
                if ($targetObject/ancestor::decor/project/@prefix = $sourceObject/ancestor::decor[1]/project/@prefix) then () else (
                    if ($targetObject/ancestor::transaction[1]/@url) then () else attribute url {$utillib:strDecorServicesURL},
                    if ($targetObject/ancestor::transaction[1]/@ident) then () else attribute ident {$targetObject/ancestor::decor/project/@prefix}
                )
            ) else (
                attribute targetId {$qid},
                attribute targetEffectiveDate {$qed}
            ),
            (: Mark the thing with the transaction id/effectiveDate to smooth downstream processing :)
            for $attr in $sourceObject/ancestor::transaction[1]/(@id, @effectiveDate, @versionLabel, @statusCode, @expirationDate)
            return
                attribute {'transaction' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr}
            ,
            (:for $name in $sourceObject/ancestor::transaction[1]/name
            return 
                <transactionName>{$name/@*, $name/node()}</transactionName>
            ,:)
            if ($questionnaire) then (
                $questionnaire/name
                ,
                for $name in $questionnaire[1]/ancestor::decor[1]/project/name
                return 
                    <projectName>{$name/@*, $name/node()}</projectName>
                ,
                (: in inconsistent questionnaires we might encounter multiple elements and/or attributes with the same elementId :)
                for $target in $questionnaire//item[@id]
                return
                    if ($target/@id = $targetObject/@elementId) then
                        <path type="{name($target)}">
                        {
                            string-join(
                                for $ancestor in $target/ancestor-or-self::item
                                let $min    := if ($ancestor/enableWhen) then 0 else if ($ancestor/@required='true') then 1 else 0
                                let $max    := if ($ancestor/@repeats='true') then '*' else 1
                                let $conf   := if ($ancestor/enableWhen) then 'C' else if ($ancestor/@required='true') then 'R' else ()
                                let $mmc    := string-join((string-join(($min,$max), '…'),$conf),' ')
                                return
                                $ancestor/concat(if (self::attribute) then '@' else (),@name,if (empty($mmc)) then () else concat(' (',$mmc,')'))
                            ,' / ')
                        }
                        </path>
                    else ()
            )    
            else ()
        )
    }
    </questionnaireAssociation>
};

(:~ Return a conceptAssociation or conceptMapAssociation based on $sourceObject which is usually element(concept) and 
    a targetObject which is element(inherit), element(contains), element(relationship), element(sourceScope) or element(targetScope) :)
declare function utillib:doConceptAssociation($sourceObject as element(), $targetObject as element(), $targetObjectNames as element(name)*) as element() {
    (: bugfix AD30-1507 - in valueset usage the terminology association leads to ancestor targets instead of the self target :)
    
    let $conceptTarget             := $targetObject
        (:if ($targetObject/name = $targetObjectNames) then $targetObject/self::concept else $targetObject/parent::concept:)
    
    return
    element {if ($targetObject/ancestor::conceptMap) then 'conceptMapAssociation' else 'conceptAssociation'}
    {
        attribute objectId {$sourceObject/@id},
        if ($sourceObject/@effectiveDate) then attribute objectFlexibility {$sourceObject/@effectiveDate} else ()
        ,
        attribute associationType {
         if ($targetObject[ancestor::conceptMap][self::sourceScope | self::source]) then 'source' else
         if ($targetObject[ancestor::conceptMap][self::targetScope | self::target]) then 'target' else
         if ($sourceObject[self::valueSet]) then 'terminologyAssociation' else local-name($targetObject)
        
        },
        (: AD30-2607 :)
        if (($targetObject/ancestor-or-self::conceptMap | $conceptTarget)[1]/@id) then () else
        if (($targetObject/ancestor-or-self::conceptMap | $conceptTarget)[1]/@ref) then
            attribute targetId {($targetObject/ancestor-or-self::conceptMap | $conceptTarget)[1]/@ref}
        else ()
        ,
        for $attr in ($targetObject/ancestor-or-self::conceptMap | $conceptTarget)[1]/(@* except (@url | @ident))
        return
            attribute {'target' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr}
        ,
        if ($targetObject[ancestor::conceptMap]) then () else (
            (: only if target is not a conceptMap which is never in a dataset/transaction :)
            for $attr in $targetObject/ancestor::dataset[1]/(@* except (@url | @ident))
            return
                attribute {'targetDataset' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr}
            ,
            if ($targetObject/ancestor::dataset[1][@url | @ident]) then (
                $targetObject/ancestor::dataset[1]/@url,
                $targetObject/ancestor::dataset[1]/@ident
            ) else
            if ($targetObject/ancestor::decor/project/@prefix = $sourceObject/ancestor::decor/project/@prefix) then () else (
                if ($targetObject/ancestor-or-self::concept[1]/@url) then () else attribute url {$utillib:strDecorServicesURL},
                if ($targetObject/ancestor-or-self::concept[1]/@ident) then () else attribute ident {$targetObject/ancestor::decor/project/@prefix}
            )
            ,
            (: Mark the thing with the transaction id/effectiveDate to smooth downstream processing :)
            for $attr in $sourceObject/ancestor::transaction[1]/(@id, @effectiveDate, @versionLabel, @statusCode, @expirationDate)
            return
                attribute {'transaction' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr}
        )
        ,
        $targetObjectNames
        ,
        for $name in $targetObject/ancestor::decor[1]/project/name
        return 
            <projectName>{$name/@*, $name/node()}</projectName>
    }
};

(:~ Return a conceptMapAssociation based on $sourceObject which is usually element(concept) and a targetObject which is element(sourceScope) or element(targetScope) :)
declare function utillib:doConceptMapAssociation($sourceObject as element(), $targetObject as element(), $targetObjectNames as element(name)*) as element(conceptMapAssociation) {
    utillib:doConceptAssociation($sourceObject, $targetObject, $targetObjectNames)
};

(:~  Return live terminologyAssociations for the project with the given @prefix
:
:   @param $projectPrefix   - required project/@prefix
:   @return all live terminologyAssociations for the given $projectPrefix or nothing if not found
:   @since 2015-09-22
:)
declare function utillib:getTerminologyAssociations($projectPrefix as xs:string) as element(terminologyAssociation)* {
    utillib:getTerminologyAssociations($projectPrefix, (), ())
};
(:~  Return live terminologyAssociations for the project with the given @prefix or terminologyAssociations from an archived $decorVersion
:   Released/compiled matches could be present in multiple languages. Use the parameters @language to select the right one.
:
:   @param $projectPrefix   - required project/@prefix
:   @param $decorVersion    - optional decor/@versionDate
:   @param $language        - optional decor/@language. Only relevant with parameter $decorVersion. Empty uses decor/project/@defaultLanguage, '*' selects all versions, e.g. 'en-US' selects the US English version (if available)
:   @return all live terminologyAssociations for the given $projectPrefix, or all terminologyAssociations from an archived $decorVersion or nothing if not found
:   @since 2015-09-22
:)
declare function utillib:getTerminologyAssociations($projectPrefix as xs:string, $decorVersion as xs:string?) as element(terminologyAssociation)* {
    utillib:getTerminologyAssociations($projectPrefix, $decorVersion, ())
};
declare function utillib:getTerminologyAssociations($projectPrefix as xs:string, $decorVersion as xs:string?, $language as xs:string?) as element(terminologyAssociation)* {
    utillib:getTerminologyAssociationsP(utillib:getDecorByPrefix($projectPrefix, $decorVersion, $language))
};
(:~  Return terminologyAssociations for the project in parameter $decor
:
:   @param $decor           - optional decor project
:   @return all terminologyAssociations for the given project in $decor, or nothing if not found
:   @since 2015-09-22
:)
declare function utillib:getTerminologyAssociationsP($decor as element(decor)?) as element(terminologyAssociation)* {
    $decor/terminology/terminologyAssociation
};

(:~  Return live additionalAssociations for the project with the given @prefix
:
:   @param $projectPrefix   - required project/@prefix
:   @return all live additionalAssociations for the given $projectPrefix or nothing if not found
:   @since 2026-04-02
:)
declare function utillib:getAdditionalAssociations($projectPrefix as xs:string) as element(additionalAssociation)* {
    utillib:getAdditionalAssociations($projectPrefix, (), ())
};
(:~  Return live additionalAssociations for the project with the given @prefix or additionalAssociations from an archived $decorVersion
:   Released/compiled matches could be present in multiple languages. Use the parameters @language to select the right one.
:
:   @param $projectPrefix   - required project/@prefix
:   @param $decorVersion    - optional decor/@versionDate
:   @param $language        - optional decor/@language. Only relevant with parameter $decorVersion. Empty uses decor/project/@defaultLanguage, '*' selects all versions, e.g. 'en-US' selects the US English version (if available)
:   @return all live additionalAssociations for the given $projectPrefix, or all additionalAssociations from an archived $decorVersion or nothing if not found
:   @since 2026-04-02
:)
declare function utillib:getAdditionalAssociations($projectPrefix as xs:string, $decorVersion as xs:string?) as element(additionalAssociation)* {
    utillib:getAdditionalAssociations($projectPrefix, $decorVersion, ())
};
declare function utillib:getAdditionalAssociations($projectPrefix as xs:string, $decorVersion as xs:string?, $language as xs:string?) as element(additionalAssociation)* {
    utillib:getAdditionalAssociationsP(utillib:getDecorByPrefix($projectPrefix, $decorVersion, $language))
};
(:~  Return additionalAssociations for the project in parameter $decor
:
:   @param $decor           - optional decor project
:   @return all additionalAssociations for the given project in $decor, or nothing if not found
:   @since 2026-04-02
:)
declare function utillib:getAdditionalAssociationsP($decor as element(decor)?) as element(additionalAssociation)* {
    $decor/terminology/additionalAssociation
};

(:~  Return live identifierAssociations for the project with the given @prefix
:
:   @param $projectPrefix   - required project/@prefix
:   @return all live identifierAssociations for the given $projectPrefix or nothing if not found
:   @since 2017-04-05
:)
declare function utillib:getIdentifierAssociations($projectPrefix as xs:string) as element(identifierAssociation)* {
    utillib:getIdentifierAssociations($projectPrefix, (), ())
};
(:~  Return live identifierAssociations for the project with the given @prefix or identifierAssociations from an archived $decorVersion
:   Released/compiled matches could be present in multiple languages. Use the parameters @language to select the right one.
:
:   @param $projectPrefix   - required project/@prefix
:   @param $decorVersion    - optional decor/@versionDate
:   @param $language        - optional decor/@language. Only relevant with parameter $decorVersion. Empty uses decor/project/@defaultLanguage, '*' selects all versions, e.g. 'en-US' selects the US English version (if available)
:   @return all live identifierAssociations for the given $projectPrefix, or all identifierAssociations from an archived $decorVersion or nothing if not found
:   @since 2017-04-05
:)
declare function utillib:getIdentifierAssociations($projectPrefix as xs:string, $decorVersion as xs:string?) as element(identifierAssociation)* {
    utillib:getIdentifierAssociations($projectPrefix, $decorVersion, ())
};
declare function utillib:getIdentifierAssociations($projectPrefix as xs:string, $decorVersion as xs:string?, $language as xs:string?) as element(identifierAssociation)* {
    utillib:getIdentifierAssociationsP(utillib:getDecorByPrefix($projectPrefix, $decorVersion, $language))
};
(:~  Return identifierAssociations for the project in parameter $decor
:
:   @param $decor           - optional decor project
:   @return all identifierAssociations for the given project in $decor, or nothing if not found
:   @since 2017-04-05
:)
declare function utillib:getIdentifierAssociationsP($decor as element(decor)?) as element(identifierAssociation)* {
    $decor/ids/identifierAssociation
};

(:~ Convenience function that adds a list of terminologyAssociations, additionalAssociations and identifierAssociations through respective functions and returns the combined output thereof :)
declare function utillib:addAssociations($associations as element()*, $decorOrtransactionConcept as element(), $replacemode as xs:boolean, $testmode as xs:boolean) as element(result) {
    <return>
    {
        utillib:addTerminologyAssociations($associations[self::terminologyAssociation], $associations[self::additionalAssociation], $decorOrtransactionConcept, $replacemode, $testmode)/node()
        ,
        utillib:addIdentifierAssociations($associations[self::identifierAssociation], $decorOrtransactionConcept, $replacemode, $testmode)/node()
    }
    </return>
};
(:~  Add a list of terminologyAssociations and additionalAssociations in the project in parameter $decor. Each association is checked for existence so we don't add twice. With $replacemode=true we delete first and add as new. 
:   With $testmode=true we do not change anything in the project but only return what would happen *if* the given list was applied. For an association to a value set to work it is important
:   that there is a matching value set (ref) and the project contains the right building block repository reference in the project section if applicable. This is all checked and handled.
:
:   Known issue: does not currently handle adding multiple building block repository reference when a value set lives in multiple
:
:   @param $terminologyAssociations     - 0..* terminologyAssociation elements to add
:   @param $additionalAssociations      - 0..* additionalAssociation elements to add
:   @param $decor                       - 1..1 decor project to add the associations to
:   @param $replacemode                 - 1..1 boolean. true will delete each association first and add as new. false will only add if not present
:   @param $testmode                    - 1..1 boolean. true will give back what would happen if changes would be applied but doesn't change anything. false will apply whatever changes necessary
:   @return a report of changes there were done ($testmode=false) or would be done ($testmode=true)
:           <result>
:               <terminologyAssociation conceptId="x" @*>               (contains only attributes as they would be written, which might be less than what was supplied)
:                   <add>true|false</add>                               (contains true if association is/would be added with attributes as indicated)
:                   <add-ref>true|false</add-ref>                       (only present for value set associations. contains true if association is a value set that did not exist in the project yet)
:                   <add-bbr url="x" ident="y">true|false</add-bbr>     (only present for value set associations. contains true if value set lives in a repository that this project does not reference yet. @url|@ident contain the reference details)
:               </terminologyAssociation>
:               <additionalAssociation conceptId="x" @*>                (contains only attributes as they would be written, which might be less than what was supplied)
:                   <add>true|false</add>                               (contains true if association is/would be added with attributes as indicated)
:                   <add-ref>true|false</add-ref>                       (only present for value set associations. contains true if association is a value set that did not exist in the project yet)
:                   <add-bbr url="x" ident="y">true|false</add-bbr>     (only present for value set associations. contains true if value set lives in a repository that this project does not reference yet. @url|@ident contain the reference details)
:               </additionalAssociation>
:           </result>
:   @since 2015-09-22
:)
declare function utillib:addTerminologyAssociations($terminologyAssociations as element(terminologyAssociation)*, $decorOrtransactionConcept as element(), $replacemode as xs:boolean, $testmode as xs:boolean) as element(result) {
    utillib:addTerminologyAssociations($terminologyAssociations, (), $decorOrtransactionConcept, $replacemode, $testmode)
};
declare function utillib:addTerminologyAssociations($terminologyAssociations as element(terminologyAssociation)*, $additionalAssociations as element(additionalAssociation)*, $decorOrtransactionConcept as element(), $replacemode as xs:boolean, $testmode as xs:boolean) as element(result) {
    let $decor                          := $decorOrtransactionConcept/ancestor-or-self::decor
    let $concept                        := $decorOrtransactionConcept[self::concept][ancestor::representingTemplate]
    let $allStoredAssociations          := utillib:getTerminologyAssociationsP($decor)
    let $allStoredAssociationsAdd       := utillib:getAdditionalAssociationsP($decor)
    
    (: radical solution: delete first, insert later, might be too harsh :)
    return
    <result>
    {
        for $terminologyAssociation in $terminologyAssociations | $additionalAssociations
        let $s_cid                  := $terminologyAssociation/@conceptId[string-length()>0]
        let $s_ceff                 := $terminologyAssociation/@conceptFlexibility[string-length()>0]
        let $s_valueSet             := $terminologyAssociation/@valueSet[string-length()>0]
        let $s_valueSetFlexibility  := $terminologyAssociation/@flexibility[string-length()>0]
        let $s_code                 := $terminologyAssociation/@code[string-length()>0]
        let $s_codeSystem           := $terminologyAssociation/@codeSystem[string-length()>0]
        let $rewrittedAssociation   := 
            switch (name($terminologyAssociation))
            case 'terminologyAssociation' return utillib:prepareTerminologyAssociationForUpdate($terminologyAssociation, exists($concept))
            case 'additionalAssociation' return utillib:prepareAdditionalAssociationForUpdate($terminologyAssociation, exists($concept))
            default return ()
        
        let $currentStoredAssocs    := 
            switch (name($terminologyAssociation))
            case 'terminologyAssociation' return ($allStoredAssociations[@conceptId=$s_cid][@valueSet=$s_valueSet] | 
                                                  $allStoredAssociations[@conceptId=$s_cid][@code=$s_code][@codeSystem=$s_codeSystem])
            case 'additionalAssociation' return   $allStoredAssociationsAdd[@conceptId=$s_cid][@valueSet=$s_valueSet]
            default return ()
            
        let $deleteAssoc            :=
            if ($testmode) then () else if ($replacemode) then (update delete $currentStoredAssocs) else ()
        let $storeAssoc             :=
            if ($currentStoredAssocs or empty($rewrittedAssociation)) then (false()) else (
                let $x              :=
                    if ($testmode) then () else 
                    if ($concept) then (
                        if ($concept/identifierAssociation) then
                            update insert $rewrittedAssociation preceding $concept/identifierAssociation[1]
                        else (
                            update insert $rewrittedAssociation into $concept
                        )
                    )
                    else
                    if ($decor/terminology[empty(*)]) then
                        update insert $rewrittedAssociation into $decor/terminology
                    else
                    if ($decor/terminology) then
                        switch (name($terminologyAssociation))
                        case 'terminologyAssociation' return 
                            if ($decor/terminology/terminologyAssociation) then (
                                update insert $rewrittedAssociation preceding $decor/terminology/terminologyAssociation[1]
                            )
                            else (
                                update insert $rewrittedAssociation preceding $decor/terminology/*[1]
                            )
                        case 'additionalAssociation' return   
                            if ($decor/terminology/terminologyAssociation) then (
                                update insert $rewrittedAssociation following $decor/terminology/terminologyAssociation[last()]
                            )
                            else (
                                update insert $rewrittedAssociation preceding $decor/terminology/*[1]
                            )
                        default return ()
                    else (
                        update insert <terminology>{$rewrittedAssociation}</terminology> following $decor/ids
                    )
                return true()
            )
        
        (: === ValueSet and BuildingBlockRepository handling === :)
        let $currentStoredRefs      := ($decor/terminology/valueSet[@id=$s_valueSet] | 
                                        $decor/terminology/valueSet[@ref=$s_valueSet] | 
                                        $decor/terminology/valueSet[@name=$s_valueSet])
        let $valueSetExists         := if ($s_valueSet) then (exists($currentStoredRefs)) else (true())
        let $conceptList            := if ($valueSetExists) then () else $setlib:colDecorData//conceptList[@id=$s_cid]
        let $valueSet               := 
            if ($conceptList) then utillib:getValueSetByRef($s_valueSet, $s_valueSetFlexibility, $conceptList/ancestor::decor/project/@prefix, (), ())[1] else ()
        
        let $valueSetRef            :=
            if ($valueSet) then (
                <valueSet ref="{$valueSet/(@id, @ref)[1]}" name="{$valueSet/@name}" displayName="{$valueSet/(@displayName, @name)[not(. = '')][1]}"/>
            ) else ()
        let $deleteValueSetRef      :=
            if ($testmode) then () else if ($replacemode) then (update delete $currentStoredRefs) else ()
        let $storeValueSetRef       :=
            if ($valueSetRef) then (
                let $x              :=
                    if ($testmode) then ()
                    else if (not($decor/terminology)) then (
                        update insert <terminology>{$valueSetRef}</terminology> following $decor/ids
                    )
                    else if ($decor/terminology/valueSet) then (
                        update insert $valueSetRef following $decor/terminology/valueSet[last()]
                    )
                    else if ($decor/terminology/*) then (
                        update insert $valueSetRef following $decor/terminology/*[last()]
                    )
                    else (
                        update insert $valueSetRef into $decor/terminology
                    )
                return true()
            ) else (false())
            
        let $bbrRef                 := 
            if (empty($valueSet)) then () else (
                if ($valueSet/ancestor::*/@bbrident) then (
                    <buildingBlockRepository url="{$valueSet/ancestor::*/@bbrurl}" ident="{$valueSet/ancestor::*/@bbrident}"/>
                ) else 
                if ($valueSet/ancestor::decor) then (
                    <buildingBlockRepository url="{$utillib:strDecorServicesURL}" ident="{$valueSet/ancestor::decor/project/@prefix}"/>
                ) else ()
            )
        let $storeBBR               :=
            if ($bbrRef) then
                if ($decor/project/buildingBlockRepository[@url=$bbrRef/@url][@ident=$bbrRef/@ident][empty(@format)] |
                    $decor/project/buildingBlockRepository[@url=$bbrRef/@url][@ident=$bbrRef/@ident][@format='decor']) then () else (
                    let $x              :=
                        if ($testmode) then () else (
                            update insert $bbrRef following $decor/project/(author|reference|restURI|defaultElementNamespace|contact)[last()]
                        )
                    return true()
                )
            else (false())
        return (
            element {$rewrittedAssociation/name()} {
                $rewrittedAssociation/@*,
                <add>{$storeAssoc}</add>,
                if ($s_valueSet) then (
                    <add-ref>{$storeValueSetRef}</add-ref>,
                    <add-bbr>{if ($bbrRef) then ($bbrRef/(@url|@ident)) else (),$storeBBR}</add-bbr>
                ) else ()
            }
        )
    }
    </result>
};

(:~  Return only valid, non empty attributes on a terminology association as defined in the DECOR format. Note: does not check co-occurence problems such as @valueSet + @code
:
:   @param $terminologyAssociation     - 0..1 terminologyAssociation elements
:   @param $allowEmpty                - true|false only relevant for transaction concepts when you need to explicitly exclude a dataset association in a transaction
:   @return the pruned terminologyAssociation element for the given project in $decor, or nothing input was empty
:   @since 2015-09-22
:)
declare function utillib:prepareTerminologyAssociationForUpdate($terminologyAssociation as element()?) as element(terminologyAssociation)? {
    utillib:prepareTerminologyAssociationForUpdate($terminologyAssociation, false())
};
declare function utillib:prepareTerminologyAssociationForUpdate($terminologyAssociation as element()?, $allowEmpty as xs:boolean) as element(terminologyAssociation)? {
    if ($terminologyAssociation[@valueSet[not(.='')]] | $terminologyAssociation[@code[not(.='')]][@codeSystem[not(.='')]] | $terminologyAssociation[$allowEmpty][not(@valueSet | @code | @codeSystem)]) then (
        <terminologyAssociation>
        {
            $terminologyAssociation/@conceptId,
            $terminologyAssociation[string-length(@valueSet) = 0]/@conceptFlexibility[not(.='')]
            ,
            if ($terminologyAssociation[@valueSet[not(.='')]]) then (
                $terminologyAssociation/@valueSet,
                $terminologyAssociation/@flexibility[not(.='')],
                $terminologyAssociation/@strength[not(.='')]
            )
            else
            if ($terminologyAssociation[@code[not(.='')]][@codeSystem[not(.='')]]) then (
                $terminologyAssociation/@code,
                $terminologyAssociation/@codeSystem,
                $terminologyAssociation/@codeSystemName[not(.='')],
                $terminologyAssociation/@codeSystemVersion[not(.='')],
                $terminologyAssociation/@displayName[not(.='')],
                $terminologyAssociation/@equivalence[not(.='')]
            )
            else ()
            ,
            if ($terminologyAssociation/@effectiveDate[. castable as xs:dateTime]) then (
                $terminologyAssociation/@effectiveDate
            )
            else (
                attribute effectiveDate {format-dateTime(current-dateTime(),'[Y0001]-[M01]-[D01]T[H01]:[m01]:[s01]', (), (), ())}
            )
            ,
            $terminologyAssociation/@expirationDate[. castable as xs:dateTime], 
            $terminologyAssociation/@officialReleaseDate[. castable as xs:dateTime], 
            $terminologyAssociation/@versionLabel[not(.='')],
            for $node in $terminologyAssociation/designation 
            let $designationtype    := if ($node[@type]) then $node/@type else 'preferred'
            return 
                <designation>
                {
                    $node/@displayName, 
                    attribute type {$designationtype}, 
                    $node/@language, 
                    $node/@lastTranslated, 
                    $node/@mimeType
                }
                </designation>
            ,
            for $node in $terminologyAssociation/desc return utillib:parseNode($node)
        }
        </terminologyAssociation>
    ) else ()
};

(:~  Return only valid, non empty attributes on a terminology association as defined in the DECOR format. Note: does not check co-occurence problems such as @valueSet + @code
:
:   @param $additionalAssociation     - 0..1 additionalAssociation elements
:   @param $allowEmpty                - true|false only relevant for transaction concepts when you need to explicitly exclude a dataset association in a transaction
:   @return the pruned additionalAssociation element for the given project in $decor, or nothing input was empty
:   @since 2026-04-02
:)
declare function utillib:prepareAdditionalAssociationForUpdate($additionalAssociation as element()?) as element(additionalAssociation)? {
    utillib:prepareAdditionalAssociationForUpdate($additionalAssociation, false())
};
declare function utillib:prepareAdditionalAssociationForUpdate($additionalAssociation as element()?, $allowEmpty as xs:boolean) as element(additionalAssociation)? {
    if ($additionalAssociation[@valueSet[not(.='')]] | $additionalAssociation[$allowEmpty][not(@valueSet)]) then (
        <additionalAssociation>
        {
            $additionalAssociation/@conceptId,
            $additionalAssociation[string-length(@valueSet) = 0]/@conceptFlexibility[not(.='')]
            ,
            if ($additionalAssociation[@valueSet[not(.='')]]) then (
                $additionalAssociation/@valueSet,
                $additionalAssociation/@flexibility[not(.='')],
                $additionalAssociation/@strength[not(.='')]
            )
            else ()
            ,
            if ($additionalAssociation/@effectiveDate[. castable as xs:dateTime]) then (
                $additionalAssociation/@effectiveDate
            )
            else (
                attribute effectiveDate {format-dateTime(current-dateTime(),'[Y0001]-[M01]-[D01]T[H01]:[m01]:[s01]', (), (), ())}
            )
            ,
            $additionalAssociation/@expirationDate[. castable as xs:dateTime], 
            $additionalAssociation/@officialReleaseDate[. castable as xs:dateTime], 
            $additionalAssociation/@versionLabel[not(.='')],
            if ($additionalAssociation[empty(@key)]) then attribute key {util:uuid()} else $additionalAssociation/@key[not(. = '')],
            $additionalAssociation/@any[. castable as xs:boolean],
            for $node in $additionalAssociation/short return utillib:parseNode($node),
            for $node in $additionalAssociation/desc return utillib:parseNode($node),
            for $node in $additionalAssociation/usage return utillib:prepareValueUsageContextTypeForUpdate($node)
        }
        </additionalAssociation>
    ) else ()
};

(:~  Add a list of identifierAssociations in the project in parameter $decor. Each association is checked for existence so we don't add twice. With $replacemode=true we delete first and add as new. 
:   With $testmode=true we do not change anything in the project but only return what would happen *if* the given list was applied. 
:
:   @param $identifierAssociations      - 0..* identifierAssociation elements to add
:   @param $decor                       - 1..1 decor project to add the associations to
:   @param $replacemode                 - 1..1 boolean. true will delete each association first and add as new. false will only add if not present
:   @param $testmode                    - 1..1 boolean. true will give back what would happen if changes would be applied but doesn't change anything. false will apply whatever changes necessary
:   @return a report of changes there were done ($testmode=false) or would be done ($testmode=true)
:           <result>
:               <identifierAssociation conceptId="x" @*>                (contains only attributes as they would be written, which might be less than what was supplied)
:                   <add>true|false</add>                               (contains true if association is/would be added with attributes as indicated)
:               </identifierAssociation>
:           </result>
:   @since 2017-04-05
:)
declare function utillib:addIdentifierAssociations($identifierAssociations as element(identifierAssociation)*, $decorOrtransactionConcept as element(), $replacemode as xs:boolean, $testmode as xs:boolean) as element(result) {
    let $decor                          := $decorOrtransactionConcept/ancestor-or-self::decor
    let $concept                        := $decorOrtransactionConcept[self::concept][ancestor::representingTemplate]
    let $allStoredAssociations          := utillib:getIdentifierAssociationsP($decor)
    
    (: radical solution: delete first, insert later, might be too harsh :)
    return
    <result>
    {
        for $identifierAssociation in $identifierAssociations
        let $s_cid                  := $identifierAssociation/@conceptId[string-length()>0]
        let $s_ceff                 := $identifierAssociation/@conceptFlexibility[string-length()>0]
        let $s_ref                  := $identifierAssociation/@ref[string-length()>0]
        let $rewrittedAssociation   := utillib:prepareIdentifierAssociationForUpdate($identifierAssociation, exists($concept))
        let $currentStoredAssocs    := $allStoredAssociations[@conceptId=$s_cid][@ref=$s_ref]
        
        let $deleteAssoc            :=
            if ($testmode) then () else if ($replacemode) then (update delete $currentStoredAssocs) else ()
        let $storeAssoc             :=
            if ($currentStoredAssocs or empty($rewrittedAssociation)) then (false()) else (
                let $x              :=
                    if ($testmode) then ()
                    else if ($concept) then (
                        update insert $rewrittedAssociation into $concept
                    )
                    else if ($decor/ids/identifierAssociation) then (
                        update insert $rewrittedAssociation preceding $decor/ids/identifierAssociation[1]
                    )
                    else if ($decor/ids/*) then (
                        update insert $rewrittedAssociation following $decor/ids/*[last()]
                    )
                    else (
                        update insert $rewrittedAssociation into $decor/ids
                    )
                return true()
            )
        
        return (
            element {$rewrittedAssociation/name()} {
                $rewrittedAssociation/@*,
                if ($rewrittedAssociation[@refdisplay]) then () else 
                if ($s_ref) then (attribute refdisplay {utillib:getNameForOID($s_ref, (), ())}) else (),
                <add>{$storeAssoc}</add>
            }
        )
    }
    </result>
};

(:~  Return only valid, non empty attributes on an identifier association as defined in the DECOR format.
:
:   @param $identifierAssociation     - 0..1 identifierAssociation elements
:   @param $allowEmpty                - true|false only relevant for transaction concepts when you need to explicitly exclude a dataset association in a transaction
:   @return the pruned identifierAssociation element for the given project in $decor, or nothing input was empty
:   @since 2017-04-05
:)
declare function utillib:prepareIdentifierAssociationForUpdate($identifierAssociation as element()?) as element(identifierAssociation)? {
    utillib:prepareIdentifierAssociationForUpdate($identifierAssociation, false())
};
declare function utillib:prepareIdentifierAssociationForUpdate($identifierAssociation as element()?, $allowEmpty as xs:boolean) as element(identifierAssociation)? {
    if ($identifierAssociation[@ref[not(.='')]] | $identifierAssociation[$allowEmpty]) then (
        <identifierAssociation>
        {
            $identifierAssociation/@conceptId,
            $identifierAssociation/@conceptFlexibility[not(.='')],
            $identifierAssociation/@ref[not(.='')]
            ,
            if ($identifierAssociation/@effectiveDate[. castable as xs:dateTime]) then (
                $identifierAssociation/@effectiveDate
            )
            else (
                attribute effectiveDate {format-dateTime(current-dateTime(),'[Y0001]-[M01]-[D01]T[H01]:[m01]:[s01]', (), (), ())}
            )
            ,
            $identifierAssociation/@expirationDate[. castable as xs:dateTime], 
            $identifierAssociation/@officialReleaseDate[. castable as xs:dateTime], 
            $identifierAssociation/@versionLabel[not(.='')]
        }
        </identifierAssociation>
    ) else ()
};

(:~ Prepares a node of type BusinessNameWithLanguage for update in the database. Only returns nodes that have a language attribute and descendant text contents. 
    Examples of BusinessNameWithLanguage include concept/name, concept/contains/localname.
    
@param $in array of BusinessNameWithLanguage nodes
returns array of BusinessNameWithLanguage nodes in the same order but without empty ones and with unique language attributes. If multiple exist with the same language, only the first is returned
:)
declare function utillib:prepareBusinessNameWithLanguageForUpdate($in as element()*) as element()* {
    for $node in $in[empty(@inherited)][@language[not(. = '')]][exists(node())][text()[not(normalize-space() = '')]]
    let $l  := $node/@language
    group by $l
    return
        element {name($node[1])} {
            $node[1]/@language, 
            if ($node[1][@lastTranslated castable as xs:dateTime][1]) then $node[1]/@lastTranslated else attribute lastTranslated {substring(string(current-dateTime()), 1, 19)},
            $node[1]/@mimeType[not(. = '')],
            $node[1]/text()
        }
};

(:~ Prepares a node of type FreeFormMarkupWithLanguage for update in the database. Only returns nodes that have a language attribute and descendant text contents. 
    Examples of FreeFormMarkupWithLanguage include concept/desc, concept/operationalization, dataset/desc, dataset/copyright, scenario/copyright, and transaction/copyright. 
    These last copyright elements are **not** the same as project/copyright, or (governance) group/copyright
    
@param $in array of FreeFormMarkupWithLanguage nodes
returns array of FreeFormMarkupWithLanguage nodes in the same order but without empty ones and with unique language attributes. If multiple exist with the same language, only the first is returned
:)
declare function utillib:prepareFreeFormMarkupWithLanguageForUpdate($in as element()*) as element()* {
    for $node in $in[empty(@inherited)][@language[not(. = '')]][exists(node())][.//text()[not(normalize-space() = '')]]
    let $l  := $node/@language
    group by $l
    return
        element {name($node[1])} {
            $node[1]/@language, 
            if ($node[1][@lastTranslated castable as xs:dateTime][1]) then $node[1]/@lastTranslated else attribute lastTranslated {substring(string(current-dateTime()), 1, 19)},
            $node[1]/@mimeType[not(. = '')],
            if ($node[1][*]) then 
                $node[1]/(node() except *:div[@data-source = 'inherited']) 
            else (
                utillib:parseNode($node[1])/(node() except *:div[@data-source = 'inherited'])
            )
        }
};

(:~ Prepares a node of type TransactionTrigger for update in the database. Only returns nodes that have a language attribute and descendant text contents. 
    A TransactionTrigger is essentially a FreeFormMarkupWithLanguage but has the option for an id attribute. It occurs only transaction/trigger.
    Note that transaction/trigger is **not** the same as scenario/trigger which does not have an id attribute.
    
@param $in array of TransactionTrigger nodes
returns array of TransactionTrigger nodes in the same order but without empty ones and with unique language attributes. If multiple exist with the same language, only the first is returned
:)
declare function utillib:prepareTransactionTriggerForUpdate($in as element(trigger)*) as element(trigger)* {
    for $node in $in[@language[not(. = '')]][exists(node())][.//text()[not(normalize-space() = '')]]
    let $l  := $node/@language
    group by $l
    return
        element {name($node[1])} {
            $node[1]/@language, 
            if ($node[1][@lastTranslated castable as xs:dateTime][1]) then $node[1]/@lastTranslated else attribute lastTranslated {substring(string(current-dateTime()), 1, 19)}, 
            $node[1]/@mimeType[not(. = '')],
            $node[1]/@id[not(. = '')],
            if ($node[1][*]) then $node[1]/node() else utillib:parseNode($node[1])/node()
        }
};

(:~ Prepares a node of type endorsingAuthority for update in the database. Only returns nodes that have a name attribute and descendant text contents. 
    Examples of endorsingAuthority may be found in dataset, scenario, and transaction
    
@param $in endorsingAuthority node
returns endorsingAuthority node if it had a name attribute
:)
declare function utillib:prepareEndorsingAuthorityForUpdate($in as element(endorsingAuthority)?) as element(endorsingAuthority)? {
    for $node in $in[empty(@inherited)][@name[not(. = '')]]
    return
        element {name($node)} {
            $node/@id[not(. = '')],
            $node/@name,
            for $addrLine in $node/addrLine[exists(node())][.//text()[not(normalize-space() = '')]]
            return
                <addrLine>
                {
                    $addrLine/@type[not(. = '')],
                    if ($addrLine[*]) then $addrLine/node() else utillib:parseNode($addrLine)/node()
                }
                </addrLine>
        }
};

(:~ Prepares a node of type publishingAuthority for update in the database. Only returns nodes that have a name attribute and descendant text contents. 
    Examples of publishingAuthority may be found in dataset, scenario, and transaction
    
@param $in publishingAuthority node
returns publishingAuthority node if it had a name attribute
:)
declare function utillib:preparePublishingAuthorityForUpdate($in as element(publishingAuthority)?) as element(publishingAuthority)? {
    for $node in $in[empty(@inherited)][@name[not(. = '')]]
    return
        element {name($node)} {
            $node/@id[not(. = '')],
            $node/@name,
            for $addrLine in $node/addrLine[exists(node())][.//text()[not(normalize-space() = '')]]
            return
                <addrLine>
                {
                    $addrLine/@type[not(. = '')],
                    if ($addrLine[*]) then $addrLine/node() else utillib:parseNode($addrLine)/node()
                }
                </addrLine>
        }
};

(:~ Prepares a node of type valueBooleanType for update in the database. Only returns nodes that have at least a @value with a value Boolean 
    
@param $in node
returns node with trimmed contents
:)
declare function utillib:prepareValueBooleanTypeForUpdate($in as element()?) as element()? {
    for $node in $in[@value castable as xs:boolean]
    return
        element {name($node)} {attribute value {xs:boolean($in/@value)}}
};

(:~ Prepares a node of type valueCodeType for update in the database. Only returns nodes that have at least a non-empty @code 
    
@param $in node
returns node with trimmed contents
:)
declare function utillib:prepareValueCodeTypeForUpdate($in as element()?) as element()? {
    for $node in $in[matches(normalize-space(@code), '^\S+$')]
    return
        element {name($node)} {attribute code {normalize-space($in/@code)}}
};

(:~ Prepares a node of type valueCodingType for update in the database. Only returns nodes that have a code + codeSystem (OID) attribute and descendant text contents. 
    Examples of valueCoding may be found in questionnaire
    
@param $in node
returns node with trimmed contents
:)
declare function utillib:prepareValueCodingTypeForUpdate($in as element()?) as element()? {
    utillib:prepareValueCodingTypeForUpdate($in, 
        map:merge(
            for $oid in $in/@codeSystem[utillib:isOid(.)][empty(../@codeSystemName)]
            group by $oid
            return
                map:entry($oid[1], utillib:getNameForOID($oid[1], $oid[1]/ancestor::decor/project/@defaultLanguage, $oid[1]/ancestor::decor))
        )
    )
};
declare function utillib:prepareValueCodingTypeForUpdate($in as element()?, $oidnamemap as map(*)?) as element()? {
    for $node in $in[matches(@code, '^\S+$')][@codeSystem[utillib:isOid(.)] | @canonicalUri[. castable as xs:anyURI]]
    return
        element {name($node)} {
            (: prevent leading and trailing spaces to satisfy FHIR later on :)
            for $att in $node/(@code | @codeSystem | @codeSystemName | @canonicalUri | @displayName)
            order by name($att)
            return
                if (normalize-space($att) = '') then () else (
                    attribute {name($att)} {replace($att, '(^\s+)|(\s+$)', '')}
                )
            ,
            if ($node[@codeSystem]/normalize-space(@codeSystemName) = '' and not(empty($oidnamemap))) then (
                let $name := map:get($oidnamemap, $node/@codeSystem)
                return
                    if (empty($name)) then () else attribute codeSystemName {$name}
            )
            else (),
            if ($node/normalize-space(@canonicalUri) = '') then (
                let $uri := utillib:getCanonicalUriForOID('CodeSystem', $node/@codeSystem, $node/@codeSystemVersion, $node/ancestor::decor, ())
                return
                    if (empty($uri)) then () else attribute canonicalUri {$uri}
            )
            else ()
        }
};

(:~ Prepares a node of type valueDateType for update in the database. Only returns nodes that have at least a @value with a valid Date 
    
@param $in node
returns node with trimmed contents
:)
declare function utillib:prepareValueDateTypeForUpdate($in as element()?) as element()? {
    for $node in $in[@value castable as xs:date]
    return
        element {name($node)} {$in/@value}
};

(:~ Prepares a node of type valueDateTimeType for update in the database. Only returns nodes that have at least a @value with a valid DateTime 
    
@param $in node
returns node with trimmed contents
:)
declare function utillib:prepareValueDateTimeTypeForUpdate($in as element()?) as element()? {
    for $node in $in[@value castable as xs:dateTime]
    return
        element {name($node)} {$in/@value}
};

(:~ Prepares a node of type valueDecimalType for update in the database. Only returns nodes that have at least a @value with a valid Decimal 
    
@param $in node
returns node with trimmed contents
:)
declare function utillib:prepareValueDecimalTypeForUpdate($in as element()?) as element()? {
    for $node in $in[@value castable as xs:decimal]
    return
        element {name($node)} {$in/@value}
};

(:~ Prepares a node of type valueIntegerType for update in the database. Only returns nodes that have at least a @value with a valie Integer 
    
@param $in node
returns node with trimmed contents
:)
declare function utillib:prepareValueIntegerTypeForUpdate($in as element()?) as element()? {
    for $node in $in[@value castable as xs:integer]
    return
        element {name($node)} {attribute value {xs:integer($in/@value)}}
};

(:~ Prepares a node of type valueQuantityType for update in the database. Only returns nodes that have at least one attribute with content. 
    Examples of valueQuantity may be found in questionnaire
    
@param $in node
returns node with trimmed contents
:)
declare function utillib:prepareValueQuantityTypeForUpdate($in as element()?) as element()? {
    utillib:prepareValueQuantityTypeForUpdate($in, 
        map:merge(
            for $oid in $in/@codeSystem[utillib:isOid(.)][empty(../@codeSystemName)]
            group by $oid
            return
                map:entry($oid[1], utillib:getNameForOID($oid[1], $oid[1]/ancestor::decor/project/@defaultLanguage, $oid[1]/ancestor::decor))
        )
    )
};
declare function utillib:prepareValueQuantityTypeForUpdate($in as element()?, $oidnamemap as map(*)?) as element()? {
    for $node in $in[@*[not(normalize-space() = '')]]
    return
        element {name($node)} {
            (: prevent leading and trailing spaces to satisfy FHIR later on :)
            for $att in $node/(@code | @codeSystem | @codeSystemName | @canonicalUri | @value | @comparator | @unit)
            order by name($att)
            return
                if (normalize-space($att) = '') then () else (
                    attribute {name($att)} {replace($att, '(^\s+)|(\s+$)', '')}
                )
            ,
            if ($node[@codeSystem]/normalize-space(@codeSystemName) = '' and not(empty($oidnamemap))) then (
                let $name := map:get($oidnamemap, $node/@codeSystem)
                return
                    if (empty($name)) then () else attribute codeSystemName {$name}
            )
            else (),
            if ($node/normalize-space(@canonicalUri) = '') then (
                let $uri := utillib:getCanonicalUriForOID('CodeSystem', $node/@codeSystem, $node/@codeSystemVersion, $node/ancestor::decor, ())
                return
                    if (empty($uri)) then () else attribute canonicalUri {$uri}
            )
            else ()
        }
};

(:~ Prepares a node of type valueRangeType for update in the database. Only returns nodes that have at least one attribute with content. 
    Examples of valueRange may be found in obligations
    
@param $in node
returns node with trimmed contents
:)
declare function utillib:prepareValueRangeTypeForUpdate($in as element()?) as element()? {
    for $node in $in[low | high]
    return
        element {name($node)} {
            for $node in $in/low return utillib:prepareValueQuantityTypeForUpdate($node),
            for $node in $in/high return utillib:prepareValueQuantityTypeForUpdate($node)
        }
};

(:~ Prepares a node of type valueStringType for update in the database. Only returns nodes that have at least a @value with a valid String
    
@param $in node
returns node with trimmed contents
:)
declare function utillib:prepareValueStringTypeForUpdate($in as element()?) as element()? {
    for $node in $in[@value[not(normalize-space() = '')]]
    return
        element {name($node)} {attribute value {replace($in/@value, '(^\s*)|(\s*$)', '')}}
};

(:~ Prepares a node of type valueTimeType for update in the database. Only returns nodes that have at least a @value with a valid Time 
    
@param $in node
returns node with trimmed contents
:)
declare function utillib:prepareValueTimeTypeForUpdate($in as element()?) as element()? {
    for $node in $in[@value castable as xs:time]
    return
        element {name($node)} {$in/@value}
};

(:~ Prepares a node of type valueUsageContextType for update in the database. Only returns nodes that have at least a non-empty code/@code + @codeSystem or @canonicalUri 
    
@param $in node
returns node with trimmed contents
:)
declare function utillib:prepareValueUsageContextTypeForUpdate($in as element()?) as element()? {
    for $node in $in[matches(code[1]/@code, '^\S+$')][code[1]/@codeSystem[utillib:isOid(.)] | code[1]/@canonicalUri[. castable as xs:anyURI]]
    return
        element {name($node)} {
            for $node in $in/code return utillib:prepareValueCodingTypeForUpdate($node),
            for $node in $in/valueCoding return utillib:prepareValueCodingTypeForUpdate($node),
            for $node in $in/valueQuantity return utillib:prepareValueQuantityTypeForUpdate($node),
            for $node in $in/valueRange return utillib:prepareValueRangeTypeForUpdate($node)
        }
};

(:~ Prepares a node of type Expression for update in the database. Only returns nodes that have at least one attribute with content.
    Examples may be found in questionnaire
    
@param $in node
returns node with trimmed contents
:)
declare function utillib:prepareExpressionTypeForUpdate($in as element()?) as element()? {
    for $node in $in[@*[not(normalize-space() = '')] | desc]
    return
        element {name($node)} {
            (: prevent leading and trailing spaces to satisfy FHIR later on :)
            for $att in $node/(@name | @expressionlanguage | @expression | @reference)
            order by name($att)
            return
                if (normalize-space($att) = '') then () else (
                    attribute {name($att)} {replace($att, '(^\s+)|(\s+$)', '')}
                )
            ,
            for $childnode in $in/desc
            return
                utillib:parseNode($childnode)
        }
};

(:~ Prepares a node of type ObjectHistory for update in the database. Only returns nodes that have a language attribute and descendant text contents. 
    Examples of ObjectHistory include template/revisionHistory.
    
@param $in array of ObjectHistory nodes
returns array of ObjectHistory nodes in the same order but without empty ones and ordered by @date
:)
declare function utillib:prepareObjectHistoryForUpdate($in as element()*) as element()* {
    for $node in $in[@date[not(. = '')]][@by[not(. = '')]][desc][desc//text()[not(normalize-space() = '')]]
    order by $node/@date
    return
        element {name($node)} {
            $node/@by,
            $node/@date,
            utillib:prepareFreeFormMarkupWithLanguageForUpdate($node/desc)
        }
};

(:~ Prepares a node of type Example for update in the database. Only returns nodes that have a language attribute and descendant text contents. 
    Examples of Example include template/example, template//element/example, dataset//concept/conceptDomain/example.
    
@param $in array of Example nodes
returns array of Example nodes in the same order but without empty ones.
:)
declare function utillib:prepareExampleForUpdate($in as element()*) as element()* {
    for $node in $in[exists(node())]
    let $parsedExample  := utillib:parseNode($node)
    let $parsedExample  := 
        if ($parsedExample/*:placeholder[namespace-uri() = 'urn:art-decor:example']) then $parsedExample/*:placeholder/node() else $parsedExample/node()
    return
        <example>
        {
            $node/@type[. = ('neutral', 'valid', 'error')],
            $node/@caption[not(. = '')],
            $parsedExample
        }
        </example>
};

(:~ Prepares a node of type property for update in the database. Only returns nodes that have a name attribute and descendant text contents. 
    Examples of property include dataset/property, concept/property, and transaction/representingTemplate/concept/property. This property 
    element is **not** the same as concept/valueDomain/property, template/classification/property or template//element/property
    
@param $in array of property nodes
returns array of property nodes in the same order but without empty ones
:)
declare function utillib:prepareConceptPropertyForUpdate($in as element(property)*) as element(property)* {
    for $node in $in[@name[not(. = '')]][exists(node())][.//text()[not(normalize-space() = '')]]
    return
        element {name($node)} {
            $node/@name,
            $node/@datatype[not(. = '')],
            if ($node[*]) then $node/node() else utillib:parseNode($node)/node()
        }
};

(:~ Prepares a node of type relationship as found on dataset and concepts and scenarios/actors/actor for update in the database. Only returns nodes that have a type 
    and a ref attribute. 
    This element is **not** the same as template/relationship
    
@param $in array of relationship nodes
returns array of relationship nodes in the same order but without empty ones
:)
declare function utillib:prepareDatasetRelationshipForUpdate($in as element(relationship)*) as element(relationship)* {
    for $node in $in[@type[not(. = '')]][@ref[not(. = '')]]
    let $id := $node/@ref
    let $fl := ($node/@flexibility[. castable as xs:dateTime], 'dynamic')[1]
    group by $id, $fl
    return
        element {name($node[1])} {
            $node[1]/@type,
            $node[1]/@ref,
            $node[1]/@flexibility[. castable as xs:dateTime or . = 'dynamic']
        }
};

(: Get the minimumMultiplicity from conditions, or zero if none :)
declare function utillib:getMinimumMultiplicity($concept as element()) as xs:string {
    let $minimumMultiplicity := 
        if ($concept[@conformance='NP'] | $concept[@prohibited='true'] | $concept[@isOptional='true'] | $concept[@minimumMultiplicity = '']) then
            '0'
        else
        if ($concept/@minimumMultiplicity) then 
            $concept/@minimumMultiplicity
        else 
        if ($concept/condition/@minimumMultiplicity) then 
            if ($concept/condition[@minimumMultiplicity = ''] | $concept/condition[@conformance = 'NP']) then '0' else string(min($concept/condition/@minimumMultiplicity))
        else
        if ($concept[self::attribute]) then 
            '1'
        else ('0')
    return $minimumMultiplicity
};

(:~ Get the maximumMultiplicity from conditions, or * if none :)
declare function utillib:getMaximumMultiplicity($concept as element()) as xs:string {
    let $maximumMultiplicity := 
        if ($concept[@conformance = 'NP'] | $concept[@prohibited = 'true']) then
            '0'
        else
        if ($concept[@maximumMultiplicity = '']) then
            '*'
        else
        if ($concept/@maximumMultiplicity) then 
            $concept/@maximumMultiplicity
        else 
        if ($concept/condition/@maximumMultiplicity) then 
            if ($concept/condition[@maximumMultiplicity = ''] | $concept/condition[@maximumMultiplicity = '*']) then '*' else string(max($concept/condition/@maximumMultiplicity))
        else
        if ($concept[self::attribute]) then 
            '1'
        else ('*')
    return $maximumMultiplicity
};

(:~ serialize textWithMarkup for display in xforms:)
declare function utillib:serializeNode($textWithMarkup as element()) as element() {
    element {QName(namespace-uri($textWithMarkup), name($textWithMarkup))} {
        $textWithMarkup/@*,
        if ($textWithMarkup[* | processing-instruction() | comment()]) then 
            fn:serialize($textWithMarkup/node(),
                <output:serialization-parameters xmlns:output="http://www.w3.org/2010/xslt-xquery-serialization">
                    <output:method>xml</output:method>
                    <output:encoding>UTF-8</output:encoding>
                </output:serialization-parameters>
            )
        else $textWithMarkup/node()
    }
};

(:~ parse serialized content to html for storage :)
declare function utillib:parseNode($textWithMarkup as element()?) as element()? {
    utillib:parseNodeByType($textWithMarkup, 'html')
};

(:~ When you parse XML as HTML sometimes funky things happen. Example: when you have a <code/> element in an
    observation, the util:parse-html will assume that the following-siblings of code should have been inside
    code and actually move stuff into it, rendering the example invalid. Hence, when we parse, we only parse
    into html when explicitly instructed to do so, otherwise we parse into XML
:)
declare function utillib:parseNodeByType($textWithMarkup as element()?, $type as xs:string) as element()? {
let $parsed := 
    if ($textWithMarkup) then ( 
        if ($textWithMarkup[*]) then (
            (:return as-is. It is XML already:)
            $textWithMarkup
        )
        else if ($type=('html','xhtml')) then (
            element {name($textWithMarkup)} {
                $textWithMarkup/@*,
                let $node := util:parse-html($textWithMarkup)
                
                return
                    $node/*/(BODY | body | xhtml:body)/node()
            }
        )
        else ( 
            element {name($textWithMarkup)} {
                $textWithMarkup/@*,
                (:need to wrap in to level element in case there isn't one, e.g. assert with just text:)
                fn:parse-xml(string-join(('&lt;x&gt;',$textWithMarkup,'&lt;/x&gt;'),''))/x/node()
            }
        )
    )
    else ()
return $parsed
};


(:~ Return md5 checksum of node set

@param $nodes         - required. Node set to get the md5 checksum 4
@return md5 checksum
@since 2025-09-02

type-coerces string and all attributes and node content for md5 determination
:)
declare function utillib:getMD54nodeset ($nodes as item()*) {
    util:hash('nodeset-' || string-join($nodes/@*, '-') || '-' || <x>{$nodes/node()}</x>, 'md5')
};


declare function utillib:serializeNodes($textWithMarkup as element()*) as element()* {
    utillib:serializeNodes($textWithMarkup, ())
};
declare function utillib:serializeNodes($textWithMarkup as element()*, $project-languages as item()*) as element()* {
    (: process whatever is in the set :)
    for $node in $textWithMarkup
    return utillib:serializeNode($node)
    ,
    (: add any missing languages, compared to project-languages and art-languages on this server :)
    if ($textWithMarkup) then (
        let $language-set   := 
            for $lang in distinct-values(($project-languages, utillib:getArtLanguages()))
            return if ($textWithMarkup[@language = $lang]) then () else ($lang)
        
        for $lang in $language-set
        let $matchNode      := $textWithMarkup[starts-with(@language, substring($lang,1,2))]
        let $matchNode      := if ($matchNode) then $matchNode else $textWithMarkup[@language='en-US']
        let $matchNode      := if ($matchNode) then $matchNode else $textWithMarkup[1]
        return
            utillib:serializeNode(
                element {name($textWithMarkup[1])}
                {
                    attribute language {$lang}
                    ,
                    $matchNode[1]/node()
                }
            )
    )
    else ()
};

declare function utillib:getLanguageNodes($textNodes as element()*, $project-languages as item()*) as element()* {
    (: process whatever is in the set :)
    $textNodes
    ,
    (: add any missing languages, compared to project-languages and art-languages on this server :)
    if ($textNodes) then (
        let $language-set   := 
            for $lang in distinct-values(($project-languages, utillib:getArtLanguages()))
            return if ($textNodes[@language = $lang]) then () else ($lang)
        
        for $lang in $language-set
        let $matchNode      := $textNodes[starts-with(@language, substring($lang,1,2))]
        let $matchNode      := if ($matchNode) then $matchNode else $textNodes[@language='en-US']
        let $matchNode      := if ($matchNode) then $matchNode else $textNodes[1]
        return
            element {name($textNodes[1])}
            {
                attribute language {$lang}
                ,
                $matchNode[1]/node()
            }
    )
    else ()
};

(:  Return language supported in ART by returning all @xml:lang attributes in the art/resources/form-resources.xml
:   Example: ('en-US','nl-NL','de-DE')
:
:   Note: using utillib:getFormResourcesLocal('art') would have made sense but this kills xforms (http 400) without clear reason
:         for now copy logic from there. Weird. Fixme.
:)
declare function utillib:getArtLanguages() as xs:string+ {
let $packageRoot            := 'art'
let $localResources         := collection($setlib:strArtData)//artXformResources[@packageRoot = $packageRoot]
return 
    if ($localResources) then (
        $localResources/resources/@xml:lang
    )
    else (
        let $packageResources   := doc(concat($setlib:root,$packageRoot,'/resources/form-resources.xml'))/artXformResources
        return (
            $packageResources/resources/@xml:lang
        )
    )
};

(:~ Returns all namespaces in scope of a DECOR project in Schematron convention. 
:   Either @param $projectId or @param $projectPrefix is required. $projectId takes precedence over $projectPrefix.
:   <ns uri="xx" prefix="yy"/>
:   
:   There are two default elements that will always be returned:
:   <ns uri="urn:hl7-org:v3" prefix="hl7"/>
:   <ns uri="urn:hl7-org:v3" prefix="cda"/>
:   
:   @param $projectId       - optional. Shall match decor/project/@id
:   @param $projectPrefix   - optional. Shall match decor/project/@prefix
:   @return zero or more ns elements
:   @since 2015-03-19
:)
declare function utillib:getDecorNamespaces($projectId as xs:string?, $projectPrefix as xs:string?) as element(ns)* {
    let $decor          :=
        if ($projectId) then 
            $setlib:colDecorData//project[@id=$projectId]/ancestor::decor
        else (
            $setlib:colDecorData//project[@prefix=$projectPrefix]/ancestor::decor
        )
    
    return
        utillib:getDecorNamespaces($decor[1])
};
declare function utillib:getDecorNamespaces($decor as element(decor)?) as element(ns)* {
    let $reservedPrefixes   := ('xml','xsi','hl7','cda')

    return
    if ($decor) then (
        
        let $ns-default     := 
            if ($decor/project/defaultElementNamespace[string-length(@ns)>0]) then
                replace($decor/project/defaultElementNamespace/@ns,':.*','')
            else ('hl7')
        
        let $ns-set         :=
            if ($decor) then (
                for $ns-prefix at $i in in-scope-prefixes($decor)[not(.=$reservedPrefixes)]
                let $ns-uri := namespace-uri-for-prefix($ns-prefix, $decor)
                return
                    <ns uri="{$ns-uri}" prefix="{$ns-prefix}" default="{$ns-prefix=$ns-default}"/>
            ) else ()
        let $ns-xml         := <ns uri="http://www.w3.org/XML/1998/namespace" prefix="xml" default="{$ns-default='xml'}" readonly="true"/>
        let $ns-hl7         := <ns uri="urn:hl7-org:v3" prefix="hl7" default="{$ns-default='hl7'}" readonly="true"/>
        let $ns-cda         := <ns uri="urn:hl7-org:v3" prefix="cda" default="{$ns-default='cda'}" readonly="true"/>
        let $ns-xsi         := 
            if (in-scope-prefixes($decor)[. = 'xsi']) then
                <ns uri="http://www.w3.org/2001/XMLSchema-instance" prefix="xsi" default="{$ns-default='xsi'}" readonly="true"/>
             else ()
        
        return
            ($ns-set | $ns-xml | $ns-hl7 | $ns-cda | $ns-xsi)
        
    ) else ()
    
};

(:~ Updates the current DECOR namespace declarations with the given set. The given set is assumed to be the 
:   full set you want to have on the project. The default namespace declarations for hl7 and cda are never updated or deleted
:   The set should have zero or more elements that look like:
:   <ns uri="xx" prefix="yy"/>
:   
:   @param $project         - required. Shall be element(decor), match decor/project/@id or match decor/project/@prefix
:   @param $namespace-nodes - optional. Zero nodes will delete every declaration except xml, hl7 and cda
:   @return nothing
:   @since 2015-03-19
:)
declare function utillib:setDecorNamespaces($project as item(), $namespace-nodes as element(ns)*) {
    let $reservedPrefixes                 := ('xml','xsi','hl7','cda')
    let $currentDecor as element(decor)?  := utillib:getDecor($project)
    let $ns-set                           := 
        for $ns in $namespace-nodes[string-length(@uri) gt 0][string-length(@prefix) gt 0][not(@prefix = 'xml')]
        return
            (: protected prefixes :)
            if ($ns[not(@uri = 'http://www.w3.org/XML/1998/namespace')][@prefix = 'xml']) then
                error(xs:QName('utillib:setDecorNamespaces'), 'Protected prefix ''' || $ns/@prefix || ''' SHALL be http://www.w3.org/XML/1998/namespace. Found: "' || $ns/@url || '"')
            else
            if ($ns[not(@uri = 'http://www.w3.org/2001/XMLSchema-instance')][@prefix = 'xsi']) then
                error(xs:QName('utillib:setDecorNamespaces'), 'Protected prefix ''' || $ns/@prefix || ''' SHALL be http://www.w3.org/2001/XMLSchema-instance. Found: "' || $ns/@url || '"')
            else
            if ($ns[not(@uri = 'urn:hl7-org:v3')][@prefix = ('hl7', 'cda')]) then
                error(xs:QName('utillib:setDecorNamespaces'), 'Protected prefix ''' || $ns/@prefix || ''' SHALL be urn:hl7-org:v3. Found: "' || $ns/@url || '"')
            else
            if ($ns[not(@uri = 'urn:hl7-org:sdtc')][@prefix = 'sdtc']) then
                error(xs:QName('utillib:setDecorNamespaces'), 'Protected prefix ''' || $ns/@prefix || ''' SHALL be urn:hl7-org:sdtc. Found: "' || $ns/@url || '"')
            else (
                $ns
            )
    
    let $delete             := update delete $currentDecor/@*[matches(local-name(),'^dummy-\d*')]
    
    let $add                :=
        for $ns at $i in $ns-set
        let $ns-uri         := $ns/@uri
        let $ns-prefix      := $ns/@prefix
        order by lower-case($ns/@prefix)
        return
            update insert attribute {QName($ns-uri,concat($ns-prefix,':dummy-',$i))} {$ns-uri} into $currentDecor
    
    (: workaround for eXist-db not recognizing namespaces on the root unless you re-save the whole thing :)
    let $coll               := util:collection-name($currentDecor)
    let $res                := util:document-name($currentDecor)
    let $doc                := doc(concat($coll, '/', $res))
    let $store              := xmldb:store($coll, $res, $doc)
    
    return ()
};

(:~
:   The UI has dealt with whether or not this status transition is allowable, but will check here too.
:   We get these properties to set:
:   <statusChange ref="object-id" effectiveDate="object-effectiveDate?" statusCode="xs:string" versionLabel="xs:sting?" expirationDate="xs:dateTime?" recurse="true|false"/>
:
:   Step 1: find object
:           if not: <response>NOT FOUND</response>
:   Step 2: check if user is author in object project
:           if not: <response>NO PERMISSION</response>
:   Step 3: check if object has lock set and if @recurse='true' check all underlying objects
:           recursion if only applicable to dataset|concept|scenario|transaction
:           if lock: <response>{first-lock}</response>
:   Step 4: apply status/versionLabel/expirationDate
:           statusCode is added/updated (assumed to be valued)
:           versionLabel/expirationDate is added/updated if valued, or deleted otherwise
:           recursion is applied if @recurse='true', but only if the child object 
:           (concept|transaction) matches the statusCode of the main object
:
:   So if the main object was draft, then recursion stops when the first @statusCode!=draft 
:   is encounted. This is not considered an error so the user needs to check before/after 
:   calling this function
:
:   This function is called from:
:       decor-codeSystems       codeSystem          ItemStatusLifeCycle
:       decor-datasets          dataset             ItemStatusLifeCycle
:                               concept             ItemStatusLifeCycle
:       decor-scenarios         scenario            ItemStatusLifeCycle
:                               transaction         ItemStatusLifeCycle
:       decor-valuesets         valueSet            ItemStatusLifeCycle
:
:       decor-templates         templates           TemplateStatusLifeCycle
:       decor-template-mapping  templates           TemplateStatusLifeCycle
:
:   This function is currently not called for updating status of Releases and Issues
:
:)
declare function utillib:applyStatusProperties($authmap as map(*), $object as element(), $originalStatus as xs:string?, $newStatus as xs:string?, $newVersionLabel as xs:string?, $newExpirationDate as xs:string?, $newOfficialReleaseDate as xs:string?, $recurse as xs:boolean, $list as xs:boolean, $projectPrefix as xs:string) as element()* {
    utillib:applyStatusProperties($authmap, $object, $originalStatus, $newStatus, $newVersionLabel, $newExpirationDate, $newOfficialReleaseDate, $recurse, $list, $projectPrefix, ())
};

declare function utillib:applyStatusProperties($authmap as map(*), $object as element(), $originalStatus as xs:string?, $newStatus as xs:string?, $newVersionLabel as xs:string?, $newExpirationDate as xs:string?, $newOfficialReleaseDate as xs:string?, $recurse as xs:boolean, $list as xs:boolean, $projectPrefix as xs:string, $antiresursionlist as xs:string*) as element()* {
    let $newStatus              := $newStatus[string-length(normalize-space()) gt 0]
    let $activeObject           := if ($object[self::codedConcept]) then $object/ancestor::codeSystem else $object
    
    let $statuschangeallowed    := if (empty($newStatus)) then true() else utillib:isStatusChangeAllowable($object, $newStatus)
    let $canLock                := decorlib:canLock($authmap, $activeObject)
    let $sourceType             := decorlib:getObjectDecorType($activeObject)
    
    let $unfinishedTransactions := $object/descendant-or-self::transaction[representingTemplate[descendant::*[@minimumMultiplicity = ''] | descendant::*[@maximumMultiplicity = '']]]
    let $trstatuschangeallowed  := not(exists($unfinishedTransactions) and (empty($newStatus) or $newStatus = ('final', 'cancelled', 'rejected', 'deprecated')))
    
    let $newExpirationDate      := 
        if ($newExpirationDate castable as xs:dateTime) then $newExpirationDate else 
        if ($newExpirationDate castable as xs:date) then concat($newExpirationDate,'T00:00:00')
        else ($newExpirationDate)
    let $newOfficialReleaseDate := 
        if ($newOfficialReleaseDate castable as xs:dateTime) then $newOfficialReleaseDate else 
        if ($newOfficialReleaseDate castable as xs:date) then concat($newOfficialReleaseDate,'T00:00:00')
        else ($newOfficialReleaseDate)
    
    let $update                 :=
        if ($list) then () else 
        if ($statuschangeallowed and $trstatuschangeallowed and $canLock) then (
            if (empty($sourceType)) then () else histlib:AddHistory($authmap?name, $sourceType, $projectPrefix, if ($object[@statusCode=('active', 'final')]) then 'patch' else 'version', $object)
            ,
            if (empty($newStatus)) then () else
            if ($object/@statusCode) then
                update value $object/@statusCode with $newStatus
            else (
                update insert attribute statusCode {$newStatus} into $object
            ),
            if (empty($newVersionLabel)) then () else
            if (string-length($newVersionLabel) gt 0) then
                if ($object/@versionLabel) then
                    update value $object/@versionLabel with $newVersionLabel
                else (
                    update insert attribute versionLabel {$newVersionLabel} into $object
                )
            else (
                update delete $object/@versionLabel
            ),
            if (empty($newExpirationDate)) then () else
            if (string-length($newExpirationDate) gt 0) then
                if ($object/@expirationDate) then
                    update value $object/@expirationDate with $newExpirationDate
                else (
                    update insert attribute expirationDate {$newExpirationDate} into $object
                )
            else (
                update delete $object/@expirationDate
            ),
            if (empty($newOfficialReleaseDate)) then () else
            if (string-length($newOfficialReleaseDate) gt 0) then
                if ($object/@officialReleaseDate) then
                    update value $object/@officialReleaseDate with $newOfficialReleaseDate
                else (
                    update insert attribute officialReleaseDate {$newOfficialReleaseDate} into $object
                )
            else (
                update delete $object/@officialReleaseDate
            ),
            if ($object/self::transaction) then (
                if ($object[@effectiveDate]) then () else (
                    update insert attribute effectiveDate {($object/ancestor::*/@effectiveDate)[1]} into $object
                )
            ) else ()
        ) else ()
    
    return (
        element {if ($statuschangeallowed and $trstatuschangeallowed and $canLock) then 'success' else 'error'} {
            attribute itemcode {$sourceType},
            attribute itemname {local-name($object)},
            $object/(@* except (@itemcode | @itemname)),
            if ($statuschangeallowed) then () else (
                'Status transition not allowed from ' || $object/@statusCode || ' to ' || $newStatus || '.'
            ),
            if ($trstatuschangeallowed) then () else 
                'Status transition not allowed from ' || $object/@statusCode || ' to ' || $newStatus || ', because ' || 
                    count($object/descendant::*[@minimumMultiplicity = ''] | $object/descendant::*[@maximumMultiplicity = '']) || 
                ' concepts exist in one or more underlying transactions with undefined minimumMultiplicities and/or maximumMultiplicities. Please check transactions: ' || 
                string-join(
                    for $transaction in $unfinishedTransactions
                    return
                        concat('"', $transaction/name[1], '"')
                , ' '),
            if ($canLock) then () else 'Unable to get a lock. This is likely because it is locked by someone else.'
        }
        ,
        (:do recursion, but stop as soon we get to an artifact with a different status than our main artifact to respect the status machine:)
        if ($recurse) then (
            switch (name($object))
            case 'dataset'
            case 'concept' return (
                for $child in $object/concept[empty($newStatus) or utillib:isStatusChangeAllowable(., $newStatus)]
                return utillib:applyStatusProperties($authmap, $child, $originalStatus, $newStatus, $newVersionLabel, $newExpirationDate, $newOfficialReleaseDate, $recurse, $list, $projectPrefix, ())
            )
            case 'scenario'
            case 'transaction' return (
                for $child in $object/transaction[empty($newStatus) or utillib:isStatusChangeAllowable(., $newStatus)]
                return utillib:applyStatusProperties($authmap, $child, $originalStatus, $newStatus, $newVersionLabel, $newExpirationDate, $newOfficialReleaseDate, $recurse, $list, $projectPrefix, ())
            )
            case 'codeSystem' return (
                let $codedConceptStatus :=
                    switch ($newStatus)
                    case 'pending' return 'draft'
                    case 'final' return 'active'
                    default return $newStatus
                let $children   := $object//codedConcept[empty($newStatus) or utillib:isStatusChangeAllowable(., $codedConceptStatus)]

                for $child in $children
                return 
                    if ($child[@code = $antiresursionlist]) then () else (
                        utillib:applyStatusProperties($authmap, $child, $originalStatus, $codedConceptStatus, $newVersionLabel, $newExpirationDate, $newOfficialReleaseDate, $recurse, $list, $projectPrefix, distinct-values(($object/@code, $children/@code, $antiresursionlist)))
                    )
            )
            case 'codedConcept' return (
                let $children   := $object/../codedConcept[parent[@code = $object/@code]][empty($newStatus) or utillib:isStatusChangeAllowable(., $newStatus)]
                
                for $child in $children
                return 
                    if ($child[@code = $antiresursionlist]) then () else (
                        utillib:applyStatusProperties($authmap, $child, $originalStatus, $newStatus, $newVersionLabel, $newExpirationDate, $newOfficialReleaseDate, $recurse, $list, $projectPrefix, distinct-values(($object/@code, $children/@code, $antiresursionlist)))
                    )
            )
            default return ()
        ) else ()
    )
};

(: **** ESSENTIAL SERVER FUNCTIONS TO AVOID CIRCULAR IMPORT **** :)

(:~ Return the installed FHIR server versions. Example endpoints: 1.0, 3.0, 4.0
    Any collection under $setlib:strFhir that holds an expath-pkg.xml as a sign of an installed package is returned.
    
    @return sequence of strings
    @since 2015-03-27
:)
declare function utillib:getInstalledFhirServices() as xs:string* {
    
    if (xmldb:collection-available($setlib:strFhir)) then (
        for $child-collection in xmldb:get-child-collections($setlib:strFhir)
        return
            if (xmldb:get-child-resources(concat($setlib:strFhir,'/',$child-collection))[. = 'expath-pkg.xml']) then
                $child-collection
            else ()
    ) else ()
};

(:~ Return the configured server-url http or https for ART-DECOR services or empty string. Example: http://art-decor.org/decor/services/
    @return xs:anyURI('http://.../services/')
    @since 2014-03-27
:)
declare function utillib:getServerURLServices() as xs:string? {
    doc($setlib:strServerInfo)/server-info/url-art-decor-services/string()
};

(:~ Return the configured server-url http or https for ART-DECOR or empty string. Example: https://art-decor.org/art-decor/
    @return xs:anyURI('http://.../art-decor/')
    @since 2014-03-27
:)
declare function utillib:getServerURLArt() as xs:string? {
    doc($setlib:strServerInfo)/server-info/url-art-decor-deeplinkprefix/string()
};

(:~ Return the configured server-url http or https for ART-DECOR 3 Vue or empty string. Example: https://art-decor.org/ad/
    @return xs:anyURI('http://.../ad/')
    @since 2014-03-27
:)
declare function utillib:getServerURLArt3() as xs:string? {
    (doc($setlib:strServerInfo)/server-info/url-art-decor3-deeplinkprefix, replace(utillib:getServerURLArt(), '/art-decor.*$', '/ad/#/'))[not(. = '')][1]
};

(:~ Return the configured server-url http or https for ART-DECOR FHIR services or empty string. Example: https://art-decor.org/fhir/
    @return xs:anyURI('http://.../services/')
    @since 2015-02-27
:)
declare function utillib:getServerURLFhirServices() as xs:string? {
    doc($setlib:strServerInfo)/server-info/url-fhir-services
};

(:~ Return the configured server-url http or https for ART-DECOR FHIR services or empty string.
    Example: http://art-decor.org/fhir/
    
    @return 'http://.../services/' as xs:string
    @since 2015-02-27
:)
declare function utillib:getServerURLFhirCanonicalBase() as xs:string? {

    let $d                      := doc($setlib:strServerInfo)/server-info
    return if ($d/url-fhir-canonical-base) then $d/url-fhir-canonical-base else $d/url-fhir-services
};

(:~ Return the configured server-language or default value 'en-US'
    @return server-language as xs:string('ll-CC')
    @since 2014-03-27
:)
declare function utillib:getServerLanguage() as xs:string {

    let $tmp                    := doc($setlib:strServerInfo)/server-info/defaultLanguage
    return if ($tmp) then $tmp else ($setlib:strDefaultServerLanguage)
};

(:~ Return the available server-logo for display top right in ART. Example: art-decor-logo40.png
    @return string
    @since 2014-09-10
:)
declare function utillib:getServerLogo() as xs:string {
    
    let $tmp                    := doc($setlib:strServerInfo)/server-info/art-server-logo
    return if ($tmp) then $tmp else ($setlib:strDefaultServerLogo)
};

(:~ Return the configured server-url http or https for ART-DECOR API or empty string. Example: https://art-decor.org/art-decor/
   @return xs:anyURI('https://.../exist/apps/api')
   @since 2021-03-10
:)
declare function utillib:getServerURLArtApi() as xs:string? {
    doc($setlib:strServerInfo)/server-info/url-art-decor-api/string()
};

(:~ Return the default configured server-baseId for a type. Get types through serverapi:getServerIdTypes()
    @return types as xs:string?
    @since 2015-01-14
:)
declare function utillib:getServerDefaultId($type as xs:string) as xs:string? {
    doc($setlib:strServerInfo)/server-info/ids/baseId[@type=$type][@default='true']/@id[string-length()>0]
};

(: **** / ESSENTIAL SERVER FUNCTIONS TO AVOID CIRCULAR IMPORT **** :)

(: **** DECOR.xsd functions **** :)

(: get Decor Types from DECOR.xsd:)
declare function utillib:getLabelsAndHints($type as element()) as element()* {
let $art-languages  := utillib:getArtLanguages()
let $labels         := $type/xs:annotation/xs:appinfo/xforms:label
let $hints          := $type/xs:annotation/xs:appinfo/xforms:hint
let $hints          := if ($hints) then $hints else $type/xs:annotation/xs:documentation
return (
    for $label in $labels
    return
    <label language="{$label/@xml:lang}">{$label/text()}</label>
    ,
    (:add any missing language as copy from en-US:)
    if ($labels) then (
        for $lang in $art-languages[not(. = $labels/@xml:lang)]
        return
        <label language="{$lang}">{$labels[@xml:lang = 'en-US']/text()}</label>
    ) else ()
    ,
    for $hint in $hints
    return
    <hint language="{$hint/@xml:lang}">{$hint/text()}</hint>
    ,
    (:add any missing language as copy from en-US:)
    if ($hints) then (
        for $lang in $art-languages[not(. = $hints/@xml:lang)]
        return
        <hint language="{$lang}">{$hints[@xml:lang = 'en-US']/text()}</hint>
    ) else ()
)
};

(:~ Called from all DECOR oriented forms :)
declare function utillib:getDecorTypes() as element()* {
    utillib:getDecorTypes(false())
};

(:~ Called from DECOR-core post-install.xql with parameter true() to recreate the normalized xml file from a potentially updated DECOR.xsd file :)
declare function utillib:getDecorTypes($recreate as xs:boolean) as element()* {
    let $decorTypes     := 
        if ($recreate) then () else if (doc-available($setlib:strDecorTypes)) then doc($setlib:strDecorTypes)/list[@artifact = 'TYPES'] else ()
    
    return
    if ($recreate or empty($decorTypes)) then (
        let $types      :=
            (:<xs:simpleType name="DecorAndOtherObjectFormats">
                <xs:union memberTypes="DecorObjectFormat FhirObjectFormat NonEmptyString"/>
            </xs:simpleType>:)
            for $simpleType in $setlib:docDecorSchema/xs:schema/xs:simpleType[xs:union] | $setlib:docDecorBasicSchema/xs:schema/xs:simpleType[xs:union]
            let $memberTypes    := $setlib:docDecorSchema/xs:schema/xs:simpleType[@name = $simpleType/xs:union/tokenize(@memberTypes, '\s')] |
                                   $setlib:docDecorBasicSchema/xs:schema/xs:simpleType[@name = $simpleType/xs:union/tokenize(@memberTypes, '\s')]
            return
                <xs:simpleType>
                {
                    $simpleType/@name,
                    $simpleType/xs:annotation
                }
                {
                    <xs:restriction base="xs:string">
                    {
                        $memberTypes//xs:enumeration
                    }
                    </xs:restriction>
                }
                </xs:simpleType>
            

        let $types      := ($types|
                            $setlib:docDecorSchema/xs:schema/xs:element|
                            $setlib:docDecorSchema/xs:schema/xs:complexType|
                            $setlib:docDecorSchema/xs:schema/xs:simpleType[.//xs:enumeration]|
                            $setlib:docDecorBasicSchema/xs:schema/xs:element|
                            $setlib:docDecorBasicSchema/xs:schema/xs:complexType|
                            $setlib:docDecorBasicSchema/xs:schema/xs:simpleType[.//xs:enumeration])
        let $decorTypes := 
            <list artifact="TYPES" current="{count($types)}" total="{count($types)}" all="{count($types)}" lastModifiedDate="{current-dateTime()}" xmlns:json="http://www.json.org">
            {
                for $type in $types
                order by $type/@name
                return
                    switch ($type/@name)
                    case 'InstalledFhirEndpoints' return (
                        utillib:addJsonArrayToElements(
                            element {$type/@name} {
                                utillib:getLabelsAndHints($type)
                                ,
                                (: eliminate need to calling serverapi, avoiding need for circular reference :)
                                for $endpoint in utillib:getInstalledFhirServices()
                                let $label      :=
                                    switch ($endpoint)
                                    case '1.0'
                                    case 'dstu2' return 'DSTU2'
                                    case '3.0'
                                    case 'stu3' return 'STU3'
                                    default return (
                                        if (matches($endpoint, '^\d+\.\d+(\.\d+)?$')) then
                                            concat('R', string-join(tokenize($endpoint, '\.')[position() le 2], '.'))
                                        else (
                                            $endpoint
                                        )
                                    )
                                order by $endpoint
                                return 
                                    <enumeration name="{$endpoint}">
                                    {
                                        utillib:getLabelsAndHints(
                                            <xs:enumeration value="{$endpoint}">
                                                <xs:annotation>
                                                    <xs:appinfo>
                                                        <xforms:label xml:lang="en-US">{$label}</xforms:label>
                                                    </xs:appinfo>
                                                </xs:annotation>
                                            </xs:enumeration>
                                        )
                                    }
                                    </enumeration>
                            }
                        )
                    )
                    case 'InstalledMenuTemplates' return (
                        utillib:addJsonArrayToElements(
                            element {$type/@name} {
                                utillib:getLabelsAndHints($type)
                                ,
                                (: eliminate need to calling serverapi, avoiding need for circular reference :)
                                (:for $xls in serverapi:getServerMenuTemplates():)
                                for $xls in ('art-menu-template.xml', 'artdecororg-menu-template.xml', 'lab-menu-template.xml', 'terminology-menu-template.xml', 'xis-menu-template.xml')
                                order by $xls
                                return 
                                    <enumeration name="{$xls}">
                                    {
                                        utillib:getLabelsAndHints(
                                            <xs:enumeration value="{$xls}">
                                                <xs:annotation>
                                                    <xs:appinfo>
                                                        <xforms:label xml:lang="en-US">{$xls}</xforms:label>
                                                    </xs:appinfo>
                                                </xs:annotation>
                                            </xs:enumeration>
                                        )
                                    }
                                    </enumeration>
                            }
                        )
                    )
                    default return (
                        utillib:addJsonArrayToElements(
                            element {$type/@name} {
                                utillib:getLabelsAndHints($type),
                                for $element in $type//xs:element
                                return
                                <element>
                                {
                                    $element/@name | $element/@ref,
                                    utillib:getLabelsAndHints($element)
                                }
                                </element>
                                ,
                                for $attribute in $type//xs:attribute
                                return
                                <attribute>
                                {
                                    $attribute/@name | $attribute/@ref,
                                    utillib:getLabelsAndHints($attribute)
                                }
                                </attribute>
                                ,
                                for $enumeration in $type//xs:enumeration
                                return
                                <enumeration>
                                {
                                    $enumeration/@value,
                                    utillib:getLabelsAndHints($enumeration)
                                }
                                </enumeration>
                            }
                        )
                )
            }
            </list>
        
        (:don't store if we cannot write:)
        let $f          := tokenize($setlib:strDecorTypes,'/')[last()]
        let $upd        := 
            if (doc-available($setlib:strDecorTypes)) then
                if (sm:has-access(xs:anyURI(concat($setlib:strArtData, '/', $f)),'w')) then (
                    sm:chgrp(xs:anyURI(xmldb:store($setlib:strArtData, $f, $decorTypes)), 'decor')
                )
                else ()
            else if (sm:has-access(xs:anyURI($setlib:strArtData),'w')) then
                sm:chgrp(xs:anyURI(xmldb:store($setlib:strArtData, $f, $decorTypes)), 'decor')
            else ()
        
        return $decorTypes
    ) else (
        $decorTypes
    )
};

(:~ Parse string into xs:dateTime. String may be a (partial) ISO 8601. Year is required. Missing month will be 01 for January. Missing day will 
    be 01. Missing hours, minutes or seconds will be 00. String may also be a relative statement T((([-+]nn(.nn)[YMDhms])({hh:mm:ss})) where 
    T is current-dateTime(). You may deduct nn(.nn) from or add nn(.nn) to T where nn(.nn) is a number and [YMDhms] determines if those are 
    years, months, days, hours, minutes, or seconds. Finally you may give the result a fixed time string.
    
    @param $variablevaguedatetime - optional. String to parse into an xs:dateTime
    @return a valid xs:dateTime or nothing

:)
declare function utillib:parseAsDateTime($variablevaguedatetime as xs:string?) as xs:dateTime? {
    if ($variablevaguedatetime castable as xs:dateTime) then
        xs:dateTime($variablevaguedatetime)
    else
    if ($variablevaguedatetime castable as xs:date) then
        xs:dateTime(concat($variablevaguedatetime, 'T00:00:00'))
    else
    (: variable logic :)
    if (starts-with($variablevaguedatetime, 'T')) then (
        let $nowdate            := current-date()
        let $nowdatetime        := current-dateTime()
        let $plusminus          := substring($variablevaguedatetime, 2, 1)
        let $plusminus          := if ($plusminus = '+' or $plusminus = '-') then $plusminus else ()
        let $plusminusstring    := 
            if (empty($plusminus)) then () else 
            if (matches($variablevaguedatetime, '^T.(\d+(\.\d+)?[YMDhms]).*')) then replace($variablevaguedatetime, '^T.(\d+(\.\d+)?[YMDhms]).*', '$1') 
            else ()
        let $plusminusnumber    := replace($plusminusstring, '.$', '')[string-length() gt 0]
        let $plusminustype      := replace($plusminusstring, '.+(.)$', '$1')[string-length() gt 0]
        let $fixedtime          := 
            if (matches($variablevaguedatetime, 'T.*\{\d{2}:\d{2}:\d{2}\}.*')) then
                substring-before(substring-after($variablevaguedatetime, '{'), '}')
            else ()
        
        return
        if (empty($plusminus) and empty($fixedtime)) then 
            $nowdatetime
        else
        if (empty($plusminus)) then
            if ($fixedtime castable as xs:time) then xs:dateTime(concat(string($nowdate), 'T', $fixedtime)) else ()
        else (
            let $duration       := 
                switch  ($plusminustype)
                case 'Y' return xs:yearMonthDuration(concat('P', $plusminusnumber, $plusminustype))
                case 'M' return xs:yearMonthDuration(concat('P', $plusminusnumber, $plusminustype))
                case 'D' return xs:dayTimeDuration(concat('P', $plusminusnumber, $plusminustype))
                case 'h' return xs:dayTimeDuration(concat('PT', $plusminusnumber, upper-case($plusminustype)))
                case 'm' return xs:dayTimeDuration(concat('PT', $plusminusnumber, upper-case($plusminustype)))
                case 's' return xs:dayTimeDuration(concat('PT', $plusminusnumber, upper-case($plusminustype)))
                default return ()
            let $calcdatetime   := 
                switch  ($plusminus)
                case '-' return $nowdatetime - $duration
                case '+' return $nowdatetime + $duration
                default return $nowdatetime
            
            return
                if (empty($fixedtime)) then $calcdatetime else 
                if ($fixedtime castable as xs:time) then xs:dateTime(concat(substring-before($nowdatetime, 'T'), 'T', $fixedtime))
                else ()
            )
    )
    (: partial dateTime logic :)
    else (
        let $year       := substring($variablevaguedatetime, 1, 4)
        let $month      := substring($variablevaguedatetime, 5, 2)
        let $month      := if ($month castable as xs:integer) then $month else '01'
        let $day        := substring($variablevaguedatetime, 7, 2)
        let $day        := if ($day castable as xs:integer) then $day else '01'
        let $hour       := substring($variablevaguedatetime, 10, 2)
        let $hour       := if ($hour castable as xs:integer) then $hour else '00'
        let $minute     := substring($variablevaguedatetime, 12, 2)
        let $minute     := if ($minute castable as xs:integer) then $minute else '00'
        let $second     := substring($variablevaguedatetime, 14, 2)
        let $second     := if ($second castable as xs:integer) then $second else '00'
        
        let $dateTime   := concat($year, '-', $month, '-', $day, 'T', $hour, ':', $minute, ':', $second)
        
        return
            if ($dateTime castable as xs:dateTime) then xs:dateTime($dateTime) else ()
    )
};

(: **** HTTP **** :)
(:~ Last-Modified: <day-name>, <day> <month> <year> <hour>:<minute>:<second> GMT 
    Last-Modified: Wed, 21 Oct 2015 07:28:00 GMT:)
declare function utillib:getHttpLastModified($dateTime as xs:string?) as map()? {
    let $dateTime := utillib:parseAsDateTime($dateTime) 
    return
    if (empty($dateTime)) then () else (
        map { "Last-Modified": format-dateTime(adjust-dateTime-to-timezone($dateTime, xs:dayTimeDuration("PT0H")), ' [FNn,*-3], [D] [MNn] [Y0001] [h01]:[m01]:[s01] GMT', 'en', (), ()) }
    )
};

(: **** / HTTP **** :)

(:~ Add an Amsterdam timezone to an xs:dateTime without one. Return input unaltered otherwise.
@param $in xs:dateTime with or without timezone
:)
declare function utillib:add-Amsterdam-timezone($in as xs:dateTime) as xs:dateTime {
    if (empty(timezone-from-dateTime($in))) then ( 
        (: Since 1996 DST starts last Sunday of March 02:00 and ends last Sunday of October at 03:00/02:00 (clock is set backwards) :)
        (: There is one hour in october (from 02 - 03) for which we can't be sure if no timezone is provided in the input, 
            we default to standard time (+01:00), the correct time will be represented if a timezone was in the input, 
            otherwise we cannot know in which hour it occured (DST or standard time) :)
        let $March31                    := xs:date(concat(year-from-dateTime($in), '-03-31'))
        let $DateTime-Start-SummerTime  := xs:dateTime(concat(year-from-dateTime($in), '-03-', (31 - utillib:day-of-week($March31)), 'T02:00:00Z'))
        let $October31                  := xs:date(concat(year-from-dateTime($in), '-10-31'))
        let $DateTime-End-SummerTime    := xs:dateTime(concat(year-from-dateTime($in), '-10-', (31 - utillib:day-of-week($October31)), 'T02:00:00Z'))
        
        return
            if ($in ge $DateTime-Start-SummerTime and $in lt $DateTime-End-SummerTime) then
                (: return UTC +2 in summer :)
                adjust-dateTime-to-timezone($in, xs:dayTimeDuration('PT2H'))
            else (
                (: return UTC +1 in winter :)
                adjust-dateTime-to-timezone($in, xs:dayTimeDuration('PT1H'))
            )
    )
    else (
        $in
    )
};

(:~ Returns day of week of a certain date as integer. Sunday = 0, Saturday = 6.
@param $date xs:date for which the day of week needs to be returned
:)
declare function utillib:day-of-week($date as xs:date?) as xs:integer? {
    if (empty($date)) then () else (
        (:let $ancientSunday := xs:date('1901-01-06'):)
        let $ancientSunday := xs:date('0001-01-07')
        
        return
            if (xs:date($date) ge $ancientSunday) then
                xs:integer((xs:date($date) - $ancientSunday) div xs:dayTimeDuration('P1D')) mod 7
            else (
                xs:integer(($ancientSunday - xs:date($date)) div xs:dayTimeDuration('P1D')) mod 7
            )
    )
};

(:~ Check if input string is an ISO OID
    @param $oid - optional. If empty result is false
    @return true if complies with OID pattern or false otherwise
:)
declare function utillib:isOid($oid as xs:string?) as xs:boolean {
    matches($oid, "^[0-2](\.(0|[1-9][0-9]*))*$")
};

(:~ get a name for an OID, e.g. "SNOMED-CT" for 2.16.840.1.113883.6.96
    - First check the OID Registry Lookup file
    - Then check any DECOR defined ids in repositories, or specific to a project
    - Then check any DECOR defined codeSystems in repositories, or specific to the project
    - If no name could be found, return empty string
    
    @param $oid - optional. The OID to get the display name for
    @param $language - required. The language to get the name in
    @param $projectPrefix - optional. The prefix of the project or element(decor) itself. Falls back to 'all' projects marked as repository 
:)
declare function utillib:getNameForOID($oid as xs:string?, $language as xs:string?, $decorOrPrefix as item()?) as xs:string {
let $decorOrPrefix  := if ($decorOrPrefix instance of xs:string) then $decorOrPrefix[not(. = '')] else ($decorOrPrefix/ancestor-or-self::decor)[1]
let $language       := if (string-length($language) gt 0) then $language else ('en-US')
let $return         :=
    if (string-length($oid)=0) then ('') else (
        try {
            let $registryOids   := $setlib:colOidsData//oid[@oid = $oid]
            (:First get from primary registration if possible 
              <oid oid="2.16.840.1.113883.2.4.3.1" creationDate="20100101" status="completed" symbolicName="" category="root" registrationAuthorityCode="PRI">
            :)
            let $nameInRegistry := 
                if ($registryOids) then (
                    let $n      := $registryOids[@registrationAuthorityCode = 'PRI']/name[@language = $language]
                    let $n      := if ($n) then $n else $registryOids/name[@language = $language]
                    let $n      := if ($n) then $n else $registryOids[@registrationAuthorityCode = 'PRI']/name
                    let $n      := if ($n) then $n else $registryOids/name
                    return
                        $n[1]
                )
                else ()
            
            return
            if ($nameInRegistry) then 
                $nameInRegistry
            else (
                let $decor          := 
                    if (empty($decorOrPrefix)) then $setlib:colDecorData else (
                        let $baseDecor  := utillib:getDecor($decorOrPrefix, (), ())
                        (:let $bbrs       := utillib:getBuildingBlockRepositories($baseDecor, (), ()):)
                        return
                            $baseDecor, $setlib:colDecorData
                    )
                let $decor1         := $decor//terminology/codeSystem[@id = $oid] 
                let $decor2         := $decor//terminology/codeSystem[@ref = $oid]
                let $decor3         := $decor//ids/id[@root = $oid]/designation
                let $projectSystems := ($decor1 | $decor2 | $decor3)
                
                let $n              := $projectSystems[@language = $language]/@displayName
                let $n              := if ($n) then $n else $projectSystems/@displayName
                let $n              := if ($n) then $n else $projectSystems/@name
                
                return
                if ($n) then $n else (
                    let $baseId     := utillib:getBaseId($oid)
                    let $id         := if ($baseId) then replace($oid, concat($baseId/@id,'\.?'), $baseId/@prefix) else ($oid)
                    return
                        if ($oid = $id) then () else ($id)
                )
            )
        }
        catch * {()}
    )
return if ($return) then $return[1] else ('')
};

(: OID coming in: 2.16.840.1.113883.3.1937.99.62.3.1.1
    Look for the longest matching OID we can get a name for
    2.16.840.1.113883.3.1937.99.62.3.1
    2.16.840.1.113883.3.1937.99.62.3
    2.16.840.1.113883.3.1937.99.62
    2.16.840.1.113883.3.1937.99
    2.16.840.1.113883.3.1937
    2.16.840.1.113883.3
    2.16.840.1.113883
    2.16.840.1
    2.16.840
    2.16
    2
:)
declare %private function utillib:getBaseId($oid as xs:string?) as element(baseId)? {
    if (string-length($oid) = 0) then () else (
        (:let $baseId := map:get($basemap, $oid):)
        let $baseId := $setlib:colDecorData//baseId[@id = $oid][@prefix]
        
        return
        if ($baseId) then $baseId[1] else (
            utillib:getBaseId(string-join(tokenize($oid,'\.')[position() lt last()], '.'))
        )
    )
};

(:~ get a HL7 FHIR URI for an OID, e.g. "http://snomed.info/sct" for 2.16.840.1.113883.6.96
    - First check the OID Registry Lookup file
    - Then check any DECOR defined ids in repositories, or specific to a project
    - If no URI could be found, but OID was provided return urn:oid:"input"
    - If OID was empty, return empty
    
    params:
    @param $oid - optional. The OID to get the FHIR URI for
    @param $flexibility - optional. the flexibility of the object to get it from, if applicable. Latest if missing
    @param $decorOrPrefix - optional. The prefix of the project or element(decor). Falls back to 'all' projects marked as repository 
    @param $fhirVersion - optional. The version of FHIR to retrieve the canonical for. Use any value from $setlib:arrKeyFHIRVersions, 
            or leave empty for the most current value. FHIR has changed the URIs a lot in various versions, hence the hassle
:)
declare function utillib:getCanonicalUriForOID($resourceType as xs:string, $object as element(), $decorOrPrefix as item()?, $fhirVersion as xs:string?) as xs:string* {
    if ($object[@canonicalUri]) then $object/@canonicalUri else
        switch (local-name($object))
        case 'include' return utillib:getCanonicalUriForOID($resourceType, $object/@ref, $object/@flexibility, $decorOrPrefix, $fhirVersion)
        case 'element' return utillib:getCanonicalUriForOID($resourceType, $object/@contains, $object/@flexibility, $decorOrPrefix, $fhirVersion)
        case 'relationship' return utillib:getCanonicalUriForOID($resourceType, $object/(@ref | @template), $object/@flexibility, $decorOrPrefix, $fhirVersion)
        case 'vocabulary' return utillib:getCanonicalUriForOID($resourceType, $object/@valueSet, $object/@flexibility, $decorOrPrefix, $fhirVersion)
        default return utillib:getCanonicalUriForOID($resourceType, $object/(@id, @ref)[1], $object/(@effectiveDate, @flexibility)[1], $decorOrPrefix, $fhirVersion)
};
declare function utillib:getCanonicalUriForOID($resourceType as xs:string, $oid as xs:string?, $flexibility as xs:string?, $decorOrPrefix as item()?, $fhirVersion as xs:string?) as xs:string* {
let $isoid          := utillib:isOid($oid)
let $return         :=
    if ($isoid) then (
        try {
            let $fhirKey     := setlib:strKeyCanonicalUriFhirPrefd($fhirVersion)
            
            (: oid registry :)
            let $oids        := $setlib:colOidsData//oid[@oid = $oid]/property[@type = $fhirKey]
            let $oids        := if ($oids) then $oids else $setlib:colOidsData//oid[@oid = $oid]/property[@type = $setlib:strKeyCanonicalUriPrefd]
            
            (: project :)
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//scenarios/actors/actor[@id = $oid]
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//codeSystem[@id = $oid]
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//valueSet[@id = $oid]
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//dataset[@id = $oid]
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//transaction[@id = $oid]
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//template[@id = $oid]
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//concept[@id = $oid]
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//questionnaire[@id = $oid]
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//conceptMap[@id = $oid]
            
            (: externally installed browsableCodeSystem :)
            let $oids        := if ($oids) then $oids else collection($setlib:strCodesystemStableData || '/external')/browsableCodeSystem[@oid = $oid][@url]
            
            let $oids        := 
                if ($oids) then $oids else (
                    let $ids    := $setlib:colDecorData//id[@root = $oid]/property[@name = $fhirKey]
                    let $ids   := if ($ids) then $oids else $setlib:colDecorData//id[@root = $oid]/property[@name = $setlib:strKeyCanonicalUriPrefd]
                    return  
                        if (empty($decorOrPrefix)) then
                            $ids[ancestor::decor/@repository = 'true']
                        else
                        if ($decorOrPrefix instance of element(decor)) then 
                            $ids[ancestor::decor/@repository = 'true'] | $ids[ancestor::decor/project/@prefix = $decorOrPrefix/project/@prefix]
                        else (
                            $ids[ancestor::decor/@repository = 'true'] | $ids[ancestor::decor/project/@prefix = $decorOrPrefix]
                        )
                )
            let $resourceType :=
                switch (local-name($oids[1]))
                case 'actor' return 'ActorDefinition'
                case 'codeSystem' return 'CodeSystem'
                case 'questionnaire' return 'Questionnaire'
                case 'template' return 'StructureDefinition'
                case 'valueSet' return 'ValueSet'
                default return $resourceType
            return
                distinct-values(
                    if ($oids[@oid][@url]) then
                        $oids/@url
                    else
                    if ($oids[@id]) then 
                        (: project related artifacts :)
                        if ($oids[@effectiveDate]) then
                            if ($flexibility castable as xs:dateTime) then
                                utillib:getCanonicalUri($resourceType, $oids[@effectiveDate = $flexibility])
                            else
                                utillib:getCanonicalUri($resourceType, $oids[@effectiveDate = max($oids/xs:dateTime(@effectiveDate))])
                        else (
                            utillib:getCanonicalUri($resourceType, $oids)
                        )
                    else 
                    if ($oids[@name]) then
                    (: project related ids :)
                        $oids
                    else (
                    (: oid registry :)
                        $oids/@value
                    )
                )
        }
        catch * {()}
    )
    else ()
return 
    if ($isoid) then
        ($return[not(. = '')], 'urn:oid:' || $oid)[1] 
    else ()
};

(:~ Get canonicalUri from object if present or construct from id and effectiveDate :) 
declare function utillib:getCanonicalUri($resourceType as xs:string, $object as element()) as xs:string {
    if ($object[@canonicalUri]) then $object/@canonicalUri else
    if ($object[self::dataset][@transactionId]) then
        utillib:getCanonicalUri($resourceType, $object/@transactionId, $object/@transactionEffectiveDate)
    else (
        utillib:getCanonicalUri($resourceType, $object/@id, $object/@effectiveDate)
    )
};
(:~ Construct canonicalUri from server registered FHIR Canonical Base, the type and [id]--[effectiveDate as yyyymmddhhmmss] :)
declare function utillib:getCanonicalUri($resourceType as xs:string, $objectId as xs:string, $objectEffectiveDate as xs:string?) as xs:string {
    (: AD30-1399 Real world trouble from (re)generated canonicals :)
    if ($resourceType = 'CodeSystem') then
        'urn:oid:' || $objectId
    else (
        $utillib:strFhirCanonicalBaseURL || $resourceType || '/' || string-join(($objectId, replace($objectEffectiveDate, '\D', '')[not(. = '')]), '--')
    )
};

(:~ get an OID for a HL7 FHIR URI, e.g. 2.16.840.1.113883.6.96 for "http://snomed.info/sct"
    - First check the OID Registry Lookup file
    - Then check any DECOR defined ids in repositories, or specific to a project
    - If no URI could be found, but OID was provided return urn:oid:"input"
    - If OID was empty, return empty
    
    params:
    @param $uri - optional. The FHIR URI to get the OID for
    @param $flexibility - optional. the flexibility of the object to get it from, if applicable. Latest if missing
    @param $decorOrPrefix - optional. The prefix of the project or element(decor). Falls back to 'all' projects marked as repository
    @param $fhirVersion - optional. The version of FHIR to retrieve the oid for. Use any value from $setlib:arrKeyFHIRVersions, 
            or leave empty for the most current value. FHIR has changed the URIs a lot in various versions, hence the hassle
:)
declare function utillib:getOIDForCanonicalUri($uri as xs:string?, $flexibility as xs:string?, $decorOrPrefix as item()?, $fhirVersion as xs:string?) as xs:string* {
let $return         :=
    if (string-length($uri)=0) then () else (
        try {
            let $fhirKey     := setlib:strKeyCanonicalUriFhirPrefd($fhirVersion)
            
            (: oid registry :)
            let $oids        := $setlib:colOidsData//property[@type = $fhirKey][@value = $uri]
            let $oids        := if ($oids) then $oids else $setlib:colOidsData//property[@type = $setlib:strKeyCanonicalUriPrefd][@value = $uri]
            
            (: project :)
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//codeSystem[@id][@canonicalUri= $uri]
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//valueSet[@id][@canonicalUri= $uri]
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//dataset[@id][@canonicalUri= $uri]
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//transaction[@id][@canonicalUri= $uri]
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//template[@id][@canonicalUri= $uri]
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//concept[@id][@canonicalUri= $uri]
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//questionnaire[@id][@canonicalUri= $uri]
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//conceptMap[@id][@canonicalUri= $uri]
            let $oids        := if ($oids) then $oids else $setlib:colDecorData//actor[@id][@canonicalUri= $uri]
            let $oids        := 
                if ($oids) then $oids else (
                    let $ids    := $setlib:colDecorData//property[@name = $fhirKey][. = $uri]
                    let $ids    := if ($ids) then $ids else $setlib:colDecorData//property[@name = $setlib:strKeyCanonicalUriPrefd][. = $uri]
                    return  
                        if (empty($decorOrPrefix)) then
                            $ids[ancestor::decor/@repository = 'true']
                        else
                        if ($decorOrPrefix instance of element(decor)) then 
                            $ids[ancestor::decor/@repository = 'true'] | $ids[ancestor::decor/project/@prefix = $decorOrPrefix/project/@prefix]
                        else (
                            $ids[ancestor::decor/@repository = 'true'] | $ids[ancestor::decor/project/@prefix = $decorOrPrefix]
                        )
                )
            
            return
                distinct-values(
                    if ($oids[@id]) then 
                    (: project related artifacts :)
                        if ($oids[@effectiveDate]) then 
                            if ($flexibility castable as xs:dateTime) then
                                $oids[@effectiveDate = $flexibility]/@id
                            else
                                $oids[@effectiveDate = max($oids/xs:dateTime(@effectiveDate))]/@id
                        else $oids/@id
                    else 
                    if ($oids[@name]) then
                    (: project related ids :)
                        $oids/ancestor::id[1]/@root
                    else (
                    (: oid registry :)
                        $oids/ancestor::oid[1]/@oid
                    )
                )
        }
        catch * {()}
    )
return $return[1]
};

(:~ set/update/delete a HL7 FHIR URI for an OID, e.g. "http://snomed.info/sct" for 2.16.840.1.113883.6.96
    - First check if the OID has been registered in the project, 
        - if it hasn't, get the name for the OID as preferred displayName and use project/@defaultLanguage
        - if it has, add or overwrite the preferred FHIR URI

@param $oid - required. The OID to set the FHIR URI for
@param $uri - optional. The FHIR URI to connect the OID to. Connection property be removed if uri is empty
@param $decorOrPrefix - optional. The prefix of the project or element(decor). Falls back to 'all' projects marked as repository
@param $fhirVersion - optional. The version of FHIR to connect the canonical for. Use any value from $setlib:arrKeyFHIRVersions, 
        or leave empty for the most current value. FHIR has changed the URIs a lot in various versions, hence the hassle
@return xs:boolean true() if the URI was set/updated/deleted or false() if not
:)
declare function utillib:setCanonicalUriForOID($oid as xs:string, $uri as xs:anyURI?, $decorOrPrefix as item(), $fhirVersion as xs:string?) as xs:boolean {
let $decor          := utillib:getDecor($decorOrPrefix)
let $fhirKey        := setlib:strKeyCanonicalUriFhirPrefd($fhirVersion)
let $return         :=
    if (string-length($oid) = 0 or not($decor)) then ( false() ) else (
        let $language       := $decor/project/@defaultLanguage
        let $displayName    := utillib:getNameForOID($oid, $language, $decor)
        
        let $id             := $decor//id[@root = $oid]
        let $newproperty    := <property name="{$fhirKey}">{$uri}</property>
        let $newid          :=
            <id root="{$oid}">
                <designation language="{$language}" type="preferred" displayName="{$displayName}">{$displayName}</designation>
                {$newproperty}
            </id>
            
        let $updateDelete   :=
            if (string-length($uri) = 0) then
                update delete $id/property[@name = $fhirKey]
            else
            if ($id[property[@name = $setlib:strKeyCanonicalUriPrefd]]) then
                update replace $id/property[@name = $fhirKey] with $newproperty
            else
            if ($id) then
                update insert $newproperty into $id
            else (
                update insert $newid following ($decor/ids/baseId | $decor/ids/defaultBaseId)[last()]
            )
        return
            true()
    )
return $return
};

declare function utillib:addJsonArrayToElements($nodes as node()*) {
    for $node in $nodes
    return
        typeswitch ($node)
        case document-node() return for $child in $node/node() return utillib:addJsonArrayToElements($child)
        case element() return (
            (: oid registry contains HL7 DTr2 datatypes with a language that we don't need/want any extras on, distinguishable by @value :)
            let $node       := 
                if ($node[@language][not(@value | *:data | self::compiled | self::compile-request | self::codeSystem | self::questionnaire | self::questionnaireresponse)][*] | $node[self::example | self::report[@test] | self::assert] | $node[self::property][not(hint | attribute | ancestor::codedConcept)] | $node[self::items][@is = ('example', 'assert', 'report')])
                then utillib:serializeNode($node) 
                else $node
            
            let $ns         := namespace-uri-from-QName(fn:resolve-QName(name($node), $node))
            return
                element {QName(string($ns), name($node))} {
                    (: https://github.com/eXist-db/exist/issues/4008 :)
                    if ($node[@json:*]) then () else 
                    if (empty($node/node() | $node/@*)) then () else attribute json:array {'true'}, 
                    $node/@*, 
                    for $child in $node/node() return utillib:addJsonArrayToElements($child)
                }
        )
        case text() return if (normalize-space($node) = '') then () else $node
        default return $node
};

declare function utillib:addJsonArrayToElements($nodes as node()*, $format as xs:string) {
    if ($format = 'json') then utillib:addJsonArrayToElements($nodes) else $nodes
};

(:~ Returns appropriate copyright texts based on $usedCodeSystems <copyright language="en-US">Licensing note: .......</copyright> :)
declare function utillib:handleCodeSystemCopyrights($copyrightsource as element()*, $usedCodeSystems as item()*) as element()* {

    let $extracopyrights :=
        <extracopyright oid="2.16.840.1.113883.6.96" urn="http://snomed.info/sct">This artefact includes content from SNOMED Clinical Terms® (SNOMED CT®) which is copyright of the International Health Terminology Standards Development Organisation (IHTSDO). Implementers of these artefacts must have the appropriate SNOMED CT Affiliate license - for more information contact http://www.snomed.org/snomed-ct/getsnomed-ct or info@snomed.org.</extracopyright>
        
    let $extra :=
        for $t in $extracopyrights
        return
            (: if codesystem is used :) 
            if ($t/@oid = $usedCodeSystems)
            then (
                (: if text is not yet in the copyright texts :)
                if ($copyrightsource[@language = 'en-US'][empty(@inherited)]) then 
                    <copyright language="en-US">{$copyrightsource[@language='en-US']/(node() except *:div[@data-source='inherited'])}<div data-source="inherited" style="border-top: 1px solid black">{$t/text()}</div></copyright>
                else (
                    <copyright language="en-US" inherited="true">{$t/text()}</copyright>
                )
            )
            else ()
    
    return
        if (empty($extra)) then $copyrightsource else ($copyrightsource[not(@language='en-US')], $extra)
};


(:~ Issue messages to the scheduler log :)
declare function utillib:log-scheduler-event($level as xs:string, $threadId as xs:string, $event as xs:string, $message as item()*) {
    let $log-collection     := $setlib:strDecorScheduledTasks
    let $log                := "scheduled-log.xml"
    let $log-uri            := concat($log-collection, "/", $log)
    
    (: create the log file if it does not exist :)
    let $create-doc         := 
        if (doc-available($log-uri)) then () else (
            xmldb:store($log-collection, $log, <scheduler-log/>)
        )
    (: log the trigger details to the log file :)
    let $insert             :=
        update insert <log timestamp="{current-dateTime()}" thread="{$threadId}" event="{$event}">{$message}</log> into doc($log-uri)/scheduler-log
    let $logevent           :=
        util:log($level, current-dateTime() || ' ' || $threadId || ' ' || $event || ' ' || string-join(data($message), ' '))
    return
        ()
};

(: **** LUCENE SEARCHES **** :)
(:~ Returns lucene config xml for a sequence of strings. The search will find yield results that match all terms+trailing wildcard in the sequence
:   Example output:
:   <query>
:       <bool>
:           <wildcard occur="must">term1*</wildcard>
:           <wildcard occur="must">term2*</wildcard>
:       </bool>
:   </query>
:
:   @param $searchTerms required sequence of terms to look for
:   @return lucene config
:   @since 2014-06-06
:)
declare function utillib:getSimpleLuceneQuery($searchTerms as xs:string+) as element(query) {
    utillib:getSimpleLuceneQuery($searchTerms, 'wildcard')
};

(:~
:   http://exist-db.org/exist/apps/doc/lucene.xml?q=lucene&field=all&id=D2.2.4.28#D2.2.4.28
:)
declare function utillib:getSimpleLuceneQuery($searchTerms as xs:string+, $searchType as xs:string) as element(query) {
    <query>
        <bool>
        {
            for $term in $searchTerms
            let $term := tokenize($term, '[^A-Za-zÀ-ÿ_\d]')
            return
                for $subterm in $term[not(. = '')]
                return
                    if ($searchType='fuzzy') then
                        <fuzzy occur="must">{concat($subterm,'~')}</fuzzy>
                    
                    else if ($searchType='fuzzy-not') then
                        <fuzzy occur="not">{concat($subterm,'~')}</fuzzy>
                        
                    else if ($searchType='regex') then
                        <regex occur="must">{$subterm}</regex>
                        
                    else if ($searchType='regex-not') then
                        <regex occur="not">{$subterm}</regex>
                        
                    else if ($searchType='phrase') then
                        <phrase occur="must">{$subterm}</phrase>
                        
                    else if ($searchType='phrase-not') then
                        <phrase occur="not">{$subterm}</phrase>
                        
                    else if ($searchType='term') then
                        <term occur="must">{$subterm}</term>
                        
                    else if ($searchType='term-not') then
                        <term occur="not">{$subterm}</term>
                        
                    else if ($searchType='wildcard') then
                        <wildcard occur="must">{replace($subterm, '([&amp;\|!\(\){}\[\]^"~*\?:\\/+-])', '\\$1') || '*'}</wildcard>
                        
                    else if ($searchType='wildcard-not') then
                        <wildcard occur="not">{replace($subterm, '([&amp;\|!\(\){}\[\]^"~*\?:\\/+-])', '\\$1') || '*'}</wildcard>
                        
                    else ()
        }
        </bool>
    </query>
};

(:~
:   Returns lucene options xml that instruct filter-rewrite=yes
:)
declare function utillib:getSimpleLuceneOptions() as element() {
    <options>
        <filter-rewrite>yes</filter-rewrite>
    </options>
};

(:~ After a call to load-xquery-module(), this function can be called on its result to retrieve a function in a way that resembles the standard function-lookup() function. The difference is the module (a map) should be passed as the first parameter.

@param $module The module map, e.g. as obtained by means of load-xquery-module()
@param $qname  The xs:QName representing the function, as in the standard function fn:function-lookup()
@param $arity  The number of parameters of the function given by $qname.
@return The function, or an empty sequence if not found.
@since 2021-05-31
:)
declare function utillib:function-lookup($module as map(*), $qname as xs:QName, $arity as xs:nonNegativeInteger) as function(*)? {
    $module?functions?($qname)?($arity)
};

declare function utillib:inheritPublishingAuthority($object as element()?) as element(publishingAuthority)? {
(: AD30-1632 populating publishing authority using a cascade from object-ancestor-or-self::/dataset/project :) 
    let $object2inherit                         :=
        if (not(lower-case(local-name($object)) = 'questionnaire')) then $object else if ($object[relationship]/relationship/@type = 'DRIV') then utillib:getTransaction($object/relationship/@ref, $object/relationship/@flexibility) else ()

    let $publishingAuthority            :=
        if ($object2inherit) then (
            (: inherit within nested element :)
            let $inheritedFrom          := $object2inherit/ancestor-or-self::*[publishingAuthority][1]
            let $publishingAuthority    := $inheritedFrom/publishingAuthority
                
            (: inherit from dataset :)
            return    
            if ($publishingAuthority) then (
                <publishingAuthority name="{$publishingAuthority/@name}" inherited="{lower-case(local-name($inheritedFrom))}">
                   {$publishingAuthority/*}
                </publishingAuthority>
                )
                else if ($object2inherit/representingTemplate/@sourceDataset) then (
                    let $publishingAuthority    := utillib:getDataset($object2inherit/representingTemplate/@sourceDataset, $object2inherit/representingTemplate/@sourceDatasetFlexibility)/publishingAuthority
                    return
                    if ($publishingAuthority) then
                        <publishingAuthority name="{$publishingAuthority/@name}" inherited="dataset">
                           {$publishingAuthority/*}
                        </publishingAuthority>
                    else ()
                )
            else ()
        )
        else ()
    
    (: inherit from project :)
    return
        if (empty($publishingAuthority)) then utillib:inheritPublishingAuthorityFromProject($object/ancestor::decor) else ($publishingAuthority)
};

declare function utillib:inheritPublishingAuthorityFromProject($decor as element(decor)) as element(publishingAuthority)? {
            
    let $copyright          := $decor/project/copyright[empty(@type)]
    let $copyright          := if ($copyright) then $copyright else $decor/project/copyright[@type = 'author']
    
    for $c in $copyright[1]
    return
        <publishingAuthority name="{$c/@by}" inherited="project">
        {
            (: Currently there is no @id, but if it ever would be there ...:)
            $c/@id,
            $c/addrLine
        }
        </publishingAuthority>
};

(: AD30-1632 populating copyright using a cascade from object-ancestor::dataset :) 
declare function utillib:inheritCopyright($object as element()) as element(copyright)* {
    if ($object[copyright]) then () else (
        let $theObject        :=
            if ($object[self::questionnaire][relationship[@type = 'DRIV']]) then 
                for $r in $object/relationship[@type = 'DRIV'][1] return utillib:getTransaction($r/@ref, $r/@flexibility)
            else (
                $object
            )
        (: inherit within nested element :)
        let $inheritedFrom    := $theObject/ancestor::*[copyright][1]
        let $inheritedFrom    := 
            if ($inheritedFrom) then $inheritedFrom else
            if ($theObject/representingTemplate/@sourceDataset) then
                utillib:getDataset($theObject/representingTemplate/@sourceDataset, $theObject/representingTemplate/@sourceDatasetFlexibility)
            else ()
         
         
        for $c in $inheritedFrom/copyright
        return
            <copyright>
            {
                $c/(@* except @inherited),
                attribute inherited {lower-case(local-name($inheritedFrom))},
                $c/node()
            }
            </copyright>
        
    )
   
};


(:~ Return a canonicalized string from an item set for testing on equality

@return canonicalized-string as xs:string(
@since 2025-03-07
:)

declare function utillib:canonicalizeString($x as item()*) as xs:string {
  (:lower-case(normalize-spaces(string-join($x//text(), ''))):)
  replace(lower-case(string-join($x//text(), '')), '[\s*]', '')
};

(:~ get an HL7 V2 Mnemonic for an OID, e.g. "SCT" for 2.16.840.1.113883.6.96
    - First check the OID Registry Lookup file
    - Then check any DECOR defined ids in repositories, or specific to a project
    - If no URI could be found, but OID was provided return urn:oid:"input"
    - If OID was empty, return empty
    
    params:
    @param $oid - optional. The OID to get the FHIR URI for
    @param $flexibility - optional. the flexibility of the object to get it from, if applicable. Latest if missing
    @param $projectPrefix - optional. The prefix of the project. Falls back to 'all' projects marked as repository 
:)
declare function utillib:getHL7v2Table0396MnemonicForOID($oid as xs:string?, $flexibility as xs:string?, $projectPrefix as xs:string?) as xs:string* {

    if (utillib:isOid($oid)) then (
        try {
            let $v2Key      := $setlib:strKeyHL7v2Table0396CodePrefd
            
            (: oid registry :)
            let $oids       := util:eval('$setlib:colOidsData//' || $setlib:strKeyHL7v2Table0396CodePrefd || '[ancestor::oid[@oid = $oid]]')
            
            (: project :)
            let $oids       := if ($oids) then $oids else $setlib:colDecorData//codeSystem[@hl7v2table0396][@id = $oid]
            let $oids       := 
                if ($oids) then $oids else (
                    let $ids    := $setlib:colDecorData//id[@root = $oid]/property[@name = $v2Key]
                    return if (empty($projectPrefix)) then $ids[ancestor::decor/@repository = 'true'] else $ids[ancestor::decor/@repository = 'true'] | $ids[ancestor::decor/project/@prefix = $projectPrefix]
                )
            
            return
                distinct-values(
                    if ($oids[@hl7v2table0396]) then 
                        (: project related artifacts :)
                        if ($flexibility castable as xs:dateTime) then $oids[@effectiveDate = $flexibility]/@hl7v2table0396 else $oids[@effectiveDate = max($oids/xs:dateTime(@effectiveDate))]/@hl7v2table0396
                        (: project related ids :)
                        else if ($oids[@name]) then $oids 
                        (: oid registry :)
                        else $oids/@value
                )
        }
        catch * {()}
    )[1]
    else ()
};

declare %private function utillib:buildOidNameMap($oids as xs:string*, $language as xs:string?, $decorOrPrefix as item()*) as map(*)? {
    
    map:merge(
        for $oid in distinct-values($oids)
        let $oidName            := utillib:getNameForOID($oid, $language, $decorOrPrefix)
        return if (string-length($oidName) = 0) then () else map:entry($oid, $oidName)
    )
};

declare %private function utillib:buildOidNameMap($datasetOrTransaction as element(), $dataset as element(dataset)?, $language as xs:string?, $decor as element(decor)?, $fullTreeOrIsDataset as xs:boolean) as map(*)? {
    
    map:merge((
        let $oidName            := utillib:getNameForOID($datasetOrTransaction/@id, $language, $decor)
        return if (string-length($oidName) = 0) then () else map:entry($datasetOrTransaction/@id, $oidName)
        ,
        for $oid in ($dataset//@id | $dataset//@ref)
        group by $oid
        return (
            let $oidName        := 
                if ($datasetOrTransaction[@id = $oid[1]]) then ()  
                else if ($fullTreeOrIsDataset) then utillib:getNameForOID($oid[1], $language, $oid[1]/ancestor::decor)
                else if ($dataset[@id = $oid[1]] or $datasetOrTransaction//concept[@ref = $oid/ancestor-or-self::concept[1]/@id]) then utillib:getNameForOID($oid[1], $language, $oid[1]/ancestor::decor) 
                else ()
            return if (string-length($oidName) = 0) then () else map:entry($oid, $oidName)
        )
    ))
};

(: Generic function for building an element to a string needed to determine if an element is overwritten 
    building is on on attributes and text() 
:)
declare function utillib:buildElementString($elements as element()*) as xs:string*  {
    serialize(utillib:canonicalizeElement($elements))
};

declare function utillib:canonicalizeElement($elements as element()*) as element()*  {
    for $elm in $elements
    return
        element {name($elm)} {
            for $att in $elm/(@* except @json:*) order by name($att) return $att[not(. = '')],
            for $node in $elm/node()
            return
                typeswitch ($node)
                case element() return utillib:canonicalizeElement($node)
                case text() return normalize-space($node)
                default return ( (: skip comments and processing-instructions :) )                
        }
};

(: ==================================== VALUESET FUNCTIONS ================================================:)

(:~ Return zero or more value sets as-is
    @param $id           - required. Identifier of the value set to retrieve
    @param $flexibility  - optional. null gets all versions, yyyy-mm-ddThh:mm:ss gets this specific version, anything that doesn't cast to xs:dateTime gets latest version
    @return Matching value sets
    @since 2023-09-10
:)
declare function utillib:getValueSetById($id as xs:string, $flexibility as xs:string?) as element(valueSet)* {

    if ($flexibility castable as xs:dateTime) then (
        let $decorSets      := $setlib:colDecorData//valueSet[@id = $id][@effectiveDate = $flexibility]
        let $cacheSets      := $setlib:colDecorCache//valueSet[@id = $id][@effectiveDate = $flexibility]
        return ($decorSets, $cacheSets)
    )
    else if ($flexibility) then (
        let $decorSets      := $setlib:colDecorData//valueSet[@id = $id]
        let $cacheSets      := $setlib:colDecorCache//valueSet[@id = $id]
        let $valuesets      := ($decorSets, $cacheSets)
        return $valuesets[@effectiveDate = string(max($valuesets/xs:dateTime(@effectiveDate)))]
    )
    else (
        let $decorSets      := $setlib:colDecorData//valueSet[@id = $id]
        let $cacheSets      := $setlib:colDecorCache//valueSet[@id = $id]
        return ($decorSets, $cacheSets)
    )
};

declare %private function utillib:getValueSetByName($name as xs:string, $flexibility as xs:string?) as element(valueSet)* {

    if ($flexibility castable as xs:dateTime) then (
        let $decorSets      := $setlib:colDecorData//valueSet[@name = $name][@effectiveDate = $flexibility]
        let $cacheSets      := $setlib:colDecorCache//valueSet[@name = $name][@effectiveDate = $flexibility]
        return ($decorSets, $cacheSets)
    )
    else if ($flexibility) then (
        let $decorSets      := $setlib:colDecorData//valueSet[@name = $name]
        let $cacheSets      := $setlib:colDecorCache//valueSet[@name = $name]
        let $valuesets      := ($decorSets, $cacheSets)
        return $valuesets[@effectiveDate = string(max($valuesets/xs:dateTime(@effectiveDate)))]
    )
    else (
        let $decorSets      := $setlib:colDecorData//valueSet[@name = $name]
        let $cacheSets      := $setlib:colDecorCache//valueSet[@name = $name]
        return ($decorSets, $cacheSets)
    )
};

(:~ Return zero or more value sets as-is
    @param $id            - required. Identifier of the value set to retrieve
    @param $flexibility   - optional. null gets all versions, yyyy-mm-ddThh:mm:ss gets this specific version, anything that doesn't cast to xs:dateTime gets latest version
    @param $decorOrPrefix - required. determines search scope. pfx- limits scope to this project only
    @param $decorRelease  - optional. if empty defaults to current version. if valued then the value set will come explicitly from that archived project version which is expected to be a compiled version
    @param $decorLanguage - optional. Language compilation. Defaults to project/@defaultLanguage.
    @return Matching value sets
    @since 2023-09-10
:)
declare function utillib:getValueSetById($id as xs:string, $flexibility as xs:string?, $decorOrPrefix as item(), $decorRelease as xs:string?, $decorLanguage as xs:string?) as element(valueSet)* {

    let $decor              := utillib:getDecor($decorOrPrefix, $decorRelease, $decorLanguage)
    let $decors             := if (empty($decorRelease)) then utillib:getBuildingBlockRepositories($decor, (), $utillib:strDecorServicesURL) else $decor
    
    return
        if ($flexibility castable as xs:dateTime) then $decors//terminology/valueSet[@id = $id][@effectiveDate = $flexibility]
        else if ($flexibility) then (
            let $valuesets  := $decors//terminology/valueSet[@id = $id]
            return $valuesets[@effectiveDate = string(max($valuesets/xs:dateTime(@effectiveDate)))]
        )
        else $decors//terminology/valueSet[@id = $id]
};

declare %private function utillib:getValueSetByName($name as xs:string, $flexibility as xs:string?, $decorOrPrefix as item(), $decorRelease as xs:string?, $decorLanguage as xs:string?) as element(valueSet)* {
    
    let $decor              := utillib:getDecor($decorOrPrefix, $decorRelease, $decorLanguage)
    let $decors             := if (empty($decorRelease)) then utillib:getBuildingBlockRepositories($decor, (), $utillib:strDecorServicesURL) else $decor
    
    return
        if ($flexibility castable as xs:dateTime) then $decors//valueSet[@name = $name][@effectiveDate = $flexibility]
        else if ($flexibility) then (
            let $valuesets := $decors//valueSet[@name = $name]
            return $valuesets[@effectiveDate = string(max($valuesets/xs:dateTime(@effectiveDate)))]
        )
        else $decors//valueSet[@name = $name]
};

declare function utillib:getValueSetByRef($ref as xs:string, $flexibility as xs:string?, $decorOrPrefix as item(), $decorRelease as xs:string?, $decorLanguage as xs:string?) as element(valueSet)* {

    if (utillib:isOid($ref)) 
        then utillib:getValueSetById($ref, $flexibility, $decorOrPrefix, $decorRelease, $decorLanguage)
        else utillib:getValueSetByName($ref, $flexibility, $decorOrPrefix, $decorRelease, $decorLanguage) 
};

declare function utillib:getValueSetByRef($ref as xs:string, $flexibility as xs:string?) as element(valueSet)* {
    if (utillib:isOid($ref)) 
        then utillib:getValueSetById($ref, $flexibility)
        else utillib:getValueSetByName($ref, $flexibility)
};

(:~ Returns an enhanced valueSet for a conceptList
    Input:  collection (take care to send more than project if conceptList/@ref points outside project)
            conceptList (from a dataset/concept/valueDomain)
            language, used to filter names, may be '' for no filtering
    Output: 
        valueSet with attributes from valueSet:
            <valueSet id="2.16.840.1.113883.2.4.3.46.99.3.11.5" effectiveDate="2012-07-25T15:22:56" name="tfw-meting-door" displayName="tfw-meting-door" statusCode="draft">
        conceptList with id from concept:
                <conceptList id="2.16.840.1.113883.2.4.3.46.99.3.2.55.0">
        all concepts from valueSet, 
        if a terminologyAssociation for concept exists, name from dataset, filtered by language if $language is not ''
                    <concept localId="1" code="P" codeSystem="2.16.840.1.113883.2.4.3.46.99.50" displayName="displayName-from-valueset" level="0" type="L">
                        <name language="nl-NL">Name from dataset conceptList's concept</name>
                    </concept>
        if no terminologyAssociation for concept exists, <name> is taken from @displayName in valueSet
                    <exception localId="6" code="OTH" codeSystem="2.16.840.1.113883.5.1008" displayName="Anders" level="0" type="L">
                        <name>Anders</name>
                    </exception>
                </conceptList>
            </valueSet>
        if no terminologyAssociation or additionalAssociation for valueSet exists, returns empty valueSet/conceptList:
            <valueSet><conceptList id="2.16.840.1.113883.2.4.3.46.99.3.2.55.0"/></valueSet>
        localId is a unique number within this particular conceptList (since code without codeSystem may not be unique) for use in code generators
        localId is only guaranteed to be unique within a single call, may change after dataset changes
        
    @author Marc de Graauw, Alexander Henket 
    @since 2013
:)
declare %private function utillib:getEnhancedValueSet($decor as element(decor), $conceptList as element(), $language as xs:string) as element()* {
    let $concept                := $conceptList/ancestor::concept[1]
    let $assocs                 := utillib:getConceptAssociations($concept, $concept, false(), 'normal', true(), $language)
    return utillib:getEnhancedValueSet($decor, $conceptList, $assocs, $language)
};
declare %private function utillib:getEnhancedValueSet($decor as element(decor), $conceptList as element(), $conceptAssociations as element()*, $language as xs:string) as element()* {
    
    let $prefix                 := $decor/project/@prefix
    let $language               := ($decor/@language[not(. = ('*', ''))], $decor/project/@defaultLanguage)[1]
    let $conceptList            := utillib:getOriginalConceptList($conceptList)
    let $conceptListAssociations:= ($conceptAssociations/terminologyAssociation[@conceptId=$conceptList/@id][@valueSet][empty(@expirationDate)] | 
                                    $conceptAssociations/additionalAssociation[@conceptId=$conceptList/@id][@valueSet][empty(@expirationDate)])
    let $conceptAssociations    := $conceptAssociations/terminologyAssociation[@conceptId=$conceptList/concept/@id][empty(@expirationDate)]
    
    return
        if ($conceptListAssociations) then (
            for $association in $conceptListAssociations
            let $flexibility    := if ($association/@flexibility) then $association/@flexibility else 'dynamic'
            let $valueSet       :=
                if ($association[string-length(@valueSet)=0]) then
                    error(xs:QName('error:NotEnoughArguments'),concat('Terminology association for concept ',$association/@conceptId,' is missing a valueSet.'))
                else (
                    let $vsa    := utillib:getValueSetById($association/@valueSet, $flexibility, $prefix, $decor/@versionDate, $language)
                    let $vsb    := utillib:getValueSetById($association/@valueSet, $flexibility)
                    let $vs     :=  ($vsa,$vsb)[1]                    
                    let $check  := if (empty($vs)) then error(xs:QName('error:NotEnoughArguments'),concat('Terminology association value set ',$association/@valueSet,' is missing.')) else ()
                    return utillib:getValueSetExtracted($vs, $prefix, $decor/@versionDate, $language, true())
                )
            return (
                <valueSet>
                {
                    $valueSet[1]/(@* except (@strength)),
                    $association/@strength[not(.='')],
                    (:skip empty @strength attributes:)
                    for $node in $association
                    return element {name($node)} {$node/@*[not(. = '')], $node/node()}
                    ,
                    for $node in $valueSet[1]/(* except conceptList)
                    return
                        if (name($node) = 'desc') then utillib:parseNode($node) 
                        else if (name($node) = 'revisionHistory') then
                            <revisionHistory>
                            {
                                $node/@*,
                                $node/desc
                            }
                            </revisionHistory>
                        else $node
                    ,
                    <conceptList id="{$conceptList/@id}">
                    {
                        for $concept at $pos in $valueSet[1]/conceptList/*
                        (: rewrite concept with NullFlavor to exception. NullFlavor never is a concept :)
                        let $conceptName            := 
                            if ($concept[self::concept][@codeSystem = '2.16.840.1.113883.5.1008']) then 'exception' else (name($concept))
                        let $conceptAssociation     := $conceptAssociations[@code = $concept/@code][@codeSystem = $concept/@codeSystem]
                        let $conceptListConcept     := if ($conceptAssociation) then $conceptList/concept[@id = $conceptAssociation/@conceptId] else ()
                        let $conceptDesignations    := 
                            if ($language = '*') then $concept/designation else (
                                (: SNOMED CT does not do full lang-COUNTRY, just lang :)
                                $concept/designation[@language = $language] | $concept/designation[@language = substring-before($language, '-')]
                            )
                        return element {$conceptName}
                            {
                                attribute localId {$pos},
                                $concept/(@* except (@localId|@exception|@equivalence)),
                                (: rewrite/add @exception of includes for the HL7 ValueSet for 
                                NullFlavor to exception="true". NullFlavor never is a concept :)
                                if ($concept[self::include][@ref = '2.16.840.1.113883.1.11.10609'][not(@exception = 'true')]) then
                                    attribute exception {'true'}
                                else ($concept/@exception)
                                ,
                                $conceptAssociation[1]/@equivalence[not(.='')]
                                ,
                                if ($language = '*') then (
                                    $conceptListConcept/name,
                                    for $lang in $conceptList/parent::concept/@language
                                    return
                                        if ($conceptListConcept/name[@language = $lang]) then () else
                                        if ($conceptDesignations[@type = 'fsn']) then
                                            <name language="{$lang}">{data($conceptDesignations[@language = ($lang, substring-before($lang, '-'))][@type = 'fsn'][1]/@displayName)}</name>
                                        else
                                        if ($conceptDesignations[@type = 'preferred']) then
                                            <name language="{$lang}">{data($conceptDesignations[@language = ($lang, substring-before($lang, '-'))][@type = 'preferred'][1]/@displayName)}</name>
                                        else (
                                            <name language="{$lang}">{data($concept/(@displayName, @codeSystemName)[1])}</name>
                                        )
                                    ,
                                    for $synonym in $conceptListConcept/synonym
                                    return
                                        <designation language="{$synonym/@language}" type="synonym" displayName="{data($synonym)}"/>
                                    ,
                                    $conceptDesignations
                                )
                                else if ($conceptListConcept) then (
                                    if ($conceptListConcept/name[@language = $language]) then 
                                        $conceptListConcept/name[@language = $language]
                                    else
                                    if ($conceptDesignations[@type = 'fsn']) then
                                        <name language="{$language}">{data($conceptDesignations[@type = 'fsn'][1]/@displayName)}</name>
                                    else
                                    if ($conceptDesignations[@type = 'preferred']) then
                                        <name language="{$language}">{data($conceptDesignations[@type = 'preferred'][1]/@displayName)}</name>
                                    else (
                                        <name language="{$language}">{data($concept/(@displayName, @codeSystemName)[1])}</name>
                                    )
                                    ,
                                    for $synonym in $conceptListConcept/synonym[@language = $language]
                                    return
                                        <designation language="{$language}" type="synonym" displayName="{data($synonym)}"/>
                                    ,
                                    $conceptDesignations
                                )
                                else (
                                    if ($conceptDesignations[@type = 'fsn']) then
                                        <name language="{$language}">{data($conceptDesignations[@type = 'fsn'][1]/@displayName)}</name>
                                    else
                                    if ($conceptDesignations[@type = 'preferred']) then
                                        <name language="{$language}">{data($conceptDesignations[@type = 'preferred'][1]/@displayName)}</name>
                                    else (
                                        <name language="{$language}">{data($concept/(@displayName, @codeSystemName)[1])}</name>
                                    )
                                    ,
                                    $conceptDesignations
                                )
                                ,
                                if ($language = '*') then (
                                    for $node in $concept/desc
                                    return if (name($node)) then utillib:parseNode($node) else *
                                ) else (
                                    for $node in $concept/desc[@language = $language]
                                    return if (name($node)) then utillib:parseNode($node) else *
                                )
                            }
                    }
                    </conceptList>
                }
                </valueSet>
            )
        )
        else ()
};

(:~ Extract a valueSet with @id by recursively resolving all includes. Use utillib:getValueSetExtract to resolve a valueSet/@ref first. 
    <valueSet all-attributes of the input>
      <desc all />
      <sourceCodeSystem id="any-concept-or-exception-codesystem-in-valueSet" identifierName="codeSystemName" canonicalUri="xs:anyURI" canonicalUriDSTU2="xs:anyURI" canonicalUriSTU3="xs:anyURI" canonicalUriR4="xs:anyURI" />
      <completeCodeSystem all-attributes of the input>
      <conceptList>
        <concept all-attributes-and-desc-elements />
        <exception all-attributes-and-desc-elements exceptions-contain-no-duplicates />
      </conceptList>
    </valueSet>
                                
    @param $valueSet     - required. The valueSet element with content to expand
    @param $prefix       - required. The origin of valueSet. pfx- limits scope this project only
    @param $version      - optional. if empty defaults to current version. if valued then the valueset will come explicitly from that archived project version which is expected to be a compiled version
    @return The (un)expanded valueSet
    @since 2024-05-02
:)

declare function utillib:getValueSetExtracted($valueSet as element(), $projectPrefixOrId as xs:string, $projectVersion as xs:string?, $projectLanguage as xs:string?, $expand as xs:boolean?) as element(valueSet) {
    
    let $decor                  := utillib:getDecor($projectPrefixOrId, $projectVersion, $projectLanguage)[1]
    let $projectPrefix          := ($decor/project/@prefix, $valueSet/ancestor::decor/project/@prefix)[1]
    let $language               := if (empty($projectLanguage)) then ($decor/@language, $decor/project/@defaultLanguage)[1] else $projectLanguage
    let $language               := if (empty($language)) then ($valueSet/../@defaultLanguage, utillib:getServerLanguage()) else $language
    let $rawValueSet            := utillib:getRawValueSet($valueSet, <include ref="{$valueSet/(@id|@ref)}" flexibility="{$valueSet/@effectiveDate}"/>, $language, true())
    let $orgPrefix              := if ($valueSet/../@ident) then $valueSet/../@ident else $projectPrefix

    let $codesystemmap   :=
        map:merge(
            for $sourceCodeSystem in $rawValueSet/completeCodeSystem[empty(filter)] | $rawValueSet/conceptList/include[@codeSystem][empty(@op | @code | @ref | filter)]
            let $csid           := $sourceCodeSystem/@codeSystem
            let $csed           := if ($sourceCodeSystem[@flexibility castable as xs:dateTime]) then $sourceCodeSystem/@flexibility else 'dynamic'
            let $csided         := $csid || $csed
            group by $csided
            return (
                let $codeSystemContents := utillib:getCodeSystemById($csid[1], $csed[1], $orgPrefix, $projectVersion)[@id][1]
                return if ($codeSystemContents) then map:entry($csided, $codeSystemContents) else ()
            )
        )
     
    let $completeCodeSystems   := $rawValueSet//completeCodeSystem | $rawValueSet/conceptList/include[@codeSystem][empty(@op | @code | @ref | filter | @exception[. = 'true'])]
     
    (: when a value set is pulled from a compiled project version, the sourceCodeSystem should already be present :)
    let $sourceCodeSystems        :=
        if ($rawValueSet/sourceCodeSystem) then $rawValueSet/sourceCodeSystem else 
            utillib:createSourceCodeSystems($rawValueSet, $completeCodeSystems, ($valueSet/ancestor::decor/project/@prefix, $projectPrefix)[1], ($language, $valueSet/ancestor::decor/project/@defaultLanguage)[1])
     
     let $conceptList           := 
        if ($rawValueSet/conceptList[include | exclude | duplicate] or count(map:keys($codesystemmap)) gt 0) then 
            if ($expand) then utillib:getValueSetConceptList($rawValueSet, $completeCodeSystems, $codesystemmap, $sourceCodeSystems, $language) else $rawValueSet/conceptList
        else $rawValueSet/conceptList
     
     return
        <valueSet>
        {
            $rawValueSet/(@* except (@url|@ident|@referencedFrom)),
            $rawValueSet/desc,
            $sourceCodeSystems,     
            $rawValueSet/publishingAuthority,
            $rawValueSet/endorsingAuthority,
            $rawValueSet/revisionHistory,
            $rawValueSet/purpose,
            $rawValueSet/copyright,
            if ($conceptList) then (
                <conceptList>
                {
                    for $concept in $conceptList/*
                    (: rewrite concept with NullFlavor to exception. NullFlavor never is a concept :)
                    let $cname  := if ($concept[self::concept][@codeSystem = '2.16.840.1.113883.5.1008']) then 'exception' else (name($concept))
                    return
                        element {$cname} {
                            $concept/(@* except @exception),
                            (: rewrite/add @exception of includes for the HL7 ValueSet for NullFlavor to exception="true". NullFlavor never is a concept :)
                            if ($concept[self::include][@ref = '2.16.840.1.113883.1.11.10609'][not(@exception = 'true')]) then attribute exception {'true'} else ($concept/@exception),
                            $concept/node() 
                        }
                }
                </conceptList>
            ) else ()   
        }    
        </valueSet>
};

(:~ Get contents of a valueSet and return like this:
 :   <valueSet id|ref="oid" ...>
 :       <completeCodeSystem .../>         -- if applicable
 :       <conceptList>
 :           <concept .../>
 :           <include ...>                 -- handled by utillib:getValueSetInclude() 
 :               <valueSet ...>
 :                   ...
 :               </valueSet>
 :           </include>
 :           <exception .../>
 :       </conceptList>
 :   </valueSet>
 :)
declare function utillib:getRawValueSet($valueSet as element(valueSet), $includetrail as element()*, $language as xs:string?, $getincludes as xs:boolean) as element(valueSet) {
    <valueSet>
    {
        $valueSet/@*,
        if ($valueSet[@url])   then () else attribute url {($valueSet/ancestor::cacheme/@bbrurl, $utillib:strDecorServicesURL)[1]},
        if ($valueSet[@ident]) then () else attribute ident {($valueSet/ancestor::decor/project/@prefix)[1]},
        $valueSet/desc,
        $valueSet/publishingAuthority,
        if ($valueSet[@id]) then if ($valueSet[publishingAuthority]) then () else utillib:inheritPublishingAuthorityFromProject($valueSet/ancestor::decor) else (),
        $valueSet/endorsingAuthority,
        $valueSet/purpose,
        if ($valueSet[@id]) then utillib:handleCodeSystemCopyrights($valueSet/copyright, distinct-values($valueSet//@codeSystem)) else $valueSet/copyright,
        for $revisionHistory in $valueSet/revisionHistory
        return
            <revisionHistory>
            {
                $revisionHistory/@*,
                $revisionHistory/desc
            }
            </revisionHistory>
        ,
        if ($valueSet/completeCodeSystem | $valueSet/conceptList[*]) then (
            <conceptList>
            {
                for $codeSystem in $valueSet/completeCodeSystem
                return 
                    <include>
                    {
                        $codeSystem/@*, 
                        $codeSystem/filter
                    }
                    </include>
                ,
                for $node in $valueSet/conceptList/concept | 
                             $valueSet/conceptList/include | 
                             $valueSet/conceptList/exclude | 
                             $valueSet/conceptList/exception
                return (
                    if ($node[self::include[@ref]]) then if ($getincludes) then utillib:getValueSetInclude($node, $includetrail, $language) else $node
                    else if ($node[self::include[@op]] | $node[self::exclude[@op]]) then $node
                    else (
                        element {$node/name()} 
                        {
                            $node/@*,
                            $node/designation,
                            $node/desc,
                            $node/filter
                        }
                    )
                )
            }
            </conceptList>
        ) else ()
    }
    </valueSet>
};

(: <sourceCodeSystem id="any-concept-or-exception-codesystem-in-valueSet" identifierName="codeSystemName" canonicalUri="xs:anyURI" canonicalUriDSTU2="xs:anyURI" canonicalUriSTU3="xs:anyURI" canonicalUriR4="xs:anyURI" />:)
declare function utillib:createSourceCodeSystems($valueSet as element(valueSet), $completeCodeSystems as element()*, $decorOrPrefix as item(), $language as xs:string?) as element(sourceCodeSystem)* {

    for $sourceCodeSystem in $valueSet//@codeSystem
    let $csid               := $sourceCodeSystem
    let $csed               := $sourceCodeSystem/../@codeSystemVersion

    group by $csid, $csed
    order by $csid[1], $csed[1]
    
    return
        <sourceCodeSystem>
        {           
            attribute id {$csid},
            let $identifierName     := 
                if ($completeCodeSystems)
                    then ($completeCodeSystems[@codeSystemName][@codeSystem = $csid]/@codeSystemName, utillib:getNameForOID($csid, $language, $decorOrPrefix))[1]
                    else utillib:getNameForOID($csid, $language, $decorOrPrefix)
            return attribute identifierName {replace(normalize-space($identifierName[1]), '\s', '&#160;')},
            attribute canonicalUri {utillib:getCanonicalUriForOID('CodeSystem', $csid, $csed, $decorOrPrefix, ())},
            for $fhirVersion in $setlib:arrKeyFHIRVersions
                return attribute {concat('canonicalUri', $fhirVersion)} {utillib:getCanonicalUriForOID('CodeSystem', $csid, $csed, $decorOrPrefix, $fhirVersion)},
            let $hl7v2Table0396Code := utillib:getHL7v2Table0396MnemonicForOID($csid, (), $decorOrPrefix)
            return if (empty($hl7v2Table0396Code)) then () else attribute hl7v2table0396 {$hl7v2Table0396Code},
            (: ART-DECOR 3: get for example external/hl7 :)
            let $coll               := collection($setlib:strCodesystemStableData)//identifier[@id = 'urn:oid:' || $csid]            
            return if (empty($coll)) then () else attribute context {substring-after(util:collection-name($coll[1]), $setlib:strCodesystemStableData || '/')}
        }
        </sourceCodeSystem>
};

declare %private function utillib:getValueSetConceptList($valueSet as element(valueSet), $completeCodeSystems as element()*, $codesystemmap as map(*)?, $sourceCodeSystems as element(sourceCodeSystem)*, $language as xs:string) as element(conceptList) {
    
    <conceptList>
    {
        (:get defined and included codeSystems:)
        for $sourceCodeSystem in $completeCodeSystems
            let $csid                       := $sourceCodeSystem/@codeSystem
            let $csed                       := if ($sourceCodeSystem[@flexibility castable as xs:dateTime]) then $sourceCodeSystem/@flexibility else 'dynamic'
            let $csided                     := $csid || $csed
            let $codeSystemName             := ($sourceCodeSystems[@id = $csid]/@identifierName, $sourceCodeSystem/@codeSystemName)[1]
            let $conceptList                := map:get($codesystemmap, $csided)//conceptList
            return
                if ($conceptList) then (
                    let $checkParentChild   := exists($conceptList/codedConcept[parent | child])
                    let $topLevelConcepts   := if ($checkParentChild) then $conceptList/codedConcept[empty(parent)] else $conceptList/codedConcept[@level = '0']
                    
                    return utillib:getCodedConcepts($topLevelConcepts, $csid, 0, $conceptList, $topLevelConcepts/@code, $checkParentChild, $language)
                ) else (
                    <include codeSystem="{$csid}">
                    {
                        if (string($codeSystemName = '')) then () else attribute codeSystemName {$codeSystemName}, 
                        $sourceCodeSystem/@codeSystemVersion, 
                        $sourceCodeSystem/@flexibility,
                        (: 2020-12 Added for deprecation of a codeSystem in the context of a valueSet :)
                        $sourceCodeSystem/@type[. = 'D'],
                        for $f in $sourceCodeSystem/filter
                        return <filter>{$f/@property, $f/@op, $f/@value}</filter>
                    }
                    </include>
                )
    }
    {
        for $source in $valueSet/conceptList/include[@ref][valueSet]
        return comment { ' include ref=' || $source/@ref || ' flexibility=' || ($source/@flexibility[not(. = '')], 'dynamic')[1] || ' displayName=' || replace(($source/valueSet/@displayName)[1], '--', '-\\-') || ' effectiveDate=' || ($source/valueSet/@effectiveDate)[1] || ' '}
    }
    {
        for $source in $valueSet//conceptList/concept[not(ancestor::include[@exception = 'true'])] | 
                       $valueSet//conceptList/include[not(.[@ref][valueSet] | .[@exception = 'true'])] except $completeCodeSystems |
                       $valueSet//conceptList/exclude
        let $csid           := $source/@codeSystem
        let $csed           := if ($source[@flexibility castable as xs:dateTime]) then $source/@flexibility else 'dynamic'
        let $csided         := $csid || $csed
        return
            if ($source[self::concept | self::exclude]) then $source 
            else if (map:contains($codesystemmap, $csided)) then () else $source
    }
    {
        for $node in $valueSet//conceptList/exception |
                     $valueSet//conceptList/concept[ancestor::include[@exception='true']]
        let $code           := $node/@code
        let $codeSystem     := $node/@codeSystem
        group by $code, $codeSystem
        return
            (:<exception>{$exceptions/@*, $exceptions/*}</exception>:)
            <exception>{$node[1]/@*, $node[1]/*}</exception>
    }
    {
        $valueSet//conceptList/duplicate
    }
    </conceptList>
};

declare %private function utillib:getValueSetInclude($include as element(), $includetrail as element()*, $language as xs:string?) as element()* {
    let $valuesetId         := $include/@ref
    let $valuesetFlex       := $include/@flexibility
    let $decor              := $include/ancestor::decor
    let $valueSet           := utillib:getValueSetById($valuesetId, $valuesetFlex, $decor, (), ())
    
    return
        if ($includetrail[@ref = $include/@ref][@flexibility = $valueSet/@effectiveDate]) then <duplicate>{$include/@*}</duplicate>
        else (
            let $includetrail := $includetrail | <include ref="{$include/@ref}" flexibility="{$valueSet/@effectiveDate}"/>
            return
            <include>
            {
                $include/@ref,
                $include/@flexibility,
                $include/@exception
            }
            {
                if (exists($valueSet)) then utillib:getRawValueSet($valueSet[1], $includetrail, $language, true()) else ()
            }
            </include>
        )
};

(:~ @param $doContents If we only need the valueSet for the list we can forego the contents :)
declare function utillib:getValueSet($projectPrefix as xs:string*, $projectVersion as xs:string*, $projectLanguage as xs:string?, $id as xs:string, $effectiveDate as xs:string?, $withversions as xs:boolean, $doContents as xs:boolean) as element(valueSet)* {
    let $id                 := $id[not(. = '')]
    let $effectiveDate      := if ($withversions) then () else ($effectiveDate[not(. = '')], 'dynamic')[1]
    let $projectPrefix      := $projectPrefix[not(. = '')][1]
    let $projectVersion     := $projectVersion[not(. = '')][1]
    let $projectLanguage    := $projectLanguage[not(. = '')][1]
    
    let $results            := if (empty($projectPrefix)) then utillib:getValueSetById($id, $effectiveDate) else utillib:getValueSetById($id, $effectiveDate, $projectPrefix, $projectVersion, $projectLanguage)
    
    let $results            :=
        if ($results) then $results else (
            if (empty($projectPrefix)) then (
                let $decorSets  := $setlib:colDecorData//valueSet[@ref = $id]
                let $cacheSets  := $setlib:colDecorCache//valueSet[@ref = $id]
                return ($decorSets, $cacheSets)
            )
            else utillib:getDecor($projectPrefix, $projectVersion, $projectLanguage)//valueSet[@ref = $id]
        )[last()]
    
    for $vs in $results
    let $id                 := $vs/@id | $vs/@ref
    let $ed                 := $vs/@effectiveDate
    let $projectPrefix      := ($vs/ancestor::*/@bbrident, $vs/ancestor::decor/project/@prefix)[1]
    order by $id, $ed descending
    return
        element {name($vs)}
        {
            $vs/@*,
            if ($vs[@id]) then (
                if ($vs/@url) then () else attribute url {($vs/ancestor::*/@bbrurl, $utillib:strDecorServicesURL)[1]},
                if ($vs/@ident) then () else attribute ident {$projectPrefix}
            ) else ()
            ,
            if ($doContents) then (
                $vs/desc,
                if ($vs/sourceCodeSystem) then $vs/sourceCodeSystem else utillib:createSourceCodeSystems($vs, (), ($vs/ancestor::decor/project/@prefix, $projectPrefix)[1], ($projectLanguage, $vs/ancestor::decor/project/@defaultLanguage)[1]),
                if ($vs[@id]) then if ($vs[publishingAuthority]) then () else utillib:inheritPublishingAuthorityFromProject($vs/ancestor::decor) else (),
                $vs/(* except (desc | sourceCodeSystem | conceptList | completeCodeSystem)),
                (: we return just a count of issues and leave it up to the calling party to get those if required :)
                <issueAssociation count="{count($setlib:colDecorData//issue/object[@id = $vs/@id][@effectiveDate = $vs/@effectiveDate] | $setlib:colDecorData//issue/object[@id = $vs/@ref])}"/>,
                <valueSetExpansionAssociation count="{
                    count(
                        if (empty($ed)) then 
                            collection($setlib:strValuesetExpansionData)/valueSetExpansionSet[valueSet[@id = $id]]
                        else 
                            collection($setlib:strValuesetExpansionData)/valueSetExpansionSet[valueSet[@id = $id][@effectiveDate = $ed]]
                    )
                }"/>
                ,
                let $ccs    := for $c in $vs/completeCodeSystem return <include>{$c/@*, $c/*}</include>
                return
                    utillib:copyConceptList($ccs | $vs/conceptList/concept | $vs/conceptList/include | $vs/conceptList/exclude | $vs/conceptList/exception)
            )
            else ()
        }
};

declare %private function utillib:copyConceptList($nodes as element()*) {
    for $node in $nodes
    let $elname := name($node)
    return
        <items>
        {
             attribute { 'is' } { $elname },
             $node/(@* except @is),
             $node/node()
        }
        </items>
};

(:~ Return zero or more extracted valuesets wrapped in a &lt;return/&gt; element, and subsequently inside a &lt;repository&gt; element. This repository element
:   holds at least the attribute @ident with the originating project prefix and optionally the attribute @url with the repository URL in case of an external
:   repository. Id based references can match both valueSet/@id and valueSet/@ref. The latter is resolved. Note that duplicate valueSet matches may be 
:   returned. Example output:
:   &lt;return>
:       &lt;repository url="http://art-decor.org/decor/services/" ident="ad2bbr-">
:           &lt;valueSet id="2.16.840.1.113883.1.11.10282" name="ParticipationSignature" displayName="ParticipationSignature" effectiveDate="2013-03-11T00:00:00" statusCode="final" versionLabel="DEFN=UV=VO=1206-20130318">
:               ...
:           &lt;/valueSet>
:       &lt;/repository>
:   &lt;/return>
:   <ul><li> Valuesets get an extra attribute @fromRepository containing the originating project prefix/ident</li> 
:   <li>valueSet/@ref is treated as if it were the referenced valueset</li>
:   <li>If parameter prefix is not used then only valueSet/@id is matched. If that does not give results, then 
:     valueSet/@ref is matched, potentially expanding into a buildingBlockRepository</li>
:   <li>Any (nested) include @refs in the valueset are resolved, if applicable using the buildingBlockRepository 
:     configuration in the project that the valueSet/@id was found in</li>
:                                
:   @param $id           - required. Identifier of the valueset to retrieve
:   @param $flexibility  - optional. null gets all versions, 'dynamic' gets the newest version based on id, yyyy-mm-ddThh:mm:ss gets this specific version
:   @param $expand       - optional, defaults to false. If true the value set is returned expanded, otherwise raw
:   @return Zero value sets in case no matches are found, one if only one exists or if a specific version was requested, or more if more versions exist and no specific version was requested
:   @since 2024-02-06
:)
declare function utillib:getValueSetExtract($idOrName as xs:string, $effectiveDate as xs:string?, $expand as xs:boolean?) as element(valueSet)* {
    
    let $idOrName               := $idOrName[not(. = '')]
    let $effectiveDate          := ($effectiveDate[not(. = '')], 'dynamic')[1]
    
    let $valueSets              := utillib:getValueSetByRef($idOrName, $effectiveDate)
    
    return
        <return>
        {
            for $vs in $valueSets
            let $prefix         := $vs/ancestor::decor/project/@prefix
            let $urlident       := $vs/ancestor::cacheme/@bbrurl || $prefix
            group by $urlident
            return
                <project ident="{$prefix}">
                {
                    if ($vs[ancestor::cacheme]) then
                        attribute url {$vs[1]/ancestor::cacheme/@bbrurl}
                    else (),
                    $vs[1]/ancestor::decor/project/@defaultLanguage,
                    for $valueSet in $vs[@id]
                    return utillib:getValueSetExtracted($valueSet, $prefix, (), (), $expand)
                }
                </project>
        }
        </return>

};

(:~ Return zero or more (un)expanded valuesets wrapped in a &lt;return/&gt; element, and subsequently inside a &lt;repository&gt; element. This repository element
:   holds at least the attribute @ident with the originating project prefix and optionally the attribute @url with the repository URL in case of an external
:   repository. Id based references can match both valueSet/@id and valueSet/@ref. The latter is resolved. Note that duplicate valueSet matches may be 
:   returned. Example output:
:   &lt;return>
:       &lt;repository url="http://art-decor.org/decor/services/" ident="ad2bbr-">
:           &lt;valueSet id="2.16.840.1.113883.1.11.10282" name="ParticipationSignature" displayName="ParticipationSignature" effectiveDate="2013-03-11T00:00:00" statusCode="final" versionLabel="DEFN=UV=VO=1206-20130318">
:               ...
:           &lt;/valueSet>
:       &lt;/repository>
:   &lt;/return>
:   <ul><li> Valuesets get an extra attribute @fromRepository containing the originating project prefix/ident</li> 
:   <li>valueSet/@ref is treated as if it were the referenced valueset</li>
:   <li>If parameter prefix is not used then only valueSet/@id is matched. If that does not give results, then 
:     valueSet/@ref is matched, potentially expanding into a buildingBlockRepository</li>
:   <li>Any (nested) include @refs in the valueset are resolved, if applicable using the buildingBlockRepository 
:     configuration in the project that the valueSet/@id was found in</li>
:                                
:   @param $id           - required. Identifier of the valueset to retrieve
:   @param $flexibility  - optional. null gets all versions, 'dynamic' gets the newest version based on id, yyyy-mm-ddThh:mm:ss gets this specific version
:   @param $prefix       - required. determines search scope. pfx- limits scope to this project only
:   @param $version      - optional. if empty defaults to current version. if valued then the valueset will come explicitly from that archived project version which is expected to be a compiled version
:   @param $expand       - optional, defaults to false. If true the value set is returned expanded, otherwise raw
:   @return Zero value sets in case no matches are found, one if only one exists or if a specific version was requested, or more if more versions exist and no specific version was requested
:   @since 2024-02-06
:)
declare function utillib:getValueSetExtract($projectPrefix as xs:string*, $projectVersion as xs:string*, $projectLanguage as xs:string?, $idOrName as xs:string, $effectiveDate as xs:string?, $withversions as xs:boolean?, $expand as xs:boolean?) as element(valueSet)* {
    let $idOrName               := $idOrName[not(. = '')]
    let $flexibility            := if ($withversions) then () else ($effectiveDate[not(. = '')], 'dynamic')[1]
    let $projectPrefix          := $projectPrefix[not(. = '')][1]
    let $projectVersion         := $projectVersion[not(. = '')][1]
    let $projectLanguage        := $projectLanguage[not(. = '')][1]

    (: retrieve all valuesets for the input $decor project(s) 
        - when compiled version  - as is - 
        - when live version - getting all (cached) decor projects in scope  
    :)
    let $decor                  := utillib:getDecor($projectPrefix, $projectVersion, $projectLanguage)
    let $decors                 := if (empty($projectVersion)) then utillib:getBuildingBlockRepositories($decor, (), $utillib:strDecorServicesURL) else $decor[1]
    
    let $valueSets              := 
        if (utillib:isOid($idOrName)) then (
        
            if ($flexibility castable as xs:dateTime) then $decors//terminology/valueSet[@id = $idOrName][@effectiveDate = $flexibility]
            else if ($flexibility) then (
                let $valuesets  := $decors//terminology/valueSet[@id = $idOrName]
                return $valuesets[@effectiveDate = string(max($valuesets/xs:dateTime(@effectiveDate)))]
            )
            else $decors//terminology/valueSet[@id = $idOrName]
        )
        else (
            if ($flexibility castable as xs:dateTime) then $decors//valueSet[@name = $idOrName][@effectiveDate = $flexibility]
            else if ($flexibility) then (
                let $valuesets  := $decors//valueSet[@name = $idOrName]
                return $valuesets[@effectiveDate = string(max($valuesets/xs:dateTime(@effectiveDate)))]
            )
            else $decors//valueSet[@name = $idOrName]
       )    
    
    let $valueSets              :=  $valueSets | $decor//terminology/valueSet[@ref = $idOrName]
    
    return
    <return>
    {
        (:from the requested project, return valueSet/(@id and @ref):)
        (: when retrieving value sets from a compiled project, the @url/@ident they came from are on the valueSet element
           reinstate that info so downstream logic works as if it really came from the repository again.
        :)
        for $repository in $decor
        for $vs in $valueSets
        let $url                := if (empty($vs/@url)) then ($vs/ancestor::cacheme/@bbrurl, $utillib:strDecorServicesURL)[1] else $vs/@url
        let $ident              := if (empty($vs/@ident)) then $vs/ancestor::decor/project/@prefix else $vs/@ident
        let $repo               := if ($ident=$projectPrefix) then 'project' else 'repository'
        let $refFrom            := if (empty($vs/@referencedFrom)) then ($decors//project[buildingBlockRepository/@ident = $ident][buildingBlockRepository/@url = $url]/@prefix)[1] else $vs/@referencedFrom
        let $projectType        := if (exists($vs/ancestor::cacheme)) then 'cached' else 'local'
        let $source             := $url || $ident
        group by $source
        order by $repo[1]
        return
            element {$repo[1]} {
                
                if ($ident=$projectPrefix) then attribute ident{$ident[1]}
                else
                ( 
                    attribute url {$url[1]},
                    attribute ident{$ident[1]},
                    attribute referencedFrom {$refFrom[1]},
                    attribute projecttype {$projectType[1]}
                ),
                for $valueSet in $vs
                    order by $valueSet/@effectiveDate descending
                    return utillib:getValueSetExtracted($valueSet, $projectPrefix, $projectVersion, $projectLanguage, $expand)
                }
    }
    </return>
};

(: ==================================== CODESYSTEM FUNCTIONS ================================================:)

(:~ Return zero or more codesystems as-is
    @param $id           - required. Identifier of the codesystem to retrieve
    @param $flexibility  - optional. null gets all versions, yyyy-mm-ddThh:mm:ss gets this specific version, anything that doesn't cast to xs:dateTime gets latest version
    @return Matching value sets
    @since 2024-02-13
:)
declare function utillib:getCodeSystemById($id as xs:string, $flexibility as xs:string?) as element(codeSystem)* {

    if ($flexibility castable as xs:dateTime) then (
        let $decorSets      := $setlib:colDecorData//codeSystem[@id = $id][@effectiveDate = $flexibility]
        let $cacheSets      := $setlib:colDecorCache//codeSystem[@id = $id][@effectiveDate = $flexibility]
        return ($decorSets, $cacheSets)
    )
    else if ($flexibility) then (
        let $decorSets      := $setlib:colDecorData//codeSystem[@id = $id]
        let $cacheSets      := $setlib:colDecorCache//codeSystem[@id = $id]
        let $codeSystems      := ($decorSets, $cacheSets)
        return $codeSystems[@effectiveDate = string(max($codeSystems/xs:dateTime(@effectiveDate)))]
    )
    else (
        let $decorSets      := $setlib:colDecorData//codeSystem[@id = $id]
        let $cacheSets      := $setlib:colDecorCache//codeSystem[@id = $id]
        return ($decorSets, $cacheSets)
    )
    
};

declare function utillib:getCodeSystemById($id as xs:string, $flexibility as xs:string?, $decorOrPrefix as item(), $decorRelease as xs:string?) as element(codeSystem)* {
    utillib:getCodeSystemById($id, $flexibility, $decorOrPrefix, $decorRelease, ())
};

(:~ Return zero or more codesystems as-is
    @param $id            - required. Identifier of the value set to retrieve
    @param $flexibility   - optional. null gets all versions, yyyy-mm-ddThh:mm:ss gets this specific version, anything that doesn't cast to xs:dateTime gets latest version
    @param $decorOrPrefix - required. determines search scope. pfx- limits scope to this project only
    @param $decorRelease  - optional. if empty defaults to current version. if valued then the value set will come explicitly from that archived project version which is expected to be a compiled version
    @param $decorLanguage - optional. Language compilation. Defaults to project/@defaultLanguage.
    @return Matching value sets
    @since 2024-02-13
:)
declare function utillib:getCodeSystemById($id as xs:string, $flexibility as xs:string?, $decorOrPrefix as item(), $decorRelease as xs:string?, $decorLanguage as xs:string?) as element(codeSystem)* {
    
    let $decor                  := utillib:getDecor($decorOrPrefix, $decorRelease, $decorLanguage)
    let $decors                 := if (empty($decorRelease)) then utillib:getBuildingBlockRepositories($decor, (), $utillib:strDecorServicesURL) else $decor
    
    return
        if ($flexibility castable as xs:dateTime) then $decors//codeSystem[@id = $id][@effectiveDate = $flexibility]
        else if ($flexibility) then (
            let $codeSystems    := $decors//codeSystem[@id = $id]
            return $codeSystems[@effectiveDate = string(max($codeSystems/xs:dateTime(@effectiveDate)))]
        )
        else $decors//codeSystem[@id = $id]
};


(:~ Gets the content of a conceptlist by recursively resolving all codedConcepts. Use utillib:getValueSetExtracted to resolve a codedConcept. :)
declare %private function utillib:getCodedConcepts($codedConcepts as element(codedConcept)*, $codeSystemId as xs:string, $level as xs:integer, $conceptList as element(conceptList), $sofar as xs:string*, $checkParentChild as xs:boolean, $language as xs:string) {
    
    for $codedConcept in $codedConcepts[not(@statusCode = ('cancelled', 'rejected'))]
    let $children               := 
        if ($checkParentChild) then
            $conceptList/codedConcept[parent/@code = $codedConcept/@code][not(@code = $codedConcept/@code)]
        else (
            let $nextFirstOtherHierarchy            := $codedConcept/following-sibling::codedConcept[@level castable as xs:integer][xs:integer(@level) le $level]
            return $codedConcept/following-sibling::codedConcept[@level castable as xs:integer][xs:integer(@level) = ($level + 1)][not(preceding-sibling::codedConcept[@code = $nextFirstOtherHierarchy/@code])]
        )
    let $type                   := 
        if ($codedConcept[@statusCode = ('deprecated', 'retired', 'cancelled', 'rejected')]) then 'D' 
        else if ($codedConcept[@type = 'A'] | $codedConcept[@abstract = 'true'] | $codedConcept/property[@code = 'notSelectable']/valueBoolean[@value = 'true']) then 'A' else
        if ($children) then 'S' else ('L')
    return (
        <concept code="{$codedConcept/@code}" 
                 codeSystem="{$codeSystemId}" 
                 codeSystemName="{$codedConcept/ancestor::codeSystem/@displayName}" 
                 codeSystemVersion="{$codedConcept/ancestor::codeSystem/@effectiveDate}" 
                 displayName="{utillib:getDesignationFromCodedConcept($codedConcept, $language)}" 
                 level="{$level}" type="{$type}">
        {
            for $designation in $codedConcept/designation
            let $designationtype    := if ($designation[@type]) then $designation/@type else 'preferred'
            return
                <designation>
                {
                    $designation/@displayName, 
                    attribute type {$designationtype}, 
                    $designation/@language, 
                    $designation/@lastTranslated, 
                    $designation/@mimeType
                }
                </designation>
        }
        {
            $codedConcept/desc[.//text()[not(normalize-space() = '')]]
        }
        </concept>
        ,
        utillib:getCodedConcepts($children[not(@code = $sofar)], $codeSystemId, $level + 1, $conceptList, distinct-values(($sofar, $children/@code)), $checkParentChild, $language)
    )
};

declare %private function utillib:getDesignationFromCodedConcept($codedConcept as element(codedConcept), $language as xs:string?) as xs:string? {
    let $designation            := $codedConcept/designation[@language = $language]
    let $designation            := if ($designation) then $designation else $codedConcept/designation
    let $designation            :=
        if ($designation[@type = 'fsn']) then $designation[@type = 'fsn'][1] 
        else if ($designation[@type = 'preferred']) then $designation[@type = 'preferred'][1] 
        else if ($designation[empty(@type)]) then $designation[empty(@type)][1] else $designation[1]
    
    return $designation/@displayName
};

(: ==================================== CONCEPT FUNCTIONS ================================================:)

(:~ Return zero or more dataset concepts as-is

    @param $id           - required. Identifier of the concept to retrieve
    @param $flexibility  - optional. null gets all versions, yyyy-mm-ddThh:mm:ss gets this specific version, anything that doesn't cast to xs:dateTime gets latest version
    @return Matching dataset concepts
    @since 2025-05-01
:)
declare function utillib:getConcept($id as xs:string, $effectiveDate as xs:string?) as element(concept)* {
    utillib:getConcept($id, $effectiveDate, (), ())
};

(:~ Return zero or more dataset concepts as-is

    @param $id            - required. Identifier of the value set to retrieve
    @param $flexibility   - optional. null gets all versions, yyyy-mm-ddThh:mm:ss gets this specific version, anything that doesn't cast to xs:dateTime gets latest version
    @param $decorRelease  - optional. if empty defaults to current version. if valued then the value set will come explicitly from that archived project version which is expected to be a compiled version
    @return Matching dataset concepts
    @since 2025-05-01
:)
declare function utillib:getConcept($id as xs:string, $effectiveDate as xs:string?, $decorRelease as xs:string?) as element(concept)* {
    utillib:getConcept($id, $effectiveDate, $decorRelease, ())
};
declare function utillib:getConcept($id as xs:string, $effectiveDate as xs:string?, $decorRelease as xs:string?, $decorLanguage as xs:string?) as element(concept)* {
    utillib:getConcept($id, $effectiveDate, (), $decorRelease, $decorLanguage)
};
(:~ Return zero or more dataset concepts as-is

    @param $id            - required. Identifier of the value set to retrieve
    @param $flexibility   - optional. null gets all versions, yyyy-mm-ddThh:mm:ss gets this specific version, anything that doesn't cast to xs:dateTime gets latest version
    @param $decorRelease  - optional. if empty defaults to current version. if valued then the value set will come explicitly from that archived project version which is expected to be a compiled version
    @param $decorLanguage - optional. Language compilation. Defaults to project/@defaultLanguage.
    @return Matching dataset concepts
    @since 2025-05-01
:)
declare function utillib:getConcept($id as xs:string, $effectiveDate as xs:string?, $decorOrPrefixOrId as item()?, $decorRelease as xs:string?, $decorLanguage as xs:string?) as element(concept)* {

    let $objects                :=
        if (empty($decorOrPrefixOrId)) then
            $setlib:colDecorData//concept[@id = $id][ancestor::datasets]
        else (
            utillib:getDecor($decorOrPrefixOrId, $decorRelease, $decorLanguage)//concept[@id = $id][ancestor::datasets]
        )
    
    let $flexibility  := if ($effectiveDate castable as xs:dateTime) then $effectiveDate else max($objects[@effectiveDate]/xs:dateTime(@effectiveDate))
    return
        $objects[@effectiveDate = string($flexibility)]

};

(:~ retrieve contains/inherit hierarchy for decor concept
:   input: inherit or contains element of decor concept
:   returns: hierarchy of contains/inherit elements containing decor comment elements and the original concept
:)
declare function utillib:getOriginalConcept($inherit as element()) as element()? {
    
    let $concept                := utillib:getOriginalForConcept(<concept>{$inherit}</concept>)
    
    return
        element {if (name($inherit) = 'contains') then 'contains' else 'inherit'}
        {
            $inherit/@ref, 
            $inherit/@effectiveDate,
            $inherit/@flexibility,
            attribute prefix {$concept/ancestor::decor/project/@prefix},
            attribute datasetId {$concept/ancestor::dataset[1]/@id},
            attribute datasetEffectiveDate {$concept/ancestor::dataset[1]/@effectiveDate},
            $inherit/localname
            ,
            if ($concept/inherit) then (
                $concept/comment,
                utillib:getOriginalConcept($concept/inherit)
            ) else 
            if ($concept/contains) then (
                $concept/comment,
                utillib:getOriginalConcept($concept/contains)
            )
            else (
                $concept
            )
        }
};

(:~ Retrieve original concept, no added elements, no preservation of comments that may have been added in inheritance trail. 
    Just comments of original. Caller needs to keep track of current added comments
    input: decor concept
    returns: the original concept
:)
declare function utillib:getOriginalForConcept($concept as element(concept)?) as element(concept)? {
    
    if ($concept[inherit | contains]) then (
        let $ref                := if ($concept[inherit]) then $concept/inherit/@ref           else $concept/contains/@ref
        let $eff                := if ($concept[inherit]) then $concept/inherit/@effectiveDate else $concept/contains/@flexibility 
        
        let $concepts           := utillib:getConcept($ref, $eff)
        let $error              := 
            if (count($concepts) le 1) then () else (
                error($errors:SERVER_ERROR, 'Concept id="' || $ref || '" effectiveDate="' || $eff || '" gave multiple hits. Expected exactly 1. Found in: ' || string-join(distinct-values($concepts/ancestor::decor/project/@prefix), ' '))
            )
        return utillib:getOriginalForConcept($concepts)
    )
    else $concept
};

(:~ Return the original conceptList. If input has @id, return input. If input has @ref, find original with @id :)
declare function utillib:getOriginalConceptList($conceptList as element(conceptList)?) as element(conceptList)? {

    if ($conceptList[@ref]) then (
        let $projectPrefix      := 
            if ($conceptList/ancestor::decor) then $conceptList/ancestor::decor/project/@prefix
            (:when called through getOriginalConcept the prefix is on a parent inherit or contains element:)
            else($conceptList/ancestor::inherit/@prefix | $conceptList/ancestor::contains/@prefix)[1]
        
        (:get original from same project:)
        let $originalConceptList := $setlib:colDecorData//conceptList[@id = $conceptList/@ref][ancestor::datasets][ancestor::decor[project[@prefix=$projectPrefix]]]
        (:got original, return it:) (:could not find original, just return reference:)
        return if ($originalConceptList) then $originalConceptList[1] else $conceptList           
    )
    (: original or empty :)
    else $conceptList
};

(:~ Get .//terminologyAssociation and identifierAssociation element directly from the $concept, or if none exist connected to the dataset concept. 
    Note that an incoming $concept might be a compiled $concept, a regular dataset concept or a transaction concept.
:)
declare function utillib:getConceptAssociations($concept as element()?) as element()* {
    
    let $originalTransaction    :=  
        if ($concept[ancestor::containedTransaction]) then utillib:getTransaction($concept/ancestor::containedTransaction/@ref, $concept/ancestor::containedTransaction/@flexibility) else 
        if ($concept[ancestor::transaction]) then $concept/ancestor::transaction else ()
    
    let $datasetConcept         :=
        if ($concept[ancestor::dataset]) then $concept else
        if ($originalTransaction) then utillib:getDataset($originalTransaction/representingTemplate/@sourceDataset, $originalTransaction/representingTemplate/@sourceDatasetFlexibility)//concept[@id = $concept/@ref] else
        if ($concept[@id]) then (utillib:getConcept($concept/@id, $concept/@effectiveDate)) else
        if ($concept[@ref]) then (utillib:getConcept($concept/@ref, $concept/@flexibility)) else ()
    
    return utillib:getConceptAssociations($concept, utillib:getOriginalForConcept($datasetConcept), false())
};

(:~ Get .//terminologyAssociation, additionalAssociation and identifierAssociation element directly from the $concept, or if none exist connected to the dataset concept. 
   Note that an incoming $concept might be a compiled $concept, a regular dataset concept or a transaction concept.
   @param $concept DECOR dataset concept
   @param $originalConcept the original dataset concept
   @param $allAssociations only looks for terminologyAssociation and identifierAssociation if false. Otherwise also includes associations to transaction, issue, template, and other concepts
:)
declare function utillib:getConceptAssociations($concept as element()?, $originalConcept as element(concept)?, $allAssociations as xs:boolean) as element()* {
    
    if (empty($concept)) then () 
    
    else 
    if ($concept/valueSet[terminologyAssociation | additionalAssociation] | $concept[terminologyAssociation | additionalAssociation] | $concept/identifierAssociation) then (
        (: if for some reason sent us a concept with contained terminologyAssociation then we should assume this is the result of utillib:getFullConcept and just return what was 'calculated' there.
            caveat: utillib:getFullConcept does not keep the conceptList/concept associations, only concept and valueSet.
        :)
        let $decor              := $concept/ancestor::decor
        let $language           := ($decor/project/@defaultLanguage, 'en-US')[1]
        let $associations       := $concept/valueSet/terminologyAssociation | $concept/terminologyAssociation | $concept/valueSet/additionalAssociation | $concept/additionalAssociation | $concept/identifierAssociation
        (: build map of oid names. is more costly when you do that deep down :)
        let $oidnamemap         := utillib:buildOidNameMap($associations/(@ref, @codeSystem), $language, $decor)

        return utillib:conceptExpandedAssociation($concept, $associations, $oidnamemap, $language)
    )
    
    else if ($concept[ancestor::transaction]) then ()
    else if ($concept[ancestor::containedTransaction]) then ()

    else (
        let $decor              := $concept/ancestor::decor
        (: if for some reason someone sent us a concept from memory and not from the db, then we will not have a decor ancestor... :)
        let $language           := ($decor/project/@defaultLanguage, 'en-US')[1]
        let $datasetConcept     :=
            if ($concept[ancestor::dataset]) then $concept else
            if ($concept[ancestor::transaction]) then (utillib:getDataset($concept/ancestor::representingTemplate/@sourceDataset, $concept/ancestor::representingTemplate/@sourceDatasetFlexibility)//concept[@id = $concept/@ref]) else
            if ($concept[@id]) then (utillib:getConcept($concept/@id, $concept/@effectiveDate)) else
            if ($concept[@ref]) then (utillib:getConcept($concept/@ref, $concept/@flexibility)) else ()
        let $originalConcept    := if ($originalConcept) then $originalConcept else utillib:getOriginalForConcept($datasetConcept)
        
        let $decor              :=  if ($decor) then $decor else $datasetConcept/ancestor::decor
        
        let $conceptLists       :=
            for $conceptList in $originalConcept/valueDomain/conceptList
            return utillib:getOriginalConceptList($conceptList)
        
        (: map for all concept(List) ids, without any entry value :)
        let $oidset             := distinct-values($concept/@id | $datasetConcept/@id | $originalConcept/@id | $conceptLists//@id)
        
        let $terminologyAssociations    :=
            for $association in (   $decor/terminology/terminologyAssociation[@conceptId = $oidset][not(@conceptFlexibility castable as xs:dateTime)] | 
                                    $decor/terminology/terminologyAssociation[@conceptId = $datasetConcept/@id][@conceptFlexibility = $datasetConcept/@effectiveDate] | 
                                    $decor/terminology/terminologyAssociation[@conceptId = $originalConcept/@id][@conceptFlexibility = $originalConcept/@effectiveDate]
                                    )
            let $associationType := $association/concat(@conceptId,@valueSet,@flexibility,@code,@codeSystem)
            group by $associationType
            return $association[1]
        
        let $additionalAssociations    :=
            for $association in     $decor/terminology/additionalAssociation[@conceptId = $oidset][not(@conceptFlexibility castable as xs:dateTime)]
            let $associationType := $association/concat(@conceptId,@valueSet,@flexibility)
            group by $associationType
            return $association[1]
        
        let $identifierAssociations     :=
            if ($originalConcept[valueDomain[@type= 'identifier']]) then (
                for $association in $decor/ids/identifierAssociation[@conceptId = $oidset][not(@conceptFlexibility castable as xs:dateTime)] | 
                                    $decor/ids/identifierAssociation[@conceptId = $datasetConcept/@id][@conceptFlexibility = $datasetConcept/@effectiveDate] | 
                                    $decor/ids/identifierAssociation[@conceptId = $originalConcept/@id][@conceptFlexibility = $originalConcept/@effectiveDate]
                let $associationType := $association/concat(@conceptId,@ref)
                group by $associationType
                return $association[1]
            ) else ()
        (: build map of oid names. is more costly when you do that deep down :)
        let $oidnamemap         := utillib:buildOidNameMap(($terminologyAssociations/@codeSystem | $identifierAssociations/@ref), $language, $decor)
        
        let $transactions       := if ($allAssociations) then (
            let $isLatestDataset    := utillib:getDataset($datasetConcept/ancestor::dataset/@id, ())/@effectiveDate = $datasetConcept/ancestor::dataset/@effectiveDate
            let $transactions   := $setlib:colDecorData//concept[@ref = $datasetConcept/@id][ancestor::representingTemplate[@sourceDataset = $datasetConcept/ancestor::dataset/@id][@sourceDatasetFlexibility = $datasetConcept/ancestor::dataset/@effectiveDate]]
            return
                if ($isLatestDataset) then $transactions | $setlib:colDecorData//concept[@ref = $datasetConcept/@id][ancestor::representingTemplate[@sourceDataset = $datasetConcept/ancestor::dataset/@id][empty(@sourceDatasetFlexibility)]]
                else $transactions
        )
        else ()
        
        return (
            utillib:conceptExpandedAssociation($concept, $terminologyAssociations | $additionalAssociations | $identifierAssociations, $oidnamemap, $decor/project/@defaultLanguage)
            ,
            (: associations of a concept with a concept, transaction, template and issue would be part of different calls before. As of ART-DECOR 3 we now regard them as associations of the concept :)
            if ($allAssociations) then (
                (: returns a concept associated with a transaction :)
                for $association in     $transactions 
                let $associationType    := $association/concat($association/ancestor::transaction[1]/@id, $association/ancestor::transaction[1]/@effectiveDate, $association/@ref)
                group by $associationType
                return utillib:doTransactionAssociation($concept, $association[1])
                ,
                (: search of concept is part of an included transaction :)
                let $containedTransactions :=  
                for $association in $transactions return $setlib:colDecorData//containedTransaction[@ref = $association/ancestor::transaction[1]/@id]/ancestor::concept
              
                (: do transactionAssociation for containedTransactions :)   
                for $association in $containedTransactions
                let $containedConcept   := utillib:getTransaction($association/containedTransaction/@ref, $association/containedTransaction/@flexibility)//concept[@ref = $concept/@id]
                let $associationType    := $association/concat($association/ancestor::transaction[1]/@id, $association/ancestor::transaction[1]/@effectiveDate, $association/@ref)
                group by $associationType
                return utillib:doTransactionAssociation($concept, $association[1], $containedConcept)
                ,
                (: returns a concept associated with a template :)
                for $association in     $setlib:colDecorData//templateAssociation/concept[@ref = $datasetConcept/@id][@effectiveDate = $datasetConcept/@effectiveDate]
                let $associationType    := $association/concat($association/parent::templateAssociation/@templateId, $association/parent::templateAssociation/@effectiveDate, $association/@elementId, $association/@elementPath)
                group by $associationType
                return utillib:doTemplateAssociation($concept, $association[1])
                ,
                (: returns a concept associated with a questionnaire :)
                for $association in     $setlib:colDecorData//questionnaireAssociation/concept[@ref = $datasetConcept/@id][@effectiveDate = $datasetConcept/@effectiveDate]
                let $associationType    := $association/concat($association/parent::questionnaireAssociation/@templateId, $association/parent::questionnaireAssociation/@effectiveDate, $association/@elementId, $association/@elementPath)
                group by $associationType
                return utillib:doQuestionnaireAssociation($concept, $association[1])
                ,
                (: returns a concept associated with another concept through an inherit, contains, or relationship :)
                for $association in     (   $setlib:colDecorData//inherit[@ref = $datasetConcept/@id][@effectiveDate = $datasetConcept/@effectiveDate] |
                                            $setlib:colDecorData//contains[@ref = $datasetConcept/@id][@flexibility = $datasetConcept/@effectiveDate] |
                                            $setlib:colDecorData//relationship[@ref = $datasetConcept/@id][@flexibility = $datasetConcept/@effectiveDate]
                                        )
                let $associationType    := $association/concat($association/parent::concept[1]/@id, $association/parent::concept[1]/@effectiveDate)
                group by $associationType
                let $targetObjectNames  := if ($association[1]/parent::concept[1]/name) then $association[1]/parent::concept[1]/name else if ($datasetConcept/name) then $datasetConcept/name else $originalConcept/name
                return utillib:doConceptAssociation($concept, $association[1], $targetObjectNames)
                    
            ) else ()
        )
    )
};

(:~ Function for retrieving list of terminology associations for (transaction) concept and contained conceptList/concept Modes: all, diff, normal (default)
    - all: retrieve any dataset and transaction terminologyAssociations, additionalAssociations and identifierAssociations for this concept
    - diff: as 'all', but trimmed only to those 
        - in any transactions if this a dataset concept ($trid is empty)
        - at dataset level if this a transaction concept ($trid is not empty)
    - normal (default): retrieve any terminologyAssociations and identifierAssociations for this concept at the appropriate level
        - in transaction ($trid is not empty)
        - at dataset level ($trid is empty)
:)
declare function utillib:getConceptAssociations($concept as element()?, $originalConcept as element(concept)?, $allAssociations as xs:boolean, $mode as xs:string?, $doNameForOID as xs:boolean, $language as xs:string?) as element(associations) {

    let $mode                   := if ($mode = ('all', 'diff')) then $mode else 'normal'
    
    let $transactionConcept     := $concept[ancestor::transaction]
    let $containedConcept       := $concept[ancestor::containedTransaction]
    
    (: the transactionConcept is different coming from a containedConcept :)
    let $originalTransaction    :=  
        if ($containedConcept) then utillib:getTransaction($concept/ancestor::containedTransaction[1]/@ref, $concept/ancestor::containedTransaction[1]/@flexibility) else ()
    
    let $transactionConcept     := if ($originalTransaction) then ($originalTransaction//concept[@ref = $concept/@ref], $transactionConcept)[1] else $transactionConcept
    
    let $datasetConcept         := 
        if ($concept[ancestor::dataset]) then $concept else
        if ($concept[@id]) then (utillib:getConcept($concept/@id, $concept/@effectiveDate)) else
        if ($concept[@ref]) then (utillib:getConcept($concept/@ref, $concept/@flexibility[. castable as xs:dateTime])) else ()
    let $originalConcept        := if ($datasetConcept) then utillib:getOriginalForConcept($datasetConcept[1]) else ()
    
    let $conceptId              := $datasetConcept/@id
    let $conceptEffectiveDate   := $datasetConcept/@effectiveDate
    let $transactionId          := $transactionConcept/ancestor::transaction[1]/@id
    let $transactionEffectiveDate:= $transactionConcept/ancestor::transaction[1]/@effectiveDate
    
    let $decor                  := $concept/ancestor::decor
    let $language               := if ($language) then $language else $decor/project/@defaultLanguage
    
    let $datasetConceptAssociations     := utillib:getConceptAssociations($datasetConcept[1], $originalConcept, $allAssociations)
    
    let $transactionConceptAssocations  := 
        if (empty($concept))        then () else
        if ($transactionConcept)    then (
            (: this is a transaction concept :)
            switch ($mode)
            case 'all' return utillib:getConceptAssociations($transactionConcept, $originalConcept, false())
            default return utillib:getConceptAssociations($concept, $originalConcept, false())
        ) else (
            (: this is a dataset concept :)
            switch ($mode)
            case 'diff' return (
                for $tc in utillib:getTransactionConcept($conceptId, $conceptEffectiveDate, (), (), (), (), ())
                return utillib:getConceptAssociations($tc, $originalConcept, false())
            )
            default return ()
        )
    
    let $containedConceptAssociations  :=
        if ($containedConcept) then utillib:getConceptAssociations($containedConcept, $originalConcept, false()) else ()

    (: logic for transaction concepts: 
        - get associations from transaction concept if they exist else get from dataset concept
        - note that a transaction concept association might be 'empty', i.e. have no code/valueSet/ref. If that's the case then this counts as 'do not use dataset association(s), if any'
            This is relevant e.g. when you have a dataset conceptList with concepts, but in the transaction you do not support some of the concepts. In this case there's no real overriding association possible
    :)
    (: TODO: smaller functions :)
    let $associations           :=
        switch ($mode)
        (: 
        - all: retrieve any dataset and transaction terminologyAssociations and identifierAssociations for this concept
        :)
        case 'all' return (
            (: mark active if this is transaction concept only :)
            if ($transactionConcept) then 
                for $tca in $datasetConceptAssociations
                let $tcaId      := 
                    if (not($originalConcept/@id = $transactionConcept/@ref) and $originalConcept/@id = $tca/@conceptId) then $transactionConcept/@ref else $tca/@conceptId
                    let $active := empty(($transactionConceptAssocations | $containedConceptAssociations)[name() = name($tca)][@conceptId = $tcaId])
                return
                    element {name($tca)} {
                        (: a dataset association is active in absence of an overriding transaction association :)
                        attribute active {$active},
                        attribute origin {'dataset'},
                        $tca/(@* except (@active | @origin | @*[starts-with(name(), 'transaction')])),
                        $tca/node()
                    }
            else $datasetConceptAssociations
            ,
            (: Mark the thing with the transaction id/effectiveDate to smooth downstream processing :)
            for $tca in $transactionConceptAssocations
            let $tcaId      := 
                    if (not($originalConcept/@id = $transactionConcept/@ref) and $originalConcept/@id = $tca/@conceptId) then $transactionConcept/@ref else $tca/@conceptId
                    let $active := empty(($containedConceptAssociations)[name() = name($tca)][@conceptId = $tcaId])
            return
                element {name($tca)} {
                    (: a transaction association is active in absence of association :)
                    attribute active {$active},
                    attribute origin {'transaction'},
                    $tca/(@* except (@active | @origin | @*[starts-with(name(), 'transaction')])),
                    for $attr in $transactionConcept/ancestor::transaction[1]/(@id, @effectiveDate, @versionLabel, @statusCode, @expirationDate)
                    return attribute {'transaction' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr},
                        $tca/node()
                }
            ,
            for $tca in $containedConceptAssociations
            return
                element {name($tca)} {
                    (: a containedConcept association is always active and overrides and dataset association :)
                    attribute active {'true'},
                    attribute origin {'transaction'},
                    $tca/(@* except (@active | @origin | @*[starts-with(name(), 'transaction')])),
                    for $attr in $originalTransaction/(@id, @effectiveDate, @versionLabel, @statusCode, @expirationDate)
                    return attribute {'transaction' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr},
                        $tca/node()
                }
        )
        (:
        - diff: as 'all', but trimmed only to those 
            - in any transactions if this a dataset concept ($trid is empty)
            - at dataset level if this a transaction concept ($trid is not empty)
        :)
        case 'diff' return (
            if ($concept[ancestor::transaction]) then (
                for $dsa in $datasetConceptAssociations[self::terminologyAssociation]
                return $dsa[@conceptId = $transactionConceptAssocations[self::terminologyAssociation]/@conceptId]
                ,
                for $dsa in $datasetConceptAssociations[self::additionalAssociation]
                return $dsa[@conceptId = $transactionConceptAssocations[self::additionalAssociation]/@conceptId]
                ,
                for $dsa in $datasetConceptAssociations[self::identifierAssociation]
                return $dsa[@conceptId = $transactionConceptAssocations[self::identifierAssociation]/@conceptId]
                ,
                $datasetConceptAssociations[not(self::terminologyAssociation | self::additionalAssociation | self::identifierAssociation)]
            )
            else (
                $datasetConceptAssociations
                ,
                (: Mark the thing with the transaction id/effectiveDate to smooth downstream processing :)
                for $tca in $transactionConceptAssocations
                return
                    element {name($tca)} {
                        $tca/(@* except (@*[starts-with(name(), 'transaction')])),
                        for $attr in $transactionConcept/ancestor::transaction[1]/(@id, @effectiveDate, @versionLabel, @statusCode, @expirationDate)
                        return attribute {'transaction' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr},
                        $tca/node()
                    }
            )
        )
        (:
        - normal (default): retrieve any terminologyAssociations, additionalAssociations and identifierAssociations for this concept at the appropriate level
            - in transaction ($trid is not empty)
            - at dataset level ($trid is empty)
        
        :)
        default return (
            if ($concept[ancestor::transaction]) then
                for $conceptId in $transactionConceptAssocations/@conceptId | $datasetConceptAssociations/@conceptId
                let $id := $conceptId
                group by $id
                return (
                    let $trassoc    := $transactionConceptAssocations[self::terminologyAssociation][@conceptId = $conceptId[1]]
                    return if ($trassoc) then $trassoc else ($datasetConceptAssociations[self::terminologyAssociation][@conceptId = $conceptId[1]])
                    ,
                    let $trassoc    := $transactionConceptAssocations[self::additionalAssociation][@conceptId = $conceptId[1]]
                    return if ($trassoc) then $trassoc else ($datasetConceptAssociations[self::additionalAssociation][@conceptId = $conceptId[1]])
                    ,
                    let $trassoc    := $transactionConceptAssocations[self::identifierAssociation][@conceptId = $conceptId[1]]
                    return if ($trassoc) then $trassoc else ($datasetConceptAssociations[self::identifierAssociation][@conceptId = $conceptId[1]])
                    ,
                    $datasetConceptAssociations[not(self::terminologyAssociation | self::additionalAssociation | self::identifierAssociation)]
                )
            else (
                $datasetConceptAssociations
                , 
                (: Mark the thing with the transaction id/effectiveDate to smooth downstream processing :)
                for $tca in $transactionConceptAssocations
                return
                    element {name($tca)} {
                        $tca/(@* except (@*[starts-with(name(), 'transaction')])),
                        for $attr in $transactionConcept/ancestor::transaction[1]/(@id, @effectiveDate, @versionLabel, @statusCode, @expirationDate)
                        return attribute {'transaction' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr},
                        $tca/node()
                    }
            )
        )
    
        return <associations mode="{$mode}">{$associations}</associations>
};

(:~ Function for getting designations for a terminologyAssociation and/or additionalAssociation :)
declare %private function utillib:conceptExpandedAssociation($concept as element()?, $associations as element()*, $oidnamemap as map(*)?, $language as xs:string?) as element()* {
    
    for $n in $associations
    let $decor                  := $n/ancestor::decor
    let $codeSystemName         := if (empty($oidnamemap) or empty($n/@codeSystem)) then () else map:get($oidnamemap, $n/@codeSystem)
    let $identifierName         := if (empty($oidnamemap) or empty($n/@ref)) then () else map:get($oidnamemap, $n/@ref)
    let $codeSystemConcept      := if ($n[@code][@codeSystem]) then adterm:getConceptForLanguages($n/@codeSystem, $n/@code, $language, (), (), ()) else ()
    let $vsref                  := $n/@valueSet
    let $vsflex                 := $n/@flexibility
    let $vs                     := if (empty($vsref)) then () else utillib:getValueSetById($vsref, ($vsflex, 'dynamic')[1])[@id]
    let $valueSetName           := ($vs/@displayName, $vs/@name)[1]
    let $valueSetEffectiveDate  := $vs[1]/@effectiveDate
    let $valueSetStatusCode     := $vs[1]/@statusCode
    let $valueSetVersionLabel   := $vs[1]/@versionLabel
    order by $n/@conceptId, $n/@codeSystem, $n/@expirationDate descending
    return
        element {name($n)} {
            $n/(@* except (@codeSystemName|@valueSetName|@valueSetStatusCode|@valueSetEffectiveDate|@valueSetVersionLabel|@refdisplay|@designation|@transactionId|@transactionEffectiveDate|@transactionVersionLabel|@transactionStatusCode|@transactionExpirationDate|@transactionName)),
            if (empty($codeSystemName))         then () else attribute codeSystemName {$codeSystemName},
            if (empty($valueSetName))           then () else attribute valueSetName {$valueSetName},
            if (empty($valueSetStatusCode))     then () else attribute valueSetStatusCode {$valueSetStatusCode},
            if (empty($valueSetVersionLabel))   then () else attribute valueSetVersionLabel {$valueSetVersionLabel},
            if (empty($valueSetEffectiveDate))  then () else attribute valueSetEffectiveDate {$valueSetEffectiveDate},
            if (empty($identifierName))         then () else attribute refdisplay {$identifierName},
            
            (: Mark the thing with the transaction id/effectiveDate to smooth downstream processing :)
            for $attr in $concept/ancestor::transaction[1]/(@id, @effectiveDate, @versionLabel, @statusCode, @expirationDate)
            return attribute {'transaction' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr}
            ,
            switch (name($n))
            case 'additionalAssociation' return (
                $n/short, 
                $n/desc,
                for $u in $n/usage
                let $codeSystemName         := if (empty($oidnamemap) or empty($u/@codeSystem)) then () else map:get($oidnamemap, $u/@codeSystem)
                return
                    <usage>
                    {
                        $u/@code, $u/@codeSystem,
                        if (empty($codeSystemName))         then () else attribute codeSystemName {$codeSystemName},
                        $u/@displayName, $u/@canonicalUri
                    }
                    </usage>
            )
            default return (
                if ($codeSystemConcept/designation[@languageCode | @lang]) then
                    for $l in distinct-values($codeSystemConcept/designation/@languageCode | $codeSystemConcept/designation/@lang)
                    let $d          := $codeSystemConcept/designation[(@languageCode | @lang) = $l][1]
                    return
                        <designation language="{$l}" displayName="{$d/node()}">
                        {
                            switch ($d/@use) 
                            case 'fsn' return attribute type {'fsn'} 
                            case 'pref'
                            case 'lfsn'
                            case 'preferred' return attribute type {'preferred'}
                            default return ()
                        }
                        </designation>
                else 
                if ($n/@displayName) then <designation language="{$language}">{$n/@displayName}</designation> else (),
                $n/desc
            )
        }
};

(:~ Recursive function for retrieving the basic concept info for a concept hierarchy.
   Used for creating dataset navigation.
   
   TODO A concept can be in any of these states:
    1. concept[@added]              -- a concept that was willfully added under an inherited group, 
                                        concept actually lives in the dataset
    2. concept[@absent]             -- a concept that was willfully omitted under an inherited group, 
                                        concept actually lives in the dataset and could be activated by deleting @absent at any time
    3. concept[@missing-in-source]  -- a concept exists in the current dataset, but not in the original concept group that the parent of the current concept inherits from, 
                                        concept does not live in the current dataset, but is created runtime to flag this exceptional state. 
                                        There are two possible reasons for this situation, both can only occur post inheriting:
                                        - Someone hand-edited the origin in the DECOR project file (you cannot do this using ART)
                                        - Someone inherited from a concept that inherits and this concept was updated to inherit from a different concept group
    
    A concept could have both @absent and @missing-in-source.
    
    4. concept[@missing-in-target]  -- a concept exists in the original concept group that the parent of the current concept inherits from, but not in the current dataset, 
                                        concept does not live in the current dataset, but is created runtime to flag this exceptional state. 
                                        There are two possible reasons for this situation, both can only occur post inheriting:
                                        - Someone edited the origin in the DECOR project file and added the concept (group)
                                        - Someone inherited from a concept that inherits and this concept was updated to inherit from a different concept group
    
    5. If the concept does not have any of the markers above, it should be considered a normal concept (group)
:)
declare function utillib:conceptBasics($concept as element(), $propertiesMap as map(*)?) as element(concept) {

    let $originalConcept        := if ($concept[name]) then $concept else utillib:getOriginalForConcept($concept)
    let $inheritConcept         := if ($concept[inherit]) then utillib:getConcept($concept/inherit/@ref, $concept/inherit/@effectiveDate) else ()
    
    return
        <concept>
        {
            (:useful for targeted nagivation in the tree. alternative is keeping @id/@effectiveDate together all the time:)
            attribute navkey {util:uuid()},
            $originalConcept/@type,
            $concept/(@* except (@type | @navkey)),
            if ($concept/inherit) then utillib:conceptExpandedInherit($concept/inherit, $inheritConcept, $originalConcept) else (),
            $concept/contains,
            $originalConcept/name,
            $originalConcept/synonym,
            if ($propertiesMap?desc) then $originalConcept/desc else (),
            if ($propertiesMap?source) then $originalConcept/source else (),
            if ($propertiesMap?rationale) then $originalConcept/source else (),
            if ($propertiesMap?comment) then $concept[inherit | contains]/comment[.//text()] | $originalConcept/comment else (),
            if ($propertiesMap?property) then $originalConcept/property else $originalConcept/property[@name = 'Keyword'],
            if ($propertiesMap?inheritedcontains) then (
                for $ic in $inheritConcept/contains
                return
                    <inheritedContains>
                    {
                        $ic/@*,
                        $ic/*
                    }
                    </inheritedContains>
            ) else (),
            if ($propertiesMap?relationship) then (
                (:new since 2015-04-21:)
                for $node in $originalConcept/relationship
                let $relatedConcept           := utillib:getConcept($node/@ref, $node/@flexibility)
                let $relatedOriginalConcept   := utillib:getOriginalForConcept($relatedConcept)
                return
                    <relationship>
                    {
                        $node/@type, $node/@ref, $node/@flexibility, $node/@refdisplay,
                        $relatedConcept/ancestor::decor/project/@prefix,
                        if ($relatedConcept) then (
                            attribute datasetId {$relatedConcept/ancestor::dataset/@id},
                            attribute datasetEffectiveDate {$relatedConcept/ancestor::dataset/@effectiveDate},
                            attribute datasetStatusCode {$relatedConcept/ancestor::dataset/@statusCode},
                            if ($relatedConcept/ancestor::dataset[@expirationDate]) then attribute datasetExpirationDate {$relatedConcept/ancestor::dataset/@expirationDate} else (),
                            if ($relatedConcept/ancestor::dataset[@versionLabel]) then attribute datasetVersionLabel {$relatedConcept/ancestor::dataset/@versionLabel} else (),
                            attribute iType {$relatedOriginalConcept/@type}, 
                            attribute iStatusCode {$relatedConcept/@statusCode}, 
                            attribute iEffectiveDate {$relatedConcept/@effectiveDate},
                            if ($relatedConcept[@expirationDate]) then attribute iExpirationDate {$relatedConcept/@expirationDate} else (),
                            if ($relatedConcept[@versionLabel]) then attribute iVersionLabel {$relatedConcept/@versionLabel} else ()
                            ,
                            for $n in $relatedConcept/ancestor::dataset[1]/name
                            return
                                <datasetName>{$n/@*, $n/node()}</datasetName>
                        ) else ()
                        ,
                        $relatedOriginalConcept/name
                    }
                    </relationship>
            ) else (),
            if ($propertiesMap?valuedomain or $propertiesMap?valueDomain) then 
                for $valueDomain in $originalConcept/valueDomain
                return
                    <valueDomain>
                    {
                        $valueDomain/@*, 
                        $valueDomain/conceptList,
                        $valueDomain/property[@*[string-length() gt 0]]
                        ,
                        for $ex in $valueDomain/example
                        return
                            <example type="{($ex/@type, 'neutral')[1]}">{$ex/@caption, $ex/node()}</example>
                    }
                    </valueDomain>
             else ()
            ,
            if ($concept[contains]) then ( (: don't venture into potential circular references :) ) else (
                for $c in $concept/concept
                return utillib:conceptBasics($c, $propertiesMap)
            )
        }
        </concept>
};

(:~ Return live transaction concept based on id and optionally effectiveDate + transaction id and optionally effectiveDate. If an effectiveDate is empty, the latest version is returned
    
    @param $id              - required concept/@id
    @param $flexibility     - optional concept/@effectiveDate
    @param $transactionId   - required transaction/@id
    @param $transactionEd   - optional transaction/@effectiveDate
    @return exactly 1 concept or nothing if not found
    @since 2018-06-21
:)
declare function utillib:getTransactionConcept($id as xs:string, $flexibility as xs:string?, $transactionId as xs:string?, $transactionEd as xs:string?) as element(concept)* {
    utillib:getTransactionConcept($id, $flexibility, $transactionId, $transactionEd, (), (), ())
};

(:~ Return live transaction concept if param decorVersion is not a dateTime OR 
    compiled, archived/released DECOR transaction concept based on concept/@id|@effectiveDate and decor/@versionDate.
    Released/compiled matches could be present in multiple languages. Use the parameters @language to select the right one.
    
    @param $id              - required concept/@id
    @param $flexibility     - optional concept/@effectiveDate
    @param $transactionId   - required transaction/@id
    @param $transactionEd   - optional transaction/@effectiveDate
    @param $decorPrefixOrId - optional decor/project/@prefix or ./@id
    @param $decorRelease    - optional decor/@versionDate
    @param $decorLanguage   - optional decor/@language. Only relevant with parameter $decorVersion. Empty uses decor/project/@defaultLanguage, '*' selects all versions, e.g. 'en-US' selects the US English version (if available)
    Released/compiled matches could be present in multiple languages. Use the parameters @language to select the right one.
    @return exactly 1 live concept, or 1 or more archived DECOR version instances or nothing if not found
    @since 2015-04-29
:)
declare function utillib:getTransactionConcept($id as xs:string, $flexibility as xs:string?, $transactionId as xs:string?, $transactionEd as xs:string?, $decorPrefixOrId as xs:string?, $decorRelease as xs:string?, $decorLanguage as xs:string?) as element(concept)* {
    let $concepts               := 
        if (empty($transactionId)) then $setlib:colDecorData//concept[@ref = $id][ancestor::transaction]
        else utillib:getTransaction($transactionId, $transactionEd, $decorPrefixOrId, $decorRelease, $decorLanguage)//concept[@ref = $id]
    
    (: Note that we currently do not implement doing much with the concept effectivedate. In a normal dataset and hence in a normal transaction there will be only 1 version of a given concept so we should not really worry about getting 'the right version' :)
    return
        if ($concepts[@flexibility = $flexibility]) then $concepts[@flexibility = $flexibility][1] else
        if ($flexibility castable as xs:dateTime or $concepts[2]) then 
            for $concept in $concepts
            let $dsid           := $concept/ancestor::representingTemplate/@sourceDataset
            let $dsed           := $concept/ancestor::representingTemplate/@sourceDatasetFlexibility
            let $trdeed         := $concept/@flexibility
            group by $dsid, $dsed, $trdeed
            return (
                let $datasetConcept := utillib:getDatasetConcept($dsid, $dsed, $id, $trdeed, $decorPrefixOrId, $decorRelease, $decorLanguage)
                return
                    if ($flexibility castable as xs:dateTime) then if ($datasetConcept[@effectiveDate = $flexibility]) then $concept[1] else ()
                    else $concepts[not(@flexibility castable as xs:dateTime)] | $concepts[@flexibility = max($datasetConcept/xs:dateTime(@effectiveDate))]
            )
        else $concepts
};

(:~ Return zero or more concepts as is from a specific dataset

    @param $datasetId       - required dataset/@id
    @param $datasetEd       - optional dataset/@effectiveDate
    @param $id              - required concept/@id
    @param $flexibility     - optional concept/@effectiveDate
    @param $decorRelease    - optional decor/@versionDate
    @param $decorLanguage   - optional decor/@language. Only relevant with parameter $decorVersion. Empty uses decor/project/@defaultLanguage, '*' selects all versions, e.g. 'en-US' selects the US English version (if available)
    Released/compiled matches could be present in multiple languages. Use the parameters @language to select the right one.
    @return exactly 1 live concept, or 1 or more archived DECOR version instances or nothing if not found
    @since 2015-04-29
:)
declare function utillib:getDatasetConcept($datasetId as xs:string, $datasetEd as xs:string?, $id as xs:string, $flexibility as xs:string?, $decorPrefixOrId as xs:string?, $decorRelease as xs:string?, $decorLanguage as xs:string?) as element(concept)* {
    
    let $dataset                := utillib:getDataset($datasetId , $datasetEd, $decorPrefixOrId, $decorRelease, $decorLanguage)
    
    let $concepts               := 
        if ($flexibility castable as xs:dateTime) then $dataset//concept[@id = $id][@effectiveDate = $flexibility]
            else if ($flexibility) then (
                let $concepts   := $dataset//concept[@id = $id]
                return $concepts[@effectiveDate = string(max($concepts/xs:dateTime(@effectiveDate)))]
            )
            else $dataset//concept[@id = $id]
    
    return $concepts
};

(:~ Function to get a number of additional properties for a concept/inherit that helps a user understand what the inheritance is pointing to. 
    
    @param $inherit concept/inherit element expected to carry ref and in most cases effectiveDate
    @param $inheritConcept target concept of $inherit. If you already got that concept in the calling function, you may supply it, otherwise this function looks up the concept
    @param $originalConcept original concept of $inheritConcept. If you already got that concept in the calling function, you may supply it, otherwise this function looks up the concept, which MAY be the very same concept as $inheritConcept
    @return At the very least the properties already present on $contains are returned. If the target is found, additional properties are also included
:)
declare function utillib:conceptExpandedInherit($inherit as element(inherit), $inheritConcept as element(concept)?, $originalConcept as element(concept)?) as element(inherit) {
    utillib:conceptExpandedInherit($inherit, $inheritConcept, $originalConcept, map {})
};
declare function utillib:conceptExpandedInherit($inherit as element(inherit), $inheritConcept as element(concept)?, $originalConcept as element(concept)?, $oidnamemap as map(*)) as element(inherit) {
    
    let $inheritConcept         := if ($inheritConcept) then $inheritConcept else utillib:getConcept($inherit/@ref, $inherit/@effectiveDate)
    let $originalConcept        := if ($originalConcept) then $originalConcept else utillib:getOriginalForConcept($inheritConcept)
    
    return
    <inherit>
    {
        $inherit/@ref,
        $inherit/@effectiveDate
    }
    {
        if ($inheritConcept) then (
            $inheritConcept/ancestor::decor/project/@prefix
            ,
            (: datasetId, datasetStatusCode, datasetEffectiveDate, datasetExpirationDate, datasetVersionLabel :)
            for $att in $inheritConcept/ancestor::dataset/(@id, @effectiveDate, @statusCode, @expirationDate, @versionLabel)
            return attribute {'dataset' || upper-case(substring(name($att), 1, 1)) || substring(name($att), 2)} {$att}
            ,
            attribute iType {$originalConcept/@type}
            ,
            (: iStatusCode, iEffectiveDate, iExpirationDate, iVersionLabel :)
            for $att in $inheritConcept/(@statusCode, @effectiveDate, @expirationDate, @versionLabel)
            return attribute {'i' || upper-case(substring(name($att), 1, 1)) || substring(name($att), 2)} {$att}
            ,
            (: originalStatusCode, originalEffectiveDate, originalExpirationDate, originalVersionLabel :)
            if ($inheritConcept[@id = $originalConcept/@id][@effectiveDate = $originalConcept/@effectiveDate]) then () else (
                for $att in $originalConcept/(@id, @statusCode, @effectiveDate, @expirationDate, @versionLabel)
                return attribute {'original' || upper-case(substring(name($att), 1, 1)) || substring(name($att), 2)} {$att}
                ,
                attribute originalPrefix {$originalConcept/ancestor::decor/project/@prefix}
            )
            ,
            (: awkward inconsistency ... originally some places had @iddisplay and others @refdisplay ... add both to avoid breaking stuff :)
            let $iddisplay      := map:get($oidnamemap, $inherit/@ref)
            let $iddisplay      := if (empty($iddisplay)) then utillib:getNameForOID($inherit/@ref, $inherit/ancestor::decor/project/@defaultLanguage, $inheritConcept/ancestor::decor) else ($iddisplay)
            return attribute iddisplay {$iddisplay} | attribute refdisplay {$iddisplay}
            ,
            attribute localInherit {$inheritConcept/ancestor::decor/project/@prefix = $inherit/ancestor::decor/project/@prefix}
            ,
            let $currentExtra       :=
                for $currentChild in $inherit/../concept
                let $inheritChild   := $inheritConcept/concept[@id = $currentChild/inherit/@ref][@effectiveDate = $currentChild/inherit/@effectiveDate]
                let $inheritChild   := if ($inheritChild) then $inheritChild else for $c in $inheritConcept/concept return utillib:getOriginalForConcept($c)[@id = $currentChild/inherit/@ref][@effectiveDate = $currentChild/inherit/@effectiveDate]
                return if ($inheritChild) then () else $currentChild
             
            (: check if our original has any additional immediate child concepts that the current does not ... :)
            let $inheritExtra       :=
                for $inheritChild in $inheritConcept/concept
                let $currentChild   := $inherit/../concept/inherit[@ref = $inheritChild/@id][@effectiveDate = $inheritChild/@effectiveDate]
                let $currentChild   := if ($currentChild) then $currentChild else for $c in $inherit/../concept return utillib:getOriginalForConcept($c)[@id = $inheritChild/inherit/@ref][@effectiveDate = $inheritChild/inherit/@effectiveDate]
                return if ($currentChild) then () else $inheritChild
            
            return
                if ($currentExtra | $inheritExtra) then (
                    attribute inheritanceIssues {true()},
                    attribute inheritExtraConcepts {count($inheritExtra)},
                    attribute currentExtraConcepts {count($currentExtra)}
                )
                else ()
        ) 
        else attribute linkedartefactmissing {true()}
        ,
        $inherit/localname
    }
    </inherit>
};

(:~ Recursive function for retrieving the basic concept info for a concept hierarchy in the context of a representingTemplate.
   Adds @absent='true' to concepts not in representingTemplate.
   Used for creating dataset navigation and  by transaction editor
   In a number of cases like RetrieveTransaction and template mapping we do not care about absent concepts to just omit those when $fullTree=false()
   Note: only active concepts are traversed. A concept with an absent parent is not retrieved. This situation should never occur.
:)
declare function utillib:transactionConceptBasics($concept as element(concept), $representingTemplate as element(representingTemplate), $fullTree as xs:boolean, $defaultLanguage as xs:string, $propertiesMap as map(*)?) as element(concept)? {

    let $originalConcept              := utillib:getOriginalForConcept($concept)
    
    let $matchingConcept              := $representingTemplate/concept[@ref = $concept/@id]
    let $matchingConcept              := if ($matchingConcept[@flexibility]) then $matchingConcept[@flexibility = $concept/@effectiveDate][1] else $matchingConcept[1]
    
    let $containedTransaction         := $matchingConcept/containedTransaction
    
    (: At minimum there is a top level containedConcept that matches the contains concept of the parent :)
    (: originalConcept might not be the one that 'our' concept refers to through contains, as that contained concept might be an inherit/contains of some other concept :)
    let $overridingConcept            := $containedTransaction/containedConcept[@ref = $concept/contains/@ref]
    let $overridingConcept            := if ($overridingConcept[@flexibility]) then $overridingConcept[@flexibility = $concept/contains/@flexibility][1] else $overridingConcept[1]

    return
        if ($matchingConcept or $fullTree) then (
            
            let $isMandatory    := $matchingConcept/@isMandatory='true'
            let $isConditional  := $matchingConcept/@conformance='C'
            let $conditions     := 
                
                if ($overridingConcept) then () else (
                    if ($isConditional) then  utillib:prepareConceptCondition($matchingConcept/condition, $defaultLanguage) else ()
                )
            
            let $enableWhen     := if (empty($overridingConcept) and ($isConditional or $matchingConcept[@enableBehavior])) then $matchingConcept/enableWhen else ()
            
            return 
                <concept>
                {
                    (:useful for targeted nagivation in the tree. alternative is keeping @id/@effectiveDate together all the time:)
                    attribute navkey {util:uuid()},
                    $originalConcept/@type,
                    $concept/(@* except (@type | @ref | @flexibility | @navkey))
                    ,
                    if ($matchingConcept) then ((:purposefully do not add anything here!!:)) else (attribute absent {'true'})
                    ,
                    if ($overridingConcept) then () else utillib:buildCardinalityAttributes($matchingConcept, $isMandatory)/@*
                    ,
                    $concept/inherit,
                    $concept/contains,
                    $originalConcept/name,
                    $originalConcept/synonym,
                    if ($propertiesMap?desc) then $originalConcept/desc else (),
                    if ($propertiesMap?source) then $originalConcept/source else (),
                    if ($propertiesMap?rationale) then $originalConcept/source else (),
                    if ($propertiesMap?comment) then $concept[inherit | contains]/comment[.//text()] | $originalConcept/comment else (),
                    if ($propertiesMap?property) then $originalConcept/property else $originalConcept/property[@name = 'Keyword'],
                    if ($propertiesMap?relationship) then (
                        for $node in $originalConcept/relationship
                        let $relatedConcept           := utillib:getConcept($node/@ref, $node/@flexibility)
                        let $relatedOriginalConcept   := utillib:getOriginalForConcept($relatedConcept)
                        return
                            <relationship>
                            {
                                $node/@type, $node/@ref, $node/@flexibility, $node/@refdisplay,
                                $relatedConcept/ancestor::decor/project/@prefix,
                                if ($relatedConcept) then (
                                    attribute datasetId {$relatedConcept/ancestor::dataset/@id},
                                    attribute datasetEffectiveDate {$relatedConcept/ancestor::dataset/@effectiveDate},
                                    attribute datasetStatusCode {$relatedConcept/ancestor::dataset/@statusCode},
                                    if ($relatedConcept/ancestor::dataset[@expirationDate]) then attribute datasetExpirationDate {$relatedConcept/ancestor::dataset/@expirationDate} else (),
                                    if ($relatedConcept/ancestor::dataset[@versionLabel]) then attribute datasetVersionLabel {$relatedConcept/ancestor::dataset/@versionLabel} else (),
                                    attribute iType {$relatedOriginalConcept/@type}, 
                                    attribute iStatusCode {$relatedConcept/@statusCode}, 
                                    attribute iEffectiveDate {$relatedConcept/@effectiveDate},
                                    if ($relatedConcept[@expirationDate]) then attribute iExpirationDate {$relatedConcept/@expirationDate} else (),
                                    if ($relatedConcept[@versionLabel]) then attribute iVersionLabel {$relatedConcept/@versionLabel} else ()
                                    ,
                                    for $n in $relatedConcept/ancestor::dataset[1]/name
                                    return
                                        <datasetName>{$n/@*, $n/node()}</datasetName>
                                ) else ()
                                ,
                                $relatedOriginalConcept/name
                            }
                            </relationship>
                    ) else (),
                    if ($propertiesMap?valuedomain or $propertiesMap?valueDomain) then
                        for $valueDomain in $originalConcept/valueDomain
                        return
                            <valueDomain>
                            {
                                $valueDomain/@*, 
                                $valueDomain/conceptList,
                                $valueDomain/property[@*[string-length() gt 0]]
                                ,
                                for $ex in $valueDomain/example
                                return <example type="{($ex/@type, 'neutral')[1]}">{$ex/@caption, $ex/node()}</example>
                            }
                            </valueDomain>
                    else ()
                    ,
                    if ($overridingConcept) then () else (
                        $matchingConcept/obligation,
                        $matchingConcept/context,
                        $conditions,
                        $enableWhen
                    )
                    ,
                    $matchingConcept/terminologyAssociation,
                    $matchingConcept/additionalAssociation,
                    $matchingConcept/identifierAssociation
                    ,
                    (: cardinality, enableBehavior, context, condition and enableWhen is determined and displayed in contained transactions :)
                    if ($containedTransaction) then
                        let $cConcept   := utillib:getConcept($concept/contains/@ref, $concept/contains/@flexibility)
                        return utillib:containedTransactionBasics($representingTemplate, $containedTransaction, $cConcept, $defaultLanguage, true(), $matchingConcept/@ref) 
                    else()
                    ,
                    if ($concept[contains]) then ( (: don't venture into potential circular references :) ) else (
                        $concept/concept ! utillib:transactionConceptBasics(., $representingTemplate, $fullTree, $defaultLanguage, $propertiesMap)
                    )
                }
                </concept>
        ) else ()
};

(:~ Function for getting the included transaction in the representingTemplate of a transaction (building block) 

    @param $containedTransaction is the containedTransaction element in the transaction dataset tree we are returning
    @param $originalConcept is the dataset concept that the parent of our containedTransaction is pointing to (contains) and so the first concept that we need in $containedTransaction
    @param $defaultLanguage is the language we are working with in this context
    @param $nextLevel tells us whether to stop after processing this level or not
    @param $path tell us the path so far as a string of / separated concept ids 
:)

declare function utillib:containedTransactionBasics($representingTemplatesSoFar as element(representingTemplate)*, $containedTransaction as element(containedTransaction), $originalConcept as element(concept), $defaultLanguage as xs:string, $nextLevel as xs:boolean, $path as xs:string?) as element(containedTransaction)? {
    utillib:containedTransactionBasics($representingTemplatesSoFar, $containedTransaction, $containedTransaction, $originalConcept, $defaultLanguage, $nextLevel, $path, 0)
};
declare function utillib:containedTransactionBasics($representingTemplatesSoFar as element(representingTemplate)*, $containedTransactionSoFar as element(containedTransaction)*, $containedTransaction as element(containedTransaction), $originalConcept as element(concept), $defaultLanguage as xs:string, $nextLevel as xs:boolean, $path as xs:string?, $circulairLevel as xs:integer?) as element(containedTransaction)? {
    
    let $originalTransaction    := utillib:getTransaction($containedTransaction/@ref, $containedTransaction/@flexibility)
    
    let $representingTemplate   := $originalTransaction/representingTemplate

    let $originalDataset        := 
        if ($originalTransaction) then utillib:getDataset($representingTemplate/@sourceDataset, $representingTemplate/@sourceDatasetFlexibility) else ()
    
    (: we only want the conceptTree from the top level containedConcept - we get only the datasetConcept from the originalConcept the containedConcept is based on :)
    let $containedConceptTree           :=
        $originalDataset//concept[@id = $originalConcept/@id][@effectiveDate = $originalConcept/@effectiveDate] !
        utillib:containedConceptBasics($representingTemplatesSoFar, ., $representingTemplate, $containedTransactionSoFar, $containedTransaction, $defaultLanguage, $nextLevel, $path, $circulairLevel) 
    
    return
        <containedTransaction>
        {
            $containedTransaction[last()]/@ref,
            $containedTransaction[last()]/@flexibility,
            if ($originalTransaction) then (
                for $attr in $originalTransaction/(@* except (@ident | @url))
                return
                    attribute {'transaction' || upper-case(substring(local-name($attr), 1, 1)) || substring(local-name($attr), 2)} {$attr}
                ,
                if ($originalTransaction/ancestor::cacheme) then (
                    attribute ident {$originalTransaction/ancestor::cacheme/@bbrident},
                    attribute url {$originalTransaction/ancestor::cacheme/@bbrurl}
                ) else (           
                    attribute ident {$originalTransaction/ancestor::decor/project/@prefix},
                    attribute url {utillib:getServerURLServices()}
                )
                ,
                if ($originalTransaction/@refdisplay) then () else (
                    attribute refdisplay {utillib:getNameForOID($containedTransaction/@ref, (), $originalTransaction/ancestor::decor)}
                )
                ,
                $originalTransaction/name,
                $originalTransaction/desc,
                
                $containedConceptTree

            )
            else attribute linkedartefactmissing {true()}
        }
        </containedTransaction>
};

declare %private function utillib:containedTransactionFull($representingTemplatesSoFar as element(representingTemplate)*, $containedTransaction as element(containedTransaction), $originalConcept as element(concept), $language as xs:string, $nextLevel as xs:boolean, $xpathDoc as node()?, $fullTree as xs:boolean, $oidnamemap as item()?) as element(containedTransaction)? {
    utillib:containedTransactionFull($representingTemplatesSoFar, $containedTransaction, $containedTransaction, $originalConcept, $language, $nextLevel, 0, $xpathDoc, $fullTree, $oidnamemap)
};
declare %private function utillib:containedTransactionFull($representingTemplatesSoFar as element(representingTemplate)*, $containedTransactions as element(containedTransaction)*, $containedTransaction as element(containedTransaction), $originalConcept as element(concept), $language as xs:string, $nextLevel as xs:boolean, $circulairLevel as xs:integer?, $xpathDoc as node()?, $fullTree as xs:boolean, $oidnamemap as item()?) as element(containedTransaction)? {
    
    let $originalTransaction    := utillib:getTransaction($containedTransaction/@ref, $containedTransaction/@flexibility)
    
    let $representingTemplate   := $originalTransaction/representingTemplate

    let $originalDataset        := 
        if ($originalTransaction) then utillib:getDataset($representingTemplate/@sourceDataset, $representingTemplate/@sourceDatasetFlexibility) else ()
    
    let $decor                  := $originalTransaction/ancestor::decor
    let $datasetDecor           := $originalDataset/ancestor::decor

    let $name                   := 
        switch ($language)
        case '*' return $originalTransaction/name
        default return ($originalTransaction/name[@language = $language][1], <name language="{$language}">{$originalTransaction/name[1]/node()}</name>)[1]
    
    let $desc                   :=
        switch ($language)
        case '*' return $originalTransaction/desc
        default return ($originalTransaction/desc[@language = $language][1], <desc language="{$language}">{$originalTransaction/desc[1]/node()}</desc>)[1]       
            
    (: build map of oid names. is more costly when you do that deep down :)
    let $oidnamemap             := (($oidnamemap), utillib:buildOidNameMap($originalTransaction, $originalDataset, $language, $decor, $fullTree))[1]
    let $concept                := $originalDataset//concept[@id = $originalConcept/@id][@effectiveDate = $originalConcept/@effectiveDate]
    let $conceptnamemap         := utillib:buildConceptNameMap($concept, $language)            
    let $xpaths                 := if ($xpathDoc) then $xpathDoc//transactionXpaths[@ref = $originalTransaction/@id][1] else ()
    
    (: we only want the conceptTree from the top level containedConcept - we get only the datasetConcept from the originalConcept the containedConcept is based on :)
    let $containedConceptTree           :=
        $concept !
        utillib:containedConceptFull($datasetDecor, $representingTemplatesSoFar, ., $representingTemplate, $containedTransactions, $containedTransaction, $language, $nextLevel, $circulairLevel, $xpaths, (), $fullTree, $oidnamemap, $conceptnamemap) 
    
    return
        <containedTransaction>
        {
            $containedTransaction[last()]/@ref,
            $containedTransaction[last()]/@flexibility,
            if ($originalTransaction) then (
                utillib:buildTransactionAttributes($originalTransaction, $decor, $language, $oidnamemap)/@* ,
                $decor/project/@defaultLanguage,
                attribute shortName {utillib:shortName($name[1])}
                ,
                if ($originalTransaction/ancestor::cacheme) then (
                    attribute ident {$originalTransaction/ancestor::cacheme/@bbrident},
                    attribute url {$originalTransaction/ancestor::cacheme/@bbrurl}
                ) else (           
                    attribute ident {$originalTransaction/ancestor::decor/project/@prefix},
                    attribute url {utillib:getServerURLServices()}
                )
                ,
                $name,
                $desc,
                $originalTransaction/publishingAuthority,
                $originalTransaction/property,
                $originalTransaction/copyright,
                $containedConceptTree

            )
            else attribute linkedartefactmissing {true()}
        }
        </containedTransaction>
};


(:~ Recursive function for retrieving the basic containedConcept info for a concept hierarchy in the context of a containedTransaction buildingblock within a representingTemplate.
    Used for the transaction editor
:)
declare %private function utillib:containedConceptBasics($representingTemplatesSoFar as element(representingTemplate)*, $concept as element(concept), $representingTemplate as element(representingTemplate), $containedTransactionsSoFar as element(containedTransaction)*, $containedTransaction as element(containedTransaction), $language as xs:string, $nextLevel as xs:boolean, $path as xs:string?, $circulairLevel as xs:integer?) as element(containedConcept)? {

    (: start at the beginning of the transaction concept - the original one got from the last containedTransaction we found :)
    let $originalTransactionConcept := $representingTemplate/concept[@ref = $concept/@id]
    let $originalTransactionConcept := if ($originalTransactionConcept[@flexibility]) then $originalTransactionConcept[@flexibility = $concept/@effectiveDate][1] else $originalTransactionConcept[1]
    
    (: if no $originalTransactionConcept is there we can stop at once   :)
    return if (empty($originalTransactionConcept)) then () else (
        
        (: originalConcept might not be the one that 'our' concept refers to through contains, as that contained concept might be an inherit/contains of some other concept :)
        let $originalConcept            := utillib:getOriginalForConcept($concept)
        let $containedConcept           := utillib:buildContainedConcept($originalTransactionConcept, $originalConcept, $representingTemplatesSoFar, $concept, $containedTransactionsSoFar, $containedTransaction, $language, $nextLevel, $path, $circulairLevel)
        let $nextContainedTransaction   := $originalTransactionConcept/containedTransaction

        return    
            <containedConcept>
            {
                $containedConcept/@*,
                (: copy all attributes and elements of the original (overriding) containsConcept element :)
                if ($containedConcept/@isOverride = true()) then (
                    $containedConcept/finalConcept/@*,
                    $containedConcept/finalConcept/*
                )
                else ()
                ,
                (: finally put here the name of the original concept :)
                $originalConcept/name,
                $concept/contains,
                $containedConcept/(* except (associations | overrides))
                ,
                (: nextLevel - from here we only go one level deep down for a contained transaction (false) or we go all the way deep down (true) :)
                if ($nextContainedTransaction and $nextLevel) then (
                    let $cConcept           := utillib:getConcept($concept/contains/@ref, $concept/contains/@flexibility)
                    let $path               := $path || '/' || $originalTransactionConcept/@ref
                    let $overrideNextLevel  := if ($representingTemplatesSoFar/concept[@ref = $containedTransaction/containedConcept/@ref]) then false() else $nextLevel
                    return utillib:containedTransactionBasics(($representingTemplatesSoFar | $representingTemplate), ($containedTransactionsSoFar | $nextContainedTransaction), $nextContainedTransaction, $cConcept, $language, $overrideNextLevel, $path, $circulairLevel) 
                ) else()
                ,
                (: also top level concept is given for next level containedTransaction :)
                $concept/concept ! utillib:containedConceptBasics($representingTemplatesSoFar, ., $representingTemplate, $containedTransactionsSoFar, $containedTransaction, $language, $nextLevel, $path, $circulairLevel) 
             
            }
            </containedConcept>
    ) 
};

(:~ Recursive function for retrieving the basic containedConcept info for a concept hierarchy in the context of a containedTransaction buildingblock within a representingTemplate.
    Used for fullDataSetTree
:)
declare %private function utillib:containedConceptFull($decor as element(decor), $representingTemplatesSoFar as element(representingTemplate)*, $concept as element(concept), $representingTemplate as element(representingTemplate), $containedTransactionsSoFar as element(containedTransaction)*, $containedTransaction as element(containedTransaction), $language as xs:string, $nextLevel as xs:boolean, $circulairLevel as xs:integer?, $xpaths as node()?, $parentXpath as xs:string?, $fullTree as xs:boolean, $oidnamemap as item()?, $conceptnamemap as item()?) as element(containedConcept)? {

    (: start at the beginning of the transaction concept - the original one got from the last containedTransaction we found :)
    let $originalTransactionConcept := $representingTemplate/concept[@ref = $concept/@id]
    let $originalTransactionConcept := if ($originalTransactionConcept[@flexibility]) then $originalTransactionConcept[@flexibility = $concept/@effectiveDate][1] else $originalTransactionConcept[1]
    
    (: if no $originalTransactionConcept is there we can stop at once   :)
    return if (empty($originalTransactionConcept)) then () else (
        
        (: originalConcept might not be the one that 'our' concept refers to through contains, as that contained concept might be an inherit/contains of some other concept :)
        let $originalConcept        := utillib:getOriginalForConcept($concept)
        
        (: STEP 1:first get our basic information and collecting override details and so :)
        let $containedConcept       := utillib:buildContainedConcept($originalTransactionConcept, $originalConcept, $representingTemplatesSoFar, $concept, $containedTransactionsSoFar, $containedTransaction, $language, $nextLevel, (), $circulairLevel)
        let $nextContainedTransaction   := $originalTransactionConcept/containedTransaction

        (: STEP2: now collect everything for the compile :)

        (: build map of oid names. is more costly when you do that deep down :)
        let $oidnamemap             := ($oidnamemap, utillib:buildOidNameMap($concept//@id | $concept//@ref, $language, $decor))[1]

        let $conceptContains        := utillib:buildConceptContains($concept, $originalConcept, (), $oidnamemap)
        let $shortName              := utillib:buildShortName($concept, $language, $conceptnamemap)
        let $xpathRow               := if ($xpaths) then utillib:buildXpathRow($concept, $xpaths, $parentXpath) else ()
        let $conceptAssociations    := ($containedConcept/associations, utillib:getConceptAssociations($originalTransactionConcept, $originalConcept, false(), 'normal', true(), $language))[1]

        let $valueDomainSets        := utillib:buildValueDomainSets($decor, $originalConcept, $conceptAssociations, $language)
        
        let $iddisplay              := if ($concept[@id]) then ($concept/@iddisplay, map:get($oidnamemap, $concept/@id), utillib:getNameForOID($concept/@id, $language, $decor))[1] else ()
        let $refdisplay             := if ($concept[@ref]) then ($concept/@refdisplay, map:get($oidnamemap, $concept/@ref), utillib:getNameForOID($concept/@ref, $language, $decor))[1] else ()
        
        return    
            <containedConcept>
            {
                (: attributes from concept except @type from originalConcept and @navkey which is irrelevant here :)
                $containedConcept/@ref,
                $containedConcept/@flexibility,
                $concept/(@* except (@navkey | @ref | @flexibility | @type | @minimumMultiplicity | @maximumMultiplicity | @conformance | @isMandatory | @shortName | @iddisplay | @refdisplay))[not(. = '')], 
                $originalConcept/@type,
                if ($concept[@id]) then attribute iddisplay {$iddisplay} else if ($concept[@ref]) then attribute refdisplay {$refdisplay} else (),
                (: Move shortName to concept, but keep in implementation (at least for a while) for backward compatibility :)
                if ($shortName) then attribute shortName {$shortName} else ()
                ,
                if ($concept/contains and $originalTransactionConcept/containedTransaction) then () else (
                    $containedConcept/@isOverride,
                    $containedConcept/@overrideTransactionId,
                    $containedConcept/finalConcept/@*,
                    utillib:buildObligations($containedConcept/finalConcept, $language)
                    ,
                    switch ($language)
                    case '*' return $containedConcept/finalConcept/context 
                    default return ($containedConcept/finalConcept/context[@language = $language], $containedConcept/finalConcept/context)[1]
                    ,
                    $containedConcept/finalConcept/conditions ! utillib:buildCondition(., $language),
                    $containedConcept/finalConcept/enableWhen,
                    if ($containedConcept/@isOverride = true()) then  $containedConcept/(* except associations) else ()
                )
                ,
                utillib:buildImplementation($shortName, $xpathRow, $originalConcept)[@* | *]
                ,
                $conceptContains
                ,
                if ($originalConcept) then (
                    switch ($language)
                    case '*' return (
                         $originalConcept/name[.//text()],
                         $originalConcept/synonym[.//text()],
                         $originalConcept/desc[.//text()],
                         $originalConcept/source[.//text()],
                         $originalConcept/rationale[.//text()],
                         $originalConcept/comment[.//text()]
                     )
                     default return (
                         ($originalConcept/name[@language = $language][.//text()][1], <name language="{$language}">{$originalConcept/name[.//text()][1]/node()}</name>)[1],
                         $originalConcept/synonym[@language = $language][.//text()],
                         ($originalConcept/desc[@language = $language][.//text()][1], <desc language="{$language}">{$originalConcept/desc[.//text()][1]/node()}</desc>)[1],
                         $originalConcept/source[@language = $language][.//text()][1],
                         $originalConcept/rationale[@language = $language][.//text()][1],
                         $originalConcept/comment[@language = $language][.//text()]
                    )
                ) else ()
                ,
                switch ($language)
                case '*' return $concept/comment[.//text()] 
                default return $concept/comment[@language = $language][.//text()] 
                ,
                if ($originalConcept) then (
                    utillib:buildProperties($concept, $originalConcept),
                    utillib:buildRelationships($originalConcept, $oidnamemap),
                    utillib:buildFinalRelationship($concept, $originalConcept, $conceptContains, $oidnamemap)
                    ,
                    switch ($language)
                    case '*' return $originalConcept/operationalization[.//text()] 
                    default return $originalConcept/operationalization[@language = $language][.//text()][1]
                ) else ()
                ,
                $valueDomainSets,
                utillib:buildAssociations($conceptAssociations, $valueDomainSets)
                , 
                
                (: nextLevel - from here we only go one level deep down for a contained transaction (false) or we go all the way deep down (true) :)
                if ($nextContainedTransaction and $nextLevel) then (
                    let $cConcept           := utillib:getConcept($concept/contains/@ref, $concept/contains/@flexibility)
                    let $xpathDoc           := $xpaths/ancestor::xpaths
                    let $overrideNextLevel  := if ($representingTemplatesSoFar/concept[@ref = $containedTransaction/containedConcept/@ref]) then false() else $nextLevel
                    return utillib:containedTransactionFull(($representingTemplatesSoFar | $representingTemplate), ($containedTransactionsSoFar | $nextContainedTransaction), $nextContainedTransaction, $cConcept, $language, $overrideNextLevel, $circulairLevel, $xpathDoc, $fullTree, $oidnamemap) 
                ) else()
                ,
                (: also top level concept is given for next level containedTransaction :)
                let $conceptnamemapChild    := utillib:buildConceptNameMap($concept/concept, $language)
                return $concept/concept ! utillib:containedConceptFull($decor, $representingTemplatesSoFar, ., $representingTemplate, $containedTransactionsSoFar, $containedTransaction, $language, $nextLevel, $circulairLevel, $xpaths, $xpathRow/@xpath, $fullTree, $oidnamemap, $conceptnamemapChild) 
            }
            </containedConcept>
    ) 
};

declare function utillib:representingTemplateBasics($representingTemplate as element(representingTemplate)?, $templatemap as map(*)?, $doContents as xs:boolean) as element(representingTemplate)? {
    
    let $dataset                := if ($representingTemplate/@sourceDataset) then utillib:getDataset($representingTemplate/@sourceDataset, $representingTemplate/@sourceDatasetFlexibility) else ()
    let $template               := if ($representingTemplate[@ref]) then map:get($templatemap, concat($representingTemplate/@ref, $representingTemplate/@flexibility[. castable as xs:dateTime])) else ()
    let $questionnaire          := if ($representingTemplate/@representingQuestionnaire) then utillib:getQuestionnaire($representingTemplate/@representingQuestionnaire, $representingTemplate/@representingQuestionnaireFlexibility) else ()
    
    return
        <representingTemplate>
        {
            $representingTemplate/@sourceDataset,
            $representingTemplate/@sourceDatasetFlexibility,
            $representingTemplate/@ref,
            $representingTemplate/@flexibility,
            $representingTemplate/@representingQuestionnaire,
            $representingTemplate/@representingQuestionnaireFlexibility,
            if ($template) then (
                attribute templateId {$template/(@id|@ref)},
                attribute templateDisplayName {($template/@displayName, $template/@name)[not(. = '')][1]},
                for $att in $template/(@effectiveDate, @statusCode, @versionLabel, @expirationDate, @officialReleaseDate, @ident, @url, @canonicalUri)
                (:E.g.: attribute templateEffectiveDate {$template/@effectiveDate} :)
                return attribute {'template' || upper-case(substring(local-name($att), 1, 1)) || substring(local-name($att), 2)} {$att}
            ) else ()
            ,
            for $att in $dataset/(@effectiveDate, @statusCode, @versionLabel, @expirationDate, @officialReleaseDate, @ident, @url, @canonicalUri)
            (:E.g.: attribute sourceDatasetEffectiveDate {$dataset/@effectiveDate} :)
            return  attribute {'sourceDataset' || upper-case(substring(local-name($att), 1, 1)) || substring(local-name($att), 2)} {$att}
            ,
            for $att in $questionnaire/(@effectiveDate, @statusCode, @versionLabel, @expirationDate, @officialReleaseDate, @ident, @url, @canonicalUri)
            (:E.g.: attribute questionnaireEffectiveDate {$questionnaire/@effectiveDate} :)
            return attribute {'questionnaire' || upper-case(substring(local-name($att), 1, 1)) || substring(local-name($att), 2)} {$att}
            ,
            for $node in $dataset/name
            return <sourceDatasetName>{$node/@*, $node/node()}</sourceDatasetName>
            ,
            for $node in $questionnaire/name
            return <questionnaireName>{$node/@*, $node/node()}</questionnaireName>
            ,
            if ($doContents) then $representingTemplate/node() else ()
        }
        </representingTemplate>
};

declare function utillib:buildConceptNameMap($conceptset as element(concept)*, $language as xs:string?) as item() {
    
    map:merge(
        for $c in $conceptset
        let $oc         := utillib:getOriginalForConcept($c)
        let $cname      := $oc/name[@language = $language][.//text()]
        let $cname      := if ($cname) then $cname else <name language="{$language}">{$oc/name[.//text()][1]/node()}</name>
        let $shortName  := utillib:shortName($cname)
        return  map:entry($c/@id, $shortName)
    )
};

declare function utillib:buildCardinalityAttributes($concept as element()?, $isMandatory as xs:boolean?) as element(attributes) {
    
    <attributes>
    {
        attribute minimumMultiplicity {if ($concept) then utillib:getMinimumMultiplicity($concept) else ('0')},
        attribute maximumMultiplicity {if ($concept) then utillib:getMaximumMultiplicity($concept) else ('*')},
        if ($isMandatory) then attribute conformance {'M'} else $concept/@conformance[not(. ='')],
        attribute isMandatory {$isMandatory},
        if ($concept/@enableBehavior) then attribute enableBehavior {$concept/@enableBehavior} else ()
    }
    </attributes>
};

declare function utillib:buildCondition($condition as element(condition), $language as xs:string) as element(condition) {
    
    <condition>
    {
        $condition/@*,
        switch ($language)
            case '*' return $condition/desc 
            default return ($condition/desc[@language = $language], $condition/desc)[1]
    }
    </condition>
};

declare function utillib:buildTransactionConcept($transactionConcept as element()?, $language as xs:string) as element(concept)? {

    if ($transactionConcept) then (
        let $isMandatory     := $transactionConcept/@isMandatory = 'true'
        let $isConditional   := $transactionConcept/@conformance = 'C'
       
        return 
            <concept>
            {
                utillib:buildCardinalityAttributes($transactionConcept, $isMandatory)/@*
                ,
                utillib:prepareConceptObligation($transactionConcept/obligation),
                $transactionConcept/context[not(. ='')] ! utillib:parseNode(.),
                if ($isConditional) then utillib:prepareConceptCondition($transactionConcept/condition, $language) else (),
                if (($isConditional or $transactionConcept[@enableBehavior])) then 
                    $transactionConcept/enableWhen ! utillib:prepareConceptConditionEnableWhen(., $language)
                else (),
                $transactionConcept/terminologyAssociation[@conceptId] ! utillib:prepareTerminologyAssociationForUpdate(., true()),
                $transactionConcept/additionalAssociation[@conceptId] ! utillib:prepareAdditionalAssociationForUpdate(., true()),
                $transactionConcept/identifierAssociation[@conceptId] ! utillib:prepareIdentifierAssociationForUpdate(., true())
            }
            </concept>
        )
        else ()
};

declare function utillib:prepareRepresentingTemplateConcept($concept as element(concept), $dataset as element(dataset)?, $defaultLanguage as xs:string) as item()* {
    
    let $deid                   := ($concept/@ref, $concept/@id)[not(. = '')][1]
    let $datasetConcept         := $dataset//concept[@id = $deid]
    let $originalConcept        := utillib:getOriginalForConcept($datasetConcept[1])
    let $deed                   := ($datasetConcept/@effectiveDate, $concept/@flexibility, $concept/@effectiveDate)[not(. = '')][1]
    let $containedTransaction   := $concept/containedTransaction
    
    return (
        <concept>
        {
            attribute ref {$deid},
            if ($deed) then attribute flexibility {$deed} else (),
            (: to prevent ambiguity - cardinality is determined from containedTransaction :)   
            if ($concept/containedTransaction) then () else (
                utillib:prepareCardinalityAttributes($concept)/@*,
                if ($concept[@conformance = 'M']) then attribute isMandatory {'true'} else $concept/@isMandatory[. = 'true'],
                $concept/@enableBehavior
            ),
            comment {concat($originalConcept/@type, ' ', tokenize($deid,'\.')[last()], ' :: ', $originalConcept/name[1])}
            ,
            (: to prevent ambiguity - containedTransaction with overrides in containedConcepts is leading :)
            if ($containedTransaction) then utillib:prepareContainedTransaction($containedTransaction, $concept, $defaultLanguage) 
            else ( 
                utillib:prepareConceptObligation($concept/obligation),
                $concept/context[.//text()[not(normalize-space() = '')]] ! utillib:parseNode(.)
                ,
                if ($concept[@conformance = 'C']) then (
                    utillib:prepareConceptCondition($concept/condition, $defaultLanguage),
                    utillib:prepareConceptConditionEnableWhen($concept/enableWhen, $defaultLanguage)
                ) 
                else ()
                ,
                $concept/terminologyAssociation[@conceptId] ! utillib:prepareTerminologyAssociationForUpdate(., true()),
                $concept/additionalAssociation[@conceptId] ! utillib:prepareAdditionalAssociationForUpdate(., true()),
                $concept/identifierAssociation[@conceptId] ! utillib:prepareIdentifierAssociationForUpdate(., true())
            )
        }
        </concept>
        ,
        $concept/concept[not(@absent = 'true')] ! utillib:prepareRepresentingTemplateConcept(., $dataset, $defaultLanguage)
    )
};

declare %private function utillib:prepareConceptObligation($obligations as element(obligation)*) as element(obligation)* {
    (: purify obligation :)
    for $obligation in $obligations[code/@code[matches(normalize-space(), '^\S+$')]]
    return
    <obligation>
    {
        $obligation/@applicableNumber[. castable as xs:positiveInteger],
        for $node in $obligation/name return utillib:parseNode($node),
        for $node in $obligation/desc return utillib:parseNode($node),
        for $node in $obligation/code return utillib:prepareValueCodeTypeForUpdate($node),
        for $node in $obligation/actor[@ref[utillib:isOid(.)]] return <actor>{$node/@ref}</actor>,
        for $node in $obligation/usage return utillib:prepareValueUsageContextTypeForUpdate($node)
    }
    </obligation>
};

declare function utillib:prepareConceptCondition($conditions as element(condition)*, $defaultLanguage as xs:string) as element(condition)* {
    (: purify condition :)
    for $condition in $conditions
    return
    <condition>
    {
        switch ($condition/@conformance)
        case 'NP' return (
            attribute minimumMultiplicity {0}, 
            attribute maximumMultiplicity {0}, 
            attribute conformance {'NP'}
        )
        case 'C' return  ((:$condition/@conformance:) (: not logically possible :))
        default return   (
            $condition/@minimumMultiplicity[matches(., '^(\?|0|([1-9]\d*))$')], 
            $condition/@maximumMultiplicity[matches(., '^(\?|\*|0|([1-9]\d*))$')], 
            $condition/@conformance[. = ('R', 'C', 'NP')]
        )
        ,
        if ($condition[@conformance = 'M']) then attribute isMandatory {'true'} else $condition/@isMandatory,
        utillib:prepareFreeFormMarkupWithLanguageForUpdate($condition/desc)
        ,
        (: back in 'the old days' we did not have a potential multi lingual desc element under condition but just text :)
        if ($condition[*] | $condition[string-length() = 0]) then () else <desc language="{$defaultLanguage}">{data($condition)}</desc>
    }
    </condition>
};

declare function utillib:prepareConceptConditionEnableWhen($enableWhens as element(enableWhen)*, $defaultLanguage as xs:string) as element(enableWhen)* {
    (: purify enableWhen :)
    for $enableWhen in $enableWhens
    return
    <enableWhen>
    {
        $enableWhen/@id,
        $enableWhen/@question,
        $enableWhen/@operator,
        utillib:prepareValueQuantityTypeForUpdate($enableWhen/answerQuantity),
        utillib:prepareValueBooleanTypeForUpdate($enableWhen/answerBoolean),
        utillib:prepareValueDecimalTypeForUpdate($enableWhen/answerDecimal),
        utillib:prepareValueIntegerTypeForUpdate($enableWhen/answerInteger),
        utillib:prepareValueDateTypeForUpdate($enableWhen/answerDate),
        utillib:prepareValueDateTimeTypeForUpdate($enableWhen/answerDateTime),
        utillib:prepareValueTimeTypeForUpdate($enableWhen/answerTime),
        utillib:prepareValueStringTypeForUpdate($enableWhen/answerString),
        utillib:prepareValueCodingTypeForUpdate($enableWhen/answerCoding)
    }
    </enableWhen>
};

declare function utillib:prepareContainedTransaction($containedTransaction as element(containedTransaction), $concept as element(), $defaultLanguage as xs:string) as item()* {

     let $originalTransaction    := utillib:getTransaction($containedTransaction/@ref, $containedTransaction/@flexibility)

     return
        <containedTransaction>
        {
           $containedTransaction/@ref[not(. = '')],
           $containedTransaction/@flexibility[not(. = '')],
           (: let's be sure that the containedConcept override is made in the transaction/representingTemplate where the user is editing from :)
           $containedTransaction/containedConcept[not(@absentForUpdate = 'true')] ! utillib:prepareContainedConcept(., $concept, $originalTransaction/representingTemplate, $defaultLanguage) 
        }
        </containedTransaction>
};

declare function utillib:prepareContainedConcept($containedConcept as element(containedConcept), $concept as element(), $representingTemplate as element(representingTemplate), $defaultLanguage as xs:string) as item()* {

    let $originalTransactionConcept     := $representingTemplate/concept[@ref = $containedConcept/@ref]
    let $originalTransactionConcept     := if ($originalTransactionConcept[@flexibility]) then $originalTransactionConcept[@flexibility = $containedConcept/@flexibility][1] else $originalTransactionConcept[1]
    
    let $originalConcept                := utillib:buildTransactionConcept(($containedConcept/originalConcept, $originalTransactionConcept)[1], $defaultLanguage)
    (: the updated possible override for the original transaction concept is in the finalConcept or containedConcept payload :)
    let $finalConcept                   := utillib:buildTransactionConcept(($containedConcept/finalConcept, $containedConcept)[1], $defaultLanguage)
    
    (: containedConcept is only present 
        - at top level of the transaction concept with or without override (except within a circulair containedTransaction)
        - or for an override on the originalTransactionConcept
        - or the containedConcept has a containedTransaction
    :)
    let $isTopLevel                     :=      
        if (exists($containedConcept[(@* except (@ref | @flexibility)) | *])) then exists($containedConcept[@ref = ($concept/contains/@ref | $concept/@ref | $concept/@id)][1]) 
        else true()
    
    (: override for an element is determined by 
       - comparing the elementstrings from original and final - these are build the same way in buildTransactionConcept 
         - if they are not equal -> override
    :)
    let $isOverride                     := not(utillib:buildElementString($originalConcept) eq utillib:buildElementString($finalConcept))
    
    (: we must determine specific overrides for attributes and childs :)
    let $isOverrideMin                  := not($originalConcept/@minimumMultiplicity eq $finalConcept/@minimumMultiplicity)
    let $isOverrideMax                  := not($originalConcept/@maximumMultiplicity eq $finalConcept/@maximumMultiplicity)
    let $isOverrideConformance          := not($originalConcept/@conformance eq $finalConcept/@conformance)
    let $isOverrideMand                 := not($originalConcept/@isMandatory eq $finalConcept/@isMandatory)
    let $isOverrideEnableBehavior       := not($originalConcept/@enableBehavior eq $finalConcept/@enableBehavior)

    let $isOverrideObligation           := not(utillib:buildElementString($originalConcept/obligation) eq utillib:buildElementString($finalConcept/obligation))
    let $isOverrideContext              := not(utillib:buildElementString($originalConcept/context) eq utillib:buildElementString($finalConcept/context))
    let $isOverrideCondition            := not(utillib:buildElementString($originalConcept/condition) eq utillib:buildElementString($finalConcept/condition))
    let $isOverrideEnableWhen           := not(utillib:buildElementString($originalConcept/enableWhen) eq utillib:buildElementString($finalConcept/enableWhen))
    let $isOverrideTermAssoc            := not(utillib:buildElementString($originalConcept/terminologyAssociation) eq utillib:buildElementString($finalConcept/terminologyAssociation))
    let $isOverrideAddAssoc             := not(utillib:buildElementString($originalConcept/additionalAssociation) eq utillib:buildElementString($finalConcept/additionalAssociation))
    let $isOverrideIdAssoc              := not(utillib:buildElementString($originalConcept/identifierAssociation) eq utillib:buildElementString($finalConcept/identifierAssociation))
    
    (: only overrides go in the containedConcept :)
    let $containedMin                   := if ($isOverrideMin) then $finalConcept/@minimumMultiplicity else ()
    let $containedMax                   := if ($isOverrideMax) then $finalConcept/@maximumMultiplicity else ()
    let $containedConformance           := if ($isOverrideConformance) then $finalConcept/@conformance else ()
    let $containedMand                  := if ($isOverrideMand) then $finalConcept/@isMandatory else ()
    let $containedEnableBehavior        := if ($isOverrideEnableBehavior) then $finalConcept/@enableBehavior else ()

    let $containedObligation            := if ($isOverrideObligation) then $finalConcept/obligation ! utillib:prepareConceptObligation(.) else ()
    let $containedContext               := if ($isOverrideContext) then $finalConcept/context[not(. ='')] ! utillib:parseNode(.) else ()

    let $isConditional                  := ($finalConcept/@conformance = 'C' or $originalConcept/@conformance = 'C')
    let $containedConditions            := if ($isConditional and $isOverrideCondition) then $finalConcept/condition ! utillib:prepareConceptCondition(., $defaultLanguage) else ()
    let $containedEnableWhen            := if ($isConditional and $isOverrideEnableWhen) then $finalConcept/enableWhen ! utillib:prepareConceptConditionEnableWhen(., $defaultLanguage) else ()
    
    let $containedTermAssoc             := if ($isOverrideTermAssoc) then $finalConcept/terminologyAssociation[@conceptId] ! utillib:prepareTerminologyAssociationForUpdate(., true()) else ()
    let $containedAddAssoc              := if ($isOverrideAddAssoc) then $finalConcept/additionalAssociation[@conceptId] ! utillib:prepareAdditionalAssociationForUpdate(., true()) else ()
    let $containedIdAssoc               := if ($isOverrideIdAssoc) then $finalConcept/identifierAssociation[@conceptId] ! utillib:prepareIdentifierAssociationForUpdate(., true()) else ()

    return
        if ($isTopLevel or $isOverride or $containedConcept/containedTransaction) then (
            <containedConcept>
            {
                attribute ref {$containedConcept/@ref},
                if ($containedConcept/@flexibility) then attribute flexibility {$containedConcept/@flexibility} else ()
                ,
                if ($isOverride) then (
                    (: attributes :)
                    switch (($finalConcept/@conformance, $originalConcept/@conformance)[1])
                        (: cardinality and conformance :)
                        case 'NP' return if ($isOverrideConformance) then (
                            attribute minimumMultiplicity {0}, 
                            attribute maximumMultiplicity {0}, 
                            attribute conformance {'NP'}
                        ) else ()
                        case 'C' return  (
                            if ($containedConditions) then $containedConformance
                            else (
                                $containedMin[matches(., '^(\?|0|([1-9]\d*))$')], 
                                $containedMax[matches(., '^(\?|\*|0|([1-9]\d*))$')], 
                                $containedConformance
                            )
                        )
                        default return   (
                            $containedMin[matches(., '^(\?|0|([1-9]\d*))$')], 
                            $containedMax[matches(., '^(\?|\*|0|([1-9]\d*))$')], 
                            $containedConformance[. = ('R', 'C', 'NP')]
                        )
                    ,
                    if ($containedConformance = 'M') then attribute isMandatory {'true'} else $containedMand[. = 'true'],
                    $containedEnableBehavior,
                    (: child elements :)
                    $containedObligation,
                    $containedContext,
                    $containedConditions,
                    $containedEnableWhen,
                    $containedTermAssoc,
                    $containedAddAssoc,
                    $containedIdAssoc
                 ) 
                 else ()
                 ,
                 if ($containedConcept/containedTransaction) then utillib:prepareContainedTransaction($containedConcept/containedTransaction, $containedConcept, $defaultLanguage) else ()
            }
            </containedConcept>
        ) else ()
        ,
        $containedConcept/containedConcept[not(@absentForUpdate = 'true')] ! utillib:prepareContainedConcept(., $containedConcept, $representingTemplate, $defaultLanguage) 
};

declare function utillib:prepareCardinalityAttributes($concept as element()) as element() {
    
    <attributes>
    {
        switch ($concept/@conformance)
            case 'NP' return (
                attribute minimumMultiplicity {0}, 
                attribute maximumMultiplicity {0}, 
                attribute conformance {'NP'}
            )
            case 'C' return  (
                if ($concept/condition) then $concept/@conformance
                else (
                    $concept/@minimumMultiplicity[matches(., '^(\?|0|([1-9]\d*))$')], 
                    $concept/@maximumMultiplicity[matches(., '^(\?|\*|0|([1-9]\d*))$')], 
                    $concept/@conformance
                )
            )
            default return   (
                $concept/@minimumMultiplicity[matches(., '^(\?|0|([1-9]\d*))$')], 
                $concept/@maximumMultiplicity[matches(., '^(\?|\*|0|([1-9]\d*))$')], 
                $concept/@conformance[. = ('R', 'C', 'NP')]
            )
    }
    </attributes>
};

(:~  Returns a full concept for getFullDatasetTree 
    Input:  id 
            language, used to filter names
    Output: full concept, see description of getFullDatasetTree
    
    @author Marc de Graauw, Alexander Henket 
    @since 2013
:)
declare %private function utillib:getFullConcept($decor as element(decor), $concept as element(), $language as xs:string, $xpaths as node()?, $parentXpath as xs:string?, $oidnamemap as item()?, $transactionconceptmap as item()?, $fullTree as xs:boolean) as element(concept) {
    utillib:getFullConcept($decor, $concept, $language, $xpaths, $parentXpath, $oidnamemap, $transactionconceptmap, (), (), false(), $fullTree, true())
};
declare %private function utillib:getFullConcept($decor as element(decor), $concept as element(), $language as xs:string, $xpaths as node()?, $parentXpath as xs:string?, $oidnamemap as item()?, $transactionconceptmap as item()?, $conceptnamemap as item()?, $fullTree as xs:boolean) as element(concept) {
    utillib:getFullConcept($decor, $concept, $language, $xpaths, $parentXpath, $oidnamemap, $transactionconceptmap, $conceptnamemap, (), false(), $fullTree, true())
};
declare %private function utillib:getFullConcept($decor as element(decor), $concept as element(), $language as xs:string, $xpaths as node()?, $parentXpath as xs:string?, $oidnamemap as item()?, $transactionconceptmap as item()?, $conceptnamemap as item()?, $transactions as element(transaction)*, $mergeDatasetWithUsage as xs:boolean, $fullTree as xs:boolean) as element(concept) {
    utillib:getFullConcept($decor, $concept, $language, $xpaths, $parentXpath, $oidnamemap, $transactionconceptmap, $conceptnamemap, $transactions, $mergeDatasetWithUsage, $fullTree, true())
};
declare %private function utillib:getFullConcept($decor as element(decor), $concept as element(), $language as xs:string, $xpaths as node()?, $parentXpath as xs:string?, $oidnamemap as item()?, $transactionconceptmap as item()?, $conceptnamemap as item()?, $transactions as element(transaction)*, $mergeDatasetWithUsage as xs:boolean, $fullTree as xs:boolean, $recurseContainedTransactions as xs:boolean) as element(concept) {
    
    (: build map of oid names. is more costly when you do that deep down :)
    let $oidnamemap             := ($oidnamemap, utillib:buildOidNameMap($concept//@id | $concept//@ref, $language, $decor))[1]
    let $matchingConcept        := if (empty($transactionconceptmap)) then () else map:get($transactionconceptmap, ($concept/@id | $concept/@ref)[1])
    
    let $originalConcept        := utillib:getOriginalForConcept($concept)
    
    (:  usually you inherit from the original, but if you inherit from something that inherits, then these two will differ
        originalConcept has the type and the associations. The rest comes from the inheritConcept :)
    let $inheritConcept         := if ($concept[inherit]) then utillib:getConcept($concept/inherit/@ref, $concept/inherit/@effectiveDate) else ()
    let $containConcept         := if ($concept[contains]) then utillib:getConcept($concept/contains/@ref, $concept/contains/@flexibility) else ()
    
    let $conceptContains        := utillib:buildConceptContains($concept, $originalConcept, $inheritConcept, $oidnamemap)
    let $shortName              := utillib:buildShortName($concept, $language, $conceptnamemap)
    let $xpathRow               := if ($xpaths) then utillib:buildXpathRow($concept, $xpaths, $parentXpath) else ()
    
    let $conceptAssociations    := utillib:getConceptAssociations(($matchingConcept,$concept)[1], $originalConcept, false(), 'normal', true(), $language)
    
    let $valueDomainSets        := utillib:buildValueDomainSets($decor, $originalConcept, $conceptAssociations, $language)
    
    let $iddisplay              := if ($concept[@id]) then ($concept/@iddisplay, map:get($oidnamemap, $concept/@id), utillib:getNameForOID($concept/@id, $language, $decor))[1] else ()
    let $refdisplay             := if ($concept[@ref]) then ($concept/@refdisplay, map:get($oidnamemap, $concept/@ref), utillib:getNameForOID($concept/@ref, $language, $decor))[1] else ()

    (: if a contained transaction is used, get the original concept in the transaction or the override (phase 2):)
    let $containedTransaction   := $matchingConcept/containedTransaction
    
    (: originalConcept might not be the one that 'our' concept refers to through contains, as that contained concept might be an inherit/contains of some other concept :)
    let $overridingConcept      := $containedTransaction/containedConcept[@ref = $concept/contains/@ref]
    let $overridingConcept      := if ($overridingConcept[@flexibility]) then $overridingConcept[@flexibility = $concept/contains/@flexibility][1] else $overridingConcept[1]
    
    return 
        <concept>
        {
            (: attributes from concept except @type from originalConcept and @navkey which is irrelevant here :)
            $concept/(@* except (@navkey | @type | @minimumMultiplicity | @maximumMultiplicity | @conformance | @isMandatory | @shortName | @iddisplay | @refdisplay))[not(. = '')], 
            $originalConcept/@type,
            if ($concept[@id]) then attribute iddisplay {$iddisplay} else if ($concept[@ref]) then attribute refdisplay {$refdisplay} else (),
            (: Move shortName to concept, but keep in implementation (at least for a while) for backward compatibility :)
            if ($shortName) then attribute shortName {$shortName} else (),
            (: if it a transaction put here all information if there is no overiding concept from a contained transaction :)
            if ($matchingConcept and empty($overridingConcept)) then (
                utillib:buildCardinalityAttributes($matchingConcept, $matchingConcept/@isMandatory = 'true')/@* ,
                utillib:buildObligations($matchingConcept, $language)
                ,
                switch ($language)
                case '*' return $matchingConcept/context 
                default return ($matchingConcept/context[@language = $language], $matchingConcept/context)[1]
                ,
                (: first purify conditions, then only choose the right language :)
                if ($matchingConcept/@conformance = 'C') then utillib:prepareConceptCondition($matchingConcept/condition, $language) ! utillib:buildCondition(., $language) else (),
                if ($matchingConcept/@conformance = 'C' or $matchingConcept/finalEnableBehavior) then $matchingConcept/enableWhen else ()
            ) else ()
            ,
            utillib:buildImplementation($shortName, $xpathRow, $originalConcept)[@* | *]
            ,
            if ($concept[inherit]) then 
                if ($concept[@refdisplay]) then $concept else utillib:conceptExpandedInherit($concept/inherit, $inheritConcept, $originalConcept, $oidnamemap)
            else ()
            ,
            $conceptContains
            ,
            if ($originalConcept) then (
                switch ($language)
                case '*' return (
                    $originalConcept/name[.//text()],
                    $originalConcept/synonym[.//text()],
                    $originalConcept/desc[.//text()],
                    $originalConcept/source[.//text()],
                    $originalConcept/rationale[.//text()],
                    $originalConcept/comment[.//text()]
                )
                default return (
                    ($originalConcept/name[@language = $language][.//text()][1], <name language="{$language}">{$originalConcept/name[.//text()][1]/node()}</name>)[1],
                    $originalConcept/synonym[@language = $language][.//text()],
                    ($originalConcept/desc[@language = $language][.//text()][1], <desc language="{$language}">{$originalConcept/desc[.//text()][1]/node()}</desc>)[1],
                    $originalConcept/source[@language = $language][.//text()][1],
                    $originalConcept/rationale[@language = $language][.//text()][1],
                    $originalConcept/comment[@language = $language][.//text()]
                )
            ) else ()
            ,
            if ($concept[inherit | contains]) then 
                switch ($language)
                case '*' return $concept/comment[.//text()] 
                default return $concept/comment[@language = $language][.//text()] 
            else ()
            ,
            if ($originalConcept) then (
                utillib:buildProperties($concept, $originalConcept),
                utillib:buildRelationships($originalConcept, $oidnamemap),
                utillib:buildFinalRelationship($concept, $originalConcept, $conceptContains, $oidnamemap)
                ,
                switch ($language)
                case '*' return $originalConcept/operationalization[.//text()] 
                default return $originalConcept/operationalization[@language = $language][.//text()][1]
            ) else ()
            ,
            $valueDomainSets,
            utillib:buildAssociations($conceptAssociations, $valueDomainSets)
            ,
            (: new in AD 3.10 :)
            if ($containedTransaction) then 
                let $cConcept   := utillib:getConcept($concept/contains/@ref, $concept/contains/@flexibility)
                let $xpathDoc           := $xpaths/ancestor::xpaths
                return utillib:containedTransactionFull($containedTransaction/ancestor::representingTemplate[1], $containedTransaction, $cConcept, $language, $recurseContainedTransactions, $xpathDoc, $fullTree, $oidnamemap) 
            else ()
            , 
            let $conceptChild           := 
                if (empty($transactionconceptmap)) then $concept/concept else $concept/concept[.[map:contains($transactionconceptmap, @id)] | descendant::concept[map:contains($transactionconceptmap, @id)]]
            let $conceptnamemapChild    := utillib:buildConceptNameMap($conceptChild, $language)
            return $conceptChild ! utillib:getFullConcept($decor, ., $language, $xpaths, $xpathRow/@xpath, $oidnamemap, $transactionconceptmap, $conceptnamemapChild, (), false(), $fullTree, $recurseContainedTransactions)
            ,
            if ($mergeDatasetWithUsage) then utillib:mergeDatasetWithUsage($concept, $transactions, $decor/project/@prefix, false())/usage else ()
        }
        </concept>
};

declare function utillib:prepareItemForUpdate($concept as element(), $storedItem as element()?) as element(concept) {

    let $status                 := if ($concept[@statusCode=('new','')] | $concept[empty(@statusCode)]) then 'draft' else ($concept/@statusCode)

    return
        <concept id="{$concept/@id}" effectiveDate="{$concept/@effectiveDate}" statusCode="{$status}">
        {
            if ($concept[inherit | contains]) then () else attribute type {'item'},
            $concept/@versionLabel[string-length() gt 0],
            $concept/@expirationDate[string-length() gt 0],
            $concept/@officialReleaseDate[string-length() gt 0],
            $concept/@canonicalUri[string-length() gt 0],
            attribute lastModifiedDate {substring(string(current-dateTime()), 1, 19)}
            ,
            if ($concept[inherit]) then (
                <inherit>{$concept/inherit/@ref, $concept/inherit/@effectiveDate, $concept/inherit/localname}</inherit>
                ,
                for $node in $concept/comment
                return utillib:prepareFreeFormMarkupWithLanguageForUpdate($node)
            )
            else if ($concept[contains]) then (
                <contains>{$concept/contains/@ref, $concept/contains/@flexibility, $concept/contains/localname}</contains>
                ,
                for $node in $concept/comment
                return utillib:prepareFreeFormMarkupWithLanguageForUpdate($node)
            )
            else (
                utillib:prepareFreeFormMarkupWithLanguageForUpdate($concept/name)
                ,
                for $node in $concept/synonym
                return utillib:prepareFreeFormMarkupWithLanguageForUpdate($node)
                ,
                utillib:prepareFreeFormMarkupWithLanguageForUpdate($concept/desc),
                utillib:prepareFreeFormMarkupWithLanguageForUpdate($concept/source),
                utillib:prepareFreeFormMarkupWithLanguageForUpdate($concept/rationale)
                ,
                for $node in $concept/comment
                return utillib:prepareFreeFormMarkupWithLanguageForUpdate($node)
                ,
                utillib:prepareConceptPropertyForUpdate($concept/property),
                utillib:prepareDatasetRelationshipForUpdate($concept/relationship),
                utillib:prepareFreeFormMarkupWithLanguageForUpdate($concept/operationalization)
                ,
                for $valueDomain in $concept/valueDomain
                return utillib:handleConceptValueDomain($valueDomain)
            )
       }
       </concept>
};

declare function utillib:prepareGroupForUpdate($concept as element(),$storedGroup as element()?) as element() {
    
    let $status                 := if ($concept[@statusCode=('new','')] | $concept[empty(@statusCode)]) then 'draft' else ($concept/@statusCode)

    return
    <concept id="{$concept/@id}" effectiveDate="{$concept/@effectiveDate}" statusCode="{$status}">
    {
        if ($concept[inherit | contains]) then () else attribute type {'group'},
        $concept/@versionLabel[string-length() gt 0],
        $concept/@expirationDate[string-length() gt 0],
        $concept/@officialReleaseDate[string-length() gt 0],
        $concept/@canonicalUri[string-length() gt 0],
        attribute lastModifiedDate {substring(string(current-dateTime()), 1, 19)}
        ,
        if ($concept[inherit]) then (
            <inherit>{$concept/inherit/@ref, $concept/inherit/@effectiveDate, $concept/contains/localname}</inherit>
            ,
            for $node in $concept/comment
            return utillib:prepareFreeFormMarkupWithLanguageForUpdate($node)
        )
        else if ($concept[contains]) then (
            <contains>{$concept/contains/@ref, $concept/contains/@flexibility, $concept/contains/localname}</contains>
            ,
            for $node in $concept/comment
            return utillib:prepareFreeFormMarkupWithLanguageForUpdate($node)
        )
        else (
            utillib:prepareFreeFormMarkupWithLanguageForUpdate($concept/name)
            ,
            for $node in $concept/synonym
            return utillib:prepareFreeFormMarkupWithLanguageForUpdate($node)
            ,
            utillib:prepareFreeFormMarkupWithLanguageForUpdate($concept/desc),
            utillib:prepareFreeFormMarkupWithLanguageForUpdate($concept/source),
            utillib:prepareFreeFormMarkupWithLanguageForUpdate($concept/rationale)
            ,
            for $node in $concept/comment
            return utillib:prepareFreeFormMarkupWithLanguageForUpdate($node)
            ,
            utillib:prepareConceptPropertyForUpdate($concept/property),
            utillib:prepareDatasetRelationshipForUpdate($concept/relationship),
            utillib:prepareFreeFormMarkupWithLanguageForUpdate($concept/operationalization)
        )
        ,
        if ($concept[contains]) then () 
        else if ($concept[inherit][concept]) then (
            (: when you select edit for a group, only the group level comes to the client. If you hit save 
            (e.g. after adding a comment somewhere) you would delete the stored children. So we check if the thing
            coming in has children of its own. When it does, it must have been for a new inherit in which case we 
            purposely want to overwrite the stored version of the group :)
            for $child in $concept/concept
            return 
                if ($child[concept]) 
                then utillib:prepareGroupForUpdate($child, utillib:getConcept($child/@id, $child/@effectiveDate)) 
                else utillib:prepareItemForUpdate($child, utillib:getConcept($child/@id, $child/@effectiveDate))
        ) 
        (: just get whatever was stored before under this group :)
        else $storedGroup/concept
    }
    </concept>
};

declare function utillib:handleConceptValueDomain($in as element(valueDomain)?) as element(valueDomain)? {
    
    if ($in[@type = $utillib:VALUEDOMAIN-TYPE/enumeration/@value]) then
        element {name($in)} {
            $in/@type,
            for $n in $in/property
            let $prop   :=
                <property>
                {
                    if ($in/@type=('count')) then $n/(@minInclude, @maxInclude, @default, @fixed)[not(. = '')]
                    else if ($in/@type=('decimal')) then $n/(@minInclude, @maxInclude, @fractionDigits, @default, @fixed)[not(. = '')]
                    else if ($in/@type=('duration','quantity')) then $n/(@minInclude, @maxInclude, @fractionDigits, @default, @fixed, @unit, @currency)[not(. = '')]
                    else if ($in/@type=('date','datetime','time')) then $n/(@timeStampPrecision, @default, @fixed)[not(. = '')]
                    else if ($in/@type=('code','score','ordinal','boolean')) then $n/(@fractionDigits, @default, @fixed)[not(. = '')]
                    else if ($in/@type=('string','text','identifier','blob')) then $n/(@minLength, @maxLength, @default, @fixed)[not(. = '')]
                    else ()
                }
                </property>
            return
                $prop[@*]
            ,
            for $n in $in[@type = ('code', 'ordinal')]/conceptList[utillib:isOid(@id) or utillib:isOid(@ref)]
            return
                <conceptList>
                {
                    $n/@id | $n/@ref,
                    for $sn in $n/concept[utillib:isOid(@id)]
                    return
                        <concept>
                        {
                            $sn/@id,
                            $sn/@exception[. = ('true', 'false')],
                            if ($sn/@type = $utillib:VOCAB-TYPE/enumeration/@value) then $sn/@type else(),
                            $sn/@level[. castable as xs:integer],
                            $sn/@ordinal[not(. = '')],
                            utillib:prepareFreeFormMarkupWithLanguageForUpdate($sn/name),
                            (: don't deduplicate by language so we do for loop here :)
                            for $ssn in $sn/synonym
                            return utillib:prepareFreeFormMarkupWithLanguageForUpdate($ssn)
                            ,
                            utillib:prepareFreeFormMarkupWithLanguageForUpdate($sn/desc)
                        }
                        </concept>
                }
                </conceptList>
            ,
            for $n in $in/example[exists(node())][.//text()[not(normalize-space() = '')]]
            return
                <example>
                {
                    $n/@type[. = $utillib:EXAMPLE-TYPE/enumeration/@value],
                    $n/@caption[not(. = '')],
                    $n/node()
                }
                </example>
        }
    else ()
};

(:~ Return the live data set based on id and optionally effectiveDate. If effectiveDate is empty, the latest version is returned
    @param $ds-id   - required dataset/@id
    @param $ds-ed   - optional dataset/@effectiveDate
    @return exactly 1 dataset or nothing if not found
    @since 2015-04-27
:)

(:~ Traverses the fullDatasetTree concept to add community[@name] elements as child of a matching concept. code originated from RetrieveTransaction
    @param $concept a dataset concept to merge community info into
    @param $communities is potentially empty list of communities to check for data associated to $concept
    @param $communityIdMap is a map object that holds the mapping for 'foreign' projectId to projectPrefix. key is expected to be the projectId, the value is expected to be an array where array[1] = prefix and array[position() gt 1] = (currently undecided)
:)
declare function utillib:mergeConceptTreeWithCommunity ($concept as element(concept), $communities as element()*, $communityIdMap as item()) as element(concept) {
    
    if (empty($communities)) then ($concept) else (
        let $communityInfo      := 
            $communities//object[@ref = $concept/@id][@flexibility = $concept/@effectiveDate] | $communities//object[@ref = $concept/@id][empty(@flexibility)]
        let $communityInfo      := $communityInfo/ancestor::association[data]
        
        return
        <concept>
        {
            $concept/@*,
            $concept/(node() except concept)
            ,
            for $commInfo in $communityInfo
            let $prototypes    := if ($commInfo/ancestor::community/prototype/@ref) then doc(xs:anyURI($commInfo/ancestor::community/prototype/@ref))/prototype else $commInfo/ancestor::community/prototype
            return
                <community name="{$commInfo/ancestor::community/@name}">
                {
                    (: allows distinction between relevant info from communities by the same name from different projects. 
                        Add only if info in $communityIdMap which should mean it is not from our transaction project :)
                    let $projectId      := $commInfo/ancestor::community/@projectId
                    let $projectIdProps := if ($projectId) then map:get($communityIdMap, $projectId) else ()
                    return (
                        if (empty($projectIdProps)) then () else (
                            (: don't write @projectId as that clashes with main queries on community like decor:getDecorCommunity() :)
                            attribute projectRef {$projectId},
                            attribute ident {$projectIdProps[1]}
                        )
                    )
                    ,
                    for $association in $commInfo/data
                    let $assocType  := $association/@type
                    let $typeDef    := $prototypes/data[@type = $assocType]
                    return
                        <data>
                        {
                            $assocType,
                            $typeDef/(@* except @type),
                            $association/node()
                        }
                        </data>
                }
                </community>
            ,
            for $node in $concept/concept
            return utillib:mergeConceptTreeWithCommunity($node, $communities, $communityIdMap)
        }
        </concept>
    )
};

(: ==================================== DATASET FUNCTIONS ================================================:)

declare function utillib:getDataset($id as xs:string, $effectiveDate as xs:string?) as element(dataset)? {
    utillib:getDataset($id, $effectiveDate, (), (), ())
};
(:~ Return the live data set if param decorVersion is not a dateTime OR 
    compiled, archived/released DECOR data set based on dataset/@id|@effectiveDate and decor/@versionDate.
    Released/compiled matches could be present in multiple languages. Use the parameters @language to select the right one.
    
    @param $ds-id           - required dataset/@id
    @param $ds-ed           - optional dataset/@effectiveDate
    @param $decorPrefixOrId - optional decor/project/@prefix or ./@id
    @param $decorVersion    - optional decor/@versionDate
    @param $language        - optional decor/@language. Only relevant with parameter $decorVersion. Empty uses decor/project/@defaultLanguage, '*' selects all versions, e.g. 'en-US' selects the US English version (if available)
    @return exactly 1 live data set, or 1 or more archived DECOR version instances or nothing if not found
    @since 2015-04-29
:)
declare function utillib:getDataset($id as xs:string, $effectiveDate as xs:string?, $decorOrPrefixOrId as item()?, $decorRelease as xs:string?, $decorLanguage as xs:string?) as element(dataset)* {
    
    let $datasets        :=
    if ($decorOrPrefixOrId) then utillib:getDecor($decorOrPrefixOrId, $decorRelease, $decorLanguage)//dataset[@id = $id][ancestor::datasets]
    else if ($decorRelease) then (
        let $datasets   := $setlib:colDecorVersion/decor[@versionDate = $decorRelease]//dataset[@id = $id][ancestor::datasets]
        let $decorLanguage := if (empty($decorLanguage)) then $datasets/ancestor::decor[1]/project/@defaultLanguage else $decorLanguage
        return $datasets[ancestor::decor[@language = $decorLanguage]]
        )
    else $setlib:colDecorData//dataset[@id = $id][ancestor::datasets] 
    
    let $flexibility            := if ($effectiveDate castable as xs:dateTime) then $effectiveDate else max($datasets[@effectiveDate]/xs:dateTime(@effectiveDate))
    let $datasets               := $datasets[@effectiveDate = string($flexibility)]
    
    let $check                  := if (empty($decorRelease)) then utillib:checkDatasetConsistency($datasets) else ()
    
    return $datasets
};

(:~ Return dataset or transaction data for projectindex purpose :)
declare function utillib:getDatasetExtract($datasetOrTransaction as element()*, $id as xs:string, $effectiveDate as xs:string?, $conceptId as xs:string?, $conceptEffectiveDate as xs:string?, $decorVersion as xs:string?, $language as xs:string?, $communityName as xs:string*, $transactions as element (transaction)*, $mergeDatasetWithUsage as xs:boolean) as element()* {

    let $decor                          := $datasetOrTransaction/ancestor::decor
    let $datasetOrTransaction           := if (empty($language) or $language = '*') then ($datasetOrTransaction[ancestor::decor[@language = '*']], $datasetOrTransaction)[1] else $datasetOrTransaction[1]
    
    (: ==== PATCHZONE for live onco version ===== :)
    let $latestOncoVersion              := 
        if (empty($decorVersion) and $decor/project[starts-with(@prefix, 'onco-generic-')]) 
        then $decor/project/release[@date = string(max($decor/project/release/xs:dateTime(@date)))]/@date else ()
   
    let $prefix                         := $decor/project/@prefix
    let $datasetOrTransaction           := if (empty($latestOncoVersion)) then $datasetOrTransaction else
        utillib:getDataset($id, $effectiveDate, $prefix, $latestOncoVersion, $language) | utillib:getTransaction($id, $effectiveDate, $prefix, $latestOncoVersion, $language) | utillib:getConcept($id, $effectiveDate, $prefix, $latestOncoVersion, $language)/ancestor::dataset
    
    let $decorVersion                   := if (empty($latestOncoVersion)) then $decorVersion else $latestOncoVersion
    (: ==== PATCHZONE for live onco version ===== :)
    
    let $language                       := if (empty($language)) then $decor[1]/project/@defaultLanguage else $language
    (: fix for de-CH :)
    let $language                       := if ($language = 'de-CH') then 'de-DE' else $language
 
    let $fullDatasetTree                := 
        if (empty($decorVersion)) then utillib:getFullDatasetTree($datasetOrTransaction, $conceptId, $conceptEffectiveDate, $language, (), false(), (), $communityName, $transactions, $mergeDatasetWithUsage)
        
        else 
            let $datasets               :=
                if ($datasetOrTransaction[self::dataset]) then $datasetOrTransaction else 
                if ($language = '*') then 
                    $setlib:colDecorVersion//transactionDatasets[@versionDate = $decorVersion]//dataset[@transactionId = $datasetOrTransaction/@id][@transactionEffectiveDate = $datasetOrTransaction/@effectiveDate]
                else (
                    $setlib:colDecorVersion//transactionDatasets[@versionDate = $decorVersion][@language = $language]//dataset[@transactionId = $datasetOrTransaction/@id][@transactionEffectiveDate = $datasetOrTransaction/@effectiveDate]
                )
            let $datasets               :=
                if ($datasets and $conceptId) then (
                    for $dataset in $datasets
                    let $ds             :=
                        element {$dataset/name()} {
                            $dataset/@*,
                            $dataset/(* except (concept|history)),
                            $dataset//concept[@id = $conceptId]
                        }
                    return
                        if ($mergeDatasetWithUsage) then utillib:mergeDatasetWithUsage($ds, $transactions, $decor/project/@prefix, true()) else $ds
                ) 
                else (
                    if ($mergeDatasetWithUsage) then utillib:mergeDatasetWithUsage($datasets[1], $transactions, $decor/project/@prefix, true()) else $datasets[1]
                )
        
            return $datasets[1]

    return 
        if ($fullDatasetTree) then (
            let $projectId              := $datasetOrTransaction/ancestor::decor[1]/project/@id
            let $community              := if (empty($projectId)) then () else if ($fullDatasetTree//community) then () else decorlib:getDecorCommunity($communityName, $projectId, $decorVersion)
            
            return if ($community) then utillib:mergeDatasetTreeWithCommunity($fullDatasetTree, $community, map {}) else $fullDatasetTree
        )
        else ()
};

(:~ Xquery function for retrieving the concept tree of a dataset for navigation purposes.
    Requires either:
    - id of a dataset.
    - transactionId of a transaction containing a representingTemplate
    Returns the concept hierarchy for the dataset, 
    inherits are resolved to retrieve the name of the concept.
    Providing a transactionId will return the cardinalities and conformance of the concept
    and an attribute absent='true' on concepts not in the representingTemplate
:)
declare function utillib:getDatasetTree($datasetId as xs:string?, $transactionId as xs:string?) as element(dataset)? { 
    utillib:getDatasetTree($datasetId, (), $transactionId, (), true(), ())
};
declare function utillib:getDatasetTree($datasetId as xs:string?, $datasetEffectiveDate as xs:string?, $transactionId as xs:string?, $transactionEffectiveDate as xs:string?) as element(dataset)? {
    utillib:getDatasetTree($datasetId, $datasetEffectiveDate, $transactionId, $transactionEffectiveDate, true(), ())
};
declare function utillib:getDatasetTree($datasetId as xs:string?, $datasetEffectiveDate as xs:string?, $transactionId as xs:string?, $transactionEffectiveDate as xs:string?, $fullTree as xs:boolean) as element(dataset)? {
    utillib:getDatasetTree($datasetId, $datasetEffectiveDate, $transactionId, $transactionEffectiveDate, $fullTree, ())
};
(:~ In a number of cases like RetrieveTransaction and template mapping we do not care about absent concepts to just omit those when $fullTree=false()
    Note: only active concepts are traversed. A concept with an absent parent is not retrieved. This situation should never occur.
:)
declare function utillib:getDatasetTree($datasetId as xs:string?, $datasetEffectiveDate as xs:string?, $transactionId as xs:string?, $transactionEffectiveDate as xs:string?, $fullTree as xs:boolean, $propertiesMap as map(*)?) as element(dataset)? {
    
    let $representingTemplate   := if (string-length($transactionId)=0) then () else utillib:getTransaction($transactionId, $transactionEffectiveDate)/representingTemplate
    
    let $dataset                := 
        if ($representingTemplate[@sourceDataset]) then utillib:getDataset($representingTemplate/@sourceDataset, $representingTemplate/@sourceDatasetFlexibility)
        else if (string-length($datasetId) gt 0) then utillib:getDataset($datasetId, $datasetEffectiveDate)
        else ()
    
    let $projectPrefix          := $dataset/ancestor::decor/project/@prefix
    let $defaultLanguage        := $dataset/ancestor::decor/project/@defaultLanguage
    let $projectLanguages       := $dataset/ancestor::decor/project/name/@language
    
    let $conceptTree            :=
        for $concept in $dataset/concept
        return if ($representingTemplate) then utillib:transactionConceptBasics($concept, $representingTemplate, $fullTree, $defaultLanguage, $propertiesMap) else utillib:conceptBasics($concept, $propertiesMap)
    
    return
    if ($dataset) then 
        <dataset>
        {
            $dataset/@id | $dataset/@effectiveDate | $dataset/@statusCode | $dataset/@versionLabel | $dataset/@expirationDate | $dataset/@officialReleaseDate | $dataset/@canonicalUri | $dataset/@lastModifiedDate,
            attribute iddisplay {utillib:getNameForOID($dataset/@id, (), $dataset/ancestor::decor)}
            ,
            if ($representingTemplate) then (
                attribute transactionId {$representingTemplate/parent::transaction/@id}, 
                attribute transactionEffectiveDate {$representingTemplate/parent::transaction/@effectiveDate},
                attribute transactionStatusCode {$representingTemplate/parent::transaction/@statusCode},
                if ($representingTemplate/parent::transaction/@expirationDate) then attribute transactionExpirationDate {$representingTemplate/parent::transaction/@expirationDate} else (),
                if ($representingTemplate/parent::transaction/@versionLabel) then attribute transactionVersionLabel {$representingTemplate/parent::transaction/@versionLabel} else (),
                if ($representingTemplate[@ref]) then (
                    attribute templateId {$representingTemplate/@ref},
                    if ($representingTemplate[@flexibility]) then attribute templateEffectiveDate {$representingTemplate/@flexibility} else ()
                ) else ()
            ) else ()
            ,
            if ($conceptTree//@inheritanceIssues) then attribute inheritanceIssues {count($conceptTree//@inheritanceIssues)} else (),
            if ($conceptTree//@linkedartefactmissing) then attribute linkedartefactmissing {count($conceptTree//@linkedartefactmissing)} else (),
            $dataset/name
            ,
            for $lang in $projectLanguages
            return if ($dataset/name[@language = $lang]) then () else (<name language="{$lang}"/>)
            ,
            $dataset/desc
            ,
            for $lang in $projectLanguages
            return if ($dataset/desc[@language = $lang]) then () else (<desc language="{$lang}"/>)
            ,
            if ($dataset[publishingAuthority]) then $dataset/publishingAuthority else utillib:inheritPublishingAuthorityFromProject($dataset/ancestor::decor)
            ,
            $dataset/property
            ,
            if ($dataset[copyright]) then $dataset/copyright else utillib:inheritCopyright($dataset)
            ,
            for $relationship in $dataset/relationship
            let $referredDataset    := if (string-length($relationship/@ref)=0) then () else utillib:getDataset($relationship/@ref,$relationship/@flexibility)
            return
                <relationship type="{$relationship/@type}" ref="{$relationship/@ref}" flexibility="{$relationship/@flexibility}">
                {
                    if ($referredDataset) then (
                        $referredDataset/ancestor::decor/project/@prefix,
                        attribute iStatusCode {$referredDataset/@statusCode}, 
                        if ($referredDataset/@expirationDate) then attribute iExpirationDate {$referredDataset/@expirationDate} else (),
                        if ($referredDataset/@versionLabel) then attribute iVersionLabel {$referredDataset/@versionLabel} else (),
                        attribute iddisplay {utillib:getNameForOID($relationship/@ref, $defaultLanguage, $referredDataset/ancestor::decor)},
                        attribute localInherit {$referredDataset/ancestor::decor/project/@prefix=$projectPrefix},
                        $referredDataset/name,
                        if ($referredDataset/name[@language=$defaultLanguage]) then () else (
                            <name language="{$defaultLanguage}">{data($referredDataset/name[1])}</name>
                        )
                    ) else ()
                }
                </relationship>
            ,
            $conceptTree,
            $dataset/recycle
        }
        </dataset>
    else ()
};

(:~ Returns a full dataset tree for either a transaction/@id or dataset/@id,
    or when called with a specific conceptId, it returns this concept and child concepts
    
    Input:  id                      - transaction/@id or dataset/@id
            effectiveDate           - transaction/@effectiveDate or dataset/@effectiveDate
                                        If @param effectiveDate is not xs:dateTime, will act as dynamic and pick newest
            conceptId               - concept/@id
            conceptEffectiveDate    - concept/@effectiveDate
                                        If @param conceptEffectiveDate is not xs:dateTime, will act as dynamic and pick newest
            language, used to filter names
    Output: dataset
        - filtered for language
        - inherits resolved
        - conceptList/@ref resolved
        - no history
        - concept/valueDomain[@type='code'] are provided with conceptList/valueSet 
            with enhanced valueSet (valueSet with names from conceptList where terminologyAssociations or additionalAssociations are present)
        - concept contains implementation element with @shortName (usable as SQL, XML name) and @xpath
    
    In a number of cases like RetrieveTransaction and template mapping we do not care about absent concepts to just omit those when $fullTree=false()
    Note: only active concepts are traversed. A concept with an absent parent is not retrieved. This situation should never occur.
    
    @author Alexander Henket 
    @since 2013
:)
declare function utillib:getFullDatasetTree($datasetOrTransaction as element(), $conceptId as xs:string?, $conceptEffectiveDate as xs:string?, $language as xs:string?, $xpathDoc as node()?, $fullTree as xs:boolean, $oidnamemap as item()?) as element()? {
    utillib:getFullDatasetTree($datasetOrTransaction, $conceptId, $conceptEffectiveDate, $language, $xpathDoc, $fullTree, $oidnamemap, (), (), false(), true())
};
declare function utillib:getFullDatasetTree($datasetOrTransaction as element(), $conceptId as xs:string?, $conceptEffectiveDate as xs:string?, $language as xs:string?, $xpathDoc as node()?, $fullTree as xs:boolean, $oidnamemap as item()?, $communityName as xs:string*) as element()? {
    utillib:getFullDatasetTree($datasetOrTransaction, $conceptId, $conceptEffectiveDate, $language, $xpathDoc, $fullTree, $oidnamemap, $communityName, (), false(), true())
};
declare function utillib:getFullDatasetTree($datasetOrTransaction as element(), $conceptId as xs:string?, $conceptEffectiveDate as xs:string?, $language as xs:string?, $xpathDoc as node()?, $fullTree as xs:boolean, $oidnamemap as item()?, $communityName as xs:string*, $transactions as element(transaction)*, $mergeDatasetWithUsage as xs:boolean) as element()? {
    utillib:getFullDatasetTree($datasetOrTransaction, $conceptId, $conceptEffectiveDate, $language, $xpathDoc, $fullTree, $oidnamemap, $communityName, (), $mergeDatasetWithUsage, true())
};
declare function utillib:getFullDatasetTree($datasetOrTransaction as element(), $conceptId as xs:string?, $conceptEffectiveDate as xs:string?, $language as xs:string?, $xpathDoc as node()?, $fullTree as xs:boolean, $oidnamemap as item()?, $communityName as xs:string*, $transactions as element(transaction)*, $mergeDatasetWithUsage as xs:boolean, $recurseContainedTransactions as xs:boolean) as element()? {
    
    let $isDataset              := exists($datasetOrTransaction[self::dataset])
    let $isTransaction          := $datasetOrTransaction[self::transaction]
    let $decor                  := $datasetOrTransaction/ancestor::decor
    let $projectId              := $decor/project/@id
    let $prefix                 := $decor/project/@prefix
    let $defaultLanguage        := $decor/project/@defaultLanguage
    let $language               := if (string-length($language)=0) then $defaultLanguage else ($language)
    
    let $representingTemplate   := $datasetOrTransaction/representingTemplate
    
    let $dataset                := 
        if ($datasetOrTransaction[self::dataset]) then $datasetOrTransaction 
        else if ($representingTemplate[@sourceDataset]) then utillib:getDataset($representingTemplate/@sourceDataset, $representingTemplate/@sourceDatasetFlexibility)
        else if ($datasetOrTransaction[@datasetId]) then utillib:getDataset($datasetOrTransaction/@datasetId, $datasetOrTransaction/@datasetEffectiveDate)
        else ()
    
    return
        if ($dataset) then (
            let $datasetDecor               := $dataset/ancestor::decor
            let $datasetDecorProjectId      := $datasetDecor/project/@id
            let $datasetDecorProjectPrefix  := $datasetDecor/project/@prefix
            
            let $name                   := 
                switch ($language)
                case '*' return $datasetOrTransaction/name
                default return ($datasetOrTransaction/name[@language = $language][1], <name language="{$language}">{$datasetOrTransaction/name[1]/node()}</name>)[1]
            let $defaultName            :=
                if ($name[@language = $defaultLanguage]) then $name[@language = $defaultLanguage][1] else $name[1]
            let $desc                   :=
               switch ($language)
               case '*' return $datasetOrTransaction/desc
               default return ($datasetOrTransaction/desc[@language = $language][1], <desc language="{$language}">{$datasetOrTransaction/desc[1]/node()}</desc>)[1]       
            
            (: build map of oid names. is more costly when you do that deep down :)
            let $oidnamemap                 := if (empty($oidnamemap)) then utillib:buildOidNameMap($datasetOrTransaction, $dataset, $language, $decor, ($fullTree or $isDataset)) else ($oidnamemap)
            
            let $conceptTree                := utillib:buildFullDatasetConceptTree($datasetOrTransaction, $conceptId, $language, $xpathDoc, $oidnamemap, $dataset, $datasetDecor, $transactions, $mergeDatasetWithUsage, $fullTree, $recurseContainedTransactions)
            
            let $fullDatasetTree            := 
                <dataset>
                {
                    $dataset/@id, $dataset/@effectiveDate, $dataset/@statusCode, $dataset/@versionLabel, $dataset/@expirationDate, 
                    $dataset/@officialReleaseDate, $dataset/@canonicalUri, $dataset/@lastModifiedDate, $decor/@versionDate, $prefix, 
                    if ($datasetDecorProjectPrefix = $prefix) then () else attribute datasetPrefix {$datasetDecorProjectPrefix},
                    if ($isTransaction) then utillib:buildTransactionAttributes($datasetOrTransaction, $decor, $language, $oidnamemap)/@* else (),
                    $defaultLanguage,
                    attribute shortName {utillib:shortName($defaultName)}
                    , 
                    let $iddisplay  := if ($dataset/@id and ($representingTemplate or not($isTransaction))) then map:get($oidnamemap, $dataset/@id) else ()
                    let $iddisplay  := if (empty($iddisplay)) then utillib:getNameForOID($dataset/@id, $language, $datasetDecor) else ($iddisplay)
                    return attribute iddisplay {$iddisplay}
                    ,
                    attribute url {$utillib:strDecorServicesURL},
                    attribute ident {$prefix},
                    if ($conceptTree//@inheritanceIssues) then attribute inheritanceIssues {count($conceptTree//@inheritanceIssues)} else (),
                    if ($conceptTree//@linkedartefactmissing) then attribute linkedartefactmissing {count($conceptTree//@linkedartefactmissing)} else (),
                    comment {concat(
                        '&#10; This is a view of the ', if ($isTransaction) then 'transaction' else 'dataset', ' "', $defaultName, '" containing DECOR specifications for a transaction or dataset in a single, hierarchical view. ',
                        '&#10; All inheritances are resolved, for transactions the dataset is filtered for those concepts occurring in the transaction.',
                        '&#10; Valuesets are contained within the concept for easy reference. ',
                        '&#10; Xpaths are calculated on a best effort basis. The should be considered a starting point for application logic, not an endpoint. '
                    )}
                    ,
                    $name,
                    $desc
                    , 
                    if ($datasetOrTransaction/publishingAuthority) then $datasetOrTransaction/publishingAuthority else $dataset/publishingAuthority,
                    if ($datasetOrTransaction/property) then $datasetOrTransaction/property else $dataset/property,
                    if ($datasetOrTransaction/copyright) then $datasetOrTransaction/copyright else $dataset/copyright,
                    utillib:buildDatasetRelationship($language, $oidnamemap, $dataset, $prefix),
                    if ($mergeDatasetWithUsage) then utillib:mergeDatasetWithUsage($datasetOrTransaction, $transactions, $prefix, false())/usage else (),
                    $conceptTree
                }
                </dataset>
            
            (: get communities for current project, but also get communities from project the dataset is from, if that is not the same project. :)
            let $communities            := 
                if (empty($projectId)) then () else if ($datasetOrTransaction//community) then () else (
                    decorlib:getDecorCommunity($communityName, $projectId, $decor/@versionDate),
                    if ($prefix = $datasetDecorProjectPrefix) then () else
                         if ($representingTemplate or not($isTransaction)) then decorlib:getDecorCommunity($communityName, $datasetDecorProjectId, $datasetDecor/@versionDate) else ()
                    )
            
            let $communityIdMap         :=
                map:merge(if (empty($datasetDecorProjectId) or $projectId = $datasetDecorProjectId) then () else map:entry($datasetDecorProjectId, ($datasetDecorProjectPrefix)))
            
            return 
                if ($communities) then utillib:mergeDatasetTreeWithCommunity($fullDatasetTree, $communities, $communityIdMap) else ($fullDatasetTree)
        )
    else ()    
};

declare %private function utillib:buildTransactionMap($datasetOrTransaction as element()) as map(*)? {
    
   map:merge((
        map:entry('transaction', <transaction>{$datasetOrTransaction/@*}</transaction>)
        ,
        for $concept in $datasetOrTransaction/representingTemplate/concept[@ref]
        let $de-id              := $concept/@ref
        group by $de-id
        return map:entry($de-id[1], $concept[1])
    ))
};

(: only children with non-absent descendants, or everything if this is a plain dataset expand
    the conceptnamemap is for performance on datasets with many sibling concepts so we calculate names only once :)
declare %private function utillib:buildFullDatasetConceptTree($datasetOrTransaction as element(), $conceptId as xs:string?, $language as xs:string?, $xpathDoc as node()?, $oidnamemap as item()?, $dataset as element(dataset), $datasetDecor as element(decor), $transactions as element(transaction)*, $mergeDatasetWithUsage as xs:boolean, $fullTree as xs:boolean, $recurseContainedTransactions as xs:boolean) as element()* {
    
    (: only for transactions: if the xpaths are provided, insert xpath and hl7 datatype :)
    let $isTransaction          := $datasetOrTransaction[self::transaction]
    let $xpaths                 := if ($xpathDoc and $isTransaction) then $xpathDoc//transactionXpaths[@ref = $datasetOrTransaction/@id][1] else ()
    let $transactionconceptmap  := if ($isTransaction) then utillib:buildTransactionMap($datasetOrTransaction) else ()
    
    return
        if (empty($transactionconceptmap)) then
            if (empty($conceptId)) then (
                let $conceptset         := $dataset/concept
                let $conceptnamemap     := utillib:buildConceptNameMap($conceptset, $language)
                for $concept in $dataset/concept
                return utillib:getFullConcept($datasetDecor, $concept, $language, $xpaths, (), $oidnamemap, $transactionconceptmap, $conceptnamemap, $transactions, $mergeDatasetWithUsage, $fullTree, $recurseContainedTransactions)
            )
            else (
                let $conceptset         := $dataset/concept[(@id|@ref) = $conceptId]
                let $conceptnamemap     := utillib:buildConceptNameMap($conceptset, $language)
                for $concept in $dataset//concept[(@id|@ref) = $conceptId]
                return utillib:getFullConcept($datasetDecor, $concept, $language, $xpaths, (), $oidnamemap, $transactionconceptmap, $conceptnamemap, $transactions, $mergeDatasetWithUsage, $fullTree, $recurseContainedTransactions)
            )
        else (
            if (empty($conceptId)) then (
                let $conceptset         := $dataset/concept[.[map:contains($transactionconceptmap, @id)] | descendant::concept[map:contains($transactionconceptmap, @id)]]
                let $conceptnamemap     := utillib:buildConceptNameMap($conceptset, $language)
                for $concept in $conceptset
                return utillib:getFullConcept($datasetDecor, $concept, $language, $xpaths, (), $oidnamemap, $transactionconceptmap, $conceptnamemap, $transactions, $mergeDatasetWithUsage, $fullTree, $recurseContainedTransactions)
            )
            else (
                let $conceptset         := $dataset//concept[.[map:contains($transactionconceptmap, @id)] | descendant::concept[map:contains($transactionconceptmap, @id)]]
                let $conceptnamemap     := utillib:buildConceptNameMap($conceptset, $language)
                for $concept in $conceptset
                return utillib:getFullConcept($datasetDecor, $concept, $language, $xpaths, (), $oidnamemap, $transactionconceptmap, $conceptnamemap, $transactions, $mergeDatasetWithUsage, $fullTree, $recurseContainedTransactions)
            )
        )
};

declare %private function utillib:buildTransactionAttributes($transaction as element(transaction), $decor as element(decor), $language as xs:string?, $oidnamemap as item()?) as element() {
    
    let $representingTemplate   := $transaction/representingTemplate
    let $iddisplay              := map:get($oidnamemap, $transaction/@id)
    let $iddisplay              := if (empty($iddisplay)) then utillib:getNameForOID($transaction/@id, $language, $decor) else ($iddisplay)
    
    return
        <attributes>
        {
            attribute transactionId {$transaction/@id}, 
            attribute transactionEffectiveDate {$transaction/@effectiveDate},
            attribute transactionStatusCode {$transaction/@statusCode},
            if ($transaction/@expirationDate) then attribute transactionExpirationDate {$transaction/@expirationDate} else (),
            if ($transaction/@versionLabel) then attribute transactionVersionLabel {$transaction/@versionLabel} else (),
            if ($transaction/@canonicalUri) then attribute transactionCanonicalUri {$transaction/@canonicalUri} else (),
            if ($transaction/@type) then attribute transactionType {$transaction/@type} else (),
            attribute transactionIddisplay {$iddisplay}
            ,
            if ($representingTemplate[@ref]) then (
                attribute templateId {$representingTemplate/@ref},
                if ($representingTemplate[@flexibility]) then attribute templateEffectiveDate {$representingTemplate/@flexibility} else ()
            ) else ()
            ,
            if ($representingTemplate[@representingQuestionnaire]) then (
                attribute questionnaireId {$representingTemplate/@representingQuestionnaire},
                if ($representingTemplate[@representingQuestionnaireFlexibility]) then attribute questionnaireEffectiveDate {$representingTemplate/@representingQuestionnaireFlexibility} else ()
            ) else ()
        }
        </attributes>
};

declare %private function utillib:buildDatasetRelationship($language as xs:string?, $oidnamemap as item()?, $dataset as element(dataset), $prefix as xs:string) as element(relationship)* {

    for $relationship in $dataset/relationship
    let $referredDataset    := if (string-length($relationship/@ref)=0) then () else utillib:getDataset($relationship/@ref, $relationship/@flexibility)
    return
        <relationship type="{$relationship/@type}" ref="{$relationship/@ref}" flexibility="{$relationship/@flexibility}">
        {
            if ($referredDataset) then (
                $referredDataset/ancestor::decor/project/@prefix,
                attribute iStatusCode {$referredDataset/@statusCode}, 
                if ($referredDataset/@expirationDate) then attribute iExpirationDate {$referredDataset/@expirationDate} else (),
                if ($referredDataset/@versionLabel) then attribute iVersionLabel {$referredDataset/@versionLabel} else (),
                let $iddisplay  := 
                    if (map:contains($oidnamemap, $relationship/@ref)) then map:get($oidnamemap, $relationship/@ref) else utillib:getNameForOID($relationship/@ref, $language, $referredDataset/ancestor::decor)
                return attribute refdisplay {$iddisplay},
                attribute localInherit {$referredDataset/ancestor::decor/project/@prefix = $prefix},
                if ($language = '*') then ($referredDataset/name) else
                if ($referredDataset/name[@language = $language]) then ($referredDataset/name[@language = $language][1]) else (
                    <name language="{if ($language = '*') then $referredDataset/name[1]/@language else $language}">{data($referredDataset/name[1])}</name>
                )
            ) else ()
        }
        </relationship>

};

(:~ Traverses the fullDatasetTree to add community[@name] elements as child of a matching concept. code originated from RetrieveTransaction 

    @param $fullDatasetTree a dataset to merge community info into
    @param $communities is potentially empty list of communities to check for data associated to $fullDatasetTree concepts
    @param $communityIdMap is a map object that holds the mapping for 'foreign' projectId to projectPrefix. key is expected to be the projectId, the value is expected to be an array where array[1] = prefix and array[position() gt 1] = (currently undecided)
:)
declare function utillib:mergeDatasetTreeWithCommunity ($fullDatasetTree as element(), $communities as element()*, $communityIdMap as item()) as element(dataset) {
    
    element {name($fullDatasetTree)}
    {
        $fullDatasetTree/@*
        ,
        for $node in $fullDatasetTree/(* | comment())
        return if ($node instance of element(concept)) then utillib:mergeConceptTreeWithCommunity($node, $communities, $communityIdMap) else ($node)
    }
};

declare function utillib:mergeDatasetWithUsage($dataset as element(), $transactions as element(transaction)*, $datasetPrefix as xs:string) as element() {
    utillib:mergeDatasetWithUsage($dataset, $transactions, $datasetPrefix, true())
};
declare function utillib:mergeDatasetWithUsage($dataset as element(), $transactions as element(transaction)*, $datasetPrefix as xs:string, $recurse as xs:boolean) as element() {
    
    if (empty($transactions)) then $dataset else (
        element {name($dataset)} {
            $dataset/@*,
            $dataset/(node() except concept)
            ,
            if ($recurse) then 
                for $concept in $dataset/concept
                return 
                    utillib:mergeDatasetWithUsage($concept, $transactions, $datasetPrefix, $recurse)
            else ()
            ,
            if ($dataset[usage]) then () else (
                let $inscope    := if ($dataset instance of element(dataset)) then $transactions else $transactions//concept[@ref = $dataset/@id]
                return
                    if ($inscope) then
                        <usage>
                        {
                            
                            for $tx in $inscope/ancestor-or-self::transaction[1]
                            let $txpfx      := $tx/ancestor::decor/project/@prefix
                            return
                                <transaction>
                                {   $tx/@*, 
                                    if ($tx[@url | @ident]) then () else 
                                    if ($txpfx = $datasetPrefix) then () else (
                                        attribute url {$utillib:strDecorServicesURL},
                                        attribute ident {$txpfx}
                                    )
                                    ,
                                    ($tx/name[@language = $dataset/name/@language], $tx/name)[1]
                                }
                                </transaction>
                        }
                        </usage>
                    else ()
            )
        }
    )
};

declare function utillib:getDatasetDiagram($id as xs:string, $effectiveDate as xs:string, $projectPrefixOrId as xs:string?, $projectVersion as xs:string?, $projectLanguage as xs:string?, $conceptId as xs:string?, $conceptEffectiveDate as xs:string?, $filter as xs:string?, $interactive as xs:boolean, $format as xs:string) as element()* {

    let $dconcept               := if ($conceptId) then utillib:getConcept($conceptId, $conceptEffectiveDate, (), $projectLanguage) else ()
        
    let $check                  :=
        if ($conceptId and not($dconcept)) then 
            error($errors:BAD_REQUEST, 'Concept id ''' || $conceptId || ''' effectiveDate ''' || $conceptEffectiveDate || ''' requested but not found. ')
        else()
    
    let $filterStatuses         := if ($filter) then for $p in $filter return tokenize($p, '\s') else ('cancelled', 'rejected', 'deprecated')

    let $datasetOrTransaction   := utillib:getDataset($id, $effectiveDate, $projectPrefixOrId, $projectVersion, $projectLanguage)[1]
    let $datasetOrTransaction   := if ($datasetOrTransaction) then $datasetOrTransaction else utillib:getTransaction($id, $effectiveDate, $projectPrefixOrId, $projectVersion, $projectLanguage)[1]

    let $endUrl                 := if ($datasetOrTransaction[self::transaction]) 
        then '&amp;transactionId=' || $id || '&amp;transactionEffectiveDate=' || encode-for-uri($datasetOrTransaction/@effectiveDate)
        else '&amp;datasetId=' || $id || '&amp;datasetEffectiveDate=' || encode-for-uri($datasetOrTransaction/@effectiveDate)
    let $baseUrl                := if ($interactive) 
        then '?version=' || encode-for-uri($projectVersion) || '&amp;language=' || $projectLanguage || '&amp;filter=' || encode-for-uri(fn:string-join($filterStatuses, ' ')) || '&amp;interactive=' || $interactive || '&amp;format=' || $format || $endUrl
        else ()                    
    
    return
        if (empty($datasetOrTransaction)) then () else (
 
            let $projectLanguage    := if (empty($projectLanguage) or $projectLanguage = '*') then $datasetOrTransaction/ancestor::decor[1]/project/@defaultLanguage else $projectLanguage
                                
            let $fullDatasetTree    := 
                if (empty($projectVersion)) then utillib:getFullDatasetTree($datasetOrTransaction, $conceptId, $conceptEffectiveDate, $projectLanguage, (), false(), (), ())
                else if ($datasetOrTransaction[self::dataset]) then $datasetOrTransaction 
                else 
                    $setlib:colDecorVersion//transactionDatasets[@versionDate = $projectVersion][@language = $projectLanguage]//dataset[@transactionId = $datasetOrTransaction/@id][@transactionEffectiveDate = $datasetOrTransaction/@effectiveDate]    
     
            let $concept            := if (empty($conceptId)) then $fullDatasetTree else ($fullDatasetTree/concept[1])
             
            return            
                (: if xml is chosen just give the retrieved concept :)
                if ($format = 'xml') then $concept
                (: if svg return the concept as an svg-diagram with interactive features :)
                else if ($concept[not(@statusCode = $filterStatuses)]) then utilsvg:convertConcept2Svg($concept, $projectLanguage, $filterStatuses, $dconcept, $baseUrl)
                else ()
        )
};

(:~ Check for a few inconsistencies in "live" datasets that have no other solution than backend repair. Return true() or error() :)
declare function utillib:checkDatasetConsistency($datasets as element(dataset)*) as xs:boolean {
    
    if ($datasets/ancestor::decor/@versionDate) then true() else ( 
        let $condition              := $datasets//concept[inherit][contains]
        let $check                  :=
            if (empty($condition)) then () else (
                let $locations      :=
                    for $c in $condition
                    let $projectPrefix          := $c/ancestor::decor/project/@prefix
                    let $projectVersion         := $c/ancestor::decor/@versionDate
                    return
                        $c/@id || ' (' || $projectPrefix || ' release ''' || $projectVersion || ''')'
                return
                error($errors:SERVER_ERROR, 'Found ' || count($condition) || ' dataset concept(s) that have both inherit and contains. Alert your administrator as this should not be possible. Concepts: ' || string-join($locations, ', '))
            )
        let $condition              := $datasets//concept[contains][* except (comment | contains | history | concept[@statusCode = 'new'])]
        let $check                  :=
            if (empty($condition)) then () else (
                let $locations      :=
                    for $c in $condition
                    let $projectPrefix          := $c/ancestor::decor/project/@prefix
                    let $projectVersion         := $c/ancestor::decor/@versionDate
                    return
                        $c/@id || ' (' || $projectPrefix || ' release ''' || $projectVersion || ''')'
                return
                error($errors:SERVER_ERROR, 'Found ' || count($condition) || ' dataset concept(s) that have contains + other element(s) than comment. Alert your administrator as this should not be possible. Concepts: ' || string-join($locations, ', '))
            )
        let $condition              := $datasets//concept[inherit][* except (comment | concept | inherit | history)]
        let $check                  :=
            if (empty($condition)) then () else (
                let $locations      :=
                    for $c in $condition
                    let $projectPrefix          := $c/ancestor::decor/project/@prefix
                    let $projectVersion         := $c/ancestor::decor/@versionDate
                    return
                        $c/@id || ' (' || $projectPrefix || ' release ''' || $projectVersion || ''')'
                return
                error($errors:SERVER_ERROR, 'Found ' || count($condition) || ' dataset concept(s) that have inherit + other element(s) than comment or concept. Alert your administrator as this should not be possible. Concepts: ' || string-join($locations, ', '))
            )
        
        return true()
    )
};

(: ==================================== SCENARIO FUNCTIONS ================================================:)

(:~ Return scenario based on id and optionally effectiveDate. If effectiveDate is empty, the latest version is returned
    @param $sc-id   - required dataset/@id
    @param $sc-ed   - optional dataset/@effectiveDate
    @return exactly 1 scenario or nothing if not found
    @since 2015-04-27
:)
declare function utillib:getScenario($id as xs:string, $effectiveDate as xs:string?) as element(scenario)? {
    utillib:getScenario($id, $effectiveDate,(),())
};
(:~ Return the live scenario if param decorVersion is not a dateTime OR 
    compiled, archived/released DECOR scenario based on scenario/@id|@effectiveDate and decor/@versionDate.
    Released/compiled matches could be present in multiple languages. Use the parameters @language to select the right one.
    
    @param $sc-id           - required scenario/@id
    @param $sc-ed           - optional scenario/@effectiveDate
    @param $decorVersion    - optional decor/@versionDate
    @param $language        - optional decor/@language. Only relevant with parameter $decorVersion. Empty uses decor/project/@defaultLanguage, '*' selects all versions, e.g. 'en-US' selects the US English version (if available)
    @return exactly 1 live scenario, or 1 or more archived DECOR version instances or nothing if not found
    @since 2015-04-29
:)
declare function utillib:getScenario($id as xs:string, $effectiveDate as xs:string?, $decorRelease as xs:string?) as element(scenario)* {
    utillib:getScenario($id, $effectiveDate, $decorRelease,())
};
declare function utillib:getScenario($id as xs:string, $effectiveDate as xs:string?, $decorRelease as xs:string?, $decorLanguage as xs:string?) as element(scenario)* {
    utillib:getScenario($id, $effectiveDate, (), $decorRelease, $decorLanguage)
};
declare function utillib:getScenario($id as xs:string, $effectiveDate as xs:string?, $decorOrPrefixOrId as item()?, $decorRelease as xs:string?, $decorLanguage as xs:string?) as element(scenario)* {

    let $objects                :=
        if (empty($decorOrPrefixOrId)) then
            $setlib:colDecorData//scenario[@id = $id][ancestor::scenarios]
        else (
            utillib:getDecor($decorOrPrefixOrId, $decorRelease, $decorLanguage)//scenario[@id = $id][ancestor::scenarios]
        )
    
    let $flexibility  := if ($effectiveDate castable as xs:dateTime) then $effectiveDate else max($objects[@effectiveDate]/xs:dateTime(@effectiveDate))
    return
        $objects[@effectiveDate = string($flexibility)]

};

(: ==================================== TEMPLATE FUNCTIONS ================================================:)

(:~ Return zero or more templates as-is

@param $id            - required. Identifier of the template to retrieve
@param $effectiveDate - optional. null gets all versions, yyyy-mm-ddThh:mm:ss gets this specific version, anything that doesn't cast to xs:dateTime gets latest version
@return Matching templates
@since 2025-01-24
:)
declare function utillib:getTemplateById($id as xs:string, $effectiveDate as xs:string?) as element(template)* {
    
    if (empty($effectiveDate)) then 
        let $t1                 := $setlib:colDecorData//template[@id = $id]
        let $t2                 := $setlib:colDecorCache//template[@id = $id]
        return $t1 | $t2
    else
    if ($effectiveDate castable as xs:dateTime) then (
        let $t1                 := $setlib:colDecorData//template[@id = $id][@effectiveDate = $effectiveDate]
        let $t2                 := $setlib:colDecorCache//template[@id = $id][@effectiveDate = $effectiveDate]
        return $t1 | $t2
    )
    else (
        let $t1                 := $setlib:colDecorData//template[@id = $id]
        let $t2                 := $setlib:colDecorCache//template[@id = $id]
        let $tall               := $t1 | $t2
        let $tmax               := string(max($tall/xs:dateTime(@effectiveDate)))
        return $tall[@effectiveDate = $tmax]
    )
};

(:~ Return zero or more templates as-is

@param $id            - required. Identifier of the template to retrieve
@param $effectiveDate - optional. null gets all versions, yyyy-mm-ddThh:mm:ss gets this specific version, anything that doesn't cast to xs:dateTime gets latest version
@param $decorOrPrefix - required. determines search scope. pfx- limits scope to this project only
@return Matching templates
@since 2025-01-25
:)
declare function utillib:getTemplateById($id as xs:string, $effectiveDate as xs:string?, $decorOrPrefix as item()) as element(template)* {
    utillib:getTemplateById($id, $effectiveDate, $decorOrPrefix, (), ())
};

(:~ Return zero or more templates as-is

@param $id            - required. Identifier of the template to retrieve
@param $effectiveDate - optional. null gets all versions, yyyy-mm-ddThh:mm:ss gets this specific version, anything that doesn't cast to xs:dateTime gets latest version
@param $decorOrPrefix - required. determines search scope. pfx- limits scope to this project only
@param $decorVersion  - optional. if empty defaults to current version. if valued then the template will come explicitly from that archived project version which is expected to be a compiled version
@param $language      - optional. Language compilation. Defaults to project/@defaultLanguage.
@return Matching templates
@since 2025-01-25
:)
declare function utillib:getTemplateById($id as xs:string, $effectiveDate as xs:string?, $decorOrPrefix as item(), $decorVersion as xs:string?, $language as xs:string?) as element(template)* {

    let $decor                  := utillib:getDecor($decorOrPrefix, $decorVersion, $language)
    let $decors                 := if (empty($decorVersion)) then utillib:getBuildingBlockRepositories($decor, (), $utillib:strDecorServicesURL) else $decor
    
    return
        if (empty($effectiveDate)) then
            $decors//template[@id = $id]
        else
        if ($effectiveDate castable as xs:dateTime) then 
            $decors//template[@id = $id][@effectiveDate = $effectiveDate]
        else (
            let $templates      := $decors//template[@id = $id]
            return $templates[@effectiveDate = string(max($templates/xs:dateTime(@effectiveDate)))]
        ) 
};

(:~ Build a map that has template id+effectiveDate as key and all template meta properties (name, displayName, versionLabel, ident, url etc.) as value :)
declare function utillib:buildTemplateMap($objects as element()*) as map(*)? {
    
    map:merge(
        for $scenariosOrTransactions in $objects
        let $decor          := $scenariosOrTransactions[1]/ancestor::decor/project
        for $representingTemplate in $scenariosOrTransactions/descendant-or-self::representingTemplate[@ref[not(. = '')]]
        let $tmid           := $representingTemplate/@ref
        let $tmed           := $representingTemplate/@flexibility[. castable as xs:dateTime]
        let $tmided         := concat($tmid, $tmed)
        group by $tmided
        return (
            let $tmid       := $representingTemplate[1]/@ref
            let $tmed       := $representingTemplate[1]/@flexibility[. castable as xs:dateTime]
            let $templates  :=
                if ($tmed castable as xs:dateTime) then (
                    let $t1 := $setlib:colDecorData//template[@id = $tmid][@effectiveDate = $tmed]
                    let $t2 := $setlib:colDecorCache//template[@id = $tmid][@effectiveDate = $tmed]
                    return ($t1, $t2)
                )
                else (
                    let $t1 := $setlib:colDecorData//template[@id = $tmid]
                    let $t2 := $setlib:colDecorCache//template[@id = $tmid]
                    let $tmed   := max(($t1/xs:dateTime(@effectiveDate), $t2/xs:dateTime(@effectiveDate)))
                    return ($t1, $t2)[@effectiveDate = $tmed]
                )
            return
                map:entry
                ($tmided, 
                <template>
                    {$templates[1]/(@* except (@ident|@url)),
                        if ($templates[1]/ancestor::cacheme) then (
                            attribute ident {$templates[1]/ancestor::cacheme/@bbrident},
                            attribute url {$templates[1]/ancestor::cacheme/@bbrurl}
                        ) 
                        else if ($decor/project/@prefix = $templates[1]/ancestor::decor/project/@prefix) then () else (
                            attribute ident {$templates[1]/ancestor::decor/project/@prefix},
                            attribute url {utillib:getServerURLServices()}
                        )
                    }
                </template>)
        )
    )
};

declare %private function utillib:getOverridingConcepts($containedTransactions as element(containedTransaction)*) as element(containedConcept)*  {
    
    for $containedConcept in $containedTransactions/descendant-or-self::containedConcept[(@* except (@ref | @flexibility)) | *]
    return if ($containedConcept[containedTransaction][not(obligation | context | condition | enableWhen | terminologyAssociation | identifierAssociation)]) then utillib:getOverridingConcepts($containedConcept/containedTransaction) else $containedConcept
       
};

declare %private function utillib:buildFinalConcept($overridingConcept as element(containedConcept)?, $originalTransactionConcept as element(), $defaultLanguage as xs:string) as element(finalConcept) {

    (: for final concept consider overriding concept before referred transaction concept :)
    (: this part for discussion ... you could say that you 'have' to pick conditions from $finalConf = C and enableWhen from $finalEnableBehavior rather than allow them maybe be inconsistent :)
    let $finalConf              := ($overridingConcept[@conformance], $originalTransactionConcept[@conformance])[1]
    let $finalIsConditional     := ($overridingConcept/@conformance = 'C' or $originalTransactionConcept/@conformance = 'C')  
    let $finalConditions        := if ($finalIsConditional) then utillib:prepareConceptCondition(($overridingConcept/condition, $originalTransactionConcept/condition)[1], $defaultLanguage) else ()
    
    let $finalMin               := if ($finalIsConditional) then 
       ($overridingConcept[@conformance = 'C'], $originalTransactionConcept[@conformance = 'C'])[1] 
       else ($overridingConcept[@minimumMultiplicity], $originalTransactionConcept[@minimumMultiplicity])[1]
                              
    let $finalMax                   := if ($finalIsConditional) then 
       ($overridingConcept[@conformance = 'C'], $originalTransactionConcept[@conformance = 'C'])[1] 
       else ($overridingConcept[@maximumMultiplicity], $originalTransactionConcept[@maximumMultiplicity])[1]
    
    let $finalMand              := ($overridingConcept[@isMandatory], $originalTransactionConcept[@isMandatory])[1]
    let $finalEnableBehavior    := ($overridingConcept[@enableBehavior], $originalTransactionConcept[@enableBehavior])[1]
    let $finalEnableWhen        := ($overridingConcept[enableWhen], $originalTransactionConcept[enableWhen])[1]
    let $finalObligations       := ($overridingConcept[obligation], $originalTransactionConcept[obligation])[1]
    let $finalContext           := ($overridingConcept[context], $originalTransactionConcept[context])[1]
    let $finalTermAssoc         := ($overridingConcept[terminologyAssociation], $originalTransactionConcept[terminologyAssociation])[1]
    let $finalAddAssoc          := ($overridingConcept[additionalAssociation], $originalTransactionConcept[additionalAssociation])[1]
    let $finalIdAssoc           := ($overridingConcept[identifierAssociation], $originalTransactionConcept[identifierAssociation])[1]
    
    return
        <finalConcept>
        {
            attribute minimumMultiplicity {if ($finalMin) then utillib:getMinimumMultiplicity($finalMin) else ('0')},
            attribute maximumMultiplicity {if ($finalMax) then utillib:getMaximumMultiplicity($finalMax) else ('*')},
            if ($finalMand/@isMandatory = 'true') then attribute conformance {'M'} else $finalConf/@conformance[not(. ='')],
            attribute isMandatory {$finalMand/@isMandatory = 'true'},
            $finalEnableBehavior/@enableBehavior
            ,
            $finalObligations/obligation,
            $finalContext/context,
            $finalConditions,
            if (($finalIsConditional or $finalEnableBehavior)) then $finalEnableWhen/enableWhen else (),
            $finalTermAssoc/terminologyAssociation,
            $finalAddAssoc/additionalAssociation,
            $finalIdAssoc/identifierAssociation
        }
        </finalConcept>
};

declare %private function utillib:buildContainedConcept($originalTransactionConcept as element(concept), $originalConcept as element(concept), $representingTemplatesSoFar as element(representingTemplate)*, $concept as element(concept), $containedTransactionsSoFar as element(containedTransaction)*,  $containedTransaction as element(containedTransaction), $defaultLanguage as xs:string, $nextLevel as xs:boolean, $path as xs:string?, $circulairLevel as xs:integer?) as element(containedConcept) {
    
    (: $representingTemplatesSoFar     = a build sequence of sourceRepresentingTemplates  the order is from the toplevel sourceRepresentingTemplate [(last())] to the 'current' sourceRepresentingTemplates [1] where the containedTransaction is from :)
    (: $concept                         = the current concept in the datasettree based on the (nested) contained transaction :)
    (: $representingTemplate            = the representingTemplate of the (nested) contained transaction :)
    (: $containedTransactions           = a build sequence of containedTransactions  the order is from the toplevel containedTransaction [(last())] to the 'current' containedTransaction [1] where the representingTemplate is from 
        - with nesting circulair transactions the 'current' might not be the first, so the REAL current containedTransaction is also given as a parameter - we need it for determine the circulairConcept :)
    (: $path                            = builded target path in the (nested) containedConcept, it targets the path back to the original containedTransaction :)
    (: $circulairLevel                  = level of a nested transaction referring to itself :)
    
    (: At minimum there is a top level containedConcept that matches the contains concept of the parent :)
    let $toplevelContainedConcept   := $originalTransactionConcept/containedTransaction/containedConcept[@ref = $concept/contains/@ref]
    let $toplevelContainedConcept   := if ($toplevelContainedConcept[@flexibility]) then $toplevelContainedConcept[@flexibility = $concept/contains/@flexibility][1] else $toplevelContainedConcept[1]
    
    (: let's avoid circular containedTransaction checking if the contained transaction is not referring to itself :)
    let $circulairConcept           := $representingTemplatesSoFar/concept[@ref = $containedTransaction/containedConcept/@ref]
    let $circulairLevel             := if ($circulairConcept/@ref = $concept/@id) then $circulairLevel+1 else $circulairLevel
    
    (: next to it we have a sequence of containedTransactions where the first is the toplevel containedTransaction - so lets find ALL overriding concepts  :)
    let $overridingConcepts         := $containedTransactionsSoFar/descendant-or-self::containedConcept[@ref = $originalTransactionConcept/@ref][(@* except (@ref | @flexibility)) | (* except containedTransaction)]

    let $otherOverridingConcepts    := if ($containedTransactionsSoFar/descendant-or-self::containedConcept[@ref = $originalTransactionConcept/@ref]) then utillib:getOverridingConcepts($containedTransactionsSoFar) else ()
    
    (: the REAL overridingConcept is the the most toplevel so the first one we found, but if we are deeper nested in the circulair it is the last one within the containedTransaction :)
    let $overridingConcept          := if ($circulairLevel > 1) then $overridingConcepts[count($overridingConcepts)] else $overridingConcepts[1]

    let $overridingContainedConcept := utillib:buildTransactionConcept($overridingConcept, $defaultLanguage)

    (: we know it's the current override when the REAL overridingConcept is in from the top level representingTemplate transaction :)
    let $isCurrentOverride          :=  ($overridingConcept/ancestor::transaction/@id)[last()] = ($representingTemplatesSoFar[1]/ancestor::transaction/@id)[last()]

    (: now we have to determine the REAL 'originalTransactionConcept' - it can be an earlier made override on the REAL 'originalTransactionConcept' :)
    (: if it's a circulair containedTransaction the original is inherited from the override of the above containedTransaction' :)
    let $posOrg                     := if (count($overridingConcepts) > 1) then count($overridingConcepts)-1 else 1
    let $originalTransactionConcept := 
        if ($overridingConcept) then 
            switch ($circulairLevel)
            case 0 return if ($isCurrentOverride) then ($overridingConcepts[2], $originalTransactionConcept)[1] else $overridingConcept
            case 1 return if (count($containedTransactionsSoFar) = 1) then $originalTransactionConcept else ($overridingConcepts[$posOrg])
            default return if (count($containedTransactionsSoFar) = 1) then $overridingConcept else ($overridingConcepts[$posOrg])
        else $originalTransactionConcept
       
    let $originalContainedConcept   := utillib:buildTransactionConcept($originalTransactionConcept, $defaultLanguage)
       
    (: override is determined by 
        - first locate a containedConcept 
            - if so, true 
        - and if so - comparing the elementstrings from original and override - these are build the same way in buildTransactionConcept 
            - if they are not equal - no override
    :)
    let $isOverride                 := if ($isCurrentOverride and $overridingConcept) then not(utillib:buildElementString($originalContainedConcept) eq utillib:buildElementString($overridingContainedConcept)) else false()
    
    (: add @absent=true for a non-override topLevel containedConcept in a nested (circulair) containedTransaction  - see prepareContainedConcept  :)
     let $absent                    := if ($isOverride) then () else
         if (exists($toplevelContainedConcept) and not(exists($otherOverridingConcepts))) then 
         (
            if ($circulairLevel > 0) then (
                if ($circulairConcept/@ref = $originalTransactionConcept/@ref) then () else true()
            )
            else if ($isCurrentOverride = false()) then true() else ()
          )
          else ()
    
    (: path is needed to determine the concept details, is used as an extra parameter in GET concept &path 
         api/concept/[CP.Organization.name id]/[CP.Organization.name eff]?transactionId=2&transactionEffectiveDate=X&path=[CP1 id]/[Organization id]/[Organization.name id]
    :)
    
    let $conceptpath                := $path || '/' || $originalTransactionConcept/@ref
    
    let $finalConcept               := utillib:buildFinalConcept($overridingConcept, $originalTransactionConcept, $defaultLanguage)
    (: we need this associations building the containedConceptFull - from there they are out of scope :)
    let $associations               := if ($overridingConcept[terminologyAssociation or additionalAssociation or identifierAssociation] ) then 
        utillib:getConceptAssociations($overridingConcept, $originalConcept, false(), 'normal', true(), $defaultLanguage) else ()

    let $overrideTransactionId      := ($overridingConcept/ancestor::transaction/@id)[last()]
    
    return    
    <containedConcept>
    {
        $originalTransactionConcept/@ref,
        $originalTransactionConcept/@flexibility,
        (: take the status code of the original concept :)
        $originalConcept/@statusCode,
        $originalConcept/@type,
        attribute path {$conceptpath}
        ,
        if ($absent = true()) then attribute absentForUpdate {$absent} else (),

        if ($concept/contains and $originalTransactionConcept/containedTransaction) then () else (
            (: indicate whether there are overrides or not :)
            attribute isOverride {$isOverride},
            if ($overrideTransactionId) then attribute overrideTransactionId {$overrideTransactionId} else ()
        )
        ,
        if ($concept/contains and $originalTransactionConcept/containedTransaction) then () else (
            (: first the original card conf etc :)
            <originalConcept>
            {
                $originalContainedConcept/@*,
                $originalContainedConcept/*
            }
            </originalConcept>
            ,
            (: then the computed final complete card conf - also the update of a contained concept:)
            $finalConcept,
            if ($isOverride) then
                <overrides>
                {
                    $overridingConcept/(@* except (@ref | @flexibility)),
                    $overridingConcept/*
                }
                </overrides>
            else ()
            ,
            $associations
        )
    }
    </containedConcept>
};

declare %private function utillib:buildConceptContains($concept as element(concept), $originalConcept as element(concept)?, $inheritConcept as element(concept)?, $oidnamemap as item()?) as element(contains)? {

    (:  normally we inherit directly from the source, but if we don't we need to know if the final thing before the original has a 
        contains relationship with the original. If it does we want to add that contains element into the compiled/fullConcept. The 
        function utillib:getOriginalConcept will get the hierarchy of nested inherit/contains elements all the way up to the originalConcept :)
    let $finalInherit           := if ($inheritConcept[inherit]) then utillib:getOriginalConcept($inheritConcept/inherit)/descendant-or-self::inherit[last()] else ()
    let $finalInherit           := if ($finalInherit) then utillib:getConcept($finalInherit/@ref, $finalInherit/@effectiveDate) else ()
    
    let $containedConcept           :=
        if ($concept[contains]) then $concept 
        else if ($inheritConcept[contains]) then $inheritConcept 
        else if ($finalInherit[contains]) then $finalInherit 
        else ()
    
    return if ($containedConcept) then
    (
        let $originalContainedConcept   :=
        if ($concept[contains]) then $originalConcept 
        else if ($containedConcept[contains]) then utillib:getOriginalForConcept($containedConcept) 
        else ()
    
        let $originalDataset            := $originalConcept/ancestor::dataset
        let $originalContainedDataset   := $originalContainedConcept/ancestor::dataset
        
        let $defaultLanguage            := $containedConcept/ancestor::decor/project/@defaultLanguage

        let $refdisplay                 := 
        (
        map:get($oidnamemap, $containedConcept/contains/@ref), 
        utillib:getNameForOID($containedConcept/contains/@ref, $defaultLanguage, $originalContainedConcept/ancestor::decor)
        )[1]
        
        return
        <contains>
        {
            $containedConcept/contains/@ref, 
            $containedConcept/contains/@flexibility,
            $originalContainedConcept/ancestor::decor/project/@prefix,
            if ($originalContainedConcept) then (
                attribute datasetId {$originalContainedConcept/ancestor::dataset/@id},
                attribute datasetEffectiveDate {$originalContainedDataset/@effectiveDate},
                attribute datasetStatusCode {$originalContainedDataset/@statusCode},
                if ($originalDataset[@expirationDate]) then attribute datasetExpirationDate {$originalContainedDataset/@expirationDate} else (),
                if ($originalDataset[@versionLabel]) then attribute datasetVersionLabel {$originalContainedDataset/@versionLabel} else (),
                attribute iType {$originalContainedConcept/@type}, 
                attribute iStatusCode {$originalContainedConcept/@statusCode}, 
                attribute iEffectiveDate {$originalContainedConcept/@effectiveDate},
                if ($originalContainedConcept[@expirationDate]) then attribute iExpirationDate {$originalContainedConcept/@expirationDate} else (),
                if ($originalContainedConcept[@versionLabel]) then attribute iVersionLabel {$originalContainedConcept/@versionLabel} else ()
            ) else ()
            ,
            attribute refdisplay {$refdisplay},
            $containedConcept/contains/localname
        }
        </contains>
    ) else ()
};

declare %private function utillib:buildShortName($concept as element(concept), $language as xs:string, $conceptnamemap as item()?) as xs:string? {

    let $conceptnamemap         := ($conceptnamemap, utillib:buildConceptNameMap($concept/preceding-sibling::concept, $language))[1]

    let $shortName              := map:get($conceptnamemap, $concept/@id)
    (: when multiple names of the same type exist on the same level, we need to make it unique. We postfix with _<leaf node of id>. 
        The leaf node should be more stable than just the sequence in the group :)
    let $matchingPreviousShortNames := false()
    let $matchingPreviousShortNames := 
        $concept/preceding-sibling::concept/@id ! (if (map:get($conceptnamemap, .) = $shortName) then true() else ())
    
    return
        if ($matchingPreviousShortNames = true()) then 
            $shortName || '_' || tokenize(($concept/@id, $concept/@ref)[1], '\.')[last()]
        else $shortName
};

declare %private function utillib:buildXpathRow($concept as element(concept), $xpaths as node(), $parentXpath as xs:string?) {

    (: Calculate the right xpath expression for this concept :)
    (: A single row in xpaths will look like:
    <concept ref="..." effectiveDate="..." elementId="..." xpath="/hl7:ClinicalDocument... etc..." valueLocation="@extension" hl7Type="II"/>
    :)
    (: Find the elements in xpaths which contain a concept corresponding to concept/@id :) 
    (: If no xpaths file is available (it's a dataset, xpaths not generated yet, no xpath for this concept (usually no corresponding elementId in templateAssociation)), then empty :) 
    let $xpathRows              := $xpaths//concept[@ref = $concept/@id]/../..

    (: Try to find the Xpath :)
    return
        if (empty($xpathRows)) then ()
        (: If there's only one xpath for this concept, that's the one :)
        else if (count($xpathRows) = 1) then $xpathRows[1]
        (: If there's more than one, see if we have (exactly) one which starts with our parent's xpath, and pick that one :)
        else (
            if (empty($parentXpath)) 
            then 
                <concept message="Warning: More than one xpath for concept, but no xpath for parent.">
                {
                    $xpathRows ! <xpath>{data(./@xpath)}</xpath>
                }
                </concept> 
            else if (count($xpathRows[starts-with(@xpath, $parentXpath)]) = 1) 
            then $xpathRows[starts-with(@xpath, $parentXpath)][1]
            (: If there is more than one xpath for a concept, and the parent's xpath is not the first part of one of those, then this warning will be hit :)
            else 
                <concept message="Warning: More than one xpath, unable to calculate">
                {
                    $xpathRows ! <xpath>{data(./@xpath)}</xpath>
                }
                </concept>
        )
};

declare %private function utillib:buildValueDomainSets($decor as element(decor), $concept as element(concept)?, $conceptAssociations as element(associations)?, $language as xs:string) as element()*{
        
        for $valueDomain in $concept/valueDomain
        let $conceptLists       := $valueDomain/conceptList ! utillib:getOriginalConceptList(.)
        return (
            <valueDomain>
            {
                $valueDomain/@*,
                for $conceptList in $conceptLists
                return
                    <conceptList>
                    {
                        $conceptList/@*,
                        for $conceptListItem in $conceptList/concept 
                        return (
                            <concept>
                            {
                                $conceptListItem/@*,
                                switch ($language)
                                case '*' return (
                                    $conceptListItem/name,
                                    $conceptListItem/synonym,
                                    $conceptListItem/desc
                                )
                                default return (
                                    $conceptListItem/name[@language=$language][1],
                                    $conceptListItem/synonym[@language=$language],
                                    $conceptListItem/desc[@language=$language][1]
                                )
                            }
                            </concept>
                        )
                    }
                    </conceptList>
                ,
                $valueDomain/property[@*[string-length() gt 0]]
                ,
                for $ex in $valueDomain/example
                return 
                    <example type="{($ex/@type, 'neutral')[1]}">
                    {
                        $ex/@caption, 
                        $ex/node()
                    }
                    </example>
            }
            </valueDomain>
            ,
            (: add enhanced valueSet :)
            $conceptLists ! utillib:getEnhancedValueSet($decor, ., $conceptAssociations, $language)
        )
};

declare %private function utillib:buildImplementation($shortName as xs:string?, $xpathRow as element()?, $concept as element(concept)?) {
    
    <implementation>
    {
        if ($shortName) then attribute shortName {$shortName} else (), 
        if ($xpathRow/@datatype) then attribute hl7Type {$xpathRow/@datatype} else (),
        $xpathRow/@xpath,
        $xpathRow/@message,
        if ($concept/desc) then attribute markdown { markdown:html2markdown(utillib:parseNode($concept/desc[.//text()][1])/node()) } else (),
        if ($xpathRow/ancestor::template) then element templateLocation {$xpathRow/ancestor::template[1]/@*} else (),
        $xpathRow/xpath
    }
    </implementation>
};

declare %private function utillib:buildObligations($concept as element(), $language as xs:string) as element(obligation)* {
    
    for $node in $concept/obligation
    return
        <obligation>
        {
            $node/@*,
            for $child in $node/*
            return
                if ($child[self::actor]) then
                    <actor>
                    {
                        $child/@ref, 
                        if ($language = '*') then $child/ancestor::scenarios/actors/actor[@id = $child/@ref]/name 
                        else $child/ancestor::scenarios/actors/actor[@id = $child/@ref]/(name[@language = $language], name)[1]
                    }
                    </actor>
                else $child
        }
        </obligation>
};

declare %private function utillib:buildProperties($concept as element(concept), $originalConcept as element(concept)?) {
    
    for $ocp in $originalConcept/property
    let $property               :=
        if ($concept[inherit | contains] and $ocp[@name = 'DCM::RequirementId']) then (
            let $requirementsval    := replace(string-join(data($ocp), ''), '\s', '')
            return
                if (contains($requirementsval, '#')) then $requirementsval else (
                    string-join((
                        replace(string-join(data($originalConcept/ancestor::dataset/property[@name = 'DCM::Requirements']), ''), '\s', ''),
                        $requirementsval
                    ), '#')
                )
        ) else $ocp/node()
    
    return
        <property>
        {
            $ocp/@*,
            attribute md5 {utillib:getMD54nodeset($ocp)},
            $property
        }
        </property>
};

declare %private function utillib:buildRelationships($concept as element(concept)?, $oidnamemap as item()?) as element(relationship)* {
    
    for $node in $concept/relationship
    let $relatedConcept         := utillib:getConcept($node/@ref, $node/@flexibility)
    let $relatedOriginalConcept := utillib:getOriginalForConcept($relatedConcept)
    let $refdisplay             := ($node/@refdisplay, map:get($oidnamemap, $node/@ref), utillib:getNameForOID($node/@ref, $relatedConcept/ancestor::decor/project/@defaultLanguage, $relatedConcept/ancestor::decor))[1]
    
    return
        <relationship>
        {
            $node/@type, 
            $node/@ref, 
            $node/@flexibility, 
            attribute refdisplay {$refdisplay},
            $relatedConcept/ancestor::decor/project/@prefix,
            if ($relatedConcept) then (
                $relatedConcept/ancestor::dataset/(@id, @effectiveDate, @statusCode, @expirationDate, @versionLabel) !
                attribute {concat('dataset', upper-case(substring(local-name(.), 1, 1)), substring(local-name(.), 2))} {.}
                ,
                $relatedConcept/(@type, @effectiveDate, @statusCode, @expirationDate, @versionLabel) !
                attribute {concat('i', upper-case(substring(local-name(.), 1, 1)), substring(local-name(.), 2))} {.}
            ) else ()
            ,
            $relatedConcept/ancestor::dataset[1]/name ! <datasetName>{./@*, ./node()}</datasetName>,
            $relatedOriginalConcept/name
        }
        </relationship>
};

declare %private function utillib:buildFinalRelationship($concept as element(concept), $originalConcept as element(concept)?, $conceptContains as element (contains)?, $oidnamemap as item()?) as element(relationship)? {
    
    (: add final inherit/contains in a potential chain of inheritance as relationship if it is not a direct original :)
    let $doFinalRelationship    := 
        if ($concept[inherit | contains]) then
            if (
                $concept/inherit[@ref = $originalConcept/@id][@effectiveDate = $originalConcept/@effectiveDate] or
                $concept/contains[@ref = $conceptContains/@ref][@flexibility = $conceptContains/@flexibility]
            ) then false() else true()
        else false()
    
    let $refdisplay             := (map:get($oidnamemap, $originalConcept/@id), string(utillib:getNameForOID($originalConcept/@id, $originalConcept/ancestor::decor/project/@defaultLanguage, $originalConcept/ancestor::decor)))[1]
    
    return
    if ($doFinalRelationship) then
        <relationship>
        {
            attribute type {"EQUIV"},
            attribute ref {$originalConcept/@id},
            attribute flexibility {$originalConcept/@effectiveDate},
            attribute refdisplay {$refdisplay},
            $originalConcept/ancestor::decor/project/@prefix,
            if ($originalConcept) then (
                $originalConcept/ancestor::dataset/(@id, @effectiveDate, @statusCode, @expirationDate, @versionLabel) !
                attribute {concat('dataset', upper-case(substring(local-name(.), 1, 1)), substring(local-name(.), 2))} {.}
                ,
                $originalConcept/(@type, @effectiveDate, @statusCode, @expirationDate, @versionLabel) !
                attribute {concat('i', upper-case(substring(local-name(.), 1, 1)), substring(local-name(.), 2))} {.}
            ) else ()
            ,
            $originalConcept/ancestor::dataset[1]/name ! <datasetName>{./@*, ./node()}</datasetName>,
            $originalConcept/name
        }
        </relationship>
    else ()
};

declare %private function utillib:buildAssociations($conceptAssociations as element(associations)?, $valueDomainSets as element()*) as element()*{

    for $item in ($conceptAssociations/terminologyAssociation, $conceptAssociations/additionalAssociation)
    (: Quite often the displayName is not present on terminologyAssociation, but is there in $concept/valueSet/concept
    If it is, we pick it up there to avoid hitting the expensive getDisplayNameFromCodesystem :)
    let $displayName    := 
        if ($item/@code) then
            if ($item/@displayName[not(. = '')]) then () else (
                $valueDomainSets//concept[@code = $item/@code][@codeSystem = $item/@codeSystem]/@displayName |
                $valueDomainSets//exception[@code = $item/@code][@codeSystem = $item/@codeSystem]/@displayName
            )[1]
        else ()
    order by name($item) descending, $item/@conceptId/replace(replace(., '\.', '.0000000000'), '.0*([0-9]{9,})', '.$1'), $item/@codeSystem/replace(replace(concat(., '.'), '\.', '.0000000000'), '.0*([0-9]{9,})', '.$1'), $item/@valueSet/replace(replace(concat(., '.'), '\.', '.0000000000'), '.0*([0-9]{9,})', '.$1')
    return
        element {name($item)}
        {
            $item/@*[not(. = '')],
            if (empty($displayName)) then () else attribute displayName {$displayName},
            if ($item[self::terminologyAssociation]) then (
                $item/designation, 
                $item/desc
            )
            else (
                $item/short, 
                $item/desc, 
                $item/usage
            )
        }
    ,
    for $item in $conceptAssociations/identifierAssociation
    order by $item/@ref/replace(replace(concat(., '.'), '\.', '.0000000000'), '.0*([0-9]{9,})', '.$1')
    return <identifierAssociation>{$item/@*[not(. = '')], $item/node()}</identifierAssociation>
};

<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:loc="urn:nictiz" xmlns:xs="http://www.w3.org/2001/XMLSchema" exclude-result-prefixes="#all" version="2.0">
    
    <xsl:output method="xhtml" indent="yes" omit-xml-declaration="yes" media-type="text/html" encoding="UTF-8"/>
    
    <xsl:param name="language">nl-NL</xsl:param>
    <xsl:param name="focusProjects"/>
    <xsl:variable name="self" select="." as="document-node()"/>
    <xsl:variable name="focusPrefixes" select="distinct-values(for $p in tokenize(normalize-space($focusProjects), '[\s,]')[not(. = '')] return $self//overview/project/dataset/concept/project[@id = $p or @prefix = $p]/@prefix)" as="xs:string*"/>
    <xsl:variable name="projects" select="if (empty($focusProjects[not(. = '')])) then distinct-values($self//overview/project/dataset/concept/project/@prefix) else $focusPrefixes"/>
    
    <xsl:template match="/">
        <xsl:variable name="theAD2link" select="descendant::overview[1]/meta/sourceAD2/@value"/>
        <html>
            <head>
                <meta charset="utf-8"> </meta>
                <title>Overzicht van gebruik</title>
                <style>
                    <xsl:text>
    * {font-family: Verdana; font-size: 12px;}
    caption {font-weight:bold; background-color: #ddd;}
    thead {background-color: #ddd;}
    tr.projectBody th, tr.projectBody td {
        display: table-cell;
    }
    tr:nth-child(even) {background-color: #eee;}
    th {text-align: left; vertical-align: top;}
    th.projectHeader { border-top: 2px solid black; border-bottom: 2px solid black; padding: 0.5em 0.5em; vertical-align: middle; cursor: pointer; }
    td {text-align: left; vertical-align: top;}
    ul {margin-left: 0.5em; padding-left: 1em;}
    ol {margin-left: 0.5em; padding-left: 2em;}
    .node-sdraft, .node-spending, .node-sreview, .node-srejected, .node-snew,
    .node-sopen, .node-sclosed, .node-scancelled, .node-sdeprecated, .node-sretired,
    .node-sfinal, .node-sactive, .node-sinactive, .node-supdate, .node-s {
        background-repeat:no-repeat;
        padding:0 0 0 18px;
        vertical-align: middle;
        line-height:18px;
    }
    .node-sdraft      { background-image:url('https://decor.nictiz.nl/art-decor/img/node-sdraft.png') }
    .node-spending    { background-image:url('https://decor.nictiz.nl/art-decor/img/node-spending.png') }
    .node-sreview     { background-image:url('https://decor.nictiz.nl/art-decor/img/node-sreview.png') }
    .node-srejected   { background-image:url('https://decor.nictiz.nl/art-decor/img/node-srejected.png') }
    .node-snew        { background-image:url('https://decor.nictiz.nl/art-decor/img/node-snew.png') }
    .node-sopen       { background-image:url('https://decor.nictiz.nl/art-decor/img/node-sopen.png') }
    .node-sclosed     { background-image:url('https://decor.nictiz.nl/art-decor/img/node-sclosed.png') }
    .node-scancelled  { background-image:url('https://decor.nictiz.nl/art-decor/img/node-scancelled.png') }
    .node-sdeprecated { background-image:url('https://decor.nictiz.nl/art-decor/img/node-sdeprecated.png') }
    .node-sretired    { background-image:url('https://decor.nictiz.nl/art-decor/img/node-sretired.png') }
    .node-sfinal      { background-image:url('https://decor.nictiz.nl/art-decor/img/node-sfinal.png') }
    .node-sactive     { background-image:url('https://decor.nictiz.nl/art-decor/img/node-sactive.png') }
    .node-sinactive   { background-image:url('https://decor.nictiz.nl/art-decor/img/node-sinactive.png') }
    .node-supdate     { background-image:url('https://decor.nictiz.nl/art-decor/img/node-supdate.png') }
    .node-s           { background-image:url('https://decor.nictiz.nl/art-decor/img/node-s.png') }
    span.collapse     { font-size: 1.5em; }
                    </xsl:text>
                </style>
                <script type="text/javascript" src="resources/scripts/zibreporter.js"> </script>
            </head>
            <body>
                <table>
                    <thead>
                        <th><xsl:text>Ingangsconcept</xsl:text></th>
                        <th><xsl:text>Versie</xsl:text></th>
                        <th>#</th>
                        <xsl:for-each select="$projects">
                            <xsl:sort select="."/>
                            <xsl:variable name="thePrefix" select="."/>
                            <xsl:variable name="theProject" select="($self//project[@prefix = $thePrefix])[1]" as="element(project)"/>
                            <xsl:variable name="projectLanguage" select="$theProject/@defaultLanguage"/>
                            <xsl:variable name="theProjectName" select="$theProject/(name[@language = $language], name[@language = $projectLanguage], name)[1]"/>
                            <th>
                                <a href="{$theAD2link}decor-project--{$thePrefix}">
                                    <span id="_{$theProject/@id}" title="{local-name($theProject)} {for $att in $theProject/@* return name($att) || '=&#34;' || $att || '&#34;'}">
                                        <xsl:value-of select="$theProjectName"/>
                                        <xsl:text> (</xsl:text>
                                        <xsl:value-of select="$thePrefix"/>
                                        <xsl:text>)</xsl:text>
                                    </span>
                                </a>
                            </th>
                        </xsl:for-each>
                    </thead>
                    <tbody>
                        <xsl:apply-templates select="descendant::overview/project"/>
                    </tbody>
                </table>
            </body>
        </html>
    </xsl:template>
    
    <xsl:template match="project">
        <xsl:variable name="projectPrefix" select="@prefix"/>
        <xsl:variable name="projectLanguage" select="@defaultLanguage"/>
        <xsl:variable name="creationDate" select="ancestor::overview[1]/meta/creationDate/@value" as="xs:dateTime"/>
        <xsl:variable name="lastUpdated" select="ancestor::overview[1]/meta/lastUpdated/@value" as="xs:dateTime"/>
        <xsl:variable name="generationDuration" select="$lastUpdated - $creationDate"/>
        <xsl:variable name="hoursDuration" select="hours-from-duration($generationDuration)"/>
        <xsl:variable name="minutesDuration" select="minutes-from-duration($generationDuration)"/>
        <xsl:variable name="secondsDuration" select="seconds-from-duration($generationDuration)"/>
        <xsl:variable name="theAD2link" select="ancestor::overview[1]/meta/sourceAD2/@value"/>
        <xsl:variable name="theProject" select="." as="element(project)"/>
        <xsl:variable name="theProjectName" select="$theProject/(name[@language = $language], name[@language = $projectLanguage], name)[1]"/>
        <tr>
            <th colspan="{count($projects) + 3}" class="projectHeader">
                <span data-id="{$projectPrefix}" onclick="flip(this)" title="Gegenereerd: {format-dateTime($lastUpdated, '[H01]:[m01]u [D01]-[M01]-[Y0001]')}. Generatietijd: {if ($hoursDuration gt 0) then $hoursDuration || 'u' else ()}{if ($minutesDuration gt 0) then $minutesDuration || 'm' else ()}{if ($secondsDuration gt 0) then $secondsDuration || 's' else ()}">
                    <span class="collapse">▼</span>
                    <xsl:value-of select="$theProjectName"/>
                    <xsl:text> - </xsl:text>
                    <xsl:choose>
                        <xsl:when test="dataset">
                            <xsl:choose>
                                <xsl:when test="empty($focusPrefixes)">
                                    <xsl:value-of select="count($theProject/dataset/concept/project/dataset/concept)"/>
                                    <xsl:text> verwijzingen naar concepten uit dit project waarvan </xsl:text>
                                    <xsl:value-of select="count($theProject/dataset/concept/project[not(@prefix = $projectPrefix)]/dataset/concept)"/>
                                    <xsl:text> in andere projecten</xsl:text>
                                    <xsl:text> - status definitief + gekoppeld: </xsl:text>
                                    <xsl:value-of select="count($theProject/dataset/concept[@statusCode = 'final'][project])"/>
                                    <xsl:text> - status definitief + niet gekoppeld: </xsl:text>
                                    <xsl:value-of select="count($theProject/dataset/concept[@statusCode = 'final'][empty(project)])"/>
                                    <xsl:text> - status definitief totaal: </xsl:text>
                                    <xsl:value-of select="count($theProject/dataset/concept[@statusCode = 'final'])"/>
                                    <xsl:text> - alle statussen totaal: </xsl:text>
                                    <xsl:value-of select="count($theProject/dataset/concept)"/>
                                </xsl:when>
                                <xsl:otherwise>
                                    <xsl:value-of select="count($theProject/dataset/concept/project[@prefix = $focusPrefixes]/dataset/concept)"/>
                                    <xsl:text> directe of indirecte verwijzingen binnen focusproject</xsl:text>
                                    <xsl:if test="count($focusPrefixes) gt 1">
                                        <xsl:text>en </xsl:text>
                                    </xsl:if>
                                    <xsl:text> naar concepten uit dit project</xsl:text>
                                    <xsl:text> - status definitief + gekoppeld: </xsl:text>
                                    <xsl:value-of select="count($theProject/dataset/concept[@statusCode = 'final'][project[@prefix = $focusPrefixes]])"/>
                                    <xsl:text> - status definitief + niet gekoppeld: </xsl:text>
                                    <xsl:value-of select="count($theProject/dataset/concept[@statusCode = 'final'][empty(project[@prefix = $focusPrefixes])])"/>
                                </xsl:otherwise>
                            </xsl:choose>
                        </xsl:when>
                        <xsl:otherwise>
                            <xsl:text>geen ingangsconcepten. Mogelijk is de onderliggende data (nog) niet gegenereerd</xsl:text>
                        </xsl:otherwise>
                    </xsl:choose>
                </span>
            </th>
        </tr>
        <xsl:apply-templates select="dataset/concept">
            <xsl:with-param name="projectPrefix" select="$projectPrefix"/>
            <xsl:with-param name="projectLanguage" select="$projectLanguage"/>
        </xsl:apply-templates>
    </xsl:template>
    
    <xsl:template match="concept">
        <xsl:param name="projectPrefix" select="ancestor::project[1]/@prefix"/>
        <xsl:param name="projectLanguage" select="ancestor::project[1]/@defaultLanguage"/>
        <xsl:param name="datasetId" select="ancestor::dataset[1]/@id"/>
        <xsl:param name="datasetEd" select="ancestor::dataset[1]/@effectiveDate"/>
        <xsl:variable name="currentProjects" select="project"/>
        <xsl:variable name="theAD2link" select="ancestor::overview[1]/meta/sourceAD2/@value"/>
        <tr class="projectBody" data-parent-id="{$projectPrefix}">
            <th>
                <a href="{$theAD2link}decor-datasets--{$projectPrefix}?id={$datasetId}&amp;effectiveDate={$datasetEd}&amp;conceptId={@id}&amp;conceptEffectiveDate={@effectiveDate}">
                    <span id="_{@id}.{@effectiveDate}" class="node-s{@statusCode}" title="{ancestor::project[1]/(name[@language = $language], name[@language = $projectLanguage], name)[1] || ': ' || local-name(.)} {for $att in @* return name($att) || '=&#34;' || $att || '&#34;'}">
                        <xsl:value-of select="@iddisplay"/>
                        <xsl:text> </xsl:text>
                        <xsl:value-of select="(name[@language = $language], name[@language = $projectLanguage], name)[1]"/>
                    </span>
                </a>
            </th>
            <td><xsl:value-of select="(@versionLabel, ../@versionLabel)[1]"/></td>
            <td>
                <xsl:value-of select="count(project/dataset/concept)"/>
            </td>
            <xsl:for-each select="$projects">
                <xsl:sort select="."/>
                <xsl:variable name="p" select="."/>
                <xsl:choose>
                    <xsl:when test="$currentProjects[@prefix = $p]">
                        <xsl:apply-templates select="$currentProjects[@prefix = $p]" mode="associations"/>
                    </xsl:when>
                    <xsl:otherwise>
                        <td/>
                    </xsl:otherwise>
                </xsl:choose>
            </xsl:for-each>
        </tr>
    </xsl:template>
    
    <xsl:template match="project" mode="associations">
        <xsl:param name="projectLanguage" select="@defaultLanguage"/>
        <td>
            <!--<xsl:value-of select="(name[@language = $language], name[@language = $projectLanguage], name)[1]"/>
            <xsl:text> (</xsl:text>
            <xsl:value-of select="@prefix"/>
            <xsl:text>)</xsl:text>-->
            <ul>
                <xsl:for-each select="dataset">
                    <xsl:sort select="@effectiveDate" order="ascending"/>
                    <xsl:apply-templates select="." mode="associations"/>
                </xsl:for-each>
            </ul>
        </td>
    </xsl:template>
    
    <xsl:template match="dataset" mode="associations">
        <xsl:param name="projectPrefix" select="ancestor::project[1]/@prefix"/>
        <xsl:param name="projectLanguage" select="ancestor::project[1]/@defaultLanguage"/>
        <xsl:param name="datasetId" select="@id"/>
        <xsl:param name="datasetEd" select="@effectiveDate"/>
        <xsl:variable name="theAD2link" select="ancestor::overview[1]/meta/sourceAD2/@value"/>
        <li>
            <a href="{$theAD2link}decor-datasets--{$projectPrefix}?id={$datasetId}&amp;effectiveDate={$datasetEd}">
                <span id="_{@id}.{@effectiveDate}" class="node-s{@statusCode}" title="{local-name(.)} {for $att in @* return name($att) || '=&#34;' || $att || '&#34;'}">
                    <xsl:value-of select="@iddisplay"/>
                    <xsl:text> </xsl:text>
                    <xsl:value-of select="(name[@language = $language], name[@language = $projectLanguage], name)[1]"/>
                    <xsl:if test="@versionLabel">
                        <xsl:text> (</xsl:text>
                        <xsl:value-of select="@versionLabel"/>
                        <xsl:text>)</xsl:text>
                    </xsl:if>
                </span>
            </a>
            <ol>
                <xsl:apply-templates select="concept" mode="associations"/>
            </ol>
        </li>
    </xsl:template>
        
    <xsl:template match="concept" mode="associations">
        <xsl:param name="projectPrefix" select="ancestor::project[1]/@prefix"/>
        <xsl:param name="projectLanguage" select="ancestor::project[1]/@defaultLanguage"/>
        <xsl:param name="datasetId" select="ancestor::dataset[1]/@id"/>
        <xsl:param name="datasetEd" select="ancestor::dataset[1]/@effectiveDate"/>
        <xsl:variable name="theAD2link" select="ancestor::overview[1]/meta/sourceAD2/@value"/>
        <li>
            <a href="{$theAD2link}decor-datasets--{$projectPrefix}?id={$datasetId}&amp;effectiveDate={$datasetEd}&amp;conceptId={@id}&amp;conceptEffectiveDate={@effectiveDate}">
                <span id="_{@id}.{@effectiveDate}" class="node-s{@statusCode}" title="{local-name(.)} {for $att in @* return name($att) || '=&#34;' || $att || '&#34;'}">
                    <xsl:value-of select="@iddisplay"/>
                    <xsl:text> </xsl:text>
                    <xsl:value-of select="loc:getOriginalConcept(.)/(name[@language = $language], name[@language = $projectLanguage], name)[1]"/>
                    <xsl:if test="@versionLabel">
                        <xsl:text> (</xsl:text>
                        <xsl:value-of select="@versionLabel"/>
                        <xsl:text>)</xsl:text>
                    </xsl:if>
                </span>
            </a>
            <xsl:text> </xsl:text>
            <xsl:choose>
                <xsl:when test="inherit"> via <a href="#_{inherit/@ref}.{inherit/@effectiveDate}">erving</a></xsl:when>
                <xsl:when test="contains"> via <a href="#_{contains/@ref}.{contains/@flexibility}">verwijzing</a></xsl:when>
                <xsl:when test="relationship">
                    <xsl:for-each select="relationship">
                        <xsl:text> via </xsl:text>
                        <a href="#_{@ref}.{@flexibility}">relatie</a>
                        <xsl:text> (</xsl:text>
                        <xsl:value-of select="@type"/>
                        <xsl:text>)</xsl:text>
                    </xsl:for-each>
                </xsl:when>
            </xsl:choose>
        </li>
    </xsl:template>
    
    <xsl:function name="loc:getOriginalConcept" as="element(concept)?">
        <xsl:param name="elem" as="element(concept)?"/>
        <xsl:choose>
            <xsl:when test="$elem/inherit">
                <xsl:variable name="cid" select="$elem/inherit/@ref"/>
                <xsl:variable name="ced" select="$elem/inherit/@effectiveDate"/>
                <xsl:variable name="theConcept" select="$self//concept[@id=$cid][@effectiveDate=$ced]" as="element()*"/>
                <xsl:copy-of select="loc:getOriginalConcept($theConcept[1])[1]"/>
            </xsl:when>
            <xsl:when test="$elem/contains">
                <xsl:variable name="cid" select="$elem/contains/@ref"/>
                <xsl:variable name="ced" select="$elem/contains/@flexibility"/>
                <xsl:variable name="theConcept" select="$self//concept[@id=$cid][@effectiveDate=$ced]" as="element()*"/>
                <xsl:copy-of select="loc:getOriginalConcept($theConcept[1])[1]"/>
            </xsl:when>
            <xsl:otherwise>
                <xsl:copy-of select="$elem"/>
            </xsl:otherwise>
        </xsl:choose>
    </xsl:function>
    
    
</xsl:stylesheet>
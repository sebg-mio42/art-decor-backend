<xsl:stylesheet xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns:xs="http://www.w3.org/2001/XMLSchema" exclude-result-prefixes="xs" version="2.0" xml:space="default">
    <xsl:param name="language" select="language"/>

    <xsl:output indent="yes" method="xml"/>
    <xsl:key name="code" match="concept" use="@code"/>
    <xsl:template match="browsableCodeSystem">
        <CodeSystem xmlns="http://hl7.org/fhir">
            <id value="{@id}"/>
            <url value="{@url}"/>
            <name value="{name}"/>
            <description value="{description}"/>
            <xsl:apply-templates select="concept"/>
        </CodeSystem>
    </xsl:template>
    <xsl:template match="concept">
        <xsl:variable name="theDefinition" select="(definition[@lang = $language], definition)[1]"/>

        <concept xmlns="http://hl7.org/fhir">
            <code value="{@code}"/>
            <display value="{(designation[@lang = $language], designation)[1]}"/>
            <xsl:if test="$theDefinition">
                <definition value="{$theDefinition}"/>
            </xsl:if>
            <!-- test if abstract -->
            <xsl:if test="@abstract = 'true'">
                <property>
                    <code value="notSelectable"/>
                    <valueBoolean value="true"/>
                </property>
            </xsl:if>
            <!-- test if deprecated -->
            <xsl:if test="@statusCode = 'deprecated'">
                <property>
                    <code value="deprecated"/>
                    <valueDateTime value="{@expirationDate}"/>
                </property>
            </xsl:if>
            <xsl:for-each select="concept">
                <xsl:apply-templates select="key('code', @code)"/>
            </xsl:for-each>
            <xsl:for-each select="parent[position() gt 1]">
                <modifierExtension url="http://hl7.org/fhir/StructureDefinition/codesystem-subsumes">
                    <valueCode value="{@code}"/>
                </modifierExtension>
            </xsl:for-each>
        </concept>
    </xsl:template>
</xsl:stylesheet>

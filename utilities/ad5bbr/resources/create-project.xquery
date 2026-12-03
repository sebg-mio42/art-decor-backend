xquery version "3.1";

declare namespace map               = "http://www.w3.org/2005/xpath-functions/map";
declare variable $projectId         := '2.16.840.1.113883.3.1937.777.34';
declare variable $projectPrefix     := 'ad5bbr-';
declare variable $retrieveCodeUrl   := 'http://localhost:8877/exist/apps/decor/services/RetrieveCode';
declare variable $previousBBR    := if (doc-available('../' || $projectPrefix || 'previous-decor.xml')) then doc('../' || $projectPrefix || 'previous-decor.xml')/* else ();
declare variable $r4ReleaseDate     := '2019-10-30T00:00:00';
declare variable $replacedByUrl     := 'http://hl7.org/fhir/StructureDefinition/codesystem-replacedby';
declare variable $conceptCommentUrl := 'http://hl7.org/fhir/StructureDefinition/codesystem-concept-comments';
declare variable $translationUrl    := 'http://hl7.org/fhir/StructureDefinition/translation';
declare variable $conceptProperties := (
    <property code="status" type="code" description="A code that indicates the status of the concept. Typical values are active, experimental, deprecated, and retired" uri="http://hl7.org/fhir/concept-properties#status"/> |
    <property code="inactive" type="boolean" description="True if the concept is not considered active - e.g. not a valid concept any more. Property type is boolean, default value is false. Note that the status property may also be used to indicate that a concept is inactive" uri="http://hl7.org/fhir/concept-properties#inactive"/> |
    <property code="effectiveDate" type="dateTime" description="The date at which the concept status was last changed" uri="http://hl7.org/fhir/concept-properties#effectiveDate"/> |
    <property code="deprecated" type="dateTime" description="The date at which a concept was deprecated. Concepts that are deprecated but not inactive can still be used, but their use is discouraged, and they should be expected to be made inactive in a future release. Property type is dateTime. Note that the status property may also be used to indicate that a concept is deprecated" uri="http://hl7.org/fhir/concept-properties#deprecated"/> |
    <property code="deprecationDate" type="dateTime" description="The date at which a concept was deprecated. Concepts that are deprecated but not inactive can still be used, but their use is discouraged, and they should be expected to be made inactive in a future release. Property type is dateTime. Note that the status property may also be used to indicate that a concept is deprecated" uri="http://hl7.org/fhir/concept-properties#deprecationDate"/> |
    <property code="retirementDate" type="dateTime" description="The date at which a concept was retired" uri="http://hl7.org/fhir/concept-properties#retirementDate"/> |
    <property code="notSelectable" type="boolean" description="The concept is not intended to be chosen by the user - only intended to be used as a selector for other concepts. Note, though, that the interpretation of this is highly contextual; all concepts are selectable in some context. Property type is boolean" uri="http://hl7.org/fhir/concept-properties#notSelectable"/> |
    <property code="parent" type="code" description="The concept identified in this property is a parent of the concept on which it is a property. The property type will be 'code'. The meaning of 'parent' is defined by the hierarchyMeaning attribute" uri="http://hl7.org/fhir/concept-properties#parent"/> |
    <property code="child" type="code" description="The concept identified in this property is a child of the concept on which it is a property. The property type will be 'code'. The meaning of 'child' is defined by the hierarchyMeaning attribute" uri="http://hl7.org/fhir/concept-properties#child"/> |
    <property code="partOf" type="code" description="The concept identified in this property (by its code) contains this concept as a component (i.e. a part-of relationship rather than a subsumption relationship such as elbow is part-of arm" uri="http://hl7.org/fhir/concept-properties#partOf"/> |
    <property code="synonym" type="code" description="This property contains an alternative code that may be used to identify this concept instead of the primary code" uri="http://hl7.org/fhir/concept-properties#synonym"/> |
    <property code="comment" type="string" description="A string that provides additional detail pertinent to the use or understanding of the concept" uri="http://hl7.org/fhir/concept-properties#comment"/> |
    <property code="itemWeight" type="decimal" description="A numeric value that allows the comparison (less than, greater than) or other numerical manipulation of a concept (e.g. Adding up components of a score). Scores are usually a whole number, but occasionally decimals are encountered in scores. In questionnaires, the item weight may be represented using the http://hl7.org/fhir/StructureDefinition/itemWeight extension"/>
);
declare variable $commonUcumUnits   := 
    <valueSet id="2.16.840.1.113883.3.1937.777.34.11.6" name="Common_UCUM_units" displayName="Common UCUM units" effectiveDate="2019-10-30T00:00:00" statusCode="draft" versionLabel="4.0.1" canonicalUri="http://hl7.org/fhir/ValueSet/ucum-common">
        <desc language="en-US">Commonly encountered UCUM units (for purposes of helping populate look ups.</desc>
        <publishingAuthority name="FHIR Project"/>
        <copyright language="en-US">UCUM is Copyright © 1999-2013 Regenstrief Institute, Inc. and The UCUM Organization, Indianapolis, IN. All rights reserved. See http://unitsofmeasure.org/trac//wiki/TermsOfUse for details.</copyright>
        <conceptList>
            <concept code="%" codeSystem="2.16.840.1.113883.6.8" displayName="percent" level="0" type="L"/>
            <concept code="%/100{{WBC}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent / 100 WBC" level="0" type="L"/>
            <concept code="%{{0to3Hours}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent 0to3Hours" level="0" type="L"/>
            <concept code="%{{Abnormal}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Abnormal" level="0" type="L"/>
            <concept code="%{{Activity}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Activity" level="0" type="L"/>
            <concept code="%{{BasalActivity}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent BasalActivity" level="0" type="L"/>
            <concept code="%{{Binding}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Binding" level="0" type="L"/>
            <concept code="%{{Blockade}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Blockade" level="0" type="L"/>
            <concept code="%{{Carboxyhemoglobin}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Carboxyhemoglobin" level="0" type="L"/>
            <concept code="%{{Conversion}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Conversion" level="0" type="L"/>
            <concept code="%{{Cound}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Cound" level="0" type="L"/>
            <concept code="%{{EosSeen}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent EosSeen" level="0" type="L"/>
            <concept code="%{{Excretion}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Excretion" level="0" type="L"/>
            <concept code="%{{Fat}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Fat" level="0" type="L"/>
            <concept code="%{{FetalErythrocytes}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent FetalErythrocytes" level="0" type="L"/>
            <concept code="%{{Hemoglobin}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Hemoglobin" level="0" type="L"/>
            <concept code="%{{HemoglobinA1C}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent HemoglobinA1C" level="0" type="L"/>
            <concept code="%{{HemoglobinSaturation}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent HemoglobinSaturation" level="0" type="L"/>
            <concept code="%{{Hemolysis}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Hemolysis" level="0" type="L"/>
            <concept code="%{{HumanResponse}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent HumanResponse" level="0" type="L"/>
            <concept code="%{{Index}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Index" level="0" type="L"/>
            <concept code="%{{Inhibition}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Inhibition" level="0" type="L"/>
            <concept code="%{{Live}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Live" level="0" type="L"/>
            <concept code="%{{Negative Control}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Negative Control" level="0" type="L"/>
            <concept code="%{{Normal}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Normal" level="0" type="L"/>
            <concept code="%{{NormalControl}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent NormalControl" level="0" type="L"/>
            <concept code="%{{NormalPooledPlasma}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent NormalPooledPlasma" level="0" type="L"/>
            <concept code="%{{ofAvailable}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent ofAvailable" level="0" type="L"/>
            <concept code="%{{ofBacteria}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent ofBacteria" level="0" type="L"/>
            <concept code="%{{OfLymphocytes}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent OfLymphocytes" level="0" type="L"/>
            <concept code="%{{OfWBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent OfWBCs" level="0" type="L"/>
            <concept code="%{{Oxygen}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Oxygen" level="0" type="L"/>
            <concept code="%{{Positive}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Positive" level="0" type="L"/>
            <concept code="%{{Precipitate}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Precipitate" level="0" type="L"/>
            <concept code="%{{Reactivity}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Reactivity" level="0" type="L"/>
            <concept code="%{{response}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent response" level="0" type="L"/>
            <concept code="%{{risk}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent risk" level="0" type="L"/>
            <concept code="%{{SpermMotility}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent SpermMotility" level="0" type="L"/>
            <concept code="%{{Total}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Total" level="0" type="L"/>
            <concept code="%{{TotalProtein}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent TotalProtein" level="0" type="L"/>
            <concept code="%{{Tot'Cholesterol}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Tot'Cholesterol" level="0" type="L"/>
            <concept code="%{{Tot'Hgb}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Tot'Hgb" level="0" type="L"/>
            <concept code="%{{Uptake}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent Uptake" level="0" type="L"/>
            <concept code="%{{vol}}" codeSystem="2.16.840.1.113883.6.8" displayName="VolumePercent" level="0" type="L"/>
            <concept code="%{{WeightToWeight}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent WeightToWeight" level="0" type="L"/>
            <concept code="/(12.h)" codeSystem="2.16.840.1.113883.6.8" displayName="per 12 * hour" level="0" type="L"/>
            <concept code="/[arb'U]" codeSystem="2.16.840.1.113883.6.8" displayName="per arbitrary unit" level="0" type="L"/>
            <concept code="/[HPF]" codeSystem="2.16.840.1.113883.6.8" displayName="per high power field" level="0" type="L"/>
            <concept code="/[iU]" codeSystem="2.16.840.1.113883.6.8" displayName="per international unit" level="0" type="L"/>
            <concept code="/[LPF]" codeSystem="2.16.840.1.113883.6.8" displayName="per low power field" level="0" type="L"/>
            <concept code="/{{Entity}}" codeSystem="2.16.840.1.113883.6.8" displayName="per Entity" level="0" type="L"/>
            <concept code="/[HPF]" codeSystem="2.16.840.1.113883.6.8" displayName="per hpf" level="0" type="L"/>
            <concept code="/[LPF]" codeSystem="2.16.840.1.113883.6.8" displayName="per LPF" level="0" type="L"/>
            <concept code="/{{oif}}" codeSystem="2.16.840.1.113883.6.8" displayName="per oif" level="0" type="L"/>
            <concept code="/{{Specimen}}" codeSystem="2.16.840.1.113883.6.8" displayName="per Specimen" level="0" type="L"/>
            <concept code="/{{tot}}" codeSystem="2.16.840.1.113883.6.8" displayName="per tot" level="0" type="L"/>
            <concept code="/10*10" codeSystem="2.16.840.1.113883.6.8" displayName="PerTenGiga" level="0" type="L"/>
            <concept code="/10*12" codeSystem="2.16.840.1.113883.6.8" displayName="PerTrillion" level="0" type="L"/>
            <concept code="/10*12{{rbc}}" codeSystem="2.16.840.1.113883.6.8" displayName="PerTrillionRedBloodCells" level="0" type="L"/>
            <concept code="/10*6" codeSystem="2.16.840.1.113883.6.8" displayName="PerMillion" level="0" type="L"/>
            <concept code="/10*9" codeSystem="2.16.840.1.113883.6.8" displayName="PerBillion" level="0" type="L"/>
            <concept code="/100" codeSystem="2.16.840.1.113883.6.8" displayName="per 100" level="0" type="L"/>
            <concept code="/100{{cells}}" codeSystem="2.16.840.1.113883.6.8" displayName="per 100 cells" level="0" type="L"/>
            <concept code="/100{{neutrophils}}" codeSystem="2.16.840.1.113883.6.8" displayName="per 100 neutrophils" level="0" type="L"/>
            <concept code="/100{{spermatozoa}}" codeSystem="2.16.840.1.113883.6.8" displayName="per 100 spermatozoa" level="0" type="L"/>
            <concept code="/100{{WBC}}" codeSystem="2.16.840.1.113883.6.8" displayName="Per100WBC" level="0" type="L"/>
            <concept code="/100{{WBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="Per100WBC" level="0" type="L"/>
            <concept code="/a" codeSystem="2.16.840.1.113883.6.8" displayName="/ year" level="0" type="L"/>
            <concept code="/cm[H2O]" codeSystem="2.16.840.1.113883.6.8" displayName="per centimeter of water" level="0" type="L"/>
            <concept code="/d" codeSystem="2.16.840.1.113883.6.8" displayName="per day" level="0" type="L"/>
            <concept code="/dL" codeSystem="2.16.840.1.113883.6.8" displayName="per deciliter" level="0" type="L"/>
            <concept code="/g" codeSystem="2.16.840.1.113883.6.8" displayName="per gram" level="0" type="L"/>
            <concept code="/g{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="per gram creat" level="0" type="L"/>
            <concept code="/g{{hgb}}" codeSystem="2.16.840.1.113883.6.8" displayName="per gram hgb" level="0" type="L"/>
            <concept code="/g{{tot'nit}}" codeSystem="2.16.840.1.113883.6.8" displayName="per gram tot'nit" level="0" type="L"/>
            <concept code="/g{{tot'prot}}" codeSystem="2.16.840.1.113883.6.8" displayName="per gram tot'prot" level="0" type="L"/>
            <concept code="/g{{wet'tis}}" codeSystem="2.16.840.1.113883.6.8" displayName="per gram wet'tis" level="0" type="L"/>
            <concept code="/h" codeSystem="2.16.840.1.113883.6.8" displayName="per hour" level="0" type="L"/>
            <concept code="/kg" codeSystem="2.16.840.1.113883.6.8" displayName="per kilogram" level="0" type="L"/>
            <concept code="/kg{{body'wt}}" codeSystem="2.16.840.1.113883.6.8" displayName="per kilogram body wt" level="0" type="L"/>
            <concept code="/L" codeSystem="2.16.840.1.113883.6.8" displayName="per liter" level="0" type="L"/>
            <concept code="/m2" codeSystem="2.16.840.1.113883.6.8" displayName="per square meter" level="0" type="L"/>
            <concept code="/mg" codeSystem="2.16.840.1.113883.6.8" displayName="per milligram" level="0" type="L"/>
            <concept code="/min" codeSystem="2.16.840.1.113883.6.8" displayName="per minute" level="0" type="L"/>
            <concept code="/mL" codeSystem="2.16.840.1.113883.6.8" displayName="per milliliter" level="0" type="L"/>
            <concept code="/mm3" codeSystem="2.16.840.1.113883.6.8" displayName="per cubic millimeter" level="0" type="L"/>
            <concept code="/mmol" codeSystem="2.16.840.1.113883.6.8" displayName="per millimole" level="0" type="L"/>
            <concept code="/mo" codeSystem="2.16.840.1.113883.6.8" displayName="per month" level="0" type="L"/>
            <concept code="/s" codeSystem="2.16.840.1.113883.6.8" displayName="per second" level="0" type="L"/>
            <concept code="/U" codeSystem="2.16.840.1.113883.6.8" displayName="per enzyme unit" level="0" type="L"/>
            <concept code="/ug" codeSystem="2.16.840.1.113883.6.8" displayName="per microgram" level="0" type="L"/>
            <concept code="/uL" codeSystem="2.16.840.1.113883.6.8" displayName="per microliter" level="0" type="L"/>
            <concept code="/wk" codeSystem="2.16.840.1.113883.6.8" displayName="per week" level="0" type="L"/>
            <concept code="[APL'U]" codeSystem="2.16.840.1.113883.6.8" displayName="IgA anticardiolipin unit" level="0" type="L"/>
            <concept code="[APL'U]/mL" codeSystem="2.16.840.1.113883.6.8" displayName="IgA anticardiolipin unit per milliliter" level="0" type="L"/>
            <concept code="[arb'U]" codeSystem="2.16.840.1.113883.6.8" displayName="arbitrary unit" level="0" type="L"/>
            <concept code="[arb'U]/L" codeSystem="2.16.840.1.113883.6.8" displayName="arbitary unit / liter" level="0" type="L"/>
            <concept code="[arb'U]/mL" codeSystem="2.16.840.1.113883.6.8" displayName="arbitrary unit per milliliter" level="0" type="L"/>
            <concept code="[AU]" codeSystem="2.16.840.1.113883.6.8" displayName="allergy unit" level="0" type="L"/>
            <concept code="[BAU]" codeSystem="2.16.840.1.113883.6.8" displayName="bioequivalent allergen unit" level="0" type="L"/>
            <concept code="[beth'U]" codeSystem="2.16.840.1.113883.6.8" displayName="Bethesda unit" level="0" type="L"/>
            <concept code="[beth'U]" codeSystem="2.16.840.1.113883.6.8" displayName="Bethesda unit" level="0" type="L"/>
            <concept code="[CFU]" codeSystem="2.16.840.1.113883.6.8" displayName="colony forming unit" level="0" type="L"/>
            <concept code="[CFU]/L" codeSystem="2.16.840.1.113883.6.8" displayName="colony forming unit per liter" level="0" type="L"/>
            <concept code="[CFU]/mL" codeSystem="2.16.840.1.113883.6.8" displayName="colony forming unit per milliliter" level="0" type="L"/>
            <concept code="[Ch]" codeSystem="2.16.840.1.113883.6.8" displayName="French (catheter gauge)" level="0" type="L"/>
            <concept code="[cin_i]" codeSystem="2.16.840.1.113883.6.8" displayName="cubic inch" level="0" type="L"/>
            <concept code="[cup_us]" codeSystem="2.16.840.1.113883.6.8" displayName="cup" level="0" type="L"/>
            <concept code="[degF]" codeSystem="2.16.840.1.113883.6.8" displayName="degree Fahrenheit" level="0" type="L"/>
            <concept code="[dr_av]" codeSystem="2.16.840.1.113883.6.8" displayName="Dram (US and British)" level="0" type="L"/>
            <concept code="[drp]" codeSystem="2.16.840.1.113883.6.8" displayName="drop" level="0" type="L"/>
            <concept code="[drp]/[HPF]" codeSystem="2.16.840.1.113883.6.8" displayName="drop / HPF" level="0" type="L"/>
            <concept code="[drp]/h" codeSystem="2.16.840.1.113883.6.8" displayName="drop / hour" level="0" type="L"/>
            <concept code="[drp]/min" codeSystem="2.16.840.1.113883.6.8" displayName="drop / minute" level="0" type="L"/>
            <concept code="[drp]/mL" codeSystem="2.16.840.1.113883.6.8" displayName="drop / milliliter" level="0" type="L"/>
            <concept code="[drp]/s" codeSystem="2.16.840.1.113883.6.8" displayName="drop / second" level="0" type="L"/>
            <concept code="[fdr_us]" codeSystem="2.16.840.1.113883.6.8" displayName="fluid dram" level="0" type="L"/>
            <concept code="[foz_br]" codeSystem="2.16.840.1.113883.6.8" displayName="fluid ounce" level="0" type="L"/>
            <concept code="[foz_us]" codeSystem="2.16.840.1.113883.6.8" displayName="fluid ounce" level="0" type="L"/>
            <concept code="[ft_i]" codeSystem="2.16.840.1.113883.6.8" displayName="Feet" level="0" type="L"/>
            <concept code="[fth_i]" codeSystem="2.16.840.1.113883.6.8" displayName="fathom" level="0" type="L"/>
            <concept code="[gal_br]" codeSystem="2.16.840.1.113883.6.8" displayName="gallon" level="0" type="L"/>
            <concept code="[gal_us]" codeSystem="2.16.840.1.113883.6.8" displayName="Queen Anne's wine gallon" level="0" type="L"/>
            <concept code="[GPL'U]" codeSystem="2.16.840.1.113883.6.8" displayName="IgG anticardiolipin unit" level="0" type="L"/>
            <concept code="[gr]" codeSystem="2.16.840.1.113883.6.8" displayName="grain" level="0" type="L"/>
            <concept code="[in_i]" codeSystem="2.16.840.1.113883.6.8" displayName="inch (international)" level="0" type="L"/>
            <concept code="[iU]" codeSystem="2.16.840.1.113883.6.8" displayName="international unit" level="0" type="L"/>
            <concept code="[IU]/(2.h)" codeSystem="2.16.840.1.113883.6.8" displayName="international unit per 2 hour" level="0" type="L"/>
            <concept code="[IU]/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="international unit per 24 hour" level="0" type="L"/>
            <concept code="[IU]/10*9{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="international unit per billion red blood cells" level="0" type="L"/>
            <concept code="[IU]/d" codeSystem="2.16.840.1.113883.6.8" displayName="international unit per day" level="0" type="L"/>
            <concept code="[IU]/dL" codeSystem="2.16.840.1.113883.6.8" displayName="international unit per deciliter" level="0" type="L"/>
            <concept code="[IU]/g" codeSystem="2.16.840.1.113883.6.8" displayName="international unit per gram" level="0" type="L"/>
            <concept code="[IU]/g{{Hb}}" codeSystem="2.16.840.1.113883.6.8" displayName="international unit per gram of hemoglobin" level="0" type="L"/>
            <concept code="[iU]/g{{Hgb}}" codeSystem="2.16.840.1.113883.6.8" displayName="international unit / gram Hgb" level="0" type="L"/>
            <concept code="[IU]/h" codeSystem="2.16.840.1.113883.6.8" displayName="international unit per hour" level="0" type="L"/>
            <concept code="[IU]/kg" codeSystem="2.16.840.1.113883.6.8" displayName="international unit per kilogram" level="0" type="L"/>
            <concept code="[IU]/kg/d" codeSystem="2.16.840.1.113883.6.8" displayName="international unit per kilogram per day" level="0" type="L"/>
            <concept code="[IU]/L" codeSystem="2.16.840.1.113883.6.8" displayName="international unit per liter" level="0" type="L"/>
            <concept code="[IU]/min" codeSystem="2.16.840.1.113883.6.8" displayName="international unit per minute" level="0" type="L"/>
            <concept code="[IU]/mL" codeSystem="2.16.840.1.113883.6.8" displayName="international unit per milliliter" level="0" type="L"/>
            <concept code="[lb_av]" codeSystem="2.16.840.1.113883.6.8" displayName="pound (US and British)" level="0" type="L"/>
            <concept code="[mi_i]" codeSystem="2.16.840.1.113883.6.8" displayName="statute mile" level="0" type="L"/>
            <concept code="[mi_us]" codeSystem="2.16.840.1.113883.6.8" displayName="mile" level="0" type="L"/>
            <concept code="[min_us]" codeSystem="2.16.840.1.113883.6.8" displayName="minim" level="0" type="L"/>
            <concept code="[MPL'U]" codeSystem="2.16.840.1.113883.6.8" displayName="IgM anticardiolipin unit" level="0" type="L"/>
            <concept code="[nmi_i]" codeSystem="2.16.840.1.113883.6.8" displayName="nautical mile" level="0" type="L"/>
            <concept code="[oz_av]" codeSystem="2.16.840.1.113883.6.8" displayName="ounce (US and British)" level="0" type="L"/>
            <concept code="[oz_tr]" codeSystem="2.16.840.1.113883.6.8" displayName="ounce" level="0" type="L"/>
            <concept code="[pH]" codeSystem="2.16.840.1.113883.6.8" displayName="pH" level="0" type="L"/>
            <concept code="[pi].rad/min" codeSystem="2.16.840.1.113883.6.8" displayName="the number pi * radian / minute" level="0" type="L"/>
            <concept code="[ppb]" codeSystem="2.16.840.1.113883.6.8" displayName="part per billion" level="0" type="L"/>
            <concept code="[ppm]" codeSystem="2.16.840.1.113883.6.8" displayName="part per million" level="0" type="L"/>
            <concept code="[ppm]{{v/v}}" codeSystem="2.16.840.1.113883.6.8" displayName="part per million in volume per volume" level="0" type="L"/>
            <concept code="[pptr]" codeSystem="2.16.840.1.113883.6.8" displayName="part per trillion" level="0" type="L"/>
            <concept code="[ppth]" codeSystem="2.16.840.1.113883.6.8" displayName="parts per thousand" level="0" type="L"/>
            <concept code="[pptr]" codeSystem="2.16.840.1.113883.6.8" displayName="parts per trillion" level="0" type="L"/>
            <concept code="[psi]" codeSystem="2.16.840.1.113883.6.8" displayName="pound per square inch" level="0" type="L"/>
            <concept code="[pt_br]" codeSystem="2.16.840.1.113883.6.8" displayName="pint" level="0" type="L"/>
            <concept code="[qt_br]" codeSystem="2.16.840.1.113883.6.8" displayName="quart" level="0" type="L"/>
            <concept code="[qt_us]" codeSystem="2.16.840.1.113883.6.8" displayName="quart" level="0" type="L"/>
            <concept code="[sft_i]" codeSystem="2.16.840.1.113883.6.8" displayName="square foot (international)" level="0" type="L"/>
            <concept code="[sin_i]" codeSystem="2.16.840.1.113883.6.8" displayName="square inch (international)" level="0" type="L"/>
            <concept code="[ston_av]" codeSystem="2.16.840.1.113883.6.8" displayName="short ton U.S. ton" level="0" type="L"/>
            <concept code="[syd_i]" codeSystem="2.16.840.1.113883.6.8" displayName="square yard" level="0" type="L"/>
            <concept code="[tbs_us]" codeSystem="2.16.840.1.113883.6.8" displayName="tablespoon (US)" level="0" type="L"/>
            <concept code="[tb'U]" codeSystem="2.16.840.1.113883.6.8" displayName="tuberculin unit" level="0" type="L"/>
            <concept code="[todd'U]" codeSystem="2.16.840.1.113883.6.8" displayName="Todd unit" level="0" type="L"/>
            <concept code="[todd'U]" codeSystem="2.16.840.1.113883.6.8" displayName="Todd unit" level="0" type="L"/>
            <concept code="[tsp_us]" codeSystem="2.16.840.1.113883.6.8" displayName="teaspoon" level="0" type="L"/>
            <concept code="[yd_i]" codeSystem="2.16.840.1.113883.6.8" displayName="yard" level="0" type="L"/>
            <concept code="{{# of calculi}}" codeSystem="2.16.840.1.113883.6.8" displayName="# of calculi" level="0" type="L"/>
            <concept code="{{# of donor informative markers}}" codeSystem="2.16.840.1.113883.6.8" displayName="# of donor informative markers" level="0" type="L"/>
            <concept code="{{# of fetuses}}" codeSystem="2.16.840.1.113883.6.8" displayName="# of fetuses" level="0" type="L"/>
            <concept code="{{# of informative markers}}" codeSystem="2.16.840.1.113883.6.8" displayName="# of informative markers" level="0" type="L"/>
            <concept code="{{#}}" codeSystem="2.16.840.1.113883.6.8" displayName="#" level="0" type="L"/>
            <concept code="{{2 or 3 times}}/d" codeSystem="2.16.840.1.113883.6.8" displayName="2 or 3 times / day" level="0" type="L"/>
            <concept code="{{3 times}}/d" codeSystem="2.16.840.1.113883.6.8" displayName="3 times / day" level="0" type="L"/>
            <concept code="{{4 times}}/d" codeSystem="2.16.840.1.113883.6.8" displayName="4 times / day" level="0" type="L"/>
            <concept code="{{5 times}}/d" codeSystem="2.16.840.1.113883.6.8" displayName="5 times / day" level="0" type="L"/>
            <concept code="{{absorbance}}" codeSystem="2.16.840.1.113883.6.8" displayName="absorbance" level="0" type="L"/>
            <concept code="{{Absorbance'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="Absorbance'U" level="0" type="L"/>
            <concept code="{{Absorbance'U}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="Absorbance'U / milliliter" level="0" type="L"/>
            <concept code="{{activity}}" codeSystem="2.16.840.1.113883.6.8" displayName="activity" level="0" type="L"/>
            <concept code="{{ActivityCoefficient}}" codeSystem="2.16.840.1.113883.6.8" displayName="ActivityCoefficient" level="0" type="L"/>
            <concept code="{{AHF'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="AHF'U" level="0" type="L"/>
            <concept code="{{AntibodyResponse'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="AntibodyResponse'U" level="0" type="L"/>
            <concept code="{{Applicator}}" codeSystem="2.16.840.1.113883.6.8" displayName="Applicator" level="0" type="L"/>
            <concept code="{{APS'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="IgA antiphosphatidylserine unit" level="0" type="L"/>
            <concept code="{{AspirinReaction'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="AspirinReaction'U" level="0" type="L"/>
            <concept code="{{Bead}}" codeSystem="2.16.840.1.113883.6.8" displayName="Bead" level="0" type="L"/>
            <concept code="{{Beats}}/min" codeSystem="2.16.840.1.113883.6.8" displayName="Beats / minute" level="0" type="L"/>
            <concept code="{{Bottle}}" codeSystem="2.16.840.1.113883.6.8" displayName="Bottle" level="0" type="L"/>
            <concept code="{{Bowls}}/d" codeSystem="2.16.840.1.113883.6.8" displayName="Bowls / day" level="0" type="L"/>
            <concept code="{{Breaths}}/min" codeSystem="2.16.840.1.113883.6.8" displayName="Breaths / minute" level="0" type="L"/>
            <concept code="{{CAE'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="complement activity enzyme unit" level="0" type="L"/>
            <concept code="{{CagRepeat}}" codeSystem="2.16.840.1.113883.6.8" displayName="CagRepeat" level="0" type="L"/>
            <concept code="{{Can}}" codeSystem="2.16.840.1.113883.6.8" displayName="Can" level="0" type="L"/>
            <concept code="{{Cans}}/wk" codeSystem="2.16.840.1.113883.6.8" displayName="Cans / week" level="0" type="L"/>
            <concept code="{{Capsule}}" codeSystem="2.16.840.1.113883.6.8" displayName="Capsule" level="0" type="L"/>
            <concept code="{{Cell}}" codeSystem="2.16.840.1.113883.6.8" displayName="Cell" level="0" type="L"/>
            <concept code="{{cells}}" codeSystem="2.16.840.1.113883.6.8" displayName="cells" level="0" type="L"/>
            <concept code="{{cells}}/[HPF]" codeSystem="2.16.840.1.113883.6.8" displayName="cells per high power field" level="0" type="L"/>
            <concept code="{{Cells}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="Cells / milliliter" level="0" type="L"/>
            <concept code="{{cells}}/uL" codeSystem="2.16.840.1.113883.6.8" displayName="cells per microliter" level="0" type="L"/>
            <concept code="{{CfTiter}}" codeSystem="2.16.840.1.113883.6.8" displayName="CfTiter" level="0" type="L"/>
            <concept code="{{cfu}}" codeSystem="2.16.840.1.113883.6.8" displayName="cfu" level="0" type="L"/>
            <concept code="{{cfu}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="cfu / milliliter" level="0" type="L"/>
            <concept code="{{CGG_repeats}}" codeSystem="2.16.840.1.113883.6.8" displayName="CGG_repeats" level="0" type="L"/>
            <concept code="{{CGG}}" codeSystem="2.16.840.1.113883.6.8" displayName="CGG" level="0" type="L"/>
            <concept code="{{CH100'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="complement CH100 unit" level="0" type="L"/>
            <concept code="{{clock time}}" codeSystem="2.16.840.1.113883.6.8" displayName="clock time" level="0" type="L"/>
            <concept code="{{clock_time}}" codeSystem="2.16.840.1.113883.6.8" displayName="clock_time" level="0" type="L"/>
            <concept code="{{ComplementActivityEnzyme'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="ComplementActivityEnzyme'U" level="0" type="L"/>
            <concept code="{{ComplementCH100'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="ComplementCH100'U" level="0" type="L"/>
            <concept code="{{ComplementCH50'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="ComplementCH50'U" level="0" type="L"/>
            <concept code="{{copies}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="copies per milliliter" level="0" type="L"/>
            <concept code="{{copies}}/ug" codeSystem="2.16.840.1.113883.6.8" displayName="copies per microgram" level="0" type="L"/>
            <concept code="{{Copies}}/uL" codeSystem="2.16.840.1.113883.6.8" displayName="Copies / microliter" level="0" type="L"/>
            <concept code="{{Count}}" codeSystem="2.16.840.1.113883.6.8" displayName="Count" level="0" type="L"/>
            <concept code="{{Counts}}/min" codeSystem="2.16.840.1.113883.6.8" displayName="Counts / minute" level="0" type="L"/>
            <concept code="{{Dalton}}" codeSystem="2.16.840.1.113883.6.8" displayName="Dalton" level="0" type="L"/>
            <concept code="{{DdTiter}}" codeSystem="2.16.840.1.113883.6.8" displayName="DdTiter" level="0" type="L"/>
            <concept code="{{DeltaOpticalDensity}}" codeSystem="2.16.840.1.113883.6.8" displayName="DeltaOpticalDensity" level="0" type="L"/>
            <concept code="{{Dilution}}" codeSystem="2.16.840.1.113883.6.8" displayName="dilution" level="0" type="L"/>
            <concept code="{{Disintegrations}}/min" codeSystem="2.16.840.1.113883.6.8" displayName="Disintegrations / minute" level="0" type="L"/>
            <concept code="{{Dose}}" codeSystem="2.16.840.1.113883.6.8" displayName="Dose" level="0" type="L"/>
            <concept code="{{Drinks}}/d" codeSystem="2.16.840.1.113883.6.8" displayName="Drinks / day" level="0" type="L"/>
            <concept code="{{Each}}" codeSystem="2.16.840.1.113883.6.8" displayName="Each" level="0" type="L"/>
            <concept code="{{Ehrlich'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="Ehrlich unit" level="0" type="L"/>
            <concept code="{{Ehrlich'U}}/(2.h)" codeSystem="2.16.840.1.113883.6.8" displayName="Ehrlich unit per 2 hour" level="0" type="L"/>
            <concept code="{{Ehrlich'U}}/100.g" codeSystem="2.16.840.1.113883.6.8" displayName="Ehrlich unit per 100 gram" level="0" type="L"/>
            <concept code="{{Ehrlich'U}}/d" codeSystem="2.16.840.1.113883.6.8" displayName="Ehrlich unit per day" level="0" type="L"/>
            <concept code="{{Ehrlich'U}}/dL" codeSystem="2.16.840.1.113883.6.8" displayName="Ehrilich unit per deciliter" level="0" type="L"/>
            <concept code="{{Ehrlich'U}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="Ehrlich'U / milliliter" level="0" type="L"/>
            <concept code="{{EIAIndex}}" codeSystem="2.16.840.1.113883.6.8" displayName="EIA index" level="0" type="L"/>
            <concept code="{{EIATiter}}" codeSystem="2.16.840.1.113883.6.8" displayName="EIA titer" level="0" type="L"/>
            <concept code="{{EIA'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="EIA unit" level="0" type="L"/>
            <concept code="{{EIA'U}}/U" codeSystem="2.16.840.1.113883.6.8" displayName="EIA unit per enzyme Unit" level="0" type="L"/>
            <concept code="{{ElisaIndex}}" codeSystem="2.16.840.1.113883.6.8" displayName="ElisaIndex" level="0" type="L"/>
            <concept code="{{ELISA'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="ELISA unit" level="0" type="L"/>
            <concept code="{{Elisa'U}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="Elisa'U / milliliter" level="0" type="L"/>
            <concept code="{{ElisaValue}}" codeSystem="2.16.840.1.113883.6.8" displayName="ElisaValue" level="0" type="L"/>
            <concept code="{{ERY}}/uL" codeSystem="2.16.840.1.113883.6.8" displayName="erythrocyte per microliter" level="0" type="L"/>
            <concept code="{{Events}}" codeSystem="2.16.840.1.113883.6.8" displayName="Events" level="0" type="L"/>
            <concept code="{{FluorescenceIntensity'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="FluorescenceIntensity'U" level="0" type="L"/>
            <concept code="U{{G}}" codeSystem="2.16.840.1.113883.6.8" displayName="G unit" level="0" type="L"/>
            <concept code="{{GliadinIndexValue}}" codeSystem="2.16.840.1.113883.6.8" displayName="GliadinIndexValue" level="0" type="L"/>
            <concept code="{{G-PortionPhospholipids}}" codeSystem="2.16.840.1.113883.6.8" displayName="G-PortionPhospholipids" level="0" type="L"/>
            <concept code="{{HaTiter}}" codeSystem="2.16.840.1.113883.6.8" displayName="HaTiter" level="0" type="L"/>
            <concept code="{{IfaIndex}}" codeSystem="2.16.840.1.113883.6.8" displayName="IfaIndex" level="0" type="L"/>
            <concept code="{{IfaTiter}}" codeSystem="2.16.840.1.113883.6.8" displayName="IfaTiter" level="0" type="L"/>
            <concept code="{{IgAAntiphosphatidyleserine'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="IgAAntiphosphatidyleserine'U" level="0" type="L"/>
            <concept code="{{IgAPhospholipid'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="IgAPhospholipid'U" level="0" type="L"/>
            <concept code="{{IgGAntiphosphatidyleserine'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="IgGAntiphosphatidyleserine'U" level="0" type="L"/>
            <concept code="{{IgGIndex}}" codeSystem="2.16.840.1.113883.6.8" displayName="IgGIndex" level="0" type="L"/>
            <concept code="{{IgMAntiphosphatidyleserine'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="IgMAntiphosphatidyleserine'U" level="0" type="L"/>
            <concept code="{{IgMIndex}}" codeSystem="2.16.840.1.113883.6.8" displayName="IgMIndex" level="0" type="L"/>
            <concept code="{{ImmuneComplex'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="immune complex unit" level="0" type="L"/>
            <concept code="{{ImmuneStatusRatio}}" codeSystem="2.16.840.1.113883.6.8" displayName="ImmuneStatusRatio" level="0" type="L"/>
            <concept code="{{Immunity}}" codeSystem="2.16.840.1.113883.6.8" displayName="Immunity" level="0" type="L"/>
            <concept code="{{Index_val}}" codeSystem="2.16.840.1.113883.6.8" displayName="Index_val" level="0" type="L"/>
            <concept code="{{index}}" codeSystem="2.16.840.1.113883.6.8" displayName="index" level="0" type="L"/>
            <concept code="{{IndexValue}}" codeSystem="2.16.840.1.113883.6.8" displayName="IndexValue" level="0" type="L"/>
            <concept code="{{InhaledTobaccoUseAmountYears}}" codeSystem="2.16.840.1.113883.6.8" displayName="InhaledTobaccoUseAmountYears" level="0" type="L"/>
            <concept code="{{InhaledTobaccoUsePacks}}/d" codeSystem="2.16.840.1.113883.6.8" displayName="InhaledTobaccoUsePacks / day" level="0" type="L"/>
            <concept code="{{INR}}" codeSystem="2.16.840.1.113883.6.8" displayName="international normalized ratio" level="0" type="L"/>
            <concept code="{{INR'unit}}" codeSystem="2.16.840.1.113883.6.8" displayName="INR'unit" level="0" type="L"/>
            <concept code="{{JDF'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="Juvenile Diabetes Foundation unit" level="0" type="L"/>
            <concept code="{{JDF'U}}/L" codeSystem="2.16.840.1.113883.6.8" displayName="Juvenile Diabetes Foundation unit per liter" level="0" type="L"/>
            <concept code="{{JuvenileDiabetesFound'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="JuvenileDiabetesFound'U" level="0" type="L"/>
            <concept code="{{KCT'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="kaolin clotting time" level="0" type="L"/>
            <concept code="{{KRONU'U}}/L" codeSystem="2.16.840.1.113883.6.8" displayName="Kronus unit per liter" level="0" type="L"/>
            <concept code="{{KRONU'U}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="Kronus unit per milliliter" level="0" type="L"/>
            <concept code="{{lgCopies}}/ml" codeSystem="2.16.840.1.113883.6.8" displayName="lgCopies / milliliter" level="0" type="L"/>
            <concept code="{{log_copies}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="log (base 10) copies per milliliter" level="0" type="L"/>
            <concept code="{{log_IU}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="log (base 10) international unit per milliliter" level="0" type="L"/>
            <concept code="{{LymeIndexValue}}" codeSystem="2.16.840.1.113883.6.8" displayName="LymeIndexValue" level="0" type="L"/>
            <concept code="{{M.o.M.}}" codeSystem="2.16.840.1.113883.6.8" displayName="M.o.M." level="0" type="L"/>
            <concept code="{{M.o.M}}" codeSystem="2.16.840.1.113883.6.8" displayName="multiple of the median" level="0" type="L"/>
            <concept code="{{Markers}}" codeSystem="2.16.840.1.113883.6.8" displayName="Markers" level="0" type="L"/>
            <concept code="{{minidrp}}" codeSystem="2.16.840.1.113883.6.8" displayName="minidrp" level="0" type="L"/>
            <concept code="{{Molecule}}/{{Platelet}}" codeSystem="2.16.840.1.113883.6.8" displayName="Molecule / Platelet" level="0" type="L"/>
            <concept code="{{M-PortionPhospholipids}}" codeSystem="2.16.840.1.113883.6.8" displayName="M-PortionPhospholipids" level="0" type="L"/>
            <concept code="{{MPS'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="IgM antiphosphatidylserine unit" level="0" type="L"/>
            <concept code="{{MPS'U}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="IgM antiphosphatidylserine unit per milliliter" level="0" type="L"/>
            <concept code="{{MultOfMean}}" codeSystem="2.16.840.1.113883.6.8" displayName="MultOfMean" level="0" type="L"/>
            <concept code="{{NonspecificOunce}}" codeSystem="2.16.840.1.113883.6.8" displayName="NonspecificOunce" level="0" type="L"/>
            <concept code="{{Number}}" codeSystem="2.16.840.1.113883.6.8" displayName="Number" level="0" type="L"/>
            <concept code="{{OD_unit}}" codeSystem="2.16.840.1.113883.6.8" displayName="optical density unit" level="0" type="L"/>
            <concept code="{{Once}}/d" codeSystem="2.16.840.1.113883.6.8" displayName="Once / day" level="0" type="L"/>
            <concept code="{{OpticalDensity}}" codeSystem="2.16.840.1.113883.6.8" displayName="OpticalDensity" level="0" type="L"/>
            <concept code="{{OpticalDensityIndex}}" codeSystem="2.16.840.1.113883.6.8" displayName="OpticalDensityIndex" level="0" type="L"/>
            <concept code="{{OpticalDensityRatio}}" codeSystem="2.16.840.1.113883.6.8" displayName="OpticalDensityRatio" level="0" type="L"/>
            <concept code="{{P2Y12 Reaction Units}}" codeSystem="2.16.840.1.113883.6.8" displayName="P2Y12 Reaction Units" level="0" type="L"/>
            <concept code="{{Package}}" codeSystem="2.16.840.1.113883.6.8" displayName="Package" level="0" type="L"/>
            <concept code="{{Packs}}/d" codeSystem="2.16.840.1.113883.6.8" displayName="Packs / day" level="0" type="L"/>
            <concept code="{{PackYears}}" codeSystem="2.16.840.1.113883.6.8" displayName="PackYears" level="0" type="L"/>
            <concept code="{{Patch}}" codeSystem="2.16.840.1.113883.6.8" displayName="Patch" level="0" type="L"/>
            <concept code="{{Percentile}}" codeSystem="2.16.840.1.113883.6.8" displayName="Percentile" level="0" type="L"/>
            <concept code="{{Pill}}" codeSystem="2.16.840.1.113883.6.8" displayName="Pill" level="0" type="L"/>
            <concept code="{{Pouches}}/wk" codeSystem="2.16.840.1.113883.6.8" displayName="Pouches / week" level="0" type="L"/>
            <concept code="{{RadioactiveT3UptakeRatio}}" codeSystem="2.16.840.1.113883.6.8" displayName="RadioactiveT3UptakeRatio" level="0" type="L"/>
            <concept code="{{ratio}}" codeSystem="2.16.840.1.113883.6.8" displayName="ratio" level="0" type="L"/>
            <concept code="{{RBC}}/uL" codeSystem="2.16.840.1.113883.6.8" displayName="red blood cell per microliter" level="0" type="L"/>
            <concept code="{{RecTiter}}" codeSystem="2.16.840.1.113883.6.8" displayName="RecTiter" level="0" type="L"/>
            <concept code="{{Relative'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="Relative'U" level="0" type="L"/>
            <concept code="{{RelativeViscosity}}" codeSystem="2.16.840.1.113883.6.8" displayName="RelativeViscosity" level="0" type="L"/>
            <concept code="{{RPI'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="RPI'U" level="0" type="L"/>
            <concept code="{{RubellaVirus}}" codeSystem="2.16.840.1.113883.6.8" displayName="RubellaVirus" level="0" type="L"/>
            <concept code="{{SatIndex}}" codeSystem="2.16.840.1.113883.6.8" displayName="SatIndex" level="0" type="L"/>
            <concept code="{{Scoop}}" codeSystem="2.16.840.1.113883.6.8" displayName="Scoop" level="0" type="L"/>
            <concept code="{{ScoreOf}}" codeSystem="2.16.840.1.113883.6.8" displayName="ScoreOf" level="0" type="L"/>
            <concept code="{{shift}}" codeSystem="2.16.840.1.113883.6.8" displayName="shift" level="0" type="L"/>
            <concept code="{{spermatozoa}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="spermatozoa per milliliter" level="0" type="L"/>
            <concept code="{{spray}}" codeSystem="2.16.840.1.113883.6.8" displayName="spray" level="0" type="L"/>
            <concept code="{{StandardDeviation}}" codeSystem="2.16.840.1.113883.6.8" displayName="StandardDeviation" level="0" type="L"/>
            <concept code="{{StandardIgA'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="StandardIgA'U" level="0" type="L"/>
            <concept code="{{StandardIgG'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="StandardIgG'U" level="0" type="L"/>
            <concept code="{{StandardIgM'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="StandardIgM'U" level="0" type="L"/>
            <concept code="{{StdDeviation'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="StdDeviation'U" level="0" type="L"/>
            <concept code="{{StimulatingIndex}}" codeSystem="2.16.840.1.113883.6.8" displayName="StimulatingIndex" level="0" type="L"/>
            <concept code="{{Streptozyme'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="Streptozyme'U" level="0" type="L"/>
            <concept code="{{ThyroxinUptake'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="ThyroxinUptake'U" level="0" type="L"/>
            <concept code="{{TIBC'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="TIBC'U" level="0" type="L"/>
            <concept code="{{Times}}/wk" codeSystem="2.16.840.1.113883.6.8" displayName="Times / week" level="0" type="L"/>
            <concept code="{{Tine'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="Tine'U" level="0" type="L"/>
            <concept code="{{titer}}" codeSystem="2.16.840.1.113883.6.8" displayName="titer" level="0" type="L"/>
            <concept code="{{ToxoplasmaIndexValue}}" codeSystem="2.16.840.1.113883.6.8" displayName="ToxoplasmaIndexValue" level="0" type="L"/>
            <concept code="{{Vial}}" codeSystem="2.16.840.1.113883.6.8" displayName="Vial" level="0" type="L"/>
            <concept code="{{Volume}}/{{Vvolume}}" codeSystem="2.16.840.1.113883.6.8" displayName="Volume / Vvolume" level="0" type="L"/>
            <concept code="{{WeeksDays}}" codeSystem="2.16.840.1.113883.6.8" displayName="WeeksDays" level="0" type="L"/>
            <concept code="{{WhiteBloodCell}}" codeSystem="2.16.840.1.113883.6.8" displayName="WhiteBloodCell" level="0" type="L"/>
            <concept code="1/d" codeSystem="2.16.840.1.113883.6.8" displayName="one per day" level="0" type="L"/>
            <concept code="1/min" codeSystem="2.16.840.1.113883.6.8" displayName="one per minute" level="0" type="L"/>
            <concept code="10*12/L" codeSystem="2.16.840.1.113883.6.8" displayName="trillion per liter" level="0" type="L"/>
            <concept code="10*3" codeSystem="2.16.840.1.113883.6.8" displayName="Thousand" level="0" type="L"/>
            <concept code="10*3.{{RBC}}" codeSystem="2.16.840.1.113883.6.8" displayName="Thousand Red Blood Cells" level="0" type="L"/>
            <concept code="10*3.U" codeSystem="2.16.840.1.113883.6.8" displayName="Thousand Per * Unit" level="0" type="L"/>
            <concept code="10*3/L" codeSystem="2.16.840.1.113883.6.8" displayName="Thousand Per Liter" level="0" type="L"/>
            <concept code="10*3/mL" codeSystem="2.16.840.1.113883.6.8" displayName="Thousand Per MilliLiter" level="0" type="L"/>
            <concept code="10*3/uL" codeSystem="2.16.840.1.113883.6.8" displayName="Thousands Per MicroLiter" level="0" type="L"/>
            <concept code="10*3{{Copies}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="Thousand Copies Per MilliLiter" level="0" type="L"/>
            <concept code="10*-3{{Polarization'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="(the number ten for arbitrary powers ^ -3) Polarization'U" level="0" type="L"/>
            <concept code="10*5" codeSystem="2.16.840.1.113883.6.8" displayName="OneHundredThousand" level="0" type="L"/>
            <concept code="10*6" codeSystem="2.16.840.1.113883.6.8" displayName="Million" level="0" type="L"/>
            <concept code="10*6.[iU]" codeSystem="2.16.840.1.113883.6.8" displayName="MillionInternationalUnit" level="0" type="L"/>
            <concept code="10*6.eq/mL" codeSystem="2.16.840.1.113883.6.8" displayName="MillionEquivalentsPerMilliLiter" level="0" type="L"/>
            <concept code="10*6.U" codeSystem="2.16.840.1.113883.6.8" displayName="(the number ten for arbitrary powers ^ 6) * Unit" level="0" type="L"/>
            <concept code="10*6/{{Specimen}}" codeSystem="2.16.840.1.113883.6.8" displayName="MillionPerSpecimen" level="0" type="L"/>
            <concept code="10*6/kg" codeSystem="2.16.840.1.113883.6.8" displayName="million per kilogram" level="0" type="L"/>
            <concept code="10*6/L" codeSystem="2.16.840.1.113883.6.8" displayName="million per liter" level="0" type="L"/>
            <concept code="10*6/mL" codeSystem="2.16.840.1.113883.6.8" displayName="million per milliliter" level="0" type="L"/>
            <concept code="10*6/mm3" codeSystem="2.16.840.1.113883.6.8" displayName="(the number ten for arbitrary powers ^ 6) / (millimeter ^ 3)" level="0" type="L"/>
            <concept code="10*6/uL" codeSystem="2.16.840.1.113883.6.8" displayName="million per microliter" level="0" type="L"/>
            <concept code="10*-6{{Immunofluorescence'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="(the number ten for arbitrary powers ^ -6) Immunofluorescence'U" level="0" type="L"/>
            <concept code="10*8" codeSystem="2.16.840.1.113883.6.8" displayName="TenToEighth" level="0" type="L"/>
            <concept code="10*9/L" codeSystem="2.16.840.1.113883.6.8" displayName="billion per liter" level="0" type="L"/>
            <concept code="10*9/mL" codeSystem="2.16.840.1.113883.6.8" displayName="billion per milliliter" level="0" type="L"/>
            <concept code="10*9/uL" codeSystem="2.16.840.1.113883.6.8" displayName="billion per microliter" level="0" type="L"/>
            <concept code="10.L/(min.m2)" codeSystem="2.16.840.1.113883.6.8" displayName="10 liter per minute per square meter" level="0" type="L"/>
            <concept code="10.L/min" codeSystem="2.16.840.1.113883.6.8" displayName="10 liter per minute" level="0" type="L"/>
            <concept code="10.uN.s/(cm.m2)" codeSystem="2.16.840.1.113883.6.8" displayName="10 * microNewton * second / centimeter * (meter ^ 2)" level="0" type="L"/>
            <concept code="10.uN.s/cm" codeSystem="2.16.840.1.113883.6.8" displayName="10 * microNewton * second / centimeter" level="0" type="L"/>
            <concept code="10.uN.s/cm2" codeSystem="2.16.840.1.113883.6.8" displayName="10 * microNewton * second / (centimeter ^ 2)" level="0" type="L"/>
            <concept code="a" codeSystem="2.16.840.1.113883.6.8" displayName="year" level="0" type="L"/>
            <concept code="A/m" codeSystem="2.16.840.1.113883.6.8" displayName="AmpÃ¨re / meter" level="0" type="L"/>
            <concept code="att" codeSystem="2.16.840.1.113883.6.8" displayName="technical atmosphere" level="0" type="L"/>
            <concept code="bar" codeSystem="2.16.840.1.113883.6.8" displayName="bar" level="0" type="L"/>
            <concept code="Cel" codeSystem="2.16.840.1.113883.6.8" displayName="degree Celsius" level="0" type="L"/>
            <concept code="cg" codeSystem="2.16.840.1.113883.6.8" displayName="centigram" level="0" type="L"/>
            <concept code="cL" codeSystem="2.16.840.1.113883.6.8" displayName="centiliter" level="0" type="L"/>
            <concept code="cm" codeSystem="2.16.840.1.113883.6.8" displayName="centimeter" level="0" type="L"/>
            <concept code="cm[H2O]" codeSystem="2.16.840.1.113883.6.8" displayName="centimeter of water" level="0" type="L"/>
            <concept code="cm[H2O]/(s.m)" codeSystem="2.16.840.1.113883.6.8" displayName="centimeter of water column / second * meter" level="0" type="L"/>
            <concept code="cm[H2O]/L/s" codeSystem="2.16.840.1.113883.6.8" displayName="centimeter of water per liter per second" level="0" type="L"/>
            <concept code="cm[Hg]" codeSystem="2.16.840.1.113883.6.8" displayName="centimeter of mercury" level="0" type="L"/>
            <concept code="cm2" codeSystem="2.16.840.1.113883.6.8" displayName="square centimeter" level="0" type="L"/>
            <concept code="cm2/s" codeSystem="2.16.840.1.113883.6.8" displayName="square centimeter per second" level="0" type="L"/>
            <concept code="cm3" codeSystem="2.16.840.1.113883.6.8" displayName="cubic centimeter" level="0" type="L"/>
            <concept code="cP" codeSystem="2.16.840.1.113883.6.8" displayName="centiPoise" level="0" type="L"/>
            <concept code="cSt" codeSystem="2.16.840.1.113883.6.8" displayName="centiStokes" level="0" type="L"/>
            <concept code="d" codeSystem="2.16.840.1.113883.6.8" displayName="day" level="0" type="L"/>
            <concept code="dB" codeSystem="2.16.840.1.113883.6.8" displayName="decibel" level="0" type="L"/>
            <concept code="deg" codeSystem="2.16.840.1.113883.6.8" displayName="degree" level="0" type="L"/>
            <concept code="deg/s" codeSystem="2.16.840.1.113883.6.8" displayName="degree per second" level="0" type="L"/>
            <concept code="dg" codeSystem="2.16.840.1.113883.6.8" displayName="decigram" level="0" type="L"/>
            <concept code="dL" codeSystem="2.16.840.1.113883.6.8" displayName="deciliter" level="0" type="L"/>
            <concept code="dm" codeSystem="2.16.840.1.113883.6.8" displayName="decimeter" level="0" type="L"/>
            <concept code="dm2/s2" codeSystem="2.16.840.1.113883.6.8" displayName="square decimeter per square second" level="0" type="L"/>
            <concept code="eq" codeSystem="2.16.840.1.113883.6.8" displayName="equivalents" level="0" type="L"/>
            <concept code="eq/L" codeSystem="2.16.840.1.113883.6.8" displayName="equivalents / liter" level="0" type="L"/>
            <concept code="eq/mL" codeSystem="2.16.840.1.113883.6.8" displayName="equivalents / milliliter" level="0" type="L"/>
            <concept code="eq/mmol" codeSystem="2.16.840.1.113883.6.8" displayName="equivalents / millimole" level="0" type="L"/>
            <concept code="eq/umol" codeSystem="2.16.840.1.113883.6.8" displayName="equivalents / micromole" level="0" type="L"/>
            <concept code="erg" codeSystem="2.16.840.1.113883.6.8" displayName="erg" level="0" type="L"/>
            <concept code="eV" codeSystem="2.16.840.1.113883.6.8" displayName="electronvolt" level="0" type="L"/>
            <concept code="fg" codeSystem="2.16.840.1.113883.6.8" displayName="femtogram" level="0" type="L"/>
            <concept code="fL" codeSystem="2.16.840.1.113883.6.8" displayName="femtoliter" level="0" type="L"/>
            <concept code="fL/nL" codeSystem="2.16.840.1.113883.6.8" displayName="femtoliter / nanoliter" level="0" type="L"/>
            <concept code="fm" codeSystem="2.16.840.1.113883.6.8" displayName="femtometer" level="0" type="L"/>
            <concept code="fmol" codeSystem="2.16.840.1.113883.6.8" displayName="femtomole" level="0" type="L"/>
            <concept code="fmol/g" codeSystem="2.16.840.1.113883.6.8" displayName="femtomole per gram" level="0" type="L"/>
            <concept code="fmol/L" codeSystem="2.16.840.1.113883.6.8" displayName="femtomole per liter" level="0" type="L"/>
            <concept code="fmol/mg" codeSystem="2.16.840.1.113883.6.8" displayName="femtomole / milligram" level="0" type="L"/>
            <concept code="fmol/mL" codeSystem="2.16.840.1.113883.6.8" displayName="femtomole / milliliter" level="0" type="L"/>
            <concept code="g" codeSystem="2.16.840.1.113883.6.8" displayName="gram" level="0" type="L"/>
            <concept code="g.m" codeSystem="2.16.840.1.113883.6.8" displayName="gram * meter" level="0" type="L"/>
            <concept code="g.m/({{hb}}.m2)" codeSystem="2.16.840.1.113883.6.8" displayName="gram * meter / hb * (meter ^ 2)" level="0" type="L"/>
            <concept code="g.m/{{hb}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram * meter / hb" level="0" type="L"/>
            <concept code="g/(100.g)" codeSystem="2.16.840.1.113883.6.8" displayName="gram per 100 gram" level="0" type="L"/>
            <concept code="g/(12.h)" codeSystem="2.16.840.1.113883.6.8" displayName="gram per 12 hour" level="0" type="L"/>
            <concept code="g/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="gram per 24 hour" level="0" type="L"/>
            <concept code="g/(3.d)" codeSystem="2.16.840.1.113883.6.8" displayName="gram per 3 days" level="0" type="L"/>
            <concept code="g/(4.h)" codeSystem="2.16.840.1.113883.6.8" displayName="gram per 4 hour" level="0" type="L"/>
            <concept code="g/(48.h)" codeSystem="2.16.840.1.113883.6.8" displayName="gram per 48 hour" level="0" type="L"/>
            <concept code="g/(5.h)" codeSystem="2.16.840.1.113883.6.8" displayName="gram per 5 hour" level="0" type="L"/>
            <concept code="g/(6.h)" codeSystem="2.16.840.1.113883.6.8" displayName="gram per 6 hour" level="0" type="L"/>
            <concept code="g/(72.h)" codeSystem="2.16.840.1.113883.6.8" displayName="gram per 72 hour" level="0" type="L"/>
            <concept code="g/(8.h)" codeSystem="2.16.840.1.113883.6.8" displayName="gram / 8 * hour" level="0" type="L"/>
            <concept code="g/(8.kg.h)" codeSystem="2.16.840.1.113883.6.8" displayName="gram / 8 * kilogram * hour" level="0" type="L"/>
            <concept code="g/(kg.h)" codeSystem="2.16.840.1.113883.6.8" displayName="gram / kilogram * hour" level="0" type="L"/>
            <concept code="g/(kg.min)" codeSystem="2.16.840.1.113883.6.8" displayName="gram / kilogram * minute" level="0" type="L"/>
            <concept code="g/{{TotalWeight}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram / TotalWeight" level="0" type="L"/>
            <concept code="g/d" codeSystem="2.16.840.1.113883.6.8" displayName="gram per day" level="0" type="L"/>
            <concept code="g/dL" codeSystem="2.16.840.1.113883.6.8" displayName="gram per deciliter" level="0" type="L"/>
            <concept code="g/g" codeSystem="2.16.840.1.113883.6.8" displayName="gram per gram" level="0" type="L"/>
            <concept code="g/g{{Cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram / gram Cre" level="0" type="L"/>
            <concept code="g/g{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram / gram creat" level="0" type="L"/>
            <concept code="g/g{{tissue}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram per gram of tissue" level="0" type="L"/>
            <concept code="g/h" codeSystem="2.16.840.1.113883.6.8" displayName="gram per hour" level="0" type="L"/>
            <concept code="g/h/m2" codeSystem="2.16.840.1.113883.6.8" displayName="gram per hour per square meter" level="0" type="L"/>
            <concept code="g/kg" codeSystem="2.16.840.1.113883.6.8" displayName="gram per kilogram" level="0" type="L"/>
            <concept code="g/kg/d" codeSystem="2.16.840.1.113883.6.8" displayName="gram per kilogram per day" level="0" type="L"/>
            <concept code="g/L" codeSystem="2.16.840.1.113883.6.8" displayName="gram per liter" level="0" type="L"/>
            <concept code="g/m2" codeSystem="2.16.840.1.113883.6.8" displayName="grams Per Square Meter" level="0" type="L"/>
            <concept code="g/mg" codeSystem="2.16.840.1.113883.6.8" displayName="gram per milligram" level="0" type="L"/>
            <concept code="g/min" codeSystem="2.16.840.1.113883.6.8" displayName="gram per minute" level="0" type="L"/>
            <concept code="g/mL" codeSystem="2.16.840.1.113883.6.8" displayName="gram per milliliter" level="0" type="L"/>
            <concept code="g/mmol" codeSystem="2.16.840.1.113883.6.8" displayName="gram per millimole" level="0" type="L"/>
            <concept code="g/mmol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram / millimole creat" level="0" type="L"/>
            <concept code="g/mol" codeSystem="2.16.840.1.113883.6.8" displayName="gram per mole" level="0" type="L"/>
            <concept code="GBq" codeSystem="2.16.840.1.113883.6.8" displayName="gigaBecquerel" level="0" type="L"/>
            <concept code="h" codeSystem="2.16.840.1.113883.6.8" displayName="hour" level="0" type="L"/>
            <concept code="hL" codeSystem="2.16.840.1.113883.6.8" displayName="hectoliter" level="0" type="L"/>
            <concept code="Hz" codeSystem="2.16.840.1.113883.6.8" displayName="Hertz" level="0" type="L"/>
            <concept code="[iU]" codeSystem="2.16.840.1.113883.6.8" displayName="international unit" level="0" type="L"/>
            <concept code="J" codeSystem="2.16.840.1.113883.6.8" displayName="joule" level="0" type="L"/>
            <concept code="J/L" codeSystem="2.16.840.1.113883.6.8" displayName="joule per liter" level="0" type="L"/>
            <concept code="K" codeSystem="2.16.840.1.113883.6.8" displayName="Kelvin" level="0" type="L"/>
            <concept code="K/W" codeSystem="2.16.840.1.113883.6.8" displayName="Kelvin / Watt" level="0" type="L"/>
            <concept code="k[IU]/L" codeSystem="2.16.840.1.113883.6.8" displayName="kilo international unit per liter" level="0" type="L"/>
            <concept code="k[IU]/mL" codeSystem="2.16.840.1.113883.6.8" displayName="kilo international unit per milliliter" level="0" type="L"/>
            <concept code="kat/kg" codeSystem="2.16.840.1.113883.6.8" displayName="katal / kilogram" level="0" type="L"/>
            <concept code="kat/L" codeSystem="2.16.840.1.113883.6.8" displayName="katal / liter" level="0" type="L"/>
            <concept code="kBq" codeSystem="2.16.840.1.113883.6.8" displayName="kiloBecquerel" level="0" type="L"/>
            <concept code="kcal" codeSystem="2.16.840.1.113883.6.8" displayName="kilocalorie" level="0" type="L"/>
            <concept code="kcal/(8.h)" codeSystem="2.16.840.1.113883.6.8" displayName="kilocalorie / 8 * hour" level="0" type="L"/>
            <concept code="kcal/h" codeSystem="2.16.840.1.113883.6.8" displayName="kilocalorie per hour" level="0" type="L"/>
            <concept code="kg" codeSystem="2.16.840.1.113883.6.8" displayName="kilogram" level="0" type="L"/>
            <concept code="kg.m/s" codeSystem="2.16.840.1.113883.6.8" displayName="kilogram meter per second" level="0" type="L"/>
            <concept code="kg/(s.m2)" codeSystem="2.16.840.1.113883.6.8" displayName="kilogram per second per square meter" level="0" type="L"/>
            <concept code="kg/h" codeSystem="2.16.840.1.113883.6.8" displayName="kilogram per hour" level="0" type="L"/>
            <concept code="kg/L" codeSystem="2.16.840.1.113883.6.8" displayName="kilogram per liter" level="0" type="L"/>
            <concept code="kg/m2" codeSystem="2.16.840.1.113883.6.8" displayName="kilogram / (meter ^ 2)" level="0" type="L"/>
            <concept code="kg/m3" codeSystem="2.16.840.1.113883.6.8" displayName="kilogram / (meter ^ 3)" level="0" type="L"/>
            <concept code="kg/min" codeSystem="2.16.840.1.113883.6.8" displayName="kilogram / minute" level="0" type="L"/>
            <concept code="kg/mol" codeSystem="2.16.840.1.113883.6.8" displayName="kilogram per mole" level="0" type="L"/>
            <concept code="kg/s" codeSystem="2.16.840.1.113883.6.8" displayName="kilogram / second" level="0" type="L"/>
            <concept code="kL" codeSystem="2.16.840.1.113883.6.8" displayName="kiloliter" level="0" type="L"/>
            <concept code="km" codeSystem="2.16.840.1.113883.6.8" displayName="kilometer" level="0" type="L"/>
            <concept code="kPa" codeSystem="2.16.840.1.113883.6.8" displayName="kiloPascal" level="0" type="L"/>
            <concept code="ks" codeSystem="2.16.840.1.113883.6.8" displayName="kilosecond" level="0" type="L"/>
            <concept code="kU/g" codeSystem="2.16.840.1.113883.6.8" displayName="kiloenzyme Unit per gram" level="0" type="L"/>
            <concept code="kU/h" codeSystem="2.16.840.1.113883.6.8" displayName="kiloUnit / hour" level="0" type="L"/>
            <concept code="kU/L" codeSystem="2.16.840.1.113883.6.8" displayName="kiloenzyme Unit per liter" level="0" type="L"/>
            <concept code="kU/mL" codeSystem="2.16.840.1.113883.6.8" displayName="kilo enzyme unit per milliliter" level="0" type="L"/>
            <concept code="L" codeSystem="2.16.840.1.113883.6.8" displayName="liter" level="0" type="L"/>
            <concept code="L.s2/s" codeSystem="2.16.840.1.113883.6.8" displayName="liter * (second ^ 2) / second" level="0" type="L"/>
            <concept code="L/(8.h)" codeSystem="2.16.840.1.113883.6.8" displayName="liter per 8 hour" level="0" type="L"/>
            <concept code="L/(min.m2)" codeSystem="2.16.840.1.113883.6.8" displayName="liter per minute per square meter" level="0" type="L"/>
            <concept code="L/d" codeSystem="2.16.840.1.113883.6.8" displayName="liter per day" level="0" type="L"/>
            <concept code="L/h" codeSystem="2.16.840.1.113883.6.8" displayName="liter per hour" level="0" type="L"/>
            <concept code="L/kg" codeSystem="2.16.840.1.113883.6.8" displayName="liter per kilogram" level="0" type="L"/>
            <concept code="L/L" codeSystem="2.16.840.1.113883.6.8" displayName="liter per liter" level="0" type="L"/>
            <concept code="L/min" codeSystem="2.16.840.1.113883.6.8" displayName="liter per minute" level="0" type="L"/>
            <concept code="L/s" codeSystem="2.16.840.1.113883.6.8" displayName="liter / second" level="0" type="L"/>
            <concept code="lm/m2" codeSystem="2.16.840.1.113883.6.8" displayName="lumen / (meter ^ 2)" level="0" type="L"/>
            <concept code="m" codeSystem="2.16.840.1.113883.6.8" displayName="meter" level="0" type="L"/>
            <concept code="m/s" codeSystem="2.16.840.1.113883.6.8" displayName="meter per second" level="0" type="L"/>
            <concept code="m/s2" codeSystem="2.16.840.1.113883.6.8" displayName="meter per square second" level="0" type="L"/>
            <concept code="m[iU]" codeSystem="2.16.840.1.113883.6.8" displayName="milliinternational unit" level="0" type="L"/>
            <concept code="m[IU]/L" codeSystem="2.16.840.1.113883.6.8" displayName="milli international unit per liter" level="0" type="L"/>
            <concept code="m[IU]/mL" codeSystem="2.16.840.1.113883.6.8" displayName="milli international unit per milliliter" level="0" type="L"/>
            <concept code="m2" codeSystem="2.16.840.1.113883.6.8" displayName="square meter" level="0" type="L"/>
            <concept code="m2/s" codeSystem="2.16.840.1.113883.6.8" displayName="square meter per second" level="0" type="L"/>
            <concept code="m3/s" codeSystem="2.16.840.1.113883.6.8" displayName="cubic meter per second" level="0" type="L"/>
            <concept code="mA" codeSystem="2.16.840.1.113883.6.8" displayName="milliAmpÃ¨re" level="0" type="L"/>
            <concept code="mbar" codeSystem="2.16.840.1.113883.6.8" displayName="millibar" level="0" type="L"/>
            <concept code="mbar.s/L" codeSystem="2.16.840.1.113883.6.8" displayName="millibar second per liter" level="0" type="L"/>
            <concept code="MBq" codeSystem="2.16.840.1.113883.6.8" displayName="megaBecquerel" level="0" type="L"/>
            <concept code="mCi" codeSystem="2.16.840.1.113883.6.8" displayName="milliCurie" level="0" type="L"/>
            <concept code="meq" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent" level="0" type="L"/>
            <concept code="meq/(12.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per 12 hour" level="0" type="L"/>
            <concept code="meq/(2.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per 2 hour" level="0" type="L"/>
            <concept code="meq/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per 24 hour" level="0" type="L"/>
            <concept code="meq/(8.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per 8 hour" level="0" type="L"/>
            <concept code="meq/(8.h.kg)" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalents / 8 * hour * kilogram" level="0" type="L"/>
            <concept code="meq/(kg.d)" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalents / kilogram * day" level="0" type="L"/>
            <concept code="meq/{{Specimen}}" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalents / Specimen" level="0" type="L"/>
            <concept code="meq/d" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per day" level="0" type="L"/>
            <concept code="meq/dL" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per deciliter" level="0" type="L"/>
            <concept code="meq/g" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per gram" level="0" type="L"/>
            <concept code="meq/g{{Cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalents / gram Cre" level="0" type="L"/>
            <concept code="meq/h" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per hour" level="0" type="L"/>
            <concept code="meq/kg" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per kilogram" level="0" type="L"/>
            <concept code="meq/kg/h" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per kilogram per hour" level="0" type="L"/>
            <concept code="meq/kg/min" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalents / kilogram / minute" level="0" type="L"/>
            <concept code="meq/L" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per liter" level="0" type="L"/>
            <concept code="meq/m2" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per square meter" level="0" type="L"/>
            <concept code="meq/min" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per minute" level="0" type="L"/>
            <concept code="meq/mL" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per milliliter" level="0" type="L"/>
            <concept code="mg" codeSystem="2.16.840.1.113883.6.8" displayName="milligram" level="0" type="L"/>
            <concept code="mg/(10.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per 10 hour" level="0" type="L"/>
            <concept code="mg/(12.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per 12 hour" level="0" type="L"/>
            <concept code="mg/(18.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per 18 hour" level="0" type="L"/>
            <concept code="mg/(2.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per 2 hour" level="0" type="L"/>
            <concept code="mg/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per 24 hour" level="0" type="L"/>
            <concept code="mg/(72.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per 72 hour" level="0" type="L"/>
            <concept code="mg/(8.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per 8 hour" level="0" type="L"/>
            <concept code="mg/(8.h.kg)" codeSystem="2.16.840.1.113883.6.8" displayName="milligram / 8 * hour * kilogram" level="0" type="L"/>
            <concept code="mg/(kg.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milligram / kilogram * hour" level="0" type="L"/>
            <concept code="mg/{{Hgb}}/g" codeSystem="2.16.840.1.113883.6.8" displayName="milligram / Hgb / gram" level="0" type="L"/>
            <concept code="mg/{{Specimen}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram / Specimen" level="0" type="L"/>
            <concept code="mg/{{Tot'Volume}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram / Tot'Volume" level="0" type="L"/>
            <concept code="mg/{{Volume}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram / Volume" level="0" type="L"/>
            <concept code="mg/d" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per day" level="0" type="L"/>
            <concept code="mg/d/(173.10*-2.m2)" codeSystem="2.16.840.1.113883.6.8" displayName="milligram / day / 173 * (the number ten for arbitrary powers ^ -2) * (meter ^ 2)" level="0" type="L"/>
            <concept code="mg/dL" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per deciliter" level="0" type="L"/>
            <concept code="mg/g" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per gram" level="0" type="L"/>
            <concept code="mg/g{{Cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram / gram Cre" level="0" type="L"/>
            <concept code="mg/g{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per gram of creatinine" level="0" type="L"/>
            <concept code="mg/h" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per hour" level="0" type="L"/>
            <concept code="mg/kg" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per kilogram" level="0" type="L"/>
            <concept code="mg/kg/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milligram / kilogram / 24 * hour" level="0" type="L"/>
            <concept code="mg/kg/d" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per kilogram per day" level="0" type="L"/>
            <concept code="mg/kg/min" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per kilogram per minute" level="0" type="L"/>
            <concept code="mg/L" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per liter" level="0" type="L"/>
            <concept code="mg/m2" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per square meter" level="0" type="L"/>
            <concept code="mg/m3" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per cubic meter" level="0" type="L"/>
            <concept code="mg/mg" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per milligram" level="0" type="L"/>
            <concept code="mg/mg{{cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram / milligram cre" level="0" type="L"/>
            <concept code="mg/min" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per minute" level="0" type="L"/>
            <concept code="mg/mL" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per milliliter" level="0" type="L"/>
            <concept code="mg/mmol" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per millimole" level="0" type="L"/>
            <concept code="mg/mmol{{Cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram / millimole Cre" level="0" type="L"/>
            <concept code="mg/mmol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per millimole of creatinine" level="0" type="L"/>
            <concept code="mg/wk" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per week" level="0" type="L"/>
            <concept code="mg{{Phenylketones}}/dL" codeSystem="2.16.840.1.113883.6.8" displayName="milligram Phenylketones / deciliter" level="0" type="L"/>
            <concept code="min" codeSystem="2.16.840.1.113883.6.8" displayName="minute" level="0" type="L"/>
            <concept code="mL" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter" level="0" type="L"/>
            <concept code="mL/({{h'b}}.m2)" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter / h'b * (meter ^ 2)" level="0" type="L"/>
            <concept code="mL/(10.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per 10 hour" level="0" type="L"/>
            <concept code="mL/(12.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per 12 hour" level="0" type="L"/>
            <concept code="mL/(2.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per 2 hour" level="0" type="L"/>
            <concept code="mL/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per 24 hour" level="0" type="L"/>
            <concept code="mL/(4.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per 4 hour" level="0" type="L"/>
            <concept code="mL/(72.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per 72 hour" level="0" type="L"/>
            <concept code="mL/(8.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per 8 hour" level="0" type="L"/>
            <concept code="mL/(kg.min)" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter / kilogram * minute" level="0" type="L"/>
            <concept code="mL/[sin_i]" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per square inch (international)" level="0" type="L"/>
            <concept code="mL/{{h'b}}" codeSystem="2.16.840.1.113883.6.8" displayName="MilliLitersPerHeartbeat [SI Volume Units]" level="0" type="L"/>
            <concept code="mL/cm[H2O]" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter / centimeter of water column" level="0" type="L"/>
            <concept code="mL/d" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per day" level="0" type="L"/>
            <concept code="mL/dL" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per deciliter" level="0" type="L"/>
            <concept code="mL/h" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per hour" level="0" type="L"/>
            <concept code="mL/kg" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per kilogram" level="0" type="L"/>
            <concept code="mL/kg/(8.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per kilogram per 8 hour" level="0" type="L"/>
            <concept code="mL/kg/d" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per kilogram per day" level="0" type="L"/>
            <concept code="mL/kg/h" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per kilogram per hour" level="0" type="L"/>
            <concept code="mL/kg/min" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per kilogram per minute" level="0" type="L"/>
            <concept code="mL/L" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per liter" level="0" type="L"/>
            <concept code="mL/m2" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per square meter" level="0" type="L"/>
            <concept code="mL/mbar" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per millibar" level="0" type="L"/>
            <concept code="mL/min" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per minute" level="0" type="L"/>
            <concept code="mL/min/(173.10*-2.m2)" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter / minute / 173 * (the number ten for arbitrary powers ^ -2) * (meter ^ 2)" level="0" type="L"/>
            <concept code="mL/min/{{1.73_m2}}" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per minute per 1.73 square meter" level="0" type="L"/>
            <concept code="mL/min/m2" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per minute per square meter" level="0" type="L"/>
            <concept code="mL/mm" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per millimeter" level="0" type="L"/>
            <concept code="mL/s" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per second" level="0" type="L"/>
            <concept code="mm" codeSystem="2.16.840.1.113883.6.8" displayName="millimeter" level="0" type="L"/>
            <concept code="mm/h" codeSystem="2.16.840.1.113883.6.8" displayName="millimeter per hour" level="0" type="L"/>
            <concept code="mm/min" codeSystem="2.16.840.1.113883.6.8" displayName="millimeter per minute" level="0" type="L"/>
            <concept code="mm[H2O]" codeSystem="2.16.840.1.113883.6.8" displayName="millimeter of water" level="0" type="L"/>
            <concept code="mm[Hg]" codeSystem="2.16.840.1.113883.6.8" displayName="millimeter of mercury" level="0" type="L"/>
            <concept code="mm2" codeSystem="2.16.840.1.113883.6.8" displayName="square millimeter" level="0" type="L"/>
            <concept code="mm3" codeSystem="2.16.840.1.113883.6.8" displayName="cubic millimeter" level="0" type="L"/>
            <concept code="mmol" codeSystem="2.16.840.1.113883.6.8" displayName="millimole" level="0" type="L"/>
            <concept code="mmol/(12.h)" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per 12 hour" level="0" type="L"/>
            <concept code="mmol/(18.h)" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per 18 hour" level="0" type="L"/>
            <concept code="mmol/(2.h)" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per 2 hour" level="0" type="L"/>
            <concept code="mmol/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per 24 hour" level="0" type="L"/>
            <concept code="mmol/(6.h)" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per 6 hour" level="0" type="L"/>
            <concept code="mmol/(8.h)" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per 8 hour" level="0" type="L"/>
            <concept code="mmol/(8.h.kg)" codeSystem="2.16.840.1.113883.6.8" displayName="millimole / 8 * hour * kilogram" level="0" type="L"/>
            <concept code="mmol/{{Tot'Volume}}" codeSystem="2.16.840.1.113883.6.8" displayName="millimole / Tot'Volume" level="0" type="L"/>
            <concept code="mmol/d" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per day" level="0" type="L"/>
            <concept code="mmol/dL" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per deciliter" level="0" type="L"/>
            <concept code="mmol/g" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per gram" level="0" type="L"/>
            <concept code="mmol/g{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per gram of creatinine" level="0" type="L"/>
            <concept code="mmol/g{{hemoglobin}}" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per gram of hemoglobin" level="0" type="L"/>
            <concept code="mmol/h" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per hour" level="0" type="L"/>
            <concept code="mmol/h/mg{{Hb}}" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per hour per milligram of hemoglobin" level="0" type="L"/>
            <concept code="mmol/h/mg{{protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per hour per milligram of protein" level="0" type="L"/>
            <concept code="mmol/kg" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per kilogram" level="0" type="L"/>
            <concept code="mmol/kg/d" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per kilogram per day" level="0" type="L"/>
            <concept code="mmol/kg/h" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per kilogram per hour" level="0" type="L"/>
            <concept code="mmol/kg/min" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per kilogram per minute" level="0" type="L"/>
            <concept code="mmol/kg{{H2O}}" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per kilogram of water" level="0" type="L"/>
            <concept code="mmol/L" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per liter" level="0" type="L"/>
            <concept code="mmol/L/s" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per liter per second" level="0" type="L"/>
            <concept code="mmol/m" codeSystem="2.16.840.1.113883.6.8" displayName="millimole / meter" level="0" type="L"/>
            <concept code="mmol/m2" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per square meter" level="0" type="L"/>
            <concept code="mmol/min" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per minute" level="0" type="L"/>
            <concept code="mmol/mmol" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per millimole" level="0" type="L"/>
            <concept code="mmol/mol" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per mole" level="0" type="L"/>
            <concept code="mmol/mol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per mole of creatinine" level="0" type="L"/>
            <concept code="mmol/s/L" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per second per liter" level="0" type="L"/>
            <concept code="mo" codeSystem="2.16.840.1.113883.6.8" displayName="month" level="0" type="L"/>
            <concept code="mol" codeSystem="2.16.840.1.113883.6.8" displayName="mole" level="0" type="L"/>
            <concept code="mol/d" codeSystem="2.16.840.1.113883.6.8" displayName="mole per day" level="0" type="L"/>
            <concept code="mol/kg" codeSystem="2.16.840.1.113883.6.8" displayName="mole per kilogram" level="0" type="L"/>
            <concept code="mol/kg/s" codeSystem="2.16.840.1.113883.6.8" displayName="mole per kilogram per second" level="0" type="L"/>
            <concept code="mol/L" codeSystem="2.16.840.1.113883.6.8" displayName="mole per liter" level="0" type="L"/>
            <concept code="mol/m3" codeSystem="2.16.840.1.113883.6.8" displayName="mole per cubic meter" level="0" type="L"/>
            <concept code="mol/mL" codeSystem="2.16.840.1.113883.6.8" displayName="mole per milliliter" level="0" type="L"/>
            <concept code="mol/mol" codeSystem="2.16.840.1.113883.6.8" displayName="mole per mole" level="0" type="L"/>
            <concept code="mol/mol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="mole / mole creat" level="0" type="L"/>
            <concept code="mol/s" codeSystem="2.16.840.1.113883.6.8" displayName="mole per second" level="0" type="L"/>
            <concept code="mosm" codeSystem="2.16.840.1.113883.6.8" displayName="milliosmole" level="0" type="L"/>
            <concept code="mosm/kg" codeSystem="2.16.840.1.113883.6.8" displayName="milliosmole per kilogram" level="0" type="L"/>
            <concept code="mosm/L" codeSystem="2.16.840.1.113883.6.8" displayName="milliosmole per liter" level="0" type="L"/>
            <concept code="mPa" codeSystem="2.16.840.1.113883.6.8" displayName="millipascal" level="0" type="L"/>
            <concept code="ms" codeSystem="2.16.840.1.113883.6.8" displayName="millisecond" level="0" type="L"/>
            <concept code="mU" codeSystem="2.16.840.1.113883.6.8" displayName="millienzyme Unit" level="0" type="L"/>
            <concept code="mU/g" codeSystem="2.16.840.1.113883.6.8" displayName="millienzyme Unit per gram" level="0" type="L"/>
            <concept code="mU/g{{Hgb}}" codeSystem="2.16.840.1.113883.6.8" displayName="milliUnit / gram Hgb" level="0" type="L"/>
            <concept code="mU/L" codeSystem="2.16.840.1.113883.6.8" displayName="millienzyme Unit per liter" level="0" type="L"/>
            <concept code="mU/mg" codeSystem="2.16.840.1.113883.6.8" displayName="milliUnit / milligram" level="0" type="L"/>
            <concept code="mU/mg{{Cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="milliUnit / milligram Cre" level="0" type="L"/>
            <concept code="mU/min" codeSystem="2.16.840.1.113883.6.8" displayName="milliUnit / minute" level="0" type="L"/>
            <concept code="mU/mL" codeSystem="2.16.840.1.113883.6.8" displayName="millienzyme Unit per milliliter" level="0" type="L"/>
            <concept code="mU/mL/min" codeSystem="2.16.840.1.113883.6.8" displayName="millienzyme Unit per milliliter per minute" level="0" type="L"/>
            <concept code="mU/mmol{{creatinine}}" codeSystem="2.16.840.1.113883.6.8" displayName="millienzyme Unit per millimole of creatinine" level="0" type="L"/>
            <concept code="mU/mmol{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="millienzyme Unit per millimole of red blood cells" level="0" type="L"/>
            <concept code="mV" codeSystem="2.16.840.1.113883.6.8" displayName="milliVolt" level="0" type="L"/>
            <concept code="N" codeSystem="2.16.840.1.113883.6.8" displayName="Newton" level="0" type="L"/>
            <concept code="N.cm" codeSystem="2.16.840.1.113883.6.8" displayName="Newton centimeter" level="0" type="L"/>
            <concept code="N.s" codeSystem="2.16.840.1.113883.6.8" displayName="Newton second" level="0" type="L"/>
            <concept code="nCi" codeSystem="2.16.840.1.113883.6.8" displayName="nanoCurie" level="0" type="L"/>
            <concept code="ng" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram" level="0" type="L"/>
            <concept code="ng/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per 24 hour" level="0" type="L"/>
            <concept code="ng/(8.h)" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per 8 hour" level="0" type="L"/>
            <concept code="ng/(8.h.kg)" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram / 8 * hour * kilogram" level="0" type="L"/>
            <concept code="ng/(kg.d)" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram / kilogram * day" level="0" type="L"/>
            <concept code="ng/(kg.h)" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram / kilogram * hour" level="0" type="L"/>
            <concept code="ng/(kg.min)" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram / kilogram * minute" level="0" type="L"/>
            <concept code="ng/10*6" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per million" level="0" type="L"/>
            <concept code="ng/d" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per day" level="0" type="L"/>
            <concept code="ng/dL" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per deciliter" level="0" type="L"/>
            <concept code="ng/dL/h" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram / deciliter / hour" level="0" type="L"/>
            <concept code="ng/g" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per gram" level="0" type="L"/>
            <concept code="ng/g{{Cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram / gram Cre" level="0" type="L"/>
            <concept code="ng/g{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per gram of creatinine" level="0" type="L"/>
            <concept code="ng/h" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per hour" level="0" type="L"/>
            <concept code="ng/kg" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per kilogram" level="0" type="L"/>
            <concept code="ng/kg/(8.h)" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per kilogram per 8 hour" level="0" type="L"/>
            <concept code="ng/kg/h" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per kilogram per hour" level="0" type="L"/>
            <concept code="ng/kg/min" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per kilogram per minute" level="0" type="L"/>
            <concept code="ng/L" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per liter" level="0" type="L"/>
            <concept code="ng/m2" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per square meter" level="0" type="L"/>
            <concept code="ng/mg" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per milligram" level="0" type="L"/>
            <concept code="ng/mg/h" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per milligram per hour" level="0" type="L"/>
            <concept code="ng/mg{{Protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram / milligram Protein" level="0" type="L"/>
            <concept code="ng/min" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per minute" level="0" type="L"/>
            <concept code="ng/mL" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per millliiter" level="0" type="L"/>
            <concept code="ng/mL/h" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per milliliter per hour" level="0" type="L"/>
            <concept code="ng/mL{{rbc}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram / milliliter rbc" level="0" type="L"/>
            <concept code="ng/s" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per second" level="0" type="L"/>
            <concept code="nkat" codeSystem="2.16.840.1.113883.6.8" displayName="nanokatal" level="0" type="L"/>
            <concept code="nL" codeSystem="2.16.840.1.113883.6.8" displayName="nanoliter" level="0" type="L"/>
            <concept code="nm" codeSystem="2.16.840.1.113883.6.8" displayName="nanometer" level="0" type="L"/>
            <concept code="nm/s/L" codeSystem="2.16.840.1.113883.6.8" displayName="nanometer per second per liter" level="0" type="L"/>
            <concept code="nmol" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole" level="0" type="L"/>
            <concept code="nmol/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per 24 hour" level="0" type="L"/>
            <concept code="nmol/d" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per day" level="0" type="L"/>
            <concept code="nmol/dL" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per deciliter" level="0" type="L"/>
            <concept code="nmol/g" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per gram" level="0" type="L"/>
            <concept code="nmol/g{{Cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole / gram Cre" level="0" type="L"/>
            <concept code="nmol/g{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per gram of creatinine" level="0" type="L"/>
            <concept code="nmol/g{{dry_wt}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per gram of dry weight" level="0" type="L"/>
            <concept code="nmol/h/L" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per hour per liter" level="0" type="L"/>
            <concept code="nmol/h/mg{{protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per hour per milligram of protein" level="0" type="L"/>
            <concept code="nmol/h/mL" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per hour per milliliter" level="0" type="L"/>
            <concept code="nmol/L" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per liter" level="0" type="L"/>
            <concept code="nmol/L/mmol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per liter per millimole of creatinine" level="0" type="L"/>
            <concept code="nmol/L/s" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per liter per second" level="0" type="L"/>
            <concept code="nmol/L{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per liter of red blood cells" level="0" type="L"/>
            <concept code="nmol/m/mg{{protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per meter per milligram of protein" level="0" type="L"/>
            <concept code="nmol/mg" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per milligram" level="0" type="L"/>
            <concept code="nmol/mg/h" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per milligram per hour" level="0" type="L"/>
            <concept code="nmol/min/mg{{hemoglobin}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per minute per milligram of hemoglobin" level="0" type="L"/>
            <concept code="nmol/min/mg{{protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per minute per milligram of protein" level="0" type="L"/>
            <concept code="nmol/min/mL" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per minute per milliliter" level="0" type="L"/>
            <concept code="nmol/mL" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per milliliter" level="0" type="L"/>
            <concept code="nmol/mL/h" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per milliliter per hour" level="0" type="L"/>
            <concept code="nmol/mL/min" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per milliliter per minute" level="0" type="L"/>
            <concept code="nmol/mmol" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per millimole" level="0" type="L"/>
            <concept code="nmol/mmol{{Cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole / millimole Cre" level="0" type="L"/>
            <concept code="nmol/mmol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per millimole of creatinine" level="0" type="L"/>
            <concept code="nmol/mol" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per mole" level="0" type="L"/>
            <concept code="nmol/nmol" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per nanomole" level="0" type="L"/>
            <concept code="nmol/s" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per second" level="0" type="L"/>
            <concept code="nmol/s/L" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per second per liter" level="0" type="L"/>
            <concept code="nmol/umol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per micromole  of creatinine" level="0" type="L"/>
            <concept code="ns" codeSystem="2.16.840.1.113883.6.8" displayName="nanosecond" level="0" type="L"/>
            <concept code="Ohm" codeSystem="2.16.840.1.113883.6.8" displayName="Ohm" level="0" type="L"/>
            <concept code="osm/kg" codeSystem="2.16.840.1.113883.6.8" displayName="osmole per kilogram" level="0" type="L"/>
            <concept code="osm/L" codeSystem="2.16.840.1.113883.6.8" displayName="osmole per liter" level="0" type="L"/>
            <concept code="Pa" codeSystem="2.16.840.1.113883.6.8" displayName="Pascal" level="0" type="L"/>
            <concept code="pg" codeSystem="2.16.840.1.113883.6.8" displayName="picogram" level="0" type="L"/>
            <concept code="pg/dL" codeSystem="2.16.840.1.113883.6.8" displayName="picogram per deciliter" level="0" type="L"/>
            <concept code="pg/L" codeSystem="2.16.840.1.113883.6.8" displayName="picogram per liter" level="0" type="L"/>
            <concept code="pg/mg" codeSystem="2.16.840.1.113883.6.8" displayName="picogram per milligram" level="0" type="L"/>
            <concept code="pg/mL" codeSystem="2.16.840.1.113883.6.8" displayName="picogram per milliliter" level="0" type="L"/>
            <concept code="pg/mm" codeSystem="2.16.840.1.113883.6.8" displayName="picogram per millimeter" level="0" type="L"/>
            <concept code="pkat" codeSystem="2.16.840.1.113883.6.8" displayName="picokatal" level="0" type="L"/>
            <concept code="pL" codeSystem="2.16.840.1.113883.6.8" displayName="picoliter" level="0" type="L"/>
            <concept code="pm" codeSystem="2.16.840.1.113883.6.8" displayName="picometer" level="0" type="L"/>
            <concept code="pmol" codeSystem="2.16.840.1.113883.6.8" displayName="picomole" level="0" type="L"/>
            <concept code="pmol/d" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per day" level="0" type="L"/>
            <concept code="pmol/dL" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per deciliter" level="0" type="L"/>
            <concept code="pmol/g" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per gram" level="0" type="L"/>
            <concept code="pmol/h/mg{{protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per hour per milligram of protein" level="0" type="L"/>
            <concept code="pmol/h/mL" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per hour per milliliter" level="0" type="L"/>
            <concept code="pmol/L" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per liter" level="0" type="L"/>
            <concept code="pmol/mg{{protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per milligram of protein" level="0" type="L"/>
            <concept code="pmol/min" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per minute" level="0" type="L"/>
            <concept code="pmol/min/mg{{protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per minute per milligram of protein" level="0" type="L"/>
            <concept code="pmol/mL" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per milliliter" level="0" type="L"/>
            <concept code="pmol/mmol" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per millimole" level="0" type="L"/>
            <concept code="pmol/mmol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per millimole of creatinine" level="0" type="L"/>
            <concept code="pmol/mol" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per mole" level="0" type="L"/>
            <concept code="pmol/umol" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per micromole" level="0" type="L"/>
            <concept code="pmol/umol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per micromole of creatinine" level="0" type="L"/>
            <concept code="ps" codeSystem="2.16.840.1.113883.6.8" displayName="picosecond" level="0" type="L"/>
            <concept code="pT" codeSystem="2.16.840.1.113883.6.8" displayName="picotesla" level="0" type="L"/>
            <concept code="s" codeSystem="2.16.840.1.113883.6.8" displayName="second" level="0" type="L"/>
            <concept code="St" codeSystem="2.16.840.1.113883.6.8" displayName="Stokes" level="0" type="L"/>
            <concept code="t" codeSystem="2.16.840.1.113883.6.8" displayName="tonne" level="0" type="L"/>
            <concept code="U" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme Unit" level="0" type="L"/>
            <concept code="U/(1.h)" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme Unit per 1 hour" level="0" type="L"/>
            <concept code="U/(12.h)" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per 12 hour" level="0" type="L"/>
            <concept code="U/(18.h)" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme Unit per 18 hour" level="0" type="L"/>
            <concept code="U/(2.h)" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per 2 hour" level="0" type="L"/>
            <concept code="U/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per 24 hour" level="0" type="L"/>
            <concept code="U/10*10{{cells}}" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per 10 billion cells" level="0" type="L"/>
            <concept code="U/10*12" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per trillion" level="0" type="L"/>
            <concept code="U/10*6" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per million" level="0" type="L"/>
            <concept code="U/10*9" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per billion" level="0" type="L"/>
            <concept code="U/d" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per day" level="0" type="L"/>
            <concept code="U/dL" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per deciliter" level="0" type="L"/>
            <concept code="U/g" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per gram" level="0" type="L"/>
            <concept code="U/g{{Cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="Unit / gram Cre" level="0" type="L"/>
            <concept code="U/g{{Hb}}" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per gram of hemoglobin" level="0" type="L"/>
            <concept code="U/g{{hemoglobin}}" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme Unit per gram of hemoglobin" level="0" type="L"/>
            <concept code="U/g{{Hgb}}" codeSystem="2.16.840.1.113883.6.8" displayName="UnitsPerGramHemoglobin" level="0" type="L"/>
            <concept code="U/h" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per hour" level="0" type="L"/>
            <concept code="U/kg/h" codeSystem="2.16.840.1.113883.6.8" displayName="Unit / kilogram / hour" level="0" type="L"/>
            <concept code="U/kg{{Hb}}" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per kilogram of hemoglobin" level="0" type="L"/>
            <concept code="U/kg{{hemoglobin}}" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme Unit per kilogram of hemoglobin" level="0" type="L"/>
            <concept code="U/L" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per liter" level="0" type="L"/>
            <concept code="U/min" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per minute" level="0" type="L"/>
            <concept code="U/mL" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per milliliter" level="0" type="L"/>
            <concept code="U/mL{{RBC}}" codeSystem="2.16.840.1.113883.6.8" displayName="Unit / milliliter RBC" level="0" type="L"/>
            <concept code="U/mL{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per milliliter of red blood cells" level="0" type="L"/>
            <concept code="U/mmol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per millimole of creatinine" level="0" type="L"/>
            <concept code="U/mol" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme Unit per mole" level="0" type="L"/>
            <concept code="U/s" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per second" level="0" type="L"/>
            <concept code="U/umol" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme Unit per micromole" level="0" type="L"/>
            <concept code="u[IU]" codeSystem="2.16.840.1.113883.6.8" displayName="micro international unit" level="0" type="L"/>
            <concept code="u[IU]/L" codeSystem="2.16.840.1.113883.6.8" displayName="microinternational unit per liter" level="0" type="L"/>
            <concept code="u[IU]/mL" codeSystem="2.16.840.1.113883.6.8" displayName="micro international unit per milliliter" level="0" type="L"/>
            <concept code="ueq" codeSystem="2.16.840.1.113883.6.8" displayName="microequivalents" level="0" type="L"/>
            <concept code="ueq/L" codeSystem="2.16.840.1.113883.6.8" displayName="microequivalent per liter" level="0" type="L"/>
            <concept code="ueq/mL" codeSystem="2.16.840.1.113883.6.8" displayName="microequivalent per milliliter" level="0" type="L"/>
            <concept code="ug" codeSystem="2.16.840.1.113883.6.8" displayName="microgram" level="0" type="L"/>
            <concept code="ug/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per 24 hour" level="0" type="L"/>
            <concept code="ug/(8.h)" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per 8 hour" level="0" type="L"/>
            <concept code="ug/(kg.d)" codeSystem="2.16.840.1.113883.6.8" displayName="microgram / kilogram * day" level="0" type="L"/>
            <concept code="ug/(kg.h)" codeSystem="2.16.840.1.113883.6.8" displayName="microgram / kilogram * hour" level="0" type="L"/>
            <concept code="ug/{{Specimen}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram / Specimen" level="0" type="L"/>
            <concept code="ug/{{TotalVolume}}" codeSystem="2.16.840.1.113883.6.8" displayName="MicroGramsPerTotalVolume" level="0" type="L"/>
            <concept code="ug/d" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per day" level="0" type="L"/>
            <concept code="ug/dL" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per deciliter" level="0" type="L"/>
            <concept code="ug/dL{{rbc}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram / deciliter rbc" level="0" type="L"/>
            <concept code="ug/g" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per gram" level="0" type="L"/>
            <concept code="ug/g{{Cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram / gram Cre" level="0" type="L"/>
            <concept code="ug/g{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per gram of creatinine" level="0" type="L"/>
            <concept code="ug/g{{DryWeight}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram / gram DryWeight" level="0" type="L"/>
            <concept code="ug/g{{Hgb}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram / gram Hgb" level="0" type="L"/>
            <concept code="ug/g{{Tissue}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram / gram Tissue" level="0" type="L"/>
            <concept code="ug/h" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per hour" level="0" type="L"/>
            <concept code="ug/kg" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per kilogram" level="0" type="L"/>
            <concept code="ug/kg/(8.h)" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per kilogram per 8 hour" level="0" type="L"/>
            <concept code="ug/kg/d" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per kilogram per day" level="0" type="L"/>
            <concept code="ug/kg/h" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per kilogram per hour" level="0" type="L"/>
            <concept code="ug/kg/min" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per kilogram per minute" level="0" type="L"/>
            <concept code="ug/L" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per liter" level="0" type="L"/>
            <concept code="ug/L/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per liter per 24 hour" level="0" type="L"/>
            <concept code="ug/L{{DDU}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram / liter DDU" level="0" type="L"/>
            <concept code="ug/m2" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per square meter" level="0" type="L"/>
            <concept code="ug/mg" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per milligram" level="0" type="L"/>
            <concept code="ug/mg{{Cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram / milligram Cre" level="0" type="L"/>
            <concept code="ug/mg{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per milligram of creatinine" level="0" type="L"/>
            <concept code="ug/min" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per minute" level="0" type="L"/>
            <concept code="ug/mL" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per milliliter" level="0" type="L"/>
            <concept code="ug/mL{{FEU}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram / milliliter FEU" level="0" type="L"/>
            <concept code="ug/mmol" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per millimole" level="0" type="L"/>
            <concept code="ug/ng" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per nanogram" level="0" type="L"/>
            <concept code="ug{{T4}}/dL" codeSystem="2.16.840.1.113883.6.8" displayName="microgram T4 / deciliter" level="0" type="L"/>
            <concept code="ukat" codeSystem="2.16.840.1.113883.6.8" displayName="microkatal" level="0" type="L"/>
            <concept code="uL" codeSystem="2.16.840.1.113883.6.8" displayName="microliter" level="0" type="L"/>
            <concept code="uL/(2.h)" codeSystem="2.16.840.1.113883.6.8" displayName="microliter per 2 hour" level="0" type="L"/>
            <concept code="uL/h" codeSystem="2.16.840.1.113883.6.8" displayName="microliter per hour" level="0" type="L"/>
            <concept code="um" codeSystem="2.16.840.1.113883.6.8" displayName="micrometer" level="0" type="L"/>
            <concept code="um/s" codeSystem="2.16.840.1.113883.6.8" displayName="micrometer per second" level="0" type="L"/>
            <concept code="umol" codeSystem="2.16.840.1.113883.6.8" displayName="micromole" level="0" type="L"/>
            <concept code="umol/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per 24 hour" level="0" type="L"/>
            <concept code="umol/d" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per day" level="0" type="L"/>
            <concept code="umol/dL" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per deciliter" level="0" type="L"/>
            <concept code="umol/g" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per gram" level="0" type="L"/>
            <concept code="umol/g{{Cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole / gram Cre" level="0" type="L"/>
            <concept code="umol/g{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per gram of creatinine" level="0" type="L"/>
            <concept code="umol/g{{Hb}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per gram of hemoglobin" level="0" type="L"/>
            <concept code="umol/g{{hemoglobin}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per gram of hemoglobin" level="0" type="L"/>
            <concept code="umol/g{{Hgb}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole / gram Hgb" level="0" type="L"/>
            <concept code="umol/h" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per hour" level="0" type="L"/>
            <concept code="umol/h/g" codeSystem="2.16.840.1.113883.6.8" displayName="micromole / hour / gram" level="0" type="L"/>
            <concept code="umol/h/L" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per hour per liter" level="0" type="L"/>
            <concept code="umol/h/mg{{protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per hour per milligram of protein" level="0" type="L"/>
            <concept code="umol/kg" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per kilogram" level="0" type="L"/>
            <concept code="umol/L" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per liter" level="0" type="L"/>
            <concept code="umol/L/h" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per liter per hour" level="0" type="L"/>
            <concept code="umol/L{{rbc}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per liter of red blood cells" level="0" type="L"/>
            <concept code="umol/m" codeSystem="2.16.840.1.113883.6.8" displayName="micromole / meter" level="0" type="L"/>
            <concept code="umol/mg" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per milligram" level="0" type="L"/>
            <concept code="umol/mg{{Cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole / milligram Cre" level="0" type="L"/>
            <concept code="umol/min" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per minute" level="0" type="L"/>
            <concept code="umol/min/g" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per minute per gram" level="0" type="L"/>
            <concept code="umol/min/g{{prot}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole / minute / gram prot" level="0" type="L"/>
            <concept code="umol/min/g{{protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per minute per gram of protein" level="0" type="L"/>
            <concept code="umol/min/L" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per minute per liter" level="0" type="L"/>
            <concept code="umol/mL" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per milliliter" level="0" type="L"/>
            <concept code="umol/mL/min" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per milliliter per minute" level="0" type="L"/>
            <concept code="umol/mmol" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per millimole" level="0" type="L"/>
            <concept code="umol/mol" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per mole" level="0" type="L"/>
            <concept code="umol/mol{{Cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole / mole Cre" level="0" type="L"/>
            <concept code="umol/mol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per mole of creatinine" level="0" type="L"/>
            <concept code="umol/mol{{Hb}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per mole of hemoglobin" level="0" type="L"/>
            <concept code="umol/umol" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per micromole" level="0" type="L"/>
            <concept code="uOhm" codeSystem="2.16.840.1.113883.6.8" displayName="microOhm" level="0" type="L"/>
            <concept code="us" codeSystem="2.16.840.1.113883.6.8" displayName="microsecond" level="0" type="L"/>
            <concept code="uU" codeSystem="2.16.840.1.113883.6.8" displayName="microUnit" level="0" type="L"/>
            <concept code="uU/g" codeSystem="2.16.840.1.113883.6.8" displayName="micro enzyme unit per gram" level="0" type="L"/>
            <concept code="uU/L" codeSystem="2.16.840.1.113883.6.8" displayName="micro enzyme unit per liter" level="0" type="L"/>
            <concept code="uU/mL" codeSystem="2.16.840.1.113883.6.8" displayName="micro enzyme unit per milliliter" level="0" type="L"/>
            <concept code="uV" codeSystem="2.16.840.1.113883.6.8" displayName="microvolt" level="0" type="L"/>
            <concept code="V" codeSystem="2.16.840.1.113883.6.8" displayName="volt" level="0" type="L"/>
            <concept code="wk" codeSystem="2.16.840.1.113883.6.8" displayName="week" level="0" type="L"/>
            <concept code="10.uN.s/(cm5.m2)" codeSystem="2.16.840.1.113883.6.8" displayName="10 micronewton second per centimeter to the fifth power per square meter" level="0" type="L"/>
            <concept code="10*4/uL" codeSystem="2.16.840.1.113883.6.8" displayName="10 thousand per microliter" level="0" type="L"/>
            <concept code="24.h" codeSystem="2.16.840.1.113883.6.8" displayName="24 hour" level="0" type="L"/>
            <concept code="A" codeSystem="2.16.840.1.113883.6.8" displayName="AmpÃ¨re" level="0" type="L"/>
            <concept code="{{ARU}}" codeSystem="2.16.840.1.113883.6.8" displayName="aspirin response unit" level="0" type="L"/>
            <concept code="atm" codeSystem="2.16.840.1.113883.6.8" displayName="standard atmosphere" level="0" type="L"/>
            <concept code="ag/{{cell}}" codeSystem="2.16.840.1.113883.6.8" displayName="attogram per cell" level="0" type="L"/>
            <concept code="Bq" codeSystem="2.16.840.1.113883.6.8" displayName="Becquerel" level="0" type="L"/>
            <concept code="{{binding_index}}" codeSystem="2.16.840.1.113883.6.8" displayName="binding index" level="0" type="L"/>
            <concept code="[bdsk'U]" codeSystem="2.16.840.1.113883.6.8" displayName="Bodansky unit" level="0" type="L"/>
            <concept code="{{CAG_repeats}}" codeSystem="2.16.840.1.113883.6.8" displayName="CAG trinucleotide repeats" level="0" type="L"/>
            <concept code="cal" codeSystem="2.16.840.1.113883.6.8" displayName="calorie" level="0" type="L"/>
            <concept code="cm[H2O]/s/m" codeSystem="2.16.840.1.113883.6.8" displayName="centimeter of water per second per meter" level="0" type="L"/>
            <concept code="{{delta_OD}}" codeSystem="2.16.840.1.113883.6.8" displayName="change in (delta) optical density" level="0" type="L"/>
            <concept code="{{copies}}" codeSystem="2.16.840.1.113883.6.8" displayName="copies" level="0" type="L"/>
            <concept code="{{count}}" codeSystem="2.16.840.1.113883.6.8" displayName="count" level="0" type="L"/>
            <concept code="{{CPM}}" codeSystem="2.16.840.1.113883.6.8" displayName="counts per minute" level="0" type="L"/>
            <concept code="{{CPM}}/10*3{{cell}}" codeSystem="2.16.840.1.113883.6.8" displayName="counts per minute per thousand cells" level="0" type="L"/>
            <concept code="daL/min" codeSystem="2.16.840.1.113883.6.8" displayName="dekaliter per minute" level="0" type="L"/>
            <concept code="daL/min/m2" codeSystem="2.16.840.1.113883.6.8" displayName="dekaliter per minute per square meter" level="0" type="L"/>
            <concept code="{{dilution}}" codeSystem="2.16.840.1.113883.6.8" displayName="dilution" level="0" type="L"/>
            <concept code="dyn.s/cm" codeSystem="2.16.840.1.113883.6.8" displayName="dyne second per centimeter" level="0" type="L"/>
            <concept code="dyn.s/(cm.m2)" codeSystem="2.16.840.1.113883.6.8" displayName="dyne second per centimeter per square meter" level="0" type="L"/>
            <concept code="{{Ehrlich'U}}/100.g" codeSystem="2.16.840.1.113883.6.8" displayName="Ehrlich unit per 100 gram" level="0" type="L"/>
            <concept code="{{EIA_index}}" codeSystem="2.16.840.1.113883.6.8" displayName="EIA index" level="0" type="L"/>
            <concept code="{{EIA_titer}}" codeSystem="2.16.840.1.113883.6.8" displayName="EIA titer" level="0" type="L"/>
            <concept code="{{EV}}" codeSystem="2.16.840.1.113883.6.8" displayName="EIA value" level="0" type="L"/>
            <concept code="U/10" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per 10" level="0" type="L"/>
            <concept code="U/10*10" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per 10 billion" level="0" type="L"/>
            <concept code="U/(10.g){{feces}}" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per 10 gram of feces" level="0" type="L"/>
            <concept code="U/g{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per gram of creatinine" level="0" type="L"/>
            <concept code="U/g{{protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per gram of protein" level="0" type="L"/>
            <concept code="U{{25Cel}}/L" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per liter at 25 deg Celsius" level="0" type="L"/>
            <concept code="U{{37Cel}}/L" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per liter at 37 deg Celsius" level="0" type="L"/>
            <concept code="U/10*12{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="enzyme unit per trillion red blood cells" level="0" type="L"/>
            <concept code="F" codeSystem="2.16.840.1.113883.6.8" displayName="Farad" level="0" type="L"/>
            <concept code="fmol/mg{{cytosol_protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="femtomole per milligram of cytosol protein" level="0" type="L"/>
            <concept code="fmol/mg{{protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="femtomole per milligram of protein" level="0" type="L"/>
            <concept code="{{FIU}}" codeSystem="2.16.840.1.113883.6.8" displayName="fluorescent intensity unit" level="0" type="L"/>
            <concept code="{{fraction}}" codeSystem="2.16.840.1.113883.6.8" displayName="fraction" level="0" type="L"/>
            <concept code="{{GAA_repeats}}" codeSystem="2.16.840.1.113883.6.8" displayName="GAA trinucleotide repeats" level="0" type="L"/>
            <concept code="{{genomes}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="genomes per milliliter" level="0" type="L"/>
            <concept code="{{Globules}}/[HPF]" codeSystem="2.16.840.1.113883.6.8" displayName="globules (drops)  per high power field" level="0" type="L"/>
            <concept code="g.m/{{beat}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram meter per heart beat" level="0" type="L"/>
            <concept code="g{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram of creatinine" level="0" type="L"/>
            <concept code="g{{Hb}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram of hemoglobin" level="0" type="L"/>
            <concept code="g{{total_nit}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram of total nitrogen" level="0" type="L"/>
            <concept code="g{{total_prot}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram of total protein" level="0" type="L"/>
            <concept code="g{{wet_tissue}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram of wet tissue" level="0" type="L"/>
            <concept code="g/kg/(8.h)" codeSystem="2.16.840.1.113883.6.8" displayName="gram per  kilogram per 8 hour" level="0" type="L"/>
            <concept code="g/(8.h){{shift}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram per 8 hour shift" level="0" type="L"/>
            <concept code="g/cm3" codeSystem="2.16.840.1.113883.6.8" displayName="gram per cubic centimeter" level="0" type="L"/>
            <concept code="g/g{{globulin}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram per gram of globulin" level="0" type="L"/>
            <concept code="g/kg/(8.h){{shift}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram per kilogram per 8 hour shift" level="0" type="L"/>
            <concept code="g/kg/h" codeSystem="2.16.840.1.113883.6.8" displayName="gram per kilogram per hour" level="0" type="L"/>
            <concept code="g/kg/min" codeSystem="2.16.840.1.113883.6.8" displayName="gram per kilogram per minute" level="0" type="L"/>
            <concept code="g/mol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram per mole of creatinine" level="0" type="L"/>
            <concept code="g/{{specimen}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram per specimen" level="0" type="L"/>
            <concept code="g/{{total_output}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram per total output" level="0" type="L"/>
            <concept code="g/{{total_weight}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram per total weight" level="0" type="L"/>
            <concept code="Gy" codeSystem="2.16.840.1.113883.6.8" displayName="Gray" level="0" type="L"/>
            <concept code="{{beats}}/min" codeSystem="2.16.840.1.113883.6.8" displayName="heart beats per minute" level="0" type="L"/>
            <concept code="H" codeSystem="2.16.840.1.113883.6.8" displayName="Henry" level="0" type="L"/>
            <concept code="[HPF]" codeSystem="2.16.840.1.113883.6.8" displayName="high power field" level="0" type="L"/>
            <concept code="[GPL'U]/mL" codeSystem="2.16.840.1.113883.6.8" displayName="IgG anticardiolipin unit per milliliter**" level="0" type="L"/>
            <concept code="{{GPS'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="IgG antiphosphatidylserine unit" level="0" type="L"/>
            <concept code="[MPL'U]/mL" codeSystem="2.16.840.1.113883.6.8" displayName="IgM anticardiolipin unit per milliliter**" level="0" type="L"/>
            <concept code="{{ISR}}" codeSystem="2.16.840.1.113883.6.8" displayName="immune status ratio" level="0" type="L"/>
            <concept code="{{IFA_index}}" codeSystem="2.16.840.1.113883.6.8" displayName="immunofluorescence assay index" level="0" type="L"/>
            <concept code="{{IFA_titer}}" codeSystem="2.16.840.1.113883.6.8" displayName="Immunofluorescence assay titer" level="0" type="L"/>
            <concept code="[in_i'H2O]" codeSystem="2.16.840.1.113883.6.8" displayName="inch (international) of water" level="0" type="L"/>
            <concept code="{{index_val}}" codeSystem="2.16.840.1.113883.6.8" displayName="index value" level="0" type="L"/>
            <concept code="{{HA_titer}}" codeSystem="2.16.840.1.113883.6.8" displayName="influenza hemagglutination titer" level="0" type="L"/>
            <concept code="[IU]" codeSystem="2.16.840.1.113883.6.8" displayName="international unit" level="0" type="L"/>
            <concept code="[IU]/L{{37Cel}}" codeSystem="2.16.840.1.113883.6.8" displayName="international unit per liter at 37 degrees Celsius" level="0" type="L"/>
            <concept code="[IU]/mg{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="international unit per milligram of creatinine" level="0" type="L"/>
            <concept code="kat" codeSystem="2.16.840.1.113883.6.8" displayName="katal" level="0" type="L"/>
            <concept code="kU" codeSystem="2.16.840.1.113883.6.8" displayName="kilo enzyme unit" level="0" type="L"/>
            <concept code="kU/L{{class}}" codeSystem="2.16.840.1.113883.6.8" displayName="kilo enzyme unit per liter class" level="0" type="L"/>
            <concept code="kcal/d" codeSystem="2.16.840.1.113883.6.8" displayName="kilocalorie per day" level="0" type="L"/>
            <concept code="kcal/kg/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="kilocalorie per kilogram per 24 hour" level="0" type="L"/>
            <concept code="kcal/[oz_av]" codeSystem="2.16.840.1.113883.6.8" displayName="kilocalorie per ounce (US &amp; British)" level="0" type="L"/>
            <concept code="[ka'U]" codeSystem="2.16.840.1.113883.6.8" displayName="King Armstrong unit" level="0" type="L"/>
            <concept code="L/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="liter per 24 hour" level="0" type="L"/>
            <concept code="L/s/s2" codeSystem="2.16.840.1.113883.6.8" displayName="liter per second per square second" level="0" type="L"/>
            <concept code="{{Log_copies}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="log (base 10) copies per milliliter" level="0" type="L"/>
            <concept code="{{Log_IU}}" codeSystem="2.16.840.1.113883.6.8" displayName="log (base 10) international unit" level="0" type="L"/>
            <concept code="{{Log_IU}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="log (base 10) international unit per milliliter" level="0" type="L"/>
            <concept code="{{Log}}" codeSystem="2.16.840.1.113883.6.8" displayName="log base 10" level="0" type="L"/>
            <concept code="[LPF]" codeSystem="2.16.840.1.113883.6.8" displayName="low power field" level="0" type="L"/>
            <concept code="lm" codeSystem="2.16.840.1.113883.6.8" displayName="lumen" level="0" type="L"/>
            <concept code="lm.m2" codeSystem="2.16.840.1.113883.6.8" displayName="lumen square meter" level="0" type="L"/>
            <concept code="{{Lyme_index_value}}" codeSystem="2.16.840.1.113883.6.8" displayName="Lyme index value" level="0" type="L"/>
            <concept code="[mclg'U]" codeSystem="2.16.840.1.113883.6.8" displayName="Mac Lagan unit" level="0" type="L"/>
            <concept code="Ms" codeSystem="2.16.840.1.113883.6.8" displayName="megasecond" level="0" type="L"/>
            <concept code="ug/g{{feces}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram  per gram of feces" level="0" type="L"/>
            <concept code="ug{{FEU}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="microgram fibrinogen equivalent unit per milliliter" level="0" type="L"/>
            <concept code="ug/(100.g)" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per 100 gram" level="0" type="L"/>
            <concept code="ug/m3" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per cubic meter" level="0" type="L"/>
            <concept code="ug/dL{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per deciliter of red blood cells" level="0" type="L"/>
            <concept code="ug/g{{dry_tissue}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per gram of dry tissue" level="0" type="L"/>
            <concept code="ug/g{{dry_wt}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per gram of dry weight" level="0" type="L"/>
            <concept code="ug/g{{hair}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per gram of hair" level="0" type="L"/>
            <concept code="ug/g{{Hb}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per gram of hemoglobin" level="0" type="L"/>
            <concept code="ug/g{{tissue}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per gram of tissue" level="0" type="L"/>
            <concept code="ug/L{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per liter of red blood cells" level="0" type="L"/>
            <concept code="ug/mL{{class}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per milliliter class" level="0" type="L"/>
            <concept code="ug/mL{{eqv}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per milliliter equivalent" level="0" type="L"/>
            <concept code="ug/mmol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per millimole of creatinine" level="0" type="L"/>
            <concept code="ug/{{specimen}}" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per specimen" level="0" type="L"/>
            <concept code="ug/[sft_i]" codeSystem="2.16.840.1.113883.6.8" displayName="microgram per square foot (international)" level="0" type="L"/>
            <concept code="umol{{BCE}}/mol" codeSystem="2.16.840.1.113883.6.8" displayName="micromole bone collagen equivalent per mole" level="0" type="L"/>
            <concept code="umol/(2.h)" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per 2 hour" level="0" type="L"/>
            <concept code="umol/(8.h)" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per 8 hour" level="0" type="L"/>
            <concept code="umol/dL{{GF}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per deciliter of glomerular filtrate" level="0" type="L"/>
            <concept code="umol/kg{{feces}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per kilogram of feces" level="0" type="L"/>
            <concept code="umol/L{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per liter of red blood cells" level="0" type="L"/>
            <concept code="umol/umol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per micromole of creatinine" level="0" type="L"/>
            <concept code="umol/mg{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per milligram of creatinine" level="0" type="L"/>
            <concept code="umol/mmol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per millimole of creatinine" level="0" type="L"/>
            <concept code="umol/min/g{{mucosa}}" codeSystem="2.16.840.1.113883.6.8" displayName="micromole per minute per gram of mucosa" level="0" type="L"/>
            <concept code="mU/mmol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="milli  enzyme unit per millimole of creatinine" level="0" type="L"/>
            <concept code="mU/g{{Hb}}" codeSystem="2.16.840.1.113883.6.8" displayName="milli enzyme unit per gram of hemoglobin" level="0" type="L"/>
            <concept code="mU/g{{protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="milli enzyme unit per gram of protein" level="0" type="L"/>
            <concept code="mU/mg{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="milli enzyme unit per milligram of creatinine" level="0" type="L"/>
            <concept code="mbar/L/s" codeSystem="2.16.840.1.113883.6.8" displayName="millibar per liter per second" level="0" type="L"/>
            <concept code="meq/g{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per gram of creatinine" level="0" type="L"/>
            <concept code="meq/{{specimen}}" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per specimen" level="0" type="L"/>
            <concept code="meq/{{total_volume}}" codeSystem="2.16.840.1.113883.6.8" displayName="milliequivalent per total volume" level="0" type="L"/>
            <concept code="mg{{FEU}}/L" codeSystem="2.16.840.1.113883.6.8" displayName="milligram fibrinogen equivalent unit per liter" level="0" type="L"/>
            <concept code="mg/(6.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per 6 hour" level="0" type="L"/>
            <concept code="mg/{{collection}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per collection" level="0" type="L"/>
            <concept code="mg/d/{{1.73_m2}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per day per 1.73 square meter" level="0" type="L"/>
            <concept code="mg/dL{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per deciliter of red blood cells" level="0" type="L"/>
            <concept code="mg/g{{dry_tissue}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per gram of dry tissue" level="0" type="L"/>
            <concept code="mg/g{{feces}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per gram of feces" level="0" type="L"/>
            <concept code="mg/g{{tissue}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per gram of tissue" level="0" type="L"/>
            <concept code="mg/g{{wet_tissue}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per gram of wet tissue" level="0" type="L"/>
            <concept code="mg/kg/(8.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per kilogram per 8 hour" level="0" type="L"/>
            <concept code="mg/kg/h" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per kilogram per hour" level="0" type="L"/>
            <concept code="mg/L{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per liter of red blood cells" level="0" type="L"/>
            <concept code="mg/mg{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per milligram of creatinine" level="0" type="L"/>
            <concept code="mg/{{specimen}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per specimen" level="0" type="L"/>
            <concept code="mg/{{total_output}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per total output" level="0" type="L"/>
            <concept code="mg/{{total_volume}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram per total volume" level="0" type="L"/>
            <concept code="mL{{fetal_RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter of fetal red blood cells" level="0" type="L"/>
            <concept code="mL/(5.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per 5 hour" level="0" type="L"/>
            <concept code="mL/(6.h)" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per 6 hour" level="0" type="L"/>
            <concept code="mL/{{beat}}" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per heart beat" level="0" type="L"/>
            <concept code="mL/{{beat}}/m2" codeSystem="2.16.840.1.113883.6.8" displayName="milliliter per heart beat per  square meter" level="0" type="L"/>
            <concept code="mmol/(5.h)" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per 5 hour" level="0" type="L"/>
            <concept code="mmol/{{ejaculate}}" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per ejaculate" level="0" type="L"/>
            <concept code="mmol/kg/(8.h)" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per kilogram per 8 hour" level="0" type="L"/>
            <concept code="mmol/L{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per liter of red blood cells" level="0" type="L"/>
            <concept code="mmol/mmol{{urea}}" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per millimole of urea" level="0" type="L"/>
            <concept code="mmol/mmol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per millmole of creatinine" level="0" type="L"/>
            <concept code="mmol/{{specimen}}" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per specimen" level="0" type="L"/>
            <concept code="mmol/{{total_vol}}" codeSystem="2.16.840.1.113883.6.8" displayName="millimole per total volume" level="0" type="L"/>
            <concept code="10*6.[CFU]/L" codeSystem="2.16.840.1.113883.6.8" displayName="million colony forming unit per liter" level="0" type="L"/>
            <concept code="10*6.[IU]" codeSystem="2.16.840.1.113883.6.8" displayName="million international unit" level="0" type="L"/>
            <concept code="10*6/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="million per 24 hour" level="0" type="L"/>
            <concept code="mPa.s" codeSystem="2.16.840.1.113883.6.8" displayName="millipascal second" level="0" type="L"/>
            <concept code="{{minidrop}}/min" codeSystem="2.16.840.1.113883.6.8" displayName="minidrop per minute" level="0" type="L"/>
            <concept code="{{minidrop}}/s" codeSystem="2.16.840.1.113883.6.8" displayName="minidrop per second" level="0" type="L"/>
            <concept code="{{molecule}}/{{platelet}}" codeSystem="2.16.840.1.113883.6.8" displayName="molecule per platelet" level="0" type="L"/>
            <concept code="{{mm/dd/yyyy}}" codeSystem="2.16.840.1.113883.6.8" displayName="month-day-year" level="0" type="L"/>
            <concept code="{{mutation}}" codeSystem="2.16.840.1.113883.6.8" displayName="mutation" level="0" type="L"/>
            <concept code="nU/mL" codeSystem="2.16.840.1.113883.6.8" displayName="nanoenzyme unit per milliliter" level="0" type="L"/>
            <concept code="nU/{{RBC}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanoenzyme unit per red blood cell" level="0" type="L"/>
            <concept code="ng{{FEU}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram fibrinogen equivalent unit per milliliter" level="0" type="L"/>
            <concept code="ng/U" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per enzyme unit" level="0" type="L"/>
            <concept code="ng/mg{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per milligram of creatinine" level="0" type="L"/>
            <concept code="ng/mg{{protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per milligram of protein" level="0" type="L"/>
            <concept code="ng/mL{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per milliliter of red blood cells" level="0" type="L"/>
            <concept code="ng/10*6{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanogram per million red blood cells" level="0" type="L"/>
            <concept code="nmol{{BCE}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole bone collagen equivalent" level="0" type="L"/>
            <concept code="nmol{{BCE}}/L" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole bone collagen equivalent per liter" level="0" type="L"/>
            <concept code="nmol{{BCE}}/mmol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole bone collagen equivalent per millimole of creatinine" level="0" type="L"/>
            <concept code="nmol{{1/2cys}}/mg{{protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole of 1/2 cystine per milligram of protein" level="0" type="L"/>
            <concept code="nmol{{ATP}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole of ATP" level="0" type="L"/>
            <concept code="nmol/dL{{GF}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per deciliter of glomerular filtrate" level="0" type="L"/>
            <concept code="nmol/mg{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per milligram of creatinine" level="0" type="L"/>
            <concept code="nmol/mg{{protein}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per milligram of protein" level="0" type="L"/>
            <concept code="nmol/mg{{protein}}/h" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per milligram of protein per hour" level="0" type="L"/>
            <concept code="nmol/min" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per minute" level="0" type="L"/>
            <concept code="nmol/min/mg{{Hb}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per minute per milligram of hemoglobin" level="0" type="L"/>
            <concept code="nmol/min/10*6{{cells}}" codeSystem="2.16.840.1.113883.6.8" displayName="nanomole per minute per million cells" level="0" type="L"/>
            <concept code="{{#}}/[HPF]" codeSystem="2.16.840.1.113883.6.8" displayName="number per high power field" level="0" type="L"/>
            <concept code="{{#}}/L" codeSystem="2.16.840.1.113883.6.8" displayName="number per liter" level="0" type="L"/>
            <concept code="{{#}}/[LPF]" codeSystem="2.16.840.1.113883.6.8" displayName="number per low power field" level="0" type="L"/>
            <concept code="{{#}}/uL" codeSystem="2.16.840.1.113883.6.8" displayName="number per microliter" level="0" type="L"/>
            <concept code="{{#}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="number per milliliter" level="0" type="L"/>
            <concept code="{{#}}/min" codeSystem="2.16.840.1.113883.6.8" displayName="number per minute" level="0" type="L"/>
            <concept code="Ohm.m" codeSystem="2.16.840.1.113883.6.8" displayName="Ohm meter" level="0" type="L"/>
            <concept code="osm" codeSystem="2.16.840.1.113883.6.8" displayName="osmole" level="0" type="L"/>
            <concept code="{{Pan_Bio'U}}" codeSystem="2.16.840.1.113883.6.8" displayName="panbio unit" level="0" type="L"/>
            <concept code="/10*4{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="per 10 thousand red blood cells" level="0" type="L"/>
            <concept code="/m3" codeSystem="2.16.840.1.113883.6.8" displayName="per cubic meter" level="0" type="L"/>
            <concept code="/{{entity}}" codeSystem="2.16.840.1.113883.6.8" displayName="per entity" level="0" type="L"/>
            <concept code="/g{{Hb}}" codeSystem="2.16.840.1.113883.6.8" displayName="per gram of hemoglobin" level="0" type="L"/>
            <concept code="/g{{tot_nit}}" codeSystem="2.16.840.1.113883.6.8" displayName="per gram of total nitrogen" level="0" type="L"/>
            <concept code="/g{{tot_prot}}" codeSystem="2.16.840.1.113883.6.8" displayName="per gram of total protein" level="0" type="L"/>
            <concept code="/g{{wet_tis}}" codeSystem="2.16.840.1.113883.6.8" displayName="per gram of wet tissue" level="0" type="L"/>
            <concept code="/[IU]" codeSystem="2.16.840.1.113883.6.8" displayName="per international unit" level="0" type="L"/>
            <concept code="/kg{{body_wt}}" codeSystem="2.16.840.1.113883.6.8" displayName="per kilogram of body weight" level="0" type="L"/>
            <concept code="/mm" codeSystem="2.16.840.1.113883.6.8" displayName="per millimeter" level="0" type="L"/>
            <concept code="/mmol{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="per millimole of creatinine" level="0" type="L"/>
            <concept code="/{{OIF}}" codeSystem="2.16.840.1.113883.6.8" displayName="per oil immersion field" level="0" type="L"/>
            <concept code="/10*3" codeSystem="2.16.840.1.113883.6.8" displayName="per thousand" level="0" type="L"/>
            <concept code="/10*3.{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="per thousand red blood cells" level="0" type="L"/>
            <concept code="/10*12{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="per trillion red blood cells" level="0" type="L"/>
            <concept code="%{{loss_AChR}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent  loss of acetylcholine receptor" level="0" type="L"/>
            <concept code="%{{penetration}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent  penetration" level="0" type="L"/>
            <concept code="%{{abnormal}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent abnormal" level="0" type="L"/>
            <concept code="%{{activity}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent activity" level="0" type="L"/>
            <concept code="%{{aggregation}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent aggregation" level="0" type="L"/>
            <concept code="%{{at_60_min}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent at 60 minute" level="0" type="L"/>
            <concept code="%{{basal_activity}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent basal activity" level="0" type="L"/>
            <concept code="%{{binding}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent binding" level="0" type="L"/>
            <concept code="%{{blockade}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent blockade" level="0" type="L"/>
            <concept code="%{{blocked}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent blocked" level="0" type="L"/>
            <concept code="%{{bound}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent bound" level="0" type="L"/>
            <concept code="%{{breakdown}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent breakdown" level="0" type="L"/>
            <concept code="%{{deficient}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent deficient" level="0" type="L"/>
            <concept code="%{{dose}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent dose" level="0" type="L"/>
            <concept code="%{{excretion}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent excretion" level="0" type="L"/>
            <concept code="%{{Hb}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent hemoglobin" level="0" type="L"/>
            <concept code="%{{hemolysis}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent hemolysis" level="0" type="L"/>
            <concept code="%{{index}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent index" level="0" type="L"/>
            <concept code="%{{inhibition}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent inhibition" level="0" type="L"/>
            <concept code="%{{loss}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent loss" level="0" type="L"/>
            <concept code="%{{lysis}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent lysis" level="0" type="L"/>
            <concept code="%{{normal}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent normal" level="0" type="L"/>
            <concept code="%{{normal_pooled_plasma}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent normal pooled plasma" level="0" type="L"/>
            <concept code="%{{bacteria}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent of bacteria" level="0" type="L"/>
            <concept code="%{{baseline}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent of baseline" level="0" type="L"/>
            <concept code="%{{cells}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent of cells" level="0" type="L"/>
            <concept code="%{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent of red blood cells" level="0" type="L"/>
            <concept code="%{{WBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent of white blood cells" level="0" type="L"/>
            <concept code="%{{positive}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent positive" level="0" type="L"/>
            <concept code="%{{reactive}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent reactive" level="0" type="L"/>
            <concept code="%{{recovery}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent recovery" level="0" type="L"/>
            <concept code="%{{reference}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent reference" level="0" type="L"/>
            <concept code="%{{residual}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent residual" level="0" type="L"/>
            <concept code="%{{saturation}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent saturation" level="0" type="L"/>
            <concept code="%{{total}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent total" level="0" type="L"/>
            <concept code="%{{uptake}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent uptake" level="0" type="L"/>
            <concept code="%{{viable}}" codeSystem="2.16.840.1.113883.6.8" displayName="percent viable" level="0" type="L"/>
            <concept code="{{percentile}}" codeSystem="2.16.840.1.113883.6.8" displayName="percentile" level="0" type="L"/>
            <concept code="{{phenotype}}" codeSystem="2.16.840.1.113883.6.8" displayName="phenotype" level="0" type="L"/>
            <concept code="pA" codeSystem="2.16.840.1.113883.6.8" displayName="picoampere" level="0" type="L"/>
            <concept code="pg/{{cell}}" codeSystem="2.16.840.1.113883.6.8" displayName="picogram per cell" level="0" type="L"/>
            <concept code="pg/mg{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="picogram per milligram of creatinine" level="0" type="L"/>
            <concept code="pg/{{RBC}}" codeSystem="2.16.840.1.113883.6.8" displayName="picogram per red blood cell" level="0" type="L"/>
            <concept code="pmol/(24.h)" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per 24 hour" level="0" type="L"/>
            <concept code="pmol/{{RBC}}" codeSystem="2.16.840.1.113883.6.8" displayName="picomole per red blood cell" level="0" type="L"/>
            <concept code="[pt_us]" codeSystem="2.16.840.1.113883.6.8" displayName="pint" level="0" type="L"/>
            <concept code="%{{relative}}" codeSystem="2.16.840.1.113883.6.8" displayName="relative percent" level="0" type="L"/>
            <concept code="{{relative_saturation}}" codeSystem="2.16.840.1.113883.6.8" displayName="relative saturation" level="0" type="L"/>
            <concept code="{{Rubella_virus}}" codeSystem="2.16.840.1.113883.6.8" displayName="rubella virus" level="0" type="L"/>
            <concept code="{{saturation}}" codeSystem="2.16.840.1.113883.6.8" displayName="saturation" level="0" type="L"/>
            <concept code="s/{{control}}" codeSystem="2.16.840.1.113883.6.8" displayName="second per control" level="0" type="L"/>
            <concept code="S" codeSystem="2.16.840.1.113883.6.8" displayName="Siemens" level="0" type="L"/>
            <concept code="Sv" codeSystem="2.16.840.1.113883.6.8" displayName="Sievert" level="0" type="L"/>
            <concept code="{{s_co_ratio}}" codeSystem="2.16.840.1.113883.6.8" displayName="signal to cutoff ratio" level="0" type="L"/>
            <concept code="{{STDV}}" codeSystem="2.16.840.1.113883.6.8" displayName="standard deviation" level="0" type="L"/>
            <concept code="T" codeSystem="2.16.840.1.113883.6.8" displayName="Tesla" level="0" type="L"/>
            <concept code="10*3{{copies}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="thousand copies per milliliter" level="0" type="L"/>
            <concept code="10*3{{RBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="thousand red blood cells" level="0" type="L"/>
            <concept code="{{TSI_index}}" codeSystem="2.16.840.1.113883.6.8" displayName="thyroid-stimulating immunoglobulin index" level="0" type="L"/>
            <concept code="Wb" codeSystem="2.16.840.1.113883.6.8" displayName="Weber" level="0" type="L"/>
            <concept code="{{WBCs}}" codeSystem="2.16.840.1.113883.6.8" displayName="white blood cells" level="0" type="L"/>
            <concept code="1" codeSystem="2.16.840.1.113883.6.8" displayName="1*" level="0" type="L"/>
            <concept code="'" codeSystem="2.16.840.1.113883.6.8" displayName="minute" level="0" type="L"/>
            <concept code="''" codeSystem="2.16.840.1.113883.6.8" displayName="second" level="0" type="L"/>
            <concept code="%[slope]" codeSystem="2.16.840.1.113883.6.8" displayName="percent of slope" level="0" type="L"/>
            <concept code="%{{Bound}}" codeSystem="2.16.840.1.113883.6.8" displayName="PercentBound" level="0" type="L"/>
            <concept code="/100{{Spermatozoa}}" codeSystem="2.16.840.1.113883.6.8" displayName="Per100Spermatozoa" level="0" type="L"/>
            <concept code="/g{{HGB}}" codeSystem="2.16.840.1.113883.6.8" displayName="PerGramHemoglobin" level="0" type="L"/>
            <concept code="[acr_br]" codeSystem="2.16.840.1.113883.6.8" displayName="acre" level="0" type="L"/>
            <concept code="[acr_us]" codeSystem="2.16.840.1.113883.6.8" displayName="acre" level="0" type="L"/>
            <concept code="[Amb'a'1'U]" codeSystem="2.16.840.1.113883.6.8" displayName="Amb a 1 units" level="0" type="L"/>
            <concept code="[bbl_us]" codeSystem="2.16.840.1.113883.6.8" displayName="barrel" level="0" type="L"/>
            <concept code="[bf_i]" codeSystem="2.16.840.1.113883.6.8" displayName="board foot" level="0" type="L"/>
            <concept code="[Btu]" codeSystem="2.16.840.1.113883.6.8" displayName="British thermal unit" level="0" type="L"/>
            <concept code="[Btu_39]" codeSystem="2.16.840.1.113883.6.8" displayName="British thermal unit at 39 Â°F" level="0" type="L"/>
            <concept code="[Btu_59]" codeSystem="2.16.840.1.113883.6.8" displayName="British thermal unit at 59 Â°F" level="0" type="L"/>
            <concept code="[Btu_60]" codeSystem="2.16.840.1.113883.6.8" displayName="British thermal unit at 60 Â°F" level="0" type="L"/>
            <concept code="[Btu_IT]" codeSystem="2.16.840.1.113883.6.8" displayName="international table British thermal unit" level="0" type="L"/>
            <concept code="[Btu_m]" codeSystem="2.16.840.1.113883.6.8" displayName="mean British thermal unit" level="0" type="L"/>
            <concept code="[Btu_th]" codeSystem="2.16.840.1.113883.6.8" displayName="thermochemical British thermal unit" level="0" type="L"/>
            <concept code="[bu_br]" codeSystem="2.16.840.1.113883.6.8" displayName="bushel" level="0" type="L"/>
            <concept code="[bu_us]" codeSystem="2.16.840.1.113883.6.8" displayName="bushel" level="0" type="L"/>
            <concept code="[c]" codeSystem="2.16.840.1.113883.6.8" displayName="velocity of light" level="0" type="L"/>
            <concept code="[Cal]" codeSystem="2.16.840.1.113883.6.8" displayName="nutrition label Calories" level="0" type="L"/>
            <concept code="[car_Au]" codeSystem="2.16.840.1.113883.6.8" displayName="carat of gold alloys" level="0" type="L"/>
            <concept code="[car_m]" codeSystem="2.16.840.1.113883.6.8" displayName="metric carat" level="0" type="L"/>
            <concept code="[CCID_50]" codeSystem="2.16.840.1.113883.6.8" displayName="CELL CULTURE INFECTIOUS DOSE 50%" level="0" type="L"/>
            <concept code="[cft_i]" codeSystem="2.16.840.1.113883.6.8" displayName="cubic foot" level="0" type="L"/>
            <concept code="[ch_br]" codeSystem="2.16.840.1.113883.6.8" displayName="Gunter's chain" level="0" type="L"/>
            <concept code="[ch_us]" codeSystem="2.16.840.1.113883.6.8" displayName="Gunter's chain Surveyor's chain" level="0" type="L"/>
            <concept code="[cicero]" codeSystem="2.16.840.1.113883.6.8" displayName="cicero Didot's pica" level="0" type="L"/>
            <concept code="[cml_i]" codeSystem="2.16.840.1.113883.6.8" displayName="circular mil" level="0" type="L"/>
            <concept code="[cr_i]" codeSystem="2.16.840.1.113883.6.8" displayName="cord" level="0" type="L"/>
            <concept code="[crd_us]" codeSystem="2.16.840.1.113883.6.8" displayName="cord" level="0" type="L"/>
            <concept code="[cyd_i]" codeSystem="2.16.840.1.113883.6.8" displayName="cubic yard" level="0" type="L"/>
            <concept code="[D'ag'U]" codeSystem="2.16.840.1.113883.6.8" displayName="D-ANTIGEN UNITS" level="0" type="L"/>
            <concept code="[didot]" codeSystem="2.16.840.1.113883.6.8" displayName="didot Didot's point" level="0" type="L"/>
            <concept code="[diop]" codeSystem="2.16.840.1.113883.6.8" displayName="diopter" level="0" type="L"/>
            <concept code="[dpt_us]" codeSystem="2.16.840.1.113883.6.8" displayName="dry pint" level="0" type="L"/>
            <concept code="[dqt_us]" codeSystem="2.16.840.1.113883.6.8" displayName="dry quart" level="0" type="L"/>
            <concept code="[dr_ap]" codeSystem="2.16.840.1.113883.6.8" displayName="dram drachm" level="0" type="L"/>
            <concept code="[dye'U]" codeSystem="2.16.840.1.113883.6.8" displayName="Dye unit" level="0" type="L"/>
            <concept code="[e]" codeSystem="2.16.840.1.113883.6.8" displayName="elementary charge" level="0" type="L"/>
            <concept code="[eps_0]" codeSystem="2.16.840.1.113883.6.8" displayName="permittivity of vacuum" level="0" type="L"/>
            <concept code="[fdr_br]" codeSystem="2.16.840.1.113883.6.8" displayName="fluid dram" level="0" type="L"/>
            <concept code="[FFU]" codeSystem="2.16.840.1.113883.6.8" displayName="FOCUS-FORMING UNITS" level="0" type="L"/>
            <concept code="[ft_br]" codeSystem="2.16.840.1.113883.6.8" displayName="foot" level="0" type="L"/>
            <concept code="[ft_us]" codeSystem="2.16.840.1.113883.6.8" displayName="foot" level="0" type="L"/>
            <concept code="[fth_br]" codeSystem="2.16.840.1.113883.6.8" displayName="fathom" level="0" type="L"/>
            <concept code="[fth_us]" codeSystem="2.16.840.1.113883.6.8" displayName="fathom" level="0" type="L"/>
            <concept code="[fur_us]" codeSystem="2.16.840.1.113883.6.8" displayName="furlong" level="0" type="L"/>
            <concept code="[G]" codeSystem="2.16.840.1.113883.6.8" displayName="Newtonian constant of gravitation" level="0" type="L"/>
            <concept code="[gal_wi]" codeSystem="2.16.840.1.113883.6.8" displayName="historical winchester gallon" level="0" type="L"/>
            <concept code="[gil_br]" codeSystem="2.16.840.1.113883.6.8" displayName="gill" level="0" type="L"/>
            <concept code="[gil_us]" codeSystem="2.16.840.1.113883.6.8" displayName="gill" level="0" type="L"/>
            <concept code="[h]" codeSystem="2.16.840.1.113883.6.8" displayName="Planck constant" level="0" type="L"/>
            <concept code="[hd_i]" codeSystem="2.16.840.1.113883.6.8" displayName="hand" level="0" type="L"/>
            <concept code="[hnsf'U]" codeSystem="2.16.840.1.113883.6.8" displayName="Hounsfield unit" level="0" type="L"/>
            <concept code="[HP]" codeSystem="2.16.840.1.113883.6.8" displayName="horsepower" level="0" type="L"/>
            <concept code="[hp_C]" codeSystem="2.16.840.1.113883.6.8" displayName="HOMEOPATHIC POTENCY OF CENTESIMAL SERIES" level="0" type="L"/>
            <concept code="[hp_M]" codeSystem="2.16.840.1.113883.6.8" displayName="HOMEOPATHIC POTENCY OF MILLESIMAL SERIES" level="0" type="L"/>
            <concept code="[hp_Q]" codeSystem="2.16.840.1.113883.6.8" displayName="HOMEOPATHIC POTENCY OF QUINTAMILLESIMAL SERIES" level="0" type="L"/>
            <concept code="[hp_X]" codeSystem="2.16.840.1.113883.6.8" displayName="HOMEOPATHIC POTENCY OF DECIMAL SERIES" level="0" type="L"/>
            <concept code="[in_br]" codeSystem="2.16.840.1.113883.6.8" displayName="inch" level="0" type="L"/>
            <concept code="[in_i'Hg]" codeSystem="2.16.840.1.113883.6.8" displayName="inch of mercury column" level="0" type="L"/>
            <concept code="[in_us]" codeSystem="2.16.840.1.113883.6.8" displayName="inch" level="0" type="L"/>
            <concept code="[iU]/dL" codeSystem="2.16.840.1.113883.6.8" displayName="InternationalUnitsPerDeciLiter" level="0" type="L"/>
            <concept code="[iU]/g" codeSystem="2.16.840.1.113883.6.8" displayName="InternationalUnitsPerGram" level="0" type="L"/>
            <concept code="[iU]/kg" codeSystem="2.16.840.1.113883.6.8" displayName="InternationalUnitsPerKilogram" level="0" type="L"/>
            <concept code="[iU]/L" codeSystem="2.16.840.1.113883.6.8" displayName="InternationalUnitsPerLiter" level="0" type="L"/>
            <concept code="[iU]/mL" codeSystem="2.16.840.1.113883.6.8" displayName="InternationalUnitsPerMilliLiter" level="0" type="L"/>
            <concept code="[k]" codeSystem="2.16.840.1.113883.6.8" displayName="Boltzmann constant" level="0" type="L"/>
            <concept code="[kn_br]" codeSystem="2.16.840.1.113883.6.8" displayName="knot" level="0" type="L"/>
            <concept code="[kn_i]" codeSystem="2.16.840.1.113883.6.8" displayName="knot" level="0" type="L"/>
            <concept code="[knk'U]" codeSystem="2.16.840.1.113883.6.8" displayName="Kunkel unit" level="0" type="L"/>
            <concept code="[lb_ap]" codeSystem="2.16.840.1.113883.6.8" displayName="pound" level="0" type="L"/>
            <concept code="[lb_tr]" codeSystem="2.16.840.1.113883.6.8" displayName="pound" level="0" type="L"/>
            <concept code="[lbf_av]" codeSystem="2.16.840.1.113883.6.8" displayName="pound force" level="0" type="L"/>
            <concept code="[lcwt_av]" codeSystem="2.16.840.1.113883.6.8" displayName="long hunderdweight British hundredweight" level="0" type="L"/>
            <concept code="[Lf]" codeSystem="2.16.840.1.113883.6.8" displayName="LIMIT OF FLOCCULATION" level="0" type="L"/>
            <concept code="[ligne]" codeSystem="2.16.840.1.113883.6.8" displayName="ligne French line" level="0" type="L"/>
            <concept code="[lk_br]" codeSystem="2.16.840.1.113883.6.8" displayName="link for Gunter's chain" level="0" type="L"/>
            <concept code="[lk_us]" codeSystem="2.16.840.1.113883.6.8" displayName="link for Gunter's chain" level="0" type="L"/>
            <concept code="[lne]" codeSystem="2.16.840.1.113883.6.8" displayName="line" level="0" type="L"/>
            <concept code="[lton_av]" codeSystem="2.16.840.1.113883.6.8" displayName="long ton British ton" level="0" type="L"/>
            <concept code="[ly]" codeSystem="2.16.840.1.113883.6.8" displayName="light-year" level="0" type="L"/>
            <concept code="[m_e]" codeSystem="2.16.840.1.113883.6.8" displayName="electron mass" level="0" type="L"/>
            <concept code="[m_p]" codeSystem="2.16.840.1.113883.6.8" displayName="proton mass" level="0" type="L"/>
            <concept code="[mesh_i]" codeSystem="2.16.840.1.113883.6.8" displayName="mesh" level="0" type="L"/>
            <concept code="[MET]" codeSystem="2.16.840.1.113883.6.8" displayName="metabolic equivalent" level="0" type="L"/>
            <concept code="[mi_br]" codeSystem="2.16.840.1.113883.6.8" displayName="mile" level="0" type="L"/>
            <concept code="[mil_i]" codeSystem="2.16.840.1.113883.6.8" displayName="mil" level="0" type="L"/>
            <concept code="[mil_us]" codeSystem="2.16.840.1.113883.6.8" displayName="mil" level="0" type="L"/>
            <concept code="[min_br]" codeSystem="2.16.840.1.113883.6.8" displayName="minim" level="0" type="L"/>
            <concept code="[mu_0]" codeSystem="2.16.840.1.113883.6.8" displayName="permeability of vacuum" level="0" type="L"/>
            <concept code="[nmi_br]" codeSystem="2.16.840.1.113883.6.8" displayName="nautical mile" level="0" type="L"/>
            <concept code="[oz_ap]" codeSystem="2.16.840.1.113883.6.8" displayName="ounce (US and British)" level="0" type="L"/>
            <concept code="[pc_br]" codeSystem="2.16.840.1.113883.6.8" displayName="pace" level="0" type="L"/>
            <concept code="[pca]" codeSystem="2.16.840.1.113883.6.8" displayName="pica" level="0" type="L"/>
            <concept code="[pca_pr]" codeSystem="2.16.840.1.113883.6.8" displayName="Printer's pica" level="0" type="L"/>
            <concept code="[p'diop]" codeSystem="2.16.840.1.113883.6.8" displayName="prism diopter" level="0" type="L"/>
            <concept code="[PFU]" codeSystem="2.16.840.1.113883.6.8" displayName="PLAQUE-FORMING UNITS" level="0" type="L"/>
            <concept code="[pi]" codeSystem="2.16.840.1.113883.6.8" displayName="the number pi" level="0" type="L"/>
            <concept code="[pied]" codeSystem="2.16.840.1.113883.6.8" displayName="pied French foot" level="0" type="L"/>
            <concept code="[pk_br]" codeSystem="2.16.840.1.113883.6.8" displayName="peck" level="0" type="L"/>
            <concept code="[pk_us]" codeSystem="2.16.840.1.113883.6.8" displayName="peck" level="0" type="L"/>
            <concept code="[pnt]" codeSystem="2.16.840.1.113883.6.8" displayName="point" level="0" type="L"/>
            <concept code="[pnt_pr]" codeSystem="2.16.840.1.113883.6.8" displayName="Printer's point" level="0" type="L"/>
            <concept code="[PNU]" codeSystem="2.16.840.1.113883.6.8" displayName="PROTEIN NITROGEN UNITS" level="0" type="L"/>
            <concept code="[pouce]" codeSystem="2.16.840.1.113883.6.8" displayName="pouce French inch" level="0" type="L"/>
            <concept code="[PRU]" codeSystem="2.16.840.1.113883.6.8" displayName="peripheral vascular resistance unit" level="0" type="L"/>
            <concept code="[pwt_tr]" codeSystem="2.16.840.1.113883.6.8" displayName="pennyweight" level="0" type="L"/>
            <concept code="[rch_us]" codeSystem="2.16.840.1.113883.6.8" displayName="Ramden's chain Engineer's chain" level="0" type="L"/>
            <concept code="[rd_br]" codeSystem="2.16.840.1.113883.6.8" displayName="rod" level="0" type="L"/>
            <concept code="[rd_us]" codeSystem="2.16.840.1.113883.6.8" displayName="rod" level="0" type="L"/>
            <concept code="[rlk_us]" codeSystem="2.16.840.1.113883.6.8" displayName="link for Ramden's chain" level="0" type="L"/>
            <concept code="[S]" codeSystem="2.16.840.1.113883.6.8" displayName="Svedberg unit" level="0" type="L"/>
            <concept code="[sc_ap]" codeSystem="2.16.840.1.113883.6.8" displayName="scruple" level="0" type="L"/>
            <concept code="[sct]" codeSystem="2.16.840.1.113883.6.8" displayName="section" level="0" type="L"/>
            <concept code="[scwt_av]" codeSystem="2.16.840.1.113883.6.8" displayName="short hundredweight U.S. hundredweight" level="0" type="L"/>
            <concept code="[smgy'U]" codeSystem="2.16.840.1.113883.6.8" displayName="Somogyi unit" level="0" type="L"/>
            <concept code="[smi_us]" codeSystem="2.16.840.1.113883.6.8" displayName="square mile" level="0" type="L"/>
            <concept code="[smoot]" codeSystem="2.16.840.1.113883.6.8" displayName="Smoot" level="0" type="L"/>
            <concept code="[srd_us]" codeSystem="2.16.840.1.113883.6.8" displayName="square rod" level="0" type="L"/>
            <concept code="[stone_av]" codeSystem="2.16.840.1.113883.6.8" displayName="stone British stone" level="0" type="L"/>
            <concept code="[TCID_50]" codeSystem="2.16.840.1.113883.6.8" displayName="TISSUE CULTURE INFECTIOUS DOSE 50%" level="0" type="L"/>
            <concept code="[twp]" codeSystem="2.16.840.1.113883.6.8" displayName="township" level="0" type="L"/>
            <concept code="[USP'U]" codeSystem="2.16.840.1.113883.6.8" displayName="UNITED STATES PHARMACOPEIA UNIT" level="0" type="L"/>
            <concept code="[yd_br]" codeSystem="2.16.840.1.113883.6.8" displayName="yard" level="0" type="L"/>
            <concept code="[yd_us]" codeSystem="2.16.840.1.113883.6.8" displayName="yard" level="0" type="L"/>
            <concept code="{{Cells}}/uL" codeSystem="2.16.840.1.113883.6.8" displayName="CellsPerMicroLiter" level="0" type="L"/>
            <concept code="{{Copies}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="CopiesPerMilliLiter" level="0" type="L"/>
            <concept code="{{Ct}}" codeSystem="2.16.840.1.113883.6.8" displayName="crossing threshold" level="0" type="L"/>
            <concept code="{{Ehrlich_U}}/dL" codeSystem="2.16.840.1.113883.6.8" displayName="EhrlichUnitsPerDeciLiter" level="0" type="L"/>
            <concept code="{{EhrlichU}}/dL" codeSystem="2.16.840.1.113883.6.8" displayName="EhrlichUnitsPerDeciLiter [Arbitrary Concentration Units]" level="0" type="L"/>
            <concept code="{{Elisa_U}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="ElisaUnitsPerMilliLiter" level="0" type="L"/>
            <concept code="{{ElisaU}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="ElisaUnitsPerMilliLiter [Arbitrary Concentration Units]" level="0" type="L"/>
            <concept code="{{kp_C}}" codeSystem="2.16.840.1.113883.6.8" displayName="HOMEOPATHIC POTENCY OF CENTESIMAL KORSAKOVIAN SERIES" level="0" type="L"/>
            <concept code="{{rbc}}" codeSystem="2.16.840.1.113883.6.8" displayName="red blood cell count" level="0" type="L"/>
            <concept code="{{Spermatozoa}}/mL" codeSystem="2.16.840.1.113883.6.8" displayName="SpermatozoaPerMilliLiter" level="0" type="L"/>
            <concept code="{{tbl}}" codeSystem="2.16.840.1.113883.6.8" displayName="tablets" level="0" type="L"/>
            <concept code="{{tot}}" codeSystem="2.16.840.1.113883.6.8" displayName="particles total count" level="0" type="L"/>
            <concept code="10*" codeSystem="2.16.840.1.113883.6.8" displayName="the number ten for arbitrary powers" level="0" type="L"/>
            <concept code="10^" codeSystem="2.16.840.1.113883.6.8" displayName="the number ten for arbitrary powers" level="0" type="L"/>
            <concept code="a_g" codeSystem="2.16.840.1.113883.6.8" displayName="mean Gregorian year" level="0" type="L"/>
            <concept code="a_j" codeSystem="2.16.840.1.113883.6.8" displayName="mean Julian year" level="0" type="L"/>
            <concept code="a_t" codeSystem="2.16.840.1.113883.6.8" displayName="tropical year" level="0" type="L"/>
            <concept code="Ao" codeSystem="2.16.840.1.113883.6.8" displayName="Ã…ngstrÃ¶m" level="0" type="L"/>
            <concept code="ar" codeSystem="2.16.840.1.113883.6.8" displayName="are" level="0" type="L"/>
            <concept code="AU" codeSystem="2.16.840.1.113883.6.8" displayName="astronomic unit" level="0" type="L"/>
            <concept code="b" codeSystem="2.16.840.1.113883.6.8" displayName="barn" level="0" type="L"/>
            <concept code="B" codeSystem="2.16.840.1.113883.6.8" displayName="bel" level="0" type="L"/>
            <concept code="B[kW]" codeSystem="2.16.840.1.113883.6.8" displayName="bel kilowatt" level="0" type="L"/>
            <concept code="B[mV]" codeSystem="2.16.840.1.113883.6.8" displayName="bel millivolt" level="0" type="L"/>
            <concept code="B[SPL]" codeSystem="2.16.840.1.113883.6.8" displayName="bel sound pressure" level="0" type="L"/>
            <concept code="B[uV]" codeSystem="2.16.840.1.113883.6.8" displayName="bel microvolt" level="0" type="L"/>
            <concept code="B[V]" codeSystem="2.16.840.1.113883.6.8" displayName="bel volt" level="0" type="L"/>
            <concept code="B[W]" codeSystem="2.16.840.1.113883.6.8" displayName="bel watt" level="0" type="L"/>
            <concept code="Bd" codeSystem="2.16.840.1.113883.6.8" displayName="baud" level="0" type="L"/>
            <concept code="Bi" codeSystem="2.16.840.1.113883.6.8" displayName="Biot" level="0" type="L"/>
            <concept code="bit" codeSystem="2.16.840.1.113883.6.8" displayName="bit" level="0" type="L"/>
            <concept code="bit_s" codeSystem="2.16.840.1.113883.6.8" displayName="bit" level="0" type="L"/>
            <concept code="By" codeSystem="2.16.840.1.113883.6.8" displayName="byte" level="0" type="L"/>
            <concept code="C" codeSystem="2.16.840.1.113883.6.8" displayName="Coulomb" level="0" type="L"/>
            <concept code="cal_[15]" codeSystem="2.16.840.1.113883.6.8" displayName="calorie at 15 Â°C" level="0" type="L"/>
            <concept code="cal_[20]" codeSystem="2.16.840.1.113883.6.8" displayName="calorie at 20 Â°C" level="0" type="L"/>
            <concept code="cal_IT" codeSystem="2.16.840.1.113883.6.8" displayName="international table calorie" level="0" type="L"/>
            <concept code="cal_m" codeSystem="2.16.840.1.113883.6.8" displayName="mean calorie" level="0" type="L"/>
            <concept code="cal_th" codeSystem="2.16.840.1.113883.6.8" displayName="thermochemical calorie" level="0" type="L"/>
            <concept code="cd" codeSystem="2.16.840.1.113883.6.8" displayName="candela" level="0" type="L"/>
            <concept code="Ci" codeSystem="2.16.840.1.113883.6.8" displayName="CURIE" level="0" type="L"/>
            <concept code="circ" codeSystem="2.16.840.1.113883.6.8" displayName="circle" level="0" type="L"/>
            <concept code="dyn" codeSystem="2.16.840.1.113883.6.8" displayName="dyne" level="0" type="L"/>
            <concept code="G" codeSystem="2.16.840.1.113883.6.8" displayName="Gauss" level="0" type="L"/>
            <concept code="g%" codeSystem="2.16.840.1.113883.6.8" displayName="gram percent" level="0" type="L"/>
            <concept code="g.m/{{H.B.}}" codeSystem="2.16.840.1.113883.6.8" displayName="gram meter per heartbeat" level="0" type="L"/>
            <concept code="Gal" codeSystem="2.16.840.1.113883.6.8" displayName="Gal" level="0" type="L"/>
            <concept code="Gb" codeSystem="2.16.840.1.113883.6.8" displayName="Gilbert" level="0" type="L"/>
            <concept code="gf" codeSystem="2.16.840.1.113883.6.8" displayName="gram-force" level="0" type="L"/>
            <concept code="gon" codeSystem="2.16.840.1.113883.6.8" displayName="gon grade" level="0" type="L"/>
            <concept code="k[iU]/mL" codeSystem="2.16.840.1.113883.6.8" displayName="KiloInternationalUnitsPerMilliLiter" level="0" type="L"/>
            <concept code="kg{{wet'tis}}" codeSystem="2.16.840.1.113883.6.8" displayName="kilogram of wet tissue" level="0" type="L"/>
            <concept code="Ky" codeSystem="2.16.840.1.113883.6.8" displayName="Kayser" level="0" type="L"/>
            <concept code="Lmb" codeSystem="2.16.840.1.113883.6.8" displayName="Lambert" level="0" type="L"/>
            <concept code="lx" codeSystem="2.16.840.1.113883.6.8" displayName="lux" level="0" type="L"/>
            <concept code="m[H2O]" codeSystem="2.16.840.1.113883.6.8" displayName="meter of water column" level="0" type="L"/>
            <concept code="m[Hg]" codeSystem="2.16.840.1.113883.6.8" displayName="meter of mercury column" level="0" type="L"/>
            <concept code="mg/{{TotalVolume}}" codeSystem="2.16.840.1.113883.6.8" displayName="MilliGramPerTotalVolume" level="0" type="L"/>
            <concept code="mg/mg{{Cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="MilligramsPerMilligramCreatinine" level="0" type="L"/>
            <concept code="mg{{creat}}" codeSystem="2.16.840.1.113883.6.8" displayName="milligram of creatinine" level="0" type="L"/>
            <concept code="mho" codeSystem="2.16.840.1.113883.6.8" displayName="mho" level="0" type="L"/>
            <concept code="mmol/{{TotalVolume}}" codeSystem="2.16.840.1.113883.6.8" displayName="MilliMolesPerTotalVolume [Substance Units]" level="0" type="L"/>
            <concept code="mmol/mol{{Cre}}" codeSystem="2.16.840.1.113883.6.8" displayName="MilliMolesPerMoleCreatinine" level="0" type="L"/>
            <concept code="mo_g" codeSystem="2.16.840.1.113883.6.8" displayName="mean Gregorian month" level="0" type="L"/>
            <concept code="mo_j" codeSystem="2.16.840.1.113883.6.8" displayName="mean Julian month" level="0" type="L"/>
            <concept code="mo_s" codeSystem="2.16.840.1.113883.6.8" displayName="synodal month" level="0" type="L"/>
            <concept code="Mx" codeSystem="2.16.840.1.113883.6.8" displayName="Maxwell" level="0" type="L"/>
            <concept code="Np" codeSystem="2.16.840.1.113883.6.8" displayName="neper" level="0" type="L"/>
            <concept code="Oe" codeSystem="2.16.840.1.113883.6.8" displayName="Oersted" level="0" type="L"/>
            <concept code="P" codeSystem="2.16.840.1.113883.6.8" displayName="Poise" level="0" type="L"/>
            <concept code="pc" codeSystem="2.16.840.1.113883.6.8" displayName="parsec" level="0" type="L"/>
            <concept code="ph" codeSystem="2.16.840.1.113883.6.8" displayName="phot" level="0" type="L"/>
            <concept code="R" codeSystem="2.16.840.1.113883.6.8" displayName="Roentgen" level="0" type="L"/>
            <concept code="rad" codeSystem="2.16.840.1.113883.6.8" displayName="radian" level="0" type="L"/>
            <concept code="RAD" codeSystem="2.16.840.1.113883.6.8" displayName="radiation absorbed dose" level="0" type="L"/>
            <concept code="REM" codeSystem="2.16.840.1.113883.6.8" displayName="radiation equivalent man" level="0" type="L"/>
            <concept code="sb" codeSystem="2.16.840.1.113883.6.8" displayName="stilb" level="0" type="L"/>
            <concept code="sph" codeSystem="2.16.840.1.113883.6.8" displayName="spere" level="0" type="L"/>
            <concept code="sr" codeSystem="2.16.840.1.113883.6.8" displayName="steradian" level="0" type="L"/>
            <concept code="st" codeSystem="2.16.840.1.113883.6.8" displayName="stere" level="0" type="L"/>
            <concept code="u" codeSystem="2.16.840.1.113883.6.8" displayName="unified atomic mass unit" level="0" type="L"/>
            <concept code="uCi" codeSystem="2.16.840.1.113883.6.8" displayName="MICROCURIE" level="0" type="L"/>
            <concept code="W" codeSystem="2.16.840.1.113883.6.8" displayName="Watt" level="0" type="L"/>
        </conceptList>
    </valueSet>
;

declare function local:handleCS($cs as map(*), $i as xs:integer, $cslookup as map(*)) as element(codeSystem) {
    let $csvl   := $cs?version
    let $csur   := $cs?url
    (: get previous :)
    let $previous   := 
        if ($csvl) then $previousBBR//codeSystem[@canonicalUri = $csur][@versionLabel = $csvl] else $previousBBR//codeSystem[@canonicalUri = $csur]

    (: get defined active CodeSystem.identifier :)
    let $csid   := for $id in $cs?identifier?*[not(?use = 'old')] return tokenize($id?value, ':')[last()]
    (: lookup in previous if not defined and not registered :)
    let $csid   := if (local:isOid($csid[1])) then $csid[1] else $previous/@id
    
    (: lookup in OID Registry if not defined :)
    let $csid   := if (local:isOid($csid[1])) then $csid[1] else $cslookup?($csur)
    
    (: give up and assign one ourselves:)
    let $csid   := if (local:isOid($csid[1])) then $csid[1] else $projectId || '.5.' || $i
    
    let $csed   := if ($previous/@effectiveDate) then $previous/@effectiveDate else if ($cs?date) then $cs?date else if ($cs?meta?lastUpdated) then $cs?meta?lastUpdated else $r4ReleaseDate
    let $csed   :=
        if ($csed castable as xs:dateTime)  then substring(string(adjust-dateTime-to-timezone(xs:dateTime($csed))), 1, 19) else
        if ($csed castable as xs:date)      then substring(string(adjust-dateTime-to-timezone(xs:dateTime($csed || 'T00:00:00'))), 1, 19) else ()
    let $csname := ($cs?name, tokenize($csur, '/')[last()], $cs?id)[1]
    let $csnm   := replace(normalize-space(replace($csname, '[()]', '')), '[^A-Za-z0-9_\.-]', '_')
    let $csdn   := replace(($cs?title, $cs?name)[1], '^(valueset|codesystem): ', '', 'i')
    let $csst   := local:fhirStatus2decorStatus($cs?status)
    let $cscs   := $cs?caseSensitive = true()
    let $csex   := $cs?experimental = true()
    let $cspr   := (
        for $p in $cs?property?*
        let $value  := $p?*[not(name() = 'code')]
        return
            <property code="{$p?code}" type="{$p?type}">
            {
                if ($p?description) then attribute description {$p?description} else (),
                if ($p?uri) then attribute uri {$p?uri} else ()
            }
            </property>
        ,
        if (exists($cs?concept?*?extension?*[?url[. = $replacedByUrl]])) then 
            <property code="{tokenize($replacedByUrl, '/')[last()]}" type="Coding" 
                description="A code that replaces this - use this code instead. This extension is not used in R6 because identification of replacement codes should be captured using the concept properties replacedByCode and replacedByCoding." uri="{$replacedByUrl}"/>
        else ()
        ,
        if (exists($cs?concept?*?extension?*[?url[. = $conceptCommentUrl]])) then 
            <property code="{tokenize($conceptCommentUrl, '/')[last()]}" type="string" 
                description="A comment that explains how this code is used in this context (where the value set is expected to be used). This extension not permitted from R5, because the comment CodeSystem property should be used instead." uri="{$conceptCommentUrl}"/>
        else ()
    )
    return
    switch ($csid)
    case '2.16.840.1.113883.6.96' return <codeSystem ref="2.16.840.1.113883.6.96" name="SNOMED_CT" displayName="SNOMED CT"/>
    default return
    <codeSystem id="{$csid[1]}" name="{normalize-space($csnm)}" displayName="{normalize-space($csdn)}" effectiveDate="{$csed}" statusCode="{$csst}">
    {
        if (empty($csvl)) then () else attribute versionLabel {$csvl},
        if (empty($csur)) then () else attribute canonicalUri {$csur},
        if (empty($cscs)) then () else attribute caseSensitive {$cscs},
        if (empty($csex) or not($csex = true())) then () else attribute experimental {$csex},
        if (empty($cs?content)) then () else attribute content {$cs?content} 
    }
    {
        if ($cs?description) then
            <desc language="en-US">{$cs?description}</desc>
        else ()
    }
    {
        local:handlePublisher($cs)
    }
    {
        if ($cs?purpose) then
            <purpose language="en-US">{$cs?purpose}</purpose>
        else ()
    }
    {
        if (empty($cs?copyright)) then () else <copyright language="en-US">{normalize-space($cs?copyright)}</copyright>
    }
    {
        $cspr
        ,
        for $cprops in $cs?concept?*?property?*[not(?code = $cspr/@code)]
        let $propCode   := $cprops?code
        group by $propCode
        return
            if ($conceptProperties[@code = $propCode]) then $conceptProperties[@code = $propCode] else (
                <property code="{$propCode}" type="{
                    switch (map:keys($cprops[1])[not(. = 'code')])
                    case 'valueCoding' return 'Coding'
                    default return lower-case(substring-after(map:keys($cprops[1])[not(. = 'code')], 'value'))
                }"/>
            )
    }
    {
        if (exists($cs?concept?*)) then
            <conceptList>
            {
                local:handleCodeSystemConcept($cs?concept?*, $csst, $cslookup, 0, ())
            }
            </conceptList>
        else ()
    }
    </codeSystem>
};
declare function local:handleCodeSystemConcept($concepts as map(*)*, $csst as xs:string, $cslookup as map(*), $level as xs:integer, $parentCode as xs:string?) as element(codedConcept)* {
    for $concept in $concepts
    let $children           := $concept?concept?*
    let $display            := $concept?display
    let $status             := local:fhirStatus2decorConceptStatus(($concept?property?*[?code = 'status']?valueCode, 'active')[1])
    let $expirationDate     := ($concept?property?*[?code = 'deprecationDate']?valueDateTime, $concept?property?*[?code = 'deprecationDate']?valueDate)[1]
    let $expirationDate     := 
        if (empty($expirationDate)) then () else
        if ($expirationDate castable as xs:dateTime) then
            attribute expirationDate {substring($expirationDate, 1, 19)}
        else
        if ($expirationDate castable as xs:date) then
            attribute expirationDate {substring($expirationDate, 1, 10) || 'T00:00:00'}
        else
        if ($expirationDate || '-01' castable as xs:date) then
            attribute expirationDate {$expirationDate || '-01T00:00:00'}
        else ()
        
    let $type               := if ($expirationDate) then 'D' else if ($concept?property?*[?code = ('notSelectable', 'abstract')]?valueBoolean) then 'A' else if (empty($children)) then 'L' else 'S' 
    return (
        (:
        <codedConcept code="Not present" level="0" type="L" statusCode="active">
            <designation displayName="Not present (the default, meaning current  processing)" language="en-US" type="preferred"/>
            <property code="codesystem-concept-comments">
                <valueString value=""/>
            </property>
        </codedConcept>
        :)
    
        <codedConcept code="{$concept?code}" level="{$level}" type="{$type}" statusCode="{$status}">
        {
            $expirationDate
        }
        {
            if ($display) then
                <designation displayName="{$display}" language="en-US" type="preferred"/>
            else if (empty($concept?designation?*)) then
                <designation displayName="{$concept?code}" language="en-US" type="preferred"/>
            else ()
            ,
            for $designation in $concept?designation?*
            let $l  := $designation?language
            let $s  := $designation?value 
            return
            if ($s = $display and $l = 'en') then
                <designation displayName="{$s}" language="{$l}" type="preferred"/>
            else
                <designation displayName="{$s}" language="{local:language2decorLanguage($l)}" type="preferred"/>
            ,
            for $extension in $concept?extension?*[?url[. = $conceptCommentUrl]]?_valueString?extension?*[?url[. = $translationUrl]]
            let $l  := $extension?extension?*[?url = 'lang']?valueCode
            let $s  := $extension?extension?*[?url = 'content']?valueString
            return
                <designation displayName="{$s}" language="{local:language2decorLanguage($l)}" type="synonym"/>
        }
        {
            if ($concept?definition) then
                <desc language="en-US">{$concept?definition}</desc>
            else ()
        }
        {
            for $p in $concept?property?*
            let $value  := map:keys($p)[not(. = 'code')]
            return
                <property code="{$p?code}">
                {
                    switch ($value)
                    case 'valueCode' return element {$value} { attribute code {$p?($value)}}
                    case 'valueCoding' return element {$value} { attribute code {$p?($value)?code}, attribute codeSystem {($cslookup?($p?($value)?system), $p?($value)?system)[1]}}
                    case 'valueDate' return element {$value} { attribute value {
                        if ($p?($value)[string-length() ge 10]) then substring($p?($value), 1, 10) else
                        if ($p?($value)[string-length() ge 7]) then substring($p?($value), 1, 7) || '-01' else
                        if ($p?($value)[string-length() ge 4]) then substring($p?($value), 1, 4) || '-01-01' else (
                            $p?($value)
                        )
                    }}
                    (:<valueDateTime value="1999-05:00"/>:)
                    case 'valueDateTime' return element {$value} { attribute value {
                        if ($p?($value)[string-length() ge 19]) then substring($p?($value), 1, 19) else
                        if ($p?($value)[string-length() ge 16]) then substring($p?($value), 1, 16) || ':00' else
                        if ($p?($value)[string-length() ge 13]) then substring($p?($value), 1, 13) || ':00:00' else
                        if ($p?($value)[string-length() ge 10]) then substring($p?($value), 1, 10) || 'T00:00:00' else
                        if ($p?($value)[string-length() ge 7]) then substring($p?($value), 1, 7) || '-01T00:00:00' else
                        if ($p?($value)[string-length() ge 4]) then substring($p?($value), 1, 4) || '-01-01T00:00:00' else (
                            $p?($value)
                        )
                    }}
                    default return element {$value} { attribute value {$p?($value)}}
                }
                </property>
            ,
            for $extension in $concept?extension?*[?url[. = $replacedByUrl]]
            let $exturl := $extension?url
            return
                <property code="{tokenize($exturl[1], '/')[last()]}">
                    <valueCoding code="{$extension?valueCoding?code}" codeSystem="{($cslookup?($extension?valueCoding?system), $extension?valueCoding?system)[1]}"/>
                </property>
            ,
            for $extension in $concept?extension?*[?url[. = $conceptCommentUrl]][?valueString]
            let $exturl := $extension?url
            return
                <property code="{tokenize($exturl[1], '/')[last()]}">
                    <valueString value="{$extension?valueString}"/>
                </property>
            ,
            for $p in $parentCode
            return
                <parent code="{$p}"/>
        }
        </codedConcept>
        ,
        local:handleCodeSystemConcept($children, $csst, $cslookup, $level + 1, $concept?code)
    )
};
declare function local:handleVS($cs as map(*), $i as xs:integer, $cslookup as map(*), $codeSystems as element(codeSystem)*) as element(valueSet) {
    let $csvl   := $cs?version
    let $csur   := $cs?url
    (: get previous :)
    let $previous   := $previousBBR//valueSet[@canonicalUri = $csur][@versionLabel = $csvl]

    (: get defined active ValueSet.identifier :)
    let $csid   := for $id in $cs?identifier?*[not(?use = 'old')] return tokenize($id?value, ':')[last()]
    (: lookup in OID Registry if not defined :)
    let $csid   := if (local:isOid($csid[1])) then $csid[1] else $cslookup?($csur)
    (: lookup in previous if not defined and not registered :)
    let $csid   := if (local:isOid($csid[1])) then $csid[1] else $previous/@id
    (: give up and assign one ourselves:)
    let $csid   := if (local:isOid($csid[1])) then $csid[1] else $projectId || '.11.' || $i
    
    let $csed   := if ($previous/@effectiveDate) then $previous/@effectiveDate else if ($cs?date) then $cs?date else if ($cs?meta?lastUpdated) then $cs?meta?lastUpdated else $r4ReleaseDate
    let $csed   :=
        if ($csed castable as xs:dateTime)  then substring(string(adjust-dateTime-to-timezone(xs:dateTime($csed))), 1, 19) else
        if ($csed castable as xs:date)      then substring(string(adjust-dateTime-to-timezone(xs:dateTime($csed || 'T00:00:00'))), 1, 19) else ()
    let $csnm   := replace(normalize-space(replace($cs?name, '[()]', '')), '[^A-Za-z0-9_\.-]', '_')
    let $csdn   := replace(($cs?title, $cs?name)[1], '^(valueset|codesystem): ', '', 'i')
    let $csst   := local:fhirStatus2decorStatus($cs?status)
    let $cscs   := $cs?caseSensitive = true()
    let $csex   := $cs?experimental = true()
    
    let $cl     :=
        for $type in ("include", "exclude")
        for $include in $cs?compose?($type)?*
        let $csuri  := tokenize($include?system, '\s')[1]
        let $csuri  := if (starts-with($csuri, '#')) then $cs?contained?*[?id = substring-after($csuri, '#')]?url else $csuri
        let $csoid  := $codeSystems[@canonicalUri = $csuri]/@id
        let $csoid  := if (empty($csoid)) then ($cslookup?($csuri), $csuri)[1] else $csoid[1]
        let $csoid  := if (starts-with($csoid, 'urn:oid:')) then substring-after($csoid, 'urn:oid:') else $csoid
        return
            if (exists($include?concept)) then
                for $concept in $include?concept?*
                let $ccode          := $concept?code
                let $codeSystemCode := $codeSystems//codedConcept[@code = $ccode][ancestor::codeSystem[@id = $csoid]]
                let $display        := $concept?display
                let $display        := if (exists($display)) then $display else ($codeSystemCode/designation)[1]/@displayName
                let $display        := if ($display) then $display else local:getDisplay($ccode, $csoid)
                let $display        := if ($display) then $display else $ccode
                let $codeSystemType := $codeSystemCode/@type
                let $codeSystemLvl  := $codeSystemCode/@level
                let $elmname        := if ($type = 'exclude') then 'exclude' else if ($csoid = '2.16.840.1.113883.5.1008') then 'exception' else 'concept'
                return
                    element {$elmname}
                    {
                        attribute code {$ccode},
                        attribute codeSystem {$csoid[1]},
                        attribute canonicalUri {$csuri},
                        if ($include?version) then attribute codeSystemVersion {($codeSystems[@id = $csoid][@versionLabel = $include?version]/@effectiveDate, $include?version)[1]} else (),
                        attribute displayName {normalize-space($display)},
                        if ($elmname = 'exclude') then () else attribute level {($codeSystemLvl, '0')[1]},
                        if ($elmname = 'exclude') then attribute type {'D'} else attribute type {($codeSystemType, 'L')[1]}
                    }
            else
            if (exists($include?valueSet)) then
                element {$type}
                { 
                    attribute ref {($cslookup?($include?valueSet), $include?valueSet)[1]}, 
                    attribute canonicalUri {$include?valueSet} 
                }
            else (
                element {$type}
                {
                    let $parentFilter   := for $v in $include?filter?*[?property = 'parent'] return $v[?op = '=']
                    let $conceptFilter  := $include?filter?*[?property = 'concept']
                    return (
                        if (count($parentFilter) = 1 and count($conceptFilter) = 0) then (
                            attribute op {'descendent-of'},
                            attribute code {$parentFilter?value},
                            attribute codeSystem {$csoid},
                            attribute canonicalUri {$csuri},
                            if ($include?version) then attribute codeSystemVersion {($codeSystems[@id = $csoid][@versionLabel = $include?version]/@effectiveDate, $include?version)[1]} else ()
                            ,
                            let $codeSystemCode := $codeSystems//codedConcept[@code = $parentFilter?value][ancestor::codeSystem[@id = $csoid]]
                            let $display        := ($codeSystemCode/designation)[1]/@displayName
                            let $display        := if ($display) then $display else local:getDisplay($parentFilter?value, $csoid)
                            return
                                if ($display) then attribute displayName {$display} else ()
                            ,
                            for $f in $include?filter?*[not(?property = 'parent')]
                            let $prop   := $f?property
                            let $op     := 
                                switch ($f?op)
                                case '=' return 'equal'
                                default return $f?op
                            let $val    := $f?value
                            return
                                if ($op = '=') then () else <filter property="{$prop}" op="{$op}" value="{$val}"/>
                        )
                        else
                        if (count($parentFilter) = 0 and count($conceptFilter) = 1) then (
                            attribute op {$conceptFilter?op},
                            attribute code {$conceptFilter?value},
                            attribute codeSystem {$csoid},
                            attribute canonicalUri {$csuri},
                            if ($include?version) then attribute codeSystemVersion {($codeSystems[@id = $csoid][@versionLabel = $include?version]/@effectiveDate, $include?version)[1]} else ()
                            ,
                            let $codeSystemCode := $codeSystems//codedConcept[@code = $conceptFilter?value][ancestor::codeSystem[@id = $csoid]]
                            let $display        := ($codeSystemCode/designation)[1]/@displayName
                            let $display        := if ($display) then $display else local:getDisplay($conceptFilter?value, $csoid)
                            return
                                if ($display) then attribute displayName {$display} else ()
                            ,
                            for $f in $include?filter?*[not(?property = 'concept')]
                            let $prop   := $f?property
                            let $op     := 
                                switch ($f?op)
                                case '=' return 'equal'
                                default return $f?op
                            let $val    := $f?value
                            return
                                if ($op = '=') then () else <filter property="{$prop}" op="{$op}" value="{$val}"/>
                        )
                        else (
                            attribute codeSystem {$csoid},
                            attribute canonicalUri {$csuri},
                            if ($include?version) then attribute codeSystemVersion {($codeSystems[@id = $csoid][@versionLabel = $include?version]/@effectiveDate, $include?version)[1]} else ()
                            ,
                            for $f in $include?filter?*
                            let $prop   := $f?property
                            let $op     := 
                                switch ($f?op)
                                case '=' return 'equal'
                                default return $f?op
                            let $val    := $f?value
                            return
                                <filter property="{$prop}" op="{$op}" value="{$val}"/>
                        )
                    )
                }
            )
    return
    <valueSet id="{$csid[1]}" name="{normalize-space($csnm)}" displayName="{normalize-space($csdn)}" effectiveDate="{$csed}" statusCode="{$csst}">
    {
        if (empty($csvl)) then () else attribute versionLabel {$csvl},
        if (empty($csur)) then () else attribute canonicalUri {$csur},
        if (empty($csex) or not($csex = true())) then () else attribute experimental {$csex}
    }
    {
        if ($cs?description) then
            <desc language="en-US">{$cs?description}</desc>
        else ()
    }
    {
        local:handlePublisher($cs)
    }
    {
        if ($cs?purpose) then
            <purpose language="en-US">{$cs?purpose}</purpose>
        else ()
    }
    {
        if (empty($cs?copyright)) then () else <copyright language="en-US">{normalize-space($cs?copyright)}</copyright>
    }
    {
        if ($cl) then 
            <conceptList>
            {
                $cl[not(self::exception)],
                $cl[self::exception]
            }
            </conceptList>
        else ()
    }
    </valueSet>
};
declare function local:getDisplay($code as xs:string?, $codeSystem as xs:string?) as attribute(displayName)? {
    let $d  :=
        if ($codeSystem = '2.16.840.1.113883.6.8') then
            $commonUcumUnits//*[@code = $code]/@displayName
        else (
            let $s  := doc($retrieveCodeUrl || '?code=' || encode-for-uri($code) || '&amp;codeSystem=' || encode-for-uri($codeSystem) || '&amp;format=xml&amp;language=en-US')/*
            return
                ($s/codeSystem/*[@type = 'fsn'][@language = 'en-US'], $s/codeSystem/*[@type = 'fsn'], $s/codeSystem/*, $s/*)[@displayName][1]/@displayName
        )
    return
        if ($d) then $d else if (starts-with($codeSystem, '2.16.840.1.113883.4.642.1.')) then (
            let $s  := doc($retrieveCodeUrl || '?code=' || encode-for-uri($code) || '&amp;codeSystem=' || encode-for-uri('2.16.840.1.113883.4.642.4.' || substring-after($codeSystem, '2.16.840.1.113883.4.642.1.')) || '&amp;format=xml&amp;language=en-US')/*
            return
                ($s/codeSystem/*[@type = 'fsn'][@language = 'en-US'], $s/codeSystem/*[@type = 'fsn'], $s/codeSystem/*, $s/*)[@displayName][1]/@displayName
        )  else () 
};
declare function local:fhirStatus2decorStatus($status as xs:string?) as xs:string? {
    switch ($status)
    case 'draft' return 'draft'
    case 'final'
    case 'N'
    case 'active' return 'final'
    case 'retired'
    case 'deprecated' return 'deprecated'
    (:case 'unknown':)
    default return $status
};
declare function local:fhirStatus2decorConceptStatus($status as xs:string?) as xs:string? {
    switch ($status)
    case 'final'
    case 'N' return 'active'
    case 'inactive' return 'retired'
    (:case 'unknown':)
    default return $status
};
declare function local:language2decorLanguage($l as xs:string?) as xs:string {
    switch ($l)
    (:case 'de' return 'de-DE':)
    case 'en' return 'en-US'
    (:case 'fr' return 'fr-FR':)
    case 'nl' return 'nl-NL'
    default return if (string-length($l) ge 2) then $l else 'en-US'
};
declare function local:handlePublisher($cs as map(*)) as element(publishingAuthority)? {
    if ($cs?publisher) then
        <publishingAuthority name="{$cs?publisher}">
        {
            for $add in $cs?contact?*?name
            return
                <addrLine>{$add}</addrLine>
            ,
            for $add in ($cs?contact?*?telecom?*[?system = 'url'], $cs?contact?*?telecom?*[?value = 'http://hl7.org/fhir'])
            let $aval   := $add?value
            group by $aval
            return
                <addrLine type="uri">{$aval}</addrLine>
            ,
            for $add in $cs?contact?*?telecom?*[?system = 'email']
            let $aval   := $add?value
            group by $aval
            return
                <addrLine type="email">{$aval}</addrLine>
        }
        </publishingAuthority>
    else ()
};
declare function local:isOid($oid as xs:string?) as xs:boolean {
    matches($oid, "^[0-2](\.(0|[1-9][0-9]*))*$")
};

declare function local:rewriteValueSet($vs as element(valueSet), $vsid as xs:string, $mappingTableCs as map(*)?) as element(valueSet) {
    <valueSet>
    {
        attribute {name($vs/(@id | @ref))} {$vsid},
        $vs/(@* except (@id | @ref)),
        $vs/(node() except conceptList),
        local:rewriteValueSetConceptList($vs/conceptList, $mappingTableCs)
    }
    </valueSet>
};
declare function local:rewriteValueSetConceptList($cl as element(conceptList)?, $mappingTableCs as map(*)?) as element(conceptList)? {
    if (empty($cl)) then () else (
        <conceptList>
        {
            for $elm in $cl/*
            let $csid   := ($mappingTableCs?($elm/@canonicalUri), $elm/(@ref | @codeSystem))[1]
            return
                element {name($elm)} {
                    for $att in $elm/(@* except @canonicalUri)
                    return
                        switch (name($att))
                        case 'ref'
                        case 'codeSystem' return attribute {name($att)} {$csid}
                        default return $att
                    ,
                    $elm/node()
                }
        }
        </conceptList>
    )
};

let $pkg            := collection('node_modules?recurse=yes&amp;select=package.json')
let $valuesets      := collection('node_modules?recurse=yes&amp;select=ValueSet-*.json')
(:let $codesystems    := $valuesets?contained?*[?resourceType = 'CodeSystem']:)
let $codesystems    := ($valuesets?contained?*[?resourceType = 'CodeSystem'], collection('node_modules?recurse=yes&amp;select=CodeSystem-*.json'))
let $externalcs     := (
    for $uri in doc('../../hl7-oid-registry/hl7org-oids.xml')//additionalProperty[attribute/@value = 'HL7-FHIR-System-URI-Preferred-R4']/value/@value
    return
        map:entry($uri, $uri/ancestor::oid/dotNotation/@value)
    ,
    map:entry('http://nibsc.org', '2.16.840.1.113883.3.1937.777.101.55.1'),
    map:entry('http://pei.de', '2.16.840.1.113883.3.1937.777.101.55.2'),
    map:entry('http://niaid.nih.gov', '2.16.840.1.113883.3.1937.777.101.55.3'),
    map:entry('http://npu-terminology.org', '1.2.208.176.9.1'),
    map:entry('http://standardterms.edqm.eu', '0.4.0.127.0.16.1.1.2.1'),
    map:entry('https://www.orpha.net', '1.3.6.1.4.1.12559.11.10.1.3.1.44.5')
)
let $valuesetids    := (
    for $vs at $i in $valuesets 
    let $u  := $vs?url
    let $o  := tokenize($vs?identifier?*[not(?use = 'old')][1]?value, ':')[last()]
    return
        if ($u) then if ($o) then map:entry($u, $o) else map:entry($u, $projectId || '.11.' || $i) else ()
    ,
    map:entry('http://terminology.ehdsi.eu/ValueSet/eHDSIAllergenNoDrug', '1.3.6.1.4.1.12559.11.10.1.3.1.42.19'),
    map:entry('http://terminology.ehdsi.eu/ValueSet/eHDSISubstance', '1.3.6.1.4.1.12559.11.10.1.3.1.42.61'),
    map:entry('http://terminology.ehdsi.eu/ValueSet/eHDSIActiveIngredient', '1.3.6.1.4.1.12559.11.10.1.3.1.42.2')
)
return (
    processing-instruction xml-stylesheet {
        'type="text/xsl" href="https://assets.art-decor.org/ADAR/rv/DECOR2schematron.xsl"'
    },
    processing-instruction xml-model {
        'href="https://assets.art-decor.org/ADAR/rv/DECOR.sch" type="application/xml" schematypens="http://purl.oclc.org/dsdl/schematron"'
    },
<decor xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="https://assets.art-decor.org/ADAR/rv/DECOR.xsd" repository="true">
    <!-- 
        Project/BBR Description
    -->
    <project id="{$projectId}" prefix="{$projectPrefix}" defaultLanguage="en-US">
        <name language="en-US">HL7 International FHIR R4 value sets / code systems</name>
        <desc language="en-US">
            <h3>The ART-DECOR Building Block Repository for FHIR Core, Extensions Pack and HL7 Terminology Value Sets and Code System</h3>
            <p> This building block repository contains all FHIR R4 Value Sets and Code Systems from "hl7.fhir.r4.core", "hl7.fhir.uv.extensions.r4" and "hl7.terminology.r4"</p>
        </desc>
        <copyright years="2013-" by="HL7 International" logo="hl7-logo-header.png">
            <addrLine type="uri">https://hl7.org</addrLine>
            <addrLine type="email">info@hl7.org</addrLine>
        </copyright>
        <author id="1" username="admin" notifier="off">Administrator</author>
        <author id="2" username="kai" email="info@kheitmann.de" notifier="off">Dr. Kai Heitmann</author>
        <author id="3" username="alexanderhenket" email="henket@nictiz.nl" notifier="off">Alexander Henket</author>
        <reference url="https://ad5bbr.art-decor.org/" logo="art-decor-logo-long.jpg"/>
        <defaultElementNamespace ns="hl7:"/>
        <version date="{substring(string(current-dateTime()), 1, 19)}" by="AH">
            <desc language="en-US">Generated from:
            <ul>
            {
                for $p in $pkg
                return
                    <li>{$p?name} version {$p?version}</li>
            }
            </ul>
            <p>The following oids have been updated by HL7:</p>
            <table>
            <tr><th>Type</th><th>URI</th><th>OID</th><th>Source</th></tr>
            <tr><td>CodeSystem</td><td>urn:iso:std:iso:3166</td><td>Was: 1.0.3166.1.2.2<br/>Is: 1.0.3166.1</td><a href="https://terminology.hl7.org/en/ECS_MR-ISO3166Part1.html">Metadata Record</a></tr>
            <tr><td>CodeSystem</td><td>urn:iso:std:iso:3166:-2</td><td>Was: 1.0.3166.1.2.2<br/>Is: 1.0.3166.2</td><td><a href="https://terminology.hl7.org/en/ECS_MR-ISO3166Part2.html">Metadata Record</a></td></tr>
            <tr><td>CodeSystem</td><td>http://hl7.org/fhir/sid/cvx</td><td>Was: 2.16.840.1.113883.6.59<br/>Is: 2.16.840.1.113883.12.292</td><td><a href="https://terminology.hl7.org/en/ECS_MR-CVX.html">Metadata Record</a></td></tr>
            </table>
            <hr/>
                <ul>
                <li><a href="https://jira.hl7.org/browse/FHIR-58713">https://jira.hl7.org/browse/FHIR-58713</a> CodeSystems QuestionnaireDerivationType and MeasureReportCategory have the same oid
                    <ul>
                        <li>Mitigation: assigned local oid</li>
                    </ul>
                    </li>
                <li><a href="https://jira.hl7.org/browse/FHIR-58714">https://jira.hl7.org/browse/FHIR-58714</a> CodeSystems NarrativeLanguageControlCS and CodingPurposeCS have the same oid
                    <ul>
                        <li>Mitigation: assigned local oid</li>
                    </ul>
                    </li>
                <li><a href="https://jira.hl7.org/browse/FHIR-58717">https://jira.hl7.org/browse/FHIR-58717</a> CodeSystems are missing an oid
                    <ul>
                        <li>Mitigation: assign an oid from this project. Concerns: MedicationClassificationType, EncounterSubjectLocationClassification, DetectedIssueDoseTypeCS, DeviceAlertPriority, EncounterLinkType, MedicationCharacteristicType, FallBackAction, EncounterReasonCancelled, DeviceAlertActivationState, IntegrityCheckAlgorithms, FetalStatus</li>
                    </ul>
                </li>
                <li><a href="https://jira.hl7.org/browse/FHIR-58719">https://jira.hl7.org/browse/FHIR-58719</a> ValueSet integrity-check-algorithms contains illegal system reference
                    <ul>
                        <li>Mitigation: removed " ValueSet" from system uri through script which is then valid</li>
                    </ul>
                    </li>
                <li><a href="https://jira.hl7.org/browse/UP-854">https://jira.hl7.org/browse/UP-854</a> CodeSystem-dicom-audit-lifecycle is missing an oid
                    <ul>
                        <li>Mitigation: assigned local oid</li>
                    </ul>
                </li>
                <li><a href="https://jira.hl7.org/browse/UP-855">https://jira.hl7.org/browse/UP-855</a> CodeSystem iso-21089-lifecycle is missing an oid 
                    <ul>
                        <li>Mitigation: assigned local oid</li>
                    </ul>
                </li>
                <li><a href="https://jira.hl7.org/browse/UP-858">https://jira.hl7.org/browse/UP-858</a> CodeSystem https://fevir.net/sevco is missing an oid
                    <ul>
                        <li>Mitigation: assigned local oid</li>
                    </ul>
                </li>
                <li><a href="https://jira.hl7.org/browse/UP-859">https://jira.hl7.org/browse/UP-859</a> ValueSets v2-0567 and v2-0929 have the same oid
                    <ul>
                        <li>Mitigation: assigned local oid</li>
                    </ul>
                </li>
                <li><a href="https://jira.hl7.org/browse/UP-860">https://jira.hl7.org/browse/UP-860</a> ValueSets v2-0930 and v2-0568 have the same oid
                    <ul>
                        <li>Mitigation: assigned local oid</li>
                    </ul>
                </li>
                <li><a href="https://jira.hl7.org/browse/UP-861">https://jira.hl7.org/browse/UP-861</a> These systems all have oid 2.16.840.1.113883.4.642.1.0:
                    <div>http://terminology.hl7.org/CodeSystem/audit-event-outcome</div>
                    <div>http://terminology.hl7.org/CodeSystem/applicability</div>
                    <div>http://terminology.hl7.org/CodeSystem/consentverification</div>
                    <div>http://terminology.hl7.org/CodeSystem/medication-admin-location</div>
                    <div>http://terminology.hl7.org/CodeSystem/medicationrequest-admin-location</div>
                    <div>http://terminology.hl7.org/CodeSystem/medication-usage-admin-location</div>
                    <div>http://terminology.hl7.org/CodeSystem/research-subject-milestone</div>
                    <div>http://terminology.hl7.org/CodeSystem/research-subject-state</div>
                    <div>http://terminology.hl7.org/CodeSystem/research-subject-state-type</div>
                    <div>http://terminology.hl7.org/CodeSystem/state-change-reason</div>
                    <ul>
                        <li>Mitigation: assigned local oid</li>
                    </ul>
                </li>
                <li><a href="https://jira.hl7.org/browse/UP-863">https://jira.hl7.org/browse/UP-863</a> The following ValueSets have the same oid 2.16.840.1.113883.4.642.3.466 and description:
                    <div>http://terminology.hl7.org/ValueSet/audit-source-type</div>
                    <div>http://terminology.hl7.org/ValueSet/audit-event-outcome</div>
                    <ul>
                        <li>Mitigation: assigned local oid</li>
                    </ul>
                </li>
            </ul>
            </desc>
        </version>
    </project>
    <datasets/>
    <scenarios>
        <actors/>
    </scenarios>
    <ids>
        <baseId id="{$projectId}.1" prefix="{$projectPrefix}ds-" type="DS"/>
        <baseId id="{$projectId}.2" prefix="{$projectPrefix}de-" type="DE"/>
        <baseId id="{$projectId}.3" prefix="{$projectPrefix}sc-" type="SC"/>
        <baseId id="{$projectId}.4" prefix="{$projectPrefix}tr-" type="TR"/>
        <baseId id="{$projectId}.5" prefix="{$projectPrefix}cs-" type="CS"/>
        <baseId id="{$projectId}.6" prefix="{$projectPrefix}is-" type="IS"/>
        <baseId id="{$projectId}.7" prefix="{$projectPrefix}ac-" type="AC"/>
        <baseId id="{$projectId}.8" prefix="{$projectPrefix}cl-" type="CL"/>
        <baseId id="{$projectId}.9" prefix="{$projectPrefix}el-" type="EL"/>
        <baseId id="{$projectId}.10" prefix="{$projectPrefix}tm-" type="TM"/>
        <baseId id="{$projectId}.11" prefix="{$projectPrefix}vs-" type="VS"/>
        <baseId id="{$projectId}.16" prefix="{$projectPrefix}rl-" type="RL"/>
        <baseId id="{$projectId}.17" prefix="{$projectPrefix}tx-" type="TX"/>
        <baseId id="{$projectId}.18" prefix="{$projectPrefix}sx-" type="SX"/>
        <baseId id="{$projectId}.19" prefix="{$projectPrefix}ex-" type="EX"/>
        <baseId id="{$projectId}.20" prefix="{$projectPrefix}qx-" type="QX"/>
        <baseId id="{$projectId}.21" prefix="{$projectPrefix}cm-" type="CM"/>
        <baseId id="{$projectId}.22" type="MP" prefix="{$projectPrefix}conceptmap-"/>
        <baseId id="{$projectId}.23" type="SD" prefix="{$projectPrefix}structuredefinition-"/>
        <baseId id="{$projectId}.24" type="QQ" prefix="{$projectPrefix}questionnaire-"/>
        <baseId id="{$projectId}.25" type="QR" prefix="{$projectPrefix}questionnaireresponse-"/>
        <baseId id="{$projectId}.26" type="QE" prefix="{$projectPrefix}questionnaire(enriched)-"/>
        <baseId id="{$projectId}.27" type="BC" prefix="{$projectPrefix}browsercodesystem-"/>
        <baseId id="{$projectId}.28" type="IG" prefix="{$projectPrefix}implementationguide-"/>
        <defaultBaseId id="{$projectId}.1" type="DS"/>
        <defaultBaseId id="{$projectId}.2" type="DE"/>
        <defaultBaseId id="{$projectId}.3" type="SC"/>
        <defaultBaseId id="{$projectId}.4" type="TR"/>
        <defaultBaseId id="{$projectId}.5" type="CS"/>
        <defaultBaseId id="{$projectId}.6" type="IS"/>
        <defaultBaseId id="{$projectId}.7" type="AC"/>
        <defaultBaseId id="{$projectId}.8" type="CL"/>
        <defaultBaseId id="{$projectId}.9" type="EL"/>
        <defaultBaseId id="{$projectId}.10" type="TM"/>
        <defaultBaseId id="{$projectId}.11" type="VS"/>
        <defaultBaseId id="{$projectId}.16" type="RL"/>
        <defaultBaseId id="{$projectId}.17" type="TX"/>
        <defaultBaseId id="{$projectId}.18" type="SX"/>
        <defaultBaseId id="{$projectId}.19" type="EX"/>
        <defaultBaseId id="{$projectId}.20" type="QX"/>
        <defaultBaseId id="{$projectId}.21" type="CM"/>
        <defaultBaseId id="{$projectId}.22" type="MP"/>
        <defaultBaseId id="{$projectId}.23" type="SD"/>
        <defaultBaseId id="{$projectId}.24" type="QQ"/>
        <defaultBaseId id="{$projectId}.25" type="QR"/>
        <defaultBaseId id="{$projectId}.26" type="QE"/>
        <defaultBaseId id="{$projectId}.27" type="BC"/>
        <defaultBaseId id="{$projectId}.28" type="IG"/>
    </ids>
    <terminology>
    {
        (: convert to DECOR with what we know :)
        let $css        := 
            for $cs at $i in $codesystems
            let $dcs := local:handleCS($cs, $i, map:merge($externalcs)) 
            order by $dcs/(@id, @ref), $dcs/@name, $dcs/@effectiveDate
            return (
                $dcs
            )
        let $vss        :=
            for $cs at $i in $valuesets 
            let $dcs := local:handleVS($cs, $i, map:merge((
                $externalcs, 
                for $cs in $css[@canonicalUri] return map:entry($cs/@canonicalUri, $cs/(@id | @ref)),
                $valuesetids
            )), $css)
            order by $dcs/@id, $dcs/@effectiveDate
            return (
                $dcs
            )
        
        (: get previous stuff not represented in the new stuff as-is so we don't miss anything, convert things that were ref before and v2 and v3 systems to ref :)
        let $matchingCs1    :=
            for $o in $previousBBR//codeSystem
            let $co := $css[(@id | @ref) = $o/(@id | @ref)]
            return
                if (empty($co)) then $o else 
                if ($o[@ref] | $co[
                    matches(lower-case(@name), '^v[23]') or matches(@canonicalUri, '^http://terminology.hl7.org/CodeSystem/v[23]') or
                    @canonicalUri = ('http://www.ada.org/snodent', 'https://www.cms.gov/Medicare/Medicare-Fee-for-Service-Payment/HospitalAcqCond/Coding')
                ]) then 
                    <codeSystem ref="{$co/(@id | @ref)}">{$co/@name, $co/@displayName}</codeSystem> 
                else $co
        (: get everything from new as ref if it is v2 or v3 :)
        let $matchingCs2    :=
            for $cs in $css[not((@id | @ref) = $matchingCs1/@ref)][
                matches(lower-case(@name), '^v[23]') or matches(@canonicalUri, '^http://terminology.hl7.org/CodeSystem/v[23]') or
                @canonicalUri = ('http://www.ada.org/snodent', 'https://www.cms.gov/Medicare/Medicare-Fee-for-Service-Payment/HospitalAcqCond/Coding')
            ]
            let $csid   := $cs/(@id | @ref)
            group by $csid
            return 
                <codeSystem ref="{$csid}">{$cs[last()]/@name, $cs[last()]/@displayName}</codeSystem>
        (: combine results :)
        let $matchingCs     := $matchingCs1 | $matchingCs2
        
        (: get previous stuff not represented in the new stuff as-is so we don't miss anything, convert things that were ref before and v2 and v3 systems to ref :)
        let $matchingVs     :=
            for $o in $previousBBR//valueSet
            let $co := $vss[(@id | @ref) = $o/(@id | @ref)]
            return
                if (empty($co)) then $o else if ($o[@ref]) then <valueSet ref="{$co/(@id | @ref)}">{$co/@name, $co/@displayName}</valueSet> else $co
        
        (: both variables will contain incorrect dupes because HL7 forgot how to work with oids :)
        let $allCodeSystems :=
            for $cs in ($matchingCs | $css[not((@id | @ref) = $matchingCs/@ref)])
            order by $cs/(@id | @ref), $cs/@effectiveDate
            return 
                $cs
        let $allValueSets   :=
            for $vs in ($matchingVs[@ref] | $vss[not(@id = $matchingVs/@ref)])
            order by $vs/(@id | @ref), $vs/@effectiveDate
            return 
                $vs       
        
        let $maxCs          := max($allCodeSystems/@id[starts-with(., $projectId || '.5')]/xs:integer(tokenize(., '\.')[last()]))
        let $maxVs          := max($allValueSets/@id[starts-with(., $projectId || '.11')]/xs:integer(tokenize(., '\.')[last()]))
        let $mappingTableCs := map:merge(
            for $cs at $i in $allCodeSystems
            let $csid  := $cs/(@id | @ref)
            group by $csid
            return
                if ($cs[2]) then
                    if (count(distinct-values($cs/@canonicalUri)) gt 1) then
                        for $uri at $j in distinct-values($cs/@canonicalUri)
                        return
                            map:entry($uri, $projectId || '.5.' || string($maxCs + $i[1] + $j - 1))
                    else ()
                else ()
        )
        let $mappingTableVs := map:merge(
            for $cs at $i in $allValueSets
            let $csid  := $cs/(@id | @ref)
            group by $csid
            return
                if ($cs[2]) then
                    if (count(distinct-values($cs/@canonicalUri)) gt 1) then
                        for $uri at $j in distinct-values($cs/@canonicalUri)
                        return
                            map:entry($uri, $projectId || '.11.' || string($maxVs + $i[1] + $j - 1))
                    else ()
                else ()
        )
        return (
            (:all - rewrite @id|@ref based on mappingTable :)
            for $cs in $allCodeSystems
            let $csid   := ($mappingTableCs?($cs/@canonicalUri), $cs/(@id | @ref))[1]
            order by $csid, $cs/@effectiveDate
            return 
                element {name($cs)} { attribute {name($cs/(@id | @ref))} {$csid}, $cs/(@* except (@id | @ref)), $cs/node() }
            ,
            for $vs in $allValueSets
            let $vsid   := ($mappingTableVs?($vs/@canonicalUri), $vs/(@id | @ref))[1]
            order by $vsid, $vs/@effectiveDate
            return 
                local:rewriteValueSet($vs, $vsid, $mappingTableCs)
            
            (:just matching previous:)
            (:for $o in $matchingCs[not(@ref = preceding-sibling::codeSystem/@ref)]
            order by $o/(@id | @ref), $o/@effectiveDate
            return
                $o
            ,
            for $o in $matchingVs[not(@ref = preceding-sibling::valueSet/@ref)]
            order by $o/(@id | @ref), $o/@effectiveDate
            return
                $o:)
        )
    }
    </terminology>
    <rules/>
    <issues/>
</decor>
)
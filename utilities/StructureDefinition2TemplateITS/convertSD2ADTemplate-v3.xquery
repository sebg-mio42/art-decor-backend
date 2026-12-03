xquery version "3.1";
(: 
 : Test routine to convert all FHIR StructreDefinitions in 4.0 definitions to proper Template ITS + special extension representation for ART-DECOR.
 : Uses adfhirsd:convertFHIRStructureDefinition2TemplateAsProfile in fhir API (api-fhir-structuredefinition.xqm)
 : KH 202306, 202402, 202511
 :)
import module namespace adfhirsd      = "http://art-decor.org/ns/fhir/4.0/structuredefinition" at "../../fhir/4.0/api/api-fhir-structuredefinition.xqm";

declare namespace f = "http://hl7.org/fhir";

(:  process only one :)
let $x := doc("../../fhir-data/4.0/definitions/profiles-resources.xml")/f:Bundle/f:entry/f:resource/f:StructureDefinition[f:id/@value='Immunization']

(:  process all :)
let $x := doc("../../fhir-data/4.0/definitions/profiles-resources.xml")/f:Bundle/f:entry/f:resource/f:StructureDefinition[f:id/@value]
let $oidprefix := "2.16.840.1.113883.3.1937.99.60.10.26."

let $result :=
    for $p at $pos in $x
    let $ct := adfhirsd:convertFHIRStructureDefinition2TemplateAsProfile($p)
    return
        if ($ct) then
        <template>
            {
                attribute { 'id' } { concat($oidprefix, $pos) },
                $ct/@* except $ct/@id,
                $ct/*
            }
        </template>
        else
        <unconverted>
            {
                attribute { 'id' } { concat($oidprefix, $pos) },
                attribute { 'name' } { $p/f:name/@value }
            }
        </unconverted>

return <result>{$result}</result>
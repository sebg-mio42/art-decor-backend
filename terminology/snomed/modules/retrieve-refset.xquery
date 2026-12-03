xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";
import module namespace utillib     = "http://art-decor.org/ns/api/util" at "../../../api/modules/library/util-lib.xqm";
declare option exist:serialize "method=text media-type=text/csv charset=utf-8";

let $refsetId:= request:get-parameter('id','')
let $refsetEffectiveDate:= request:get-parameter('effectiveDate','')
(:
let $refsetId:= '41000146103'
let $refsetEffectiveDate:= '2012-12-03':)

let $refset := collection(concat($setlib:strTerminologyData,'/snomed-refsets/data'))//refset[@id=$refsetId][@effectiveDate=$refsetEffectiveDate]
let $moduleId := $refset/ancestor::refsetProject/moduleDependency/@referencedComponentId

return
(
concat('id','&#9;','effectiveTime','&#9;','active','&#9;','moduleId','&#9;','refsetId','&#9;','referencedComponentId','&#13;&#10;'),
 for $member in $refset/member[@statusCode=('draft','final')]
 let $effectiveTime := concat(substring($member/@effectiveTime,1,4),substring($member/@effectiveTime,6,2),substring($member/@effectiveTime,9,2))
 let $active := if ($member/@statusCode='final') then '1' else ('0')
return
concat($member/@id,'&#9;',$effectiveTime,'&#9;',$active,'&#9;',$moduleId,'&#9;',$refsetId,'&#9;',$member/concept/@conceptId,'&#13;&#10;')
)


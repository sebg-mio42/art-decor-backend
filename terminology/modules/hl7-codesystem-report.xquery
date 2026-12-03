xquery version "3.1";
(:
	Copyright (C) 2026 Art Decor Expert Group art-decor.org
	
	This program is free software; you can redistribute it and/or modify it under the terms of the
	GNU Lesser General Public License as published by the Free Software Foundation; either version
	2.1 of the License, or (at your option) any later version.
	
	This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY;
	without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
	See the GNU Lesser General Public License for more details.
	
	The full text of the license is available at http://www.gnu.org/copyleft/lesser.html
:)
import module namespace setlib    = "http://art-decor.org/ns/api/settings" at "../../api/modules/library/settings-lib.xqm";


let $hl7CodeSystems := collection(concat($setlib:strCodesystemStableData,'/external/hl7intl'))//browsableCodeSystem
let $decorProjects := collection(concat($setlib:strDecorData,'/projects'))//decor

let $codeSystemsInUse :=
   for $codeSystem in $hl7CodeSystems[not(@content='not-present')]
   let $present := collection(concat($setlib:strDecorData,'/projects'))//@codeSystem = $codeSystem/@oid/string()
   return
   if ($present) then
   <codeSystem id="{$codeSystem/@oid/string()}" count="{count($codeSystem//concept)}">{$codeSystem/name[1]/text()}</codeSystem>
   else()


        
    




return
for $usedCodeSystem in $codeSystemsInUse
    let $now                    := substring(xs:string(current-dateTime()), 1, 19)
    let $stamp                  := util:uuid()    
    let $codesystem-report-request   :=   <codesystem-report-request uuid="{$stamp}" codeSystem="{$usedCodeSystem/@id}" codeSystemName="{$usedCodeSystem/text()}" governanceGroup="" governanceGroupName="" project="" projectName="" ancestor="" ancestorName="" on="{$now}" as="{$stamp}" by="admin" language="nl-NL" progress="Added to process queue ..." progress-percentage="0"/>
    let $write                  := xmldb:store($setlib:strDecorScheduledTasks, $usedCodeSystem/@id || '-' || replace($now, '\D', '') || '.xml', $codesystem-report-request)
    let $tt                     := sm:chmod(xs:anyURI($write), 'rw-rw----')
return
$usedCodeSystem
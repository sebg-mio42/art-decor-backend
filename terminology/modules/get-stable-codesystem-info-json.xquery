xquery version "3.1";
(:
	Copyright (C) 2011-2017 Art Decor Expert Group art-decor.org
	
	This program is free software; you can redistribute it and/or modify it under the terms of the
	GNU Lesser General Public License as published by the Free Software Foundation; either version
	2.1 of the License, or (at your option) any later version.
	
	This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY;
	without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
	See the GNU Lesser General Public License for more details.
	
	The full text of the license is available at http://www.gnu.org/copyleft/lesser.html
:)
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../api/modules/library/settings-lib.xqm";

declare namespace output = "http://www.w3.org/2010/xslt-xquery-serialization";
declare option output:method "json";
declare option output:media-type "application/json";



let $codeSystemId := request:get-parameter('codeSystem','')
(:let $codeSystemId :='2.16.840.1.113883.6.96':)
let $codeSystem   := collection($setlib:strCodesystemStableData)//codeSystem[@oid=$codeSystemId]



return
<codeSystem>
{
   $codeSystem/@*,
   $codeSystem/name,
   $codeSystem/language,
   $codeSystem/logo,
   $codeSystem/license
}
</codeSystem>
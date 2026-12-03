xquery version "3.1";
(:
    Copyright (C) 2011-2015 ART-DECOR Expert Group (art-decor.org)
    
    This program is free software; you can redistribute it and/or modify it under the terms of the
    GNU Lesser General Public License as published by the Free Software Foundation; either version
    2.1 of the License, or (at your option) any later version.
    
    This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY;
    without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
    See the GNU Lesser General Public License for more details.
    
    The full text of the license is available at http://www.gnu.org/copyleft/lesser.html
:)
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../api/modules/library/settings-lib.xqm";
import module namespace utillib     = "http://art-decor.org/ns/api/util" at "../../api/modules/library/util-lib.xqm";

let $editedProject := request:get-data()/project
(:let $editedProject :=
<project>
    <author id="1" username="admin" admin="true" authorize="false" edit="false" issues="false">Admin</author>
    <author id="2" username="gerrit" admin="true" authorize="true" edit="true" issues="true">Gerrit Boers</author>
    <author id="3" username="guest" admin="false" authorize="false" edit="false" issues="false">Guest</author>
    <release effectiveDate="2013-12-26" label="december 2013">
        <comment>Optioneel <i>commentaar</i> bij deze release</comment>
    </release>
</project>:)

let $storedProject := collection($setlib:strCodesystemAuthoringData)//project[@abbreviation=$editedProject/@abbreviation]
let $user           := setlib:strCurrentUserName()

let $preparedProject :=
   <project>
   {
   $editedProject/@*,
   $editedProject/author,
   for $release in $editedProject/release
   return
   <release>
   {
   $release/@*,
   for $comment in $release/comment
   return
   utillib:parseNode($comment)
   }
   </release>
   }
   </project>

let $projectUpdate :=
   if ($storedProject/author[@username=$user][@admin='true']) then
       let $update := update value $storedProject with $preparedProject/*
       return
       'OK'
   else('NO PERMISSION')


return
<data-safe>{if ($projectUpdate='OK') then 'true' else 'false'}</data-safe>
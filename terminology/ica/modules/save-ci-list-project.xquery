xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";
import module namespace utillib     = "http://art-decor.org/ns/api/util" at "../../../api/modules/library/util-lib.xqm";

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

let $storedProject  := collection(concat($setlib:strTerminologyData,'/ica-data/meta'))/project
let $user           := setlib:strCurrentUserName()

let $preparedProject :=
   <project>
   {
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
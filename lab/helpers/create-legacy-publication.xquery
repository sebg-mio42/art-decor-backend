xquery version "3.0";

declare namespace request   = "http://exist-db.org/xquery/request";
declare namespace response  = "http://exist-db.org/xquery/response";

import module namespace labterm            = "http://art-decor.org/ns/labterm" at "../api/api-labterm.xqm";

declare function local:setPermission($files as xs:string*) {
    for $file in $files
    let $loc := xs:anyURI(concat($labterm:strLabPublications, '/', $file))
    return 
        (
        sm:chmod($loc,'rwxr-xr--'),
        sm:chown($loc,'admin'),
        sm:chgrp($loc,'lab-admin')
        )
};

let $fullPublicationDate         := '20260902-075731854'


let $publicationFull := concat('labconcepts-full-',$fullPublicationDate,'.xml')
let $publicationSimple := concat('labconcepts-legacy-',$fullPublicationDate,'.xml')
let $publicationFilePath := concat($labterm:strLabPublications, '/', $publicationFull)
let $pub := doc($publicationFilePath)
let $xslt := doc('../resources/simplify-legacy-publication.xsl')
let $simple := transform:transform($pub, $xslt, ())
let $file := xmldb:store($labterm:strLabPublications, $publicationSimple, $simple)
let $do := local:setPermission(($publicationFull, $publicationSimple))
return $file

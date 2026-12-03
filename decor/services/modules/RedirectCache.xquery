xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)

import module namespace prextapi    = "http://art-decor.org/ns/api/project-extract" at "../../../api/modules/project-extract-api.xqm";
import module namespace router      = "http://e-editiones.org/roaster/router";
import module namespace errors      = "http://e-editiones.org/roaster/errors";

let $projectPrefix              := if (request:exists()) then request:get-parameter('prefix',())[string-length()>0][1] else ()

(: redirect to AD3 :)
let $result                 :=
    if (empty($projectPrefix)) then
        error($errors:BAD_REQUEST, 'Parameter prefix is required')
        else (
        prextapi:getProjectExtract(map {
            "parameters": map {
                "project": $projectPrefix,
                "format": 'xml',
                "mode": 'cache'
                }
            }
        )
    )
    
return 
    typeswitch ($result)
    case map() return (
        if (response:exists()) then response:set-status-code(($result?($router:RESPONSE_CODE), 200)[1]) else (),
        $result?($router:RESPONSE_BODY)
    )
    default return $result
       

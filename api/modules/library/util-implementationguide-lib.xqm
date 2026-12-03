xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)

module namespace utilig                 = "http://art-decor.org/ns/api/util-implementationguide";

import module namespace setlib          = "http://art-decor.org/ns/api/settings" at "settings-lib.xqm";

declare function utilig:getImplementationGuide($decor as element(decor)*, $id as xs:string?, $effectiveDate as xs:string?) as element(implementationGuide)* {
    let $results                :=
        if (count($decor) = 1) then
            if (empty($decor/@versionDate)) then 
                collection($setlib:strDecorDataIG)/implementationGuide[@projectId = $decor/project/@id][@id = $id]
            else (
                collection(util:collection-name($decor))/implementationGuide[@projectId = $decor/project/@id][@id = $id]
            )
        else (
            collection($setlib:strDecorDataIG)/implementationGuide[@id = $id]
        )
    return
        if ($effectiveDate castable as xs:dateTime) then 
            $results[@effectiveDate = string(max($results/xs:dateTime(@effectiveDate)))]
        else (
            $results[@effectiveDate = $effectiveDate]
        )        
};

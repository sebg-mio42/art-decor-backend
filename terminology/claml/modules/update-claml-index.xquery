xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
import module namespace claml   = "http://art-decor.org/ns/terminology/claml" at "../api/api-claml.xqm";

claml:createClaMLIndex(request:get-parameter('statusonly', 'false') = 'true')

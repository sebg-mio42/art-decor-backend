xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)

module namespace utilserver             = "http://art-decor.org/ns/api/util-server";

import module namespace setlib          = "http://art-decor.org/ns/api/settings" at "settings-lib.xqm";
import module namespace utillib         = "http://art-decor.org/ns/api/util" at "util-lib.xqm";

import module namespace errors          = "http://e-editiones.org/roaster/errors";

(:~ Return the configured external building block repositories as XML element. Example: 
<externalBuildingBlockRepositories>
    <buildingBlockRepository url="https://art-decor.org/decor/services/" ident="ad1bbr-" type="external" format="decor">
        <name language="en-US">CDA Release 2</name>
        <name language="nl-NL">CDA Release 2</name>
        <name language="de-DE">CDA Release 2</name>
    </buildingBlockRepository>
    <buildingBlockRepository url="https://art-decor.org/decor/services/" ident="ad2bbr-" type="external" format="decor">
        <name language="en-US">HL7 V3 Value Sets</name>
        <name language="nl-NL">HL7v3-waardenlijsten</name>
        <name language="de-DE">HL7 V3 Value Sets</name>
    </buildingBlockRepository>
    <buildingBlockRepository url="https://art-decor.org/decor/services/" ident="ccda-" type="external" format="decor">
        <name language="en-US">Consolidated CDA 1.1</name>
        <name language="nl-NL">Consolidated CDA 1.1</name>
        <name language="de-DE">Consolidated CDA 1.1</name>
    </buildingBlockRepository>
</externalBuildingBlockRepositories>

@return list of configured external building block repositories
@since 2014-03-27
:)
declare function utilserver:getServerExternalRepositories() as element()? {

    let $config                 := doc($setlib:strServerInfo)/server-info/externalBuildingBlockRepositories
    let $art-language           := utillib:getArtLanguages()
    return
        <externalBuildingBlockRepositories>
        {
            for $bbr in $config/buildingBlockRepository
            return
            <buildingBlockRepository>
            {
                $bbr/@*,
                if ($bbr/@format) then () else (attribute format {'decor'}),
                $bbr/name,
                for $lang in $art-language[not(.=$bbr/name/@language)]
                return
                    <name language="{$lang}">{$bbr/name[@language='en-US']/node()}</name>
            }
            </buildingBlockRepository>
        }
        </externalBuildingBlockRepositories>
};

xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
import module namespace setlib = "http://art-decor.org/ns/api/settings" at "xmldb:exist:///db/apps/api/modules/library/settings-lib.xqm";

declare namespace xs = "http://www.w3.org/2001/XMLSchema";
declare namespace xforms = "http://www.w3.org/2002/xforms";

let $registry := collection($setlib:strOidsData)/myoidregistry
return
    <registries>
    {
        (: empty entry, the first one :)
        <registry name="" displayName=""/>
    }
    {
        for $r in $registry
        return
            <registry name="{$r/@name}" displayName="{($r/registry/name/@value)[1]}"/>
    }
    </registries>
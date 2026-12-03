xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";
declare namespace request = "http://exist-db.org/xquery/request";
declare namespace response = "http://exist-db.org/xquery/response";
declare namespace xhtml = "http://www.w3.org/1999/xhtml";
declare namespace f="urn:test";

declare function f:parseNode($textWithMarkup as element()) as element() {
				let $nodeName := name($textWithMarkup)
				return
				element {$nodeName} {
					$textWithMarkup/@language,
					util:parse-html($textWithMarkup)//xhtml:body/text()|util:parse-html($textWithMarkup)//BODY/node()
				}
};


let $request := request:get-data()/issue

(:let $request :=
        <issue id="2.16.840.1.113883.2.4.6.99.1.77.6.5" priority="N" displayName="test" type="RFC">
            <object id="2.16.840.1.113883.2.4.6.99.1.77.2.20000" type="DE" effectiveDate="2010-09-24"/>
            <tracking effectiveDate="2012-01-19T13:36:40.291+01:00" statusCode="open">
                <author id="2">Gerrit Boers</author>
                <desc language="nl-NL">dfbsdfg<b>sadfgdsfg</b>
                    <sub>d</sub>
                </desc>
            </tracking>
        </issue>:)
let $issueId := $request/@id
let $update :=
			<issue id="{$request/@id}" priority="{$request/@priority}" displayName="{$request/@displayName}" type="{$request/@type}">
				{
				for $object in $request/object
					return
					<object id="{$object/@id}" type="{$object/@type}" effectiveDate="{$object/@effectiveDate}"/>
					,
			for $event in $request/tracking|$request/assignment
			order by xs:dateTime($event/@effectiveDate) ascending
			return
			if (name($event)='tracking') then
			<tracking effectiveDate="{$event/@effectiveDate}" statusCode="{$event/@statusCode}">
			{$event/author}
			{
			for $desc in $event/desc
			return
			f:parseNode($desc)
			}
			</tracking>
			else if (name($event)='assignment') then
			<assignment to="{$event/@to}" name="{$event/@name}" effectiveDate="{$event/@effectiveDate}">
			{$event/author}
			{
			for $desc in $event/desc
			return
			f:parseNode($desc)
			}
			</assignment>
			else()
				}
			</issue>
return
<response>
{update replace collection(concat($setlib:strTerminologyData,'/ica-data/meta'))//issue[@id=$issueId] with $update}
</response>
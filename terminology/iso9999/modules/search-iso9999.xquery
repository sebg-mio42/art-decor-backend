xquery version "3.1";
(:
    ART-DECOR® STANDARD COPYRIGHT AND LICENSE NOTE
    Copyright © ART-DECOR Expert Group and ART-DECOR Open Tools GmbH
    see https://docs.art-decor.org/copyright and https://docs.art-decor.org/licenses

    This file is part of the ART-DECOR® tools suite.
:)
import module namespace setlib      = "http://art-decor.org/ns/api/settings" at "../../../api/modules/library/settings-lib.xqm";
let $searchString :=util:unescape-uri(request:get-parameter('string',('')),'UTF-8')
let $searchTerms := tokenize($searchString,'\s')
let $language := request:get-parameter('lang',('nl-NL'))
(:let $language := 'en-US':)
let $validSearch := if (matches($searchString,'^[a-z|0-9]') and string-length($searchString)>2 and string-length($searchString)<40) then
										xs:boolean('true')
										else if (matches($searchString,'^[A-Z]') and string-length($searchString)>1 and string-length($searchString)<40) then
										xs:boolean('true')
										else(xs:boolean('false'))
(:let $searchTerms := tokenize('ast','\s'):)
let $maxResults := xs:integer('50')
let $options := 
							<options>
								<filter-rewrite>yes</filter-rewrite>
								<leading-wildcard>yes</leading-wildcard>
							</options>
let $query := <query>
    						<bool>
    						{
    							for $term in $searchTerms
    							return
									if (matches($term,'^[a-z|0-9]')) then
    								<wildcard occur="must">{concat('*',$term,'*')}</wildcard>
    							else if (matches($term,'^[A-Z]')) then
    								<term occur="must">{lower-case($term)}</term>
    							else()
    						}
    					</bool>
  					</query>

let $result := if ($validSearch) then 
								collection(concat($setlib:strTerminologyData,'/iso9999-data/concepts'))//title[ft:query(.,$query,$options)]
								else(<result current="0" count="0"/>)
let $count := count($result)
let $current := if ($count>$maxResults) then
									$maxResults
									else($count)
let $concepts := for $concept in $result
					order by xs:integer($concept/@count),xs:integer($concept/@length)
					return
					$concept
return
<result current="{$current}" count="{$count}">
{
for $result in subsequence($concepts,1,$maxResults)
return
<title code="{$result/../@code}" count="{$result/@count}" length="{$result/@length}">{$result/text()}</title>
}
</result>
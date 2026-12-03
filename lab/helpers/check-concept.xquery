xquery version "3.0";
import module namespace labterm    = "http://art-decor.org/ns/labterm" at "../api/api-labterm.xqm";

let $loincId := '24336-0'
return labterm:checkConcept($loincId, 'nl-NL')
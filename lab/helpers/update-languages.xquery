xquery version "3.0";
import module namespace art             = "http://art-decor.org/ns/art" at "../../art/modules/art-decor.xqm";

try { art:saveFormResources('lab',art:mergeLocalLanguageUpdates('lab')) } catch * {()}
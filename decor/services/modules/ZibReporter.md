# Install

Install in /db/apps/decor/zibreporter (create collectyion if needed)

Make zibreporter.xquery executable in eXide

Add this in /db/apps/decor/services/controller.xql before the final `else`

```xquery
    else if (lower-case($exist:resource) = lower-case('ZibReporter')) then
            <dispatch xmlns="http://exist.sourceforge.net/NS/exist">
                <forward url="{$exist:controller}/../zibreporter/zibreporter.xquery"/>
            </dispatch>
```

Run at least once **as dba** to generate underlying data using:

`https://decor.nictiz.nl/decor/services/ZibReporter?generate=true`

If you do this in eXide, change the default value for parameter generate to 'true' (around line 129) 
- **do not save this setting!**

```xquery
let $generate           := if (request:exists()) then request:get-parameter('generate', 'true') else ('true')
```

Consider scheduling creation
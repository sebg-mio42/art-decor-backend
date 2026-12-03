# Updating the HL7 OID Registry

## Export the latest OID Registry data from the source
- http://www.hl7.org/oid/index.cfm
- Choose Ad-Hoc Reporting and log in when asked
- After log in you should be taken to https://www.hl7.org/oid/reports.cfm?action=form
- Select all OID Types, Columns and Statuses
- Select XMl as output format
- Click Report on OIDs

![HL7 Org OID Export Tool](documentation/img/export_screen.jpg "HL7 Org OID Export Tool")

- After about 30 seconds you'll have a download called "OID_Report.xml"
- Move this to [art-decor-backend-repo]/utilities/HL7_OIDExports as OID_Report-yyyymmddhhmmss.xml

## Convert export with integrated uris - macOS
From here is it OS specific. Tested to work with macOS Terminal

- Set jarPath environment variable pointing to Saxon 9 or up, e.g. `export jarPath=~/Development/GitHub/Nictiz/YATC-tools/saxon/saxon.jar`
- Run `./convert.sh HL7_OIDExports/OID_Report-yyyymmddhhmmss.xml`
- After about 2-3 minutes you should have your new hl7org-oids.xml
- Normal output:

```
ahenket@mbp-2 hl7-oid-registry % ./convert.sh HL7_OID_Exports/OID_Report-20250819082400.xml
Retrieving R4 UTG package from https://terminology.hl7.org/hl7.terminology.r4.tgz
  % Total    % Received % Xferd  Average Speed   Time    Time     Time  Current
                                 Dload  Upload   Total   Spent    Left  Speed
100 4900k  100 4900k    0     0  3577k      0  0:00:01  0:00:01 --:--:-- 3579k
Extracting R4 UTG package
    Extracted version: "6.5.0"
Creating Bundle.json from R4 UTG contents
Converting Bundle.json into utg-R4.xml
Building OID/URI mapping file
Building from HL7_OID_Exports/OID_Report-20250819082400.xml
Checking hl7org-oids.xml ...
hl7org-oids.xml validates
    OID Export contains              21444 unique entries
    OID / URI mapping contains       5345 unique entries
    OID Registry contains            24504 unique entries
    Previous OID Registry contains   0 unique entries
    New OID Registry is missing      0 entries compared to the old OID Registry
                        and has      0 different entries for the same uris compared to the old OID Registry
                        and has      7 entries with more than 1 preferred entry for DSTU2
                                     1.2.840.10008.2.16.4
                                         http://dicom.nema.org/resources/ontology/DCM
                                         http://nema.org/dicom/dicm
                                     2.16.840.1.113883.18.356
                                         http://hl7.org/fhir/v2/0550
                                         http://hl7.org/fhir/v2/0552
                                     2.16.840.1.113883.6.103
                                         http://hl7.org/fhir/sid/icd-9-cm
                                         http://hl7.org/fhir/sid/icd-9-cm/diagnosis
                                     2.16.840.1.113883.6.104
                                         http://hl7.org/fhir/sid/icd-9-cm
                                         http://hl7.org/fhir/sid/icd-9-cm/procedure
                                     2.16.840.1.113883.6.280
                                         http://www.ncbi.nlm.nih.gov/nuccore
                                         http://www.ncbi.nlm.nih.gov/refseq
                                     2.16.840.1.113883.6.282
                                         http://varnomen.hgvs.org/
                                         http://www.hgvs.org/mutnomen
                                     2.16.840.1.113883.6.4
                                         http://www.cms.gov/Medicare/Coding/ICD10/index.html
                                         http://www.icd10data.com/icd10pcs
                        and has      5 entries with more than 1 preferred entry for STU3
                                     2.16.840.1.113883.6.103
                                         http://hl7.org/fhir/sid/icd-9-cm
                                         http://hl7.org/fhir/sid/icd-9-cm/diagnosis
                                     2.16.840.1.113883.6.104
                                         http://hl7.org/fhir/sid/icd-9-cm
                                         http://hl7.org/fhir/sid/icd-9-cm/procedure
                                     2.16.840.1.113883.6.280
                                         http://www.ncbi.nlm.nih.gov/nuccore
                                         http://www.ncbi.nlm.nih.gov/refseq
                                     2.16.840.1.113883.6.282
                                         http://varnomen.hgvs.org/
                                         http://www.hgvs.org/mutnomen
                                     2.16.840.1.113883.6.4
                                         http://www.cms.gov/Medicare/Coding/ICD10/index.html
                                         http://www.icd10data.com/icd10pcs
                        and has      19 entries with more than 1 preferred entry for R4
                                     1.0.4217
                                         http://terminology.hl7.org/CodeSystem/iso4217
                                         urn:iso:std:iso:4217
                                     2.16.840.1.113883.1.18
                                         http://terminology.hl7.org/CodeSystem/triggerEventID
                                         http://terminology.hl7.org/CodeSystem/v3-triggerEventID
                                     2.16.840.1.113883.18.220
                                         http://terminology.hl7.org/CodeSystem/v2-0360
                                         http://terminology.hl7.org/CodeSystem/v2-0360|2.7
                                     2.16.840.1.113883.18.242
                                         http://terminology.hl7.org/CodeSystem/v2-0391
                                         http://terminology.hl7.org/CodeSystem/v2-0391|2.6
                                     2.16.840.1.113883.18.347
                                         http://terminology.hl7.org/CodeSystem/v2-0136
                                         http://terminology.hl7.org/CodeSystem/v2-0532
                                     2.16.840.1.113883.18.8
                                         http://terminology.hl7.org/CodeSystem/v2-0006
                                         http://terminology.hl7.org/CodeSystem/v2-0006|2.4
                                     2.16.840.1.113883.21.452
                                         http://terminology.hl7.org/ValueSet/v2-0567
                                         http://terminology.hl7.org/ValueSet/v2-0929
                                     2.16.840.1.113883.21.453
                                         http://terminology.hl7.org/ValueSet/v2-0568
                                         http://terminology.hl7.org/ValueSet/v2-0930
                                     2.16.840.1.113883.6.10
                                         http://www.iana.org/assignments/media-types
                                         urn:ietf:bcp:13
                                     2.16.840.1.113883.6.103
                                         http://hl7.org/fhir/sid/icd-9-cm
                                         http://hl7.org/fhir/sid/icd-9-cm/diagnosis
                                     2.16.840.1.113883.6.104
                                         http://hl7.org/fhir/sid/icd-9-cm
                                         http://hl7.org/fhir/sid/icd-9-cm/procedure
                                     2.16.840.1.113883.6.13
                                         http://ada.org/cdt
                                         http://www.ada.org/cdt
                                     2.16.840.1.113883.6.254
                                         http://hl7.org/fhir/sid/icf
                                         http://hl7.org/fhir/sid/icf-nl
                                     2.16.840.1.113883.6.256
                                         http://radlex.org
                                         http://www.radlex.org
                                     2.16.840.1.113883.6.280
                                         http://www.ncbi.nlm.nih.gov/nuccore
                                         http://www.ncbi.nlm.nih.gov/refseq
                                     2.16.840.1.113883.6.282
                                         http://varnomen.hgvs.org
                                         http://varnomen.hgvs.org/
                                     2.16.840.1.113883.6.301.5
                                         http://www.nubc.org/patient-discharge
                                         https://www.nubc.org/CodeSystem/PatDischargeStatus
                                     2.16.840.1.113883.6.4
                                         http://www.cms.gov/Medicare/Coding/ICD10
                                         http://www.cms.gov/Medicare/Coding/ICD10/index.html
                                         http://www.icd10data.com/icd10pcs
                                     2.16.840.1.113883.6.93
                                         http://terminology.hl7.org/CodeSystem/FIPS64
                                         https://www.census.gov/geo/reference/
```

So yes this means that there still weird stuff going on and HL7 has work to do. Reported in part on Zulip for as far as R4 goes. DSTU2/STU3 are not worth the bother given the edge case usage of both the version of FHIR and the uris involved.

## Replace existing OID Registry with generated OID Registry

Final step ... copy result file into tools/oid-data/hl7-org/data and update the build.xml version number for the registry. Commit. 
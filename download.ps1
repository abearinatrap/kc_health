$ErrorActionPreference = "Stop"

$base = "https://services.arcgis.com/Ej0PsM5Aw677QF1W/arcgis/rest/services/EPL_BusinessPoint/FeatureServer"
$names = @("facilities", "inspections", "violations")

for ($layer = 0; $layer -le 2; $layer++) {
    $idResponse = Invoke-RestMethod -Method Post `
        -Uri "$base/$layer/query" `
        -Body @{
            f             = "json"
            where         = "1=1"
            returnIdsOnly = "true"
        }

    $ids = $idResponse.objectIds
    $rows = [System.Collections.Generic.List[object]]::new()

    for ($offset = 0; $offset -lt $ids.Count; $offset += 500) {
        $end = [Math]::Min($offset + 499, $ids.Count - 1)
        $batch = $ids[$offset..$end] -join ","

        $response = Invoke-RestMethod -Method Post `
            -Uri "$base/$layer/query" `
            -Body @{
                f              = "json"
                objectIds      = $batch
                outFields      = "*"
                returnGeometry = "false"
            }

        foreach ($feature in $response.features) {
            $rows.Add($feature.attributes)
        }
    }

    $output = Join-Path $PSScriptRoot "$($names[$layer]).csv"
    $rows | Export-Csv $output -NoTypeInformation -Encoding utf8
    Write-Host "$($names[$layer]): $($rows.Count) records"
}

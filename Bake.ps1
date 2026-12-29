param(
    [switch]$SoldierOnly,
    [string]$Godot = "godot",
    [string]$Generator = "$PSScriptRoot/../Godot-3d-mech-generator"
)
$ErrorActionPreference = "Stop"
$generatorPath = (Resolve-Path $Generator).Path
$root = $PSScriptRoot.Replace('\','/')
$output = ".godot/riftwatch-" + [guid]::NewGuid().ToString("N")
$cache = "$generatorPath/$output"
New-Item -ItemType Directory -Path $cache | Out-Null
$roster = Get-Content "$root/roster.json" -Raw | ConvertFrom-Json
$options = Get-Content "$root/options.json" -Raw | ConvertFrom-Json
$ids = @("Marine")
if (!$SoldierOnly) { $ids += "Drone","Spitter","Brute" }
foreach ($group in "soldier","aliens") {
    if ($group -eq "aliens" -and $SoldierOnly) { continue }
    $actors = @($roster | Where-Object { ($_.id -eq "Marine") -eq ($group -eq "soldier") })
    $options.passes = @()
    if ($group -eq "soldier") { $options.passes = @("upper","lower") }
    ConvertTo-Json -InputObject $actors -Depth 30 | Set-Content "$cache/$group.json" -Encoding utf8NoBOM
    ConvertTo-Json -InputObject $options | Set-Content "$cache/$group-options.json" -Encoding utf8NoBOM
    & $Godot --path $generatorPath --disable-vsync --script res://addons/character_forge/generate.gd -- "res://$output/$group.json" "res://$output" --sprites "res://$output/$group-options.json" | Out-Host
    if ($LASTEXITCODE -ne 0) { throw "Sprite rendering failed." }
}
$files = foreach ($id in $ids) {
    $item = Get-Item -LiteralPath "$generatorPath/$output/$id.zip"
    if (!$item.Length) { throw "Empty sprite archive for $id" }
    $item
}
$files | Copy-Item -Destination "$root/sprites"
Write-Host "Updated sprites. Source archives remain in $generatorPath/$output"

if ($SoldierOnly) { return }
& $Godot --headless --path $generatorPath --script "$root/export_models.gd" -- "$root" | Out-Host
if ($LASTEXITCODE -ne 0) { throw "3D export failed." }
Write-Host "Updated the four animated 3D models."


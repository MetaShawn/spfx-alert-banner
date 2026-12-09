#------------------------------------------------------
# CONFIGURATION - update these values before running
# Real values can go in scripts/config.local.ps1 (gitignored);
# anything set there overrides the placeholders below.
#------------------------------------------------------
$TenantURL     = "https://yourtenant.sharepoint.com"
$ListSiteURL   = "https://yourtenant.sharepoint.com/sites/announcements"   # site that holds the Alerts list
$TargetSiteURL = "https://yourtenant.sharepoint.com/sites/yoursite"        # used when $Scope = "Site"
$ClientId      = "00000000-0000-0000-0000-000000000000"                    # your PnP PowerShell app registration
$ListTitle     = "Alerts"
$CacheMinutes  = 5
$Scope         = "Site"    # "Site" = one site collection (custom action); "Tenant" = Tenant Wide Extensions list
$UploadPackage = $true     # Set to $false to only change activation
$Deactivate    = $false    # Site: removes the custom action. Tenant: sets the entry to Disabled.
$TestRun       = $true     # Set to $false to upload, publish and activate

$ComponentId   = "9422173a-43f2-420c-9bdc-e7afa1732e93"   # from AlertBannerApplicationCustomizer.manifest.json
$EntryTitle    = "Alert Banner"
$Location      = "ClientSideExtension.ApplicationCustomizer"
$PackagePath   = Join-Path $PSScriptRoot "..\sharepoint\solution\alert-banner.sppkg"

$LocalConfig = Join-Path $PSScriptRoot "config.local.ps1"
If (Test-Path $LocalConfig) { . $LocalConfig }

#------------------------------------------------------
# CONNECT
#------------------------------------------------------
Import-Module PnP.PowerShell -ErrorAction Stop
Connect-PnPOnline -Url $TenantURL -Interactive -ClientId $ClientId -ErrorAction Stop

#------------------------------------------------------
# MAIN LOGIC
#------------------------------------------------------
Try {
    If ($TestRun) { Write-Host "TEST RUN - no changes will be made." -ForegroundColor Yellow }
    If ($Scope -notin @("Site","Tenant")) { Throw "`$Scope must be 'Site' or 'Tenant' (got '$Scope')." }

    $Properties = @{ listSiteUrl = $ListSiteURL; listTitle = $ListTitle; cacheMinutes = $CacheMinutes } | ConvertTo-Json -Compress
    Write-Host "Scope: $Scope   Properties: $Properties" -ForegroundColor Gray

    $CatalogURL = Get-PnPTenantAppCatalogUrl -ErrorAction Stop
    If (-not $CatalogURL) { Throw "No tenant app catalog found. Create one: SharePoint admin center > More features > Apps > Open." }
    Write-Host "App catalog: $CatalogURL" -ForegroundColor Gray

    #--- 1. Package ---------------------------------------
    If ($UploadPackage -and -not $Deactivate) {
        If (-not (Test-Path $PackagePath)) { Throw "Package not found: $PackagePath - run 'npm run build' first." }
        $Pkg = Get-Item $PackagePath
        Write-Host ("Package: {0} ({1:N0} KB, built {2})" -f $Pkg.Name, ($Pkg.Length / 1KB), $Pkg.LastWriteTime) -ForegroundColor Gray

        $Existing = Get-PnPApp -Scope Tenant -ErrorAction SilentlyContinue | Where-Object { $_.Title -like "*alert-banner*" }
        If ($Existing) { Write-Host "Currently deployed: $($Existing.Title) v$($Existing.InstalledVersion)" -ForegroundColor Gray }

        If (-not $TestRun) {
            $App = Add-PnPApp -Path $PackagePath -Scope Tenant -Publish -SkipFeatureDeployment -Overwrite -ErrorAction Stop
            Write-Host "Uploaded and published: $($App.Title) ($($App.Id))" -ForegroundColor Green
        } Else {
            Write-Host "[TEST] Would upload $($Pkg.Name) to $CatalogURL and publish it tenant-wide" -ForegroundColor Cyan
        }
    }

    #--- 2. Activation ------------------------------------
    If ($Scope -eq "Site") {
        Connect-PnPOnline -Url $TargetSiteURL -Interactive -ClientId $ClientId -ErrorAction Stop
        $Current = Get-PnPApplicationCustomizer -Scope Site -ClientSideComponentId $ComponentId -ErrorAction SilentlyContinue
        Write-Host "Target site: $TargetSiteURL (currently active: $([bool]$Current))" -ForegroundColor Gray

        If (-not $TestRun) {
            # Remove-then-add so changed properties always take effect
            If ($Current) {
                Remove-PnPApplicationCustomizer -Scope Site -ClientSideComponentId $ComponentId -Force -ErrorAction Stop
                Write-Host "Removed existing custom action" -ForegroundColor Green
            }
            If (-not $Deactivate) {
                Add-PnPApplicationCustomizer -Title $EntryTitle -ClientSideComponentId $ComponentId `
                    -ClientSideComponentProperties $Properties -Scope Site -ErrorAction Stop | Out-Null
                Write-Host "Activated on $TargetSiteURL" -ForegroundColor Green
            }
        } Else {
            If ($Deactivate) { Write-Host "[TEST] Would remove the custom action from $TargetSiteURL" -ForegroundColor Cyan }
            Else             { Write-Host "[TEST] Would (re)add the custom action on $TargetSiteURL" -ForegroundColor Cyan }
        }
    } Else {
        Connect-PnPOnline -Url $CatalogURL -Interactive -ClientId $ClientId -ErrorAction Stop
        $TweList = Get-PnPList -Identity "Lists/TenantWideExtensions" -ErrorAction Stop

        # Fail early if the internal field names differ from what this script expects
        $Expected = "TenantWideExtensionComponentId","TenantWideExtensionComponentProperties","TenantWideExtensionLocation","TenantWideExtensionDisabled","TenantWideExtensionSequence"
        $Missing  = $Expected | Where-Object { -not (Get-PnPField -List $TweList -Identity $_ -ErrorAction SilentlyContinue) }
        If ($Missing) { Throw "Tenant Wide Extensions list is missing expected fields: $($Missing -join ', ')" }

        $Entry = Get-PnPListItem -List $TweList -PageSize 500 -ErrorAction Stop |
                 Where-Object { "$($_['TenantWideExtensionComponentId'])" -eq $ComponentId } | Select-Object -First 1
        Write-Host "Tenant Wide Extensions entry: $(If ($Entry) { "ID $($Entry.Id)" } Else { 'none' })" -ForegroundColor Gray

        $Values = @{
            Title                                  = $EntryTitle
            TenantWideExtensionComponentId         = $ComponentId
            TenantWideExtensionComponentProperties = $Properties
            TenantWideExtensionLocation            = $Location
            TenantWideExtensionSequence            = 100
            TenantWideExtensionDisabled            = [bool]$Deactivate
        }

        If (-not $TestRun) {
            If ($Entry) {
                Set-PnPListItem -List $TweList -Identity $Entry.Id -Values $Values -ErrorAction Stop | Out-Null
                Write-Host "Updated entry $($Entry.Id) (Disabled = $([bool]$Deactivate))" -ForegroundColor Green
            } ElseIf (-not $Deactivate) {
                Add-PnPListItem -List $TweList -Values $Values -ErrorAction Stop | Out-Null
                Write-Host "Added Tenant Wide Extensions entry" -ForegroundColor Green
            }
            Write-Host "Allow up to 20 minutes for tenant-wide changes to appear." -ForegroundColor Yellow
        } Else {
            Write-Host "[TEST] Would $(If ($Entry) { 'update' } Else { 'add' }) the Tenant Wide Extensions entry (Disabled = $([bool]$Deactivate))" -ForegroundColor Cyan
        }
    }

} Catch {
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
} Finally {
    Disconnect-PnPOnline
}

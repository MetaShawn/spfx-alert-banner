#------------------------------------------------------
# CONFIGURATION - update these values before running
# Real values can go in scripts/config.local.ps1 (gitignored);
# anything set there overrides the placeholders below.
#------------------------------------------------------
$ListSiteURL   = "https://yourtenant.sharepoint.com/sites/announcements"
$ClientId      = "00000000-0000-0000-0000-000000000000"   # your PnP PowerShell app registration
$ListName      = "Alerts"
$AddSampleItem = $true     # Adds one Info alert so the banner has something to show
$TestRun       = $true     # Set to $false to execute write operations

$LocalConfig = Join-Path $PSScriptRoot "config.local.ps1"
If (Test-Path $LocalConfig) { . $LocalConfig }

#------------------------------------------------------
# CONNECT
#------------------------------------------------------
Import-Module PnP.PowerShell -ErrorAction Stop
Connect-PnPOnline -Url $ListSiteURL -Interactive -ClientId $ClientId -ErrorAction Stop

#------------------------------------------------------
# MAIN LOGIC
#------------------------------------------------------
Try {
    If ($TestRun) { Write-Host "TEST RUN - no changes will be made." -ForegroundColor Yellow }

    $Web = Get-PnPWeb -ErrorAction Stop
    Write-Host "Connected to: $($Web.Title) ($ListSiteURL)" -ForegroundColor Gray

    $Existing = Get-PnPList -Identity $ListName -ErrorAction SilentlyContinue
    If ($Existing) { Write-Host "List '$ListName' already exists - missing fields will be added." -ForegroundColor Yellow }

    # Internal names must match src/services/AlertService.ts
    $Fields = @(
        @{ Name = "AlertMessage";  Display = "Message";  Type = "Note" },
        @{ Name = "AlertSeverity"; Display = "Severity"; Type = "Choice"; Choices = @("Info","Warning","Critical") },
        @{ Name = "AlertStart";    Display = "Start";    Type = "DateTime" },
        @{ Name = "AlertEnd";      Display = "End";      Type = "DateTime" },
        @{ Name = "AlertLink";     Display = "Link";     Type = "URL" },
        @{ Name = "AlertActive";   Display = "Active";   Type = "Boolean" }
    )

    If (-not $TestRun) {
        If (-not $Existing) {
            New-PnPList -Title $ListName -Template GenericList -OnQuickLaunch -ErrorAction Stop | Out-Null
            Write-Host "Created list $ListName" -ForegroundColor Green
        }

        ForEach ($F in $Fields) {
            If (Get-PnPField -List $ListName -Identity $F.Name -ErrorAction SilentlyContinue) {
                Write-Host "Field $($F.Name) already exists" -ForegroundColor Gray
                Continue
            }
            If ($F.Choices) {
                Add-PnPField -List $ListName -InternalName $F.Name -DisplayName $F.Display -Type Choice -Choices $F.Choices -AddToDefaultView -ErrorAction Stop | Out-Null
            } Else {
                Add-PnPField -List $ListName -InternalName $F.Name -DisplayName $F.Display -Type $F.Type -AddToDefaultView -ErrorAction Stop | Out-Null
            }
            Write-Host "Added field $($F.Name)" -ForegroundColor Green
        }

        Set-PnPField -List $ListName -Identity "AlertSeverity" -Values @{ DefaultValue = "Info" } -ErrorAction Stop
        Set-PnPField -List $ListName -Identity "AlertActive"   -Values @{ DefaultValue = "1" }    -ErrorAction Stop
        Set-PnPField -List $ListName -Identity "AlertMessage"  -Values @{ RichText = $false }     -ErrorAction Stop  # banner renders plain text
        Set-PnPField -List $ListName -Identity "AlertActive"   -Values @{ Indexed = $true }       -ErrorAction Stop
        Write-Host "Set defaults, plain-text Message, indexed Active" -ForegroundColor Green

        If ($AddSampleItem -and -not (Get-PnPListItem -List $ListName -PageSize 1 -ErrorAction Stop)) {
            Add-PnPListItem -List $ListName -Values @{
                Title         = "Welcome"
                AlertMessage  = "The alert banner is working. Edit or deactivate this item in the Alerts list."
                AlertSeverity = "Info"
                AlertActive   = $true
            } -ErrorAction Stop | Out-Null
            Write-Host "Added sample alert" -ForegroundColor Green
        }
    } Else {
        If (-not $Existing) { Write-Host "[TEST] Would create list $ListName" -ForegroundColor Cyan }
        ForEach ($F in $Fields) { Write-Host "[TEST] Would ensure field $($F.Name) ($($F.Type))" -ForegroundColor Cyan }
        Write-Host "[TEST] Would set defaults (Severity=Info, Active=Yes), plain-text Message, index AlertActive" -ForegroundColor Cyan
        If ($AddSampleItem) { Write-Host "[TEST] Would add a sample alert if the list is empty" -ForegroundColor Cyan }
    }

    Write-Host "Reminder: every user who should see the banner needs read access to this site." -ForegroundColor Yellow

} Catch {
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
} Finally {
    Disconnect-PnPOnline
}

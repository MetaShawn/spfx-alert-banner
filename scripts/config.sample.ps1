# Copy this file to config.local.ps1 and fill in your values.
# config.local.ps1 is gitignored; both scripts load it automatically.
$TenantURL     = "https://yourtenant.sharepoint.com"
$ListSiteURL   = "https://yourtenant.sharepoint.com/sites/announcements"   # site that holds the Alerts list
$TargetSiteURL = "https://yourtenant.sharepoint.com/sites/yoursite"        # used when $Scope = "Site"
$ClientId      = "00000000-0000-0000-0000-000000000000"                    # your PnP PowerShell app registration
# $Scope   = "Tenant"   # "Site" (default) or "Tenant"
# $TestRun = $false     # uncomment to run live by default

# Alert Banner

## Summary

An SPFx Application Customizer that shows active announcements at the top of every modern SharePoint page. Alerts are items in an **Alerts** list on one central site; content owners manage them there, with no deployment involved. The extension can be activated on a single site for testing, or tenant-wide through the app catalog's Tenant Wide Extensions list.

Lab and portfolio project.

## Stack

| | Version |
| --- | --- |
| SharePoint Framework | 1.24.2 (Heft toolchain) |
| Node.js | 26 LTS |
| TypeScript | 5.8 |
| React | 18.3.1 (`createRoot`) |
| PnPjs | 4.23.0 |
| Fluent UI | v8 (`MessageBar`) |
| PnP.PowerShell | provisioning and deployment scripts |

## Features

- **Three severity levels.** Info, Warning and Critical map to Fluent UI `MessageBar` types. Critical alerts sort first, then newest first.
- **Scheduling.** Optional Start and End date/times. The window is checked on every render, so alerts appear and expire during SharePoint's in-place navigation without a full reload.
- **Optional link.** A hyperlink column; its description becomes the link text, with "Read more" as the fallback.
- **One central list.** The extension reads the list cross-site from wherever it runs.
- **Short session cache.** Results are cached in `sessionStorage` for `cacheMinutes` (default 5), so a tenant-wide extension doesn't query the list on every page load.
- **Switchable activation.** The deploy script activates per site (custom action) or tenant-wide (Tenant Wide Extensions list) with one variable.

## Structure

```
src/
  extensions/alertBanner/
    AlertBannerApplicationCustomizer.ts   Placeholder lifecycle, React root, navigation events
    components/AlertBanner.tsx            Renders the MessageBars
    loc/                                  Strings
  models/Alert.ts                         IAlert, severity ranking, isLive()
  services/AlertService.ts                PnPjs cross-site query and session cache
scripts/
  Provision-AlertsList.ps1                Creates the Alerts list and its fields
  Deploy-AlertBanner.ps1                  Uploads the package and activates (Site or Tenant)
  config.sample.ps1                       Template for config.local.ps1
```

## Prerequisites

- Node.js 22.14+, 24 or 26 (26 LTS recommended for SPFx 1.24)
- A SharePoint Online tenant with a tenant app catalog
- A site to hold the Alerts list (a communication site such as `/sites/announcements` works well)
- [PnP.PowerShell](https://pnp.github.io/powershell/) and your own Entra app registration for it (used as `$ClientId`)
- SharePoint admin rights for tenant-wide activation

## Setup

1. **Install**

   ```powershell
   git clone https://github.com/MetaShawn/spfx-alert-banner.git
   cd spfx-alert-banner
   npm install
   ```

2. **Configure the scripts.** Copy `scripts/config.sample.ps1` to `scripts/config.local.ps1` and fill in your values. The file is gitignored and both scripts load it automatically.

3. **Provision the list.** Run `scripts/Provision-AlertsList.ps1`. `$TestRun` defaults to `$true`, so the first run only previews.

4. **Grant read access.** Everyone who should see the banner needs read access to the alerts site. For a tenant-wide banner, add **Everyone except external users** to the site's Visitors group.

5. **Build**

   ```powershell
   npm run build
   ```

   This writes `sharepoint/solution/alert-banner.sppkg`.

6. **Deploy and activate.** Run `scripts/Deploy-AlertBanner.ps1`, starting with `$Scope = "Site"` against a test site. Switch to `"Tenant"` when you're ready. Tenant-wide changes can take up to 20 minutes to appear.

### Local debugging

Set `pageUrl` and `properties.listSiteUrl` in `config/serve.json` (and the URL in `.vscode/launch.json` if you debug from VS Code), run `npm start`, and choose **Load debug scripts** on the page. `cacheMinutes` is 0 in the debug configuration so list edits show on reload. The SharePoint Online workbench was retired on December 1, 2026, and extensions were never supported there.

## Configuration

### Component properties

Set through `ClientSideComponentProperties`; the deploy script builds them from its variables.

| Property | Default | Purpose |
| --- | --- | --- |
| `listSiteUrl` | none (required) | Site holding the list. Server-relative or absolute |
| `listTitle` | `Alerts` | List title |
| `cacheMinutes` | `5` | `sessionStorage` cache lifetime; `0` disables it |

### List schema

| Internal name | Type | Notes |
| --- | --- | --- |
| `Title` | Text | Built-in. Shown in bold |
| `AlertMessage` | Note | Plain text |
| `AlertSeverity` | Choice | Info, Warning, Critical. Default: Info |
| `AlertStart` | DateTime | Optional. Hidden before this time |
| `AlertEnd` | DateTime | Optional. Hidden from this time |
| `AlertLink` | URL | Optional. Description is the link text |
| `AlertActive` | Boolean | Default: Yes. Indexed; the only server-side filter |

The choice values must match the `AlertSeverity` type in `src/models/Alert.ts`. Change them in both places.

### Deploy script switches

| Variable | Values | Effect |
| --- | --- | --- |
| `$Scope` | `Site`, `Tenant` | Custom action on `$TargetSiteURL`, or an entry in the Tenant Wide Extensions list |
| `$UploadPackage` | `$true`, `$false` | Skip the upload to only change activation or properties |
| `$Deactivate` | `$true`, `$false` | Site: removes the custom action. Tenant: sets the entry to Disabled |

## Updating

Bump `version` in `config/package-solution.json`, run `npm run build`, then the deploy script again. Activation is unaffected by a package upgrade.

## Known limitations

- **No access, no banner.** Users without read access to the alerts site get a 403, which the extension logs and otherwise ignores.
- **The cache delays edits.** A new or changed alert can take up to `cacheMinutes` to appear for someone who already loaded a page in that browser session.
- **At most 20 active alerts are read.** Inactive items aren't fetched; expired-but-active items still count toward the 20, so set them inactive or delete them.
- **Not dismissible.** Every live alert shows on every page.
- **Classic pages aren't covered.** Application Customizers only run on modern pages.

## Version history

| Version | Date | Comments |
| --- | --- | --- |
| 1.0.0.0 | December 9, 2026 | Initial scaffold: banner, list provisioning, Site/Tenant deploy script |

## Disclaimer

**THIS CODE IS PROVIDED _AS IS_ WITHOUT WARRANTY OF ANY KIND, EITHER EXPRESS OR IMPLIED, INCLUDING ANY IMPLIED WARRANTIES OF FITNESS FOR A PARTICULAR PURPOSE, MERCHANTABILITY, OR NON-INFRINGEMENT.**

## References

- [Build your first SharePoint Framework Extension](https://learn.microsoft.com/sharepoint/dev/spfx/extensions/get-started/build-a-hello-world-extension)
- [Use page placeholders from Application Customizer](https://learn.microsoft.com/sharepoint/dev/spfx/extensions/get-started/using-page-placeholder-with-extensions)
- [Tenant-wide deployment of SharePoint Framework extensions](https://learn.microsoft.com/sharepoint/dev/spfx/extensions/basics/tenant-wide-deployment-extensions)
- [Debug SPFx solutions on modern SharePoint pages](https://learn.microsoft.com/sharepoint/dev/spfx/debug-modern-pages)
- [PnPjs documentation](https://pnp.github.io/pnpjs/)
- [PnP PowerShell](https://pnp.github.io/powershell/)

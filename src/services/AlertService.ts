import { BaseComponentContext } from '@microsoft/sp-component-base';
import { spfi, SPFI, SPFx } from '@pnp/sp';
import { Web, IWeb } from '@pnp/sp/webs';
import '@pnp/sp/lists';
import '@pnp/sp/items';
import { AlertSeverity, IAlert, SEVERITY_RANK } from '../models/Alert';

/** Raw list item shape. Field internal names must match scripts/Provision-AlertsList.ps1. */
interface IAlertItem {
  Id: number;
  Title: string;
  AlertMessage: string | null;
  AlertSeverity: AlertSeverity | null;
  AlertStart: string | null;
  AlertEnd: string | null;
  AlertLink: { Url: string; Description: string } | null;
}

interface ICacheEntry {
  ts: number;
  items: IAlertItem[];
}

const SELECT = ['Id', 'Title', 'AlertMessage', 'AlertSeverity', 'AlertStart', 'AlertEnd', 'AlertLink'];
const MAX_ITEMS = 20;

export class AlertService {
  private readonly _web: IWeb;
  private readonly _cacheKey: string;

  constructor(
    context: BaseComponentContext,
    listSiteUrl: string,
    private readonly _listTitle: string,
    private readonly _cacheMinutes: number
  ) {
    const sp: SPFI = spfi().using(SPFx(context));
    // Accept a server-relative URL (/sites/announcements) or an absolute one.
    const absolute = listSiteUrl.indexOf('/') === 0
      ? `${new URL(context.pageContext.site.absoluteUrl).origin}${listSiteUrl}`
      : listSiteUrl;
    this._web = Web([sp.web, absolute]);
    this._cacheKey = `alertBanner:${absolute}|${_listTitle}`;
  }

  /**
   * Active alerts, Critical first, then newest. The Start/End window is applied
   * by the caller at render time, so a cached result stays correct as time passes.
   */
  public async getAlerts(): Promise<IAlert[]> {
    const items: IAlertItem[] = this._readCache() ?? await this._fetch();
    return items
      .map(AlertService._toAlert)
      .sort((a, b) => SEVERITY_RANK[a.severity] - SEVERITY_RANK[b.severity]);
  }

  private async _fetch(): Promise<IAlertItem[]> {
    const items: IAlertItem[] = await this._web.lists.getByTitle(this._listTitle).items
      .select(...SELECT)
      .filter('AlertActive eq 1')
      .orderBy('Modified', false)
      .top(MAX_ITEMS)();
    this._writeCache(items);
    return items;
  }

  private static _toAlert(i: IAlertItem): IAlert {
    return {
      id: i.Id,
      title: i.Title,
      message: i.AlertMessage ?? '',
      severity: i.AlertSeverity ?? 'Info',
      start: i.AlertStart ? new Date(i.AlertStart) : undefined,
      end: i.AlertEnd ? new Date(i.AlertEnd) : undefined,
      linkUrl: i.AlertLink?.Url || undefined,
      linkText: i.AlertLink?.Description || undefined
    };
  }

  // sessionStorage can be unavailable (privacy modes, some embedded hosts), so every access is guarded.
  private _readCache(): IAlertItem[] | undefined {
    if (this._cacheMinutes <= 0) return undefined;
    try {
      const raw = window.sessionStorage.getItem(this._cacheKey);
      if (!raw) return undefined;
      const entry: ICacheEntry = JSON.parse(raw);
      return Date.now() - entry.ts < this._cacheMinutes * 60000 ? entry.items : undefined;
    } catch {
      return undefined;
    }
  }

  private _writeCache(items: IAlertItem[]): void {
    if (this._cacheMinutes <= 0) return;
    try {
      const entry: ICacheEntry = { ts: Date.now(), items };
      window.sessionStorage.setItem(this._cacheKey, JSON.stringify(entry));
    } catch {
      // Quota or access errors: run uncached.
    }
  }
}

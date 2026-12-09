import * as React from 'react';
import { createRoot, Root } from 'react-dom/client';
import { Log } from '@microsoft/sp-core-library';
import {
  BaseApplicationCustomizer,
  PlaceholderContent,
  PlaceholderName
} from '@microsoft/sp-application-base';

import AlertBanner from './components/AlertBanner';
import { AlertService } from '../../services/AlertService';
import { IAlert, isLive } from '../../models/Alert';

const LOG_SOURCE = 'AlertBannerApplicationCustomizer';

/** Set through ClientSideComponentProperties (custom action or Tenant Wide Extensions entry). */
export interface IAlertBannerApplicationCustomizerProperties {
  /** Site that holds the Alerts list. Server-relative (/sites/announcements) or absolute. */
  listSiteUrl: string;
  /** Defaults to "Alerts". */
  listTitle?: string;
  /** sessionStorage cache lifetime. Defaults to 5; 0 disables caching. */
  cacheMinutes?: number;
}

export default class AlertBannerApplicationCustomizer
  extends BaseApplicationCustomizer<IAlertBannerApplicationCustomizerProperties> {

  private _placeholder: PlaceholderContent | undefined;
  private _root: Root | undefined;
  private _alerts: IAlert[] = [];

  public onInit(): Promise<void> {
    const { listSiteUrl, listTitle = 'Alerts', cacheMinutes = 5 } = this.properties;
    if (!listSiteUrl) {
      Log.warn(LOG_SOURCE, 'listSiteUrl property is not set; banner disabled.');
      return Promise.resolve();
    }

    // Don't hold up onInit on the list query; render when the data arrives.
    new AlertService(this.context, listSiteUrl, listTitle, cacheMinutes)
      .getAlerts()
      .then(alerts => {
        this._alerts = alerts;
        this.context.placeholderProvider.changedEvent.add(this, this._render);
        this.context.application.navigatedEvent.add(this, this._render);
        this._render();
      })
      .catch((e: Error) => {
        // Most common cause: the user has no read access to the alerts site. Fail silent.
        Log.error(LOG_SOURCE, e);
      });

    return Promise.resolve();
  }

  public onDispose(): void {
    this._unmount();
  }

  private _render(): void {
    if (!this._placeholder) {
      this._placeholder = this.context.placeholderProvider.tryCreateContent(
        PlaceholderName.Top,
        { onDispose: () => this._unmount() }
      );
      if (!this._placeholder) {
        Log.warn(LOG_SOURCE, 'Top placeholder not available on this page.');
        return;
      }
      this._root = createRoot(this._placeholder.domElement);
    }

    // Re-evaluated on every render, so scheduled alerts appear and expire across SPA navigations.
    const visible = this._alerts.filter(a => isLive(a));
    this._root?.render(React.createElement(AlertBanner, { alerts: visible }));
  }

  private _unmount(): void {
    this._root?.unmount();
    this._root = undefined;
    this._placeholder = undefined;
  }
}

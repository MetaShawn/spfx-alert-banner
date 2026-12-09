import * as React from 'react';
import { MessageBar, MessageBarType } from '@fluentui/react/lib/MessageBar';
import { Link } from '@fluentui/react/lib/Link';
import * as strings from 'AlertBannerApplicationCustomizerStrings';
import { AlertSeverity, IAlert } from '../../../models/Alert';

export interface IAlertBannerProps {
  alerts: IAlert[];
}

const TYPE: Record<AlertSeverity, MessageBarType> = {
  Info: MessageBarType.info,
  Warning: MessageBarType.warning,
  Critical: MessageBarType.error
};

const AlertBanner: React.FC<IAlertBannerProps> = ({ alerts }) => {
  if (alerts.length === 0) return null;

  return (
    <div role="region" aria-label="Announcements">
      {alerts.map(a => (
        <MessageBar key={a.id} messageBarType={TYPE[a.severity]} isMultiline={false} truncated={a.message.length > 160}>
          <strong>{a.title}</strong>
          {a.message && <span> {a.message}</span>}
          {a.linkUrl && (
            <>
              {' '}
              <Link href={a.linkUrl} target="_blank" rel="noopener noreferrer">
                {a.linkText || strings.ReadMore}
              </Link>
            </>
          )}
        </MessageBar>
      ))}
    </div>
  );
};

export default AlertBanner;

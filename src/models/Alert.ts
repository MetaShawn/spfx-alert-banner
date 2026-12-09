export type AlertSeverity = 'Info' | 'Warning' | 'Critical';

export interface IAlert {
  id: number;
  title: string;
  message: string;
  severity: AlertSeverity;
  start?: Date;
  end?: Date;
  linkUrl?: string;
  linkText?: string;
}

/** Lower sorts first. */
export const SEVERITY_RANK: Record<AlertSeverity, number> = { Critical: 0, Warning: 1, Info: 2 };

/** True when the alert is inside its Start/End window. Missing dates are open-ended. */
export const isLive = (alert: IAlert, now: Date = new Date()): boolean =>
  (!alert.start || alert.start <= now) && (!alert.end || alert.end > now);

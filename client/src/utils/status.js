import {
  FlameIcon,
  AlertTriangleIcon,
  AlertCircleIcon,
  InfoIcon,
  CircleDotIcon,
  ShieldCheckIcon,
  SendIcon,
  SirenIcon,
  MapPinIcon,
  ShieldIcon,
  CheckCircle2Icon,
  CircleCheckIcon,
  NavigationIcon,
  BanIcon,
  UsersIcon,
  ClockIcon,
  XCircleIcon,
  PauseCircleIcon,
} from 'lucide-react';
import { INCIDENT_STATUS_TO_UI } from './incidentApiMap.js';

const alertCritical = 'bg-alert-critical-bg text-alert-critical-text border-alert-critical-border';
const alertHigh = 'bg-alert-high-bg text-alert-high-text border-alert-high-border';
const alertMedium = 'bg-alert-medium-bg text-alert-medium-text border-alert-medium-border';
const alertLow = 'bg-alert-low-bg text-alert-low-text border-alert-low-border';
const toneNeutral = 'bg-neutral-surface text-neutral-text border-neutral-border';
const tonePrimary = 'bg-primary-tint-2 text-primary-shade-2 border-primary-tint-1';
const teamAvailable = 'bg-team-available-bg text-team-available-text border-team-available-border';
const teamDispatched = 'bg-team-dispatched-bg text-team-dispatched-text border-team-dispatched-border';
const teamEnRoute = 'bg-team-en-route-bg text-team-en-route-text border-team-en-route-border';
const teamOnScene = 'bg-team-on-scene-bg text-team-on-scene-text border-team-on-scene-border';
const teamUnavailable = 'bg-team-unavailable-bg text-team-unavailable-text border-team-unavailable-border';

export const severityMeta = {
  critical: { label: 'Critical', icon: FlameIcon, className: alertCritical, dot: 'bg-primary', hex: '#991b1b' },
  high: { label: 'High', icon: AlertTriangleIcon, className: alertHigh, dot: 'bg-alert-high-text', hex: '#9a3412' },
  medium: { label: 'Medium', icon: AlertCircleIcon, className: alertMedium, dot: 'bg-alert-medium-text', hex: '#95400e' },
  moderate: { label: 'Moderate', icon: AlertCircleIcon, className: alertMedium, dot: 'bg-alert-medium-text', hex: '#95400e' },
  low: { label: 'Low', icon: InfoIcon, className: alertLow, dot: 'bg-neutral-text-muted', hex: '#374151' },
};

export const INCIDENT_STAGES = [
  'reported',
  'verified',
  'dispatched',
  'responding',
  'on_scene',
  'contained',
  'resolved',
];

export const incidentStatusMeta = {
  reported: { label: 'Reported', icon: CircleDotIcon, className: alertLow, dot: 'bg-neutral-text-muted', hex: '#374151' },
  verified: { label: 'Verified', icon: ShieldCheckIcon, className: toneNeutral, dot: 'bg-neutral-active', hex: '#111827' },
  dispatched: { label: 'Dispatched', icon: SendIcon, className: teamDispatched, dot: 'bg-team-dispatched-text', hex: '#075985' },
  responding: { label: 'Responding', icon: SirenIcon, className: teamEnRoute, dot: 'bg-team-en-route-text', hex: '#3730a3' },
  on_scene: { label: 'On Scene', icon: MapPinIcon, className: teamOnScene, dot: 'bg-team-on-scene-text', hex: '#5b21b6' },
  contained: { label: 'Contained', icon: ShieldIcon, className: tonePrimary, dot: 'bg-primary-tone-1', hex: '#CE4538' },
  resolved: { label: 'Resolved', icon: CheckCircle2Icon, className: toneNeutral, dot: 'bg-neutral-active', hex: '#111827' },
};

/** Muted chip for rejected / false-alarm history rows. */
export const falseAlarmStatusMeta = {
  label: 'False alarm',
  icon: XCircleIcon,
  className: 'bg-neutral-bg text-neutral-text-muted border-neutral-border',
  dot: 'bg-neutral-text-muted',
  hex: '#374151',
};

export const teamStatusMeta = {
  available: { label: 'Available', icon: CircleCheckIcon, className: teamAvailable, dot: 'bg-team-available-text', hex: '#065f46' },
  dispatched: { label: 'Dispatched', icon: SendIcon, className: teamDispatched, dot: 'bg-team-dispatched-text', hex: '#075985' },
  en_route: { label: 'En Route', icon: NavigationIcon, className: teamEnRoute, dot: 'bg-team-en-route-text', hex: '#3730a3' },
  on_scene: { label: 'On Scene', icon: MapPinIcon, className: teamOnScene, dot: 'bg-team-on-scene-text', hex: '#5b21b6' },
  unavailable: { label: 'Unavailable', icon: BanIcon, className: teamUnavailable, dot: 'bg-team-unavailable-text', hex: '#4b5563' },
};

export const centerStatusMeta = {
  available: { label: 'Available', icon: CircleCheckIcon, className: teamAvailable, dot: 'bg-team-available-text', hex: '#065f46' },
  near_capacity: { label: 'Near Capacity', icon: UsersIcon, className: alertMedium, dot: 'bg-alert-medium-text', hex: '#95400e' },
  full: { label: 'Full', icon: XCircleIcon, className: alertCritical, dot: 'bg-primary', hex: '#991b1b' },
  unavailable: { label: 'Temporarily Unavailable', icon: PauseCircleIcon, className: alertLow, dot: 'bg-neutral-text-muted', hex: '#374151' },
};

export const mediaStatusMeta = {
  pending: { label: 'Pending review', icon: ClockIcon, className: alertMedium, dot: 'bg-alert-medium-text', hex: '#95400e' },
  verified: { label: 'Verified', icon: ShieldCheckIcon, className: toneNeutral, dot: 'bg-neutral-active', hex: '#111827' },
  rejected: { label: 'Rejected', icon: XCircleIcon, className: alertLow, dot: 'bg-neutral-text-muted', hex: '#374151' },
};

export const accountStatusMeta = {
  active: { label: 'Active', icon: CircleCheckIcon, className: teamAvailable, dot: 'bg-team-available-text', hex: '#065f46' },
  pending: { label: 'Pending', icon: ClockIcon, className: alertMedium, dot: 'bg-alert-medium-text', hex: '#95400e' },
  suspended: { label: 'Suspended', icon: BanIcon, className: alertLow, dot: 'bg-neutral-text-muted', hex: '#374151' },
  archived: { label: 'Archived', icon: XCircleIcon, className: alertLow, dot: 'bg-neutral-text-muted', hex: '#374151' },
};

export function centerStatusFromOccupancy(occupants, capacity) {
  if (capacity <= 0) return 'unavailable';
  const ratio = occupants / capacity;
  if (ratio >= 1) return 'full';
  if (ratio >= 0.85) return 'near_capacity';
  return 'available';
}

export function isActiveIncident(status) {
  return status !== 'resolved';
}

export const severityOrder = { critical: 0, high: 1, medium: 2, moderate: 2, low: 3 };

export function incidentStatusMetaForUiStage(uiStage) {
  if (uiStage === 'false_alarm') return falseAlarmStatusMeta;
  return incidentStatusMeta[uiStage] ?? incidentStatusMeta.reported;
}

export function incidentStatusMetaFromApiStatus(apiStatus) {
  if (apiStatus === 'rejected') return falseAlarmStatusMeta;
  const uiStage = INCIDENT_STATUS_TO_UI[apiStatus] ?? apiStatus;
  return incidentStatusMetaForUiStage(uiStage);
}

/** History / analytics rows with finalStatus, apiStatus, or status fields. */
export function incidentStatusMetaForHistoryRow(row) {
  if (row?.finalStatus === 'false_alarm' || row?.apiStatus === 'rejected') {
    return falseAlarmStatusMeta;
  }
  if (row?.finalStatus && incidentStatusMeta[row.finalStatus]) {
    return incidentStatusMetaForUiStage(row.finalStatus);
  }
  if (row?.apiStatus) {
    return incidentStatusMetaFromApiStatus(row.apiStatus);
  }
  if (row?.status) {
    return incidentStatusMetaForRecord(row);
  }
  return incidentStatusMeta.reported;
}

export function incidentStatusMetaForRecord(record) {
  if (record.status === 'false_alarm') return falseAlarmStatusMeta;
  if (incidentStatusMeta[record.status]) {
    return incidentStatusMetaForUiStage(record.status);
  }
  if (typeof record.status === 'string') {
    return incidentStatusMetaFromApiStatus(record.status);
  }
  return incidentStatusMeta.reported;
}

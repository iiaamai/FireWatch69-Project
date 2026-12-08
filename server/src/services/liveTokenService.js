import jwt from 'jsonwebtoken';
import mongoose from 'mongoose';
import { AccessToken } from 'livekit-server-sdk';
import { getEnv } from '../config/env.js';
import { AppError } from '../utils/AppError.js';
import { Incident } from '../models/Incident.js';
import { RECORD_STATUS } from '../constants/archive.js';
import { REPORT_SOURCE, INCIDENT_STATUS } from '../constants/incidents.js';
import { isIncidentOfficial, isRegisteredResident } from '../constants/mobileAccess.js';
import { isResponder } from '../constants/mobileAccess.js';
import { findAssignmentForResponderOnIncident } from './mobileAccessService.js';
import { randomUUID } from 'node:crypto';

const GUEST_CREDENTIAL_AUDIENCE = 'firewatch-guest-live';
const GUEST_CREDENTIAL_TTL = '30m';
const LIVE_TOKEN_TTL_SECONDS = 600;

export function createGuestLiveCredential(incidentId) {
  return jwt.sign(
    { incidentId: String(incidentId), purpose: 'publish-live' },
    getEnv().jwtAccessSecret,
    { audience: GUEST_CREDENTIAL_AUDIENCE, expiresIn: GUEST_CREDENTIAL_TTL },
  );
}

function guestCredentialMatches(credential, incidentId) {
  if (typeof credential !== 'string') return false;
  try {
    const payload = jwt.verify(credential, getEnv().jwtAccessSecret, {
      audience: GUEST_CREDENTIAL_AUDIENCE,
    });
    return payload.purpose === 'publish-live' && payload.incidentId === String(incidentId);
  } catch {
    return false;
  }
}

function livekitConfig() {
  const { livekitUrl, livekitApiKey, livekitApiSecret } = getEnv();
  if (!livekitUrl || !livekitApiKey || !livekitApiSecret) {
    throw new AppError('Live video is not configured', 503);
  }
  return { livekitUrl, livekitApiKey, livekitApiSecret };
}

export async function issueLiveToken({ incidentId, user, guestCredential, viewer = false }) {
  if (!mongoose.isValidObjectId(incidentId)) throw new AppError('Incident not found', 404);
  const incident = await Incident.findById(incidentId);
  if (!incident || incident.recordStatus === RECORD_STATUS.ARCHIVED) {
    throw new AppError('Incident not found', 404);
  }
  if ([INCIDENT_STATUS.CLOSED, INCIDENT_STATUS.REJECTED].includes(incident.status)) {
    throw new AppError('Live video is unavailable for this incident', 409);
  }
  if (![REPORT_SOURCE.RESIDENT_APP, REPORT_SOURCE.GUEST_APP].includes(incident.reportSource)) {
    throw new AppError('Live video is unavailable for this report source', 409);
  }

  if (viewer) {
    if (!user) throw new AppError('Insufficient permissions', 403);
    if (isResponder(user.role)) {
      const assignment = await findAssignmentForResponderOnIncident(user._id, incident._id);
      if (!assignment || String(assignment._id) !== incident.currentAssignment) {
        throw new AppError('Not assigned to this incident', 403);
      }
    } else if (!isIncidentOfficial(user.role)) {
      throw new AppError('Insufficient permissions', 403);
    }
  } else if (incident.reportSource === REPORT_SOURCE.RESIDENT_APP) {
    if (!user || !isRegisteredResident(user.role) || String(incident.reportedBy) !== String(user._id)) {
      throw new AppError('Insufficient permissions', 403);
    }
  } else if (incident.reportSource === REPORT_SOURCE.GUEST_APP) {
    if (!guestCredentialMatches(guestCredential, incidentId)) {
      throw new AppError('Invalid or expired guest credential', 403);
    }
  }

  const { livekitUrl, livekitApiKey, livekitApiSecret } = livekitConfig();
  const identity = viewer ? `viewer-${user._id}-${randomUUID()}` : `reporter-${incident._id}`;
  const accessToken = new AccessToken(livekitApiKey, livekitApiSecret, {
    identity,
    ttl: LIVE_TOKEN_TTL_SECONDS,
  });
  accessToken.addGrant({
    roomJoin: true,
    room: `incident-${incident._id}`,
    canPublish: !viewer,
    canSubscribe: viewer,
    canPublishData: false,
  });
  return { url: livekitUrl, token: await accessToken.toJwt() };
}

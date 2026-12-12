import { asyncHandler } from '../utils/asyncHandler.js';
import { AppError } from '../utils/AppError.js';
import { REPORT_SOURCE, INCIDENT_STATUS } from '../constants/incidents.js';
import { getServerMapBounds, pointWithinMapBounds } from '../config/mapBounds.js';
import {
  isIncidentOfficial,
  isRegisteredResident,
  isResponder,
} from '../constants/mobileAccess.js';
import { ROLES } from '../constants/roles.js';
import {
  createIncident,
  generateIncidentCode,
  getIncidentById,
  listIncidentEvents,
  listIncidents,
  updateIncidentStatus,
  archiveIncidentById,
  restoreIncidentById,
} from '../services/incidentService.js';
import {
  assertCanReadIncident,
  getIncidentDocumentById,
} from '../services/mobileAccessService.js';
import { PUBLIC_ACTIVE_INCIDENT_STATUSES } from '../constants/mobileAccess.js';
import { emitToOfficials } from '../sockets/realtime.js';
import { Incident } from '../models/Incident.js';
import { createGuestLiveCredential, issueLiveToken, listActiveLiveIncidents } from '../services/liveTokenService.js';

export const getActiveLiveIncidents = asyncHandler(async (_req, res) => {
  const incidents = await listActiveLiveIncidents();
  res.status(200).json({ success: true, data: { incidents } });
});

function stripStaffOnlyIncidentFields(body) {
  const {
    assignedTeamId,
    responseTimeMinutes,
    resolutionTimeMinutes,
    resolvedAt,
    dispatchFailed,
    ...rest
  } = body;
  return rest;
}

export const getIncidents = asyncHandler(async (req, res) => {
  const query = { ...req.query };
  let user = req.user ?? null;

  if (!user) {
    query.allowPublicAnonymous = true;
  } else if (!isIncidentOfficial(user.role) && !isRegisteredResident(user.role) && !isResponder(user.role)) {
    throw new AppError('Insufficient permissions', 403);
  }

  const result = await listIncidents(query, user);
  res.status(200).json({
    success: true,
    data: { incidents: result.incidents },
    meta: result.meta,
  });
});

export const getIncident = asyncHandler(async (req, res) => {
  const doc = await getIncidentDocumentById(req.params.id);
  if (!doc) {
    throw new AppError('Incident not found', 404);
  }
  if (!req.user) {
    if (!PUBLIC_ACTIVE_INCIDENT_STATUSES.includes(doc.status)) {
      throw new AppError('Insufficient permissions', 403);
    }
  } else {
    await assertCanReadIncident(req.user, doc);
  }
  const incident = await getIncidentById(req.params.id);
  res.status(200).json({
    success: true,
    data: { incident },
  });
});

export const getEvents = asyncHandler(async (req, res) => {
  const doc = await getIncidentDocumentById(req.params.id);
  if (!doc) {
    throw new AppError('Incident not found', 404);
  }
  if (!req.user) {
    if (!PUBLIC_ACTIVE_INCIDENT_STATUSES.includes(doc.status)) {
      throw new AppError('Insufficient permissions', 403);
    }
  } else {
    await assertCanReadIncident(req.user, doc);
  }
  const result = await listIncidentEvents(req.params.id, req.query);
  res.status(200).json({
    success: true,
    data: { events: result.events },
    meta: result.meta,
  });
});

export const postIncident = asyncHandler(async (req, res) => {
  const user = req.user ?? null;
  let body = { ...req.body };

  if (!user) {
    if (body.reportSource !== REPORT_SOURCE.GUEST_APP) {
      throw new AppError('Authentication required for this report source', 401);
    }
    if (!body.reporterGuest?.name?.trim()) {
      throw new AppError('Guest reporter name is required', 400);
    }
    body = stripStaffOnlyIncidentFields(body);
    body.status = INCIDENT_STATUS.SUBMITTED;
    body.reportedBy = null;
  } else if (isRegisteredResident(user.role)) {
    if (body.reportSource !== REPORT_SOURCE.RESIDENT_APP) {
      throw new AppError('Residents may only submit resident_app reports', 400);
    }
    body = stripStaffOnlyIncidentFields(body);
    body.reportedBy = user._id.toString();
    body.status = INCIDENT_STATUS.SUBMITTED;
    body.reporterGuest = null;
  } else if (isIncidentOfficial(user.role)) {
    if (body.reportedBy === null || body.reportedBy === '') {
      body.reportedBy = undefined;
    }
  } else {
    throw new AppError('Insufficient permissions', 403);
  }

  const bounds = getServerMapBounds();
  if ((body.reportSource === REPORT_SOURCE.RESIDENT_APP || body.reportSource === REPORT_SOURCE.GUEST_APP) &&
      !pointWithinMapBounds(body.location?.coordinates, bounds)) {
    throw new AppError('The SOS pin is outside the FireWatch reporting area.', 422);
  }

  if (!body.incidentCode) {
    body.incidentCode = await generateIncidentCode();
  }

  const actorId = user?._id ?? null;
  const incident = await createIncident(body, actorId);
  emitToOfficials('incident:created', incident);
  res.status(201).json({
    success: true,
    data: {
      incident,
      ...(body.reportSource === REPORT_SOURCE.GUEST_APP
        ? { guestLiveCredential: createGuestLiveCredential(incident.id) }
        : {}),
    },
  });
});

export const postLivePublishToken = asyncHandler(async (req, res) => {
  const live = await issueLiveToken({
    incidentId: req.params.id,
    user: req.user,
    guestCredential: req.body?.guestLiveCredential,
  });
  res.status(200).json({ success: true, data: live });
});

export const getLiveViewToken = asyncHandler(async (req, res) => {
  res.set('Cache-Control', 'no-store');
  const live = await issueLiveToken({ incidentId: req.params.id, user: req.user, viewer: true });
  res.status(200).json({ success: true, data: live });
});

export const patchIncidentStatus = asyncHandler(async (req, res) => {
  const user = req.user;
  if (!isIncidentOfficial(user.role) && !isResponder(user.role)) {
    throw new AppError('Insufficient permissions', 403);
  }
  const incident = await updateIncidentStatus(
    req.params.id,
    req.body,
    user._id,
    user.role,
  );
  emitToOfficials('incident:updated', incident);
  res.status(200).json({
    success: true,
    data: { incident },
  });
});

export const removeIncident = asyncHandler(async (req, res) => {
  const result = await archiveIncidentById(req.params.id, req.user._id);
  const incident = await Incident.findById(req.params.id);
  emitToOfficials('incident:updated', incident);
  res.status(200).json({ success: true, data: result });
});

export const restoreIncident = asyncHandler(async (req, res) => {
  const incident = await restoreIncidentById(req.params.id);
  emitToOfficials('incident:updated', incident);
  res.status(200).json({ success: true, data: { incident } });
});

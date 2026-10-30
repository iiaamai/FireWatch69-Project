import { asyncHandler } from '../utils/asyncHandler.js';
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

export const getIncidents = asyncHandler(async (req, res) => {
  const result = await listIncidents(req.query);
  res.status(200).json({
    success: true,
    data: { incidents: result.incidents },
    meta: result.meta,
  });
});

export const getIncident = asyncHandler(async (req, res) => {
  const incident = await getIncidentById(req.params.id);
  res.status(200).json({
    success: true,
    data: { incident },
  });
});

export const getEvents = asyncHandler(async (req, res) => {
  const result = await listIncidentEvents(req.params.id, req.query);
  res.status(200).json({
    success: true,
    data: { events: result.events },
    meta: result.meta,
  });
});

export const postIncident = asyncHandler(async (req, res) => {
  const body = { ...req.body };
  if (!body.incidentCode) {
    body.incidentCode = await generateIncidentCode();
  }
  if (body.reportedBy === null || body.reportedBy === '') {
    body.reportedBy = undefined;
  }
  const incident = await createIncident(body, req.user._id);
  res.status(201).json({
    success: true,
    data: { incident },
  });
});

export const patchIncidentStatus = asyncHandler(async (req, res) => {
  const incident = await updateIncidentStatus(req.params.id, req.body, req.user._id);
  res.status(200).json({
    success: true,
    data: { incident },
  });
});

export const removeIncident = asyncHandler(async (req, res) => {
  const result = await archiveIncidentById(req.params.id, req.user._id);
  res.status(200).json({ success: true, data: result });
});

export const restoreIncident = asyncHandler(async (req, res) => {
  const incident = await restoreIncidentById(req.params.id);
  res.status(200).json({ success: true, data: { incident } });
});

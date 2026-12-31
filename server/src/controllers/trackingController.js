import { asyncHandler } from '../utils/asyncHandler.js';
import { listActiveResponderLocations, listIncidentResponderLocations, listResidentIncidentResponderLocations, saveResponderLocation, saveResponderRoute } from '../services/trackingService.js';

export const postMyResponderLocation = asyncHandler(async (req, res) => {
  const location = await saveResponderLocation(req.user, req.body);
  res.status(201).json({ success: true, data: { location } });
});

export const postMyResponderRoute = asyncHandler(async (req, res) => {
  const location = await saveResponderRoute(req.user, req.body);
  res.status(200).json({ success: true, data: { location } });
});

export const getIncidentResponderLocations = asyncHandler(async (req, res) => {
  const locations = await listIncidentResponderLocations(req.user, req.params.incidentId);
  res.status(200).json({ success: true, data: { locations } });
});

export const getActiveResponderLocations = asyncHandler(async (req, res) => {
  const locations = await listActiveResponderLocations(req.user);
  res.status(200).json({ success: true, data: { locations } });
});

export const getResidentIncidentResponderLocations = asyncHandler(async (req, res) => {
  const locations = await listResidentIncidentResponderLocations(req.user, req.params.incidentId);
  res.status(200).json({ success: true, data: { locations } });
});

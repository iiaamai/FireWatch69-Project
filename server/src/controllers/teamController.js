import { asyncHandler } from '../utils/asyncHandler.js';
import {
  assignTeamToIncident,
  createTeam,
  deleteTeamById,
  getTeamById,
  listAssignments,
  listTeams,
  listTeamResponderOptions,
  getTeamResponderDetails,
  restoreTeamById,
  updateTeam,
  requestAssignmentReinforcement,
  decideAssignmentReinforcement,
} from '../services/teamService.js';
import { assertCanReadTeam } from '../services/mobileAccessService.js';

export const getTeams = asyncHandler(async (req, res) => {
  const result = await listTeams(req.query);
  res.status(200).json({ success: true, data: { teams: result.teams }, meta: result.meta });
});

export const getTeamResponders = asyncHandler(async (_req, res) => {
  const responders = await listTeamResponderOptions();
  res.status(200).json({ success: true, data: { responders } });
});

export const getTeamResponder = asyncHandler(async (req, res) => {
  const responder = await getTeamResponderDetails(req.params.id);
  res.status(200).json({ success: true, data: { responder } });
});

export const getTeam = asyncHandler(async (req, res) => {
  await assertCanReadTeam(req.user, req.params.id);
  const result = await getTeamById(req.params.id);
  res.status(200).json({ success: true, data: result });
});

export const postTeam = asyncHandler(async (req, res) => {
  const team = await createTeam(req.body, req.user._id);
  res.status(201).json({ success: true, data: { team } });
});

export const patchTeam = asyncHandler(async (req, res) => {
  const result = await updateTeam(req.params.id, req.body);
  res.status(200).json({ success: true, data: result });
});

export const deleteTeam = asyncHandler(async (req, res) => {
  const result = await deleteTeamById(req.params.id, req.user._id);
  res.status(200).json({ success: true, data: result });
});

export const restoreTeam = asyncHandler(async (req, res) => {
  const result = await restoreTeamById(req.params.id);
  res.status(200).json({ success: true, data: result });
});

export const postAssignTeam = asyncHandler(async (req, res) => {
  const result = await assignTeamToIncident(req.params.id, req.body.teamIds ?? [req.body.teamId], req.user._id);
  res.status(200).json({ success: true, data: result });
});

export const getAssignments = asyncHandler(async (req, res) => {
  const result = await listAssignments(req.query, req.user);
  res.status(200).json({ success: true, data: { assignments: result.assignments }, meta: result.meta });
});

export const patchAssignmentReinforcement = asyncHandler(async (req, res) => {
  const assignment = req.user.role === 'responder'
    ? await requestAssignmentReinforcement(req.params.assignmentId, req.body, req.user)
    : await decideAssignmentReinforcement(req.params.assignmentId, req.body.approve, req.user);
  res.status(200).json({ success: true, data: { assignment } });
});

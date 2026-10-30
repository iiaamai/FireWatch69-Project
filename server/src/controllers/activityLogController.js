import { asyncHandler } from '../utils/asyncHandler.js';
import { createActivityLog, listActivityLogs } from '../services/activityLogService.js';

export const getActivityLogs = asyncHandler(async (req, res) => {
  const result = await listActivityLogs(req.query);
  res.json({ data: { logs: result.logs }, meta: result.meta });
});

export const postActivityLog = asyncHandler(async (req, res) => {
  const log = await createActivityLog(req.body, req.user._id);
  res.status(201).json({ data: { log } });
});

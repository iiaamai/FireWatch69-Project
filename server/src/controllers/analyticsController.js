import { asyncHandler } from '../utils/asyncHandler.js';
import { getAnalyticsSummary } from '../services/analyticsService.js';

export const getAnalytics = asyncHandler(async (req, res) => {
  const result = await getAnalyticsSummary(req.query);
  res.status(200).json({ success: true, data: result });
});

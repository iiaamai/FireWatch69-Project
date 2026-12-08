import { asyncHandler } from '../utils/asyncHandler.js';
import { bulkRecords } from '../services/bulkRecordService.js';

export const postBulkRecords = asyncHandler(async (req, res) => {
  const result = await bulkRecords({ ...req.body, actorId: req.user._id });
  res.status(200).json({ success: true, data: result });
});

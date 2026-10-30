import { asyncHandler } from '../utils/asyncHandler.js';
import {
  createEvacuationCenter,
  deleteEvacuationCenterById,
  listEvacuationCenters,
  restoreEvacuationCenterById,
  updateEvacuationCenterById,
} from '../services/evacuationCenterService.js';

export const getEvacuationCenters = asyncHandler(async (req, res) => {
  const result = await listEvacuationCenters(req.query);
  res.json({ data: { centers: result.centers }, meta: result.meta });
});

export const postEvacuationCenter = asyncHandler(async (req, res) => {
  const center = await createEvacuationCenter(req.body, req.user._id);
  res.status(201).json({ data: { center } });
});

export const patchEvacuationCenter = asyncHandler(async (req, res) => {
  const center = await updateEvacuationCenterById(req.params.id, req.body);
  res.json({ data: { center } });
});

export const deleteEvacuationCenter = asyncHandler(async (req, res) => {
  const result = await deleteEvacuationCenterById(req.params.id, req.user._id);
  res.json({ data: result });
});

export const restoreEvacuationCenter = asyncHandler(async (req, res) => {
  const center = await restoreEvacuationCenterById(req.params.id);
  res.json({ data: { center } });
});

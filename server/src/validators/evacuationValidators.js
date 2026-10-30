import { z } from 'zod';
import { EVACUATION_AVAILABILITY_VALUES } from '../constants/evacuation.js';

const geoPointSchema = z.object({
  type: z.literal('Point'),
  coordinates: z.tuple([z.number(), z.number()]),
});

const contactDetailsSchema = z.object({
  name: z.string().trim().optional(),
  phone: z.string().trim().optional(),
});

export const listEvacuationCentersQuerySchema = z.object({
  page: z.string().optional(),
  limit: z.string().optional(),
  status: z.enum(EVACUATION_AVAILABILITY_VALUES).optional(),
  search: z.string().trim().optional(),
});

export const evacuationCenterIdParamSchema = z.object({
  id: z.string().trim().min(1),
});

export const createEvacuationCenterSchema = z.object({
  centerName: z.string().trim().min(1),
  location: geoPointSchema,
  addressText: z.string().trim().min(1),
  capacity: z.number().int().min(1),
  currentOccupancy: z.number().int().min(0).optional(),
  availabilityStatus: z.enum(EVACUATION_AVAILABILITY_VALUES).optional(),
  contactDetails: contactDetailsSchema.optional(),
  facilities: z.array(z.string().trim()).optional(),
  photos: z.array(z.string().trim()).optional(),
});

export const patchEvacuationCenterSchema = z
  .object({
    centerName: z.string().trim().min(1).optional(),
    location: geoPointSchema.optional(),
    addressText: z.string().trim().min(1).optional(),
    availabilityStatus: z.enum(EVACUATION_AVAILABILITY_VALUES).optional(),
    currentOccupancy: z.number().int().min(0).optional(),
    capacity: z.number().int().min(0).optional(),
    lastVerifiedAt: z.string().datetime().optional(),
    contactDetails: contactDetailsSchema.optional(),
    facilities: z.array(z.string().trim()).optional(),
    photos: z.array(z.string().trim()).optional(),
  })
  .refine(
    (body) =>
      body.centerName !== undefined ||
      body.location !== undefined ||
      body.addressText !== undefined ||
      body.availabilityStatus !== undefined ||
      body.currentOccupancy !== undefined ||
      body.capacity !== undefined ||
      body.lastVerifiedAt !== undefined ||
      body.contactDetails !== undefined ||
      body.facilities !== undefined ||
      body.photos !== undefined,
    { message: 'At least one field is required' },
  );

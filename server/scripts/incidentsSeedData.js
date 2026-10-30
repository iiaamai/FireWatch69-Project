/**
 * Layer B demo incidents aligned with client/src/data/seed/incidents.seed.js (stable ObjectIds).
 */

import { SEED_ID } from './seedIds.js';
import { historicalIncidentsSeedData } from './historicalIncidentsSeedData.js';

export const SEED_INCIDENT_IDS = {
  inc142: '671f00040000000000000001',
  inc143: '671f00040000000000000002',
  inc141: '671f00040000000000000003',
  inc144: '671f00040000000000000004',
  inc145: '671f00040000000000000005',
  inc140: '671f00040000000000000006',
};

function point(lng, lat) {
  return { type: 'Point', coordinates: [lng, lat] };
}

export const incidentsSeedData = [
  {
    _id: SEED_INCIDENT_IDS.inc142,
    incidentCode: 'FW69-2026-0142',
    reportSource: 'resident_app',
    reportedBy: SEED_ID.userMaricel,
    incidentType: 'structure_fire',
    description:
      'Residential fire spreading across 2-storey light-material houses. Heavy smoke, residents evacuating toward Tayuman St. Possible trapped occupant reported on 2nd floor.',
    severity: 'critical',
    status: 'responding',
    location: point(120.9772, 14.6178),
    addressText: 'Tayuman St cor. Herbosa St, Barangay 69, Tondo, Manila',
    landmark: 'Beside Aling Nena Sari-sari Store (fictional)',
    peopleAffectedCount: 20,
    impact: { structuresAffected: 6, familiesAffected: 14 },
    currentAssignment: null,
    dispatchFailed: false,
    reportedAt: new Date('2026-09-29T14:08:00.000Z'),
  },
  {
    _id: SEED_INCIDENT_IDS.inc143,
    incidentCode: 'FW69-2026-0143',
    reportSource: 'phone',
    reportedBy: SEED_ID.userLeonora,
    incidentType: 'commercial_fire',
    description:
      'Fire at market stall storage area. LPG tanks nearby removed by vendors. Firefighters on scene, smoke visible from Velasquez St.',
    severity: 'high',
    status: 'on_scene',
    location: point(120.9805, 14.6142),
    addressText: 'Pritil St near Velasquez St, Barangay 69, Tondo, Manila',
    landmark: 'Pritil Public Market, rear stalls (fictional)',
    peopleAffectedCount: 4,
    impact: { structuresAffected: 4, familiesAffected: 0 },
    currentAssignment: null,
    dispatchFailed: false,
    reporterGuest: { name: 'Hotline 911 relay', phone: '911', label: 'Hotline 911' },
    reportedAt: new Date('2026-09-29T13:41:00.000Z'),
  },
  {
    _id: SEED_INCIDENT_IDS.inc141,
    incidentCode: 'FW69-2026-0141',
    reportSource: 'resident_app',
    reportedBy: SEED_ID.userMaricel,
    incidentType: 'structure_fire',
    description: 'Kitchen fire in a residential unit. Contained by barangay fire brigade, overhaul ongoing.',
    severity: 'medium',
    status: 'on_scene',
    location: point(120.9812, 14.6135),
    addressText: 'Velasquez St, Purok 3, Barangay 69, Tondo, Manila',
    landmark: 'Near Sto. Niño Chapel (fictional)',
    peopleAffectedCount: 3,
    impact: { structuresAffected: 1, familiesAffected: 2 },
    currentAssignment: null,
    dispatchFailed: false,
    reporterGuest: { name: 'Jun Pascual', phone: '09281112231', label: 'Resident' },
    reportedAt: new Date('2026-09-29T12:55:00.000Z'),
  },
  {
    _id: SEED_INCIDENT_IDS.inc144,
    incidentCode: 'FW69-2026-0144',
    reportSource: 'walk_in',
    reportedBy: SEED_ID.userAlfredo,
    incidentType: 'electrical_fire',
    description:
      'Electrical fire at a utility pole spreading to roof of adjacent house. Residents using fire extinguishers.',
    severity: 'medium',
    status: 'verified',
    location: point(120.9735, 14.6105),
    addressText: 'Moriones St, Interior Alley 4, Barangay 69, Tondo, Manila',
    landmark: 'Behind Barangay Health Center (fictional)',
    peopleAffectedCount: 4,
    impact: { structuresAffected: 1, familiesAffected: 3 },
    currentAssignment: null,
    dispatchFailed: true,
    reporterGuest: { name: 'Brgy. Tanod A. Reyes', phone: '09994041144', label: 'Barangay Tanod' },
    reportedAt: new Date('2026-09-29T14:21:00.000Z'),
  },
  {
    _id: SEED_INCIDENT_IDS.inc145,
    incidentCode: 'FW69-2026-0145',
    reportSource: 'resident_app',
    reportedBy: SEED_ID.userCarlo,
    incidentType: 'open_burning',
    description: 'Smoke reported from garbage pile along the sidewalk. Awaiting verification.',
    severity: 'low',
    status: 'submitted',
    location: point(120.9718, 14.6092),
    addressText: 'Juan Luna St, near Moriones, Barangay 69, Tondo, Manila',
    landmark: 'Tondo Church parking side (fictional)',
    peopleAffectedCount: 0,
    impact: { structuresAffected: 0, familiesAffected: 0 },
    currentAssignment: null,
    dispatchFailed: false,
    reportedAt: new Date('2026-09-29T14:26:00.000Z'),
  },
  {
    _id: SEED_INCIDENT_IDS.inc140,
    incidentCode: 'FW69-2026-0140',
    reportSource: 'resident_app',
    reportedBy: SEED_ID.userLorna,
    incidentType: 'electrical_fire',
    description:
      'Small fire from overheated extension cord. Extinguished before team arrival; team confirmed no re-ignition.',
    severity: 'low',
    status: 'closed',
    location: point(120.9815, 14.6108),
    addressText: 'Moriones St cor. N. Zamora St, Barangay 69, Tondo, Manila',
    landmark: 'Hardware store (fictional)',
    peopleAffectedCount: 2,
    impact: { structuresAffected: 1, familiesAffected: 1 },
    currentAssignment: null,
    dispatchFailed: false,
    reporterGuest: { name: 'Lorna Bautista', phone: '09152028812', label: 'Resident' },
    reportedAt: new Date('2026-09-29T09:12:00.000Z'),
    resolvedAt: new Date('2026-09-29T09:58:00.000Z'),
  },
];

export const incidentsSeedDataAll = [...incidentsSeedData, ...historicalIncidentsSeedData];

import '../models/models.dart';

final seedIncidents = [
  AssignedIncident(
    id: '671f00040000000000000001',
    incidentCode: 'FW69-2026-0142',
    addressText: 'Tayuman St cor. Herbosa St, Barangay 69, Tondo, Manila',
    landmark: 'Beside Aling Nena Sari-sari Store (fictional)',
    severity: Severity.critical,
    status: IncidentStatus.responding,
    distanceKm: 1.9,
    etaMin: 8,
    teamName: 'Engine 1 · Alpha',
    reportedAtLabel: '14:08',
    reportedAgo: '22 min ago',
    structures: 6,
    families: 14,
    alarm: '3rd alarm',
    summary:
        'Residential fire spreading across 2-storey light-material houses. Heavy smoke; possible trapped occupant on 2nd floor.',
    hazards: ['LPG tanks reported', 'Narrow alley access', 'Overhead power lines'],
    timeline: [
      TimelineEvent(label: 'Incident reported', timeLabel: '14:08', detail: 'Resident app + 911'),
      TimelineEvent(label: 'Verified', timeLabel: '14:10', detail: 'Barangay 69 command'),
      TimelineEvent(label: 'Team dispatched', timeLabel: '14:12', detail: 'Engine 1 · Alpha'),
      TimelineEvent(label: 'Assignment accepted', timeLabel: '14:13', detail: 'SFO2 M. Santos'),
    ],
    updates: [
      IncidentUpdate(
        text: 'Fire spreading to adjacent 2nd-floor units. Residents evacuating toward Tayuman Covered Court.',
        timeLabel: '14:26',
        author: 'Barangay 69 Command',
      ),
      IncidentUpdate(
        text: 'Power cut requested from MERALCO for Herbosa St corridor.',
        timeLabel: '14:31',
        author: 'Engine 1 · Alpha',
      ),
    ],
    hasVideo: true,
  ),
  AssignedIncident(
    id: '671f00040000000000000002',
    incidentCode: 'FW69-2026-0143',
    addressText: 'Pritil St near Velasquez St, Barangay 69, Tondo, Manila',
    landmark: 'Pritil Public Market, rear stalls (fictional)',
    severity: Severity.high,
    status: IncidentStatus.onScene,
    distanceKm: 0.4,
    etaMin: 0,
    teamName: 'Rescue 2 · Delta',
    reportedAtLabel: '13:41',
    reportedAgo: '1 hr ago',
    structures: 4,
    families: 0,
    alarm: '2nd alarm',
    summary: 'Fire at market stall storage. LPG tanks moved; smoke still visible from Velasquez St.',
    hazards: ['Electrical wiring', 'Crowded market'],
    timeline: [
      TimelineEvent(label: 'Incident reported', timeLabel: '13:41'),
      TimelineEvent(label: 'Team arrived', timeLabel: '13:49'),
    ],
    updates: [
      IncidentUpdate(text: 'Market power isolated by admin.', timeLabel: '14:12', author: 'Rescue 2'),
    ],
  ),
  AssignedIncident(
    id: '671f00040000000000000003',
    incidentCode: 'FW69-2026-0141',
    addressText: 'Velasquez St, Purok 3, Barangay 69, Tondo, Manila',
    landmark: 'Near Sto. Niño Chapel (fictional)',
    severity: Severity.medium,
    status: IncidentStatus.contained,
    distanceKm: 0.6,
    etaMin: 0,
    teamName: 'Barangay 69 Fire Brigade',
    reportedAtLabel: '12:55',
    reportedAgo: '1 hr 45 min ago',
    structures: 1,
    families: 2,
    alarm: '1st alarm',
    summary: 'Kitchen fire contained by barangay fire brigade. Overhaul ongoing.',
    hazards: [],
    timeline: [
      TimelineEvent(label: 'Incident reported', timeLabel: '12:55'),
      TimelineEvent(label: 'Fire contained', timeLabel: '13:40'),
    ],
    updates: [],
  ),
  AssignedIncident(
    id: '671f00040000000000000006',
    incidentCode: 'FW69-2026-0140',
    addressText: 'Moriones St cor. N. Zamora St, Barangay 69, Tondo, Manila',
    landmark: 'Hardware store (fictional)',
    severity: Severity.low,
    status: IncidentStatus.closed,
    distanceKm: 1.2,
    etaMin: 0,
    teamName: 'Engine 1 · Alpha',
    reportedAtLabel: '09:12',
    reportedAgo: 'Earlier today',
    structures: 1,
    families: 1,
    alarm: '1st alarm',
    summary: 'Small fire from overheated extension cord. Extinguished; no re-ignition.',
    hazards: [],
    timeline: [
      TimelineEvent(label: 'Incident reported', timeLabel: '09:12'),
      TimelineEvent(label: 'Incident closed', timeLabel: '09:58'),
    ],
    updates: [],
  ),
];

final seedTeamMembers = [
  TeamMember(
    id: '671f00010000000000000003',
    name: 'Marco Santos',
    rank: 'SFO2',
    role: 'Team Leader',
    status: MemberStatus.responding,
    location: 'En route · Engine 1',
    assignmentCode: 'FW69-2026-0142',
    phone: '09175550142',
    isLeader: true,
    isYou: true,
  ),
  TeamMember(
    id: '671f00010000000000000008',
    name: 'Jomar Villanueva',
    rank: 'FO1',
    role: 'Driver / Pump Operator',
    status: MemberStatus.responding,
    location: 'Engine 1 cab',
    assignmentCode: 'FW69-2026-0142',
    phone: '09195550487',
    isLeader: false,
  ),
  TeamMember(
    id: 'tm-ana',
    name: 'Ana Reyes',
    rank: 'FO1',
    role: 'Nozzle Operator',
    status: MemberStatus.dispatched,
    location: 'Engine 1 cab',
    assignmentCode: 'FW69-2026-0142',
    phone: '09185550311',
    isLeader: false,
  ),
  TeamMember(
    id: 'tm-carla',
    name: 'Carla Mendoza',
    rank: 'FO1',
    role: 'Rescue / EMT',
    status: MemberStatus.onScene,
    location: 'Velasquez St, Purok 3',
    assignmentCode: 'FW69-2026-0141',
    phone: '09175550620',
    isLeader: false,
  ),
  TeamMember(
    id: 'tm-paolo',
    name: 'Paolo Garcia',
    rank: 'FO1',
    role: 'Hose & Ladder',
    status: MemberStatus.unavailable,
    location: 'Off duty · rest cycle',
    assignmentCode: '—',
    phone: '09205550774',
    isLeader: false,
  ),
];

final seedNotifications = [
  AppNotification(
    id: 'n1',
    type: 'New assignment',
    incidentId: '671f00040000000000000001',
    incidentCode: 'FW69-2026-0142',
    severity: Severity.critical,
    location: 'Tayuman St cor. Herbosa St',
    title: 'New fire incident assigned',
    message: 'Engine 1 · Alpha dispatched. 3rd alarm residential fire, 6 structures affected.',
    timeLabel: '14:12',
    group: 'Today',
    read: false,
    urgent: true,
  ),
  AppNotification(
    id: 'n2',
    type: 'Severity update',
    incidentId: '671f00040000000000000001',
    incidentCode: 'FW69-2026-0142',
    severity: Severity.critical,
    location: 'Tayuman St cor. Herbosa St',
    title: 'Severity raised to Critical',
    message: 'Fire spreading to adjacent row houses.',
    timeLabel: '14:19',
    group: 'Today',
    read: false,
    urgent: true,
  ),
  AppNotification(
    id: 'n3',
    type: 'Status update',
    incidentId: '671f00040000000000000003',
    incidentCode: 'FW69-2026-0141',
    severity: Severity.medium,
    location: 'Velasquez St, Purok 3',
    title: 'Fire contained',
    message: 'Barangay 69 Fire Brigade marked fire contained at 13:40.',
    timeLabel: '13:40',
    group: 'Today',
    read: true,
    urgent: false,
  ),
  AppNotification(
    id: 'n4',
    type: 'Incident resolved',
    incidentId: '671f00040000000000000006',
    incidentCode: 'FW69-2026-0140',
    severity: Severity.low,
    location: 'Moriones St cor. N. Zamora St',
    title: 'Incident closed',
    message: 'Fire out confirmed. Report filed by team leader.',
    timeLabel: '09:58',
    group: 'Earlier',
    read: true,
    urgent: false,
  ),
];

final seedFeed = [
  FeedEvent(
    id: 'f1',
    incidentId: '671f00040000000000000001',
    incidentCode: 'FW69-2026-0142',
    text: 'New fire incident assigned to Engine 1 · Alpha',
    timeLabel: '14:12',
    kind: FeedKind.assigned,
  ),
  FeedEvent(
    id: 'f2',
    incidentId: '671f00040000000000000001',
    incidentCode: 'FW69-2026-0142',
    text: 'Severity changed High → Critical',
    timeLabel: '14:19',
    kind: FeedKind.severity,
  ),
  FeedEvent(
    id: 'f3',
    incidentId: '671f00040000000000000002',
    incidentCode: 'FW69-2026-0143',
    text: 'Rescue 2 · Delta on scene at Pritil Market',
    timeLabel: '13:49',
    kind: FeedKind.status,
  ),
];

const responderTeamShift = 'Day shift · 06:00–18:00';
const responderTeamAvgResponse = '6.2 min';

/// Layer B turn-by-turn copy (not live GPS).
const navigationTurnInstruction = 'Turn right onto Pritil St';
const navigationTurnDistance = 'in 310 m';
const navigationTrafficNote = 'Moderate traffic on Juan Luna St near Pritil · +1 min';
const navigationArriveLabel = 'Arrive 17:37 · Follow mode';

const responderProfileSeed = ResponderProfile(
  fullName: 'Marco Santos',
  rank: 'SFO2',
  position: 'Team Leader',
  department: 'Bureau of Fire Protection – NCR',
  station: 'Tondo Fire Sub-Station 3',
  team: 'Engine 1 · Alpha Team',
  email: 'm.santos@bfp-manila.gov.ph',
  phone: '09175550142',
  badge: 'BFP-NCR-20871',
);

class ProfileHistoryMeta {
  const ProfileHistoryMeta({
    required this.incidentCode,
    required this.dateLabel,
    required this.responseMin,
  });

  final String incidentCode;
  final String dateLabel;
  final int responseMin;
}

const profileIncidentHistory = [
  ProfileHistoryMeta(incidentCode: 'FW69-2026-0141', dateLabel: 'Today, 12:55', responseMin: 45),
  ProfileHistoryMeta(incidentCode: 'FW69-2026-0140', dateLabel: 'Today, 09:12', responseMin: 6),
];

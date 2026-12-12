typedef IncidentPoint = ({double longitude, double latitude});

/// Reads a stored GeoJSON Point without inventing a position for invalid data.
IncidentPoint? incidentPointFromLocation(Object? location) {
  if (location is! Map || location['type'] != 'Point') return null;
  final coordinates = location['coordinates'];
  if (coordinates is! List || coordinates.length != 2) return null;
  final longitude = coordinates[0];
  final latitude = coordinates[1];
  if (longitude is! num ||
      latitude is! num ||
      !longitude.isFinite ||
      !latitude.isFinite ||
      longitude.abs() > 180 ||
      latitude.abs() > 90) {
    return null;
  }
  return (longitude: longitude.toDouble(), latitude: latitude.toDouble());
}

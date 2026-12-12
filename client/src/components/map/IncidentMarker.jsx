import { Flame, MapPin } from 'lucide-react';
import { createRoot } from 'react-dom/client';
import './incidentMarker.css';

export function IncidentMarker() {
  return (
    <span className="firewatch-marker-art" aria-hidden="true">
      <span className="firewatch-marker-pulse" />
      <MapPin className="firewatch-marker-pin" strokeWidth={1.8} />
      <Flame className="firewatch-marker-flame" strokeWidth={2.3} />
    </span>
  );
}

export function mountIncidentMarker() {
  const element = document.createElement('div');
  element.className = 'firewatch-marker';
  const root = createRoot(element);
  root.render(<IncidentMarker />);
  return { element, unmount: () => queueMicrotask(() => root.unmount()) };
}

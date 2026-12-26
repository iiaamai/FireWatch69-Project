/* eslint-disable react-refresh/only-export-components */
import { Flame, MapPin, UserRound } from 'lucide-react';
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

export function mountCenterMarker() {
  const element = document.createElement('div');
  element.className = 'firewatch-center-marker';
  const root = createRoot(element);
  root.render(<MapPin aria-hidden="true" className="h-8 w-8 fill-emerald-700 stroke-white drop-shadow-md" strokeWidth={1.8} />);
  return { element, unmount: () => queueMicrotask(() => root.unmount()) };
}

export function mountResponderMarker() {
  const element = document.createElement('div');
  element.className = 'firewatch-responder-marker';
  const root = createRoot(element);
  root.render(<span className="flex h-8 w-8 items-center justify-center rounded-full border-2 border-white bg-sky-700 text-white shadow-md"><UserRound aria-hidden="true" className="h-4 w-4" /></span>);
  return { element, unmount: () => queueMicrotask(() => root.unmount()) };
}

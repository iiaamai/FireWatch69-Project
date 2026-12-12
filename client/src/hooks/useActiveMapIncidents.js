import { useEffect, useState } from 'react';
import { useAppData } from '../contexts/AppDataContext.jsx';
import { fetchIncidentsPage } from '../services/incidentService.js';
import { collectActiveMapIncidents, isActiveMapIncident } from '../utils/incidentMapData.js';

export function useActiveMapIncidents() {
  const { incidents: contextIncidents, useMockData } = useAppData();
  const [result, setResult] = useState({ incidents: [], error: null, loaded: false });

  useEffect(() => {
    if (useMockData) return undefined;
    const request = new AbortController();
    collectActiveMapIncidents(fetchIncidentsPage, request.signal)
      .then((incidents) => {
        if (!request.signal.aborted) setResult({ incidents, error: null, loaded: true });
      })
      .catch(() => {
        if (!request.signal.aborted) {
          setResult({ incidents: [], error: 'Active incident locations could not be loaded.', loaded: true });
        }
      });
    return () => request.abort();
    // The existing incident cache changes after local actions, socket events, and the normal poll.
  }, [contextIncidents, useMockData]);

  return useMockData
    ? { incidents: contextIncidents.filter(isActiveMapIncident), error: null, loaded: true, useMockData }
    : { ...result, useMockData };
}

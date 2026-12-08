import { useNavigate } from 'react-router-dom';

export function LiveVideoPanel() {
  const navigate = useNavigate();
  return (
    <section className="panel p-4" aria-labelledby="live-video-title">
      <div className="mb-3 flex items-center justify-between">
        <h2 id="live-video-title" className="text-sm font-bold text-neutral-text">
          Live Incident Video
        </h2>
      </div>
      <div className="flex aspect-[16/10] items-center justify-center overflow-hidden rounded-md bg-neutral-bg">
        <div className="space-y-2 p-4 text-center">
          <p className="text-sm font-medium text-neutral-text-muted">Open an alerted resident or guest incident to watch its live video.</p>
          <button type="button" className="text-sm font-semibold underline" onClick={() => navigate('/incidents')}>View incidents</button>
        </div>
      </div>
    </section>
  );
}

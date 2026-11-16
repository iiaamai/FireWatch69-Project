import firewatchLogo from '../../assets/brand/firewatch-logo-signin.png';

export function FireWatchLogo({ collapsed = false, inverted = false }) {
  return (
    <div className="flex items-center gap-2.5">
      <img
        src={firewatchLogo}
        alt=""
        className="h-10 w-10 shrink-0 object-contain"
        width={40}
        height={40}
      />
      {!collapsed && (
        <div className="leading-tight">
          <p className={`text-base font-extrabold tracking-tight ${inverted ? 'text-neutral-on-dark' : 'text-neutral-text'}`}>
            FireWatch 69
          </p>
          <p
            className={`font-mono text-[10px] uppercase tracking-wider ${
              inverted ? 'text-neutral-on-dark/70' : 'text-neutral-text-muted'
            }`}
          >
            Barangay 69 · Tondo, Manila
          </p>
        </div>
      )}
    </div>
  );
}
// Keep a visible startup message while the application modules load.
import('./main.jsx').catch((error) => {
  console.error('FireWatch failed to start:', error);
  const root = document.getElementById('root');
  if (!root) return;
  const message = document.createElement('p');
  message.setAttribute('role', 'alert');
  message.textContent = 'FireWatch could not start. Refresh the page to try again.';
  const retry = document.createElement('button');
  retry.type = 'button';
  retry.textContent = 'Refresh page';
  retry.addEventListener('click', () => window.location.reload());
  root.replaceChildren(message, retry);
});

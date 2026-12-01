import React from 'react'; import ReactDOM from 'react-dom/client'; import AppShell from './AppShell'; import './style.css'; ReactDOM.createRoot(document.getElementById('root')!).render(<React.StrictMode><AppShell /></React.StrictMode>);

// Register the service worker only on secure hosted origins.
if ('serviceWorker' in navigator && window.location.protocol === 'https:') {
  window.addEventListener('load', () => {
    navigator.serviceWorker.register('/sw.js').catch((error) => {
      console.warn('ZENZORA offline shell could not be registered:', error);
    });
  });
}

import { useState } from 'react';
import { createRoot } from 'react-dom/client';
import './style.css';
function App() {
  const [status,setStatus]=useState('Not checked');
  async function check() {
    setStatus('Checking…');
    try { const response=await fetch('/api/v1/status'); if(!response.ok) throw new Error(); const data=await response.json(); setStatus(`${data.status} · Database ${data.database}`); }
    catch { setStatus('Unavailable — start Spring Boot and PostgreSQL.'); }
  }
  return <main><small>FORMIVARO / DEVELOPMENT</small><h1>Admin workspace</h1><p>Foundation preview. Sign-in and gym management are not enabled yet.</p><section><h2>Backend connection</h2><p role="status">{status}</p><button onClick={check}>Check connection</button></section></main>;
}
createRoot(document.getElementById('root')!).render(<App/>);

import { useEffect, useState } from 'react';

async function getJson(path) {
  const res = await fetch(path);
  if (!res.ok) throw new Error(`${path} -> ${res.status}`);
  return res.json();
}

export default function App() {
  const [hello, setHello] = useState(null);
  const [info, setInfo] = useState(null);
  const [error, setError] = useState(null);

  const load = () => {
    setError(null);
    Promise.all([getJson('/api/hello'), getJson('/api/info')])
      .then(([h, i]) => {
        setHello(h.message);
        setInfo(i);
      })
      .catch((e) => setError(e.message));
  };

  useEffect(load, []);

  return (
    <main>
      <h1>Node.js + React on AWS Kubernetes</h1>
      <p className="sub">Deployed with GitHub Actions to Amazon EKS</p>

      {error && <p className="error">API error: {error}</p>}
      {hello && <p className="msg">{hello}</p>}

      {info && (
        <table>
          <tbody>
            <tr><th>Served by pod</th><td>{info.pod}</td></tr>
            <tr><th>App version</th><td>{info.version}</td></tr>
            <tr><th>Node</th><td>{info.node}</td></tr>
            <tr><th>Uptime</th><td>{info.uptimeSeconds}s</td></tr>
          </tbody>
        </table>
      )}

      <button onClick={load}>Refresh</button>
    </main>
  );
}

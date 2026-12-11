import express from 'express';
import cors from 'cors';
import os from 'node:os';

export function createApp() {
  const app = express();
  app.disable('x-powered-by');
  app.use(cors());
  app.use(express.json());

  // Liveness / readiness probe target for Kubernetes
  app.get('/healthz', (_req, res) => res.json({ status: 'ok' }));

  app.get('/api/hello', (_req, res) => {
    res.json({ message: 'Hello from the Node.js API running on Kubernetes!' });
  });

  // Shows which pod served the request - handy to see load balancing across replicas
  app.get('/api/info', (_req, res) => {
    res.json({
      pod: os.hostname(),
      version: process.env.APP_VERSION || 'dev',
      node: process.version,
      uptimeSeconds: Math.round(process.uptime()),
    });
  });

  app.use((_req, res) => res.status(404).json({ error: 'Not found' }));

  // eslint-disable-next-line no-unused-vars
  app.use((err, _req, res, _next) => {
    console.error(err);
    res.status(500).json({ error: 'Internal server error' });
  });

  return app;
}

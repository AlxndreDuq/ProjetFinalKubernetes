const http = require('http');
const { Pool } = require('pg');

const PORT = process.env.PORT || 3000;
const SERVICE = 'catalog-api';

function log(level, message, extra = {}) {
  console.log(JSON.stringify({ ts: new Date().toISOString(), level, service: SERVICE, message, ...extra }));
}

const pool = new Pool({
  host: process.env.DB_HOST,
  port: Number(process.env.DB_PORT) || 5432,
  database: process.env.DB_NAME,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  max: 5,
});

const server = http.createServer(async (req, res) => {
  res.on('finish', () => {
    log('info', 'request', { method: req.method, url: req.url, status: res.statusCode });
  });

  if (req.url === '/healthz') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ status: 'ok', service: SERVICE }));
    return;
  }

  if (req.url === '/api/catalog' || req.url === '/api/catalog/') {
    try {
      const { rows } = await pool.query('SELECT id, name, price, stock FROM products ORDER BY id');
      res.writeHead(200, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify(rows));
    } catch (err) {
      log('error', 'database query failed', { error: err.message });
      res.writeHead(503, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ error: 'database unavailable' }));
    }
    return;
  }

  res.writeHead(404, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify({ error: 'not found' }));
});

server.listen(PORT, () => {
  log('info', `${SERVICE} listening on port ${PORT}`, { port: PORT });
});

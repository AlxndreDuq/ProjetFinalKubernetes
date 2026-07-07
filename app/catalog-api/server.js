const http = require('http');

const PORT = process.env.PORT || 3000;
const catalog = [
  { id: 1, name: 'Laptop Ultra', price: 1299, stock: 8 },
  { id: 2, name: 'Mouse Pro', price: 79, stock: 20 },
  { id: 3, name: 'Keyboard Air', price: 149, stock: 15 }
];

const server = http.createServer((req, res) => {
  if (req.url === '/healthz') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ status: 'ok', service: 'catalog-api' }));
    return;
  }

  if (req.url === '/api/catalog' || req.url === '/api/catalog/') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify(catalog));
    return;
  }

  res.writeHead(404, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify({ error: 'not found' }));
});

server.listen(PORT, () => {
  console.log(`catalog-api listening on port ${PORT}`);
});

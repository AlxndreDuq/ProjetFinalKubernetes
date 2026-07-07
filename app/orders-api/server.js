const http = require('http');

const PORT = process.env.PORT || 3001;
const orders = [
  { id: 1001, customer: 'Alice', total: 1378, status: 'paid' },
  { id: 1002, customer: 'Bob', total: 79, status: 'processing' }
];

const server = http.createServer((req, res) => {
  if (req.url === '/healthz') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ status: 'ok', service: 'orders-api' }));
    return;
  }

  if (req.url === '/api/orders' || req.url === '/api/orders/') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify(orders));
    return;
  }

  res.writeHead(404, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify({ error: 'not found' }));
});

server.listen(PORT, () => {
  console.log(`orders-api listening on port ${PORT}`);
});

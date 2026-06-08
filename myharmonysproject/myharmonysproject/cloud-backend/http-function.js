'use strict';

const http = require('http');
const { handleHttpRequest } = require('./index');

const port = Number(process.env.PORT || 8000);

http.createServer((req, res) => {
  let body = '';
  req.on('data', (chunk) => { body += chunk; });
  req.on('end', async () => {
    try {
      const result = await handleHttpRequest(req.method, new URL(req.url, `http://127.0.0.1:${port}`).pathname, req.headers, body);
      res.writeHead(result.statusCode, result.headers);
      res.end(result.body);
    } catch (error) {
      res.writeHead(500, { 'Content-Type': 'application/json' });
      res.end(JSON.stringify({ ok: false, error: error.message }));
    }
  });
}).listen(port, '0.0.0.0', () => {
  console.log(`Harmonys HTTP function listening on ${port}`);
});

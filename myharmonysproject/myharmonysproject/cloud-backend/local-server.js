'use strict';

const http = require('http');
const { handler } = require('./index');

const port = Number(process.env.PORT || 8787);

http.createServer(async (req, res) => {
  let body = '';
  req.on('data', (chunk) => { body += chunk; });
  req.on('end', async () => {
    const result = await handler({
      path: new URL(req.url, `http://localhost:${port}`).pathname,
      httpMethod: req.method,
      headers: req.headers,
      body
    });
    res.writeHead(result.statusCode, result.headers);
    res.end(result.body);
  });
}).listen(port, () => {
  console.log(`Harmonys secure IoTDA backend listening on http://localhost:${port}`);
});

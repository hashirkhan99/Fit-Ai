import { createServer } from 'node:http';
import { Readable } from 'node:stream';
import { pipeline } from 'node:stream/promises';

const models = new Set(['gemini-3.8-flash','gemini-3.6-flash','gemini-3.5-flash-lite']);
export function server(key, verify, request = fetch) {
  if (!key) throw Error('Missing server credential');
  let windowEnd = 0, count = 0;
  return createServer(async (req, res) => {
    const fail = (status, message) => {
      if (res.headersSent) return res.destroy();
      res.writeHead(status, {'Content-Type':'application/json'});
      res.end(JSON.stringify({error:{message}}));
    };
    try {
      const url = new URL(req.url, 'http://localhost');
      const model = url.searchParams.get('model');
      const stream = url.searchParams.get('stream') === '1';
      if (req.method !== 'POST' || url.pathname !== '/ai' || !models.has(model))
        return fail(404, 'Unknown route or model');
      const token = /^Bearer (\S+)$/.exec(req.headers.authorization || '');
      if (!token) return fail(401, 'Sign in to Fit AI');
      try { await verify(token[1]); } catch { return fail(401, 'Sign in again'); }
      if (Date.now() > windowEnd) { count = 0; windowEnd = Date.now()+60000; }
      if (++count > 30) return fail(429, 'Try again later');
      const chunks = [];
      let size = 0;
      for await (const chunk of req) {
        size += chunk.length;
        if (size > 12*1024*1024) return fail(413, 'Image too large');
        chunks.push(chunk);
      }
      let input;
      try { input = JSON.parse(Buffer.concat(chunks)); }
      catch { return fail(400, 'Invalid JSON'); }
      const cfg = input?.generationConfig;
      if (!Number.isInteger(cfg?.maxOutputTokens) || cfg.maxOutputTokens < 1 ||
          cfg.maxOutputTokens > 8192 || !Array.isArray(input.contents) ||
          input.contents.length > 12) return fail(400, 'Invalid request');
      const generationConfig = {maxOutputTokens:cfg.maxOutputTokens};
      if (cfg.thinkingConfig) generationConfig.thinkingConfig = {thinkingLevel:'low'};
      if (cfg.responseMimeType === 'application/json') generationConfig.responseMimeType = 'application/json';
      const action = stream ? 'streamGenerateContent?alt=sse' : 'generateContent';
      const upstream = await request('https://generativelanguage.googleapis.com/v1beta/models/'+model+':'+action,{
        method:'POST',redirect:'error',signal:AbortSignal.timeout(65000),
        headers:{'Content-Type':'application/json','x-goog-api-key':key},
        body:JSON.stringify({contents:input.contents,systemInstruction:input.systemInstruction,generationConfig})
      });
      if (!upstream.ok) {
        await upstream.body?.cancel();
        return fail(upstream.status,upstream.status===400 && cfg.thinkingConfig ?
          'Retry without thinking' : 'AI request failed');
      }
      res.writeHead(200,{'Content-Type':stream?'text/event-stream':'application/json','Cache-Control':'no-store'});
      await pipeline(Readable.fromWeb(upstream.body),res);
    } catch { fail(502, 'AI service unavailable'); }
  });
}

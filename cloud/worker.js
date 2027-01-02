import {createRemoteJWKSet, jwtVerify} from 'jose';
const jwks = createRemoteJWKSet(new URL('https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com'));
const project = 'fitai-b36e1';
const models = new Set(['gemini-3.8-flash','gemini-3.6-flash','gemini-3.5-flash-lite']);
async function verify(token) {
  const {payload} = await jwtVerify(token,jwks,{
    algorithms:['RS256'],issuer:'https://securetoken.google.com/'+project,
    audience:project,requiredClaims:['exp','iat','auth_time','sub']
  });
  const now=Date.now()/1000;
  if (!payload.sub || payload.sub.length>128 || payload.iat>now || payload.auth_time>now) throw Error();
  return payload.sub;
}
const fail=(status,message)=>Response.json({error:{message}},{status,headers:{'cache-control':'no-store'}});
export async function handle(req,env,authenticate=verify,send=fetch) {
  const url=new URL(req.url);
  if (url.pathname!=='/ai') return env.ASSETS.fetch(req);
  if (req.method!=='POST') return fail(405,'POST required');
  const token=/^Bearer (\S+)$/.exec(req.headers.get('Authorization')||'');
  if (!token) return fail(401,'Sign in to Fit AI');
  let uid;
  try {uid=await authenticate(token[1]);} catch {return fail(401,'Sign in again');}
  if (!env.GEMINI_API_KEY) return fail(403,'AI setup pending');
  if (!(await env.USER_LIMIT.limit({key:uid})).success) return fail(403,'Please wait a minute before trying again.');
  const model=url.searchParams.get('model');
  if (!models.has(model)) return fail(404,'Unknown model');
  const stream=url.searchParams.get('stream')==='1';
  const length=Number(req.headers.get('content-length'));
  if (!length || length>10*1024*1024) return fail(413,'Check image size');
  let body;
  try {body=await req.json();} catch {return fail(400,'Invalid JSON');}
  const cfg=body?.generationConfig;
  if (!Number.isInteger(cfg?.maxOutputTokens)||cfg.maxOutputTokens<1||cfg.maxOutputTokens>8192||
      !Array.isArray(body.contents)||!body.contents.length||body.contents.length>12) return fail(400,'Invalid request');
  const generationConfig={maxOutputTokens:cfg.maxOutputTokens};
  if(cfg.thinkingConfig) generationConfig.thinkingConfig={thinkingLevel:'low'};
  if(cfg.responseMimeType==='application/json') generationConfig.responseMimeType='application/json';
  const action=stream?'streamGenerateContent?alt=sse':'generateContent';
  try {
    const upstream=await send('https://generativelanguage.googleapis.com/v1beta/models/'+model+':'+action,{
      method:'POST',redirect:'manual',
      headers:{'Content-Type':'application/json','x-goog-api-key':env.GEMINI_API_KEY.trim()},
      body:JSON.stringify({contents:body.contents,systemInstruction:body.systemInstruction,generationConfig})
    });
    if(!upstream.ok){
      await upstream.body?.cancel();
      if(upstream.status>=300 && upstream.status<400) return fail(502,'Unexpected provider redirect');
      return fail(upstream.status,upstream.status===400&&cfg.thinkingConfig?'Retry without thinking':'AI request failed');
    }
    return new Response(upstream.body,{headers:{'Content-Type':stream?'text/event-stream':'application/json','Cache-Control':'no-store'}});
  }catch{return fail(502,'AI service unavailable');}
}
export default {fetch:(req,env)=>handle(req,env)};

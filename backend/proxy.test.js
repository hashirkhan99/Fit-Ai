import test from 'node:test';
import assert from 'node:assert/strict';
import { server } from './proxy.js';
test('authentication, JSON, SSE and sanitized errors', async t => {
  let calls=0;
  const app=server('test-only', async token=>assert.equal(token,'valid'), async (url,options)=>{
    calls++;
    assert.equal(options.headers['x-goog-api-key'],'test-only');
    assert.equal(options.headers.Authorization,undefined);
    if(calls===3) return new Response('test-only',{status:403});
    return new Response(url.endsWith('?alt=sse')?'data: ok\n\n':'{}');
  });
  await new Promise(resolve=>app.listen(0,'127.0.0.1',resolve));
  t.after(()=>app.close());
  const post=(stream,token='valid')=>fetch('http://127.0.0.1:'+app.address().port+'/ai?model=gemini-3.5-flash-lite&stream='+stream,{
    method:'POST',headers:{authorization:'Bearer '+token},
    body:JSON.stringify({contents:[{parts:[{text:'test'}]}],generationConfig:{maxOutputTokens:512}})
  });
  assert.equal((await post(0,'bad')).status,401);
  assert.equal(calls,0);
  assert.equal(await (await post(0)).text(),'{}');
  assert.equal(await (await post(1)).text(),'data: ok\n\n');
  const failure=await post(0);
  assert.equal(failure.status,403);
  assert.ok(!(await failure.text()).includes('test-only'));
});

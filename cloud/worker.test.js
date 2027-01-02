import {handle} from './worker.js'
import test from 'node:test'
import assert from 'node:assert/strict'
test('auth, limits and streaming with redacted upstream errors',async()=>{
  let limit=true, calls=0
  const env={USER_LIMIT:{limit:async()=>({success:limit})},GEMINI_API_KEY:'mock-only'}
  const body=JSON.stringify({contents:[{parts:[{text:'hi'}]}],generationConfig:{maxOutputTokens:256}})
  const run=(check,stream=0)=>handle(new Request('https://example.com/ai?model=gemini-3.5-flash-lite&stream='+stream,{method:'POST',headers:{authorization:'Bearer test','content-length':String(body.length)},body}),env,check,async(url,opts)=>{
    calls++
    assert.equal(opts.headers['x-goog-api-key'],'mock-only')
    assert.equal(opts.headers.authorization,undefined)
    return calls===3?new Response('mock-only',{status:403}):new Response(url.endsWith('alt=sse')?'data: test':'{}')
  })
  const ok=async()=>'test'
  assert.equal((await run(async()=>{throw Error()})).status,401)
  limit=false
  assert.equal((await run(ok)).status,403)
  assert.equal(calls,0)
  limit=true
  assert.equal(await (await run(ok)).text(),'{}')
  assert.equal(await (await run(ok,1)).text(),'data: test')
  assert.ok(!(await (await run(ok)).text()).includes('mock-only'))
})

import {chromium} from 'playwright-core'
const browser=await chromium.launch({channel:'chrome',headless:true})
try{
 const page=await browser.newPage({viewport:{width:420,height:810}})
 page.on('pageerror',e=>console.log(e.message.slice(0,120)))
 page.on('console',msg=>{if(msg.type()==='error')console.log(msg.text().replace(/AIza[\w-]+/g,'REDACTED').slice(0,160))})
 page.on('requestfailed',r=>console.log(new URL(r.url()).pathname.slice(0,75),r.failure()?.errorText))
 await page.goto('https://fitai-b36e1.goldview-alerts.workers.dev/',{waitUntil:'domcontentloaded',timeout:60000})
 await page.waitForTimeout(16000)
 console.log(await page.title(),await page.locator('flutter-view').count())
 await page.screenshot({path:process.env.TEMP+'/fitai-check.png'})
}finally{await browser.close()}

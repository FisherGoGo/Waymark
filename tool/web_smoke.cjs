const {chromium}=require("playwright"),fs=require("node:fs"),http=require("node:http"),path=require("node:path"),assert=require('node:assert/strict');
const root=path.resolve('build/web'),out='output/playwright';
fs.mkdirSync(out,{recursive:true});
const server=http.createServer((req,res)=>{
 const file=path.resolve(root,decodeURIComponent(req.url.split('?')[0].slice(1))||'index.html');
 if(!file.startsWith(root+path.sep)||!fs.existsSync(file)||!fs.statSync(file).isFile()){res.writeHead(404).end();return}
 res.setHeader('Content-Type',({'.js':'text/javascript','.wasm':'application/wasm','.html':'text/html','.json':'application/json'})[path.extname(file)]||'application/octet-stream');
 fs.createReadStream(file).pipe(res);
});
server.listen(0,'127.0.0.1',async()=>{
 let browser;
 try{
 browser=await chromium.launch({channel:'chrome',headless:true});
 const page=await browser.newPage({viewport:{width:1360,height:820}});
 page.setDefaultTimeout(9000);
 page.on('pageerror',e=>console.log(e.message));
 page.on('requestfailed', req=>{if(req.url().startsWith(base))console.log(req.url(),req.failure());});
 const base='http://127.0.0.1:'+server.address().port;
 await page.route('**/*',r=>r.request().url().startsWith(base+'/')?r.continue():r.abort());
 async function snapshot(name,activate=false){
   if(activate)await page.locator('flt-semantics-placeholder').dispatchEvent('click');
   await page.waitForTimeout(1200);
   const tree=await page.locator('body').ariaSnapshot();
   fs.writeFileSync(out+'/'+name+'.txt',tree);
   await page.screenshot({path:out+'/'+name+'.png'});
   console.log(tree.slice(0,400));
 }
 await page.goto(base);
 await snapshot('home',true);
 await page.getByText('开始学习',{exact:true}).first().click();
 await snapshot('study');
 await page.getByText('完成并继续',{exact:true}).first().click();
 await page.waitForTimeout(550);
 const data=await page.evaluate(()=>[localStorage.getItem('waymark.store'),localStorage.getItem('waymark.history')]);
 const archive=JSON.parse(data[0]);
 assert.equal(archive.progressByProgram[archive.activeProgramId].resumeStep,'light-2');
 assert.equal(JSON.parse(data[1]).store.schemaVersion,2);
 await page.reload();
 await snapshot('resumed',true);
 await page.getByText('继续学习',{exact:true}).first().click();
 await snapshot('second');
 assert.match(await page.locator('body').ariaSnapshot(),/第 2 节/);
 console.log('PASS: isolated Chrome persisted lesson 2 and a backup through a page reload.');
 }catch(e){console.error(String(e));process.exitCode=1}
 finally{await browser?.close();server.close();}
});

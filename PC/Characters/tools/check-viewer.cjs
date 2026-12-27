// Test the exact, unpacked HTML without visiting any destination.
const fs=require('node:fs')
const assert=require('node:assert/strict')
const {chromium}=require('playwright')
const input=process.argv[2]
if(!input)throw Error('Pass the extracted Hakobune.html')
async function check(){
 const browser=await chromium.launch({headless:true,executablePath:process.env.CHROMIUM||undefined,args:['--disable-gpu']})
 try{
  const page=await browser.newPage({offline:true,viewport:{width:1280,height:720}})
  const issues=[]
  page.on('pageerror',e=>issues.push(e.message))
  page.on('request',r=>{if(/^https?:/.test(r.url()))issues.push(r.url())})
  await page.setContent(fs.readFileSync(input,'utf8'),{waitUntil:'load'})
  const entries=await page.evaluate(async()=>{
   await document.fonts.ready
   return await Promise.all(all.map(async r=>{
    const im=new Image();im.src=r.image;await im.decode()
    return {id:r.id,name:r.name,w:im.naturalWidth,h:im.naturalHeight,video:r.video[1],original:r.source[1],sprite:r.sprite[1],d:r.face}
   }))
  })
  const ids=entries.map(r=>r.id)
  assert.equal(new Set(ids).size,entries.length)
  const key=k=>page.keyboard.press(k)
  const get=()=>page.evaluate(()=>[current.id,face,grid])
  const matches=()=>page.locator('#shelf button').evaluateAll(a=>a.map(x=>x.dataset.id))
  assert.deepEqual((await matches()).sort(),ids.slice().sort())
  let seen=0
  for(const r of entries){
   assert.deepEqual([r.w,r.h],[1408,704])
   await page.locator('[data-id="'+r.id+'"]').click()
   assert.deepEqual(await get(),[r.id,r.d,false])
   assert.equal(await page.textContent('#name'),r.name)
   const links=await page.locator('#open a,#links a').evaluateAll(nodes=>nodes.map(x=>x.href))
   assert.deepEqual(links.slice(0,3),[r.video,r.original,r.sprite])
   assert(links.every(x=>/^https:\/\/(raw\.githubusercontent\.com|github\.com)\/takutootaku1217-prog\/desert_rats\//.test(x)))
   const directions=new Set()
   for(let d=0;d<8;d++){
    await key('ArrowRight')
    const [dir,pressed,style,label]=await page.evaluate(()=>[
     face,Array.from($('views').children).findIndex(b=>b.getAttribute('aria-pressed')==='true'),
     getComputedStyle($('hero')).backgroundPosition,$('hero').getAttribute('aria-label')])
    assert.equal(dir,(r.d+d+1)%8)
    assert.equal(dir,pressed)
    assert(label.startsWith(r.name+'　'))
    directions.add(style)
    seen++
   }
   assert.equal(directions.size,8)
   await page.locator('#many').click()
   assert(!await page.isVisible('#hero'))
   assert.equal(await page.locator('#views button:visible').count(),8)
   await page.locator('#views button').nth(2).click()
   assert.deepEqual(await get(),[r.id,2,false])
   await key('ArrowLeft')
   assert.deepEqual(await get(),[r.id,1,false])
  }
  await key('ArrowDown');assert.equal((await get())[0],ids[0])
  await key('ArrowUp');assert.equal((await get())[0],ids.at(-1))
  for(const [term,name] of [['図鑑19','kamikumo'],['１９番','kamikumo'],['かみくも','kamikumo'],['カミクモ','kamikumo'],['Kamikumo','kamikumo'],['けむりうろ','kemuri'],['３１番','kemuri'],['アオカゼオオカミ','aogami'],['青髪オオカミ','aogami'],['とげら','togera'],['ピコリ','pico'],['図鑑01','zagra']]){
   if(!ids.includes(name))continue
   await page.fill('#query',term)
   assert((await matches()).includes(name),term)
  }
  await page.fill('#query','ロボット')
  const bots=await matches()
  for(const id of ['pico','punch','carry','eco'])if(ids.includes(id))assert(bots.includes(id))
  await key('Enter');assert.equal((await get())[0],bots[0])
  await page.fill('#query','zz_unknown!');assert.equal((await matches()).length,0)
  await page.fill('#query','')
  const widths=[320,360,390,430,610,640,768,900,915,1024,1120,1200,1280,1440,1920]
  for(const width of widths){
   await page.setViewportSize({width,height:820})
   if(width<=900){
    await page.click('#menu')
    assert(await page.isVisible('#query'))
    await page.fill('#query','とげら');await key('Enter')
    assert.equal((await get())[0],'togera')
    assert(!await page.isVisible('#query'))
    await page.click('#menu');await page.fill('#query','')
    await page.click('[data-id="aogami"]')
   }
   const overflow=await page.evaluate(()=>{
    const errors=[]
    for(const item of all){
     choose(item)
     for(const wide of [false,true]){
      mode(wide)
      if(document.documentElement.scrollWidth>window.innerWidth+1)errors.push([item.id,wide,'page',document.documentElement.scrollWidth,window.innerWidth])
      for(const x of document.querySelectorAll('.bar,.resource,.links,.info,.mast,.views,.views button,.openers,.footer,.stageBody')){
       if(x.clientWidth&&x.scrollWidth>x.clientWidth+1)errors.push([item.id,wide,x.className,x.scrollWidth,x.clientWidth])
      }
     }
    }
    mode(false)
    return errors
   })
   if(overflow.length)issues.push([width,overflow.length,overflow.slice(0,2)])
  }
  await page.setViewportSize({width:390,height:820})
  const art=await page.locator('#art').boundingBox()
  const start=(await get())[1]
  await page.mouse.move(art.x+art.width*.64,art.y+art.height*.5)
  await page.mouse.down()
  await page.mouse.move(art.x+art.width*.31,art.y+art.height*.5,{steps:4})
  await page.mouse.up()
  assert.equal((await get())[1],(start+1)%8)
  assert.deepEqual(issues,[])
  console.log('OK',entries.length,'entries,',seen,'directions,',widths.length,'widths, two view modes, keys, pointer, filters, no network')
 }finally{await browser.close()}
}
check().catch(e=>{console.error(e);process.exit(1)})

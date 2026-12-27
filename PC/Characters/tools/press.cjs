// Render contact cards and the A4-like field book using the actual offline viewer.
// Usage: node press.cjs /path/to/Hakobune.html /path/to/empty-output
'use strict'
const fs = require('node:fs')
const path = require('node:path')
const { chromium } = require('playwright')
const [input,out] = process.argv.slice(2)
if (!input || !out) throw Error('Expected HTML and output directory')
const file = p => path.join(out,p)
const width=900,height=1240
const meta='https://github.com/takutootaku1217-prog/desert_rats/'
async function build(){
  for(const name of ['Cards','Plates'])fs.mkdirSync(file(name),{recursive:true})
  const browser=await chromium.launch({
    executablePath:process.env.CHROMIUM||undefined,
    headless:true, args:['--disable-gpu','--disable-background-networking']
  })
  try{
    const context=await browser.newContext({viewport:{width,height},deviceScaleFactor:2,offline:true})
    const page=await context.newPage()
    const failures=[]
    page.on('pageerror',e=>failures.push(e.message))
    page.on('request',r=>{if(/^https?:/.test(r.url()))failures.push(r.url())})
    await page.setContent(fs.readFileSync(input,'utf8'),{waitUntil:'load'})
    await page.addStyleTag({path:path.join(__dirname,'print.css')})
    const book=await page.evaluate(async (repo)=>{
      const pages=$('pages'), toc=[]
      const root=repo+'tree/hakobune-pc/PC/Characters'
      const others=repo+'blob/hakobune-pc/PC/Characters/Cast.md'
      const arrow=(caption,path,cls='')=>{
        const a=el('a',cls,caption)
        a.setAttribute('href',path)
        return a
      }
      function base(id,caption,classes,trail){
        const s=el('section','folio '+classes)
        s.id='leaf-'+id
        const h=el('div','knots'),watermark=el('div','sail')
        watermark.innerHTML=rose()
        const a=arrow('ハコ舟','#index')
        a.insertAdjacentHTML('afterbegin',compass)
        h.append(a,el('div','pin'),arrow('キャラクター図鑑','#index'),el('small','',trail))
        s.append(watermark,h);pages.append(s)
        toc.push({name:caption,id})
        return s
      }
      const parts=(a,size)=>Array.from({length:Math.ceil(a.length/size)},(_,i)=>a.slice(i*size,i*size+size))
      // Keep up to two new arrivals on the preceding index instead of leaving
      // one or two cards alone on the next page.
      const entries=parts(front,10)
      if(entries.length>1 && entries.at(-1).length<=2){
        const tail=entries.pop()
        entries.at(-1).push(...tail)
      }
      const catalogues=[...entries.map((items,i)=>({items,index:i,id:i?'index'+i:'index',history:false})),
                        ...parts(old,3).map((items,i)=>({items,index:i,id:i?'history'+i:'history',history:true}))]
      for(const {items,index,id,history} of catalogues){
        const name=history?'以前の試作':'キャラクター図鑑'
        const count=history?old.length:front.length
        const s=base(id,name+(index?' '+(index+1):''),'sheet'+(history?' archive':''),(history?'試作の記録':'港の仲間と野生生物')+'　／　'+count+'体')
        const intro=el('div','sign'),info=el('div'),cards=el('div','boards')
        info.append(el('h1','',name+(index?' '+(index+1):'')),el('p','',history?'初期のデザインと動きを、制作当時の資料から紹介します。':'絵を選ぶと、8方向の姿と動きの見どころが開きます。'))
        intro.append(info,history?arrow('図鑑に戻る　↗','#index','transit'):old.length?arrow('以前の試作　↗','#history','transit'):arrow('GitHub　↗',root,'transit'))
        for(const r of items){
          const a=arrow('','#'+r.id,'token '+group(r).theme)
          a.dataset.key=r.id
          const thumb=el('div','thumb'),text=el('div','minitext')
          thumb.innerHTML=rose()
          thumb.append(sprite(r,r.face))
          text.append(el('div','tag',title(r)),el('h3','',r.name),el('div','caption',r.motion))
          a.append(thumb,text,el('div','wedge','↗'))
          cards.append(a)
        }
        if(items.length>10)cards.classList.add('dense')
        const last=items.at(-1)
        if(!history && items.length%2 && last?.placement){
          const pack=last.placement
          const quick=arrow('',last.sprite[1],'place')
          quick.append(el('span','',pack.engine+' '+pack.tested_version+'　／　配置用 ZIP'),
                       el('b','',last.name+'を配置する　↗'),
                       el('span','',pack.directions.length+'方向　・　'+pack.motions.length+'動作'))
          cards.append(quick)
        }
        s.append(intro,cards)
        if(history){
          const note=el('div','oldnote')
          note.append(el('span','','試作時の映像と制作元です。本編に登場する仲間や、翡翠の谷にいる生き物は右の一覧から探せます。'),arrow('本編の仲間・生物　↗',others))
          s.append(note)
        }
        for(const r of items){
          const p=base(r.id,r.name,'printplate '+group(r).theme,title(r))
          p.dataset.key=r.id
          p.dataset.index=id
          const top=el('div','profiletop'),face=el('div','face'),blurb=el('div','blurb')
          face.innerHTML=rose()
          face.append(sprite(r,r.face))
          blurb.append(el('div','spec',r.edition),el('h2','',r.name),el('h3','',r.role),el('div','rule'),el('b','',r.motion),el('p','',r.description))
          top.append(face,blurb)
          const subtitle=el('div','figlabel','8方向の姿')
          subtitle.append(el('span','','北から時計回り　／　同一個体の比較'))
          const grid=el('div','looks')
          for(const [i,dir] of ja.entries()){
            const cell=el('div','look'),cap=el('label','',dir)
            cap.append(el('small','',en[i]))
            cell.append(sprite(r,i),cap)
            grid.append(cell)
          }
          const trial=el('div','trial'),dest=el('div','dest'),extra=el('div','more')
          trial.append(el('b','',r.keys),el('span','',r.test))
          for(const [label,path] of [r.video,r.source,r.sprite]){
            const a=arrow(label,path);a.append(el('span','','↗'));dest.append(a)
          }
          extra.append(el('div','tiny',r.hint),arrow('GitHubで見る ↗',r.git))
          p.append(top,subtitle,grid,trial,dest,extra)
        }
      }
      const sheets=Array.from(pages.children)
      const number=n=>String(n).padStart(2,'0')
      for(const [i,p] of sheets.entries()){
        const f=el('footer')
        const isCover=p.classList.contains('sheet')
        const prev=isCover?arrow('GitHub で資料を見る　↗',root):arrow('←　一覧に戻る','#'+p.dataset.index)
        const leaf=catalogues.find(x=>x.id===toc[i].id)
        const further=leaf&&catalogues.find(x=>x.history===leaf.history&&x.index===leaf.index+1)
        const next=further?arrow('次の一覧　→','#'+further.id):arrow(i+1<sheets.length?(toc[i+1].name+'　→'):'表紙へ　→','#'+toc[(i+1)%sheets.length].id)
        f.append(prev,el('span','spread',number(i+1)+'  /  '+number(sheets.length)),next)
        p.append(f)
      }
      await document.fonts.ready
      await Promise.all(all.map(r=>{const im=new Image();im.src=r.image;return im.decode()}))
      const warnings=[]
      const links=sheets.map((p,i)=>{
        const box=p.getBoundingClientRect()
        const footer=p.querySelector('footer').getBoundingClientRect()
        const rect=x=>x.getBoundingClientRect()
        const difference=rect(p.querySelector('footer').previousElementSibling).bottom-footer.top
        if(difference>0.05)warnings.push([p.id,'footer overlap',difference])
        for(const x of p.querySelectorAll('.blurb,.token h3,.blurb h2,.blurb h3,.caption,.tag,.trial,.tiny,.dest>a,.knots,.wedge')){
          if(x.scrollWidth>x.clientWidth+1)warnings.push([p.id,x.className,x.textContent.slice(0,16),x.scrollWidth,x.clientWidth])
          if(x.className==='blurb'&&rect(x).height>398)warnings.push([p.id,'blurb',rect(x).height])
        }
        return {...toc[i],links:Array.from(p.querySelectorAll('a')).map(e=>{
          const b=rect(e)
          return {href:e.getAttribute('href'),x:b.left-box.left,y:b.top-box.top,w:b.width,h:b.height}
        })}
      })
      return {links,warnings}
    },meta)
    if(failures.length)throw Error(failures.join(' / '))
    if(book.warnings.length)console.log('Review:',JSON.stringify(book.warnings))
    fs.writeFileSync(file('links.json'),JSON.stringify(book.links,null,2))
    await page.pdf({path:file('book.pdf'),preferCSSPageSize:true,printBackground:true,tagged:false})
    async function save(element,name){
      await element.screenshot({type:'jpeg',quality:91,animations:'disabled',path:file(name+'.jpg'),timeout:15000})
    }
    await save(page.locator('.sheet').first(),'Cover')
    // The individual GitHub cards keep the original full-size artwork.
    await page.locator('.boards.dense').evaluateAll(rows=>rows.forEach(row=>row.classList.remove('dense')))
    for(const [selector,dir] of [['.sheet:not(.archive) .token','Cards/'],['.printplate','Plates/']]){
      for(const card of await page.locator(selector).all())await save(card,dir+await card.getAttribute('data-key'))
    }
    if(await page.locator('.archive').count())await save(page.locator('.archive .boards').first(),'Cards/archive')
    console.log(book.links.length+' pages, '+book.links.reduce((n,v)=>n+v.links.length,0)+' links')
    if(book.warnings.length)process.exitCode=2
  }finally{await browser.close()}
}
build().catch(err=>{console.error(err);process.exit(1)})

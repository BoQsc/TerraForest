// SPDX-License-Identifier: 0BSD
// Offline Canvas bake of the trader study. Output artwork is CC0-1.0.
const fs = require('node:fs'), path = require('node:path')
const { chromium } = require('playwright')

async function render(sheet) {
const masks = {}
let seed=162
function rand(){seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296}
function texture(id,w,h,paint){
 const c=document.createElement('canvas');c.width=w;c.height=h
 const g=c.getContext('2d');paint(g,w,h)
 return masks[id]=c
}
texture('grain',200,200,(g,w,h)=>{
 const pix=g.createImageData(w,h)
 for(let i=0;i<pix.data.length;i+=4){
  const c=rand()*255
  pix.data.set([c,c,c,255],i)
 }
 g.putImageData(pix,0,0)
})
function scratches(g,w,h,count,scale){
 for(let i=0;i<count;i++){
  const x=rand()*w,y=rand()*h
  const size=scale*(.2+rand()**7*2.7)
  g.globalAlpha=rand()*.83+.15
  g.beginPath()
  g.moveTo(x,y);g.lineTo(x+size*1.1,y-size*.8);g.lineTo(x+size*1.7,y+size*.3);g.lineTo(x+size*.3,y+size*.7);g.fill()
  if(rand()<.4)g.fillRect(x+size*2,y+size,size*.65,size*.35)
 }
 g.globalAlpha=1
}
texture('ink',720,165,(g,w,h)=>{
 g.fillRect(0,0,w,h);g.globalCompositeOperation='destination-out'
 scratches(g,w,h,2800,.88)
 for(let i=0;i<80;i++){
  g.globalAlpha=.2+rand()*.6;g.fillRect(rand()*w,rand()*h,rand()*7,.6)
 }
})
texture('brush',1200,240,(g,w,h)=>{
 const curve=x=>3*Math.sin(x/155)+2*Math.cos(x/27)+Math.sin(x/6)*1.3
 for(let x=14;x<w-15;x++){
  const a=10+curve(x)+rand()*5,b=h-11+curve(x+300)-rand()*6
  const edge=(x<52?Math.min(83,Math.max(0,125-3*x)):0)+(x>w-60?Math.min(84,Math.max(0,(x-1150)*4)):0)
  g.fillRect(x,a+edge,.999,b-a-edge*2)
 }
 for(let y=10;y<h-12;y++){
  let a=30+(h-y)/11-24*rand()+6*Math.sin(y*.35),b=w-39-22*rand()+20*Math.cos(y*.14)
  g.globalAlpha=.6+rand()*.4;g.fillRect(a,y,b-a,1.8)
 }
 for(let i=0;i<400;i++){
  let x=rand()*w,y=rand()<.5?rand()*20:h-rand()*20
  g.globalAlpha=rand();g.fillRect(x,y,rand()*145,rand()*1.45)
 }
 g.globalCompositeOperation='destination-out'
 scratches(g,w,h,2100,.92)
 for(let i=0;i<280;i++){
  g.globalAlpha=rand()*.55;g.fillRect(i%2?-50:w-rand()*105,rand()*h,rand()*141,rand()*2)
 }
})
texture('paper',600,850,(g,w,h)=>{
 g.beginPath()
 for(let x=0;x<w;x+=2)g.lineTo(x,7+rand()*5+2*Math.cos(x/11)+2*Math.sin(x/18))
 for(let y=0;y<h;y+=2)g.lineTo(w-5+rand()*3+1.5*Math.sin(y/34),y)
 for(let x=w;x>0;x-=2)g.lineTo(x,h-9-rand()*6-Math.cos(x/7)*2-4*Math.sin(x/34))
 for(let y=h;y>0;y-=2)g.lineTo(3+rand()*3+1*Math.cos(y/10),y)
 g.closePath();g.fill()
})
texture('lines',850,900,(g,w,h)=>{
 g.strokeStyle='#b8c5a5'
 for(let i=0;i<65;i++){
  const r=28+16*i
  g.globalAlpha=i%5===0?.85:.5;g.lineWidth=i%5===0?1.4:1
  g.beginPath()
  for(let n=0;n<600;n++){
   const a=n*Math.PI/295
   const z=r*(1+.07*Math.sin(a*6+i*.11)+.052*Math.cos(a*9+i*.054)+.019*Math.cos(a*15+i*.039)+.012*Math.sin(a*23+i*.02)+.005*Math.sin(a*47))
   g.lineTo(765+z*Math.cos(a),664+z*.81*Math.sin(a))
  }
  g.stroke()
 }
})

const spriteBoxes=[[0,0,309,315],[315,0,300,315],[625,0,316,315],[949,0,305,315],[0,318,300,298],[305,318,317,298],[624,318,315,298],[941,318,313,298],[0,618,300,318],[301,618,323,314],[626,618,312,314],[941,618,313,314],[0,940,302,314],[305,936,309,318],[616,936,319,318],[940,936,314,318]]
const sprite = new Image()
sprite.src=sheet
await sprite.decode()
const items=texture('items',448,448,(g)=>{
 g.imageSmoothingQuality='high'
 spriteBoxes.forEach(([x,y,w,h],i)=>{
  let k=108/Math.max(w,h)
  g.drawImage(sprite,x,y,w,h,112*(i%4)+(112-w*k)/2,112*Math.floor(i/4)+(112-h*k)/2,w*k,h*k)
 })
})
function print(name,w,h,colors,mask,grain,mode='overlay') {
 texture(name,w,h,(g)=>{
  let gradient=mask==='paper' ? g.createRadialGradient(w*.38,h*.3,0,w*.38,h*.3,w*.73) : g.createLinearGradient(0,0,w,h*.4)
  colors.forEach((v,i)=>gradient.addColorStop(i/(colors.length-1),v))
  g.fillStyle=gradient;g.fillRect(0,0,w,h)
  g.fillStyle=g.createPattern(masks.grain,'repeat')
  g.globalCompositeOperation=mode;g.globalAlpha=grain;g.fillRect(0,0,w,h)
  if (mask==='paper') {
   g.globalAlpha=.19;g.drawImage(masks.lines,-120,-130,870,910)
  }
  g.globalAlpha=1;g.globalCompositeOperation='destination-in'
  g.imageSmoothingQuality='high';g.drawImage(masks[mask],0,0,w,h)
 })
}
print('receipt',600,288,['#fff4cf','#f7e7c2','#e8d1a4'],'paper',.095,'multiply')
print('amber',592,116,['#efad4b','#ffd577','#f2b651'],'brush',.127)
print('green',592,116,['#243d33','#192c24'],'brush',.07)
print('action',556,76,['#1d402e','#0d271e'],'brush',.127)
const printSheet=texture('print',600,640,(g)=>{
 g.drawImage(masks.receipt,0,0)
 g.drawImage(masks.amber,0,292)
 g.drawImage(masks.green,0,412)
 g.drawImage(masks.action,0,532)
})
const g=printSheet.getContext('2d')
async function stamp(view,svg,rect) {
 const icon=new Image()
 icon.src='data:image/svg+xml;charset=utf-8,'+encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 '+view+'">'+svg+'</svg>')
 await icon.decode()
 g.drawImage(icon,...rect)
}
await stamp('32 32','<g fill="white"><circle cx="16" cy="16" r="13.8" fill="none" stroke="white" stroke-width="2.4"/><path fill-rule="evenodd" d="M27.3 16a11.3 11.3 0 1 1-22.6 0 11.3 11.3 0 1 1 22.6 0M16 6.7l-4.1 7 2-.4-3.25 4.65 2.4-.65-3.8 4.75 5.65-1.25v3.2h2.2v-3.2l5.65 1.25-3.8-4.75 2.4.65-3.25-4.65 2 .4z"/></g>',[560,532,40,40])
await stamp('36 56','<path fill="white" d="M17 0 14 9l-3.4 6 4-1.8-3.2 6.4-5.3 5.5 6-1.9-2.8 6.4-5.2 4.7 6.9-1.6-2.4 4.4-6.2 6.1 6-.6-8 7.3 15.8-2.6L16 56h4l-.7-8.8L36 50l-7-6.6 4 .3-6.1-7.1-2.3-4.1 6.2 2-6.2-7-1.8-4 5.5 1.6-5.7-6.5-2-5 3.2 1.8-3.2-5.8z"/>',[562,578,36,56])
const lines=texture('contours',360,540,(g)=>{
 g.drawImage(masks.lines,-144,-40,560,593)
 g.globalCompositeOperation='destination-in'
 const dark=g.createLinearGradient(0,0,360,540)
 dark.addColorStop(0,'#0000');dark.addColorStop(1,'#000')
 g.fillStyle=dark;g.fillRect(0,0,360,540)
})
return {items:items.toDataURL(),print:printSheet.toDataURL(),contours:lines.toDataURL()}
}

async function main() {
 const browser=await chromium.launch({executablePath:process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH,headless:true,args:['--disable-gpu']})
 try {
  const page=await browser.newPage()
  const sheet=fs.readFileSync(path.join(__dirname,'items.png'))
  const result=await page.evaluate(render,'data:image/png;base64,'+sheet.toString('base64'))
  process.stdout.write(JSON.stringify(result))
 } finally {await browser.close()}
}
main().catch(e=>{console.error(e);process.exitCode=1})

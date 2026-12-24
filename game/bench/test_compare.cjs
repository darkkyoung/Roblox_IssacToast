// Node 22+. Exercise the actual HTML script with a small DOM double and native File/Blob.
const fs=require('node:fs'), vm=require('node:vm'),assert=require('node:assert/strict')
const html=fs.readFileSync(__dirname+'/ToastRush-Compare-v1.html','utf8')
class Elem {
  constructor(){this.children=[]; this.value='';this.textContent=''}
  append(c){this.children.push(c)}
  add(c){if(!this.children.length)this.value=c.value;this.append(c)}
  replaceChildren(){this.children=[]}
  click(){this.onclick?.()}
}
const nodes=new Map()
function getElementById(id){if(!nodes.has(id))nodes.set(id,new Elem());return nodes.get(id)}
let csv
const context={document:{getElementById,createElement:()=>new Elem()},window:{},Option:class{constructor(txt,v){this.value=v}},File,Blob,TextDecoderStream,URL:{createObjectURL(blob){csv=blob}},setTimeout(){}}
vm.runInNewContext(html.split('<script>')[1].split('</script>')[0],context)
const el=getElementById
function sample(v,n,key,sec,fps,time=1798111590,id=2){
 return 'Studio TRBENCH1|p'+v+'|01234abc-11bb-42cc-aabb-ff000000123'+id+'|'+time+'|'+n+'|'+key+'|'+sec+'|'+fps+'|29.52|11.48|630.29|680.50|611.77|20|8|1440x820_off|END    -   Client - Main:760\r\n'
}
async function test(){
 const keys=['all','home','solo_d1_cook_6','coop4_d1_Fridge','change','tutorial_d0_cook_6']
 const files=[1,2].map(v=>new File(['x'.repeat(65500),keys.map((k,i)=>sample(v,10+i,k,81-i*15,45+v*4)).join(''),sample(v,1,'all',5,13),sample(v,3,'all',5,21,1798100900,3)],v+'.log'))
 await context.read(files,50)
 const cell=()=>el('rows').children[0].children[2].textContent
 assert.equal(el('rows').children.length,6);assert.equal(cell(),'49.0 → 53.0')
 assert.equal(el('p1').children.length,2)
 el('p1').value=el('p1').children[1].value;el('p1').onchange()
 assert.equal(cell(),'21.0 → 53.0')
 el('paste').value=sample(1,120,'all',99,54.3)+'\nMalformed |END\n'
 el('add').click()
 assert.equal(cell(),'54.3 → 53.0')
 el('csv').click()
 const text=await csv.text()
 assert(text.includes('싱글 쉬움 · 불판 6')&&text.includes('54.3')&&text.split('\r\n').length===7)
 assert(!text.includes('01234abc'))
 console.log('PASS HTML script under Node + DOM double, File streams, duplicate/out-of-order sessions, selector, paste, 6 scenes, clean CSV')
 if(process.argv[2]){
   await context.read([new File([fs.readFileSync(process.argv[2])],'actual.log')],50)
   assert.equal(cell(),'60.0 → 60.0')
   console.log('PASS mock Luau client print -> actual HTML parser',cell())
 }
}
test().catch(e=>{console.error(e);process.exitCode=1})

/** Editable native HTML screenshot composer. Never modifies raw phone captures. */
const fs = require('node:fs/promises');
const path = require('node:path');
const crypto = require('node:crypto');
const { pathToFileURL } = require('node:url');
const dependencyRoot = 'C:/Users/PC/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules';
const { chromium } = require(require.resolve('playwright', { paths: [dependencyRoot] }));
const sharp = require(require.resolve('sharp', { paths: [dependencyRoot] }));
const root = path.resolve(__dirname, '..');
const slugs = ['01-home', '02-fasting', '03-food', '04-library', '05-garden'];
const requested = process.argv.slice(2).length ? process.argv.slice(2) : slugs;
const hash = (bytes) => crypto.createHash('sha256').update(bytes).digest('hex');
async function main() {
 await fs.mkdir(path.join(root,'final'), {recursive:true});
 const browser = await chromium.launch({ headless:true, executablePath:'C:/Program Files/Google/Chrome/Application/chrome.exe' });
 try {
  const page = await browser.newPage({ viewport:{width:1200,height:2500}, deviceScaleFactor:1 });
  await page.goto(pathToFileURL(path.join(__dirname,'screenshots.html')).href);
  await page.evaluate(async()=>{await document.fonts.ready; await Promise.all(Array.from(document.images).map(img=>img.complete?Promise.resolve():new Promise(resolve=>{img.onload=resolve;img.onerror=resolve})));});
  const manifest=[];
  for(const slug of requested) {
   const raw=await fs.readFile(path.join(root,'raw',`${slug}.png`));
   const native=await sharp(raw).metadata();
   if(native.width!==1080||native.height!==2400) throw new Error(`Unexpected raw screenshot dimensions: ${slug}`);
   const layout=await page.locator(`[id="${slug}"]`).evaluate(el=>{
    const bounds=el.getBoundingClientRect();
    const text=Array.from(el.querySelectorAll('h1,.headline p')).map(node=>{const range=document.createRange();range.selectNodeContents(node);const rect=range.getBoundingClientRect();return {text:node.textContent,left:rect.left-bounds.left,right:rect.right-bounds.left,top:rect.top-bounds.top,bottom:rect.bottom-bounds.top};});
    return {fontsLoaded:document.fonts.check('700 64px Vazirmatn'),text};
   });
   if(!layout.fontsLoaded||layout.text.some(rect=>rect.left<25||rect.right>1055||rect.bottom>405)) throw new Error(`Text overflow or missing font: ${slug}: ${JSON.stringify(layout)}`);
   const screenshot=await page.locator(`[id="${slug}"]`).screenshot({type:'png'});
   const pngPath=path.join(root,'final',`${slug}.png`);
   await fs.writeFile(pngPath,screenshot);
   let quality=92;
   let jpeg=await sharp(screenshot).jpeg({quality,mozjpeg:true,chromaSubsampling:'4:4:4'}).toBuffer();
   while(jpeg.length>=1000000&&quality>70){quality-=3;jpeg=await sharp(screenshot).jpeg({quality,mozjpeg:true,chromaSubsampling:'4:4:4'}).toBuffer();}
   if(jpeg.length>=1000000) throw new Error(`JPG exceeds Bazaar limit: ${slug}`);
   await fs.writeFile(path.join(root,'final',`${slug}.jpg`),jpeg);
   const after=await fs.readFile(path.join(root,'raw',`${slug}.png`));
   if(hash(raw)!==hash(after)) throw new Error(`Raw capture changed during rendering: ${slug}`);
   manifest.push({slug,dimensions:{width:1080,height:2400},rawSha256:hash(raw),rawUnchangedDuringRender:true,pngSha256:hash(screenshot),jpgSha256:hash(jpeg),jpgBytes:jpeg.length,jpgQuality:quality,layout,composition:'Original capture embedded unchanged with CSS clip of top 110px and bottom 130px system bars. Native HTML headlines outside app capture.'});
   console.log(`${slug}: ${jpeg.length} bytes, quality ${quality}`);
  }
  const thumbnails=[];
  for(const [index,slug] of requested.entries()){
   const thumbnail=await sharp(path.join(root,'final',`${slug}.jpg`)).resize(270,600).toBuffer();
   thumbnails.push({input:thumbnail,left:index*270,top:0});
  }
  await sharp({create:{width:270*requested.length,height:600,channels:3,background:'#fbf7ed'}}).composite(thumbnails).jpeg({quality:90,mozjpeg:true}).toFile(path.join(root,'final',requested.length===5?'contact-sheet.jpg':'preview-contact-sheet.jpg'));
  const background=await fs.readFile(path.join(__dirname,'garden-backdrop.png'));
  const backgroundMetadata=await sharp(background).metadata();
  await fs.writeFile(path.join(__dirname,requested.length===5?'manifest.json':'preview-manifest.json'),JSON.stringify({createdAt:new Date().toISOString(),pipeline:'built-in image_gen background + native HTML/CSS Playwright headless renderer + Sharp export',generatedBackground:{file:'garden-backdrop.png',sha256:hash(background),width:backgroundMetadata.width,height:backgroundMetadata.height,prompt:'imagegen-prompt.txt',source:'C:/Users/PC/.codex/generated_images/01a11c61-ce06-7a93-913f-3f2b2e97ba3d/exec-9304d41c-f305-4e6b-8b22-3948e0f613fb.png'},allOriginalsPreserved:true,rendered:manifest},null,2));
 } finally {await browser.close();}
}
main().catch(error=>{console.error(error);process.exitCode=1;});

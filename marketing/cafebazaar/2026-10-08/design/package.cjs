/** Package exactly the five market JPGs. No app/source/capture files enter the ZIP. */
const fs = require('node:fs/promises');
const path = require('node:path');
const crypto = require('node:crypto');
const { execFileSync } = require('node:child_process');
const dependencyRoot = 'C:/Users/PC/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules';
const sharp = require(require.resolve('sharp', { paths:[dependencyRoot] }));
const root = path.resolve(__dirname, '..');
const names = ['01-home.jpg','02-fasting.jpg','03-food.jpg','04-library.jpg','05-garden.jpg'];
const sha256 = bytes => crypto.createHash('sha256').update(bytes).digest('hex');
const psLiteral = value => `'${value.replaceAll("'", "''")}'`;
async function main(){
 const manifest=JSON.parse(await fs.readFile(path.join(__dirname,'manifest.json'),'utf8'));
 if(manifest.rendered.length!==5) throw new Error('Render all five screenshots before packaging.');
 const checked=[];
 for(const name of names){
  const bytes=await fs.readFile(path.join(root,'final',name));
  const metadata=await sharp(bytes).metadata();
  const entry=manifest.rendered.find(item=>`${item.slug}.jpg`===name);
  if(bytes.length>=1000000||metadata.width!==1080||metadata.height!==2400||!entry||sha256(bytes)!==entry.jpgSha256) throw new Error(`Invalid or stale export: ${name}`);
  checked.push({name,bytes:bytes.length,sha256:sha256(bytes)});
 }
 const zipPath=path.join(root,'Fastino-CafeBazaar-FA-5shots.zip');
 const literalFiles=names.map(name=>psLiteral(path.join(root,'final',name))).join(',');
 const command=`$ErrorActionPreference='Stop'; Compress-Archive -LiteralPath @(${literalFiles}) -DestinationPath ${psLiteral(zipPath)} -CompressionLevel Optimal -Force`;
 execFileSync('powershell.exe',['-NoProfile','-NonInteractive','-Command',command],{stdio:['ignore','pipe','pipe']});
 // Standard-library ZIP validation only; Python is not used to process or edit images.
 const verify=`import hashlib,json,sys,zipfile
with zipfile.ZipFile(sys.argv[1]) as archive:
    assert archive.testzip() is None, 'ZIP CRC/integrity failure'
    result=[{'name':entry.filename,'bytes':entry.file_size,'sha256':hashlib.sha256(archive.read(entry)).hexdigest()} for entry in archive.infolist()]
    print(json.dumps(result))`;
 const archived=JSON.parse(execFileSync('C:/Python314/python.exe',['-c',verify,zipPath],{encoding:'utf8'}));
 if(archived.length!==5||archived.some(item=>!checked.some(expected=>expected.name===item.name&&expected.bytes===item.bytes&&expected.sha256===item.sha256))) throw new Error('Archive entries differ from the validated five JPGs.');
 const zip=await fs.readFile(zipPath);
 const report={createdAt:new Date().toISOString(),zipPath,zipBytes:zip.length,zipSha256:sha256(zip),crcIntegrityPassed:true,exactlyFiveJpgs:true,entries:archived};
 await fs.writeFile(path.join(__dirname,'package-verification.json'),JSON.stringify(report,null,2));
 console.log(JSON.stringify(report,null,2));
}
main().catch(error=>{console.error(error);process.exitCode=1;});

// Run with run.sh.
import {PDFDocument} from 'pdf-lib'; import {readSession,readCourseCode,fromFileName,withAi} from './reading.ts';
const g=globalThis as any; let key='k',own:string|undefined,pub:string|undefined,urls:string[]=[],refuse:string[]=[],calls:any[]=[],ai:any=()=>new Response('{}',{status:404});g.Deno={env:{get:(k:string)=>k==='SUPABASE_URL'?'http://api-gw:8000':k==='SUPABASE_PUBLIC_URL'?pub:k.includes('SERVICE')?'svc':k==='GEMINI_MODEL'?own:k==='GEMINI_API_KEY'?key:undefined}};
console.error=()=>{};console.warn=()=>{};
const C=[{id:'unilag',name:'University of Lagos',short_name:'UNILAG'}];let mats:any[]=[],up:any;
g.createClient=(url:string)=>(urls.push(url),{from:(t:string)=>{let rows=t==='campuses'?C as any[]:mats;const q:any={select:()=>q,limit:(n:number)=>(rows=rows.slice(0,n),q),eq:(k:string,v:any)=>(rows=rows.filter(r=>r[k]===v),q),maybeSingle:async()=>({data:rows[0]??null,error:null}),then:(f:any)=>f({data:rows,error:null})};return q},storage:{from:(bucket:string)=>({upload:async(n:string,b:any)=>{if(refuse.includes(bucket))return{error:{message:'no'}};up=b;return{error:null}}})}});
g.fetch=async(u:string,o:any)=>{calls.push({u,h:o.headers,b:JSON.parse(o.body)});return ai(u)};
const says=(o:any)=>()=>new Response(JSON.stringify({candidates:[{content:{parts:[{text:typeof o==='string'?o:JSON.stringify(o)}]}}]}));
await import('./index.ts');
const call=async(b:any)=>{calls=[];const r=await g.handler(new Request('http://x',{method:'POST',headers:{Authorization:'Bearer svc'},body:JSON.stringify({campusId:'unilag',...b})}));return{s:r.status,b:await r.json()}};
const ok=(n:string,c:any)=>{console.log(c?'ok  ':'FAIL',n);if(!c)process.exitCode=1};const PHOTOS:any={'p1.jpg':'/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/2wBDAQkJCQwLDBgNDRgyIRwhMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjL/wAARCAAIAAgDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwDi6KKK+ZP3E//Z','p2.png':'iVBORw0KGgoAAAANSUhEUgAAAAgAAAAICAIAAABLbSncAAAAE0lEQVR4nGNkaGDACpiwCw9WCQBqCACQJ5at+QAAAABJRU5ErkJggg==','p3.jpg':'/9j/4AAQSkZJRgABAQAAAQABAAD/2wBDAAgGBgcGBQgHBwcJCQgKDBQNDAsLDBkSEw8UHRofHh0aHBwgJC4nICIsIxwcKDcpLDAxNDQ0Hyc5PTgyPC4zNDL/2wBDAQkJCQwLDBgNDRgyIRwhMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjIyMjL/wAARCAAIAAgDASIAAhEBAxEB/8QAHwAAAQUBAQEBAQEAAAAAAAAAAAECAwQFBgcICQoL/8QAtRAAAgEDAwIEAwUFBAQAAAF9AQIDAAQRBRIhMUEGE1FhByJxFDKBkaEII0KxwRVS0fAkM2JyggkKFhcYGRolJicoKSo0NTY3ODk6Q0RFRkdISUpTVFVWV1hZWmNkZWZnaGlqc3R1dnd4eXqDhIWGh4iJipKTlJWWl5iZmqKjpKWmp6ipqrKztLW2t7i5usLDxMXGx8jJytLT1NXW19jZ2uHi4+Tl5ufo6erx8vP09fb3+Pn6/8QAHwEAAwEBAQEBAQEBAQAAAAAAAAECAwQFBgcICQoL/8QAtREAAgECBAQDBAcFBAQAAQJ3AAECAxEEBSExBhJBUQdhcRMiMoEIFEKRobHBCSMzUvAVYnLRChYkNOEl8RcYGRomJygpKjU2Nzg5OkNERUZHSElKU1RVVldYWVpjZGVmZ2hpanN0dXZ3eHl6goOEhYaHiImKkpOUlZaXmJmaoqOkpaanqKmqsrO0tba3uLm6wsPExcbHyMnK0tPU1dbX2Nna4uPk5ebn6Onq8vP09fb3+Pn6/9oADAMBAAIRAxEAPwDxyiiiv3E8w//Z'};const f=(p:string)=>PHOTOS[p];
for(const [a,b] of [['CSC 201 2022-2023','2022/2023'],['CSC201_2022_2023','2022/2023'],['x 2022/2023','2022/2023'],['2022-23 pq','2022/2023'],['1999-2000 2009 2015','' ],['2021-2024',''],['2099-2100','']] as any)ok('session '+a+' -> '+readSession(a),readSession(a)===b);
ok('IMG 123 is no course',readCourseCode('IMG_123')===''&&readCourseCode('IMG 123 CSC-201')==='CSC 201');
const n=fromFileName('MTH 111 2022-2023 Elementary Maths second semester.pdf');ok('file name read '+JSON.stringify(n),n.courseTitle==='Elementary Maths'&&n.semester==='Second Semester'&&n.level==='100 Level'&&n.department==='Mathematics');
ok('bad AI values ignored',(d=>d.courseCode===''&&d.level===''&&d.sessionYear===''&&d.materialType==='pastQuestion')(withAi(fromFileName('a.pdf'),{course_code:'unknown',level:'9',session_year:'soon',material_type:5})));
const d=await PDFDocument.create();d.addPage([595,842]);const pdf=Buffer.from(await d.save()).toString('base64');
let r=await call({fileBase64:pdf,fileName:'scan0001.pdf'});ok('retired model: tries both, key not in address',calls.length===2&&calls.every(c=>!c.u.includes('key=')&&c.h['x-goog-api-key']==='k'));
ok('unknown stays empty, flagged '+r.b.missing,r.b.success&&!r.b.aiRead&&r.b.missing.length===4&&!/GST|2023/.test(JSON.stringify(r.b.extractedMetadata)));
key='';r=await call({fileBase64:pdf,fileName:'scan.pdf'});ok('no key: still stamps, flagged',r.b.success&&!r.b.aiRead&&calls.length===0);key='k';
ai=(u:string)=>u.includes('3.1')?new Response('gone',{status:404}):says({course_code:'csc 201',course_title:'Data Structures',session_year:'2021/2022',semester:'First Semester',level:'200 Level',material_type:'pastQuestion',transcribed_questions:['a','b']})();
r=await call({fileBase64:pdf,fileName:'scan.pdf'});ok('second model used, details read',r.b.aiRead&&r.b.missing.length===0&&r.b.extractedMetadata.courseCode==='CSC 201'&&r.b.extractedMetadata.transcribedQuestions==='a\nb');
r=await call({fileBase64:f('p1.jpg'),extraPages:[f('p2.png'),f('p3.jpg')],fileName:'IMG_1.jpg'});const parts=calls[0].b.contents[0].parts;
ok('3 photos -> 3 pages; AI gets all, right types',(await PDFDocument.load(up)).getPageCount()===3&&parts.map((p:any)=>p.inline_data?.mime_type).join()===',image/jpeg,image/png,image/jpeg');
const h3=r.b.fileHash;r=await call({fileBase64:f('p1.jpg'),fileName:'a.jpg'});ok('joined paper has its own fingerprint',h3!==r.b.fileHash);
const big=Buffer.concat([Buffer.from(pdf,'base64'),Buffer.alloc(6e6,32)]).toString('base64');r=await call({fileBase64:big,fileName:'big.pdf'});ok('large file sent whole',calls[0].b.contents[0].parts[1].inline_data.data.length===big.length);
mats=[{id:9,campus_id:'unilag',file_hash:'z',course_code:'CSC 201',session_year:'2021/2022',material_type:'pastQuestion'}];
r=await call({fileBase64:pdf,fileName:'a.pdf'});ok('duplicate found',r.b.isDuplicate);r=await call({fileBase64:pdf,fileName:'a.pdf',allowDuplicate:true});ok('duplicate stamped when asked',r.b.success);
mats=[];r=await call({fileBase64:Buffer.from('PK\x03\x04 word').toString('base64'),fileName:'a.docx'});ok('Word refused: '+r.b.error,r.s===400);
r=await call({fileBase64:Buffer.from('%PDF-1.4 junk').toString('base64'),fileName:'a.pdf'});ok('damaged PDF refused: '+r.b.error,r.s===400);
r=await call({fileBase64:Buffer.from([255,216,1,2]).toString('base64'),fileName:'a.jpg'});ok('damaged photo refused: '+r.b.error,r.s===400);
ai=says('not json');r=await call({fileBase64:pdf,fileName:'a.pdf'});ok('garbled answer: flagged',r.b.success&&!r.b.aiRead);
ai=says({has_plaza_watermark:true});r=await call({fileBase64:pdf,fileName:'a.pdf'});ok('stamp seen by AI refused',r.s===400&&r.b.isWatermarkedByPlaza);
ai=says('Because.');r=await call({action:'solve-question',question:'why'});ok('study helper answers',r.b.explanation==='Because.'&&r.b.aiAnswered);
ai=()=>new Response('',{status:500});r=await call({action:'solve-question',question:'why'});ok('study helper admits failure',/can't answer/.test(r.b.explanation)&&!r.b.aiAnswered);

// Links people open must never use the internal address
ai=()=>new Response('',{status:500});const link=async()=>(await call({fileBase64:pdf,fileName:'CSC 201.pdf'}));
r=await link();ok('no public address set: '+r.b.processedFileUrl,r.b.processedFileUrl.startsWith('https://api.plazapro.shop/storage/v1/object/public/academic-docs/verified/CSC_201_'));
pub='https://files.example.test/';r=await link();ok('public address used: '+r.b.processedFileUrl,r.b.processedFileUrl.startsWith('https://files.example.test/storage/'));
refuse=['academic-docs'];r=await link();ok('fallback bucket link is public too',r.b.processedFileUrl.startsWith('https://files.example.test/storage/v1/object/public/marketplace-photos/'));
refuse=['academic-docs','marketplace-photos'];r=await link();ok('no link when nothing was saved',r.s===500&&!r.b.processedFileUrl);
ok('server calls still use the internal address',urls.length>0&&urls.every(u=>u==='http://api-gw:8000'));
refuse=[];
const kept={campus_id:'unilag',file_hash:'z',course_code:'CSC 201',session_year:'2021/2022',material_type:'pastQuestion'};
const paper={fileBase64:pdf,fileName:'CSC 201 2021_2022.pdf'};
mats=[{...kept,id:1,hidden_at:'2026-12-22'}];r=await call(paper);ok("a hidden sample doesn't block the real paper",r.b.success);
mats=[{...kept,id:1,hidden_at:'2026-12-22'},{...kept,id:2,hidden_at:null}];r=await call(paper);ok('a visible copy still counts',r.b.isDuplicate&&r.b.existingMaterial.id===2);

// Choosing a model
mats=[];const good=says({course_code:'CSC 201'}),first=(bad:any)=>(u:string)=>u.includes('3.1-flash-lite')?bad():good();
for(const [n,bad] of [['busy (503)',()=>new Response('',{status:503})],['over its limit (429)',()=>new Response('',{status:429})],['too slow',()=>{throw new DOMException('timed out','TimeoutError')}],['empty',says('')]] as any){
 ai=first(bad);r=await call(paper);ok('next model used when the first is '+n,r.b.aiRead&&calls.length===2)}
ai=()=>new Response('',{status:403});r=await call(paper);ok("a refused key isn't tried again",!r.b.aiRead&&calls.length===1);
own='gemini-3.5-flash';ai=()=>new Response('',{status:503});r=await call(paper);ok('chosen model goes first, none twice',calls.length===2&&calls[0].u.includes('3.5-flash:'));own=undefined;
const waits:number[]=[],real=AbortSignal.timeout;AbortSignal.timeout=(ms:number)=>(waits.push(ms),real.call(AbortSignal,ms));
await call(paper);await call({action:'solve-question',question:'x'});ok('waits in all: paper '+(waits[0]+waits[1])/1000+' s, question '+(waits[2]+waits[3])/1000+' s',waits[0]+waits[1]<=50000&&waits[2]+waits[3]<=24000);
ai=says([{course_code:'CSC 201',session_year:'2021/2022'}]);r=await call(paper);ok('answer wrapped in a list is read',r.b.aiRead&&r.b.extractedMetadata.courseCode==='CSC 201');
for(const x of [[],'"text"','null']){ai=says(x);r=await call(paper);ok('unusable answer flagged: '+JSON.stringify(x),r.b.success&&!r.b.aiRead)}

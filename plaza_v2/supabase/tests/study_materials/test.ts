// Run with run.sh.
import {PDFDocument} from 'pdf-lib'; import {readSession,readCourseCode,fromFileName,withAi} from './reading.ts'; import {tidy,parsePaper,wrap,photoTurn,layout,unclearCount,printable,cardLines,readDrawings,cut,compareReadings,sharpness,isBlurry,wholeDrawing,settled,isExact} from './paper.ts'; import {writeFileSync} from 'node:fs';
const g=globalThis as any; let key='k',own:string|undefined,pub:string|undefined,urls:string[]=[],refuse:string[]=[],calls:any[]=[],ai:any=()=>new Response('{}',{status:404});g.Deno={env:{get:(k:string)=>k==='SUPABASE_URL'?'http://api-gw:8000':k==='SUPABASE_PUBLIC_URL'?pub:k.includes('SERVICE')?'svc':k==='GEMINI_MODEL'?own:k==='GEMINI_API_KEY'?key:undefined}};
console.error=()=>{};console.warn=()=>{};
const C=[{id:'unilag',name:'University of Lagos',short_name:'UNILAG'}];let mats:any[]=[],up:any,saved:any={};
g.createClient=(url:string)=>(urls.push(url),{from:(t:string)=>{let rows=t==='campuses'?C as any[]:mats;const q:any={select:()=>q,limit:(n:number)=>(rows=rows.slice(0,n),q),eq:(k:string,v:any)=>(rows=rows.filter(r=>r[k]===v),q),maybeSingle:async()=>({data:rows[0]??null,error:null}),then:(f:any)=>f({data:rows,error:null})};return q},storage:{from:(bucket:string)=>({upload:async(n:string,b:any)=>{if(refuse.includes(bucket))return{error:{message:'no'}};saved[bucket+'/'+n]=b;if(bucket!=='paper-photos')up=b;return{error:null}}})}});
g.fetch=async(u:string,o:any)=>{calls.push({u,h:o.headers,b:JSON.parse(o.body)});return ai(u,o.body)};
const says=(o:any)=>(_?:any,asked='')=>/find the box/.test(asked)?new Response(JSON.stringify({candidates:[{content:{parts:[{text:JSON.stringify(o.drawings??[])}]}}]})):new Response(JSON.stringify({candidates:[{content:{parts:[{text:typeof o==='string'?o:JSON.stringify(o)}]}}]}));
await import('./index.ts');
const call=async(b:any)=>{calls=[];const r=await g.handler(new Request('http://x',{method:'POST',headers:{Authorization:'Bearer svc'},body:JSON.stringify({campusId:'unilag',useBlurry:true,...b})}));return{s:r.status,b:await r.json()}};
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
own='gemini-3.5-flash';ai=()=>new Response('',{status:503});r=await call(paper);ok('chosen model goes first, and once more at the end',calls.length===3&&calls[1].u.includes('3.1-flash-lite')&&calls[0].u.includes('3.5-flash:'));own=undefined;
const now=Date.now,realTimer=globalThis.setTimeout;(globalThis as any).setTimeout=(f:any,ms:number)=>realTimer(f,ms/50); // 50 times faster
const hang=()=>new Promise(()=>{});let t0=now();
ai=first(hang);r=await call(paper);ok('a hanging call: a second one answers after '+((now()-t0)*50/1000).toFixed(0)+' s',r.b.aiRead&&calls.length===2&&(now()-t0)*50<16000);
let tries=0;ai=()=>++tries<3?new Response('',{status:503}):good();r=await call(paper);ok('busy twice, then answers',r.b.aiRead&&calls.length===3);
t0=now();ai=hang;r=await call({action:'solve-question',question:'x'});ok('study helper gives up in time: '+((now()-t0)*50/1000).toFixed(0)+' s',(now()-t0)*50<30000&&/can't answer/.test(r.b.explanation));
(globalThis as any).setTimeout=realTimer;
ai=says([{course_code:'CSC 201',session_year:'2021/2022'}]);r=await call(paper);ok('answer wrapped in a list is read',r.b.aiRead&&r.b.extractedMetadata.courseCode==='CSC 201');
for(const x of [[],'"text"','null']){ai=says(x);r=await call(paper);ok('unusable answer flagged: '+JSON.stringify(x),r.b.success&&!r.b.aiRead)}

// A photo becomes a clean typed paper
ok('maths codes become signs: '+tidy('$x^{2}+\\frac{a}{b}$ \\leq \\sqrt{y_1} H_{2}O 10^{-3}'),tidy('$x^{2}+\\frac{a}{b}$ \\leq \\sqrt{y_1} H_{2}O 10^{-3}')==='x²+(a)/(b) ≤√(y₁) H₂O 10⁻³');
ok('naira, blanks and file_1 names stay',tidy('It costs $5 and ₦200. Fill ____ in my_file')==='It costs $5 and ₦200. Fill ____ in my_file');
const kinds=(t:string)=>parsePaper(t).map(b=>b.kind).join();
ok('parts of a paper told apart',kinds('Time: 2 hours\nSECTION A\n1. What is it? [5 marks]\n(a) one\n(i) two\nA. red\nB. blue\n[Diagram: a cell]\nx | y\n1 | 2\nPart of the reason is this.')==='text,section,question,part,sub,option,option,diagram,table,text');
ok('absolute value is no table',kinds('1. Solve |x − 2| = 5')==='question');
ok('marks pulled out',(parsePaper('2) Explain osmosis (10mks)')[0] as any).marks==='[10 marks]');
ok('long words broken',wrap('a '+'_'.repeat(300),50,s=>s.length).every(l=>l.length<=50));
const exif=(o:number)=>new Uint8Array([255,216,255,225,0,34,69,120,105,102,0,0,77,77,0,42,0,0,0,8,0,1,1,18,0,3,0,0,0,1,0,o,0,0,0,0,0,0]);
ok('sideways photos noticed',photoTurn(exif(6))===90&&photoTurn(exif(3))===180&&photoTurn(exif(8))===270&&photoTurn(exif(1))===0&&photoTurn(new Uint8Array([255,216,255,225,0,9,69,120,105,102]))===0);
const TEXT=`Time allowed: 2 hours
Instructions: Answer ALL questions in Section A and any TWO in Section B.
SECTION A
1. The derivative of x² + 3x is
A. 2x + 3
B. x + 3
C. 2x
D. 3
2. Which of these is a Nigerian language?
A. Yorùbá, spoken mostly in the south-west of the country and in Benin Republic
B. Ọ̀yọ́
3. The cost of the item was ₦[unclear].
SECTION B
4. (a) Define osmosis and explain, with two examples from everyday life in Nigeria, why it matters to farmers who add too much fertiliser to their soil. [5 marks]
(b) Solve for x: ∫(2x + 1)dx = 12, where 0 ≤ x ≤ π. [10 marks]
(i) State the method used.
(ii) Give the answer to 2 decimal places. [3 marks]
[Drawing 1: a plant cell with parts labelled A to E]
5. Use the table to find the mean and the variance.
Score | Frequency | Remark
10–19 | 4 | Low
20–29 | 11 | About average for this class
30–39 | 7 | High
`+Array.from({length:14},(_,i)=>`${i+6}. Discuss, with examples, the role of the state in the growth of small businesses since 1999, and say which policy worked best. [15 marks]`).join('\n');
mats=[];ai=says({course_code:'BIO 101',course_title:'General Biology',faculty:'Science',department:'Biological Sciences',session_year:'2022/2023',semester:'First Semester',level:'100 Level',material_type:'pastQuestion',paper_text:TEXT});
r=await call({fileBase64:f('p1.jpg'),extraPages:[f('p2.png')],fileName:'IMG_1.jpg',typeOut:true});let doc=await PDFDocument.load(up);const typed=doc.getPageCount();
ok('only typed pages: '+doc.getPageCount()+' pages',r.b.success&&typed>=2&&r.b.paperText.startsWith('Time allowed')&&r.b.unclear===1);
const cards=r.b.extractedMetadata.transcribedQuestions.split('\n');ok('one card per question or part: '+cards.length,cards.length===20&&cards[0]==='1. The derivative of x² + 3x is A. 2x + 3 B. x + 3 C. 2x D. 3'&&cards[3].startsWith('4(a) Define osmosis')&&cards[4].startsWith('4(b) Solve')&&/\(ii\) Give.*\[Drawing 1 is on the paper\]/.test(cards[4])&&/\[Table: Score \| Frequency \| Remark; 10–19/.test(cards[5]));
ok('the photos are kept privately, not in the paper',r.b.paper.photos.length===2&&r.b.paper.photos.every((p:string)=>saved['paper-photos/'+p])&&!doc.context.enumerateIndirectObjects().some(([,o]:any)=>String(o?.dict??'').includes('/Subtype /Image')));
ok('the AI is told to copy, not solve',/word for word/.test(calls[0].b.contents[0].parts[0].text)&&/Never answer/.test(calls[0].b.contents[0].parts[0].text));
if(process.env.OUT)writeFileSync(process.env.OUT,up);
ai=()=>{throw new Error('must not be asked')};mats=[];
r=await call({fileBase64:f('p1.jpg'),fileName:'IMG_1.jpg',paperText:'1. Corrected question?\n2. Another 😀 one',details:{courseCode:'bio 102',courseTitle:'Botany',sessionYear:'2020/2021',semester:'Second Semester',level:'100 Level',materialType:'pastQuestion'}});
ok('corrected words used, no AI',r.b.success&&calls.length===0&&r.b.extractedMetadata.courseCode==='BIO 102'&&/Corrected/.test(r.b.paperText)&&(await PDFDocument.load(up)).getPageCount()===1);
r=await call({fileBase64:f('p1.jpg'),fileName:'IMG_1.jpg',paperText:'  '});ok('empty text refused',r.s===400);
mats=[];ai=says({course_code:'BIO 101',paper_text:'[unclear] [unclear] [unclear] [unclear] [unclear]'});r=await call({fileBase64:f('p1.jpg'),fileName:'a.jpg',typeOut:true});ok('unreadable photo: the photo itself is stamped',r.b.success&&r.b.paperText===''&&(await PDFDocument.load(up)).getPageCount()===1);
ai=says({course_code:'BIO 101',paper_text:TEXT});r=await call({fileBase64:pdf,fileName:'a.pdf',typeOut:true});ok('PDFs stay as they are',r.b.paperText===''&&!/word for word/.test(calls[0].b.contents[0].parts[0].text)&&(await PDFDocument.load(up)).getPageCount()===1);

const has=new Set([...TEXT.normalize('NFC')].filter(c=>c!=='\n').map(c=>c.codePointAt(0)!));
ok('line breaks survive the font check',printable(TEXT,has).split('\n').length===TEXT.split('\n').length&&printable('a😀',has)==='a□');
const laid=layout({school:'X',faculty:'',department:'',exam:'',course:''},parsePaper(TEXT),(s:string,z:number)=>s.length*z*.55);
ok('every question is set out, inside the page',Array.from({length:19},(_,i)=>i+1).every(n=>laid.flat().some((d:any)=>d.s===`${n}.`))&&laid.flat().every((d:any)=>d.t==='line'?d.y2<=800&&d.x2<=546:d.y<=800&&d.x>=49&&d.x+d.s.length*d.size*.55<=547));

const fix={fileBase64:f('p1.jpg'),fileName:'IMG_1.jpg',paperText:'1. A corrected question?',details:{courseCode:'BIO 102',sessionYear:'2020/2021'}};
mats=[{...kept,course_code:'BIO 102',session_year:'2020/2021'}];r=await call(fix);ok('a corrected course code can reveal a duplicate',r.b.isDuplicate);
r=await call({...fix,allowDuplicate:true});ok('and is stamped when asked',r.b.success);
mats=[];ai=says({course_code:'BIO 101',paper_text:TEXT,transcribed_questions:'outline'});r=await call({fileBase64:f('p1.jpg'),fileName:'a.jpg'});
ok('older apps, which cannot check the words, get what they always got',r.b.paperText===''&&r.b.extractedMetadata.transcribedQuestions==='outline'&&(await PDFDocument.load(up)).getPageCount()===1);
ok('"4. (a)" is a question and its first part',kinds('4. (a) Define osmosis. [5 marks]\n(b) More')==='question,part,part'&&kinds('2(a) Define')==='question,part');

// Drawings
ok('odd boxes dropped',JSON.stringify(readDrawings([{n:1,photo:1,box_2d:[100,100,300,400]},{n:1,photo:1,box_2d:[0,0,900,900]},{n:2,photo:9,box_2d:[1,1,500,500]},{n:3,box_2d:[5,5,6,6]},{n:4,photo:1,box_2d:['a',1,2,3]},{n:5,photo:2,box:[-50,0,2000,500]},null],2))==='[{"n":1,"photo":1,"box":[100,100,300,400]},{"n":5,"photo":2,"box":[0,0,1000,500]}]');
const grid={width:10,height:10,data:Uint8Array.from({length:400},(_,i)=>i>>2)},bit=cut(grid,[200,300,500,700]);ok('cut takes just the box',bit.width===4&&bit.height===3&&bit.data[0]===23&&bit.data[bit.data.length-4]===46);
const D='1. Name the parts shown below. [5 marks]\n[Drawing 1: a plant cell]\n2. What does part A do in the cell?';
ai=says({course_code:'BIO 101',paper_text:D,drawings:[{n:1,photo:1,box_2d:[0,0,500,500]}]});r=await call({fileBase64:f('p1.jpg'),fileName:'a.jpg',typeOut:true});
const pics=async()=>(await PDFDocument.load(up)).context.enumerateIndirectObjects().filter(([,o]:any)=>String(o?.dict??'').includes('/Subtype /Image')).map(([,o]:any)=>String(o.dict).match(/\/Width (\d+)/)![1]).join();
ok('only the cut-out drawing is in the paper',/^[345]$/.test(await pics())&&r.b.drawings.length===1);
r=await call({fileBase64:f('p1.jpg'),fileName:'a.jpg',paperText:D,drawings:[{n:1,photo:1,box:[0,0,1000,1000]}],typeOut:true});ok('a moved box is used, without the AI',await pics()==='8'&&calls.length===0);
ai=says({course_code:'BIO 101',paper_text:D,drawings:[{n:1,photo:1,box_2d:[0,0,500,500]}]});r=await call({fileBase64:f('p2.png'),fileName:'a.png',typeOut:true});ok('a drawing that cannot be cut never stops the paper',r.b.success&&await pics()==='');
refuse=['paper-photos'];r=await call({fileBase64:f('p1.jpg'),fileName:'a.jpg',typeOut:true});ok('photos not kept: paper still made, and it says so',r.b.success&&r.b.paper===null);refuse=[];
mats=[{...kept,course_code:'BIO 101',session_year:'2020/2021',is_verified:false}];ai=says({course_code:'BIO 101',session_year:'2020/2021',paper_text:TEXT});r=await call({fileBase64:f('p1.jpg'),fileName:'a.jpg',typeOut:true});ok('a paper still waiting is no duplicate',r.b.success);
mats=[];ok('a handout stays line by line',cardLines('Cell theory\nAll living things have cells')==='Cell theory\nAll living things have cells');

// Two readings
const cmp=(a:string,b:string)=>compareReadings(a,b);
ok('raised and lowered codes: '+tidy('10^{-1} H_{3}O^{+} SO_{4}^{2-} x^10 2^-3'),tidy('10^{-1} H_{3}O^{+} SO_{4}^{2-} x^10 2^-3')==='10⁻¹ H₃O⁺ SO₄²⁻ x¹⁰ 2⁻³');
ok('plain H2O is left alone, not changed',tidy('H2O and 10-1')==='H2O and 10-1');
let c=cmp('1. A buffer has 2.5 × 10⁻³ mol/L of HO2 in the flask','1. A buffer has 2.5 × 10⁻¹ mol/L of H₃O⁺ in the flask')!;
ok('the blurry photo mistakes are caught: '+c.text,c.differences===2&&c.text.includes('[check: 10⁻³ ¦ 10⁻¹]')&&c.text.includes('[check: HO2 ¦ H₃O⁺]'));
ok('same words, other quotes, spaces and capitals: nothing marked',cmp('Define “osmosis”. y = 2x+1 AND then','Define "osmosis" y = 2x + 1 and then')!.differences===0);
ok('H2O against H₂O is marked, never swapped',cmp('The formula of water is H2O today','The formula of water is H₂O today')!.text.includes('[check: H2O ¦ H₂O]'));
c=cmp('1. One two three\n2. Four five six seven','1. One two three\n(b) A line the first missed\n2. Four five six seven')!;ok('a missed line shows: '+c.text.split('\n')[0],c.text.split('\n')[0]==='1. One two three [check: nothing ¦ ↵ (b) A line the first missed]'&&c.text.split('\n')[1]==='2. Four five six seven');
ok('unreadable in one reading',cmp('The cost was [unclear] naira in all','The cost was 500 naira in all')!.text==='The cost was [check: ? ¦ 500] naira in all');
ok('drawings are not compared',cmp('1. Name the parts of it\n[Drawing 1: a cell]\n2. Go on','1. Name the parts of it\n[Drawing 1: plant cell picture]\n2. Go on')!.differences===0);
ok('a different text is not merged',cmp('one two three four five six','a b c d e f')===null);
ok('unsettled places print as unclear',settled('Find [check: 10⁻³ ¦ 10⁻¹] now')==='Find [unclear] now');
ok('exact words told apart',['10⁻¹','H₂O','CO2','x²','=','π'].every(isExact)&&!['cell','ATP','(a)'].some(isExact));
{const big=Array.from({length:3000},(_,i)=>'w'+i%700).join(' '),t0=now();cmp(big,big.replace('w5 ','w6 '));ok('a long paper compares quickly',now()-t0<4000)}
// Photos
const jpeg=(await import('jpeg-js')).default,{readFileSync}=await import('node:fs');const shot=(n:string)=>jpeg.decode(readFileSync(process.env.PHOTOS+'/'+n+'.jpg'),{useTArray:true});
for(const n of ['clear','pages_1','pages_2','drawing','blurry']){const p=shot(n);ok(n+' sharpness '+sharpness(p).toFixed(2),isBlurry(p)===(n==='blurry'))}
const cell=shot('drawing');const whole=wholeDrawing(cell,[238,286,472,711]);ok('the box that cut off label A grows to include it: '+whole,whole[1]<=208&&whole[3]>=695);
const b64=(n:string)=>readFileSync(process.env.PHOTOS+'/'+n+'.jpg').toString('base64');
mats=[];ai=()=>{throw new Error('must not be asked')};r=await call({fileBase64:b64('clear'),extraPages:[b64('blurry')],fileName:'a.jpg',typeOut:true,useBlurry:false});ok('blurry: refused before the AI: '+r.b.message,calls.length===0&&!r.b.success&&r.b.blurry.join()==='2');
ai=(_:any,b:string)=>says({course_code:'BIO 101',paper_text:/proofreader/.test(b)?'1. A buffer has a concentration of 10^{-1} mol/L. Explain it.':'1. A buffer has a concentration of 10^{-3} mol/L. Explain it.'})();
r=await call({fileBase64:b64('blurry'),fileName:'a.jpg',typeOut:true});ok('used anyway: difference marked, admins told',r.b.differences===1&&r.b.readTwice&&r.b.paper.blurry.join()==='1'&&/\[unclear\]/.test(r.b.extractedMetadata.transcribedQuestions));
const sent=(k:number)=>JSON.stringify(calls[k].b.contents[0].parts.find((p:any)=>p.inline_data));ok('the second reading sees a sharpened copy',calls.length===2&&sent(0)!==sent(1));
ai=(_:any,b:string)=>/proofreader/.test(b)?new Response('',{status:500}):says({course_code:'BIO 101',paper_text:TEXT})();r=await call({fileBase64:b64('clear'),fileName:'a.jpg',typeOut:true});ok('second reading failed: paper kept, and it says so',r.b.success&&r.b.readTwice===false&&r.b.paperText.length>99);

// Nothing gives an answer away, tables compare cleanly, and a busy AI can be tried again
ok('descriptions removed: '+tidy('1. Name A.\n[Drawing 1: nucleus A, vacuole B]\n[Diagram of a cell wall]\nSee [Figure 3: the heart] here [6 marks]').split('\n').join(' / '),tidy('1. Name A.\n[Drawing 1: nucleus A, vacuole B]\n[Diagram of a cell wall]\nSee [Figure 3: the heart] here [6 marks]')==='1. Name A.\n[Drawing 1]\n[Drawing 2]\nSee [Drawing 3] here [6 marks]');
ok('outer | marks removed, heading line too',tidy('| Day | Height |\n|---|---|\n|1|2.0|\n| 2 |  |\n|x| + |y| = 3\n|x|')==='Day | Height\n1 | 2.0\n2 |\n|x| + |y| = 3\n|x|');
ok('so two styles of table match',cmp(tidy('1. The table shows it all\n| Day | Height |\n| 1 | 2.0 |'),tidy('1. The table shows it all\nDay | Height\n1 | 2.0'))!.differences===0);
ai=(_:any,b:string)=>says({course_code:'BIO 201',paper_text:'1. Name the parts labelled A, B and C in Fig. 1. [6 marks]\n[Drawing 1: nucleus A, vacuole B]\nFig. 1: A plant cell\n2. Describe the trend.',drawings:[{n:1,photo:1,box_2d:[240,206,452,695]}]})(_,b);
r=await call({fileBase64:b64('drawing'),fileName:'a.jpg',typeOut:true});ok('no answer anywhere in what is saved or sent',!/nucleus|vacuole/i.test(JSON.stringify(r.b))&&r.b.drawings.length===1);
ok('finding a drawing goes by the line before it',/after \\\\?.{0,3}1\. Name the parts/.test(JSON.stringify(calls.at(-1).b)));
{const pics=new Map([[1,{width:400,height:200,share:.5} as any]]),W=(t:string,z:number)=>t.length*z*.5,on=(m:any)=>layout({school:'',faculty:'',department:'',exam:'',course:''},parsePaper('1. Name it\n[Drawing 1]\nFig. 1: A plant cell\n2. Next'),W,m).flat().some((d:any)=>d.t==='text'&&d.s.includes('Fig. 1'));ok('caption once: in the picture, or typed when there is none',!on(pics)&&on(new Map()))}
ai=()=>new Response('',{status:503});r=await call({fileBase64:b64('clear'),fileName:'a.jpg',typeOut:true});ok('busy AI: nothing saved, can try again',r.b.retry===true&&!r.b.success);
ai=says({course_code:'BIO 101'});r=await call({fileBase64:b64('clear'),fileName:'a.jpg',typeOut:true,photoOnly:true});ok('or use the stamped photo',r.b.success&&!r.b.paperText);

const P={
  '.':null, K:'#11101f', k:'#3b2444', R:'#a8325b', r:'#df5574', S:'#f0b095', s:'#a96569',
  Y:'#e7bf47', y:'#fff0a0', B:'#293a63', b:'#52658b', W:'#f0f5ef', w:'#b7dbe2',
  C:'#6af7ff', M:'#ff3b9d', G:'#5a8f83', g:'#2d4d55', T:'#c9a453', D:'#0a101b',
  O:'#a95739', o:'#603342', V:'#725a9e', F:'#f2e7d8', f:'#a8324b', N:'#d6e9e8', n:'#5a6f85'
};

const characters=[
  {id:'rin',num:'01',name:'РИН',role:'ИГРОК / КАГУРА',tag:'МАСКА · ДОЖДЕВИК · КАТАНА',bio:'19 лет. Жёлтый дождевик, чёрно-красные волосы, белая лисья маска и катана за плечом.',pixels:[
    '......KKF.......','.....KKFFf......','....KKFFffK.....','....KKSSSSKK....','....KSSSSSSK....','....KSKSSKSK....','....KSSSSSSK....','.....KSSSSK.....','......kkkk......','....YYYYYYYY....','...YYYYYYYYYY...','...YYYBYYBYYY...','...YYYBBBBYYY...','...YYYYYYYYYY...','...YYYYYYYYYY...','....YYyYYyYY...N','....YYyYYyYY..NN','....YKKYYKKY..NN','....YKKYYKKY.NNN','.....KK..KK.....','.....KK..KK.....','....KK....KK....','....KK....KK....','................']},
  {id:'aya',num:'02',name:'АЯ',role:'СЕСТРА / ФЛЕШБЕК',tag:'ИДОЛ-УЛЫБКА',bio:'22 года. Старшая сестра. Белое платье, микрофон и усталые глаза за улыбкой.',pixels:[
    '....KKKKKKKK....','...KKRRRRRRKK...','..KKRRRRRRRRKK..','..KRRSSSSSSRRK..','..KRSSSSSSSSRK..','..KRSSKSSKSSRK..','..KRSSSSSSSSRK..','...KRRSSSSRRK...','....KKWWKK......','.....WWWW.......','....WWWWWW......','...WWCCCCWW.....','...WWCCCCWW.....','....WWWWWW......','....WWWWWW......','...WWWWWWWW.....','...WWWWWWWW.....','...WWWWWWWW.....','....WWWWWW......','.....WWWW.......','.....KKKK.......','.....KKKK.......','....KK..KK......','....KK..KK......']},
  {id:'mariko',num:'03',name:'МАРИКО',role:'КУРАТОР / HR',tag:'БЕЛЫЙ КОСТЮМ',bio:'47 лет. Бывшая кадровичка синдиката. Вежливый голос, идеальная осанка, ни пятна крови.',pixels:[
    '.....KKKKKK.....','....KKkkkkKK....','...KKkkkkkkKK...','...KkSSSSSSkK...','...KSSSSSSSSK...','...KSSTTSSSSK...','...KSSSSSSSSK...','....KSSSSSSK....','.....KKKKKK.....','....WWWWWWWW....','...WWWWWWWWWW...','...WWWWTTWWWW...','...WWWWWWWWWW...','...WWWWWWWWWW...','...WWWKWWKWWW...','...WWWKWWKWWW...','....WWWWWWWW....','....WWWWWWWW....','....WWWWWWWW....','.....KK..KK.....','.....KK..KK.....','....KK....KK....','....KK....KK....','................']},
  {id:'boss',num:'04',name:'БОСС',role:'НАГИНАТА / КЛАН',tag:'СТАРЫЙ КОДЕКС',bio:'50+. Ветеран якудза с татуировками ирэдзуми. Верит в кодекс, которого уже нет.',pixels:[
    '.....KKKKKK.....','....KKkkkkKK....','...KKkkkkkkKK...','...KSSSSSSSSK...','..KSSSSSSSSSSK..','..KSSGGSSGGSSK..','..KSSSSSSSSSSK..','...KSSSSSSSSK...','....KKKKKKKK....','...OOOGGGGOOO...','..OOOGGGGGGOOO..','..OOOOGGGGOOOO..','..OOOGGGGGGOOO..','...OOOOOOOOOO...','...OOOKKKKOOO...','...OOOOOOOOOO...','....OOOOOOOO....','....OOOOOOOO....','....OOOOOOOO....','.....KK..KK.....','....KKK..KKK....','...KKK....KKK...','..KKK......KKK..','...............T']},
  {id:'guard',num:'05',name:'ОХРАННИК',role:'СЛУЧАЙНЫЙ СВИДЕТЕЛЬ',tag:'ПЕРЕДАТЬ СООБЩЕНИЕ',bio:'20 лет. Слишком молодой для клана. Испуганный, но живой — зеркало, в котором Рин узнаёт себя.',pixels:[
    '......KKKK......','.....KKkkkkK....','....KKkkkkkkK...','....KSSSSSSSK...','....KSSSSSSSK...','....KSSKSSKSK...','....KSSSSSSSK...','.....KSSSSK.....','......KKKK......','....KKKKKKKK....','...KKKKKKKKKK...','...KKbKKKKbKK...','...KKKKKKKKKK...','...KKKKKKKKKK...','....KKKKKKKK....','....KKKKKKKK....','.....KKKKKK.....','.....KKKKKK.....','.....KKKKKK.....','.....KK..KK.....','.....KK..KK.....','....KK....KK....','....KK....KK....','................']}
];

function drawSprite(canvas,rows,scale=10){
  canvas.width=16*scale; canvas.height=24*scale; const ctx=canvas.getContext('2d'); ctx.imageSmoothingEnabled=false;
  for(let y=0;y<24;y++){const row=(rows[y]||'').padEnd(16,'.').slice(0,16);for(let x=0;x<16;x++){const color=P[row[x]];if(color){ctx.fillStyle=color;ctx.fillRect(x*scale,y*scale,scale,scale);}}}
}

function drawHero(canvas){
  const ctx=canvas.getContext('2d'), s=12; ctx.imageSmoothingEnabled=false; const w=48,h=64;
  const q=(x,y,ww,hh,c)=>{ctx.fillStyle=c;ctx.fillRect(x*s,y*s,ww*s,hh*s)};
  ctx.fillStyle='#080714';ctx.fillRect(0,0,canvas.width,canvas.height);
  // Magenta sun, palm and skyline: deliberately chunky pixel shapes.
  ctx.fillStyle='#d91b79';ctx.fillRect(4*s,8*s,28*s,2*s);ctx.fillRect(7*s,6*s,22*s,2*s);ctx.fillRect(10*s,4*s,16*s,2*s);ctx.fillRect(14*s,2*s,8*s,2*s);
  q(0,44,48,20,'#210f35'); q(0,51,48,13,'#3b124c');
  for(let i=0;i<13;i++){const x=(i*13)%48, bh=4+(i*7)%11;q(x,51-bh,5,bh,'#140d25');if(i%2===0)q(x+1,53-bh,1,1,'#ff3b9d');}
  q(6,20,1,31,'#160c29');q(4,21,3,1,'#160c29');q(2,23,5,1,'#160c29');q(1,26,6,1,'#160c29');q(7,18,2,1,'#160c29');q(9,16,2,1,'#160c29');
  // Shadow and reflected light.
  q(18,59,24,2,'#0a0815'); q(19,61,20,1,'#ff3b9d');q(22,62,13,1,'#9c1a75');
  // Katana behind her shoulder.
  q(12,27,2,22,'#171225');q(13,24,2,4,'#dce9e4');q(10,29,7,2,'#ffcf55');q(11,31,5,2,'#5f1e3c');
  // Hair mass and red underlayer.
  q(27,9,10,2,'#111021');q(24,11,16,4,'#111021');q(22,15,19,10,'#111021');q(24,24,15,5,'#111021');
  q(24,23,3,7,'#9b265c');q(27,27,3,5,'#cc376b');q(35,25,4,4,'#8c2059');q(38,18,3,6,'#35182f');
  // Face.
  q(29,16,9,9,'#e99786');q(31,17,7,8,'#f3b19a');q(30,22,2,2,'#a43b5d');q(36,22,2,1,'#221529');q(33,25,4,1,'#7b2c52');
  // Fox mask, one ear and red markings.
  q(36,11,7,8,'#f2e7d8');q(38,9,3,3,'#f2e7d8');q(42,8,2,4,'#f2e7d8');q(39,12,2,2,'#a8324b');q(41,15,2,1,'#a8324b');q(37,17,2,1,'#a8324b');q(39,18,4,1,'#a8324b');q(38,14,1,1,'#111021');q(42,14,1,1,'#111021');
  // Neck, scarf, school uniform.
  q(31,25,6,4,'#e99786');q(28,27,12,4,'#111021');q(31,28,6,3,'#a8324b');q(32,29,3,7,'#d13c67');
  // Raincoat body and sleeves.
  q(25,29,17,18,'#d99d31');q(27,28,13,19,'#f0b33e');q(23,31,5,14,'#e2a032');q(21,34,5,10,'#f0b33e');q(40,31,5,15,'#e2a032');q(44,35,3,9,'#f0b33e');
  q(26,31,2,14,'#ffe18a');q(39,31,2,14,'#a65f2b');q(29,38,10,2,'#6d2f4b');q(28,43,12,3,'#111021');q(23,42,4,3,'#111021');q(41,43,4,3,'#111021');
  // Hands and skirt.
  q(21,44,5,3,'#e99786');q(42,44,4,3,'#e99786');q(28,46,13,9,'#171526');q(26,48,17,3,'#242039');q(30,47,2,8,'#5b3d67');q(36,47,2,8,'#5b3d67');
  // Legs, one pink neon-lit stocking.
  q(29,54,6,7,'#f0b095');q(37,54,6,7,'#ef9b91');q(29,58,6,3,'#b83e70');q(37,58,6,3,'#6c294e');
  // Boots and magenta highlights.
  q(27,60,9,4,'#0d0f1a');q(37,60,9,4,'#0d0f1a');q(27,62,3,1,'#ff3b9d');q(40,62,3,1,'#ff3b9d');q(32,63,4,1,'#5b255b');q(43,63,4,1,'#5b255b');
  // Pixel glints.
  q(16,53,2,1,'#ff3b9d');q(9,57,1,2,'#6af7ff');q(45,51,2,1,'#6af7ff');q(5,47,1,1,'#ff3b9d');
}


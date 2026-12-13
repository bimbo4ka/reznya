(() => {
  const canvas = document.getElementById('game'), ctx = canvas.getContext('2d');
  const W = canvas.width, H = canvas.height;
  const $ = id => document.getElementById(id);
  const hud = $('hud'), intro = $('intro'), ending = $('ending'), dialogue = $('dialogue'), callout = $('callout');
  const keys = new Set();
  let mode = 'intro', last = 0, camera = {x:0,y:0}, raf;
  const masks = [
    {name:'КИСУНЕ', perk:'тихие добивания'}, {name:'ОНИ', perk:'больше урона · громче шаги'},
    {name:'ХАННЯ', perk:'враги дольше не замечают'}, {name:'ТЭНГУ', perk:'рывок сквозь двери'},
    {name:'КОШКА', perk:'вентиляция открыта'}, {name:'НОХ', perk:'все звуки приглушены'}
  ];
  let mask = 0, player, enemies, walls, ledger, exit, particles, rain, call, dialog, afterCall;

  function reset() {
    mode = 'playing'; mask=0;
    player = {x:112,y:518,r:12,alive:true,attack:0,invuln:0,step:0};
    enemies = [
      {x:262,y:142,r:14,dir:1,phase:0,dead:false,alert:0}, {x:446,y:260,r:14,dir:-1,phase:2,dead:false,alert:0},
      {x:665,y:155,r:14,dir:1,phase:3,dead:false,alert:0}, {x:818,y:380,r:14,dir:-1,phase:5,dead:false,alert:0},
      {x:540,y:514,r:14,dir:1,phase:7,dead:false,alert:0}
    ];
    walls = [
      {x:40,y:40,w:880,h:16}, {x:40,y:584,w:880,h:16}, {x:40,y:40,w:16,h:560}, {x:904,y:40,w:16,h:560},
      {x:170,y:86,w:18,h:172}, {x:170,y:330,w:18,h:174}, {x:322,y:40,w:18,h:95}, {x:322,y:214,w:18,h:165}, {x:322,y:458,w:18,h:142},
      {x:488,y:86,w:18,h:165}, {x:488,y:323,w:18,h:180}, {x:670,y:40,w:18,h:95}, {x:670,y:214,w:18,h:190}, {x:670,y:482,w:18,h:118},
      {x:780,y:86,w:18,h:140}, {x:780,y:285,w:18,h:190},
      {x:88,y:285,w:110,h:16}, {x:238,y:285,w:150,h:16}, {x:430,y:285,w:150,h:16}, {x:622,y:285,w:100,h:16}, {x:820,y:285,w:64,h:16}
    ];
    ledger={x:848,y:126,got:false}; exit={x:86,y:105}; particles=[]; rain=[];
    for(let i=0;i<145;i++) rain.push({x:Math.random()*W,y:Math.random()*H,l:7+Math.random()*14,s:320+Math.random()*240,a:.14+Math.random()*.3});
    call={active:true,text:'Завтра ещё одно собеседование. Адрес уже у тебя.'}; afterCall='start';
    dialog=null; camera={x:0,y:0}; $('status').textContent='ЦЕЛЬ ОБНОВЛЕНА';
    intro.classList.add('hidden'); ending.classList.add('hidden'); hud.classList.remove('hidden'); callout.classList.remove('hidden'); $('calloutText').textContent=call.text;
  }

  function rectHitCircle(c, r) { return c.x>r.x-c.r && c.x<r.x+r.w+c.r && c.y>r.y-c.r && c.y<r.y+r.h+c.r; }
  function blocked(nx,ny) { const c={x:nx,y:ny,r:player.r}; return walls.some(r=>rectHitCircle(c,r)); }
  function move(dt) {
    let dx=(keys.has('ArrowRight')||keys.has('d')?1:0)-(keys.has('ArrowLeft')||keys.has('a')?1:0);
    let dy=(keys.has('ArrowDown')||keys.has('s')?1:0)-(keys.has('ArrowUp')||keys.has('w')?1:0);
    if(!dx&&!dy)return; const len=Math.hypot(dx,dy)||1, speed=keys.has('Shift')?230:155;
    dx=dx/len*speed*dt;dy=dy/len*speed*dt; if(!blocked(player.x+dx,player.y))player.x+=dx;if(!blocked(player.x,player.y+dy))player.y+=dy;
    player.step+=dt*12;
  }
  function attack() {
    if(mode!=='playing'||player.attack>0)return; player.attack=.18;
    enemies.forEach(e=>{if(e.dead)return;const d=Math.hypot(e.x-player.x,e.y-player.y);if(d<43){e.dead=true;burst(e.x,e.y,'#ff3b9d',16);$('status').textContent='ЦЕЛЬ УСТРАНЕНА';}});
  }
  function interact() {
    if(mode==='playing' && !call.active && !dialog) {
      if(!ledger.got && Math.hypot(player.x-ledger.x,player.y-ledger.y)<42){ledger.got=true;burst(ledger.x,ledger.y,'#ffe35e',22);dialog={speaker:'РИН',text:'Ая… это не бухгалтерия. Это список девочек.',kind:'ledger'}; $('status').textContent='НАЙДЕНА ПАПКА';}
      else if(ledger.got && Math.hypot(player.x-exit.x,player.y-exit.y)<44){dialog={speaker:'КУРАТОР',text:'Молодец. Теперь возвращайся домой и жди следующего адреса.',kind:'exit'};}
    }
  }
  function cycleMask(){ if(mode!=='playing'||call.active||dialog)return; mask=(mask+1)%masks.length;$('maskName').textContent=masks[mask].name;$('maskPerk').textContent=masks[mask].perk; $('status').textContent='МАСКА СМЕНЕНА'; }
  function advance(){
    if(mode!=='playing')return;
    if(call.active){ call.active=false; $('status').textContent='ЗВОНОК ЗАВЕРШЁН'; return; }
    if(dialog){ if(dialog.kind==='ledger'){ dialog=null; } else if(dialog.kind==='exit'){ showEnding(); } }
  }
  function burst(x,y,color,n){for(let i=0;i<n;i++){const a=Math.random()*Math.PI*2,s=20+Math.random()*90;particles.push({x,y,vx:Math.cos(a)*s,vy:Math.sin(a)*s,t:.4+Math.random()*.5,color});}}
  function update(dt) {
    if(mode==='intro' || !rain) return;
    rain.forEach(r=>{r.y+=r.s*dt;r.x-=r.s*.12*dt;if(r.y>H+20){r.y=-20;r.x=Math.random()*W;}});
    particles.forEach(p=>{p.x+=p.vx*dt;p.y+=p.vy*dt;p.vx*=.97;p.vy*=.97;p.t-=dt;}); particles=particles.filter(p=>p.t>0);
    if(mode!=='playing')return;
    if(call.active){if(keys.has(' ')){call.active=false;keys.delete(' '); $('status').textContent='ЗВОНОК ЗАВЕРШЁН';}return;}
    if(dialog){if(keys.has(' ')){keys.delete(' ');if(dialog.kind==='ledger'){dialog=null;} else if(dialog.kind==='exit'){showEnding();}}return;}
    move(dt); player.attack=Math.max(0,player.attack-dt); player.invuln=Math.max(0,player.invuln-dt);
    enemies.forEach((e,i)=>{if(e.dead)return;e.phase+=dt; e.x+=e.dir*(24+Math.sin(e.phase)*8)*dt; const min=85+(i%2)*80,max=870-(i%3)*100;if(e.x<min||e.x>max)e.dir*=-1;
      const d=Math.hypot(e.x-player.x,e.y-player.y); const stealth=mask===2 ? .48 : 1; if(d<48*stealth)e.alert=1; else e.alert=Math.max(0,e.alert-dt*1.6);
      if(d<22 && player.invuln<=0){player.alive=false;mode='dead';$('status').textContent='ТЕБЯ УВИДЕЛИ';setTimeout(()=>showDeath(),650);}
    });
    if(ledger.got && Math.random()<dt*.6)burst(player.x,player.y,'#ffe35e',1);
  }
  function draw() {
    if(mode==='intro' || !walls || !player || !enemies || !ledger || !exit){
      ctx.fillStyle='#07111d'; ctx.fillRect(0,0,W,H); return;
    }
    ctx.clearRect(0,0,W,H); ctx.fillStyle='#07111d';ctx.fillRect(0,0,W,H);
    ctx.save(); ctx.translate(-camera.x,-camera.y); drawFloor(); walls.forEach(drawWall); drawExit(); if(!ledger.got)drawLedger(); enemies.forEach(drawEnemy); drawPlayer(); particles.forEach(p=>{ctx.globalAlpha=Math.max(0,p.t);ctx.fillStyle=p.color;ctx.fillRect(p.x-2,p.y-2,4,4);});ctx.globalAlpha=1;ctx.restore();
    ctx.strokeStyle='rgba(106,247,255,.22)';ctx.lineWidth=1;rain.forEach(r=>{ctx.globalAlpha=r.a;ctx.beginPath();ctx.moveTo(r.x,r.y);ctx.lineTo(r.x-4,r.y+r.l);ctx.stroke();});ctx.globalAlpha=1;
    if(mode==='dead'){ctx.fillStyle='rgba(28,0,20,.4)';ctx.fillRect(0,0,W,H);ctx.fillStyle='#ff3b9d';ctx.font='700 32px Rajdhani';ctx.textAlign='center';ctx.fillText('ОДИН УДАР',W/2,H/2);ctx.font='11px IBM Plex Mono';ctx.fillText('нажми R для мгновенного рестарта',W/2,H/2+30);}
  }
  function drawFloor(){for(let x=56;x<904;x+=48)for(let y=56;y<584;y+=48){ctx.fillStyle=((x+y)/48%2===0)?'#0b1a27':'#0a1723';ctx.fillRect(x,y,46,46);}ctx.strokeStyle='#132b3c';ctx.lineWidth=1;for(let x=56;x<904;x+=48){ctx.beginPath();ctx.moveTo(x,56);ctx.lineTo(x,584);ctx.stroke();}for(let y=56;y<584;y+=48){ctx.beginPath();ctx.moveTo(56,y);ctx.lineTo(904,y);ctx.stroke();}}
  function drawWall(r){ctx.fillStyle='#152b3b';ctx.fillRect(r.x,r.y,r.w,r.h);ctx.fillStyle='#2f6678';ctx.fillRect(r.x,r.y,r.w,3);ctx.fillStyle='#09131e';ctx.fillRect(r.x+3,r.y+6,r.w-6,Math.max(2,r.h-9));}
  function drawExit(){ctx.save();ctx.shadowBlur=16;ctx.shadowColor='#6af7ff';ctx.strokeStyle='#6af7ff';ctx.lineWidth=2;ctx.strokeRect(exit.x-17,exit.y-17,34,34);ctx.fillStyle='#6af7ff';ctx.globalAlpha=.2;ctx.fillRect(exit.x-17,exit.y-17,34,34);ctx.globalAlpha=1;ctx.font='10px IBM Plex Mono';ctx.fillText('ВЫХОД',exit.x-20,exit.y+30);ctx.restore();}
  function drawLedger(){ctx.save();ctx.shadowBlur=18;ctx.shadowColor='#ffe35e';ctx.fillStyle='#ffe35e';ctx.rotate(Math.sin(Date.now()/300)*.05);ctx.fillRect(ledger.x-10,ledger.y-13,20,26);ctx.fillStyle='#2a1b2b';ctx.fillRect(ledger.x-6,ledger.y-7,12,2);ctx.fillRect(ledger.x-6,ledger.y-1,9,2);ctx.restore();}
  function drawEnemy(e){ctx.save();ctx.translate(e.x,e.y);ctx.shadowBlur=e.alert?22:8;ctx.shadowColor=e.alert?'#ff3b9d':'#e54f78';ctx.fillStyle='#b72c5b';ctx.beginPath();ctx.arc(0,0,e.r,0,Math.PI*2);ctx.fill();ctx.fillStyle='#ff8ac1';ctx.fillRect(-6,-3,3,3);ctx.fillRect(3,-3,3,3);ctx.fillStyle='#141827';ctx.fillRect(-8,7,16,3);if(e.alert){ctx.strokeStyle='#ff3b9d';ctx.lineWidth=2;ctx.beginPath();ctx.arc(0,0,22+Math.sin(Date.now()/80)*2,0,Math.PI*2);ctx.stroke();}ctx.restore();}
  function drawPlayer(){ctx.save();ctx.translate(player.x,player.y);ctx.shadowBlur=22;ctx.shadowColor='#ffe35e';ctx.fillStyle='#ffe35e';ctx.beginPath();ctx.arc(0,0,player.r+2,0,Math.PI*2);ctx.fill();ctx.fillStyle='#182036';ctx.beginPath();ctx.arc(0,0,player.r-3,0,Math.PI*2);ctx.fill();ctx.fillStyle='#ffec8c';ctx.fillRect(-3,-6,6,4);ctx.fillStyle='#ff3b9d';ctx.fillRect(-5,8,10,3);if(player.attack>0){ctx.strokeStyle='#fff3a8';ctx.lineWidth=4;ctx.beginPath();ctx.arc(0,0,31,-.8,.8);ctx.stroke();}ctx.restore();}
  function showEnding(){mode='ending';hud.classList.add('hidden');dialogue.classList.add('hidden');ending.classList.remove('hidden');ending.innerHTML='<div class="screen-kicker">ГЛАВА 1 // ПАПКА НАЙДЕНА</div><h2>Момидзи<br><em>цветёт</em></h2><p>Рин кладёт папку на стол. Внутри — имена, возраста, адреса.<br><span class="accent">«Ты ещё танцуешь?»</span> — спрашивает голос в телефоне.<br>Она не отвечает.</p><button id="restartBtn">СЫГРАТЬ ЕЩЁ РАЗ</button><div class="controls">Прототип главы 1 · дальше: «Караоке для двоих»</div>';$('restartBtn').onclick=reset;$('status').textContent='ГЛАВА ЗАВЕРШЕНА';}
  function showDeath(){if(mode!=='dead')return;mode='playing';player.alive=true;player.x=112;player.y=518;player.invuln=1;enemies.forEach(e=>{e.dead=false;e.alert=0;});$('status').textContent='РЕСТАРТ';}
  function loop(t){const dt=Math.min(.033,(t-last)/1000||0);last=t;update(dt);draw();raf=requestAnimationFrame(loop);}
  window.addEventListener('keydown',e=>{const k=e.key.length===1?e.key.toLowerCase():e.key;if([' ','ArrowUp','ArrowDown','ArrowLeft','ArrowRight'].includes(e.key))e.preventDefault();keys.add(k);if(k===' '){if(mode==='playing'&&(call.active||dialog))advance();else if(mode==='playing')attack();}if(k==='e')interact();if(k==='m')cycleMask();if(k==='r'&&mode==='dead')showDeath();});
  window.addEventListener('keyup',e=>{const k=e.key.length===1?e.key.toLowerCase():e.key;keys.delete(k);});
  callout.addEventListener('click',advance); dialogue.addEventListener('click',advance);
  $('startBtn').onclick=reset; $('maskName').textContent=masks[0].name;$('maskPerk').textContent=masks[0].perk; requestAnimationFrame(loop);
})();

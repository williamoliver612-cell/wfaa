import Foundation

/// Páginas internas do WF Desk, abertas numa janela como qualquer site.
enum InternalPages {
    static func html(_ id: String) -> String {
        switch id {
        case "calculadora": return calculator
        case "jogos": return games
        case "arquivos": return files
        case "editor": return editor
        case "audio": return audio
        default: return "<html><body style='background:#1c1c1e;color:#fff;font-family:-apple-system'>Página não encontrada</body></html>"
        }
    }

    static let calculator = """
    <!doctype html><html lang="pt-BR"><head><meta charset="utf-8">
    <meta name="viewport" content="width=device-width,initial-scale=1,user-scalable=no">
    <title>Calculadora</title>
    <style>
    *{box-sizing:border-box;margin:0;padding:0;-webkit-user-select:none;user-select:none}
    html,body{height:100%;background:#1c1c1e;font-family:-apple-system,system-ui,sans-serif;color:#fff;overflow:hidden}
    .wrap{display:flex;flex-direction:column;height:100%;padding:14px}
    #display{flex:1;display:flex;align-items:flex-end;justify-content:flex-end;font-size:64px;font-weight:300;
      padding:0 8px 10px;overflow:hidden;white-space:nowrap;cursor:text}
    #expr{position:absolute;top:14px;right:22px;font-size:15px;color:#8e8e93}
    .grid{display:grid;grid-template-columns:repeat(4,1fr);gap:10px}
    button{height:58px;border:0;border-radius:29px;font-size:24px;font-family:inherit;color:#fff;background:#333336}
    button.fn{background:#a5a5aa;color:#000}
    button.op{background:#ff9f0a}
    button.op.on{background:#fff;color:#ff9f0a}
    button.zero{grid-column:span 2;text-align:left;padding-left:26px}
    button:active{filter:brightness(1.3)}
    #kbd{position:absolute;opacity:0;width:1px;height:1px;left:-10px;top:0}
    </style></head><body>
    <div class="wrap">
      <div id="expr"></div>
      <div id="display">0</div>
      <div class="grid">
        <button class="fn" data-k="C">AC</button><button class="fn" data-k="±">±</button>
        <button class="fn" data-k="%">%</button><button class="op" data-k="/">÷</button>
        <button data-k="7">7</button><button data-k="8">8</button><button data-k="9">9</button>
        <button class="op" data-k="*">×</button>
        <button data-k="4">4</button><button data-k="5">5</button><button data-k="6">6</button>
        <button class="op" data-k="-">−</button>
        <button data-k="1">1</button><button data-k="2">2</button><button data-k="3">3</button>
        <button class="op" data-k="+">+</button>
        <button class="zero" data-k="0">0</button><button data-k=",">,</button>
        <button class="op" data-k="=">=</button>
      </div>
    </div>
    <textarea id="kbd" aria-hidden="true"></textarea>
    <script>
    var cur='0',prev=null,op=null,fresh=true;
    var D=document.getElementById('display'),E=document.getElementById('expr'),K=document.getElementById('kbd');
    function fmt(s){var n=s.replace(',','.');if(n==='Erro')return n;var parts=s.split(',');
      var i=parts[0].replace('-','');i=i.replace(/\\B(?=(\\d{3})+(?!\\d))/g,'.');
      return (s[0]==='-'?'-':'')+i+(parts.length>1?','+parts[1]:'');}
    function num(s){return parseFloat(s.replace(',','.'));}
    function out(n){if(!isFinite(n))return 'Erro';var r=parseFloat(n.toPrecision(12));return String(r).replace('.',',');}
    function render(){D.textContent=fmt(cur);var L=D.textContent.length;D.style.fontSize=(L>9?Math.max(28,64-(L-9)*5):64)+'px';
      document.querySelectorAll('.op').forEach(function(b){b.classList.toggle('on',b.dataset.k===op&&fresh&&op!=='=');});
      E.textContent=prev!==null&&op?fmt(prev)+' '+({'/':'÷','*':'×','-':'−','+':'+'})[op]:'';}
    function calc(a,b,o){a=num(a);b=num(b);switch(o){case '+':return a+b;case '-':return a-b;case '*':return a*b;case '/':return b===0?NaN:a/b;}return b;}
    function press(k){
      if(/[0-9]/.test(k)){if(fresh||cur==='0'){cur=k;fresh=false;}else if(cur.replace(/[-,]/g,'').length<15){cur+=k;}}
      else if(k===','||k==='.'){if(fresh){cur='0,';fresh=false;}else if(cur.indexOf(',')<0){cur+=',';}}
      else if(k==='C'){cur='0';prev=null;op=null;fresh=true;}
      else if(k==='±'){if(cur!=='0')cur=cur[0]==='-'?cur.slice(1):'-'+cur;}
      else if(k==='%'){cur=out(num(cur)/100);}
      else if(k==='back'){if(!fresh){cur=cur.length>1?cur.slice(0,-1):'0';if(cur==='-')cur='0';}}
      else if('+-*/'.indexOf(k)>=0){if(prev!==null&&op&&!fresh){cur=out(calc(prev,cur,op));}prev=cur;op=k;fresh=true;}
      else if(k==='='||k==='Enter'){if(prev!==null&&op){cur=out(calc(prev,cur,op));prev=null;op=null;fresh=true;}}
      render();}
    document.querySelectorAll('button').forEach(function(b){b.addEventListener('click',function(){press(b.dataset.k);});});
    D.addEventListener('click',function(){K.focus();});
    K.addEventListener('input',function(e){
      if(e.inputType&&e.inputType.indexOf('delete')===0){press('back');}
      else{var t=K.value;for(var i=0;i<t.length;i++){var c=t[i];
        if(c==='x'||c==='X')c='*';if(c===':')c='/';if(c==='\\n')c='=';press(c);}}
      K.value='';});
    K.addEventListener('keydown',function(e){if(e.key==='Enter'){e.preventDefault();press('=');}});
    document.addEventListener('keydown',function(e){if(document.activeElement===K)return;
      var k=e.key;if(k==='Enter')k='=';if(k==='Backspace')k='back';if(k==='Escape')k='C';press(k);});
    render();
    </script></body></html>
    """

    static let games = """
    <!doctype html><html lang="pt-BR"><head><meta charset="utf-8">
    <meta name="viewport" content="width=device-width,initial-scale=1">
    <title>DeskGames</title>
    <style>
    *{box-sizing:border-box;margin:0;padding:0}
    body{min-height:100vh;background:radial-gradient(circle at 80% 0%,#3b2a7a 0%,#14121f 55%);font-family:-apple-system,system-ui,sans-serif;color:#fff;padding:48px}
    h1{font-size:34px;font-weight:700;margin-bottom:6px}
    p.sub{color:#a1a1aa;margin-bottom:32px}
    h2{font-size:15px;text-transform:uppercase;letter-spacing:.08em;color:#a78bfa;margin:28px 0 14px}
    .grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(230px,1fr));gap:16px}
    a.card{display:flex;gap:14px;align-items:center;padding:18px;border-radius:18px;text-decoration:none;color:#fff;
      background:rgba(255,255,255,.07);border:1px solid rgba(255,255,255,.1)}
    a.card:hover{background:rgba(255,255,255,.12)}
    a.card img{width:44px;height:44px;border-radius:11px;background:#fff;padding:5px}
    a.card b{display:block;font-size:16px}
    a.card span{font-size:13px;color:#a1a1aa}
    </style></head><body>
    <h1>DeskGames</h1>
    <p class="sub">Jogos online e serviços de jogos na nuvem. Clique para abrir nesta janela.</p>
    <h2>Jogos no navegador</h2>
    <div class="grid">
      <a class="card" href="https://poki.com/br"><img src="https://www.google.com/s2/favicons?domain=poki.com&sz=128"><div><b>Poki</b><span>Milhares de jogos grátis</span></div></a>
      <a class="card" href="https://www.crazygames.com.br"><img src="https://www.google.com/s2/favicons?domain=crazygames.com&sz=128"><div><b>CrazyGames</b><span>Jogos casuais e multiplayer</span></div></a>
      <a class="card" href="https://lichess.org"><img src="https://www.google.com/s2/favicons?domain=lichess.org&sz=128"><div><b>Lichess</b><span>Xadrez online gratuito</span></div></a>
      <a class="card" href="https://www.chess.com/play"><img src="https://www.google.com/s2/favicons?domain=chess.com&sz=128"><div><b>Chess.com</b><span>Xadrez contra pessoas e bots</span></div></a>
      <a class="card" href="https://www.nytimes.com/games/wordle/index.html"><img src="https://www.google.com/s2/favicons?domain=nytimes.com&sz=128"><div><b>Wordle</b><span>Palavra do dia (inglês)</span></div></a>
      <a class="card" href="https://term.ooo"><img src="https://www.google.com/s2/favicons?domain=term.ooo&sz=128"><div><b>Termo</b><span>Palavra do dia em português</span></div></a>
    </div>
    <h2>Jogos na nuvem</h2>
    <div class="grid">
      <a class="card" href="https://www.xbox.com/pt-BR/play"><img src="https://www.google.com/s2/favicons?domain=xbox.com&sz=128"><div><b>Xbox Cloud Gaming</b><span>Requer Game Pass Ultimate</span></div></a>
      <a class="card" href="https://play.geforcenow.com"><img src="https://www.google.com/s2/favicons?domain=nvidia.com&sz=128"><div><b>GeForce NOW</b><span>Seus jogos de PC na nuvem</span></div></a>
    </div>
    </body></html>
    """

    static let files = """
    <!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
    <title>Arquivos</title>
    <style>
    :root{--bg:#1c1c1e;--side:#232326;--line:rgba(255,255,255,.08);--txt:#f5f5f7;--sub:#9a9aa0;--acc:#0a84ff}
    *{box-sizing:border-box;margin:0;padding:0}
    html,body{height:100%;background:var(--bg);color:var(--txt);font-family:-apple-system,system-ui,sans-serif;font-size:14px;overflow:hidden;-webkit-user-select:none;user-select:none}
    .app{display:flex;height:100%}
    aside{width:210px;background:var(--side);border-right:1px solid var(--line);padding:14px 10px;overflow:auto;flex-shrink:0}
    aside h4{font-size:11px;color:var(--sub);text-transform:uppercase;letter-spacing:.06em;margin:14px 8px 6px}
    .nav{display:flex;align-items:center;gap:9px;padding:7px 9px;border-radius:7px}
    .nav.on{background:rgba(255,255,255,.12)}
    .dot{width:11px;height:11px;border-radius:50%;display:inline-block}
    main{flex:1;display:flex;flex-direction:column;min-width:0}
    .bar{display:flex;align-items:center;gap:6px;padding:9px 12px;border-bottom:1px solid var(--line);flex-wrap:wrap}
    .crumbs{flex:1;min-width:120px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
    button{background:rgba(255,255,255,.08);color:var(--txt);border:1px solid var(--line);border-radius:7px;padding:6px 10px;font:inherit;font-size:13px}
    button:disabled{opacity:.3}
    button.pri{background:var(--acc);border-color:var(--acc)}
    input.search{background:rgba(255,255,255,.08);border:1px solid var(--line);border-radius:7px;color:var(--txt);padding:6px 10px;width:180px;font:inherit}
    .grid{flex:1;overflow:auto;padding:16px;display:grid;grid-template-columns:repeat(auto-fill,minmax(112px,1fr));gap:8px;align-content:start}
    .item{display:flex;flex-direction:column;align-items:center;gap:6px;padding:10px 6px;border-radius:10px;text-align:center}
    .item.sel{background:rgba(10,132,255,.35)}
    .ico{font-size:44px;line-height:52px}
    .name{font-size:12px;word-break:break-word;max-height:32px;overflow:hidden}
    .tags{display:flex;gap:3px;height:8px}
    .tags span{width:8px;height:8px;border-radius:50%}
    .status{padding:7px 14px;border-top:1px solid var(--line);color:var(--sub);font-size:12px;display:flex;justify-content:space-between}
    .empty{color:var(--sub);padding:40px;grid-column:1/-1;text-align:center;line-height:1.6}
    .modal{position:fixed;inset:0;background:rgba(0,0,0,.45);display:none;align-items:center;justify-content:center}
    .modal.show{display:flex}
    .box{background:#2c2c2e;border:1px solid var(--line);border-radius:14px;padding:20px;width:360px}
    .box h3{margin-bottom:12px;font-size:16px}
    .box input{width:100%;background:#1c1c1e;border:1px solid var(--line);border-radius:8px;padding:9px;color:var(--txt);font:inherit;margin-bottom:14px}
    .row{display:flex;gap:8px;justify-content:flex-end}
    .menu{position:fixed;background:#2c2c2e;border:1px solid var(--line);border-radius:10px;padding:6px;display:none;z-index:5}
    .menu div{padding:7px 12px;border-radius:6px;display:flex;gap:8px;align-items:center}
    </style></head><body>
    <div class="app">
     <aside id="side"></aside>
     <main>
      <div class="bar">
       <button id="up" data-nofocus>⬆︎ Voltar</button>
       <div class="crumbs" id="crumbs">Início</div>
       <input class="search" id="q" placeholder="Buscar arquivos">
       <button id="bNew" data-nofocus>Nova Pasta</button>
       <button id="bImport" class="pri" data-nofocus>Importar do iPhone</button>
      </div>
      <div class="bar" id="actions">
       <button data-a="open" data-nofocus>Abrir</button>
       <button data-a="rename" data-nofocus>Renomear</button>
       <button data-a="copy" data-nofocus>Copiar</button>
       <button data-a="cut" data-nofocus>Recortar</button>
       <button data-a="paste" data-nofocus>Colar</button>
       <button data-a="zip" data-nofocus>Compactar .zip</button>
       <button data-a="unzip" data-nofocus>Extrair</button>
       <button data-a="tag" data-nofocus>Etiqueta</button>
       <button data-a="share" data-nofocus>Compartilhar</button>
       <button data-a="multi" data-nofocus>Selecionar vários</button>
       <button data-a="trash" data-nofocus>Apagar</button>
       <button data-a="empty" data-nofocus>Esvaziar Lixeira</button>
      </div>
      <div class="grid" id="grid"></div>
      <div class="status"><span id="st1"></span><span>Clique duas vezes para abrir</span></div>
     </main>
    </div>
    <div class="modal" id="modal"><div class="box"><h3 id="mt"></h3><input id="mi"><div class="row"><button id="mc" data-nofocus>Cancelar</button><button id="mo" class="pri" data-nofocus>OK</button></div></div></div>
    <div class="menu" id="tagmenu"></div>
    <script>
    var TAGS=[["vermelho","#ff453a"],["laranja","#ff9f0a"],["amarelo","#ffd60a"],["verde","#30d158"],["azul","#0a84ff"],["roxo","#bf5af2"]];
    var PLACES=[["","🏠","Início"],["Mesa","🖥️","Mesa"],["Documentos","📄","Documentos"],["Downloads","⬇️","Downloads"],["Imagens","🖼️","Imagens"],["Música","🎵","Música"],["Desenhos","✏️","Desenhos"],[".Lixeira","🗑️","Lixeira"]];
    var cur="",mode="folder",tagFilter=null,items=[],sel={},multi=false,clip=null,lastClick={p:null,t:0};
    function $(i){return document.getElementById(i);}
    function esc(s){var d=document.createElement('div');d.textContent=s;return d.innerHTML.split('"').join('&quot;');}
    function icon(it){if(it.dir)return '📁';var e=it.ext;
     if(['png','jpg','jpeg','gif','heic','webp','bmp','svg'].indexOf(e)>=0)return '🖼️';
     if(e==='pdf')return '📕';if(['doc','docx','pages','rtf'].indexOf(e)>=0)return '📘';
     if(['xls','xlsx','numbers','csv'].indexOf(e)>=0)return '📗';if(['ppt','pptx','key'].indexOf(e)>=0)return '📙';
     if(['mp3','m4a','wav','aac','aif','aiff','flac','caf','ogg'].indexOf(e)>=0)return '🎵';
     if(['mp4','mov','m4v','avi','mkv'].indexOf(e)>=0)return '🎬';if(e==='zip')return '🗜️';
     if(['txt','md','html','htm','json','log'].indexOf(e)>=0)return '📝';return '📄';}
    function side(){var h='<h4>Locais</h4>';PLACES.forEach(function(p){var on=(mode==='folder'&&cur===p[0])||(mode==='trash'&&p[0]==='.Lixeira');
     h+='<div class="nav'+(on?' on':'')+'" data-place="'+p[0]+'">'+p[1]+' '+p[2]+'</div>';});
     h+='<h4>Etiquetas</h4>';TAGS.forEach(function(t){h+='<div class="nav'+(mode==='tag'&&tagFilter===t[0]?' on':'')+'" data-tag="'+t[0]+'"><span class="dot" style="background:'+t[1]+'"></span>'+t[0].charAt(0).toUpperCase()+t[0].slice(1)+'</div>';});
     $('side').innerHTML=h;}
    function selected(){return Object.keys(sel);}
    function find(p){return items.filter(function(x){return x.path===p;})[0];}
    function render(){side();var g=$('grid');
     if(!items.length){g.innerHTML='<div class="empty">'+(mode==='trash'?'A Lixeira está vazia':'Pasta vazia.<br>Use “Importar do iPhone” ou coloque arquivos na pasta WF Desk do app Arquivos.')+'</div>';}
     else{g.innerHTML=items.map(function(it){var t=(it.tags||[]).map(function(n){var c=TAGS.filter(function(x){return x[0]===n;})[0];return c?'<span style="background:'+c[1]+'"></span>':'';}).join('');
      return '<div class="item'+(sel[it.path]?' sel':'')+'" data-p="'+esc(it.path)+'"><div class="ico">'+icon(it)+'</div><div class="name">'+esc(it.name)+'</div><div class="tags">'+t+'</div></div>';}).join('');}
     var label=mode==='trash'?'Lixeira':(mode==='tag'?'Etiqueta: '+tagFilter:(mode==='search'?'Busca':(cur||'Início')));
     $('crumbs').textContent=label.split('/').join(' › ');
     var s=selected(),n=s.length;$('st1').textContent=items.length+' itens'+(n?' • '+n+' selecionado(s)':'');
     var one=n===1?find(s[0]):null;
     document.querySelectorAll('#actions button').forEach(function(b){var a=b.dataset.a,d=false;
      if(a==='open'||a==='rename')d=n!==1;
      if(a==='copy'||a==='cut'||a==='zip'||a==='tag'||a==='share'||a==='trash')d=n===0||mode==='trash';
      if(a==='paste')d=!clip||mode!=='folder';
      if(a==='unzip')d=!(one&&one.ext==='zip');
      if(a==='empty')b.style.display=mode==='trash'?'':'none';
      if(a==='multi')b.textContent=multi?'Seleção: vários ✓':'Selecionar vários';
      b.disabled=d;});}
    function load(){sel={};var p;
     if(mode==='trash')p=WF.call('list',{path:'.Lixeira'});
     else if(mode==='tag')p=WF.call('search',{query:'',tag:tagFilter});
     else if(mode==='search')p=WF.call('search',{query:$('q').value});
     else p=WF.call('list',{path:cur});
     p.then(function(r){items=r.items||[];render();}).catch(toast);}
    window.refresh=load;
    function go(path){mode='folder';cur=path;tagFilter=null;load();}
    function toast(t){WF.call('toast',{text:String(t)});}
    function ask(title,value,cb){$('mt').textContent=title;$('mi').value=value||'';$('modal').classList.add('show');
     setTimeout(function(){$('mi').focus();var v=$('mi').value,dot=v.lastIndexOf('.');try{$('mi').setSelectionRange(0,dot>0?dot:v.length);}catch(e){}},30);
     $('mo').onclick=function(){close();cb($('mi').value);};$('mc').onclick=close;
     function close(){$('modal').classList.remove('show');$('mi').blur();}}
    $('mi').addEventListener('keydown',function(e){if(e.key==='Enter'){e.preventDefault();$('mo').click();}});
    $('side').addEventListener('click',function(e){var n=e.target.closest('.nav');if(!n)return;
     if(n.dataset.tag){mode='tag';tagFilter=n.dataset.tag;load();return;}
     if(n.dataset.place==='.Lixeira'){mode='trash';load();return;} go(n.dataset.place);});
    $('up').onclick=function(){if(mode!=='folder'){go('');return;}var i=cur.lastIndexOf('/');go(i>0?cur.slice(0,i):'');};
    $('q').addEventListener('input',function(){if($('q').value.length>1){mode='search';load();}else if(!$('q').value){go(cur);}});
    $('bNew').onclick=function(){if(mode!=='folder')return;ask('Nova pasta','Nova Pasta',function(v){WF.call('mkdir',{path:cur,name:v}).then(load).catch(toast);});};
    $('bImport').onclick=function(){WF.call('import',{dest:mode==='folder'?cur:'Documentos'});};
    $('grid').addEventListener('click',function(e){var el=e.target.closest('.item');if(!el){sel={};render();return;}
     var p=el.dataset.p,now=Date.now();
     if(lastClick.p===p&&now-lastClick.t<500){lastClick={p:null,t:0};openItem(p);return;}
     lastClick={p:p,t:now};
     if(multi){if(sel[p])delete sel[p];else sel[p]=1;}else{sel={};sel[p]=1;}render();});
    function openItem(p){var it=find(p);if(!it)return;if(it.dir&&mode!=='trash'){go(p);return;}WF.call('open',{path:p});}
    $('actions').addEventListener('click',function(e){var b=e.target.closest('button');if(!b||b.disabled)return;var a=b.dataset.a,s=selected();
     if(a==='open')openItem(s[0]);
     if(a==='multi'){multi=!multi;render();}
     if(a==='rename'){var it=find(s[0]);ask('Renomear',it.name,function(v){WF.call('rename',{path:s[0],name:v}).then(load).catch(toast);});}
     if(a==='copy'||a==='cut'){clip={paths:s,copy:a==='copy'};toast((a==='copy'?'Copiado':'Recortado')+': '+s.length+' item(ns). Abra a pasta de destino e clique em Colar.');render();}
     if(a==='paste'&&clip){WF.call(clip.copy?'copy':'move',{paths:clip.paths,dest:cur}).then(function(){if(!clip.copy)clip=null;load();}).catch(toast);}
     if(a==='zip'){var base=s.length===1?find(s[0]).name.split('.')[0]:'Arquivo';ask('Nome do arquivo .zip',base,function(v){toast('Compactando…');WF.call('zip',{paths:s,name:v,dest:mode==='folder'?cur:'Documentos'}).then(function(){toast('Arquivo .zip criado');load();}).catch(toast);});}
     if(a==='unzip'){toast('Extraindo…');WF.call('unzip',{path:s[0]}).then(function(){toast('Arquivos extraídos');load();}).catch(toast);}
     if(a==='share')WF.call('share',{paths:s});
     if(a==='trash'){WF.call('trash',{paths:s}).then(function(){toast('Movido para a Lixeira');load();}).catch(toast);}
     if(a==='empty'){WF.call('emptyTrash').then(load).catch(toast);}
     if(a==='tag'){var m=$('tagmenu'),r=b.getBoundingClientRect();
      m.innerHTML=TAGS.map(function(t){return '<div data-t="'+t[0]+'"><span class="dot" style="background:'+t[1]+'"></span>'+t[0]+'</div>';}).join('');
      m.style.left=r.left+'px';m.style.top=(r.bottom+4)+'px';m.style.display='block';}});
    $('tagmenu').addEventListener('click',function(e){var d=e.target.closest('[data-t]');$('tagmenu').style.display='none';if(!d)return;
     var s=selected(),i=0;(function next(){if(i>=s.length){load();return;}WF.call('tag',{path:s[i++],tag:d.dataset.t}).then(next);})();});
    document.addEventListener('click',function(e){if(!e.target.closest('#tagmenu')&&!e.target.closest('[data-a=tag]'))$('tagmenu').style.display='none';});
    (function(){var m=/[?&]dir=([^&]*)/.exec(location.search);go(m?decodeURIComponent(m[1]):'');})();
    </script></body></html>
    """

    static let editor = """
    <!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
    <title>Editor de Texto</title>
    <style>
    *{box-sizing:border-box;margin:0;padding:0}
    html,body{min-height:100%;background:#e9e9ec;font-family:-apple-system,system-ui,sans-serif;color:#1d1d1f}
    .tb{position:sticky;top:0;z-index:2;display:flex;flex-wrap:wrap;gap:6px;align-items:center;padding:10px 14px;background:#f7f7f8;border-bottom:1px solid #d9d9de}
    .tb button{border:1px solid #d0d0d6;background:#fff;border-radius:7px;padding:5px 10px;font:inherit;font-size:13px;color:#1d1d1f;min-width:32px}
    .tb button.pri{background:#0a84ff;color:#fff;border-color:#0a84ff}
    .tb .sep{width:1px;height:22px;background:#d0d0d6;margin:0 4px}
    .tb input{border:1px solid #d0d0d6;border-radius:7px;padding:5px 9px;font:inherit;font-size:13px;width:200px}
    .sw{width:22px;height:22px;border-radius:50%;border:1px solid rgba(0,0,0,.15);display:inline-block}
    .page{max-width:820px;min-height:1000px;margin:28px auto;background:#fff;box-shadow:0 4px 24px rgba(0,0,0,.12);padding:64px 72px;outline:none;font-size:16px;line-height:1.6}
    .page h1{font-size:30px;margin:.4em 0}.page h2{font-size:22px;margin:.4em 0}.page p{margin:.3em 0}
    .page ul,.page ol{padding-left:1.4em}
    .page:empty:before{content:'Comece a escrever…';color:#aaa}
    .status{position:fixed;bottom:10px;right:16px;font-size:12px;color:#888;background:rgba(255,255,255,.92);padding:4px 10px;border-radius:10px}
    body.printing{background:#fff}body.printing .tb,body.printing .status{display:none}
    body.printing .page{margin:0;box-shadow:none;max-width:none;min-height:0}
    </style></head><body>
    <div class="tb">
     <input id="name" placeholder="Nome do documento" value="Sem título">
     <button class="pri" data-c="save" data-nofocus>Salvar</button>
     <button data-c="txt" data-nofocus>Salvar .txt</button>
     <button data-c="pdf" data-nofocus>Exportar PDF</button>
     <button data-c="png" data-nofocus>Exportar Imagem</button>
     <button data-c="new" data-nofocus>Novo</button>
     <span class="sep"></span>
     <button data-x="bold" data-nofocus><b>B</b></button><button data-x="italic" data-nofocus><i>I</i></button>
     <button data-x="underline" data-nofocus><u>U</u></button><button data-x="strikeThrough" data-nofocus><s>S</s></button>
     <span class="sep"></span>
     <button data-b="h1" data-nofocus>Título</button><button data-b="h2" data-nofocus>Subtítulo</button><button data-b="p" data-nofocus>Texto</button>
     <button data-x="insertUnorderedList" data-nofocus>• Lista</button><button data-x="insertOrderedList" data-nofocus>1. Lista</button>
     <span class="sep"></span>
     <button data-x="justifyLeft" data-nofocus>Esq.</button><button data-x="justifyCenter" data-nofocus>Centro</button><button data-x="justifyRight" data-nofocus>Dir.</button>
     <span class="sep"></span>
     <span class="sw" data-nofocus data-color="#1d1d1f" style="background:#1d1d1f"></span>
     <span class="sw" data-nofocus data-color="#ff3b30" style="background:#ff3b30"></span>
     <span class="sw" data-nofocus data-color="#0a84ff" style="background:#0a84ff"></span>
     <span class="sw" data-nofocus data-color="#34c759" style="background:#34c759"></span>
     <span class="sw" data-nofocus data-color="#ff9f0a" style="background:#ff9f0a"></span>
    </div>
    <div class="page" id="ed" contenteditable="true"></div>
    <div class="status" id="st">0 palavras</div>
    <script>
    var path=null,isHtml=true,ed=document.getElementById('ed'),nm=document.getElementById('name');
    var NL=String.fromCharCode(10);
    function toast(t){WF.call('toast',{text:String(t)});}
    function count(){var t=(ed.innerText||'').split(NL).join(' ').split(' ').filter(function(x){return x.length;}).length;
     document.getElementById('st').textContent=t+' palavras'+(path?' • '+path:'');}
    function base(){var n=nm.value.trim()||'Sem título';return n.split('/').join('-');}
    function param(){var q=location.search.slice(1).split('&');for(var i=0;i<q.length;i++){var kv=q[i].split('=');if(kv[0]==='file')return decodeURIComponent(kv[1]||'');}return null;}
    function openFile(p){WF.call('readText',{path:p}).then(function(t){path=p;var ext=p.split('.').pop().toLowerCase();isHtml=(ext==='html'||ext==='htm');
     var name=p.split('/').pop(),dot=name.lastIndexOf('.');nm.value=dot>0?name.slice(0,dot):name;
     if(isHtml){var a=t.toLowerCase().indexOf('<body'),b=t.toLowerCase().lastIndexOf('</body>');
       if(a>=0&&b>a){var s=t.indexOf('>',a)+1;ed.innerHTML=t.slice(s,b);}else{ed.innerHTML=t;}}
     else{ed.innerText=t;}count();}).catch(toast);}
    function wrap(){return '<!doctype html><html><head><meta charset="utf-8"><title>'+base()+'</title></head><body>'+ed.innerHTML+'</body></html>';}
    function save(){var same=path&&isHtml&&path.split('/').pop().indexOf(base()+'.')===0;
     var target=same?path:'Documentos/'+base()+'.html';
     WF.call('writeText',{path:target,content:wrap()}).then(function(p){path=p;isHtml=true;count();toast('Salvo em Arquivos › '+p);}).catch(toast);}
    function saveTxt(){WF.call('writeText',{path:'Documentos/'+base()+'.txt',content:ed.innerText}).then(function(p){toast('Salvo em Arquivos › '+p);}).catch(toast);}
    function exp(cmd){document.body.classList.add('printing');window.scrollTo(0,0);
     setTimeout(function(){WF.call(cmd,{name:base()}).then(function(p){toast('Exportado para Arquivos › '+p);}).catch(toast).then(function(){document.body.classList.remove('printing');});},150);}
    document.querySelector('.tb').addEventListener('click',function(e){var b=e.target.closest('[data-c],[data-x],[data-b],[data-color]');if(!b)return;
     if(b.dataset.x){document.execCommand(b.dataset.x);}
     else if(b.dataset.b){document.execCommand('formatBlock',false,b.dataset.b);}
     else if(b.dataset.color){document.execCommand('foreColor',false,b.dataset.color);}
     else{var c=b.dataset.c;if(c==='save')save();if(c==='txt')saveTxt();if(c==='pdf')exp('exportPDF');if(c==='png')exp('exportImage');
      if(c==='new'){path=null;ed.innerHTML='';nm.value='Sem título';count();ed.focus();}}});
    ed.addEventListener('input',count);
    nm.addEventListener('keydown',function(e){if(e.key==='Enter'){e.preventDefault();ed.focus();}});
    var f=param();if(f){openFile(f);}else{ed.focus();count();}
    </script></body></html>
    """

    static let audio = """
    <!doctype html><html lang="pt-BR"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
    <title>AudioWorkFlow</title>
    <style>
    *{box-sizing:border-box;margin:0;padding:0}
    body{min-height:100vh;background:linear-gradient(160deg,#2a1033,#141019 60%);color:#fff;font-family:-apple-system,system-ui,sans-serif;padding:32px 40px}
    h1{font-size:30px;margin-bottom:4px}p.sub{color:#b9a9c6;margin-bottom:22px}
    .bar{display:flex;gap:8px;flex-wrap:wrap;align-items:center;margin-bottom:18px}
    button{background:rgba(255,255,255,.1);color:#fff;border:1px solid rgba(255,255,255,.14);border-radius:8px;padding:7px 12px;font:inherit;font-size:13px}
    button.pri{background:#fa2d48;border-color:#fa2d48}
    input{background:rgba(255,255,255,.08);border:1px solid rgba(255,255,255,.14);border-radius:8px;color:#fff;padding:7px 10px;font:inherit;width:220px}
    .row{display:flex;align-items:center;gap:12px;padding:10px 12px;border-radius:12px;background:rgba(255,255,255,.05);margin-bottom:8px}
    .row.sel{background:rgba(250,45,72,.25)}
    .chk{width:22px;height:22px;border-radius:6px;border:2px solid rgba(255,255,255,.4);display:flex;align-items:center;justify-content:center;font-size:13px}
    .row.sel .chk{background:#fa2d48;border-color:#fa2d48}
    .nm{flex:1;min-width:0}.nm b{display:block;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}.nm span{font-size:12px;color:#b9a9c6}
    .empty{color:#b9a9c6;padding:30px;text-align:center}
    </style></head><body>
    <h1>🎧 AudioWorkFlow</h1>
    <p class="sub">Converta áudios para WAV ou M4A e organize álbuns. Tudo fica salvo em Arquivos.</p>
    <div class="bar">
     <button class="pri" id="imp" data-nofocus>Importar áudio do iPhone</button>
     <button id="ref" data-nofocus>Atualizar</button>
     <input id="alb" placeholder="Nome do novo álbum">
     <button id="mk" data-nofocus>Criar álbum com selecionados</button>
    </div>
    <div id="list"></div>
    <script>
    var items=[],sel={};
    function $(i){return document.getElementById(i);}
    function toast(t){WF.call('toast',{text:String(t)});}
    function esc(s){var d=document.createElement('div');d.textContent=s;return d.innerHTML.split('"').join('&quot;');}
    function size(n){var u=['B','KB','MB','GB'],i=0;while(n>=1024&&i<3){n/=1024;i++;}return n.toFixed(i?1:0)+' '+u[i];}
    function render(){if(!items.length){$('list').innerHTML='<div class="empty">Nenhum áudio encontrado. Importe arquivos MP3, M4A, WAV…</div>';return;}
     $('list').innerHTML=items.map(function(it){var folder=it.path.split('/').slice(0,-1).join(' › ')||'Início';
      return '<div class="row'+(sel[it.path]?' sel':'')+'" data-p="'+esc(it.path)+'"><div class="chk" data-act="sel">'+(sel[it.path]?'✓':'')+'</div>'+
      '<div class="nm"><b>'+esc(it.name)+'</b><span>'+folder+' • '+size(it.size)+'</span></div>'+
      '<button data-act="play" data-nofocus>▶︎ Tocar</button><button data-act="wav" data-nofocus>→ WAV</button><button data-act="m4a" data-nofocus>→ M4A</button></div>';}).join('');}
    function load(){WF.call('audioList').then(function(r){items=r||[];render();}).catch(toast);}
    window.refresh=load;
    $('list').addEventListener('click',function(e){var row=e.target.closest('.row');if(!row)return;var p=row.dataset.p;
     var b=e.target.closest('[data-act]');var act=b?b.dataset.act:'sel';
     if(act==='sel'){if(sel[p])delete sel[p];else sel[p]=1;render();}
     if(act==='play')WF.call('open',{path:p});
     if(act==='wav'||act==='m4a'){toast('Convertendo para '+act.toUpperCase()+'…');WF.call('convert',{path:p,format:act}).then(function(r){toast('Pronto: '+r);load();}).catch(toast);}});
    $('ref').onclick=load;
    $('imp').onclick=function(){WF.call('import',{dest:'Música'});};
    $('mk').onclick=function(){var s=Object.keys(sel);if(!s.length){toast('Selecione os áudios primeiro');return;}
     WF.call('album',{name:$('alb').value,paths:s}).then(function(r){toast('Álbum criado em Arquivos › '+r);sel={};$('alb').value='';load();}).catch(toast);};
    $('alb').addEventListener('keydown',function(e){if(e.key==='Enter'){e.preventDefault();$('mk').click();}});
    load();
    </script></body></html>
    """
}

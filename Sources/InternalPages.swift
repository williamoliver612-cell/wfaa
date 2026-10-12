import Foundation

/// Páginas internas do WF Desk, abertas numa janela como qualquer site.
enum InternalPages {
    static func html(_ id: String) -> String {
        switch id {
        case "calculadora": return calculator
        case "jogos": return games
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
}

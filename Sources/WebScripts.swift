import Foundation
import CoreGraphics

/// Scripts injetados nas páginas para simular mouse e teclado.
enum WebScripts {
    static func jsString(_ text: String) -> String {
        if let data = try? JSONSerialization.data(withJSONObject: text, options: .fragmentsAllowed),
           let encoded = String(data: data, encoding: .utf8) {
            return encoded
        }
        return "\"\""
    }

    /// Clique no ponto (coordenadas da área visível da janela).
    /// Retorna "edit" quando o clique cai num campo de texto.
    static func click(at p: CGPoint) -> String {
        """
        (function(X,Y){
          var vv=window.visualViewport, s=vv?vv.scale:1;
          var x=(vv?vv.offsetLeft:0)+X/s, y=(vv?vv.offsetTop:0)+Y/s;
          var el=document.elementFromPoint(x,y);
          if(!el){return 'none';}
          var o={bubbles:true,cancelable:true,composed:true,view:window,clientX:x,clientY:y,button:0,buttons:1};
          var PE=window.PointerEvent||MouseEvent;
          function fire(t,P){try{el.dispatchEvent(new P(t,o));}catch(e){}}
          fire('pointerdown',PE);fire('mousedown',MouseEvent);
          var f=el.closest?el.closest('input,textarea,select,button,a,[contenteditable],[tabindex]'):null;
          try{ if(f&&f.focus){f.focus();}else if(el.focus){el.focus();} }catch(e){}
          o.buttons=0;
          fire('pointerup',PE);fire('mouseup',MouseEvent);fire('click',MouseEvent);
          var a=document.activeElement;
          var ed=a&&(a.isContentEditable||a.tagName==='TEXTAREA'||(a.tagName==='INPUT'&&!/^(button|submit|checkbox|radio|reset|file|image|range|color)$/i.test(a.type||'')));
          return ed?'edit':'ok';
        })(\(p.x),\(p.y));
        """
    }

    /// Rolagem no elemento sob o cursor (ou na página inteira).
    static func scroll(at p: CGPoint, dx: CGFloat, dy: CGFloat) -> String {
        """
        (function(X,Y,DX,DY){
          var vv=window.visualViewport, s=vv?vv.scale:1;
          var x=(vv?vv.offsetLeft:0)+X/s, y=(vv?vv.offsetTop:0)+Y/s;
          var el=document.elementFromPoint(x,y);
          while(el&&el!==document.body&&el!==document.documentElement){
            var cs=getComputedStyle(el);
            var sy=/(auto|scroll|overlay)/.test(cs.overflowY)&&el.scrollHeight>el.clientHeight;
            var sx=/(auto|scroll|overlay)/.test(cs.overflowX)&&el.scrollWidth>el.clientWidth;
            if((DY!==0&&sy)||(DX!==0&&sx)){el.scrollBy(DX,DY);return 1;}
            el=el.parentElement;
          }
          window.scrollBy(DX,DY);return 0;
        })(\(p.x),\(p.y),\(dx),\(dy));
        """
    }

    static func insert(_ text: String) -> String {
        """
        (function(t){
          var a=document.activeElement; if(!a){return 0;}
          if(document.execCommand('insertText',false,t)){return 1;}
          if('value' in a){
            var st=(a.selectionStart==null)?a.value.length:a.selectionStart;
            var en=(a.selectionEnd==null)?st:a.selectionEnd;
            a.value=a.value.slice(0,st)+t+a.value.slice(en);
            try{a.selectionStart=a.selectionEnd=st+t.length;}catch(e){}
            a.dispatchEvent(new Event('input',{bubbles:true}));
          }
          return 1;
        })(\(jsString(text)));
        """
    }

    static let deleteBackward = """
        (function(){
          var a=document.activeElement; if(!a){return 0;}
          if(document.execCommand('delete',false,null)){return 1;}
          if('value' in a && a.value.length){
            var st=(a.selectionStart==null)?a.value.length:a.selectionStart;
            var en=(a.selectionEnd==null)?st:a.selectionEnd;
            if(st===en&&st>0){st=st-1;}
            a.value=a.value.slice(0,st)+a.value.slice(en);
            try{a.selectionStart=a.selectionEnd=st;}catch(e){}
            a.dispatchEvent(new Event('input',{bubbles:true}));
          }
          return 1;
        })();
        """

    /// Endereço do link sob o cursor ("" se não houver).
    static func link(at p: CGPoint) -> String {
        """
        (function(X,Y){
          var vv=window.visualViewport, s=vv?vv.scale:1;
          var x=(vv?vv.offsetLeft:0)+X/s, y=(vv?vv.offsetTop:0)+Y/s;
          var el=document.elementFromPoint(x,y);
          var a=(el&&el.closest)?el.closest('a[href]'):null;
          return a?a.href:'';
        })(\(p.x),\(p.y));
        """
    }

    /// Texto selecionado na página ou no campo de texto ativo.
    static let selectedText = """
        (function(){
          try{
            var a=document.activeElement;
            if(a&&('value' in a)&&typeof a.selectionStart==='number'&&a.selectionEnd>a.selectionStart){
              return a.value.substring(a.selectionStart,a.selectionEnd);
            }
          }catch(e){}
          var s=window.getSelection(); return s?s.toString():'';
        })();
        """

    static func command(_ name: String) -> String {
        "(function(){try{document.execCommand(\(jsString(name)));}catch(e){}return 0;})();"
    }

    static let enter = """
        (function(){
          var a=document.activeElement; if(!a){return 0;}
          var o={key:'Enter',code:'Enter',keyCode:13,which:13,bubbles:true,cancelable:true};
          var ok=a.dispatchEvent(new KeyboardEvent('keydown',o));
          a.dispatchEvent(new KeyboardEvent('keypress',o));
          a.dispatchEvent(new KeyboardEvent('keyup',o));
          if(ok){
            if(a.tagName==='INPUT'&&a.form){ if(a.form.requestSubmit){a.form.requestSubmit();}else{a.form.submit();} }
            else if(a.tagName==='TEXTAREA'||a.isContentEditable){ document.execCommand('insertLineBreak'); }
          }
          return 1;
        })();
        """
}

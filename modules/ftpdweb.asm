; ftpdweb.asm - what FTPD's web pages are made of and that never changes: the
; page's head with its styles and the logo, the part where files are dropped,
; the scripts. It is no part of the module's code: build.sh assembles it by
; itself and puts it behind the module's file buffer, where it does not take
; room from the code, and ftpd.asm learns from its labels where each piece
; is. The DMA copies a piece into a page when it is needed (put_blob).
;
;   acme -f plain -l out/ftpdweb.lbl -o out/ftpdweb.bin modules/ftpdweb.asm
;
; The colours: a dark blue ground, a lighter blue for what can be clicked.
; The logo is the four letters on a grid of 22 by 5, drawn as rectangles.

* = 0

; --- a page's first piece: the answer's first lines, the head, the styles -----------------
w_head: !text "HTTP/1.0 200 OK", 13, 10, "Content-Type: text/html", 13, 10, "Cache-Control: no-store", 13, 10
        !text "Connection: close", 13, 10, 13, 10
        !text "<!doctype html><html lang=en><meta charset=utf-8>"
        !text "<meta name=viewport content='width=device-width,initial-scale=1'><title>MEMM</title><style>"
        !text ":root{--b:#0a1633;--p:#111f47;--l:#22356b;--a:#6ec3ff;--t:#dbe7ff;--m:#8fa3cf}"
        !text "*{box-sizing:border-box}"
        !text "body{margin:0;background:var(--b);color:var(--t);font:15px/1.4 system-ui,sans-serif}"
        !text "header{display:flex;align-items:center;gap:16px;padding:14px 20px;background:var(--p);"
        !text "border-bottom:2px solid var(--a)}"
        !text "header svg{height:30px;fill:var(--a)}header span{color:var(--m)}"
        !text "main{max-width:880px;margin:0 auto;padding:20px 20px 48px}"
        !text "h1{font:600 16px ui-monospace,Menlo,Consolas,monospace;margin:0 0 16px;word-break:break-all}"
        !text "a{color:var(--t);text-decoration:none}a:hover{color:var(--a)}"
        !text "a[href$='/']{color:var(--a);font-weight:600}"
        !text "#z{border:2px dashed var(--l);border-radius:8px;padding:20px;margin:0 0 20px;"
        !text "text-align:center;color:var(--m)}"
        !text "#z.o{border-color:var(--a);background:var(--p);color:var(--t)}"
        !text "#z input{display:none}#z label{color:var(--a);cursor:pointer;text-decoration:underline}"
        !text "#s{margin-top:8px;color:var(--t)}#s:empty{display:none}"
        !text "#g{height:6px;background:var(--l);border-radius:3px;margin-top:10px;overflow:hidden;display:none}"
        !text "#g i{display:block;height:100%;width:0;background:var(--a)}"
        !text "table{width:100%;border-collapse:collapse;font:14px ui-monospace,Menlo,Consolas,monospace}"
        !text "td{padding:7px 8px;border-bottom:1px solid var(--l)}tr:hover td{background:var(--p)}"
        !text "td+td{text-align:right;color:var(--m);white-space:nowrap;width:1%}"
        !text "button{background:none;border:1px solid var(--l);color:var(--m);border-radius:4px;"
        !text "padding:2px 9px;font:12px system-ui,sans-serif;cursor:pointer}"
        !text "button:hover{border-color:#ff8a8a;color:#ff8a8a}"
        !text "</style><base href='"
w_head_end:

; --- after the directory's address: the page's top with the logo, up to its heading -------
w_top:  !text "'><header><svg viewBox='0 0 22 5' shape-rendering=crispEdges><path d='"
        !text "M0 0h1v5h-1zM4 0h1v5h-1zM1 1h1v1h-1zM2 2h1v1h-1zM3 1h1v1h-1z"            ; M
        !text "M6 0h1v5h-1zM7 0h3v1h-3zM7 2h2v1h-2zM7 4h3v1h-3z"                        ; E
        !text "M11 0h1v5h-1zM15 0h1v5h-1zM12 1h1v1h-1zM13 2h1v1h-1zM14 1h1v1h-1z"       ; M
        !text "M17 0h1v5h-1zM21 0h1v5h-1zM18 1h1v1h-1zM19 2h1v1h-1zM20 1h1v1h-1z"       ; M
        !text "'/></svg><span>the SD card of this MEGA65</span></header><main><h1>"
w_top_end:

; --- after the heading: where files are dropped (a server that writes only) -----------------
w_drop: !text "<div id=z><b>Drop files here</b> to store them in this directory, or "
        !text "<label>choose them<input type=file id=f multiple></label>"
        !text "<div id=s></div><div id=g><i></i></div></div>", 13, 10
w_drop_end:

; --- after the table: the script every page has (lengths with their thousands apart) ------
w_end:  !text "</table></main><script>"
        !text "document.querySelectorAll('td:nth-child(2)').forEach(function(c){"
        !text "var t=c.textContent.trim();if(t)c.textContent=(+t).toLocaleString('en')});"
w_end_end:

; --- and the one for storing and deleting (a server that writes only) ---------------------------
w_put:  !text "var f=document.getElementById('f'),s=document.getElementById('s'),"
        !text "z=document.getElementById('z'),g=document.getElementById('g'),b=0;"
        !text "function p(x,i,n){return new Promise(function(ok,no){var r=new XMLHttpRequest(),"
        !text "w=x.name+(n>1?' ('+(i+1)+' of '+n+')':'')+': ';s.textContent=w+'0%';"
        !text "g.style.display='block';g.firstChild.style.width=0;"
        !text "r.open('PUT',encodeURIComponent(x.name));"
        !text "r.upload.onprogress=function(e){var c=Math.floor(100*e.loaded/e.total);"
        !text "g.firstChild.style.width=c+'%';"
        !text "s.textContent=w+(c<100?c+'%':'writing the last of it')};"
        !text "r.onload=function(){r.status<300?ok():no(r.responseText)};"
        !text "r.onerror=function(){no('the connection broke')};r.send(x)})}"
        !text "async function u(l){if(b||!l.length)return;b=1;for(var i=0;i<l.length;i++){"
        !text "try{await p(l[i],i,l.length)}catch(e){alert(l[i].name+': '+e);break}}b=0;location.reload()}"
        !text "addEventListener('click',function(e){if(b&&e.target.closest('a,button')){e.preventDefault();"
        !text "e.stopPropagation();alert('One thing at a time: a file is still being stored.')}},true);"
        !text "onbeforeunload=function(){if(b)return 1};"
        !text "f.onchange=function(){u(f.files)};"
        !text "document.ondragover=function(e){e.preventDefault();z.className='o'};"
        !text "document.ondragleave=function(e){if(!e.relatedTarget)z.className=''};"
        !text "document.ondrop=function(e){e.preventDefault();z.className='';u(e.dataTransfer.files)};"
        !text "function d(b){var a=b.parentNode.parentNode.querySelector('a');"
        !text "if(confirm('Delete '+a.textContent+'?'))fetch(a.href,{method:'DELETE'})"
        !text ".then(function(r){r.ok?location.reload():r.text().then(alert)})}"
w_put_end:

w_all_end:
!if w_head_end - w_head > 1900 { !error "the page's first piece does not fit the buffer it is sent from" }
!if w_put_end - w_end > 1900 { !error "the page's last piece does not fit the buffer it is sent from" }
!if w_all_end > 6144 { !error "more than the 6 KB the module has for this" }

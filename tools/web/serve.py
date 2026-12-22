"""python serve.py [port]  - plays build/web at http://localhost:8173 (gzip/brotli served like a real host)"""
import http.server,sys,os
D=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','build','web')
http.server.ThreadingHTTPServer.allow_reuse_address=False   # fail loudly if the port is taken
class H(http.server.SimpleHTTPRequestHandler):
    extensions_map={**http.server.SimpleHTTPRequestHandler.extensions_map,'.wasm':'application/wasm','.js':'text/javascript','.pck':'application/octet-stream'}
    def __init__(s,*a,**k): super().__init__(*a,directory=D,**k)
    def end_headers(s): s.send_header('Cross-Origin-Opener-Policy','same-origin'); s.send_header('Cross-Origin-Embedder-Policy','require-corp'); s.send_header('Cache-Control','no-cache'); super().end_headers()
    def log_message(s,*a): pass
P=int(next((a for a in sys.argv[1:] if a.isdigit()),8173)); U='http://localhost:%d/'%P
try: srv=http.server.ThreadingHTTPServer(('127.0.0.1',P),H)
except OSError: srv=None
print(U+('   (keep this window open while you play)' if srv else '   is already being served'),flush=True)
if '--open' in sys.argv: import webbrowser; webbrowser.open(U)
if srv: srv.serve_forever()

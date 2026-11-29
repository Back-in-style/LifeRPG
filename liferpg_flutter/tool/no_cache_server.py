"""웹 미리보기용 정적 서버 — 브라우저가 예전 빌드를 캐시하지 않도록 no-store 헤더를 붙인다.
   python3 tool/no_cache_server.py <포트> <디렉터리>"""
import functools
import http.server
import sys


class NoCacheHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header('Cache-Control', 'no-store, must-revalidate')
        self.send_header('Expires', '0')
        super().end_headers()


port, directory = int(sys.argv[1]), sys.argv[2]
handler = functools.partial(NoCacheHandler, directory=directory)
http.server.ThreadingHTTPServer(('0.0.0.0', port), handler).serve_forever()

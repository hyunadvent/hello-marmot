"""웹 빌드(build/web)를 캐시 없이 띄우는 로컬 서버.

실행: python tools/serve_web.py [포트] [폴더]   (기본 8765, build/web)
python -m http.server 는 캐시 헤더를 주지 않아 브라우저가 옛 그림(png)을 계속 쓰는 일이 있다.
여기서는 모든 응답에 Cache-Control: no-store 를 붙여, 다시 빌드한 그림이 바로 보이게 한다.
"""
import functools
import http.server
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / (sys.argv[2] if len(sys.argv) > 2 else "build/web")


class NoCacheHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self) -> None:
        self.send_header("Cache-Control", "no-store, must-revalidate")
        self.send_header("Pragma", "no-cache")
        self.send_header("Expires", "0")
        super().end_headers()


def main() -> None:
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8765
    handler = functools.partial(NoCacheHandler, directory=str(ROOT))
    with http.server.ThreadingHTTPServer(("127.0.0.1", port), handler) as httpd:
        print(f"http://localhost:{port} 에서 {ROOT} 를 캐시 없이 제공합니다.")
        httpd.serve_forever()


if __name__ == "__main__":
    main()

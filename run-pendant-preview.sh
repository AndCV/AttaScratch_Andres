#!/bin/bash
set -e

PORT="${1:-8000}"

echo "Verifying location of Scratch source is known"
if [ -z "$SCRATCH_SRC_HOME" ]; then
    echo "Error: SCRATCH_SRC_HOME environment variable is not set."
    exit 1
fi

python3 - "$SCRATCH_SRC_HOME/scratch-gui/build" "$PORT" << 'EOF'
import sys, http.server, functools

build_dir, port = sys.argv[1], int(sys.argv[2])

class NoCacheHandler(http.server.SimpleHTTPRequestHandler):
    def end_headers(self):
        self.send_header('Cache-Control', 'no-store, no-cache, must-revalidate, max-age=0')
        self.send_header('Pragma', 'no-cache')
        self.send_header('Expires', '0')
        super().end_headers()

Handler = functools.partial(NoCacheHandler, directory=build_dir)
print(f"Serving {build_dir} on http://localhost:{port}/player.html (no-cache)")
http.server.test(HandlerClass=Handler, port=port, bind='0.0.0.0')
EOF

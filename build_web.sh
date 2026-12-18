#!/usr/bin/env bash
# Exportiert den Web-Build nach docs/ und hängt eine Versionsnummer an index.pck,
# damit Browser nach einem Update nicht die alte Version aus dem Cache laden.
set -e
GODOT="${GODOT:-godot}"
BUILD_ID="$(date +%Y%m%d%H%M%S)"
sed -i "s|^html/head_include=.*|html/head_include=\"<script>(function(){var v='${BUILD_ID}';var f=window.fetch;window.fetch=function(u,o){if(typeof u==='string'\&\&/\\\\.pck\$/.test(u)){u+='?v='+v;}return f.call(this,u,o);};})();</script>\"|" export_presets.cfg
"$GODOT" --headless --path . --export-release "Web" docs/index.html
echo "Build $BUILD_ID exportiert."

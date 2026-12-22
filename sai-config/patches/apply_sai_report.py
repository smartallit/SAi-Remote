# Adds the SAi one-time-password reporter to a RustDesk source tree (run from its root).
import json, os, re, shutil, sys
here = os.path.dirname(os.path.abspath(__file__))
url = os.environ.get('reportUrl', '')
if not url.startswith('https://'):
    print('sai_report: no https reportUrl configured, skipping'); sys.exit(0)
src = open(os.path.join(here, 'sai_report.rs')).read().replace('SAI_REPORT_URL_PLACEHOLDER', url)
open('src/hbbs_http/sai_report.rs', 'w').write(src)
p = 'src/hbbs_http.rs'; s = open(p).read()
if 'mod sai_report;' not in s:
    s = s.replace('pub mod sync;\n', 'pub mod sync;\npub mod sai_report;\n', 1)
    assert 'pub mod sai_report;' in s, 'hbbs_http.rs layout changed'
    open(p, 'w').write(s)
p = 'src/server.rs'; s = open(p).read()
anchor = '        crate::common::set_server_running(true);\n'
if 'sai_report::start' not in s:
    assert s.count(anchor) == 1, 'server.rs anchor not found exactly once'
    s = s.replace(anchor, anchor + '        crate::hbbs_http::sai_report::start();\n', 1)
    open(p, 'w').write(s)
print('sai_report: applied, url', url)

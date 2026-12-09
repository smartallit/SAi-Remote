# SAi-Remote build

Builds the SAiDesk-Remote remote-support client (Windows .exe / .msi, Ubuntu .deb / AppImage)
from the open-source RustDesk source, with the SAi branding and the company server
(`support.smartallit.com`) built in.

- Branding and settings: `sai-config/brand.json`, icons in `sai-config/`
- Build: Actions tab → "Build SAi-Remote Windows" / "Build SAi-Remote Linux" → Run workflow
- Output files appear under the run's Artifacts.

Workflows are adapted from [rdgen](https://github.com/bryangerlach/rdgen) (AGPL-3.0).
SAi-Remote is based on [RustDesk](https://github.com/rustdesk/rustdesk) (AGPL-3.0).
Under the AGPL, anyone who receives SAi-Remote is entitled to its source code: this
repository plus the RustDesk version named in the build.

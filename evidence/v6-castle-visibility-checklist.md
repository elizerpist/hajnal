# V6 castle control visibility

Compact architecture gate: `WaterPage._fullscreenBoard` owns the station rail
viewport and its board occlusion. It reuses the existing station list and
scrollable rail; it adds no state or persistence path.

| ID | Source | Code | Acceptance | Verification | Status |
| --- | --- | --- | --- | --- | --- |
| CASTLE-1 | User: castle is missing | `water_page.dart` | All five station buttons, including the castle, are visible and tappable without scrolling on ordinary phone screens. | Focused widget test and `v6-castle-visible-412.png` screenshot | DONE |
| CASTLE-2 | User: request a new build | HUMAN release workflow | The same signed APK installs over existing Hajnal without data loss. | Release signing and native upgrade gates | NOT DONE |

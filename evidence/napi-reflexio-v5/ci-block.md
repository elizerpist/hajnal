# Natív CI-blokk, attempt 1

[Actions 49267843252](https://github.com/elizerpist/hajnal/actions/runs/49267843252)

Source: `c001a4e1218115f7a57c00e0e2b5b4e467c87e63`.
Job: `known-audio`; step: `Measure native player, coordinator and rendered track`.

```text
Error resolving plugin [id: 'dev.flutter.flutter-plugin-loader', version: '1.0.0']
               > Could not GET 'https://repo.maven.apache.org/maven2/org/jetbrains/kotlin/kotlin-stdlib/2.0.21/kotlin-stdlib-2.0.21.pom'. Received status code 429 from server: Too Many Requests
Failed to load "/home/runner/work/hajnal/hajnal/integration_test/voice_playback_trace_test.dart": Gradle task assembleDebug failed with exit code 1
##[error]0 tests passed, 1 failed.
```

Nincs új workflow, HUMAN build, APK vagy natív mérés; az eredeti telefonos ok nyitott.
A pontos futásazonosság a ci-block.json fájlban. Helyi teljes boundary: 83/83 PASS.

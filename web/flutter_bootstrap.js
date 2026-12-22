{{flutter_js}}
{{flutter_build_config}}

// 단계마다 첫 화면(index.html)의 진행 막대를 밀어 준다. 마지막 단계는 앱이 직접 끝낸다.
(async () => {
  try {
    await _flutter.loader.load({
      onEntrypointLoaded: async (engine) => {
        try {
          marmotSplash.stage(0.75);
          const runner = await engine.initializeEngine();
          marmotSplash.stage(0.9);
          await runner.runApp();
        } catch (e) {
          console.error(e);
          marmotSplash.fail();
        }
      },
    });
  } catch (e) {
    console.error(e);
    marmotSplash.fail();
  }
})();

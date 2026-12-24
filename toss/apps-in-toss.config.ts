import { defineConfig } from '@apps-in-toss/web-framework/config';

export default defineConfig({
  // 앱인토스 콘솔에 등록하는 이름과 똑같아야 한다. 콘솔에서 다른 이름으로 등록하면 여기를 고친다.
  appName: 'hello-marmot',
  permissions: [],
  // 게임은 화면을 꽉 채우고, 오른쪽 위에 더보기·닫기 버튼만 떠 있다.
  navigationBar: {
    transparentBackground: true,
    withBackButton: false,
    withHomeButton: false,
    withTitle: false,
    theme: 'light',
  },
  webView: {
    bounces: false,
    pullToRefreshEnabled: false,
    overScrollMode: 'never',
    allowsInlineMediaPlayback: true,
    mediaPlaybackRequiresUserAction: false,
    allowsBackForwardNavigationGestures: false,
  },
  webBundleDir: 'dist',
});

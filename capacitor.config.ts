import type { CapacitorConfig } from '@capacitor/cli';

const config: CapacitorConfig = {
  appId: 'com.zenzora.customer',
  appName: 'ZENZORA Customer',
  webDir: 'dist',
  // Preview wrapper loads the already-deployed customer app.
  // Keep this online-only until a fully bundled offline/native release is prepared.
  server: {
    url: 'https://zenzora-customer.onrender.com',
    cleartext: false,
    allowNavigation: ['zenzora-customer.onrender.com']
  },
  android: {
    allowMixedContent: false
  }
};

export default config;

const { copyFileSync, mkdirSync, rmSync } = require('node:fs');

const assets = [
  'index.html',
  'cloud_portal.html',
  'manifest.webmanifest',
  'service-worker.js',
  'icon-192.png',
  'icon-512.png',
];

rmSync('dist', { recursive: true, force: true });
mkdirSync('dist');
for (const asset of assets) copyFileSync(asset, 'dist/' + asset);

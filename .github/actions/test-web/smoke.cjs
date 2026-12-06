const { existsSync } = require('node:fs');
const { chromium } = require('playwright-core');

async function main() {
  const browser = await chromium.launch({
    channel: 'chrome',
    args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'],
  });
  const failureMessages = [];
  try {
    const page = await browser.newPage();
    let fixtureReady = false;
    page.on('console', message => {
      console.log(`[${message.type()}] ${message.text()}`);
      if (message.text().includes('Survive workflow fixture ready')) fixtureReady = true;
      if (message.type() === 'error' || /SCRIPT ERROR:/.test(message.text())) {
        failureMessages.push(message.text());
      }
    });
    page.on('pageerror', error => failureMessages.push(error.message));
    page.on('response', response => {
      if (!response.ok() && response.status() >= 400) {
        failureMessages.push(`${response.status()} ${response.url()}`);
      }
    });
    await page.goto('http://127.0.0.1:8971/', { timeout: 60_000 });
    // Godot's HTML shell removes #status when startGame() resolves.
    await page.waitForFunction(() => {
      const canvas = document.querySelector('canvas');
      const assets = performance.getEntriesByType('resource').map(entry => new URL(entry.name).pathname);
      return canvas && canvas.width > 0 && canvas.height > 0 && !document.querySelector('#status')
        && assets.some(path => path.endsWith('.wasm')) && assets.some(path => path.endsWith('.pck'));
    }, null, { timeout: 60_000 });
    await page.evaluate(() => new Promise(done => requestAnimationFrame(() => requestAnimationFrame(done))));
    if (!existsSync('project.godot') && !fixtureReady) {
      throw new Error('The exported smoke fixture did not report a running scene.');
    }
    if (failureMessages.length) throw new Error(failureMessages.join('\n'));
    console.log('Godot web export loaded and ran in Chromium.');
  } finally {
    await browser.close();
  }
}

main().catch(error => {
  console.error(error);
  process.exitCode = 1;
});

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
    const game = existsSync('project.godot');
    const waitForLog = (text, timeout) => page.waitForEvent('console', {
      predicate: message => message.text().includes(text),
      timeout,
    });
    page.on('websocket', socket => failureMessages.push(`Unexpected WebSocket: ${socket.url()}`));
    page.on('console', message => {
      console.log(`[${message.type()}] ${message.text()}`);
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
    await Promise.all([
      waitForLog(game ? 'MENU ready host=false quit=false' : 'Survive workflow fixture ready', 60_000),
      page.goto('http://127.0.0.1:8971/', { timeout: 60_000 }),
    ]);
    // Godot's HTML shell removes #status when startGame() resolves.
    await page.waitForFunction(() => {
      const canvas = document.querySelector('canvas');
      const assets = performance.getEntriesByType('resource').map(entry => new URL(entry.name).pathname);
      return canvas && canvas.width > 0 && canvas.height > 0 && !document.querySelector('#status')
        && assets.some(path => path.endsWith('.wasm')) && assets.some(path => path.endsWith('.pck'));
    }, null, { timeout: 60_000 });
    const waitForFrames = () => page.waitForFunction(() => new Promise(done => {
      requestAnimationFrame(() => requestAnimationFrame(() => done(true)));
    }), null, { timeout: 10_000 });
    await waitForFrames();
    if (game) {
      // Play solo has initial focus. Neither the menu nor solo should open a socket.
      await Promise.all([
        waitForLog('SESSION ready mode=solo authority=true', 15_000),
        page.locator('canvas').press('Enter', { timeout: 10_000 }),
      ]);
      await waitForFrames();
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

// Draws the app icon from icon.svg at every size the asset catalog needs. Needs Playwright with Chromium.
// Run from the repository root: node Tools/icon/make-icon.js
const { chromium } = require("playwright");
const fs = require("fs");

const out = "App/Assets.xcassets/AppIcon.appiconset";
const svg = fs.readFileSync("Tools/icon/icon.svg", "utf8");

async function draw(page, file, size, isMac) {
  // The Mac shape is a rounded square inside a clear margin.
  const inset = isMac ? (size * 100) / 1024 : 0;
  const radius = isMac ? (size * 185) / 1024 : 0;
  await page.setViewportSize({ width: size, height: size });
  await page.setContent(
    `<style>body{margin:0}div{position:absolute;inset:${inset}px;border-radius:${radius}px;overflow:hidden}svg{display:block}</style><div>${svg}</div>`
  );
  await page.screenshot({ path: `${out}/${file}`, omitBackground: isMac });
}

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage();
  const images = [{ filename: "icon-1024.png", idiom: "universal", platform: "ios", size: "1024x1024" }];
  await draw(page, "icon-1024.png", 1024, false);
  for (const points of [16, 32, 128, 256, 512]) {
    for (const scale of [1, 2]) {
      const filename = `mac-${points}@${scale}x.png`;
      await draw(page, filename, points * scale, true);
      images.push({ filename, idiom: "mac", scale: `${scale}x`, size: `${points}x${points}` });
    }
  }
  fs.writeFileSync(`${out}/Contents.json`, JSON.stringify({ images, info: { author: "xcode", version: 1 } }, null, 2) + "\n");
  await browser.close();
})();

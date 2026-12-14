// Takes pictures of the web build of the Amani 3D test in headless Chrome
// (software WebGL), one per state, so her acting can be checked without a
// phone. Usage: node shoot.mjs <base url> <out dir>
import fs from 'node:fs';
import puppeteer from 'puppeteer-core';

const [, , base, out] = process.argv;
fs.mkdirSync(out, { recursive: true });

const shots = [
  ['hello', 'feel=hello&t=1.5'],
  ['hello_face', 'feel=hello&t=1.5&face=1'],
  ['side', 'feel=hello&t=6&yaw=1.3'],
  ['back', 'feel=hello&t=6&yaw=2.8'],
  ['happy_hop', 'feel=happy&t=0.55'],
  ['happy_clap', 'feel=happy&t=9.2'],
  ['happy_hurray', 'feel=happy&t=17.4'],
  ['happy_face', 'feel=happy&t=17.4&face=1'],
  ['calm_breath', 'feel=calm&t=3'],
  ['okay_shrug', 'feel=okay&t=0.7'],
  ['tired_yawn', 'feel=tired&t=2.2'],
  ['tired_face', 'feel=tired&t=2.2&face=1'],
  ['sad_face', 'feel=sad&t=1.5&face=1'],
  ['sad_hug', 'feel=sad&t=11&yaw=0.5'],
  ['anxious_face', 'feel=anxious&t=1&face=1'],
  ['angry_fists', 'feel=angry&t=1.5'],
  ['angry_face', 'feel=angry&t=6&face=1'],
  ['unwell_cough', 'feel=unwell&t=1.2'],
  ['look_braids_dress', 'feel=hello&t=6&hair=braids&top=dress&topc=1&skin=1'],
  ['look_wrap_skirt', 'feel=calm&t=20&hair=wrap&topc=2&bottom=skirt&bottomc=3&skin=0&shoes=1'],
  ['look_bun_shorts', 'feel=okay&t=12&hair=bun&hairc=2&top=longSleeves&topc=4&bottom=shorts&bottomc=9&skin=4&shoes=2'],
  ['look_short_face', 'feel=happy&t=21&hair=short&hairc=4&topc=6&skin=3&face=1&yaw=0.5'],
];

const browser = await puppeteer.launch({
  executablePath: process.env.CHROME || '/usr/bin/google-chrome',
  headless: 'new',
  args: [
    '--no-sandbox',
    '--use-gl=angle',
    '--use-angle=swiftshader',
    '--enable-unsafe-swiftshader',
    '--ignore-gpu-blocklist',
  ],
});

const log = [];
for (const [name, query] of shots) {
  const page = await browser.newPage();
  page.on('console', (m) => log.push(`[${name}] ${m.type()}: ${m.text()}`));
  page.on('pageerror', (e) => log.push(`[${name}] pageerror: ${e.message}`));
  await page.setViewport({ width: 412, height: 860, deviceScaleFactor: 1.5 });
  try {
    await page.goto(`${base}/?${query}&still=1`, { waitUntil: 'load', timeout: 60000 });
    // Load, compile shaders and let her settle into the pose.
    await new Promise((r) => setTimeout(r, name === shots[0][0] ? 25000 : 12000));
    await page.screenshot({ path: `${out}/${name}.png` });
    console.log('took', name);
  } catch (e) {
    log.push(`[${name}] failed: ${e.message}`);
  }
  await page.close();
}
fs.writeFileSync(`${out}/console.txt`, log.join('\n'));
await browser.close();

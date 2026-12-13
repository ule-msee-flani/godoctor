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
  ['happy_hop', 'feel=happy&t=0.55'],
  ['happy_clap', 'feel=happy&t=9.2'],
  ['happy_hurray', 'feel=happy&t=17.4'],
  ['happy_face', 'feel=happy&t=5&face=1'],
  ['calm_breath', 'feel=calm&t=3'],
  ['calm_face', 'feel=calm&t=11&face=1'],
  ['okay_shrug', 'feel=okay&t=0.7'],
  ['okay_face', 'feel=okay&t=0.7&face=1'],
  ['tired_yawn', 'feel=tired&t=2.2'],
  ['tired_face', 'feel=tired&t=2.2&face=1'],
  ['sad', 'feel=sad&t=6'],
  ['sad_face', 'feel=sad&t=6&face=1'],
  ['sad_hug', 'feel=sad&t=11&yaw=0.5'],
  ['anxious', 'feel=anxious&t=6'],
  ['anxious_face', 'feel=anxious&t=1&face=1'],
  ['angry_fists', 'feel=angry&t=1.5'],
  ['angry_face', 'feel=angry&t=6&face=1'],
  ['angry_hips', 'feel=angry&t=20&yaw=-0.5'],
  ['unwell_cough', 'feel=unwell&t=1.2'],
  ['unwell_face', 'feel=unwell&t=20&face=1'],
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

const fs = require('node:fs');
const path = require('node:path');
const {bundle} = require('@remotion/bundler');
const {selectComposition, renderMedia, renderStill} = require('@remotion/renderer');

async function main() {
  const [input, output] = process.argv.slice(2);
  if (!input || !output) throw Error('请指定模板参数 JSON 和输出 MP4 或 PNG 路径。');
  const raw = JSON.parse(fs.readFileSync(input, 'utf8').replace(/^\uFEFF/, ''));
  const inputProps = {};
  for (const [key, limit] of [['title', 40], ['price', 20], ['subtitle', 70]]) {
    if (typeof raw[key] !== 'string' || raw[key].length > limit) throw Error(key + ' 文本缺失或超长。');
    inputProps[key] = raw[key];
  }
  for (const [key, fallback, min, max] of [['width', 1080, 160, 1920], ['height', 1920, 160, 1920], ['frames', 75, 2, 750]]) {
    const n = raw[key] ?? fallback;
    if (!Number.isInteger(n) || n < min || n > max || (key !== 'frames' && n % 2)) throw Error(key + ' 不在可用范围。');
    inputProps[key] = n;
  }
  const target = path.resolve(output), ext = path.extname(target).toLowerCase();
  if (!['.mp4', '.png'].includes(ext) || fs.existsSync(target)) throw Error('输出应为新的 MP4 或 PNG 文件。');
  const serveUrl = await bundle({entryPoint: path.join(__dirname, 'composition.jsx'), rootDir: __dirname});
  const browserExecutable = path.join(__dirname, 'chrome-headless-shell-win64', 'chrome-headless-shell.exe');
  const shared = {serveUrl, browserExecutable, inputProps};
  const composition = await selectComposition({...shared, id: 'Offer'});
  const stage = path.join(path.dirname(target), '.' + require('node:crypto').randomUUID() + ext);
  try {
    if (ext === '.png') await renderStill({...shared, composition, output: stage, frame: Math.min(12, composition.durationInFrames - 1)});
    else await renderMedia({...shared, composition, outputLocation: stage, codec: 'h264', concurrency: 1});
    // Exclusive creation preserves any existing user output.
    await fs.promises.copyFile(stage, target, fs.constants.COPYFILE_EXCL);
  } finally { await fs.promises.rm(stage, {force: true}); }
}
main().catch(err => {console.error(err.message); process.exitCode = 1;});

"""Install checksum-pinned Windows wheels and local-only models in the selected root."""
import concurrent.futures
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import uuid

sys.stdout.reconfigure(encoding='utf-8')
sys.stderr.reconfigure(encoding='utf-8')
HERE = Path(__file__).resolve().parent

def stage(message):
    print('LINGDA_STAGE: ' + message, flush=True)

def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()

def fetch(entry, folder):
    target = folder / entry['name']
    if target.is_file() and digest(target) == entry['sha256']:
        return target
    tmp = target.with_suffix(target.suffix + '.part')
    curl = str(Path(os.environ['SystemRoot']) / 'System32' / 'curl.exe')
    for attempt in range(2):
        code = subprocess.call([curl, '--fail', '--location', '--proto', '=https',
                                '--proto-redir', '=https', '--silent', '--show-error',
                                '--connect-timeout', '20', '--max-time', '1800', '--retry', '2',
                                '--continue-at', '-', '--output', str(tmp), entry['url']])
        if code == 0 and digest(tmp) == entry['sha256']:
            tmp.replace(target)
            return target
        if code not in (0, 33, 416):
            raise RuntimeError(f'{target.name} 下载中断；重试可复用已下载内容')
        tmp.unlink(missing_ok=True)
    raise RuntimeError(f'{target.name} 校验失败')

def install(root, pack):
    lock_file = HERE / (pack + '-lock.json')
    manifest = json.loads(lock_file.read_text(encoding='utf-8-sig'))
    version = digest(lock_file)[:16]
    ready_dir = root / 'ready'
    ready_dir.mkdir(exist_ok=True)
    ready = ready_dir / (pack + '.json')
    previous = json.loads(ready.read_text(encoding='utf-8')) if ready.exists() else {}
    packages = root / 'packages'
    packages.mkdir(exist_ok=True)
    def probe(folder):
        subprocess.run([sys.executable, '-I', str(HERE/'media_tools.py'), str(root),
                        'probe-'+pack, str(folder)], check=True)
    if previous.get('version') == version:
        installed = packages / Path(previous['directory']).name
        if installed.is_dir():
            try:
                probe(installed)
                stage('组件已就绪，复用现有安装')
                return
            except subprocess.CalledProcessError:
                stage('检测到组件损坏，正在修复')
    cache = root / 'cache'
    cache.mkdir(exist_ok=True)
    items = [manifest['pip'], *manifest['wheels'], *manifest.get('model', [])]
    stage('下载并校验'+('拆镜、OCR 和音频分析组件' if pack=='analysis' else '语音组件及 small 多语模型'))
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        paths = list(pool.map(lambda row: fetch(row, cache), items))
    stage('正在装配独立运行目录')
    # Use a new immutable path. A failed upgrade cannot overwrite an active pack.
    work = Path(tempfile.mkdtemp(prefix=pack+'-'+version+'-', dir=packages))
    try:
        code = ('import sys,runpy;sys.path.insert(0,sys.argv.pop(1));'
                'sys.argv[0]="pip";runpy.run_module("pip",run_name="__main__")')
        wheels = paths[1:1+len(manifest['wheels'])]
        subprocess.run([sys.executable, '-I', '-c', code, str(paths[0]), '--isolated', 'install',
                        '--no-index', '--no-deps', '--no-warn-script-location','--disable-pip-version-check',
                        '--no-compile','--quiet','--target',str(work), *map(str,wheels)], check=True)
        if pack=='speech':
            model=work/'model'
            model.mkdir()
            for row in manifest['model']:
                try:
                    os.link(cache/row['name'],model/row['name'])
                except OSError:
                    shutil.copyfile(cache/row['name'],model/row['name'])
        stage('验证本地推理和实际文件读取')
        probe(work)
        tmp=ready.with_name(ready.name+'.'+uuid.uuid4().hex)
        tmp.write_text(json.dumps({'pack':pack,'version':version,'directory':work.name,
                                   'status':'ready','verified':True},ensure_ascii=False),encoding='utf-8')
        tmp.replace(ready)
    except BaseException:
        shutil.rmtree(work,ignore_errors=True)
        raise
    stage('安装完成')

if __name__ == '__main__':
    try:
        install(Path(sys.argv[1]).resolve(), sys.argv[2])
    except Exception as exc:
        print(str(exc),file=sys.stderr)
        sys.exit(1)

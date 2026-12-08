"""Prepare development comic translation models. Requires Python + requests.

The native runtime is supplied by the existing sherpa_onnx dependency.
Use --models to download development models outside App resources.
COMIC_MODEL_DIR selects the destination directory.
"""
import concurrent.futures
import hashlib
import json
from pathlib import Path
import requests
import os
import argparse
import tempfile

ROOT = Path(__file__).resolve().parent.parent
MANIFEST = ROOT / 'scripts/comic-offline-assets.json'


def prepare_model(model, item):
    target = Path(os.environ.get('COMIC_MODEL_DIR', str(Path(tempfile.gettempdir()) / 'comic-translation-models'))) / model['id'] / item['path']
    target.parent.mkdir(parents=True, exist_ok=True)
    if target.exists() and hashlib.sha256(target.read_bytes()).hexdigest() == item['sha256']:
        return model['id'] + '/' + item['path'] + ' verified'
    temporary = target.with_suffix(target.suffix + '.tmp')
    try:
        with requests.get('https://www.modelscope.cn/api/v1/models/' + model['model'] + '/repo/',
                          params={'Revision': model['revision'], 'FilePath': item['path']},
                          stream=True, timeout=(15, 45)) as response:
            response.raise_for_status()
            size = 0
            with temporary.open('wb') as stream:
                for block in response.iter_content(1024 * 1024):
                    size += len(block)
                    if size > item['size']:
                        raise ValueError('Asset exceeds pinned size')
                    stream.write(block)
        if temporary.stat().st_size != item['size'] or hashlib.sha256(temporary.read_bytes()).hexdigest() != item['sha256']:
            raise ValueError('Asset checksum mismatch: ' + item['path'])
        temporary.replace(target)
        return model['id'] + '/' + item['path'] + ' downloaded'
    finally:
        temporary.unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--models', action='store_true', help='Prepare development models outside the App resources')
    if parser.parse_args().models:
        manifest = json.loads(MANIFEST.read_text(encoding='utf-8'))
        with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
            for result in pool.map(lambda task: prepare_model(task[0], task[1]),
                                   [(model, item) for model in manifest['models'] for item in model['files']]):
                print(result, flush=True)
    else:
        print('Comic translation uses the native runtime supplied by sherpa_onnx.')


if __name__ == '__main__':
    main()

#!/usr/bin/env python3
import json, pathlib, re
scene_path = pathlib.Path('assets/scenes/schiff_unterdeck/schiff_unterdeck.json')
base = pathlib.Path('assets/scenes/schiff_unterdeck/audio')

assert scene_path.exists(), f"Missing {scene_path}"
js = json.loads(scene_path.read_text())
responses = js.get('responses', {})

def norm(s):
    if not s: return ''
    s = s.lower()
    s = s.replace('ä','ae').replace('ö','oe').replace('ü','ue').replace('ß','ss')
    s = re.sub(r'[^a-z0-9_]', '', s.replace(' ', '_'))
    return s

summary = []
changed = 0
for resp_key, resp in responses.items():
    resp_dir = base / resp_key
    if not resp_dir.exists():
        summary.append((resp_key, 'no_dir'))
        continue
    # collect files per speaker dir
    files_by_speaker = {}
    for d in sorted([p for p in resp_dir.iterdir() if p.is_dir()], key=lambda x: x.name.lower()):
        files = sorted([f for f in d.iterdir() if f.is_file() and f.suffix.lower() in ['.mp3','.wav','.ogg']], key=lambda x: x.name.lower())
        if files:
            files_by_speaker[norm(d.name)] = files
    # root files
    root_files = sorted([f for f in resp_dir.iterdir() if f.is_file() and f.suffix.lower() in ['.mp3','.wav','.ogg']], key=lambda x: x.name.lower())
    if root_files:
        files_by_speaker['__root__'] = root_files
    # prepare speaker->indices
    lines = resp.get('lines', [])
    speaker_indices = {}
    for idx,line in enumerate(lines):
        sp = line.get('speaker')
        key = norm(sp) if sp else '__no_speaker__'
        speaker_indices.setdefault(key, []).append(idx)
    mapped = 0
    warnings = []
    # assign for each speaker
    for sk, indices in speaker_indices.items():
        if sk == '__no_speaker__':
            # use root files if available
            files = files_by_speaker.get('__root__', [])
            for i, li in enumerate(indices):
                if i < len(files):
                    lines[li]['file'] = str(pathlib.Path('assets/scenes/schiff_unterdeck/audio')/resp_key/files[i].name)
                    mapped += 1
                    changed += 1
                else:
                    warnings.append('not_enough_root_files')
            continue
        # find matching dir
        match = None
        if sk in files_by_speaker:
            match = sk
        else:
            # fuzzy: try substring
            for k in files_by_speaker.keys():
                if k != '__root__' and k.startswith(sk[:2]):
                    match = k; break
        if not match:
            warnings.append(f'no_folder_for_{sk}')
            continue
        files = files_by_speaker.get(match, [])
        for i, li in enumerate(indices):
            if i < len(files):
                lines[li]['audio'] = str(pathlib.Path('assets/scenes/schiff_unterdeck/audio')/resp_key/match/files[i].name)
                mapped +=1
                changed +=1
            else:
                warnings.append(f'not_enough_files_for_{match}')
    summary.append((resp_key, mapped, warnings))

if changed>0:
    scene_path.write_text(json.dumps(js, ensure_ascii=False, indent=2))

print('changed', changed)
for r in summary:
    print(r)

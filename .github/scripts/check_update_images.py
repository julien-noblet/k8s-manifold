#!/usr/bin/env python3
# Simple script used by the GitHub Action to check image digests via skopeo and
# update k8s/base/kustomization.yaml when a tracked tag's digest changed.

import subprocess
import sys
import yaml
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
KUST = ROOT / 'k8s' / 'base' / 'kustomization.yaml'
IMAGES_YAML = ROOT / 'images.yaml'

def skopeo_digest(image, tag):
    full = f"docker://{image}:{tag}"
    try:
        r = subprocess.run(['skopeo', 'inspect', '--format', '{{.Digest}}', full], check=True, capture_output=True, text=True)
        return r.stdout.strip()
    except subprocess.CalledProcessError as e:
        print(f"ERROR: skopeo failed for {full}: {e.stderr}")
        return None


def load_kustomize():
    return yaml.safe_load(KUST.read_text())


def write_kustomize(obj):
    KUST.write_text(yaml.safe_dump(obj, sort_keys=False))


def main():
    if not IMAGES_YAML.exists():
        print(f"images.yaml not found at {IMAGES_YAML}")
        sys.exit(1)

    imgs = yaml.safe_load(IMAGES_YAML.read_text())['images']
    k = load_kustomize()
    changed = False
    images_block = k.get('images', [])

    for entry in imgs:
        name = entry['name']
        tag = entry.get('trackTag', 'latest')
        print(f"Checking {name}:{tag}...")
        digest = skopeo_digest(name, tag)
        if not digest:
            print(f"Could not get digest for {name}:{tag}, skipping")
            continue
        # Ensure digest string has prefix sha256:...
        if not digest.startswith('sha256:'):
            digest = digest
        # Find existing image line in kustomize
        found = False
        for img in images_block:
            # compare by repository name suffix (handle docker.io/ prefix or exact match)
            # The definition in images.yaml should match kustomization.yaml name
            if img.get('name') == name:
                found = True
                # We update digest by setting newName to name@digest and clearing newTag if present
                # or we can use digest field if kustomize supports it, but name@digest is robust
                # The reference script used newName = name@digest. 
                # Note: If we use name@digest, we should remove 'newTag' to ensure digest is used.
                
                # Construct newName with digest
                newName = f"{name}@{digest}"
                
                currentNewName = img.get('newName')
                # If currentNewName implies a digest (contains @sha256), compare it.
                # If currently using tag (newTag), we want to switch to digest.
                
                if currentNewName != newName:
                    print(f"-> Updating pinned digest for {name} -> {digest}")
                    img['newName'] = newName
                    if 'newTag' in img:
                        del img['newTag'] # Remove tag to enforce digest
                    changed = True
                else:
                    print(f"-> No change for {name}")
                break
        if not found:
            # Add new entry if not in kustomization (optional, but good for sync)
            print(f"-> Adding new pin for {name} -> {digest}")
            images_block.append({'name': name, 'newName': f"{name}@{digest}"})
            changed = True

    if changed:
        k['images'] = images_block
        write_kustomize(k)
        print("kustomization updated")
        sys.exit(0)  # signal change
    else:
        print("no updates")
        sys.exit(2)  # signal no change

if __name__ == '__main__':
    main()

#!/usr/bin/env python3
"""Rebrand Chromium UI strings in .grd and zh-CN .xtb files while preserving
GRIT message-ID fingerprints so localized Chinese strings never fall back to
English.

Usage:
  python3 tools/lite_client/rebrand_strings.py <OldBrand> <NewBrand>
Example:
  python3 tools/lite_client/rebrand_strings.py Chromium Aether
"""

import collections
import os
import re
import sys
import xml.etree.ElementTree as ET

SRC_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
sys.path.insert(0, os.path.join(SRC_ROOT, "tools", "grit"))

from grit import grd_reader  # noqa: E402
from grit.node import message as grit_message  # noqa: E402


PAIRS = [
    (
        "chrome/app/chromium_strings.grd",
        "chrome/app/resources/chromium_strings_zh-CN.xtb",
    ),
    (
        "components/components_chromium_strings.grd",
        "components/strings/components_chromium_strings_zh-CN.xtb",
    ),
]


def collect_ids(grd_path):
    """Map (message_name, order_index) -> grit_id using Chromium's own parser."""
    doc = grd_reader.Parse(grd_path, defines={"is_macosx": True, "_chromium": True})
    result = {}
    counts = {}
    for node in doc.ActiveDescendants():
        if isinstance(node, grit_message.MessageNode):
            name = node.attrs.get("name", "")
            idx = counts.get(name, 0)
            counts[name] = idx + 1
            result[(name, idx)] = node.GetCdata() and node.clique.GetId() or node.clique.GetId()
    return result


class PermissiveDefines(dict):
    """Dict that returns False for any unspecified GRIT define."""

    def __contains__(self, key):
        return True

    def __getitem__(self, key):
        return dict.get(self, key, False)


def collect_all_message_ids(grd_path):
    """Collect IDs for ALL MessageNodes in the GRD (active or inactive)."""
    defs = PermissiveDefines(
        {
            "is_macosx": True,
            "_chromium": True,
            "toolkit_views": True,
            "enable_extensions": True,
            "enable_printing": True,
            "enable_print_preview": True,
            "enable_pdf": True,
            "enable_plugins": True,
        }
    )
    doc = grd_reader.Parse(grd_path, defines=defs, target_platform="darwin")
    result = {}
    counts = {}
    for node in doc:
        if isinstance(node, grit_message.MessageNode):
            name = node.attrs.get("name", "")
            idx = counts.get(name, 0)
            counts[name] = idx + 1
            result[(name, idx)] = node.clique.GetId()
    return result


def replace_brand_in_text(text, old_brand, new_brand):
    """Replace standalone OldBrand (including &OldBrand mac/win mnemonics) while
    preserving ChromiumOS and URLs/domains."""
    if not text or old_brand not in text:
        return text
    # Avoid touching URLs like https://chromium.org or ChromiumOS
    pattern = re.compile(
        r"(?<!://)(?<![A-Za-z0-9_./-])(&?)" + re.escape(old_brand) + r"(?![A-Za-z0-9_])"
    )
    return pattern.sub(lambda m: m.group(1) + new_brand, text)


def rewrite_grd(grd_path, old_brand, new_brand):
    """Rewrite text inside <message> tags only, leaving XML tags, attributes,
    comments, and <ph> names untouched."""
    with open(grd_path, "r", encoding="utf-8") as f:
        content = f.read()

    # Match each <message ...>...</message> block non-greedily
    msg_re = re.compile(r"(<message\b[^>]*>)(.*?)(</message>)", re.DOTALL)

    def repl_message(match):
        open_tag, body, close_tag = match.groups()
        # Split body into XML tags (<...>) and text segments so we never alter
        # attribute values or placeholder names inside <ph name="...">.
        parts = re.split(r"(<[^>]+>)", body)
        for i in range(0, len(parts), 2):
            parts[i] = replace_brand_in_text(parts[i], old_brand, new_brand)
        return open_tag + "".join(parts) + close_tag

    new_content = msg_re.sub(repl_message, content)
    with open(grd_path, "w", encoding="utf-8") as f:
        f.write(new_content)


def rewrite_xtb(xtb_path, id_map, old_brand, new_brand):
    """Update <translation id="old_id"> -> <translation id="new_id"> and replace
    OldBrand -> NewBrand in translation text."""
    with open(xtb_path, "r", encoding="utf-8") as f:
        content = f.read()

    trans_re = re.compile(
        r'(<translation\b[^>]*\bid=")([^"]+)("[^>]*>)(.*?)(</translation>)',
        re.DOTALL,
    )
    remapped = 0
    text_updated = 0

    def repl_trans(match):
        nonlocal remapped, text_updated
        prefix, tid, mid, body, suffix = match.groups()
        new_tid = id_map.get(tid, tid)
        if new_tid != tid:
            remapped += 1
        parts = re.split(r"(<[^>]+>)", body)
        changed = False
        for i in range(0, len(parts), 2):
            updated = replace_brand_in_text(parts[i], old_brand, new_brand)
            if updated != parts[i]:
                parts[i] = updated
                changed = True
        if changed:
            text_updated += 1
        return f"{prefix}{new_tid}{mid}{''.join(parts)}{suffix}"

    new_content = trans_re.sub(repl_trans, content)
    with open(xtb_path, "w", encoding="utf-8") as f:
        f.write(new_content)
    return remapped, text_updated


def main():
    if len(sys.argv) != 3:
        print("Usage: rebrand_strings.py <OldBrand> <NewBrand>", file=sys.stderr)
        sys.exit(1)
    old_brand, new_brand = sys.argv[1], sys.argv[2]

    for grd_rel, xtb_rel in PAIRS:
        grd_path = os.path.join(SRC_ROOT, grd_rel)
        xtb_path = os.path.join(SRC_ROOT, xtb_rel)

        old_ids = collect_all_message_ids(grd_path)
        rewrite_grd(grd_path, old_brand, new_brand)
        new_ids = collect_all_message_ids(grd_path)

        # Validate XML still parses cleanly
        ET.parse(grd_path)

        id_map = {}
        for key, old_id in old_ids.items():
            new_id = new_ids.get(key)
            if new_id and new_id != old_id:
                id_map[old_id] = new_id

        remapped, text_updated = rewrite_xtb(xtb_path, id_map, old_brand, new_brand)
        ET.parse(xtb_path)
        print(
            f"Updated {grd_rel} & {xtb_rel}: "
            f"{len(id_map)} GRD IDs changed, {remapped} XTB IDs remapped, "
            f"{text_updated} XTB texts updated."
        )


if __name__ == "__main__":
    main()

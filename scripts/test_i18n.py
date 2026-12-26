"""Regression tests for the translation gate; never call Copilot or GitHub."""
import json
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import polib

import i18n


def entry(msg, text='', plural=''):
    return polib.POEntry(msgid=msg, msgstr=text, msgid_plural=plural)


class TranslationTest(unittest.TestCase):
    def test_display_name_only_changes_visible_labels(self):
        source = """{"admin/network/qosify": {"title": "qosify"}}
_('qosify'); _("qosify"); uci.get('qosify'); _('qosify service')
"""
        expected = source.replace('"title": "qosify"', '"title": "QoSify"').replace(
            "_('qosify')", "_('QoSify')").replace('_("qosify")', '_("QoSify")')
        self.assertEqual(i18n.display_name(source), expected)
        self.assertEqual(i18n.display_name(expected), expected)

    def test_static_page_status_menu_acl_and_plural(self):
        files = {
            i18n.MAIN: "_('Interface'); N_(n, '%d rule', '%d rules');",
            i18n.STATUS: "_('Status');",
            i18n.MENU: json.dumps({'menu': {'title': 'QoSify settings'}}),
            i18n.ACL: json.dumps({'acl': {'description': 'Control QoSify'}}),
        }
        with tempfile.TemporaryDirectory() as directory:
            installer = Path(directory) / 'qosify-luci.sh'
            script = 'exit 1\n' + ''.join(
                f'\tcat > "{i18n.HEREDOCS[name]}" << \'EOF\' || fail "file"\n{text}\nEOF\n'
                for name, text in files.items()
            )
            target = f'> "{i18n.HEREDOCS[i18n.MAIN]}"'
            versioned = script.replace(f'cat {target}', f'sed "s/@VERSION@/$VERSION/" {target}')
            for upstream in (script, versioned):
                installer.write_text(upstream, encoding='utf-8')
                template = i18n.messages(i18n.extract_installer(installer))
                self.assertEqual(set(template), {'Interface', '%d rule', 'Status', 'QoSify settings', 'Control QoSify'})
                self.assertEqual(template['%d rule'].msgid_plural, '%d rules')

    def test_new_corrected_removed_and_preserved(self):
        template = {key.msgid: key for key in (entry('Keep %s'), entry('New'), entry('Corrected %d'))}
        catalog = {key.msgid: key for key in (entry('Keep %s', '原译 %s'), entry('Old'), entry('Typo %d'))}
        missing, removed = i18n.delta(template, catalog)
        self.assertEqual(set(missing), {'New', 'Corrected %d'})
        self.assertEqual(removed, ['Old', 'Typo %d'])
        official = {'New': entry('New', '新增'), 'Corrected %d': entry('Corrected %d', '修正 %s')}
        translated, rows = i18n.prepare(missing, official)
        self.assertEqual(translated, {'New': '新增'})
        self.assertEqual([row['msgid'] for row in rows], ['Corrected %d'])
        translated.update(i18n.parse_reply('[{"id":0,"zh":"修正 %d"}]', rows))
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'qosify.po'
            original = '#. review this\nmsgid "Keep %s"\nmsgstr "原译 %s"'
            obsolete = '\n\n#~ msgid "New"\n#~ msgstr "过期的译文"\n'
            path.write_text(original + '\n\nmsgid "Old"\nmsgstr "旧"\n\nmsgid "Typo %d"\nmsgstr "旧 %d"' + obsolete, encoding='utf-8')
            rendered = i18n.render(path, template, translated, removed)
            self.assertIn(original, rendered)
            self.assertNotIn('#~ msgid "New"', rendered)
            path.write_text(rendered, encoding='utf-8')
            self.assertEqual(i18n.delta(template, i18n.active(polib.pofile(str(path), encoding='utf-8'))), ({}, []))

    def test_plural_change_requires_review(self):
        ref = entry('%d rule', plural='%d rules.')
        previous = entry('%d rule', plural='%d rules')
        previous.msgstr_plural = {0: '%d 条规则'}
        self.assertEqual(i18n.delta({ref.msgid: ref}, {previous.msgid: previous})[0], {ref.msgid: ref})

    def test_invalid_or_injected_responses(self):
        rows = [{'id': 0, 'msgid': 'Port %d %s <port>', 'plural': ''}]
        self.assertEqual(i18n.parse_reply('```json\n[{"id":0,"zh":"端口 %d %s <port>"}]\n```', rows),
                         {'Port %d %s <port>': '端口 %d %s <port>'})
        for text in ('端口 %s %d <port>', '端口 %d %s', '端口 %d %s <port><img src=x onerror=x>',
                     '端口 %d %s <port>\x00', ''):
            with self.subTest(text=text), self.assertRaises(ValueError):
                i18n.parse_reply(json.dumps([{'id': 0, 'zh': text}]), rows)
        for value in ([], [{'id': 3, 'zh': '端口 %d %s <port>'}], [{'id': True, 'zh': ''}]):
            with self.subTest(value=value), self.assertRaises(ValueError):
                i18n.parse_reply(json.dumps(value), rows)

    def test_no_token_or_budget_opt_in_calls_nothing(self):
        with patch.dict(i18n.os.environ, {'QOSIFY_COPILOT_INCLUDED_ONLY': 'false'}, clear=True):
            with patch.object(i18n.subprocess, 'run') as run:
                with self.assertRaisesRegex(ValueError, 'not configured'):
                    i18n.copilot([], Path('copilot'))
                run.assert_not_called()

    def test_cli_failure_and_isolation(self):
        rows = [{'id': 0, 'msgid': 'New', 'plural': ''}]
        dummy = {'COPILOT_GITHUB_TOKEN': 'github_pat_placeholder', 'QOSIFY_COPILOT_INCLUDED_ONLY': 'true',
                 'GH_TOKEN': 'not-for-copilot', 'OPENWRT_APK_SIGNING_KEY_20261207': 'not-for-copilot'}
        with patch.dict(i18n.os.environ, dummy), patch.object(i18n.subprocess, 'run') as run:
            run.return_value.returncode = 1
            run.return_value.stderr = 'Authentication failed: 401 github_pat_placeholder'
            run.return_value.stdout = ''
            with self.assertRaisesRegex(ValueError, '^Copilot rejected authentication or access; no translation was written$'):
                i18n.copilot(rows, Path('copilot'))
            self.assertNotIn('GH_TOKEN', run.call_args.kwargs['env'])
            self.assertNotIn('OPENWRT_APK_SIGNING_KEY_20261207', run.call_args.kwargs['env'])
            self.assertIn('--available-tools=qosify_no_tools', run.call_args.args[0])

    def test_release_offset(self):
        with tempfile.TemporaryDirectory() as directory:
            makefile = Path(directory) / 'Makefile'
            offset = Path(directory) / 'release-offset'
            makefile.write_text('PKG_RELEASE:=2\n', encoding='utf-8')
            offset.write_text('1\n', encoding='ascii')
            i18n.bump_makefile(makefile, offset)
            self.assertEqual(makefile.read_text(encoding='utf-8'), 'PKG_RELEASE:=3\n')


if __name__ == '__main__':
    unittest.main()

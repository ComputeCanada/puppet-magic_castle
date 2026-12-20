"""Exercise the server's host-group reconciliation without a live directory."""
import json
from pathlib import Path
import runpy
import sys
import unittest
from unittest.mock import Mock, call, patch


SCRIPT = Path(__file__).resolve().parents[1] / 'site/profile/files/freeipa/mc-ipa-pkinit'
SERVER = 'mgmt1.int.example.org'
NODE = 'node1.int.example.org'


class HostGroupTest(unittest.TestCase):
    def setUp(self):
        self.api = Mock()
        self.api.env.host = SERVER
        self.cmd = self.api.Command
        with patch.dict(sys.modules, ipalib=Mock(api=self.api), cryptography=Mock()):
            script = runpy.run_path(str(SCRIPT))
        self.reconcile = script['reconcile_groups']
        self.main = script['main']
        self.owner = script['OWNER']
        self.groups = []
        self.cmd.hostgroup_find.return_value = {'result': self.groups, 'truncated': False}
        self.cmd.hostgroup_add_member.side_effect = self.add
        self.cmd.hostgroup_remove_member.side_effect = self.remove
        self.cmd.hostgroup_add.side_effect = self.create

    def create(self, name, description):
        self.groups.append({'cn': [name], 'description': [description], 'member_host': []})

    def members(self, name):
        return next(g for g in self.groups if g['cn'] == [name])['member_host']

    def add(self, name, host):
        self.members(name).extend(host)
        return {'completed': len(host), 'failed': {'member': {'host': []}}}

    def remove(self, name, host):
        for fqdn in host:
            self.members(name).remove(fqdn)
        return {'completed': len(host), 'failed': {'member': {'host': []}}}

    def test_initial_creation_and_pool_members_are_idempotent(self):
        second = 'node2.int.example.org'
        hosts = {second: ['node', 'pool'], NODE: ['node']}
        self.assertFalse(self.reconcile(hosts, True))
        self.cmd.hostgroup_add.assert_not_called()
        self.assertTrue(self.reconcile(hosts, False))
        self.assertEqual(self.members('pool'), [second])
        self.cmd.hostgroup_add_member.assert_any_call('node', host=[NODE, second])
        self.cmd.reset_mock()
        self.assertTrue(self.reconcile(hosts, True))
        self.assertEqual(self.cmd.mock_calls, [call.hostgroup_find(no_members=False, sizelimit=0)])

    def test_revokes_stale_access_before_repairing_membership(self):
        self.create('node', self.owner)
        self.create('retired', self.owner)
        self.add('retired', [NODE])
        self.create('custom', 'operator')
        self.add('custom', [SERVER])
        self.create('ipaservers', self.owner)
        self.add('ipaservers', [SERVER])
        hosts = {NODE: ['node']}
        self.assertFalse(self.reconcile(hosts, True))
        self.assertEqual(self.members('retired'), [NODE])
        self.reconcile(hosts, False)
        self.assertEqual(self.cmd.mock_calls[-2:], [
            call.hostgroup_remove_member('retired', host=[NODE]),
            call.hostgroup_add_member('node', host=[NODE]),
        ])
        self.assertEqual(self.members('custom'), [SERVER])
        self.assertEqual(self.members('ipaservers'), [SERVER])
        self.assertTrue(self.reconcile(hosts, True))

    def test_refuses_unowned_and_system_groups(self):
        self.groups.append({'cn': ['custom']})
        for tag in ['custom', 'IPASERVERS']:
            with self.assertRaises(RuntimeError):
                self.reconcile({NODE: ['node', tag]}, False)
        self.cmd.hostgroup_add.assert_not_called()
        self.cmd.hostgroup_add_member.assert_not_called()

    def test_incomplete_search_and_partial_revocation_stop_grants(self):
        self.create('retired', self.owner)
        self.add('retired', [NODE])
        self.create('login', self.owner)
        self.cmd.hostgroup_find.return_value['truncated'] = True
        with self.assertRaisesRegex(RuntimeError, 'Incomplete'):
            self.reconcile({NODE: ['login']}, False)
        self.cmd.hostgroup_remove_member.assert_not_called()
        self.cmd.hostgroup_find.return_value['truncated'] = False
        self.cmd.hostgroup_remove_member.side_effect = None
        self.cmd.hostgroup_remove_member.return_value = {
            'completed': 0, 'failed': {'member': {'host': [(NODE, 'failure')]}}}
        with self.assertRaisesRegex(RuntimeError, 'retired'):
            self.reconcile({NODE: ['login']}, False)
        self.cmd.hostgroup_add_member.assert_not_called()

    def test_ipa_server_gets_tags_without_self_enrollment(self):
        config = {'domain': 'int.example.org', 'hosts': {'mgmt1': ['mgmt'], 'node1': ['node']}}
        self.cmd.host_find.return_value = {'truncated': False, 'result': []}
        with patch.object(Path, 'read_text', return_value=json.dumps(config)), \
             patch.object(sys, 'argv', [str(SCRIPT)]), \
             patch.dict(self.main.__globals__, reconcile_rule=Mock(return_value=True)):
            self.assertTrue(self.main())
        self.cmd.host_add.assert_called_once_with(NODE, force=True)
        self.assertEqual(self.members('mgmt'), [SERVER])


if __name__ == '__main__':
    unittest.main()

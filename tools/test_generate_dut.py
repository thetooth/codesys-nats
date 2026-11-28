"""Regression tests for enum parsing and generated PLCopen XML."""
import tempfile
import unittest
from pathlib import Path
from xml.etree import ElementTree as ET

from generate_dut import Codec, Enum, declarations, dependencies, endpoint_blocks, write_xml


class EnumTests(unittest.TestCase):
    def parse(self, source):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'types.st'
            path.write_text(source, encoding='utf-8')
            return declarations([path])

    def test_user_example_as_top_level_payload(self):
        types = self.parse('''TYPE AppCommand :
ENUM
    Start,
    Stop,
    SetTemperature,
END_ENUM
END_TYPE''')
        command = types['appcommand']
        self.assertIsInstance(command, Enum)
        self.assertEqual(command.members, [('Start', 0), ('Stop', 1), ('SetTemperature', 2)])
        self.assertEqual(command.declaration, '''TYPE AppCommand :
(
    Start := 0,
    Stop := 1,
    SetTemperature := 2
) INT;
END_TYPE''')
        self.assertEqual(self.parse(command.declaration)['appcommand'].members, command.members)
        writer = Codec('write', types, 'Nats.').object(command)
        reader = Codec('read', types, 'Nats.').object(command)
        self.assertIn('AppCommand.SetTemperature: json.Raw(\'"SetTemperature"\');', writer.body)
        self.assertIn('ELSE\n    json.ok := FALSE;', writer.body)
        self.assertIn("json.KeyEquals('SetTemperature')", reader.body)
        self.assertIn('data := AppCommand.SetTemperature;', reader.body)
        self.assertIn('ELSE\n    RETURN;', reader.body)
        self.assertIn('json.Next();', reader.body)

    def test_struct_array_dependencies_and_xml(self):
        types = self.parse('''
TYPE E : (Idle := -1, Start := 16#10, Alias := 16, Stop,) DINT; END_TYPE
TYPE Inner : STRUCT command : E; END_STRUCT END_TYPE
TYPE Outer : STRUCT commands : ARRAY[-1..1] OF e; child : Inner; END_STRUCT END_TYPE
''')
        self.assertEqual(types['e'].members, [('Idle', -1), ('Start', 16), ('Alias', 16), ('Stop', 17)])
        self.assertEqual(dependencies(types['outer'], types, ['outer']), ['e', 'inner'])
        writer = Codec('write', types, '').object(types['outer'])
        reader = Codec('read', types, '').object(types['outer'])
        self.assertIn('CASE data.commands[index0] OF', writer.body)
        self.assertIn('E.Start:', writer.body)
        self.assertNotIn('E.Alias:', writer.body)  # Aliases share one CASE label.
        self.assertIn('data.commands[index2] := E.Alias;', reader.body)
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / 'enum.xml'
            pous = [writer, reader, *endpoint_blocks('Example', 'E', 'Outer', 'Nats.')]
            write_xml(output, list(types.values()), pous)
            root = ET.parse(output).getroot()
            ns = {'p': 'http://www.plcopen.org/xml/tc6_0200'}
            enum = root.find(".//p:dataType[@name='E']/p:baseType/p:enum", ns)
            self.assertEqual(enum.find('p:values/p:value', ns).attrib, {'name': 'Idle', 'value': '-1'})
            self.assertIsNotNone(enum.find('p:baseType/p:DINT', ns))
            self.assertIn('TYPE E :\n(', types['e'].declaration)
            declaration = root.find(".//p:dataType[@name='E']//{http://www.w3.org/1999/xhtml}xhtml", ns).text
            self.assertIn(') DINT;\nEND_TYPE', declaration)
            self.assertEqual(self.parse(declaration)['e'].members, types['e'].members)
            self.assertIsNotNone(root.find(".//p:pou[@name='FB_NatsRequest_Example']", ns))

    def test_invalid_enums(self):
        for body in ('', 'Start,,Stop', 'Start, start', 'Start := 32768',
                     'Start := 32767, Stop', 'Start := 3#10', 'Start := Other'):
            with self.subTest(body=body), self.assertRaises(ValueError):
                self.parse(f'TYPE E : ENUM {body} END_ENUM END_TYPE')
        with self.assertRaises(ValueError):
            self.parse('TYPE E : (Start) : REAL; END_TYPE')
        with self.assertRaises(ValueError):
            self.parse('TYPE E : (Start); END_TYPE TYPE e : STRUCT x : INT; END_STRUCT END_TYPE')

    def test_existing_structs(self):
        root = Path(__file__).resolve().parents[1]
        types = declarations([root / 'examples' / 'Telemetry.st', root / 'examples' / 'Command.st'])
        for structure in types.values():
            for mode in ('write', 'read'):
                self.assertTrue(Codec(mode, types, 'Nats.').object(structure).body)


if __name__ == '__main__':
    unittest.main()

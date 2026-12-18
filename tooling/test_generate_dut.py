"""Regression tests for enum parsing and generated PLCopen XML."""
import tempfile
import unittest
from pathlib import Path
from xml.etree import ElementTree as ET

from generate_dut import Codec, Enum, declarations, dependencies, endpoint_blocks, write_xml


class ParserTestCase(unittest.TestCase):
    def parse(self, source):
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / 'types.st'
            path.write_text(source, encoding='utf-8')
            return declarations([path])


class CamelCaseTests(ParserTestCase):
    def test_wire_keys_only(self):
        types = self.parse("""TYPE Process : STRUCT
            heaterSSR : BOOL; setPoint : REAL; PIDOutput : REAL; tank_id : INT;
        END_STRUCT END_TYPE""")
        process = types["process"]
        writer = Codec("write", types, "Nats.").object(process).body
        reader = Codec("read", types, "Nats.").object(process).body
        for key in ("heaterSsr", "setPoint", "pidOutput", "tankId"):
            self.assertIn(f'"{key}"', writer)
            self.assertIn(f"json.KeyEquals('{key}')", reader)
        for body in (reader, writer):
            self.assertIn("data.heaterSSR", body)
            self.assertNotIn("data.heaterSsr", body)
        self.assertNotIn('"heaterSSR"', writer)
        self.assertNotIn("json.KeyEquals('heaterSSR')", reader)

    def test_collision(self):
        types = self.parse("TYPE T : STRUCT tank_id : INT; tankId : INT; END_STRUCT END_TYPE")
        with self.assertRaisesRegex(ValueError, "duplicate JSON key"):
            Codec("read", types, "").object(types["t"])


class EnumTests(ParserTestCase):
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
        self.assertIn('ELSE\n    json.Invalidate();', writer.body)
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
        self.assertIn('json.Invalidate();', writer.body)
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
            self.assertIsNotNone(root.find(".//p:pou[@name='Request_Example']", ns))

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


class OptionalFieldTests(ParserTestCase):
    def test_optional_attribute_is_consumed_in_imported_dut(self):
        types = self.parse('''TYPE Command : STRUCT
    {attribute 'displaymode' := 'hex'}
    {attribute 'OpTiOnAl'} value : INT;
    text : STRING := '{attribute $'optional$'}';
END_STRUCT END_TYPE''')
        command = types['command']
        self.assertTrue(command.fields[0][1].optional)
        self.assertNotIn("{attribute 'OpTiOnAl'}", command.declaration)
        self.assertIn("{attribute 'displaymode' := 'hex'}", command.declaration)
        self.assertIn("'{attribute $'optional$'}'", command.declaration)
        reader = Codec('read', types, '').object(command)
        with tempfile.TemporaryDirectory() as directory:
            output = Path(directory) / 'optional.xml'
            write_xml(output, [command], [reader])
            root = ET.parse(output).getroot()
            declaration = root.find('.//{http://www.w3.org/1999/xhtml}xhtml').text
            self.assertEqual(declaration, command.declaration)
        self.assertIn('Read_Command := seen3;', reader.body)

    def test_optional_annotations(self):
        types = self.parse('''TYPE Command : STRUCT
    {attribute 'optional'}
    Value, OtherValue : REAL;
    // {attribute 'optional'}
    Kind : STRING(64);
    (* {attribute 'optional'} *)
    Count : INT;
END_STRUCT END_TYPE''')
        command = types['command']
        self.assertEqual([t.optional for _, t in command.fields], [True, True, False, False])
        reader = Codec('read', types, '').object(command)
        flags = [name for name, kind in reader.sections['localVars'] if name.startswith('seen')]
        self.assertEqual(reader.body.splitlines()[-1],
                         f'Read_Command := {flags[2]} AND {flags[3]};')
        # Optional fields still reject duplicates and validate any supplied value.
        for flag in flags:
            self.assertIn(f'IF {flag} THEN RETURN; END_IF;', reader.body)
        self.assertIn('json.GetReal(', reader.body)
        writer = Codec('write', types, '').object(command)
        self.assertIn('json.PutReal(REAL_TO_LREAL(data.Value));', writer.body)
        self.assertIn("// {attribute 'optional'}", command.declaration)
        self.assertIn("(* {attribute 'optional'} *)", command.declaration)
        self.assertEqual(command.declaration.count("{attribute 'optional'}"), 2)

    def test_nested_and_all_optional(self):
        types = self.parse('''TYPE Inner : STRUCT value : REAL; END_STRUCT END_TYPE
TYPE Outer : STRUCT {attribute 'optional'} child : Inner; name : STRING; END_STRUCT END_TYPE
TYPE OptionalOnly : STRUCT {attribute 'optional'} value : INT; END_STRUCT END_TYPE''')
        for key in ('inner', 'outer'):
            strict = Codec('read', types, '').object(types[key]).body
            self.assertNotEqual(strict.splitlines()[-1], f'Read_{types[key].name} := TRUE;')
            self.assertIn('IF json.kind <> 125 THEN RETURN; END_IF;', strict)
            self.assertIn('IF json.kind <> 115 THEN RETURN; END_IF;', strict)
        outer = Codec('read', types, '').object(types['outer'])
        flags = [name for name, _ in outer.sections['localVars'] if name.startswith('seen')]
        self.assertEqual(outer.body.splitlines()[-1], f'Read_Outer := {flags[1]};')
        self.assertIn('NOT Read_Inner(json, data.child)', outer.body)
        self.assertEqual(Codec('read', types, '').object(types['optionalonly']).body.splitlines()[-1],
                         'Read_OptionalOnly := TRUE;')

    def test_endpoint_decode_starts_from_last_success(self):
        subscription, _, request = endpoint_blocks('Demo', 'Command', 'Command', 'Nats.')
        self.assertIn('decoded := data;\nreader.Attach', subscription.body)
        self.assertIn('decoded := response;\n        reader.Attach', request.body)
        # Output updates remain after validation of the whole message.
        self.assertLess(subscription.body.index('reader.kind <> 0'), subscription.body.index('data := decoded;'))
        self.assertLess(request.body.index('reader.kind <> 0'), request.body.index('response := decoded;'))


if __name__ == '__main__':
    unittest.main()

"""Generate typed CODESYS NATS blocks from IEC 61131-3 STRUCT and enum declarations.
STRUCT fields always use lower camelCase JSON keys."""
import argparse
import re
from dataclasses import dataclass
from pathlib import Path
from xml.etree import ElementTree as ET

IDENT = r"[A-Za-z_][A-Za-z_0-9]*"
SIGNED = dict(SINT=8, INT=16, DINT=32, LINT=64)
UNSIGNED = dict(USINT=8, UINT=16, UDINT=32, ULINT=64, BYTE=8, WORD=16, DWORD=32, LWORD=64)
FLOAT = dict(REAL="3.4028234663852886E38", LREAL="1.7976931348623157E308")
BUILTINS = {"BOOL", "TIME", *SIGNED, *UNSIGNED, *FLOAT}
XML_NS = "http://www.plcopen.org/xml/tc6_0200"
XHTML_NS = "http://www.w3.org/1999/xhtml"
DECL_URL = "http://www.3s-software.com/plcopenxml/interfaceasplaintext"
OPTIONAL_ATTRIBUTE = re.compile(r"\{\s*attribute\s+'optional'\s*\}", re.I)


@dataclass
class Type:
    name: str
    capacity: int = 0
    bounds: tuple = ()
    element: "Type | None" = None
    optional: bool = False


@dataclass
class Struct:
    name: str
    fields: list
    declaration: str


@dataclass
class Enum:
    name: str
    members: list
    base: str
    declaration: str


@dataclass
class Pou:
    name: str
    kind: str
    return_type: str
    sections: dict
    body: str


def declarations(paths):
    structs = {}
    syntax = re.compile(
        rf"TYPE\s+({IDENT})\s*:\s*(?:STRUCT\b(?P<struct>.*?)\bEND_STRUCT|"
        rf"ENUM\b(?P<enum>.*?)\bEND_ENUM|\((?P<paren>.*?)\))"
        rf"\s*(?::?\s*(?P<base>{IDENT}))?\s*;?\s*END_TYPE\s*;?", re.I | re.S)
    trivia = re.compile(r"'(?:\$[\s\S]|[^'$])*'|\"(?:\$[\s\S]|[^\"$])*\"|\(\*.*?\*\)|//[^\n]*|\{[^}]*\}", re.S)
    field = re.compile(rf"\s*({IDENT}(?:\s*,\s*{IDENT})*)\s*:\s*(.*)", re.S)
    separators = re.compile(r"'(?:\$[\s\S]|[^'$])*'|\"(?:\$[\s\S]|[^\"$])*\"|;|:=")
    for path in paths:
        original = path.read_text(encoding="utf-8-sig")
        source = trivia.sub(lambda match: match[0] if match[0][0] in "'\"" else " " * len(match[0]), original)
        position = 0
        for match in syntax.finditer(source):
            if source[position:match.start()].strip():
                raise ValueError(f"{path}: expected a TYPE ... STRUCT or enum declaration")
            position = match.end()
            name = match[1]
            if name.lower() in structs:
                raise ValueError(f"{path}: duplicate DUT {name}")
            if match['struct'] is None:
                body = match['enum'] if match['enum'] is not None else match['paren']
                structs[name.lower()] = parse_enum(name, body, match['base'] or 'INT')
                continue
            if match['base']:
                raise ValueError(f"{path}: STRUCT {name} cannot have an integer base type")
            body = match['struct']
            fields = []
            start, end_type = 0, None
            for delimiter in separators.finditer(body):
                if delimiter[0] == ":=" and end_type is None:
                    end_type = delimiter.start()
                if delimiter[0] != ";":
                    continue
                parsed = field.fullmatch(body[start:end_type if end_type is not None else delimiter.start()])
                if not parsed:
                    raise ValueError(f"{path}: invalid field in {name}")
                names, field_type = parsed.groups()
                annotation_start = match.start('struct') + start
                annotations = original[annotation_start:annotation_start + parsed.start(1)]
                optional = any(OPTIONAL_ATTRIBUTE.fullmatch(item[0])
                               for item in trivia.finditer(annotations))
                data_type = parse_type(field_type.strip())
                data_type.optional = optional
                fields.extend((item.strip(), data_type) for item in names.split(","))
                start, end_type = delimiter.end(), None
            if body[start:].strip() or not fields:
                raise ValueError(f"{path}: expected semicolon-terminated fields in {name}")
            normalized = [key.lower() for key, _ in fields]
            if len(set(normalized)) != len(fields) or any(len(key) > 120 for key in normalized):
                raise ValueError(f"{path}: duplicate or overlong field name in {name}")
            # Consume generator metadata so CODESYS does not warn about unknown attributes.
            declaration = trivia.sub(
                lambda item: '' if OPTIONAL_ATTRIBUTE.fullmatch(item[0]) else item[0],
                original[match.start():match.end()])
            structs[name.lower()] = Struct(name, fields, declaration)
        if (position == 0) or source[position:].strip():
            raise ValueError(f"{path}: expected only TYPE ... STRUCT or enum declarations")
    return structs


def parse_enum(name, body, base):
    base = base.upper()
    if base not in {*SIGNED, 'USINT', 'UINT', 'UDINT', 'ULINT'}:
        raise ValueError(f"unsupported enum base type {base} in {name}")
    lower = -(2 ** (SIGNED[base] - 1)) if base in SIGNED else 0
    upper = 2 ** (SIGNED[base] - 1) - 1 if base in SIGNED else 2 ** UNSIGNED[base] - 1
    entries = body.strip().removesuffix(',').split(',')
    members, seen, value = [], set(), 0
    for entry in entries:
        member = re.fullmatch(rf"\s*({IDENT})\s*(?::=\s*([+-]?(?:\d+#)?[0-9A-Fa-f_]+))?\s*", entry)
        if not member:
            raise ValueError(f"invalid enum member in {name}: {entry.strip()}")
        key, literal = member.groups()
        if key.lower() in seen or len(key) > 120:
            raise ValueError(f"duplicate or overlong enum member {key} in {name}")
        seen.add(key.lower())
        if literal is not None:
            parts = literal.replace('_', '').split('#')
            if len(parts) == 2:
                radix = int(parts[0].lstrip('+-'))
                if radix not in (2, 8, 16):
                    raise ValueError(f"invalid enum integer literal {literal} in {name}")
                value = int(parts[1], radix) * (-1 if literal.startswith('-') else 1)
            else:
                value = int(parts[0], 10)
        if not lower <= value <= upper:
            raise ValueError(f"enum value {value} outside {base} range in {name}")
        members.append((key, value))
        value += 1
    # CODESYS uses parenthesized enums, including when the input used ENUM/END_ENUM.
    declaration = f"TYPE {name} :\n(\n" + ',\n'.join(
        f"    {key} := {value}" for key, value in members
    ) + f"\n) {base};\nEND_TYPE"
    return Enum(name, members, base, declaration)


def parse_type(text):
    if re.fullmatch(r"STRING\s*(?:\(\s*\d+\s*\))?", text, re.I):
        size = re.search(r"\d+", text)
        capacity = int(size[0]) if size else 80
        if not 1 <= capacity <= 4096:
            raise ValueError(f"invalid STRING size in {text}")
        return Type("STRING", capacity)
    array = re.fullmatch(r"ARRAY\s*\[([^]]+)\]\s+OF\s+(.+)", text, re.I | re.S)
    if array:
        bounds = []
        for dimension in array[1].split(","):
            limits = re.fullmatch(r"\s*(-?\d+)\s*\.\.\s*(-?\d+)\s*", dimension)
            if not limits:
                raise ValueError(f"nonliteral ARRAY bounds in {text}")
            lo, hi = map(int, limits.groups())
            if not -2147483647 <= lo <= hi < 2147483647:
                raise ValueError(f"invalid ARRAY bounds in {text}")
            bounds.append((lo, hi))
        if len(bounds) > 3:
            raise ValueError(f"CODESYS supports at most three dimensions per ARRAY: {text}")
        return Type("ARRAY", bounds=tuple(bounds), element=parse_type(array[2].strip()))
    if re.fullmatch(IDENT, text):
        return Type(text.upper() if text.upper() in BUILTINS else text)
    raise ValueError(f"unsupported field type {text}")


def nested(field_type, structs, path):
    if field_type.name == "ARRAY":
        return nested(field_type.element, structs, path)
    if field_type.name in {"BOOL", "STRING", *SIGNED, *UNSIGNED, *FLOAT}:
        return []
    name = field_type.name.lower()
    if name not in structs:
        raise ValueError(f"unsupported field type {field_type.name} in {path[-1]}")
    if name in path:
        raise ValueError(f"recursive DUT {structs[name].name}")
    return [name, *dependencies(structs[name], structs, [*path, name])]


def dependencies(structure, structs, path):
    if isinstance(structure, Enum):
        return []
    return list(dict.fromkeys(
        dep for _, field_type in structure.fields for dep in nested(field_type, structs, path)
    ))


def fail_if(condition):
    return f"IF {condition} THEN RETURN; END_IF;"


def camel_key(name):
    """Split IEC acronym runs and underscores before applying lower camelCase."""
    words = re.sub(r"([A-Z]+)([A-Z][a-z])", r"\1_\2", name)
    words = re.sub(r"([a-z0-9])([A-Z])", r"\1_\2", words)
    parts = [part for part in words.split("_") if part]
    if not parts:
        raise ValueError(f"empty JSON key for {name}")
    return parts[0].lower() + "".join(part.capitalize() for part in parts[1:])


class Codec:
    def __init__(self, mode, structs, namespace):
        self.mode = mode
        self.structs = structs
        self.ns = namespace
        self.locals = []
        self.lines = []
        self.indent = 0

    def emit(self, *lines):
        self.lines.extend("    " * self.indent + line for line in lines)

    def local(self, prefix, data_type):
        name = f"{prefix}{len(self.locals)}"
        self.locals.append((name, data_type))
        return name

    def value(self, data_type, field):
        name = data_type.name
        if name == "ARRAY":
            self.array(data_type, field, [])
        elif isinstance(self.structs.get(name.lower()), Enum):
            self.enumeration(self.structs[name.lower()], field)
        elif self.mode == "write":
            if name == "BOOL":
                self.emit(f"IF {field} THEN json.Raw('true'); ELSE json.Raw('false'); END_IF;")
            elif name == "STRING":
                self.emit(f"json.Quoted(ADR({field}), SIZEOF({field}));")
            elif name in FLOAT:
                self.emit(f"json.PutReal({name}_TO_LREAL({field}));" if name == "REAL" else f"json.PutReal({field});")
            elif name in SIGNED:
                self.emit(f"json.Raw({name}_TO_STRING({field}));")
            elif name in UNSIGNED:
                # Bit strings' standard conversion can use hexadecimal notation.
                self.emit(f"json.Raw(ULINT_TO_STRING(TO_ULINT({field})));")
            else:
                self.emit(f"Write_{self.structs[name.lower()].name}(json, {field});")
        elif name == "BOOL":
            self.emit(fail_if("(json.kind <> 102) AND (json.kind <> 116)"),
                      f"{field} := json.kind = 116;", "json.Next();")
        elif name == "STRING":
            self.emit(fail_if(f"NOT json.CopyString(ADR({field}), SIZEOF({field}))"))
        elif name in SIGNED:
            temp = self.local("signedValue", "LINT")
            bound = 2 ** (SIGNED[name] - 1)
            self.emit(fail_if(f"NOT json.GetSigned(LINT#{-bound}, LINT#{bound-1}, {temp})"),
                      f"{field} := TO_{name}({temp});")
        elif name in UNSIGNED:
            temp = self.local("unsignedValue", "ULINT")
            self.emit(fail_if(f"NOT json.GetUnsigned(ULINT#{2**UNSIGNED[name]-1}, {temp})"),
                      f"{field} := TO_{name}({temp});")
        elif name in FLOAT:
            temp = self.local("realValue", "LREAL")
            self.emit(fail_if(f"NOT json.GetReal(LREAL#{FLOAT[name]}, {temp})"),
                      f"{field} := TO_{name}({temp});")
        else:
            self.emit(fail_if(f"NOT Read_{self.structs[name.lower()].name}(json, {field})"))

    def array(self, data_type, field, indices):
        if len(indices) == len(data_type.bounds):
            self.value(data_type.element, f"{field}[{', '.join(indices)}]")
            return
        lo, hi = data_type.bounds[len(indices)]
        index = self.local("index", "DINT")
        if self.mode == "read":
            self.emit(fail_if("json.kind <> 91"), "json.Next();")
        else:
            self.emit("json.Put(91);")
        self.emit(f"FOR {index} := {lo} TO {hi} DO")
        self.indent += 1
        self.emit(f"IF {index} <> {lo} THEN")
        self.indent += 1
        if self.mode == "read":
            self.emit(fail_if("json.kind <> 44"), "json.Next();")
        else:
            self.emit("json.Put(44);")
        self.indent -= 1
        self.emit("END_IF;")
        self.array(data_type, field, [*indices, index])
        if self.mode == "write":
            self.emit("IF NOT json.ok THEN EXIT; END_IF;")
        self.indent -= 1
        self.emit("END_FOR;")
        if self.mode == "read":
            self.emit(fail_if("json.kind <> 93"), "json.Next();")
        else:
            self.emit("json.Put(93);")

    def enumeration(self, enumeration, field):
        if self.mode == 'write':
            self.emit(f"CASE {field} OF")
            seen = set()
            for key, value in enumeration.members:
                if value in seen:
                    continue
                seen.add(value)
                self.emit(f"    {enumeration.name}.{key}: json.Raw('\"{key}\"');")
            self.emit("ELSE", "    json.Invalidate();", "END_CASE;")
        else:
            for index, (key, _) in enumerate(enumeration.members):
                self.emit(f"{'IF' if index == 0 else 'ELSIF'} json.KeyEquals('{key}') THEN",
                          f"    {field} := {enumeration.name}.{key};")
            self.emit("ELSE", "    RETURN;", "END_IF;", "json.Next();")

    def object(self, structure):
        writing = self.mode == "write"
        name = f"{'Write' if writing else 'Read'}_{structure.name}"
        if isinstance(structure, Struct):
            keys = [camel_key(key) for key, _ in structure.fields]
            if len(set(keys)) != len(keys):
                raise ValueError(f"duplicate JSON key after camelCase conversion in {structure.name}")
        if isinstance(structure, Enum):
            self.emit(f"{name} := FALSE;")
            self.enumeration(structure, 'data')
            self.emit(f"{name} := json.ok;" if writing else f"{name} := TRUE;")
        elif writing:
            self.emit("json.Put(123);")
            for index, (key, field_type) in enumerate(structure.fields):
                if index:
                    self.emit("json.Put(44);")
                self.emit(f"""json.Raw('"{keys[index]}"');""", "json.Put(58);")
                self.value(field_type, f"data.{key}")
            self.emit("json.Put(125);", f"{name} := json.ok;")
        else:
            self.emit(f"{name} := FALSE;", fail_if("json.kind <> 123"), "json.Next();", "WHILE json.kind = 115 DO")
            self.indent += 1
            seen = []
            selected = self.local("selected", "DINT")
            # Capture the key before advancing, then share delimiter handling.
            self.emit(f"{selected} := 0;")
            for index, key in enumerate(keys, 1):
                keyword = "IF" if index == 1 else "ELSIF"
                self.emit(f"{keyword} json.KeyEquals('{key}') THEN {selected} := {index};")
            self.emit("END_IF;", "json.Next();", fail_if("json.kind <> 58"), "json.Next();", f"CASE {selected} OF")
            for index, (key, field_type) in enumerate(structure.fields, 1):
                flag = self.local("seen", "BOOL")
                if not field_type.optional:
                    seen.append(flag)
                self.emit(f"    {index}:")
                self.indent += 2
                self.emit(fail_if(flag), f"{flag} := TRUE;")
                self.value(field_type, f"data.{key}")
                self.indent -= 2
            self.emit("ELSE", "    " + fail_if("NOT json.Skip()"), "END_CASE;",
                      "IF json.kind <> 44 THEN EXIT; END_IF;", "json.Next();", fail_if("json.kind <> 115"))
            self.indent -= 1
            self.emit("END_WHILE;", fail_if("json.kind <> 125"), "json.Next();")
            self.emit(f"{name} := " + (" AND ".join(seen) or "TRUE") + ";")
        return Pou(name, "function", "BOOL", {
            "inOutVars": [("json", self.ns + ("JsonWriter" if writing else "JsonReader")),
                          ("data", structure.name)],
            "localVars": self.locals,
        }, "\n".join(self.lines))


def endpoint_blocks(symbol, send, receive, ns):
    error = ns + "ErrorCode"
    common = [("connection", ns + "Connection")]
    subject = ("subject", "STRING(120)")
    trigger = [("execute", "BOOL"), subject]
    controls = [("done", "BOOL"), ("error", error)]
    edge = [("previousExecute", "BOOL"), ("rising", "BOOL")]
    payload = [("payload", ns + "Payload"), ("writer", ns + "JsonWriter")]
    mailbox = [("sid", "UDINT"), ("session", "UDINT"), ("message", ns + "Message"),
               ("reader", ns + "JsonReader"), ("decoded", receive)]
    begin_edge = f"""rising := execute AND NOT previousExecute;
previousExecute := execute;
done := FALSE;"""
    encode = f"""writer.Attach(ADR(payload));
IF NOT Write_{send}(writer, data) THEN
    error := {error}.JsonError;
    RETURN;
END_IF;"""
    decode = f"""reader.Attach(ADR(message.payload));
IF NOT Read_{receive}(reader, decoded) OR (reader.kind <> 0) THEN
    error := {error}.JsonError;
    RETURN;
END_IF;"""
    yield Pou(f"Subscription_{symbol}", "functionBlock", "", {
        "inputVars": [("enable", "BOOL"), subject, ("queueGroup", "STRING(120)")],
        "inOutVars": common,
        "outputVars": [("active", "BOOL"), ("received", "BOOL"), ("data", receive),
                       ("receivedSubject", "STRING(120)"), ("replyTo", "STRING(120)"),
                       ("dropped", "UDINT"), ("error", error)],
        "localVars": [*mailbox, ("boundSubject", "STRING(120)"), ("boundQueue", "STRING(120)"),
                      ("previousDrops", "UDINT")],
    }, f"""received := FALSE;
error := {error}.Ok;
IF NOT enable OR (boundSubject <> subject) OR (boundQueue <> queueGroup) THEN
    connection.Release(sid, session);
    sid := 0;
END_IF;
IF NOT connection.connected OR (session <> connection.epoch) THEN sid := 0; END_IF;
active := sid <> 0;
IF NOT enable THEN RETURN; END_IF;
IF NOT active THEN
    dropped := 0;
    error := connection.Subscribe(subject, queueGroup, sid);
    IF error <> {error}.Ok THEN RETURN; END_IF;
    boundSubject := subject;
    boundQueue := queueGroup;
    session := connection.epoch;
    active := TRUE;
END_IF;
previousDrops := dropped;
IF NOT connection.Take(sid, session, message, dropped) THEN RETURN; END_IF;
IF dropped <> previousDrops THEN error := {error}.Overflow; END_IF;
IF message.error <> {error}.Ok THEN
    error := message.error;
    RETURN;
END_IF;
decoded := data;
{decode}
data := decoded;
receivedSubject := message.subject;
replyTo := message.replyTo;
received := TRUE;""")

    yield Pou(f"Publish_{symbol}", "functionBlock", "", {
        "inputVars": [*trigger, ("replyTo", "STRING(120)")],
        "inOutVars": [*common, ("data", send)],
        "outputVars": controls,
        "localVars": [*edge, *payload],
    }, f"""{begin_edge}
IF NOT rising THEN RETURN; END_IF;
{encode}
error := connection.Publish(subject, replyTo, payload);
done := error = {error}.Ok;""")

    yield Pou(f"Request_{symbol}", "functionBlock", "", {
        "inputVars": [*trigger, ("timeout", "TIME", "T#2S")],
        "inOutVars": [*common, ("data", send)],
        "outputVars": [("busy", "BOOL"), *controls, ("response", receive)],
        "localVars": [*edge, *payload, *mailbox, ("timer", "Standard.TON"),
                      ("requestTimeout", "TIME"), ("dropped", "UDINT")],
    }, f"""{begin_edge}
timer(IN := busy, PT := requestTimeout);
IF busy THEN
    IF NOT connection.connected OR (connection.epoch <> session) THEN
        busy := FALSE;
        error := {error}.Offline;
    ELSIF connection.Take(sid, session, message, dropped) THEN
        busy := FALSE;
        error := message.error;
        IF error <> {error}.Ok THEN
            connection.Release(sid, session);
            RETURN;
        END_IF;
        connection.Release(sid, session);
        decoded := response;
{chr(10).join('        ' + line for line in decode.splitlines())}
        response := decoded;
        done := TRUE;
        RETURN;
    ELSIF timer.Q THEN
        busy := FALSE;
        error := {error}.Timeout;
    END_IF;
    IF NOT busy THEN connection.Release(sid, session); END_IF;
    RETURN;
END_IF;
IF NOT rising THEN RETURN; END_IF;
IF timeout <= T#0MS THEN
    error := {error}.InvalidConfiguration;
    RETURN;
END_IF;
{encode}
error := connection.Request(subject, payload, sid);
IF error = {error}.Ok THEN
    session := connection.epoch;
    requestTimeout := timeout;
    busy := TRUE;
    timer(IN := TRUE, PT := requestTimeout);
END_IF;""")


def add_type(parent, data_type):
    if isinstance(data_type, str):
        data_type = parse_type(data_type) if "." not in data_type else Type(data_type)
    if data_type.name == "ARRAY":
        array = ET.SubElement(parent, "array")
        for lo, hi in data_type.bounds:
            ET.SubElement(array, "dimension", lower=str(lo), upper=str(hi))
        add_type(ET.SubElement(array, "baseType"), data_type.element)
    elif data_type.name == "STRING":
        ET.SubElement(parent, "string", length=str(data_type.capacity))
    elif data_type.name in BUILTINS:
        ET.SubElement(parent, data_type.name)
    else:
        ET.SubElement(parent, "derived", name=data_type.name)


def variable(parent, name, data_type, initial=None):
    entry = ET.SubElement(parent, "variable", name=name)
    add_type(ET.SubElement(entry, "type"), data_type)
    if initial is not None:
        ET.SubElement(ET.SubElement(entry, "initialValue"), "simpleValue", value=initial)


def write_xml(path, structures, pous):
    root = ET.Element("project", xmlns=XML_NS)
    ET.SubElement(root, "fileHeader", companyName="CODESYS NATS Project", productName="NATS DUT Generator",
                  productVersion="1.0", creationDateTime="2026-01-01T00:00:00")
    header = ET.SubElement(root, "contentHeader", name=path.stem)
    coordinate = ET.SubElement(header, "coordinateInfo")
    for lang in ("fbd", "ld", "sfc"):
        ET.SubElement(ET.SubElement(coordinate, lang), "scaling", x="1", y="1")
    types = ET.SubElement(root, "types")
    data_types = ET.SubElement(types, "dataTypes")
    for structure in structures:
        node = ET.SubElement(data_types, "dataType", name=structure.name)
        base_type = ET.SubElement(node, "baseType")
        if isinstance(structure, Enum):
            enumeration = ET.SubElement(base_type, "enum")
            values = ET.SubElement(enumeration, "values")
            for key, value in structure.members:
                ET.SubElement(values, "value", name=key, value=str(value))
            add_type(ET.SubElement(enumeration, "baseType"), structure.base)
        else:
            members = ET.SubElement(base_type, "struct")
            for key, field_type in structure.fields:
                variable(members, key, field_type)
        data = ET.SubElement(ET.SubElement(node, "addData"), "data", name=DECL_URL, handleUnknown="implementation")
        ET.SubElement(ET.SubElement(data, "InterfaceAsPlainText"), "xhtml", xmlns=XHTML_NS).text = structure.declaration
    pou_nodes = ET.SubElement(types, "pous")
    for pou in pous:
        node = ET.SubElement(pou_nodes, "pou", name=pou.name, pouType=pou.kind)
        interface = ET.SubElement(node, "interface")
        if pou.return_type:
            add_type(ET.SubElement(interface, "returnType"), pou.return_type)
        for section in ("inputVars", "inOutVars", "outputVars", "localVars"):
            variables = pou.sections.get(section, ())
            if variables:
                declarations = ET.SubElement(interface, section)
                for definition in variables:
                    variable(declarations, *definition)
        body = ET.SubElement(ET.SubElement(node, "body"), "ST")
        ET.SubElement(body, "xhtml", xmlns=XHTML_NS).text = pou.body
    ET.SubElement(ET.SubElement(root, "instances"), "configurations")
    ET.indent(root)
    path.parent.mkdir(parents=True, exist_ok=True)
    ET.ElementTree(root).write(path, encoding="utf-8", xml_declaration=True)


def write_c4(directory, structures, pous):
    directory.mkdir(parents=True, exist_ok=True)
    for structure in structures:
        extension = "enum" if isinstance(structure, Enum) else "struct"
        (directory / f"{structure.name}.{extension}").write_text(
            structure.declaration.rstrip() + "\n", encoding="utf-8")

    sections = {"inputVars": "VAR_INPUT", "inOutVars": "VAR_IN_OUT",
                "outputVars": "VAR_OUTPUT", "localVars": "VAR"}
    for pou in pous:
        kind, extension = ("FUNCTION", "fn.st") if pou.kind == "function" else ("FUNCTION_BLOCK", "fb.st")
        result = f" : {pou.return_type}" if pou.return_type else ""
        lines = [f"{kind} {pou.name}{result}"]
        for section, keyword in sections.items():
            variables = pou.sections.get(section)
            if variables:
                lines.append(keyword)
                for name, data_type, *initial in variables:
                    assignment = f" := {initial[0]}" if initial else ""
                    lines.append(f"    {name} : {data_type}{assignment};")
                lines.append("END_VAR")
        lines.extend(["", pou.body, f"END_{kind}", ""])
        (directory / f"{pou.name}.{extension}").write_text("\n".join(lines), encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dut", nargs="+", type=Path, help="files containing CODESYS STRUCT or enum declarations")
    parser.add_argument("--send", required=True, help="DUT for publishing and outgoing requests")
    parser.add_argument("--receive", help="DUT for subscriptions and request replies (defaults to --send)")
    parser.add_argument("--name", required=True, help="suffix for the three generated FB names")
    parser.add_argument("--namespace", default="Nats", help="library namespace (use an empty string for imported source)")
    parser.add_argument("--include-duts", action="store_true", help="include DUTs in XML for projects that do not already declare them")
    parser.add_argument("--output", type=Path, required=True, help="output PLCopen XML file")
    args = parser.parse_args()
    try:
        for identifier in (args.name, args.namespace or "Nats"):
            if not re.fullmatch(IDENT, identifier):
                raise ValueError(f"invalid identifier {identifier}")
        structs = declarations(args.dut)
        send = structs[args.send.lower()]
        receive = structs[(args.receive or args.send).lower()]
        ns = args.namespace + "." if args.namespace else ""
        send_deps = [*dependencies(send, structs, [send.name.lower()]), send.name.lower()]
        receive_deps = [*dependencies(receive, structs, [receive.name.lower()]), receive.name.lower()]
        pous = [Codec(mode, structs, ns).object(structs[key])
                for mode, keys in (("write", send_deps), ("read", receive_deps)) for key in keys]
        pous.extend(endpoint_blocks(args.name, send.name, receive.name, ns))
        selected = [structs[key] for key in dict.fromkeys([*send_deps, *receive_deps])]
        write_xml(args.output, selected if args.include_duts else (), pous)
        write_c4(args.output.parent / "Library", selected, pous)
    except (OSError, KeyError, ValueError) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()

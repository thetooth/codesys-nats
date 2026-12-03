# Run with the CODESYS Scripting add-on (IronPython).
import glob
import os
import traceback

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIST = os.path.join(ROOT, "dist")
VERSION = "1.0.0.2"


def load_text(path):
    with open(path, "r") as source:
        declaration, _, implementation = source.read().partition("// IMPLEMENTATION\n")
    return declaration.strip(), implementation.strip()


def add_sources(container, directory):
    objects = []
    for path in sorted(glob.glob(os.path.join(directory, "*.st"))):
        name = os.path.splitext(os.path.basename(path))[0]
        declaration, implementation = load_text(path)
        if declaration.startswith("TYPE "):
            kind = DutType.Structure if "STRUCT" in declaration else DutType.Enumeration
            obj = container.create_dut(name, kind)
        else:
            kind = {"FUNCTION": PouType.Function, "FUNCTION_BLOCK": PouType.FunctionBlock,
                    "PROGRAM": PouType.Program}[declaration.split()[0]]
            if kind == PouType.Function:
                obj = container.create_pou(name, kind, return_type=declaration.splitlines()[0].split(":")[1].strip())
            else:
                obj = container.create_pou(name, kind)
            obj.textual_implementation.replace(implementation)
        obj.textual_declaration.replace(declaration)
        objects.append(obj)
        for method_path in sorted(glob.glob(os.path.join(directory, name, "*.st"))):
            method_name = os.path.splitext(os.path.basename(method_path))[0]
            decl, impl = load_text(method_path)
            signature = decl.splitlines()[0].partition(":")
            method = obj.create_method(method_name, return_type=signature[2].strip() or None)
            method.textual_declaration.replace(decl)
            method.textual_implementation.replace(impl)
    return objects


def build(report):
    project = projects.create(os.path.join(DIST, "Nats.library"))
    info = project.get_project_info()
    info.company = "CODESYS NATS Project"
    info.title = "NATS Client"
    info.version = VERSION
    info.default_namespace = "Nats"
    manager = project.get_library_manager()
    for name in ("Standard", "SysSocket", "StringUtils"):
        manager.add_placeholder(name, "{}, * (System)".format(name))
    manager.add_library("SysTypes2 Interfaces, * (System)")
    objects = add_sources(project, os.path.join(ROOT, "src"))
    project.check_all_pool_objects()
    messages = [message for category in system.get_message_categories()
                for message in system.get_message_objects(category)]
    for message in messages:
        name = message.object.get_name() if message.object else "-"
        report.write("{} [{}]: {}\n".format(message.severity, name, message.text))
    if any(message.severity in (Severity.FatalError, Severity.Error) for message in messages):
        raise Exception("CODESYS pool check failed")
    project.save()
    project.export_xml(objects, path=os.path.join(DIST, "Nats.xml"),
                       recursive=True, declarations_as_plaintext=True)
    report.write("Library built\n")
    project.close()


if __name__ == "__main__":
    if not os.path.isdir(DIST):
        os.makedirs(DIST)
    with open(os.path.join(DIST, "build.log"), "w") as report:
        try:
            build(report)
        except Exception:
            report.write(traceback.format_exc())
            raise

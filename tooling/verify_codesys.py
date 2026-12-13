# Build the example against the installed library in a temporary repository.
import json
import os
import tempfile
import traceback

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIST = os.path.join(ROOT, "dist")
WORK = os.path.join(ROOT, ".verification")
DEVICE_VERSION = os.environ.get("NATS_VERIFY_DEVICE_VERSION", "3.5.22.60")


def verify(report):
    directory = tempfile.mkdtemp(prefix="nats-demo-", dir=WORK)
    repository_dir = os.path.join(directory, "libraries")
    os.makedirs(repository_dir)
    repository = librarymanager.insert_repository(repository_dir, os.path.basename(directory))
    project = None
    try:
        with open(os.path.join(ROOT, "Nats.fbslib", "ProjectInfo.json")) as source:
            info = json.load(source)
        project = projects.create(os.path.join(directory, "NatsDemo.project"), primary=True)
        librarymanager.install_library(os.path.join(DIST, "Nats.compiled-library-v3"), repository, True)
        project.add("Device", 4096, "0000 0004", DEVICE_VERSION)
        device = project.find("Device")[0]
        application = project.active_application
        if application is None:
            application = device.create_application("Application")
        manager = application.get_library_manager()
        manager.add_placeholder("Standard", "Standard, * (System)")
        manager.add_library("{title}, {version} ({company})".format(**info))
        application.import_xml(os.path.join(ROOT, "examples", "NatsDemo.xml"))
        with open(os.path.join(ROOT, "examples", "PLC_PRG.st")) as source:
            decl, _, impl = source.read().partition("// IMPLEMENTATION\n")
        existing = application.find("PLC_PRG")
        program = existing[0] if existing else application.create_pou("PLC_PRG", PouType.Program)
        program.textual_declaration.replace(decl.strip())
        program.textual_implementation.replace(impl.strip())
        task_configs = [obj for obj in application.get_children() if obj.is_task_configuration]
        if not task_configs:
            task = application.create_task_configuration().create_task("MainTask")
            task.kind_of_task = KindOfTask.Cyclic
            task.interval = "10"
            task.interval_unit = "ms"
            task.pous.add("PLC_PRG")
        application.generate_code()
        messages = [message for category in system.get_message_categories()
                    for message in system.get_message_objects(category)]
        for message in messages:
            name = message.object.get_name() if message.object else "-"
            report.write("{} [{}]: {}\n".format(message.severity, name, message.text))
        if any(message.severity in (Severity.FatalError, Severity.Error) for message in messages):
            raise Exception("CODESYS example compilation failed")
        project.save()
        report.write("Example built\n")
    except Exception:
        report.write(traceback.format_exc())
        raise
    finally:
        try:
            if project is not None:
                project.close()
        finally:
            librarymanager.remove_repository(repository)


if not os.path.isdir(WORK):
    os.makedirs(WORK)
with open(os.path.join(WORK, "verification.log"), "w") as report:
    try:
        verify(report)
    except Exception:
        report.write(traceback.format_exc())
        raise

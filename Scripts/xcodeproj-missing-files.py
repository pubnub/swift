#!/usr/bin/env -S python3 -I
#
# xcodeproj-missing-files.py: reports files that are missing from a build phase of a target in an Xcode project.
#
# Usage:
#   Scripts/xcodeproj-missing-files.py PROJECT.pbxproj < expected.tsv
#
# Each stdin line is "<repo-relative path>\t<build phase>\t<target name>", where the build phase is Sources or Resources.
# Prints each line whose file is not in that phase of that target, and exits 0.
# Exits 3 when the project cannot be read (plutil is missing or the file does not parse), so the caller can skip the check.
#
# Files are matched by their path in the project's group tree, not by file name, so two files with the same name in
# different folders or targets are told apart.

import json
import os
import subprocess
import sys

PHASE_TYPES = {"Sources": "PBXSourcesBuildPhase", "Resources": "PBXResourcesBuildPhase"}


def load_objects(pbxproj):
    try:
        output = subprocess.run(
            ["plutil", "-convert", "json", "-o", "-", pbxproj],
            check=True,
            capture_output=True,
        ).stdout
        project = json.loads(output)
        return project["objects"], project["rootObject"]
    except (OSError, subprocess.CalledProcessError, ValueError, KeyError):
        sys.exit(3)


def file_paths(objects, root_id):
    """Maps each file reference ID to its path relative to the project's directory, when it can be resolved."""
    parents = {}
    for object_id, obj in objects.items():
        for child in obj.get("children", []):
            parents[child] = object_id

    main_group = objects[root_id].get("mainGroup")
    cache = {}

    def resolve(object_id):
        if object_id in cache:
            return cache[object_id]

        obj = objects.get(object_id, {})
        tree, path = obj.get("sourceTree"), obj.get("path", "")
        if object_id == main_group:
            result = path
        elif tree == "SOURCE_ROOT":
            result = path
        elif tree == "<group>" and object_id in parents:
            base = resolve(parents[object_id])
            result = None if base is None else os.path.join(base, path)
        else:
            result = None

        cache[object_id] = result
        return result

    return {
        object_id: os.path.normpath(path)
        for object_id, obj in objects.items()
        if obj.get("isa") == "PBXFileReference" and (path := resolve(object_id)) is not None
    }


def phase_members(objects, paths, target_name, phase):
    """Returns the paths of the files in the given build phase of the named target."""
    members = set()
    for obj in objects.values():
        if obj.get("isa") != "PBXNativeTarget" or obj.get("name") != target_name:
            continue
        for phase_id in obj.get("buildPhases", []):
            phase_obj = objects.get(phase_id, {})
            if phase_obj.get("isa") != PHASE_TYPES.get(phase):
                continue
            for build_file_id in phase_obj.get("files", []):
                file_ref = objects.get(build_file_id, {}).get("fileRef")
                if file_ref in paths:
                    members.add(paths[file_ref])
    return members


def main():
    pbxproj = sys.argv[1]
    objects, root_id = load_objects(pbxproj)
    paths = file_paths(objects, root_id)
    # Paths in the project are relative to the directory that contains the .xcodeproj
    project_dir = os.path.dirname(os.path.dirname(os.path.abspath(pbxproj)))
    repo_dir = os.getcwd()
    cache = {}

    for line in sys.stdin:
        fields = line.rstrip("\n").split("\t")
        if len(fields) != 3:
            continue
        file, phase, target = fields
        if (target, phase) not in cache:
            cache[(target, phase)] = phase_members(objects, paths, target, phase)

        relative = os.path.normpath(os.path.relpath(os.path.join(repo_dir, file), project_dir))
        if relative not in cache[(target, phase)]:
            print(line.rstrip("\n"))


main()
